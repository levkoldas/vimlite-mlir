// ---------------------------------------------------------------------------
// Output buffer, numbers and status
// ---------------------------------------------------------------------------
  llvm.mlir.global internal @g_out_error(0 : i64) : i64
  llvm.mlir.global internal @g_out_warned(false) : i1
  llvm.mlir.global internal constant @m_output_memory("\0D\0Avimlite: not enough memory to draw the terminal\0D\0A") : !llvm.array<51 x i8>

  // Claim a writable tail or leave the buffer unchanged and latch the error.
  // Rendering helpers can keep calculating layout, but may not publish a
  // partial batch (for example, half of an OSC or synchronized update).
  llvm.func internal @output_claim(%size: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %ep = llvm.mlir.addressof @g_out_error : !llvm.ptr
    %prior = llvm.load %ep : !llvm.ptr -> i64
    %failed = arith.cmpi slt, %prior, %zero : i64
    cf.cond_br %failed, ^out(%prior : i64), ^size
  ^size:
    %lp = llvm.mlir.addressof @g_out_len : !llvm.ptr
    %old = llvm.load %lp : !llvm.ptr -> i64
    %need = arith.addi %old, %size : i64
    %invalid = arith.cmpi slt, %size, %zero : i64
    %overflow = arith.cmpi slt, %need, %zero : i64
    %too_large = arith.ori %invalid, %overflow : i1
    cf.cond_br %too_large, ^overflow_error, ^reserve
  ^overflow_error:
    %eoverflow = llvm.mlir.constant(-75 : i64) : i64
    cf.br ^record_error(%eoverflow : i64)
  ^reserve:
    %bp = llvm.mlir.addressof @g_out : !llvm.ptr
    %cp = llvm.mlir.addressof @g_out_cap : !llvm.ptr
    %result = llvm.call @ensure_mapping(%bp, %cp, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %error = arith.cmpi slt, %result, %zero : i64
    cf.cond_br %error, ^record_error(%result : i64), ^claim
  ^record_error(%failure: i64):
    llvm.store %failure, %ep : i64, !llvm.ptr
    cf.br ^out(%failure : i64)
  ^claim:
    %base = llvm.load %bp : !llvm.ptr -> i64
    %tail = arith.addi %base, %old : i64
    llvm.store %need, %lp : i64, !llvm.ptr
    cf.br ^out(%tail : i64)
  ^out(%value: i64):
    llvm.return %value : i64
  }

  llvm.func @append_char(%ch: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %tail = llvm.call @output_claim(%one) : (i64) -> i64
    %failed = arith.cmpi slt, %tail, %zero : i64
    cf.cond_br %failed, ^out(%tail : i64), ^put
  ^put:
    %stored = llvm.call @store_byte(%tail, %zero, %ch) : (i64,i64,i64) -> i64
    cf.br ^out(%zero : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func @append_output(%src: i64, %len: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %empty = arith.cmpi eq, %len, %zero : i64
    cf.cond_br %empty, ^out(%zero : i64), ^reserve
  ^reserve:
    %tail = llvm.call @output_claim(%len) : (i64) -> i64
    %failed = arith.cmpi slt, %tail, %zero : i64
    cf.cond_br %failed, ^out(%tail : i64), ^copy
  ^copy:
    %copied = llvm.call @memcpy(%tail, %src, %len) : (i64,i64,i64) -> i64
    cf.br ^out(%zero : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Finalize the trailing plain-text span in place. Status text must not send
  // terminal controls, split a UTF-8 scalar, or run past the row's cell budget.
  llvm.func @finish_text_span(%start: i64, %max_cells: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %question = llvm.mlir.constant(63 : i64) : i64
    %lp = llvm.mlir.addressof @g_out_len : !llvm.ptr
    %op = llvm.mlir.addressof @g_out : !llvm.ptr
    %end = llvm.load %lp : !llvm.ptr -> i64
    %out = llvm.load %op : !llvm.ptr -> i64
    cf.br ^next(%start, %start, %z : i64, i64, i64)
  ^next(%read: i64, %write: i64, %cells: i64):
    %done = arith.cmpi uge, %read, %end : i64
    cf.cond_br %done, ^finish, ^decode
  ^decode:
    %ptr = arith.addi %out, %read : i64
    %available = arith.subi %end, %read : i64
    %decoded = llvm.call @utf8_decode(%ptr, %available) : (i64, i64) -> !llvm.struct<(i64,i64)>
    %cp = llvm.extractvalue %decoded[0] : !llvm.struct<(i64,i64)>
    %len = llvm.extractvalue %decoded[1] : !llvm.struct<(i64,i64)>
    %last = arith.addi %read, %len : i64
    %printable = llvm.call @text_scalar_printable(%cp) : (i64) -> i1
    cf.cond_br %printable, ^measure, ^replacement
  ^measure:
    %width = llvm.call @cp_width(%cp) : (i64) -> i64
    %next_cells = arith.addi %cells, %width : i64
    %fits = arith.cmpi ule, %next_cells, %max_cells : i64
    cf.cond_br %fits, ^check_base, ^finish
  ^check_base:
    %only_mark = arith.cmpi eq, %next_cells, %z : i64
    cf.cond_br %only_mark, ^next(%last, %write, %cells : i64, i64, i64), ^keep
  ^keep:
    %same = arith.cmpi eq, %read, %write : i64
    cf.cond_br %same, ^advance, ^copy
  ^copy:
    %dst = arith.addi %out, %write : i64
    %moved = llvm.call @memmove(%dst, %ptr, %len) : (i64, i64, i64) -> i64
    cf.br ^advance
  ^advance:
    %next_write = arith.addi %write, %len : i64
    cf.br ^next(%last, %next_write, %next_cells : i64, i64, i64)
  ^replacement:
    %room = arith.cmpi ult, %cells, %max_cells : i64
    cf.cond_br %room, ^put, ^finish
  ^put:
    %store = llvm.call @store_byte(%out, %write, %question) : (i64, i64, i64) -> i64
    %w = arith.addi %write, %one : i64
    %c = arith.addi %cells, %one : i64
    cf.br ^next(%last, %w, %c : i64, i64, i64)
  ^finish:
    llvm.store %write, %lp : i64, !llvm.ptr
    llvm.return %cells : i64
  }

  llvm.func @append_number(%value: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %np = llvm.mlir.addressof @g_numbuf : !llvm.ptr
    %buf = llvm.load %np : !llvm.ptr -> i64
    %digits = llvm.call @digits_count(%value) : (i64) -> i64
    %start = arith.subi %c32, %digits : i64
    %src = arith.addi %buf, %start : i64
    %len = llvm.call @u64str(%value, %src) : (i64,i64) -> i64
    %ap = llvm.call @append_output(%src, %len) : (i64,i64) -> i64
    llvm.return %c0 : i64
  }

// ---------------------------------------------------------------------------
// Terminal protocol emitters.  Every payload is filtered to printable bytes
// so an OSC string can never be terminated early by data from a document.
// ---------------------------------------------------------------------------
  llvm.func @append_osc_data(%src: i64, %len: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c31 = llvm.mlir.constant(31 : i64) : i64
    %c126 = llvm.mlir.constant(126 : i64) : i64
    %c127 = llvm.mlir.constant(127 : i64) : i64
    cf.br ^loop(%c0 : i64)
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %len : i64
    cf.cond_br %done, ^out, ^body(%i : i64)
  ^body(%j: i64):
    %p = arith.addi %src, %j : i64
    %b = llvm.call @load_byte(%p, %c0) : (i64,i64) -> i64
    %low = arith.cmpi ule, %b, %c31 : i64
    %del = arith.cmpi eq, %b, %c127 : i64
    %bad0 = arith.ori %low, %del : i1
    cf.cond_br %bad0, ^next(%j : i64), ^emit(%j, %b : i64, i64)
  ^emit(%j2: i64, %b2: i64):
    %a = llvm.call @append_char(%b2) : (i64) -> i64
    cf.br ^next(%j2 : i64)
  ^next(%j3: i64):
    %n = arith.addi %j3, %c1 : i64
    cf.br ^loop(%n : i64)
  ^out:
    llvm.return %c0 : i64
  }

  llvm.func @append_osc(%kind: i64, %payload: i64, %len: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c27 = llvm.mlir.constant(27 : i64) : i64
    %c93 = llvm.mlir.constant(93 : i64) : i64
    %c59 = llvm.mlir.constant(59 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %a = llvm.call @append_char(%c27) : (i64) -> i64
    %b = llvm.call @append_char(%c93) : (i64) -> i64
    %c = llvm.call @append_number(%kind) : (i64) -> i64
    %d = llvm.call @append_char(%c59) : (i64) -> i64
    %e = llvm.call @append_osc_data(%payload, %len) : (i64,i64) -> i64
    %stp = llvm.mlir.addressof @osc_st : !llvm.ptr
    %f = llvm.call @append_global(%stp, %c2) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @append_csi(%final: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c27 = llvm.mlir.constant(27 : i64) : i64
    %c91 = llvm.mlir.constant(91 : i64) : i64
    %a = llvm.call @append_char(%c27) : (i64) -> i64
    %b = llvm.call @append_char(%c91) : (i64) -> i64
    %c = llvm.call @append_char(%final) : (i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @append_csi_num(%value: i64, %final: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c27 = llvm.mlir.constant(27 : i64) : i64
    %c91 = llvm.mlir.constant(91 : i64) : i64
    %a = llvm.call @append_char(%c27) : (i64) -> i64
    %b = llvm.call @append_char(%c91) : (i64) -> i64
    %c = llvm.call @append_number(%value) : (i64) -> i64
    %d = llvm.call @append_char(%final) : (i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @append_global_bytes(%p: !llvm.ptr, %len: i64) -> i64 {
    %r = llvm.call @append_global(%p, %len) : (!llvm.ptr,i64) -> i64
    llvm.return %r : i64
  }

  llvm.func @append_osc8(%uri: i64, %len: i64, %id: i64) -> i64 {
    %c59 = llvm.mlir.constant(59 : i64) : i64
    %c7 = llvm.mlir.constant(7 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %pp = llvm.mlir.addressof @osc8_prefix : !llvm.ptr
    %a = llvm.call @append_global(%pp, %c7) : (!llvm.ptr,i64) -> i64
    %b = llvm.call @append_number(%id) : (i64) -> i64
    %c = llvm.call @append_char(%c59) : (i64) -> i64
    // Link discovery admits only printable ASCII URI bytes.
    %d = llvm.call @append_output(%uri, %len) : (i64,i64) -> i64
    %stp = llvm.mlir.addressof @osc_st : !llvm.ptr
    %e = llvm.call @append_global(%stp, %c2) : (!llvm.ptr,i64) -> i64
    llvm.return %e : i64
  }

  llvm.func @append_osc8_close() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c7 = llvm.mlir.constant(7 : i64) : i64
    %p = llvm.mlir.addressof @osc8_close : !llvm.ptr
    %r = llvm.call @append_global(%p, %c7) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @base64_encode(%src: i64, %len: i64, %dst: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c15 = llvm.mlir.constant(15 : i64) : i64
    %c61 = llvm.mlir.constant(61 : i64) : i64
    %c6 = llvm.mlir.constant(6 : i64) : i64
    %c63 = llvm.mlir.constant(63 : i64) : i64
    %ap = llvm.mlir.addressof @s_base64 : !llvm.ptr
    %alpha = llvm.ptrtoint %ap : !llvm.ptr to i64
    cf.br ^loop(%c0, %c0 : i64, i64)
  ^loop(%i: i64, %j: i64):
    %done = arith.cmpi uge, %i, %len : i64
    cf.cond_br %done, ^pad(%j : i64), ^body(%i, %j : i64, i64)
  ^body(%ii: i64, %jj: i64):
    %p0 = arith.addi %src, %ii : i64
    %b0 = llvm.call @load_byte(%p0, %c0) : (i64,i64) -> i64
    %i1 = arith.addi %ii, %c1 : i64
    %has1 = arith.cmpi ult, %i1, %len : i64
    %b1raw = arith.select %has1, %i1, %c0 : i64
    %p1 = arith.addi %src, %b1raw : i64
    %b1 = llvm.call @load_byte(%p1, %c0) : (i64,i64) -> i64
    %b1v = arith.select %has1, %b1, %c0 : i64
    %i2 = arith.addi %ii, %c2 : i64
    %has2 = arith.cmpi ult, %i2, %len : i64
    %p2 = arith.addi %src, %i2 : i64
    %b2 = llvm.call @load_byte(%p2, %c0) : (i64,i64) -> i64
    %b2v = arith.select %has2, %b2, %c0 : i64
    %s0 = arith.shrui %b0, %c2 : i64
    %a0 = llvm.call @load_byte(%alpha, %s0) : (i64,i64) -> i64
    %d0 = llvm.call @store_byte(%dst, %jj, %a0) : (i64,i64,i64) -> i64
    %lo0 = arith.andi %b0, %c3 : i64
    %h1 = arith.shrui %b1v, %c4 : i64
    %sh1 = arith.shli %lo0, %c4 : i64
    %s1 = arith.ori %sh1, %h1 : i64
    %a1 = llvm.call @load_byte(%alpha, %s1) : (i64,i64) -> i64
    %j1 = arith.addi %jj, %c1 : i64
    %d1 = llvm.call @store_byte(%dst, %j1, %a1) : (i64,i64,i64) -> i64
    %lo1 = arith.andi %b1v, %c15 : i64
    %h2 = arith.shrui %b2v, %c6 : i64
    %sh2 = arith.shli %lo1, %c2 : i64
    %s2 = arith.ori %sh2, %h2 : i64
    %a2 = llvm.call @load_byte(%alpha, %s2) : (i64,i64) -> i64
    %j2 = arith.addi %jj, %c2 : i64
    %d2 = llvm.call @store_byte(%dst, %j2, %a2) : (i64,i64,i64) -> i64
    %lo2 = arith.andi %b2v, %c63 : i64
    %a3 = llvm.call @load_byte(%alpha, %lo2) : (i64,i64) -> i64
    %j3 = arith.addi %jj, %c3 : i64
    %d3 = llvm.call @store_byte(%dst, %j3, %a3) : (i64,i64,i64) -> i64
    %ni = arith.addi %ii, %c3 : i64
    %nj = arith.addi %jj, %c4 : i64
    cf.br ^loop(%ni, %nj : i64, i64)
  ^pad(%outlen: i64):
    %rem = arith.remui %len, %c3 : i64
    %one = arith.cmpi eq, %rem, %c1 : i64
    cf.cond_br %one, ^pad1(%outlen : i64), ^check2(%outlen : i64)
  ^pad1(%l1: i64):
    %m1 = arith.subi %l1, %c2 : i64
    %padst1 = llvm.call @store_byte(%dst, %m1, %c61) : (i64,i64,i64) -> i64
    %m2 = arith.subi %l1, %c1 : i64
    %padst2 = llvm.call @store_byte(%dst, %m2, %c61) : (i64,i64,i64) -> i64
    llvm.return %l1 : i64
  ^check2(%l2: i64):
    %two = arith.cmpi eq, %rem, %c2 : i64
    cf.cond_br %two, ^pad2(%l2 : i64), ^out(%l2 : i64)
  ^pad2(%l3: i64):
    %m = arith.subi %l3, %c1 : i64
    %s = llvm.call @store_byte(%dst, %m, %c61) : (i64,i64,i64) -> i64
    llvm.return %l3 : i64
  ^out(%l4: i64):
    llvm.return %l4 : i64
  }

  llvm.func @b64_value(%c: i64) -> i64 {
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %c43 = llvm.mlir.constant(43 : i64) : i64
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c57 = llvm.mlir.constant(57 : i64) : i64
    %c65 = llvm.mlir.constant(65 : i64) : i64
    %c90 = llvm.mlir.constant(90 : i64) : i64
    %c62 = llvm.mlir.constant(62 : i64) : i64
    %c63 = llvm.mlir.constant(63 : i64) : i64
    %c71 = llvm.mlir.constant(71 : i64) : i64
    %c97 = llvm.mlir.constant(97 : i64) : i64
    %c122 = llvm.mlir.constant(122 : i64) : i64
    %d0 = arith.subi %c, %c65 : i64
    %u1 = arith.cmpi uge, %c, %c65 : i64
    %u2 = arith.cmpi ule, %c, %c90 : i64
    %ok1 = arith.andi %u1, %u2 : i1
    cf.cond_br %ok1, ^ret(%d0 : i64), ^lower
  ^lower:
    %d1 = arith.subi %c, %c71 : i64
    %l1 = arith.cmpi uge, %c, %c97 : i64
    %l2 = arith.cmpi ule, %c, %c122 : i64
    %ok2 = arith.andi %l1, %l2 : i1
    cf.cond_br %ok2, ^ret(%d1 : i64), ^digit
  ^digit:
    %digit_offset = arith.constant 4 : i64 // Alphabet index 52 minus ASCII '0'.
    %d2 = arith.addi %c, %digit_offset : i64
    %n1 = arith.cmpi uge, %c, %c48 : i64
    %n2 = arith.cmpi ule, %c, %c57 : i64
    %ok3 = arith.andi %n1, %n2 : i1
    cf.cond_br %ok3, ^ret(%d2 : i64), ^plus
  ^plus:
    %isplus = arith.cmpi eq, %c, %c43 : i64
    cf.cond_br %isplus, ^ret(%c62 : i64), ^slash
  ^slash:
    %isslash = arith.cmpi eq, %c, %c47 : i64
    cf.cond_br %isslash, ^ret(%c63 : i64), ^bad
  ^bad:
    llvm.return %m1 : i64
  ^ret(%v: i64):
    llvm.return %v : i64
  }

  llvm.func @base64_decode(%src: i64, %len: i64, %dst: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %three = arith.constant 3 : i64
    %six = arith.constant 6 : i64
    %eight = arith.constant 8 : i64
    %equals = arith.constant 61 : i64
    %invalid = arith.constant -1 : i64
    %remainder = arith.andi %len, %three : i64
    %aligned = arith.cmpi eq, %remainder, %zero : i64
    cf.cond_br %aligned, ^loop(%zero, %zero, %zero, %zero : i64,i64,i64,i64), ^bad
  ^loop(%i: i64, %acc: i64, %bits: i64, %written: i64):
    %done = arith.cmpi eq, %i, %len : i64
    cf.cond_br %done, ^out(%written : i64), ^body
  ^body:
    %ch = llvm.call @load_byte(%src, %i) : (i64,i64) -> i64
    %next = arith.addi %i, %one : i64
    %pad = arith.cmpi eq, %ch, %equals : i64
    cf.cond_br %pad, ^padding, ^digit
  ^padding:
    %left = arith.subi %len, %i : i64
    %tail = arith.cmpi ule, %left, %two : i64
    %no_residue = arith.cmpi eq, %acc, %zero : i64
    %valid_tail = arith.andi %tail, %no_residue : i1
    cf.cond_br %valid_tail, ^check_second, ^bad
  ^check_second:
    %last = arith.cmpi eq, %left, %one : i64
    cf.cond_br %last, ^out(%written : i64), ^second
  ^second:
    %last_byte = llvm.call @load_byte(%src, %next) : (i64,i64) -> i64
    %last_pad = arith.cmpi eq, %last_byte, %equals : i64
    cf.cond_br %last_pad, ^out(%written : i64), ^bad
  ^digit:
    %value = llvm.call @b64_value(%ch) : (i64) -> i64
    %valid = arith.cmpi sge, %value, %zero : i64
    cf.cond_br %valid, ^consume, ^bad
  ^consume:
    %shift = arith.shli %acc, %six : i64
    %combined = arith.ori %shift, %value : i64
    %available = arith.addi %bits, %six : i64
    %ready = arith.cmpi uge, %available, %eight : i64
    cf.cond_br %ready, ^emit, ^loop(%next, %combined, %available, %written : i64,i64,i64,i64)
  ^emit:
    %remaining = arith.subi %available, %eight : i64
    %byte = arith.shrui %combined, %remaining : i64
    %mask_plus_one = arith.shli %one, %remaining : i64
    %mask = arith.subi %mask_plus_one, %one : i64
    %carry = arith.andi %combined, %mask : i64
    %stored = llvm.call @store_byte(%dst, %written, %byte) : (i64,i64,i64) -> i64
    %size = arith.addi %written, %one : i64
    cf.br ^loop(%next, %carry, %remaining, %size : i64,i64,i64,i64)
  ^bad:
    llvm.return %invalid : i64
  ^out(%size_out: i64):
    llvm.return %size_out : i64
  }

  llvm.func @append_osc52(%text: i64, %len: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %seven = llvm.mlir.constant(7 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %padded = arith.addi %len, %two : i64
    %triples = arith.divui %padded, %three : i64
    %encoded_len = arith.muli %triples, %four : i64
    %lp = llvm.mlir.addressof @g_out_len : !llvm.ptr
    %old = llvm.load %lp : !llvm.ptr -> i64
    %body = arith.addi %old, %seven : i64
    %tail = arith.addi %body, %encoded_len : i64
    %end = arith.addi %tail, %two : i64
    %op = llvm.mlir.addressof @g_out : !llvm.ptr
    %cap = llvm.mlir.addressof @g_out_cap : !llvm.ptr
    %reserved = llvm.call @ensure_mapping(%op, %cap, %end) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %reserved, %zero : i64
    cf.cond_br %failed, ^out(%reserved : i64), ^encode
  ^encode:
    %out = llvm.load %op : !llvm.ptr -> i64
    %head_dst = arith.addi %out, %old : i64
    %prefix = llvm.mlir.addressof @osc52_prefix : !llvm.ptr
    %prefix_src = llvm.ptrtoint %prefix : !llvm.ptr to i64
    %a = llvm.call @memcpy(%head_dst, %prefix_src, %seven) : (i64,i64,i64) -> i64
    %body_dst = arith.addi %out, %body : i64
    %b = llvm.call @base64_encode(%text, %len, %body_dst) : (i64,i64,i64) -> i64
    %tail_dst = arith.addi %out, %tail : i64
    %st = llvm.mlir.addressof @osc_st : !llvm.ptr
    %st_src = llvm.ptrtoint %st : !llvm.ptr to i64
    %c = llvm.call @memcpy(%tail_dst, %st_src, %two) : (i64,i64,i64) -> i64
    llvm.store %end, %lp : i64, !llvm.ptr
    cf.br ^out(%zero : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func @append_osc7(%path: i64, %len: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %two = arith.constant 2 : i64
    %three = arith.constant 3 : i64
    %eight = arith.constant 8 : i64
    %eleven = arith.constant 11 : i64
    %pp = llvm.mlir.addressof @osc7_prefix : !llvm.ptr
    %a = llvm.call @append_global(%pp, %eleven) : (!llvm.ptr,i64) -> i64
    %name = llvm.mlir.addressof @s_env_hostname : !llvm.ptr
    %key = llvm.ptrtoint %name : !llvm.ptr to i64
    %host = llvm.call @env_find(%key, %eight) : (i64,i64) -> i64
    %has_host = arith.cmpi ne, %host, %zero : i64
    %local = llvm.mlir.addressof @s_localhost : !llvm.ptr
    %local_addr = llvm.ptrtoint %local : !llvm.ptr to i64
    %authority = arith.select %has_host, %host, %local_addr : i64
    %hostname_len = llvm.call @strlen(%authority) : (i64) -> i64
    %b = llvm.call @append_osc_data(%authority, %hostname_len) : (i64,i64) -> i64
    // Encode directly into the output tail, with up to three bytes per
    // pathname byte and two for the terminator.
    %worst_case = arith.muli %len, %three : i64
    %reserve = arith.addi %worst_case, %two : i64
    %tail = llvm.call @output_claim(%reserve) : (i64) -> i64
    %failed = arith.cmpi slt, %tail, %zero : i64
    cf.cond_br %failed, ^out(%tail : i64), ^encode
  ^encode:
    %encoded = llvm.call @uri_encode(%path, %tail, %zero) : (i64,i64,i64) -> i64
    %end = arith.addi %tail, %encoded : i64
    %stp = llvm.mlir.addressof @osc_st : !llvm.ptr
    %st = llvm.ptrtoint %stp : !llvm.ptr to i64
    %terminated = llvm.call @memcpy(%end, %st, %two) : (i64,i64,i64) -> i64
    %unused = arith.subi %worst_case, %encoded : i64
    %lp = llvm.mlir.addressof @g_out_len : !llvm.ptr
    %full = llvm.load %lp : !llvm.ptr -> i64
    %actual = arith.subi %full, %unused : i64
    llvm.store %actual, %lp : i64, !llvm.ptr
    cf.br ^out(%zero : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func @append_title(%text: i64, %len: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c14 = llvm.mlir.constant(14 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %pp = llvm.mlir.addressof @title_prefix : !llvm.ptr
    %a = llvm.call @append_global(%pp, %c14) : (!llvm.ptr,i64) -> i64
    %b = llvm.call @append_osc_data(%text, %len) : (i64,i64) -> i64
    %stp = llvm.mlir.addressof @osc_st : !llvm.ptr
    %c = llvm.call @append_global(%stp, %c2) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @append_pointer(%shape: i64, %len: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c5 = llvm.mlir.constant(5 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %pp = llvm.mlir.addressof @pointer_prefix : !llvm.ptr
    %a = llvm.call @append_global(%pp, %c5) : (!llvm.ptr,i64) -> i64
    %b = llvm.call @append_osc_data(%shape, %len) : (i64,i64) -> i64
    %stp = llvm.mlir.addressof @osc_st : !llvm.ptr
    %c = llvm.call @append_global(%stp, %c2) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @append_notify(%text: i64, %len: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c256 = llvm.mlir.constant(256 : i64) : i64
    %short = arith.cmpi ule, %len, %c256 : i64
    %n = arith.select %short, %len, %c256 : i64
    %pp = llvm.mlir.addressof @notify_prefix : !llvm.ptr
    %a = llvm.call @append_global(%pp, %c4) : (!llvm.ptr,i64) -> i64
    %b = llvm.call @append_osc_data(%text, %n) : (i64,i64) -> i64
    %stp = llvm.mlir.addressof @osc_st : !llvm.ptr
    %c = llvm.call @append_global(%stp, %c2) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  }
  llvm.func @append_number_padded(%value: i64, %width: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    // The final column of the gutter is the separating space.
    cf.br ^divloop(%c1, %c2 : i64, i64)
  ^divloop(%div: i64, %i: i64):
    %atend = arith.cmpi uge, %i, %width : i64
    cf.cond_br %atend, ^digits(%div, %value : i64, i64), ^divnext(%div, %i : i64, i64)
  ^divnext(%d: i64, %j: i64):
    %nd = arith.muli %d, %c10 : i64
    %nj = arith.addi %j, %c1 : i64
    cf.br ^divloop(%nd, %nj : i64, i64)
  ^digits(%div2: i64, %v: i64):
    %last = arith.cmpi ule, %div2, %c1 : i64
    cf.cond_br %last, ^final(%v : i64), ^digit(%div2, %v : i64, i64)
  ^digit(%div3: i64, %v2: i64):
    %dig = arith.divui %v2, %div3 : i64
    %ch = arith.addi %dig, %c48 : i64
    %a = llvm.call @append_char(%ch) : (i64) -> i64
    %rem = arith.remui %v2, %div3 : i64
    %ndiv = arith.divui %div3, %c10 : i64
    cf.br ^digits(%ndiv, %rem : i64, i64)
  ^final(%v3: i64):
    %ch2 = arith.addi %v3, %c48 : i64
    %a2 = llvm.call @append_char(%ch2) : (i64) -> i64
    %a3 = llvm.call @append_char(%c32) : (i64) -> i64
    llvm.return %c0 : i64
  }
  llvm.func @digits_count(%n: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %zero = arith.cmpi eq, %n, %c0 : i64
    cf.cond_br %zero, ^one, ^loop(%n, %c1 : i64, i64)
  ^one:
    llvm.return %c1 : i64
  ^loop(%v: i64, %d: i64):
    %lt = arith.cmpi ult, %v, %c10 : i64
    cf.cond_br %lt, ^done(%d : i64), ^next(%v, %d : i64, i64)
  ^next(%v2: i64, %d2: i64):
    %nv = arith.divui %v2, %c10 : i64
    %nd = arith.addi %d2, %c1 : i64
    cf.br ^loop(%nv, %nd : i64, i64)
  ^done(%d3: i64):
    llvm.return %d3 : i64
  }
  llvm.func @gutter_number(%idx: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %rp = llvm.mlir.addressof @g_relativenum : !llvm.ptr
    %rel = llvm.load %rp : !llvm.ptr -> i64
    %absnum = arith.addi %idx, %one : i64
    %ren = arith.cmpi ne, %rel, %z : i64
    cf.cond_br %ren, ^relcheck, ^absolute
  ^relcheck:
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %cp : !llvm.ptr -> i64
    %cl = llvm.call @current_line(%cur) : (i64) -> i64
    %same = arith.cmpi eq, %idx, %cl : i64
    cf.cond_br %same, ^current, ^diff
  ^current:
    %np = llvm.mlir.addressof @g_number : !llvm.ptr
    %num = llvm.load %np : !llvm.ptr -> i64
    %show_absolute = arith.cmpi ne, %num, %z : i64
    %current = arith.select %show_absolute, %absnum, %z : i64
    llvm.return %current : i64
  ^diff:
    %after = arith.cmpi sgt, %idx, %cl : i64
    %fwd = arith.subi %idx, %cl : i64
    %back = arith.subi %cl, %idx : i64
    %rnum = arith.select %after, %fwd, %back : i64
    llvm.return %rnum : i64
  ^absolute:
    llvm.return %absnum : i64
  }

  llvm.func @flush_output() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %ep = llvm.mlir.addressof @g_out_error : !llvm.ptr
    %error = llvm.load %ep : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_out_len : !llvm.ptr
    %size = llvm.load %lp : !llvm.ptr -> i64
    llvm.store %zero, %lp : i64, !llvm.ptr
    %failed = arith.cmpi slt, %error, %zero : i64
    cf.cond_br %failed, ^discard, ^check_size
  ^discard:
    llvm.store %zero, %ep : i64, !llvm.ptr
    %warnp = llvm.mlir.addressof @g_out_warned : !llvm.ptr
    %warned = llvm.load %warnp : !llvm.ptr -> i1
    cf.cond_br %warned, ^out(%error : i64), ^warn
  ^warn:
    %message = llvm.mlir.addressof @m_output_memory : !llvm.ptr
    %addr = llvm.ptrtoint %message : !llvm.ptr to i64
    %len = llvm.mlir.constant(51 : i64) : i64
    %stderr = llvm.mlir.constant(2 : i64) : i64
    %printed = llvm.call @write_retry(%stderr, %addr, %len) : (i64,i64,i64) -> i64
    %reported = arith.cmpi eq, %printed, %len : i64
    llvm.store %reported, %warnp : i1, !llvm.ptr
    cf.br ^out(%error : i64)
  ^check_size:
    %empty = arith.cmpi eq, %size, %zero : i64
    cf.cond_br %empty, ^out(%zero : i64), ^write
  ^write:
    %bp = llvm.mlir.addressof @g_out : !llvm.ptr
    %base = llvm.load %bp : !llvm.ptr -> i64
    %written = llvm.call @write_retry(%one, %base, %size) : (i64,i64,i64) -> i64
    %sent = arith.cmpi eq, %written, %size : i64
    cf.cond_br %sent, ^sent, ^short_write
  ^sent:
    %clear = arith.constant false
    %wp = llvm.mlir.addressof @g_out_warned : !llvm.ptr
    llvm.store %clear, %wp : i1, !llvm.ptr
    cf.br ^out(%zero : i64)
  ^short_write:
    %eio = llvm.mlir.constant(-5 : i64) : i64
    cf.br ^out(%eio : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Publish a normal status message, replacing any transient diagnostic text.
  llvm.func @set_status_len(%len: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %lp = llvm.mlir.addressof @g_status_len : !llvm.ptr
    %ownerp = llvm.mlir.addressof @g_lsp_status_bufnr : !llvm.ptr
    llvm.store %len, %lp : i64, !llvm.ptr
    llvm.store %z, %ownerp : i64, !llvm.ptr
    llvm.return %z : i64
  }

  llvm.func @set_status(%src: i64, %len: i64) -> i64 {
    %max = llvm.mlir.constant(511 : i64) : i64
    %too = arith.cmpi ugt, %len, %max : i64
    %n = arith.select %too, %max, %len : i64
    %sp = llvm.mlir.addressof @g_status : !llvm.ptr
    %dst = llvm.load %sp : !llvm.ptr -> i64
    %cp = llvm.call @memcpy(%dst, %src, %n) : (i64,i64,i64) -> i64
    %publish = llvm.call @set_status_len(%n) : (i64) -> i64
    llvm.return %publish : i64
  }

