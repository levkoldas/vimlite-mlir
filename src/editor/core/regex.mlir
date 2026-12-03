// ---------------------------------------------------------------------------
// Compiled byte/regex engine.
//
// The pattern is compiled by a recursive-descent parser into a flat program of
// 24-byte (opcode, a, b) records.  Matching uses Russ Cox's regex virtual
// machine formulation (split/jmp/char/match) with a backtracking DFS and a
// fixed depth and shared work budgets. Backtracking retains support for
// backreferences, and SAVE restores its capture when a path fails.
//
// Opcodes: 1 CHAR 2 ANY 3 CLASS 4 CLASS_NEG 5 BOL 6 EOL
//          7 WORD_BOUNDARY 8 SAVE 9 SPLIT 10 JMP 11 MATCH 12 BACKREF 13 REPEAT
// ---------------------------------------------------------------------------

  llvm.func internal @rx_reserve_program(%need: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %none = llvm.mlir.constant(-1 : i64) : i64
    %pp = llvm.mlir.addressof @g_rx_prog : !llvm.ptr
    %max_bytes = llvm.mlir.constant(98304 : i64) : i64 // 4096 instructions
    %cp = llvm.mlir.addressof @g_rx_prog_cap : !llvm.ptr
    %too_large = arith.cmpi ugt, %need, %max_bytes : i64
    cf.cond_br %too_large, ^fail, ^allocate
  ^allocate:
    %result = llvm.call @ensure_mapping(%pp, %cp, %need) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    %bad = arith.cmpi slt, %result, %z : i64
    cf.cond_br %bad, ^fail, ^ok
  ^fail:
    %ep = llvm.mlir.addressof @g_rx_err : !llvm.ptr
    llvm.store %one, %ep : i64, !llvm.ptr
    llvm.return %none : i64
  ^ok:
    %base = llvm.load %pp : !llvm.ptr -> i64
    llvm.return %base : i64
  }

  llvm.func @rx_emit(%op: i64, %a: i64, %b: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %rec24 = llvm.mlir.constant(24 : i64) : i64
    %lp = llvm.mlir.addressof @g_rx_prog_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %need = arith.addi %len, %rec24 : i64
    %base = llvm.call @rx_reserve_program(%need) : (i64) -> i64
    %failed = arith.cmpi slt, %base, %z : i64
    cf.cond_br %failed, ^out(%base : i64), ^write
  ^write:
    %o8 = llvm.mlir.constant(8 : i64) : i64
    %o16 = llvm.mlir.constant(16 : i64) : i64
    %r = arith.addi %base, %len : i64
    %w0 = llvm.call @st64(%r, %op) : (i64, i64) -> i64
    %pa = arith.addi %r, %o8 : i64
    %w1 = llvm.call @st64(%pa, %a) : (i64, i64) -> i64
    %pb = arith.addi %r, %o16 : i64
    %w2 = llvm.call @st64(%pb, %b) : (i64, i64) -> i64
    llvm.store %need, %lp : i64, !llvm.ptr
    cf.br ^out(%len : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Offsets survive growth of the bytecode mapping while compiling a branch.
  llvm.func @rx_patch(%offset: i64, %field: i64, %value: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %lp = llvm.mlir.addressof @g_rx_prog_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %valid = arith.cmpi ult, %offset, %len : i64
    cf.cond_br %valid, ^patch, ^done
  ^patch:
    %pp = llvm.mlir.addressof @g_rx_prog : !llvm.ptr
    %base = llvm.load %pp : !llvm.ptr -> i64
    %addr = arith.addi %base, %offset : i64
    %at = arith.addi %addr, %field : i64
    %w = llvm.call @st64(%at, %value) : (i64, i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %zero : i64
  }

  llvm.func @rx_pc(%byteoff: i64) -> i64 {
    %rec24 = llvm.mlir.constant(24 : i64) : i64
    %pc = arith.divui %byteoff, %rec24 : i64
    llvm.return %pc : i64
  }

  // Branch operands in an atom target the atom or its one-past-end PC.
  // Other operands (including class indexes and capture slots) are shared.
  llvm.func internal @rx_copy_atom(%start: i64, %end: i64) -> i1 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %rec24 = llvm.mlir.constant(24 : i64) : i64
    %o8 = llvm.mlir.constant(8 : i64) : i64
    %o16 = llvm.mlir.constant(16 : i64) : i64
    %nine = llvm.mlir.constant(9 : i64) : i64
    %ten = llvm.mlir.constant(10 : i64) : i64
    %thirteen = llvm.mlir.constant(13 : i64) : i64
    %no = arith.constant false
    %yes = arith.constant true
    %lp = llvm.mlir.addressof @g_rx_prog_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %size = arith.subi %end, %start : i64
    %need = arith.addi %len, %size : i64
    %base = llvm.call @rx_reserve_program(%need) : (i64) -> i64
    %failed = arith.cmpi slt, %base, %z : i64
    cf.cond_br %failed, ^out(%no : i1), ^prepare
  ^prepare:
    %delta = arith.subi %len, %start : i64
    %pc_delta = llvm.call @rx_pc(%delta) : (i64) -> i64
    cf.br ^loop(%start : i64)
  ^loop(%offset: i64):
    %src = arith.addi %base, %offset : i64
    %dst = arith.addi %src, %delta : i64
    %op = llvm.call @ld64(%src) : (i64) -> i64
    %a_src = arith.addi %src, %o8 : i64
    %b_src = arith.addi %src, %o16 : i64
    %a = llvm.call @ld64(%a_src) : (i64) -> i64
    %b = llvm.call @ld64(%b_src) : (i64) -> i64
    %split = arith.cmpi eq, %op, %nine : i64
    %repeat = arith.cmpi eq, %op, %thirteen : i64
    %jump = arith.cmpi eq, %op, %ten : i64
    %move_b = arith.ori %split, %repeat : i1
    %move_a = arith.ori %move_b, %jump : i1
    %a_moved = arith.addi %a, %pc_delta : i64
    %b_moved = arith.addi %b, %pc_delta : i64
    %new_a = arith.select %move_a, %a_moved, %a : i64
    %new_b = arith.select %move_b, %b_moved, %b : i64
    %a_dst = arith.addi %dst, %o8 : i64
    %b_dst = arith.addi %dst, %o16 : i64
    %w0 = llvm.call @st64(%dst, %op) : (i64,i64) -> i64
    %w1 = llvm.call @st64(%a_dst, %new_a) : (i64,i64) -> i64
    %w2 = llvm.call @st64(%b_dst, %new_b) : (i64,i64) -> i64
    %next = arith.addi %offset, %rec24 : i64
    %more = arith.cmpi ult, %next, %end : i64
    cf.cond_br %more, ^loop(%next : i64), ^done
  ^done:
    llvm.store %need, %lp : i64, !llvm.ptr
    cf.br ^out(%yes : i1)
  ^out(%ok: i1):
    llvm.return %ok : i1
  }

  llvm.func @rx_peek() -> i64 {
    %xp = llvm.mlir.addressof @g_rx_pos : !llvm.ptr
    %pos = llvm.load %xp : !llvm.ptr -> i64
    %byte = llvm.call @rx_byte_at_pattern(%pos) : (i64) -> i64
    llvm.return %byte : i64
  }

  llvm.func @rx_next() -> i64 {
    %eof = llvm.mlir.constant(-1 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %b = llvm.call @rx_peek() : () -> i64
    %has_byte = arith.cmpi ne, %b, %eof : i64
    cf.cond_br %has_byte, ^advance, ^out
  ^advance:
    %xp = llvm.mlir.addressof @g_rx_pos : !llvm.ptr
    %pos = llvm.load %xp : !llvm.ptr -> i64
    %np = arith.addi %pos, %one : i64
    llvm.store %np, %xp : i64, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return %b : i64
  }

  // Patterns are byte spans: NUL is a literal byte, not the end marker.
  llvm.func @rx_byte_at_pattern(%p: i64) -> i64 {
    %eof = llvm.mlir.constant(-1 : i64) : i64
    %pp = llvm.mlir.addressof @g_rx_pat : !llvm.ptr
    %pat = llvm.load %pp : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_rx_pat_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %inside = arith.cmpi ult, %p, %len : i64
    cf.cond_br %inside, ^read, ^end
  ^read:
    %b = llvm.call @load_byte(%pat, %p) : (i64, i64) -> i64
    llvm.return %b : i64
  ^end:
    llvm.return %eof : i64
  }


  // A class uses a 128-bit ASCII bitmap, a span of non-ASCII scalar ranges,
  // and a flag for shorthands that include every non-ASCII input unit.
  llvm.func internal @rx_class_addr(%idx: i64) -> i64 {
    %stride = llvm.mlir.constant(40 : i64) : i64
    %p = llvm.mlir.addressof @g_rx_classes : !llvm.ptr
    %base = llvm.load %p : !llvm.ptr -> i64
    %off = arith.muli %idx, %stride : i64
    %at = arith.addi %base, %off : i64
    llvm.return %at : i64
  }

  llvm.func internal @rx_class_set_byte(%at: i64, %byte: i64) {
    %one = llvm.mlir.constant(1 : i64) : i64
    %seven = llvm.mlir.constant(7 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %b7 = arith.andi %byte, %seven : i64
    %shift = arith.shli %one, %b7 : i64
    %idx8 = arith.shrui %byte, %three : i64
    %bits = llvm.call @load_byte(%at, %idx8) : (i64,i64) -> i64
    %updated = arith.ori %bits, %shift : i64
    %st = llvm.call @store_byte(%at, %idx8, %updated) : (i64,i64,i64) -> i64
    llvm.return
  }

  llvm.func @udiv8(%v: i64) -> i64 {
    %three = llvm.mlir.constant(3 : i64) : i64
    %r = arith.shrui %v, %three : i64
    llvm.return %r : i64
  }

  llvm.func @rx_class_bump() -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %stride = llvm.mlir.constant(40 : i64) : i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    %none = llvm.mlir.constant(-1 : i64) : i64
    %cp = llvm.mlir.addressof @g_rx_classes : !llvm.ptr
    %cap = llvm.mlir.addressof @g_rx_classes_cap : !llvm.ptr
    %np = llvm.mlir.addressof @g_rx_class_count : !llvm.ptr
    %n = llvm.load %np : !llvm.ptr -> i64
    %nn = arith.addi %n, %one : i64
    %off = arith.muli %nn, %stride : i64
    %er = llvm.call @ensure_mapping(%cp, %cap, %off) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    %bad = arith.cmpi slt, %er, %zero : i64
    cf.cond_br %bad, ^failure, ^available
  ^available:
    llvm.store %nn, %np : i64, !llvm.ptr
    %at = llvm.call @rx_class_addr(%n) : (i64) -> i64
    %one_slot = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %clear_lo = llvm.call @store_u64(%at, %zero, %zero) : (i64,i64,i64) -> i64
    %clear_hi = llvm.call @store_u64(%at, %one_slot, %zero) : (i64,i64,i64) -> i64
    %lp = llvm.mlir.addressof @g_rx_ranges_len : !llvm.ptr
    %used = llvm.load %lp : !llvm.ptr -> i64
    %start = llvm.call @store_u64(%at, %two, %used) : (i64,i64,i64) -> i64
    %end = llvm.call @store_u64(%at, %three, %used) : (i64,i64,i64) -> i64
    %all = llvm.call @store_u64(%at, %four, %zero) : (i64,i64,i64) -> i64
    llvm.return %n : i64
  ^failure:
    llvm.return %none : i64
  }

  llvm.mlir.global internal @g_rx_ranges(0 : i64) : i64
  llvm.mlir.global internal @g_rx_ranges_cap(0 : i64) : i64
  llvm.mlir.global internal @g_rx_ranges_len(0 : i64) : i64

  llvm.func internal @rx_class_add(%idx: i64, %lo: i64, %hi: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %last_ascii = llvm.mlir.constant(127 : i64) : i64
    %first_nonascii = llvm.mlir.constant(128 : i64) : i64
    %yes = arith.constant true
    %no = arith.constant false
    %at = llvm.call @rx_class_addr(%idx) : (i64) -> i64
    %last = arith.minui %hi, %last_ascii : i64
    cf.br ^ascii(%lo : i64)
  ^ascii(%code: i64):
    %in_ascii = arith.cmpi ule, %code, %last : i64
    cf.cond_br %in_ascii, ^set, ^range_check
  ^set:
    llvm.call @rx_class_set_byte(%at, %code) : (i64,i64) -> ()
    %next = arith.addi %code, %one : i64
    cf.br ^ascii(%next : i64)
  ^range_check:
    %nonascii = arith.cmpi ugt, %hi, %last_ascii : i64
    cf.cond_br %nonascii, ^reserve, ^out(%yes : i1)
  ^reserve:
    %lp = llvm.mlir.addressof @g_rx_ranges_len : !llvm.ptr
    %rp = llvm.mlir.addressof @g_rx_ranges : !llvm.ptr
    %rc = llvm.mlir.addressof @g_rx_ranges_cap : !llvm.ptr
    %used = llvm.load %lp : !llvm.ptr -> i64
    %need = arith.addi %used, %eight : i64
    %result = llvm.call @ensure_mapping(%rp, %rc, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %result, %zero : i64
    cf.cond_br %failed, ^out(%no : i1), ^write
  ^write:
    %base = llvm.load %rp : !llvm.ptr -> i64
    %address = arith.addi %base, %used : i64
    %ptr = llvm.inttoptr %address : i64 to !llvm.ptr
    %nonascii_lo = arith.maxui %lo, %first_nonascii : i64
    %low = arith.trunci %nonascii_lo : i64 to i32
    %high = arith.trunci %hi : i64 to i32
    %hi_ptr = llvm.getelementptr %ptr[%one] : (!llvm.ptr,i64) -> !llvm.ptr,i32
    llvm.store %low, %ptr : i32, !llvm.ptr
    llvm.store %high, %hi_ptr : i32, !llvm.ptr
    llvm.store %need, %lp : i64, !llvm.ptr
    %end = llvm.call @store_u64(%at, %three, %need) : (i64,i64,i64) -> i64
    cf.br ^out(%yes : i1)
  ^out(%ok: i1):
    llvm.return %ok : i1
  }

  // 1 d, 2 w, 3 s, 4 D, 5 W, 6 S. A zero kind is a literal escape.
  llvm.func internal @rx_shorthand_kind(%b: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %five = llvm.mlir.constant(5 : i64) : i64
    %six = llvm.mlir.constant(6 : i64) : i64
    cf.switch %b : i64, [
      default: ^out(%zero : i64),
      100: ^out(%one : i64), 119: ^out(%two : i64), 115: ^out(%three : i64),
      68: ^out(%four : i64), 87: ^out(%five : i64), 83: ^out(%six : i64)
    ]
  ^out(%kind: i64):
    llvm.return %kind : i64
  }

  // Union precomputed ASCII bitsets. Non-ASCII follows the editor's word-byte
  // convention: it is a word unit, not a digit or whitespace.
  llvm.func internal @rx_class_shorthand(%idx: i64, %kind: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %six = llvm.mlir.constant(6 : i64) : i64
    %all_bits = llvm.mlir.constant(-1 : i64) : i64
    %digits = llvm.mlir.constant(0x03ff000000000000 : i64) : i64
    %word_high = llvm.mlir.constant(0x07fffffe87fffffe : i64) : i64
    %space = llvm.mlir.constant(0x0000000100003e00 : i64) : i64
    %neg = arith.cmpi uge, %kind, %four : i64
    %unnegated = arith.subi %kind, %three : i64
    %base_kind = arith.select %neg, %unnegated, %kind : i64
    %is_space = arith.cmpi eq, %base_kind, %three : i64
    %is_word = arith.cmpi eq, %base_kind, %two : i64
    %lo = arith.select %is_space, %space, %digits : i64
    %hi = arith.select %is_word, %word_high, %zero : i64
    %flip = arith.select %neg, %all_bits, %zero : i64
    %lo_mask = arith.xori %lo, %flip : i64
    %hi_mask = arith.xori %hi, %flip : i64
    %at = llvm.call @rx_class_addr(%idx) : (i64) -> i64
    %old_lo = llvm.call @load_u64(%at, %zero) : (i64,i64) -> i64
    %old_hi = llvm.call @load_u64(%at, %one) : (i64,i64) -> i64
    %new_lo = arith.ori %old_lo, %lo_mask : i64
    %new_hi = arith.ori %old_hi, %hi_mask : i64
    %store_lo = llvm.call @store_u64(%at, %zero, %new_lo) : (i64,i64,i64) -> i64
    %store_hi = llvm.call @store_u64(%at, %one, %new_hi) : (i64,i64,i64) -> i64
    %unicode_word = arith.cmpi eq, %kind, %two : i64
    %unicode_nondigit = arith.cmpi eq, %kind, %four : i64
    %unicode_nonspace = arith.cmpi eq, %kind, %six : i64
    %non_digit_or_space = arith.ori %unicode_nondigit, %unicode_nonspace : i1
    %unicode = arith.ori %unicode_word, %non_digit_or_space : i1
    cf.cond_br %unicode, ^include_non_ascii, ^out
  ^include_non_ascii:
    %all = llvm.call @store_u64(%at, %four, %one) : (i64,i64,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return
  }

  llvm.func internal @rx_class_scalar(%byte: i64, %escaped: i1) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %bad = llvm.mlir.constant(-1 : i64) : i64
    %ascii_limit = llvm.mlir.constant(128 : i64) : i64
    %at_end = arith.cmpi eq, %byte, %bad : i64
    cf.cond_br %at_end, ^out(%bad : i64), ^classify
  ^classify:
    %ascii = arith.cmpi ult, %byte, %ascii_limit : i64
    cf.cond_br %ascii, ^ascii, ^decode
  ^ascii:
    cf.cond_br %escaped, ^control, ^out(%byte : i64)
  ^control:
    %tab = llvm.mlir.constant(9 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %cr = llvm.mlir.constant(13 : i64) : i64
    cf.switch %byte : i64, [
      default: ^out(%byte : i64),
      116: ^out(%tab : i64), 110: ^out(%lf : i64), 114: ^out(%cr : i64)
    ]
  ^decode:
    %pp = llvm.mlir.addressof @g_rx_pat : !llvm.ptr
    %lp = llvm.mlir.addressof @g_rx_pat_len : !llvm.ptr
    %xp = llvm.mlir.addressof @g_rx_pos : !llvm.ptr
    %buf = llvm.load %pp : !llvm.ptr -> i64
    %len = llvm.load %lp : !llvm.ptr -> i64
    %pos = llvm.load %xp : !llvm.ptr -> i64
    %start = arith.subi %pos, %one : i64
    %ptr = arith.addi %buf, %start : i64
    %avail = arith.subi %len, %start : i64
    %decoded = llvm.call @utf8_decode(%ptr, %avail) : (i64,i64) -> !llvm.struct<(i64,i64)>
    %cp = llvm.extractvalue %decoded[0] : !llvm.struct<(i64,i64)>
    %width = llvm.extractvalue %decoded[1] : !llvm.struct<(i64,i64)>
    %next = arith.addi %start, %width : i64
    llvm.store %next, %xp : i64, !llvm.ptr
    cf.br ^out(%cp : i64)
  ^out(%value: i64):
    llvm.return %value : i64
  }

  llvm.func internal @rx_pattern_scalar_end(%pos: i64, %byte: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %ascii_limit = llvm.mlir.constant(128 : i64) : i64
    // A missing byte after a trailing escape also needs no UTF-8 decode.
    %single = arith.cmpi slt, %byte, %ascii_limit : i64
    cf.cond_br %single, ^end(%one : i64), ^decode
  ^decode:
    %pp = llvm.mlir.addressof @g_rx_pat : !llvm.ptr
    %pat = llvm.load %pp : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_rx_pat_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %width = llvm.call @rx_utf8_width(%pat, %pos, %len) : (i64,i64,i64) -> i64
    cf.br ^end(%width : i64)
  ^end(%width_at_pos: i64):
    %next = arith.addi %pos, %width_at_pos : i64
    llvm.return %next : i64
  }

  // Emit one scalar atom as its byte sequence so a quantifier wraps all bytes.
  llvm.func internal @rx_emit_literal(%byte: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %ascii_limit = llvm.mlir.constant(128 : i64) : i64
    %ascii = arith.cmpi ult, %byte, %ascii_limit : i64
    cf.cond_br %ascii, ^ascii_literal, ^scalar
  ^ascii_literal:
    %ascii_atom = llvm.call @rx_emit(%one, %byte, %zero) : (i64,i64,i64) -> i64
    cf.br ^done(%ascii_atom : i64)
  ^scalar:
    %xp = llvm.mlir.addressof @g_rx_pos : !llvm.ptr
    %pos = llvm.load %xp : !llvm.ptr -> i64
    %lead = arith.subi %pos, %one : i64
    %end = llvm.call @rx_pattern_scalar_end(%lead, %byte) : (i64,i64) -> i64
    llvm.store %end, %xp : i64, !llvm.ptr
    %malformed = arith.cmpi eq, %end, %pos : i64
    %raw = arith.extui %malformed : i1 to i64
    %start = llvm.call @rx_emit(%one, %byte, %raw) : (i64,i64,i64) -> i64
    cf.br ^loop(%pos : i64)
  ^loop(%i: i64):
    %more = arith.cmpi ult, %i, %end : i64
    cf.cond_br %more, ^emit, ^done(%start : i64)
  ^emit:
    %b = llvm.call @rx_byte_at_pattern(%i) : (i64) -> i64
    %next = llvm.call @rx_emit(%one, %b, %zero) : (i64,i64,i64) -> i64
    %j = arith.addi %i, %one : i64
    cf.br ^loop(%j : i64)
  ^done(%atom: i64):
    llvm.return %atom : i64
  }

// Index just past the next atom, used to detect a following quantifier.
  llvm.func @rx_atom_end() -> i64 {
    %xp = llvm.mlir.addressof @g_rx_pos : !llvm.ptr
    %p0 = llvm.load %xp : !llvm.ptr -> i64
    %b = llvm.call @rx_byte_at_pattern(%p0) : (i64) -> i64
    %eof = llvm.mlir.constant(-1 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %bs = llvm.mlir.constant(92 : i64) : i64
    %lb = llvm.mlir.constant(91 : i64) : i64
    %lp = llvm.mlir.constant(40 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %rp = llvm.mlir.constant(41 : i64) : i64
    %e = arith.cmpi eq, %b, %bs : i64
    cf.cond_br %e, ^escape(%p0 : i64), ^classchk
  ^escape(%ep0: i64):
    %escaped = arith.addi %ep0, %one : i64
    %lead = llvm.call @rx_byte_at_pattern(%escaped) : (i64) -> i64
    %end = llvm.call @rx_pattern_scalar_end(%escaped, %lead) : (i64,i64) -> i64
    llvm.return %end : i64
  ^classchk:
    %cl = arith.cmpi eq, %b, %lb : i64
    cf.cond_br %cl, ^class(%p0 : i64), ^groupchk
  ^groupchk:
    %gr = arith.cmpi eq, %b, %lp : i64
    cf.cond_br %gr, ^group(%p0 : i64), ^plain
  ^plain:
    %plain_end = llvm.call @rx_pattern_scalar_end(%p0, %b) : (i64,i64) -> i64
    llvm.return %plain_end : i64
  ^class(%cp0: i64):
    %close = llvm.call @rx_skip_class(%cp0) : (i64) -> i64
    %after_class = arith.addi %close, %one : i64
    llvm.return %after_class : i64
  ^group(%gp0: i64):
    %gq = arith.addi %gp0, %one : i64
    cf.br ^gloop(%gq, %one : i64, i64)
  ^gloop(%gi: i64, %gd: i64):
    %gc = llvm.call @rx_byte_at_pattern(%gi) : (i64) -> i64
    %gend = arith.cmpi eq, %gc, %eof : i64
    cf.cond_br %gend, ^gret(%gi : i64), ^gbody(%gi, %gd : i64, i64)
  ^gbody(%gj: i64, %gd2: i64):
    %gjj = llvm.call @rx_byte_at_pattern(%gj) : (i64) -> i64
    %gesc = arith.cmpi eq, %gjj, %bs : i64
    cf.cond_br %gesc, ^gskip(%gj, %gd2 : i64, i64), ^gclasschk
  ^gskip(%gsj: i64, %gd3: i64):
    %gjn = arith.addi %gsj, %two : i64
    cf.br ^gloop(%gjn, %gd3 : i64, i64)
  ^gclasschk:
    %glb = arith.cmpi eq, %gjj, %lb : i64
    cf.cond_br %glb, ^gfindclass(%gj, %gd2 : i64, i64), ^gparenchk
  ^gfindclass(%gj4: i64, %gd4: i64):
    %gk = llvm.call @rx_skip_class(%gj4) : (i64) -> i64
    cf.br ^gloop(%gk, %gd4 : i64, i64)
  ^gparenchk:
    %glp = arith.cmpi eq, %gjj, %lp : i64
    %grp = arith.cmpi eq, %gjj, %rp : i64
    cf.cond_br %glp, ^gopen(%gj, %gd2 : i64, i64), ^grchck(%gj, %gd2, %grp : i64, i64, i1)
  ^gopen(%gj5: i64, %gd5: i64):
    %gdn = arith.addi %gd5, %one : i64
    %gjn2 = arith.addi %gj5, %one : i64
    cf.br ^gloop(%gjn2, %gdn : i64, i64)
  ^grchck(%gj6: i64, %gd6: i64, %grr: i1):
    cf.cond_br %grr, ^grclose(%gj6, %gd6 : i64, i64), ^ginc(%gj6, %gd6 : i64, i64)
  ^grclose(%gj7: i64, %gd7: i64):
    %glast = arith.cmpi eq, %gd7, %one : i64
    cf.cond_br %glast, ^gret(%gj7 : i64), ^gdec(%gj7, %gd7 : i64, i64)
  ^gdec(%gj8: i64, %gd8: i64):
    %gdn2 = arith.subi %gd8, %one : i64
    %gjn3 = arith.addi %gj8, %one : i64
    cf.br ^gloop(%gjn3, %gdn2 : i64, i64)
  ^ginc(%gj9: i64, %gd9: i64):
    %gjn4 = arith.addi %gj9, %one : i64
    cf.br ^gloop(%gjn4, %gd9 : i64, i64)
  ^gret(%gr2: i64):
    %gafter = arith.addi %gr2, %one : i64
    llvm.return %gafter : i64
  }

  llvm.func @rx_skip_class(%p: i64) -> i64 {
    %eof = llvm.mlir.constant(-1 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two2 = llvm.mlir.constant(2 : i64) : i64
    %bs2 = llvm.mlir.constant(92 : i64) : i64
    %rb2 = llvm.mlir.constant(93 : i64) : i64
    %q = arith.addi %p, %one : i64
    %caret = llvm.mlir.constant(94 : i64) : i64
    %first = llvm.call @rx_byte_at_pattern(%q) : (i64) -> i64
    %negated = arith.cmpi eq, %first, %caret : i64
    %prefix = arith.extui %negated : i1 to i64
    %start = arith.addi %q, %prefix : i64
    %first_item = llvm.call @rx_byte_at_pattern(%start) : (i64) -> i64
    %literal_close = arith.cmpi eq, %first_item, %rb2 : i64
    %skip_first = arith.extui %literal_close : i1 to i64
    %body = arith.addi %start, %skip_first : i64
    cf.br ^loop(%body : i64)
  ^loop(%i: i64):
    %c = llvm.call @rx_byte_at_pattern(%i) : (i64) -> i64
    %endc = arith.cmpi eq, %c, %eof : i64
    cf.cond_br %endc, ^out(%i : i64), ^body
  ^body:
    %isesc = arith.cmpi eq, %c, %bs2 : i64
    cf.cond_br %isesc, ^skip(%i : i64), ^closechk
  ^skip(%j2: i64):
    %jn = arith.addi %j2, %two2 : i64
    cf.br ^loop(%jn : i64)
  ^closechk:
    %isclose = arith.cmpi eq, %c, %rb2 : i64
    cf.cond_br %isclose, ^out(%i : i64), ^inc(%i : i64)
  ^inc(%j3: i64):
    %jn2 = arith.addi %j3, %one : i64
    cf.br ^loop(%jn2 : i64)
  ^out(%r: i64):
    llvm.return %r : i64
  }

// Number of top-level alternations in the current group.
  llvm.func @rx_count_alts() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %eof = llvm.mlir.constant(-1 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two2 = llvm.mlir.constant(2 : i64) : i64
    %bs2 = llvm.mlir.constant(92 : i64) : i64
    %lb2 = llvm.mlir.constant(91 : i64) : i64
    %lp2 = llvm.mlir.constant(40 : i64) : i64
    %rp2 = llvm.mlir.constant(41 : i64) : i64
    %bar = llvm.mlir.constant(124 : i64) : i64
    %xp = llvm.mlir.addressof @g_rx_pos : !llvm.ptr
    %p0 = llvm.load %xp : !llvm.ptr -> i64
    cf.br ^loop(%p0, %z, %z : i64, i64, i64)
  ^loop(%p: i64, %depth: i64, %count: i64):
    %b = llvm.call @rx_byte_at_pattern(%p) : (i64) -> i64
    %endc = arith.cmpi eq, %b, %eof : i64
    cf.cond_br %endc, ^out(%count : i64), ^body(%p, %depth, %count : i64, i64, i64)
  ^body(%q: i64, %d: i64, %n: i64):
    %isesc = arith.cmpi eq, %b, %bs2 : i64
    cf.cond_br %isesc, ^skip(%q, %d, %n : i64, i64, i64), ^nextchk
  ^skip(%q2: i64, %d2: i64, %n2: i64):
    %jn = arith.addi %q2, %two2 : i64
    cf.br ^loop(%jn, %d2, %n2 : i64, i64, i64)
  ^nextchk:
    %iscl = arith.cmpi eq, %b, %lb2 : i64
    cf.cond_br %iscl, ^cls(%q, %d, %n : i64, i64, i64), ^parenchk
  ^cls(%q3: i64, %d3: i64, %n3: i64):
    %k = llvm.call @rx_skip_class(%q3) : (i64) -> i64
    cf.br ^loop(%k, %d3, %n3 : i64, i64, i64)
  ^parenchk:
    %isl = arith.cmpi eq, %b, %lp2 : i64
    %isr = arith.cmpi eq, %b, %rp2 : i64
    cf.cond_br %isl, ^open(%q, %d, %n : i64, i64, i64), ^rchk(%q, %d, %n, %isr : i64, i64, i64, i1)
  ^open(%q4: i64, %d4: i64, %n4: i64):
    %dn = arith.addi %d4, %one : i64
    %jn2 = arith.addi %q4, %one : i64
    cf.br ^loop(%jn2, %dn, %n4 : i64, i64, i64)
  ^rchk(%q5: i64, %d5: i64, %n5: i64, %isrflag: i1):
    cf.cond_br %isrflag, ^rclose(%q5, %d5, %n5 : i64, i64, i64), ^blochk
  ^rclose(%q6: i64, %d6: i64, %n6: i64):
    %zerodepth = arith.cmpi eq, %d6, %z : i64
    cf.cond_br %zerodepth, ^out(%n6 : i64), ^rdec(%q6, %d6, %n6 : i64, i64, i64)
  ^rdec(%q7: i64, %d7: i64, %n7: i64):
    %dn2 = arith.subi %d7, %one : i64
    %jn3 = arith.addi %q7, %one : i64
    cf.br ^loop(%jn3, %dn2, %n7 : i64, i64, i64)
  ^blochk:
    %isbar = arith.cmpi eq, %b, %bar : i64
    %top = arith.cmpi eq, %d5, %z : i64
    %both = arith.andi %isbar, %top : i1
    %nn = arith.select %both, %one, %z : i64
    %n8 = arith.addi %n5, %nn : i64
    %jn4 = arith.addi %q5, %one : i64
    cf.br ^loop(%jn4, %d5, %n8 : i64, i64, i64)
  ^out(%r: i64):
    llvm.return %r : i64
  }

  llvm.func @rx_decimal(%p: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %d0 = llvm.mlir.constant(48 : i64) : i64
    %d9 = llvm.mlir.constant(57 : i64) : i64
    %overflow = llvm.mlir.constant(1025 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    cf.br ^loop(%p, %z : i64, i64)
  ^loop(%q: i64, %v: i64):
    %c = llvm.call @rx_byte_at_pattern(%q) : (i64) -> i64
    %lo = arith.cmpi uge, %c, %d0 : i64
    %hi = arith.cmpi ule, %c, %d9 : i64
    %dig = arith.andi %lo, %hi : i1
    cf.cond_br %dig, ^body(%q, %v : i64, i64), ^out(%q, %v : i64, i64)
  ^body(%r: i64, %acc: i64):
    %c2 = llvm.call @rx_byte_at_pattern(%r) : (i64) -> i64
    %digit = arith.subi %c2, %d0 : i64
    %ten = llvm.mlir.constant(10 : i64) : i64
    %mul = arith.muli %acc, %ten : i64
    %nv = arith.addi %mul, %digit : i64
    %nq = arith.addi %r, %one : i64
    %bounded = arith.minui %nv, %overflow : i64
    cf.br ^loop(%nq, %bounded : i64, i64)
  ^out(%endp: i64, %value: i64):
    %ep = llvm.mlir.addressof @g_rx_num_end : !llvm.ptr
    llvm.store %endp, %ep : i64, !llvm.ptr
    llvm.return %value : i64
  }

  llvm.func @rx_parse_atom() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %eof = llvm.mlir.constant(-1 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two2 = llvm.mlir.constant(2 : i64) : i64
    %bs2 = llvm.mlir.constant(92 : i64) : i64
    %rb2 = llvm.mlir.constant(93 : i64) : i64
    %rp2 = llvm.mlir.constant(41 : i64) : i64
    %caret = llvm.mlir.constant(94 : i64) : i64
    %nine = llvm.mlir.constant(9 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %five = llvm.mlir.constant(5 : i64) : i64
    %six = llvm.mlir.constant(6 : i64) : i64
    %seven = llvm.mlir.constant(7 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %twelve = llvm.mlir.constant(12 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %d0 = llvm.mlir.constant(48 : i64) : i64
    %b98 = llvm.mlir.constant(98 : i64) : i64
    %b66 = llvm.mlir.constant(66 : i64) : i64
    %bn = llvm.mlir.constant(110 : i64) : i64
    %bt = llvm.mlir.constant(116 : i64) : i64
    %br = llvm.mlir.constant(114 : i64) : i64
    %nl = llvm.mlir.constant(10 : i64) : i64
    %tab = llvm.mlir.constant(9 : i64) : i64
    %cr = llvm.mlir.constant(13 : i64) : i64
    %b = llvm.call @rx_next() : () -> i64
    cf.switch %b : i64, [
      default: ^literal, 40: ^group, 91: ^class, 46: ^any,
      94: ^bol, 36: ^eol, 92: ^escape, 42: ^err,
      43: ^err, 63: ^err, 123: ^err
    ]
  ^group:
    %gp = llvm.mlir.addressof @g_rx_group : !llvm.ptr
    %g = llvm.load %gp : !llvm.ptr -> i64
    %gn = arith.addi %g, %one : i64
    llvm.store %gn, %gp : i64, !llvm.ptr
    %le9 = arith.cmpi ule, %gn, %nine : i64
    cf.cond_br %le9, ^saveopen, ^bodygrp
  ^saveopen:
    %slot = arith.muli %gn, %two2 : i64
    %so = llvm.call @rx_emit(%eight, %slot, %z) : (i64, i64, i64) -> i64
    cf.br ^bodygrp
  ^bodygrp:
    %depthp = llvm.mlir.addressof @g_rx_parse_depth : !llvm.ptr
    %saved_depth = llvm.load %depthp : !llvm.ptr -> i64
    %max_depth = llvm.mlir.constant(128 : i64) : i64
    %can_nest = arith.cmpi ult, %saved_depth, %max_depth : i64
    cf.cond_br %can_nest, ^nested, ^err
  ^nested:
    %nested_depth = arith.addi %saved_depth, %one : i64
    llvm.store %nested_depth, %depthp : i64, !llvm.ptr
    %start = llvm.call @rx_parse_alt() : () -> i64
    llvm.store %saved_depth, %depthp : i64, !llvm.ptr
    %close = llvm.call @rx_next() : () -> i64
    %ok = arith.cmpi eq, %close, %rp2 : i64
    cf.cond_br %ok, ^saveclose, ^err
  ^saveclose:
    %le9b = arith.cmpi ule, %gn, %nine : i64
    cf.cond_br %le9b, ^doclose, ^retgrp
  ^doclose:
    %slot2 = arith.muli %gn, %two2 : i64
    %slot1 = arith.addi %slot2, %one : i64
    %sc = llvm.call @rx_emit(%eight, %slot1, %z) : (i64, i64, i64) -> i64
    cf.br ^retgrp
  ^retgrp:
    llvm.return %start : i64
  ^any:
    %r = llvm.call @rx_emit(%two, %z, %z) : (i64, i64, i64) -> i64
    llvm.return %r : i64
  ^bol:
    %r2 = llvm.call @rx_emit(%five, %z, %z) : (i64, i64, i64) -> i64
    llvm.return %r2 : i64
  ^eol:
    %r3 = llvm.call @rx_emit(%six, %z, %z) : (i64, i64, i64) -> i64
    llvm.return %r3 : i64
  ^literal:
    %r4 = llvm.call @rx_emit_literal(%b) : (i64) -> i64
    llvm.return %r4 : i64
  ^escape:
    %c = llvm.call @rx_next() : () -> i64
    %missing_escape = arith.cmpi eq, %c, %eof : i64
    cf.cond_br %missing_escape, ^err, ^escbody(%c : i64)
  ^escbody(%e: i64):
    %c1 = llvm.mlir.constant(49 : i64) : i64
    %c9 = llvm.mlir.constant(57 : i64) : i64
    %ge = arith.cmpi uge, %e, %c1 : i64
    %le = arith.cmpi ule, %e, %c9 : i64
    %isref = arith.andi %ge, %le : i1
    cf.cond_br %isref, ^backref(%e : i64), ^wordb
  ^backref(%er: i64):
    %refslot = arith.subi %er, %d0 : i64
    %rb2x = llvm.call @rx_emit(%twelve, %refslot, %z) : (i64, i64, i64) -> i64
    llvm.return %rb2x : i64
  ^wordb:
    %isbb = arith.cmpi eq, %e, %b98 : i64
    %isbbu = arith.cmpi eq, %e, %b66 : i64
    %anyb = arith.ori %isbb, %isbbu : i1
    %posval = arith.select %isbb, %one, %z : i64
    cf.cond_br %anyb, ^boundary(%posval : i64), ^shorthands
  ^boundary(%positive: i64):
    %rb3 = llvm.call @rx_emit(%seven, %positive, %z) : (i64, i64, i64) -> i64
    llvm.return %rb3 : i64
  ^shorthands:
    %kind = llvm.call @rx_shorthand_kind(%e) : (i64) -> i64
    %has_kind = arith.cmpi ne, %kind, %z : i64
    cf.cond_br %has_kind, ^shclass, ^litbody
  ^shclass:
    %idx = llvm.call @rx_class_bump() : () -> i64
    %class_failed = arith.cmpi slt, %idx, %z : i64
    cf.cond_br %class_failed, ^err, ^shclass_fill
  ^shclass_fill:
    llvm.call @rx_class_shorthand(%idx, %kind) : (i64,i64) -> ()
    %op = llvm.mlir.constant(3 : i64) : i64
    %r5 = llvm.call @rx_emit(%op, %idx, %z) : (i64, i64, i64) -> i64
    llvm.return %r5 : i64
  ^litbody:
    %isn = arith.cmpi eq, %e, %bn : i64
    %ist = arith.cmpi eq, %e, %bt : i64
    %isr = arith.cmpi eq, %e, %br : i64
    %valnl = arith.select %isn, %nl, %e : i64
    %valtab = arith.select %ist, %tab, %valnl : i64
    %valcr = arith.select %isr, %cr, %valtab : i64
    %r6 = llvm.call @rx_emit_literal(%valcr) : (i64) -> i64
    llvm.return %r6 : i64
  ^class:
    %idx2 = llvm.call @rx_class_bump() : () -> i64
    %alloc_failed = arith.cmpi slt, %idx2, %z : i64
    cf.cond_br %alloc_failed, ^err, ^class_begin
  ^class_begin:
    %first = llvm.call @rx_peek() : () -> i64
    %iscar = arith.cmpi eq, %first, %caret : i64
    %no_item = arith.constant false
    %has_item = arith.constant true
    cf.cond_br %iscar, ^consumeneg, ^cloop(%no_item : i1)
  ^consumeneg:
    %adv = llvm.call @rx_next() : () -> i64
    cf.br ^cloop(%no_item : i1)
  ^cloop(%nonempty_class: i1):
    %cc = llvm.call @rx_next() : () -> i64
    %missing_close = arith.cmpi eq, %cc, %eof : i64
    cf.cond_br %missing_close, ^err, ^ccheck
  ^ccheck:
    %isc2 = arith.cmpi eq, %cc, %rb2 : i64
    %closes_class = arith.andi %isc2, %nonempty_class : i1
    cf.cond_br %closes_class, ^cemit(%idx2, %iscar : i64, i1), ^cescchk
  ^cescchk:
    %isesc2 = arith.cmpi eq, %cc, %bs2 : i64
    %no_escape = arith.constant false
    cf.cond_br %isesc2, ^cshort, ^class_scalar(%cc, %no_escape : i64,i1)
  ^cshort:
    %sh = llvm.call @rx_next() : () -> i64
    %sh_kind = llvm.call @rx_shorthand_kind(%sh) : (i64) -> i64
    %short = arith.cmpi ne, %sh_kind, %z : i64
    %escaped = arith.constant true
    cf.cond_br %short, ^crangechk(%z, %sh_kind : i64,i64), ^class_scalar(%sh, %escaped : i64,i1)
  ^class_scalar(%byte: i64, %was_escaped: i1):
    %scalar = llvm.call @rx_class_scalar(%byte, %was_escaped) : (i64,i1) -> i64
    %scalar_valid = arith.cmpi sge, %scalar, %z : i64
    cf.cond_br %scalar_valid, ^crangechk(%scalar, %z : i64,i64), ^err
  ^crangechk(%item: i64, %item_kind: i64):
    %dash = llvm.mlir.constant(45 : i64) : i64
    %nx = llvm.call @rx_peek() : () -> i64
    %isdash = arith.cmpi eq, %nx, %dash : i64
    %is_shorthand = arith.cmpi ne, %item_kind, %z : i64
    cf.cond_br %isdash, ^dash_end, ^single_item
  ^dash_end:
    %xp = llvm.mlir.addressof @g_rx_pos : !llvm.ptr
    %dash_offset = llvm.load %xp : !llvm.ptr -> i64
    %after_offset = arith.addi %dash_offset, %one : i64
    %afterdash = llvm.call @rx_byte_at_pattern(%after_offset) : (i64) -> i64
    %notclose = arith.cmpi ne, %afterdash, %rb2 : i64
    cf.cond_br %notclose, ^range_start, ^single_item
  ^single_item:
    cf.cond_br %is_shorthand, ^cfill, ^cset(%item : i64)
  ^cfill:
    llvm.call @rx_class_shorthand(%idx2, %item_kind) : (i64,i64) -> ()
    cf.br ^cloop(%has_item : i1)
  ^range_start:
    cf.cond_br %is_shorthand, ^err, ^dorange
  ^dorange:
    %ad = llvm.call @rx_next() : () -> i64
    %hi_byte = llvm.call @rx_next() : () -> i64
    %has_escape = arith.cmpi eq, %hi_byte, %bs2 : i64
    cf.cond_br %has_escape, ^range_escape, ^range_end(%hi_byte, %no_escape : i64,i1)
  ^range_escape:
    %literal_end = llvm.call @rx_next() : () -> i64
    %end_kind = llvm.call @rx_shorthand_kind(%literal_end) : (i64) -> i64
    %literal_only = arith.cmpi eq, %end_kind, %z : i64
    %end_escaped = arith.constant true
    cf.cond_br %literal_only, ^range_end(%literal_end, %end_escaped : i64,i1), ^err
  ^range_end(%endpoint: i64, %endpoint_escaped: i1):
    %hi = llvm.call @rx_class_scalar(%endpoint, %endpoint_escaped) : (i64,i1) -> i64
    %ordered = arith.cmpi sle, %item, %hi : i64
    cf.cond_br %ordered, ^cset(%hi : i64), ^err
  ^cset(%upper: i64):
    %written = llvm.call @rx_class_add(%idx2, %item, %upper) : (i64,i64,i64) -> i1
    cf.cond_br %written, ^cloop(%has_item : i1), ^err
  ^cemit(%idx3: i64, %negc: i1):
    %opc = arith.select %negc, %four, %three : i64
    %rc = llvm.call @rx_emit(%opc, %idx3, %z) : (i64, i64, i64) -> i64
    llvm.return %rc : i64
  ^err:
    %ep = llvm.mlir.addressof @g_rx_err : !llvm.ptr
    llvm.store %one, %ep : i64, !llvm.ptr
    llvm.return %z : i64
  }


  llvm.func @rx_parse_seq() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %eof = llvm.mlir.constant(-1 : i64) : i64
    %first = llvm.call @rx_peek() : () -> i64
    %none = arith.cmpi eq, %first, %eof : i64
    cf.cond_br %none, ^empty, ^loop
  ^empty:
    %pl = llvm.mlir.addressof @g_rx_prog_len : !llvm.ptr
    %v = llvm.load %pl : !llvm.ptr -> i64
    llvm.return %v : i64
  ^loop:
    %xp = llvm.mlir.addressof @g_rx_pos : !llvm.ptr
    %plstart = llvm.mlir.addressof @g_rx_prog_len : !llvm.ptr
    %startpos = llvm.load %xp : !llvm.ptr -> i64
    %startpc = llvm.load %plstart : !llvm.ptr -> i64
    cf.br ^step
  ^step:
    %c = llvm.call @rx_peek() : () -> i64
    %at_end = arith.cmpi eq, %c, %eof : i64
    %barc = llvm.mlir.constant(124 : i64) : i64
    %rp2c = llvm.mlir.constant(41 : i64) : i64
    %isbar = arith.cmpi eq, %c, %barc : i64
    %isrp = arith.cmpi eq, %c, %rp2c : i64
    %stop1 = arith.ori %at_end, %isbar : i1
    %stop = arith.ori %stop1, %isrp : i1
    cf.cond_br %stop, ^done, ^piece
  ^piece:
    %r = llvm.call @rx_parse_piece() : () -> i64
    %ep = llvm.mlir.addressof @g_rx_err : !llvm.ptr
    %err = llvm.load %ep : !llvm.ptr -> i64
    %bad = arith.cmpi ne, %err, %z : i64
    cf.cond_br %bad, ^done, ^step
  ^done:
    %pl2 = llvm.mlir.addressof @g_rx_prog_len : !llvm.ptr
    %pv = llvm.load %pl2 : !llvm.ptr -> i64
    %pos2 = llvm.load %xp : !llvm.ptr -> i64
    %wasempty = arith.cmpi eq, %pos2, %startpos : i64
    %res = arith.select %wasempty, %pv, %startpc : i64
    llvm.return %res : i64
  }

  llvm.func @rx_parse_alt() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %rec24 = llvm.mlir.constant(24 : i64) : i64
    %o8 = llvm.mlir.constant(8 : i64) : i64
    %o16 = llvm.mlir.constant(16 : i64) : i64
    %ep = llvm.mlir.addressof @g_rx_err : !llvm.ptr
    %nine = llvm.mlir.constant(9 : i64) : i64
    %ten = llvm.mlir.constant(10 : i64) : i64
    %k = llvm.call @rx_count_alts() : () -> i64
    %slots = arith.addi %k, %one : i64
    %jmpslot = arith.muli %slots, %o8 : i64
    %jmpbytes = arith.muli %k, %o8 : i64
    %need = arith.addi %jmpslot, %jmpbytes : i64
    %hasalt = arith.cmpi ne, %k, %z : i64
    cf.cond_br %hasalt, ^alts, ^simple
  ^simple:
    %s = llvm.call @rx_parse_seq() : () -> i64
    llvm.return %s : i64
  ^alts:
    %ap = llvm.mlir.addressof @g_rx_alt : !llvm.ptr
    %ac = llvm.mlir.addressof @g_rx_alt_cap : !llvm.ptr
    %scratch_end = llvm.mlir.addressof @g_rx_alt_end : !llvm.ptr
    %frameoff = llvm.load %scratch_end : !llvm.ptr -> i64
    %totalneed = arith.addi %frameoff, %need : i64
    %er = llvm.call @ensure_mapping(%ap, %ac, %totalneed) : (!llvm.ptr, !llvm.ptr, i64) -> i64
    %oom = arith.cmpi slt, %er, %z : i64
    cf.cond_br %oom, ^fail, ^reserve
  ^fail:
    llvm.store %one, %ep : i64, !llvm.ptr
    llvm.return %z : i64
  ^reserve:
    llvm.store %totalneed, %scratch_end : i64, !llvm.ptr
    %lp = llvm.mlir.addressof @g_rx_prog_len : !llvm.ptr
    %splitbase = llvm.load %lp : !llvm.ptr -> i64
    cf.br ^splits(%z : i64)
  ^splits(%i: i64):
    %sdone = arith.cmpi uge, %i, %k : i64
    cf.cond_br %sdone, ^branch(%z : i64), ^emit(%i : i64)
  ^emit(%j: i64):
    %sp = llvm.call @rx_emit(%nine, %z, %z) : (i64, i64, i64) -> i64
    %nj = arith.addi %j, %one : i64
    %emit_ok = arith.cmpi sge, %sp, %z : i64
    cf.cond_br %emit_ok, ^splits(%nj : i64), ^restore(%z : i64)
  ^branch(%bi: i64):
    %startoff = llvm.load %lp : !llvm.ptr -> i64
    %idx8 = arith.muli %bi, %o8 : i64
    %scratchBr = llvm.load %ap : !llvm.ptr -> i64
    %startslot = arith.addi %scratchBr, %frameoff : i64
    %startslot2 = arith.addi %startslot, %idx8 : i64
    %startpc = llvm.call @rx_pc(%startoff) : (i64) -> i64
    %sw = llvm.call @st64(%startslot2, %startpc) : (i64, i64) -> i64
    %nobar = arith.cmpi eq, %bi, %z : i64
    cf.cond_br %nobar, ^parsebranch, ^skipbar
  ^skipbar:
    %adv = llvm.call @rx_next() : () -> i64
    cf.br ^parsebranch
  ^parsebranch:
    %sq = llvm.call @rx_parse_seq() : () -> i64
    %err = llvm.load %ep : !llvm.ptr -> i64
    %valid = arith.cmpi eq, %err, %z : i64
    cf.cond_br %valid, ^parsed, ^restore(%z : i64)
  ^parsed:
    // Only non-final branches must jump over the remaining alternatives.
    %last = arith.cmpi eq, %bi, %k : i64
    cf.cond_br %last, ^patchjmps(%z : i64), ^emit_jump
  ^emit_jump:
    %jmpp = llvm.call @rx_emit(%ten, %z, %z) : (i64, i64, i64) -> i64
    %jump_ok = arith.cmpi sge, %jmpp, %z : i64
    cf.cond_br %jump_ok, ^save_jump, ^restore(%z : i64)
  ^save_jump:
    %scratchPb = llvm.load %ap : !llvm.ptr -> i64
    %jbase = arith.addi %scratchPb, %frameoff : i64
    %jbaseoff = arith.addi %jbase, %jmpslot : i64
    %jslot = arith.addi %jbaseoff, %idx8 : i64
    %jw = llvm.call @st64(%jslot, %jmpp) : (i64, i64) -> i64
    %nb = arith.addi %bi, %one : i64
    cf.br ^branch(%nb : i64)
  ^patchjmps(%ji: i64):
    %scratchPj = llvm.load %ap : !llvm.ptr -> i64
    %jd = arith.cmpi uge, %ji, %k : i64
    cf.cond_br %jd, ^patchsplits(%z : i64), ^pj(%ji : i64)
  ^pj(%jj: i64):
    %final = llvm.load %lp : !llvm.ptr -> i64
    %finalpc = llvm.call @rx_pc(%final) : (i64) -> i64
    %j8 = arith.muli %jj, %o8 : i64
    %jbase2 = arith.addi %scratchPj, %frameoff : i64
    %jbase2off = arith.addi %jbase2, %jmpslot : i64
    %jslot2 = arith.addi %jbase2off, %j8 : i64
    %jp = llvm.call @ld64(%jslot2) : (i64) -> i64
    %pt = llvm.call @rx_patch(%jp, %o8, %finalpc) : (i64, i64, i64) -> i64
    %nextj = arith.addi %jj, %one : i64
    cf.br ^patchjmps(%nextj : i64)
  ^patchsplits(%si: i64):
    %scratchPs = llvm.load %ap : !llvm.ptr -> i64
    %pd = arith.cmpi uge, %si, %k : i64
    cf.cond_br %pd, ^restore(%splitbase : i64), ^ps(%si : i64)
  ^ps(%sj: i64):
    %s8 = arith.muli %sj, %o8 : i64
    %startslot3 = arith.addi %scratchPs, %frameoff : i64
    %startslot4 = arith.addi %startslot3, %s8 : i64
    %startval = llvm.call @ld64(%startslot4) : (i64) -> i64
    %srec = arith.muli %sj, %rec24 : i64
    %srel = arith.addi %splitbase, %srec : i64
    %pa = llvm.call @rx_patch(%srel, %o8, %startval) : (i64, i64, i64) -> i64
    %ni = arith.addi %sj, %one : i64
    %ni8 = arith.muli %ni, %o8 : i64
    %nslotbase = arith.addi %scratchPs, %frameoff : i64
    %nslot = arith.addi %nslotbase, %ni8 : i64
    %nval = llvm.call @ld64(%nslot) : (i64) -> i64
    %nextsplit = arith.addi %srel, %rec24 : i64
    %nextpc = llvm.call @rx_pc(%nextsplit) : (i64) -> i64
    %more = arith.cmpi ult, %ni, %k : i64
    %other = arith.select %more, %nextpc, %nval : i64
    %pb = llvm.call @rx_patch(%srel, %o16, %other) : (i64, i64, i64) -> i64
    %nsj = arith.addi %sj, %one : i64
    cf.br ^patchsplits(%nsj : i64)
  ^restore(%result: i64):
    llvm.store %frameoff, %scratch_end : i64, !llvm.ptr
    llvm.return %result : i64
  }

  llvm.func @rx_parse_piece() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %o8 = llvm.mlir.constant(8 : i64) : i64
    %o16 = llvm.mlir.constant(16 : i64) : i64
    %m1v = llvm.mlir.constant(-1 : i64) : i64
    %xp = llvm.mlir.addressof @g_rx_pos : !llvm.ptr
    %plx = llvm.mlir.addressof @g_rx_prog_len : !llvm.ptr
    %atomend = llvm.call @rx_atom_end() : () -> i64
    %q = llvm.call @rx_byte_at_pattern(%atomend) : (i64) -> i64
    %star = llvm.mlir.constant(42 : i64) : i64
    %plusch = llvm.mlir.constant(43 : i64) : i64
    %question = llvm.mlir.constant(63 : i64) : i64
    %nine = llvm.mlir.constant(9 : i64) : i64
    %repeat = llvm.mlir.constant(13 : i64) : i64
    %ten = llvm.mlir.constant(10 : i64) : i64
    %comma2 = llvm.mlir.constant(44 : i64) : i64
    %rbrace = llvm.mlir.constant(125 : i64) : i64
    %lbrace = llvm.mlir.constant(123 : i64) : i64
    %isstar = arith.cmpi eq, %q, %star : i64
    cf.cond_br %isstar, ^star, ^pluschk
  ^pluschk:
    %isplus = arith.cmpi eq, %q, %plusch : i64
    cf.cond_br %isplus, ^plus, ^qchk
  ^qchk:
    %isq = arith.cmpi eq, %q, %question : i64
    cf.cond_br %isq, ^optional, ^bracechk
  ^bracechk:
    %isl = arith.cmpi eq, %q, %lbrace : i64
    cf.cond_br %isl, ^brace, ^plain
  ^plain:
    %start = llvm.call @rx_parse_atom() : () -> i64
    llvm.return %start : i64
  ^star:
    %splitoff = llvm.load %plx : !llvm.ptr -> i64
    %splitidx = llvm.call @rx_pc(%splitoff) : (i64) -> i64
    %split = llvm.call @rx_emit(%repeat, %z, %z) : (i64, i64, i64) -> i64
    %atomidx = arith.addi %splitidx, %one : i64
    %pa = llvm.call @rx_patch(%split, %o8, %atomidx) : (i64, i64, i64) -> i64
    %aend = arith.addi %atomend, %one : i64
    %body = llvm.call @rx_parse_atom() : () -> i64
    %jmp = llvm.call @rx_emit(%ten, %splitidx, %z) : (i64, i64, i64) -> i64
    %after = llvm.load %plx : !llvm.ptr -> i64
    %afterpc = llvm.call @rx_pc(%after) : (i64) -> i64
    %pb = llvm.call @rx_patch(%split, %o16, %afterpc) : (i64, i64, i64) -> i64
    llvm.store %aend, %xp : i64, !llvm.ptr
    llvm.return %split : i64
  ^plus:
    %startoff2 = llvm.load %plx : !llvm.ptr -> i64
    %aend2 = arith.addi %atomend, %one : i64
    %start2 = llvm.call @rx_parse_atom() : () -> i64
    %atomidx2 = llvm.call @rx_pc(%startoff2) : (i64) -> i64
    %split2 = llvm.call @rx_emit(%repeat, %atomidx2, %z) : (i64, i64, i64) -> i64
    %after2 = llvm.load %plx : !llvm.ptr -> i64
    %afterpc2 = llvm.call @rx_pc(%after2) : (i64) -> i64
    %pb2 = llvm.call @rx_patch(%split2, %o16, %afterpc2) : (i64, i64, i64) -> i64
    llvm.store %aend2, %xp : i64, !llvm.ptr
    llvm.return %start2 : i64
  ^optional:
    %splitoff3 = llvm.load %plx : !llvm.ptr -> i64
    %splitidx3 = llvm.call @rx_pc(%splitoff3) : (i64) -> i64
    %split3 = llvm.call @rx_emit(%nine, %z, %z) : (i64, i64, i64) -> i64
    %aend3 = arith.addi %atomend, %one : i64
    %body3 = llvm.call @rx_parse_atom() : () -> i64
    %after3 = llvm.load %plx : !llvm.ptr -> i64
    %afterpc3 = llvm.call @rx_pc(%after3) : (i64) -> i64
    %atomidx3 = arith.addi %splitidx3, %one : i64
    %pa3 = llvm.call @rx_patch(%split3, %o8, %atomidx3) : (i64,i64,i64) -> i64
    %pb3 = llvm.call @rx_patch(%split3, %o16, %afterpc3) : (i64,i64,i64) -> i64
    llvm.store %aend3, %xp : i64, !llvm.ptr
    llvm.return %split3 : i64
  ^brace:
    %nump = arith.addi %atomend, %one : i64
    %min = llvm.call @rx_decimal(%nump) : (i64) -> i64
    %endnum = llvm.mlir.addressof @g_rx_num_end : !llvm.ptr
    %comma = llvm.load %endnum : !llvm.ptr -> i64
    %missing_min = arith.cmpi eq, %comma, %nump : i64
    cf.cond_br %missing_min, ^err, ^brace_tail
  ^brace_tail:
    %cb = llvm.call @rx_byte_at_pattern(%comma) : (i64) -> i64
    %iscomma = arith.cmpi eq, %cb, %comma2 : i64
    cf.cond_br %iscomma, ^maxchk(%comma : i64), ^exact(%comma : i64)
  ^exact(%close: i64):
    %closeb = llvm.call @rx_byte_at_pattern(%close) : (i64) -> i64
    %isrb = arith.cmpi eq, %closeb, %rbrace : i64
    cf.cond_br %isrb, ^repeatcall(%min, %min, %close : i64, i64, i64), ^err
  ^maxchk(%cpos: i64):
    %cnext = arith.addi %cpos, %one : i64
    %mb = llvm.call @rx_byte_at_pattern(%cnext) : (i64) -> i64
    %isrb2 = arith.cmpi eq, %mb, %rbrace : i64
    cf.cond_br %isrb2, ^repeatcall(%min, %m1v, %cnext : i64,i64,i64), ^readmax(%cnext : i64)
  ^readmax(%mpos: i64):
    %max = llvm.call @rx_decimal(%mpos) : (i64) -> i64
    %men = llvm.mlir.addressof @g_rx_num_end : !llvm.ptr
    %close2 = llvm.load %men : !llvm.ptr -> i64
    %clb = llvm.call @rx_byte_at_pattern(%close2) : (i64) -> i64
    %isrb3 = arith.cmpi eq, %clb, %rbrace : i64
    cf.cond_br %isrb3, ^repeatcall(%min, %max, %close2 : i64,i64,i64), ^err
  ^repeatcall(%lo: i64, %hi: i64, %endp: i64):
    %rr = llvm.call @rx_parse_repeat(%lo, %hi, %endp) : (i64,i64,i64) -> i64
    llvm.return %rr : i64
  ^err:
    %ep = llvm.mlir.addressof @g_rx_err : !llvm.ptr
    llvm.store %one, %ep : i64, !llvm.ptr
    llvm.return %z : i64
  }

  // Emit the atom once, then relocate its bytecode for further copies.
  // Reparsing each copy multiplies work for nested repeats whose atoms
  // produce no instructions, and needlessly duplicates their classes.
  llvm.func internal @rx_parse_repeat(%min: i64, %max: i64, %endp: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %nine = llvm.mlir.constant(9 : i64) : i64
    %ten = llvm.mlir.constant(10 : i64) : i64
    %repeat = llvm.mlir.constant(13 : i64) : i64
    %o16 = llvm.mlir.constant(16 : i64) : i64
    %limit = llvm.mlir.constant(1024 : i64) : i64
    %pl = llvm.mlir.addressof @g_rx_prog_len : !llvm.ptr
    %ep = llvm.mlir.addressof @g_rx_err : !llvm.ptr
    %first = llvm.load %pl : !llvm.ptr -> i64
    %open = arith.cmpi eq, %max, %m1 : i64
    %ordered = arith.cmpi uge, %max, %min : i64
    %min_fits = arith.cmpi ule, %min, %limit : i64
    %max_fits = arith.cmpi sle, %max, %limit : i64
    %fits = arith.andi %min_fits, %max_fits : i1
    %valid = arith.andi %ordered, %fits : i1
    cf.cond_br %valid, ^first_copy, ^err
  ^first_copy:
    %no_required = arith.cmpi eq, %min, %z : i64
    %discard = arith.cmpi eq, %max, %z : i64
    %keep = arith.cmpi ne, %max, %z : i64
    %has_prefix = arith.andi %no_required, %keep : i1
    cf.cond_br %has_prefix, ^prefix, ^atom(%m1 : i64)
  ^prefix:
    %first_pc = llvm.call @rx_pc(%first) : (i64) -> i64
    %body_pc = arith.addi %first_pc, %one : i64
    %prefix_op = arith.select %open, %repeat, %nine : i64
    %first_split = llvm.call @rx_emit(%prefix_op, %body_pc, %m1) : (i64,i64,i64) -> i64
    %prefix_ok = arith.cmpi sge, %first_split, %z : i64
    cf.cond_br %prefix_ok, ^atom(%first_split : i64), ^failed
  ^atom(%initial_split: i64):
    %template = llvm.load %pl : !llvm.ptr -> i64
    %parsed = llvm.call @rx_parse_atom() : () -> i64
    %parse_error = llvm.load %ep : !llvm.ptr -> i64
    %atom_ok = arith.cmpi eq, %parse_error, %z : i64
    cf.cond_br %atom_ok, ^atom_end, ^failed
  ^atom_end:
    %end = llvm.load %pl : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %end, %template : i64
    %remove = arith.ori %discard, %empty : i1
    cf.cond_br %remove, ^rewind, ^copies(%one, %initial_split : i64,i64)
  ^rewind:
    llvm.store %first, %pl : i64, !llvm.ptr
    cf.br ^finish
  ^copies(%count: i64, %previous_split: i64):
    %required = arith.cmpi ult, %count, %min : i64
    cf.cond_br %required, ^append(%previous_split : i64), ^after_min
  ^after_min:
    cf.cond_br %open, ^open_tail, ^bounded
  ^bounded:
    %optional = arith.cmpi ult, %count, %max : i64
    cf.cond_br %optional, ^optional_copy, ^prepare_exits
  ^optional_copy:
    %offset = llvm.load %pl : !llvm.ptr -> i64
    %pc = llvm.call @rx_pc(%offset) : (i64) -> i64
    %body = arith.addi %pc, %one : i64
    %split = llvm.call @rx_emit(%nine, %body, %previous_split) : (i64,i64,i64) -> i64
    %split_ok = arith.cmpi sge, %split, %z : i64
    cf.cond_br %split_ok, ^append(%split : i64), ^failed
  ^append(%last_split: i64):
    %copied = llvm.call @rx_copy_atom(%template, %end) : (i64,i64) -> i1
    %next_copy = arith.addi %count, %one : i64
    cf.cond_br %copied, ^copies(%next_copy, %last_split : i64,i64), ^failed
  ^prepare_exits:
    %after = llvm.load %pl : !llvm.ptr -> i64
    %afterpc = llvm.call @rx_pc(%after) : (i64) -> i64
    %pp = llvm.mlir.addressof @g_rx_prog : !llvm.ptr
    %prog = llvm.load %pp : !llvm.ptr -> i64
    cf.br ^patch_exits(%previous_split : i64)
  ^patch_exits(%split_offset: i64):
    %all_patched = arith.cmpi eq, %split_offset, %m1 : i64
    cf.cond_br %all_patched, ^finish, ^patch_exit
  ^patch_exit:
    // Skipping a copy ends the repeat. The unresolved exits link the splits.
    %record = arith.addi %prog, %split_offset : i64
    %exit_field = arith.addi %record, %o16 : i64
    %previous = llvm.call @ld64(%exit_field) : (i64) -> i64
    %patched = llvm.call @st64(%exit_field, %afterpc) : (i64,i64) -> i64
    cf.br ^patch_exits(%previous : i64)
  ^open_tail:
    cf.cond_br %no_required, ^close_loop(%initial_split : i64), ^emit_loop
  ^emit_loop:
    %loop_offset = llvm.load %pl : !llvm.ptr -> i64
    %loop_pc = llvm.call @rx_pc(%loop_offset) : (i64) -> i64
    %loop_body = arith.addi %loop_pc, %one : i64
    %guard = llvm.call @rx_emit(%repeat, %loop_body, %z) : (i64,i64,i64) -> i64
    %guard_ok = arith.cmpi sge, %guard, %z : i64
    cf.cond_br %guard_ok, ^copy_loop_body, ^failed
  ^copy_loop_body:
    %loop_copied = llvm.call @rx_copy_atom(%template, %end) : (i64,i64) -> i1
    cf.cond_br %loop_copied, ^close_loop(%guard : i64), ^failed
  ^close_loop(%guard_offset: i64):
    %back = llvm.call @rx_pc(%guard_offset) : (i64) -> i64
    %jmp = llvm.call @rx_emit(%ten, %back, %z) : (i64,i64,i64) -> i64
    %after_loop = llvm.load %pl : !llvm.ptr -> i64
    %loop_exit = llvm.call @rx_pc(%after_loop) : (i64) -> i64
    %patch = llvm.call @rx_patch(%guard_offset, %o16, %loop_exit) : (i64,i64,i64) -> i64
    cf.br ^finish
  ^finish:
    %xp = llvm.mlir.addressof @g_rx_pos : !llvm.ptr
    %next = arith.addi %endp, %one : i64
    llvm.store %next, %xp : i64, !llvm.ptr
    llvm.return %first : i64
  ^err:
    llvm.store %one, %ep : i64, !llvm.ptr
    cf.br ^failed
  ^failed:
    llvm.return %m1 : i64
  }

  llvm.func @rx_compile(%pat: i64, %len: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %rec24 = llvm.mlir.constant(24 : i64) : i64
    %pp = llvm.mlir.addressof @g_rx_pat : !llvm.ptr
    %lp = llvm.mlir.addressof @g_rx_pat_len : !llvm.ptr
    %xp = llvm.mlir.addressof @g_rx_pos : !llvm.ptr
    %ep = llvm.mlir.addressof @g_rx_err : !llvm.ptr
    %pl = llvm.mlir.addressof @g_rx_prog_len : !llvm.ptr
    %owner = llvm.mlir.addressof @g_rx_search_program : !llvm.ptr
    llvm.store %z, %owner : i64, !llvm.ptr
    %gp = llvm.mlir.addressof @g_rx_group : !llvm.ptr
    %cp = llvm.mlir.addressof @g_rx_class_count : !llvm.ptr
    %ap = llvm.mlir.addressof @g_rx_alt_end : !llvm.ptr
    llvm.store %pat, %pp : i64, !llvm.ptr
    llvm.store %len, %lp : i64, !llvm.ptr
    llvm.store %z, %xp : i64, !llvm.ptr
    llvm.store %z, %ep : i64, !llvm.ptr
    llvm.store %z, %pl : i64, !llvm.ptr
    llvm.store %z, %gp : i64, !llvm.ptr
    llvm.store %z, %cp : i64, !llvm.ptr
    %ranges = llvm.mlir.addressof @g_rx_ranges_len : !llvm.ptr
    llvm.store %z, %ranges : i64, !llvm.ptr
    llvm.store %z, %ap : i64, !llvm.ptr
    %depthp = llvm.mlir.addressof @g_rx_parse_depth : !llvm.ptr
    llvm.store %z, %depthp : i64, !llvm.ptr
    %max_input = llvm.mlir.constant(16384 : i64) : i64
    %admitted = arith.cmpi ule, %len, %max_input : i64
    %eleven = llvm.mlir.constant(11 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    cf.cond_br %admitted, ^parse, ^fail
  ^parse:
    %body = llvm.call @rx_parse_alt() : () -> i64
    %err = llvm.load %ep : !llvm.ptr -> i64
    %bytepos = llvm.load %xp : !llvm.ptr -> i64
    %incomplete = arith.cmpi ne, %bytepos, %len : i64
    %emitted_error = arith.cmpi ne, %err, %z : i64
    %bad = arith.ori %emitted_error, %incomplete : i1
    cf.cond_br %bad, ^fail, ^emit_end
  ^emit_end:
    %m = llvm.call @rx_emit(%eleven, %z, %z) : (i64, i64, i64) -> i64
    %oom = arith.cmpi slt, %m, %z : i64
    cf.cond_br %oom, ^fail, ^done
  ^done:
    %pl2 = llvm.load %pl : !llvm.ptr -> i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %loop_bytes = arith.divui %pl2, %three : i64
    %loop_p = llvm.mlir.addressof @g_rx_repeat_positions : !llvm.ptr
    %loop_c = llvm.mlir.addressof @g_rx_repeat_cap : !llvm.ptr
    %allocated = llvm.call @ensure_mapping(%loop_p, %loop_c, %loop_bytes) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %badalloc = arith.cmpi slt, %allocated, %z : i64
    cf.cond_br %badalloc, ^fail, ^ready
  ^ready:
    llvm.return %pl2 : i64
  ^fail:
    llvm.store %z, %pl : i64, !llvm.ptr
    llvm.return %m1 : i64
  }

  llvm.func internal @rx_class_bit(%at: i64, %byte: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %seven = llvm.mlir.constant(7 : i64) : i64
    %w8 = llvm.call @udiv8(%byte) : (i64) -> i64
    %word = llvm.call @load_byte(%at, %w8) : (i64,i64) -> i64
    %b7 = arith.andi %byte, %seven : i64
    %bit = arith.shrui %word, %b7 : i64
    %onebit = arith.andi %bit, %one : i64
    llvm.return %onebit : i64
  }

  llvm.func internal @rx_class_test_ascii(%at: i64, %byte: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %ca = llvm.mlir.constant(97 : i64) : i64
    %cz = llvm.mlir.constant(122 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %b0 = llvm.call @rx_class_bit(%at, %byte) : (i64,i64) -> i64
    %icp = llvm.mlir.addressof @g_ignorecase : !llvm.ptr
    %ic = llvm.load %icp : !llvm.ptr -> i64
    %on = arith.cmpi ne, %ic, %z : i64
    cf.cond_br %on, ^fold, ^done(%b0 : i64)
  ^fold:
    %fb = llvm.call @fold_byte(%byte) : (i64) -> i64
    %b1 = llvm.call @rx_class_bit(%at, %fb) : (i64,i64) -> i64
    %islo1 = arith.cmpi uge, %byte, %ca : i64
    %islo2 = arith.cmpi ule, %byte, %cz : i64
    %islow = arith.andi %islo1, %islo2 : i1
    %up = arith.subi %byte, %c32 : i64
    %upper = arith.select %islow, %up, %byte : i64
    %b2 = llvm.call @rx_class_bit(%at, %upper) : (i64,i64) -> i64
    %either1 = arith.ori %b0, %b1 : i64
    %either = arith.ori %either1, %b2 : i64
    cf.br ^done(%either : i64)
  ^done(%r: i64):
    llvm.return %r : i64
  }

  llvm.func @rx_match_at(%prog: i64, %first_pc: i64, %text: i64, %first_pos: i64,
                          %end: i64, %caps: i64, %depth: i64, %work: !llvm.ptr) -> i64 attributes {no_inline} {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %rec24 = llvm.mlir.constant(24 : i64) : i64
    %o8 = llvm.mlir.constant(8 : i64) : i64
    %o16 = llvm.mlir.constant(16 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %five = llvm.mlir.constant(5 : i64) : i64
    %six = llvm.mlir.constant(6 : i64) : i64
    %seven = llvm.mlir.constant(7 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %nine = llvm.mlir.constant(9 : i64) : i64
    %ten = llvm.mlir.constant(10 : i64) : i64
    %eleven = llvm.mlir.constant(11 : i64) : i64
    %twelve = llvm.mlir.constant(12 : i64) : i64
    %left = arith.subi %depth, %one : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %sixteen = llvm.mlir.constant(16 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %m2 = llvm.mlir.constant(-2 : i64) : i64
    // Reserve stack depth for captures, repeat guards and untried branches.
    // Straight-line instructions still charge work but use the same frame.
    %has_depth = arith.cmpi sgt, %depth, %z : i64
    cf.cond_br %has_depth, ^step(%first_pc, %first_pos : i64,i64), ^exhausted
  ^step(%pc: i64, %pos: i64):
    %remaining = llvm.load %work : !llvm.ptr -> i64
    %has_work = arith.cmpi sgt, %remaining, %z : i64
    cf.cond_br %has_work, ^fetch, ^exhausted
  ^fetch:
    %charged = arith.subi %remaining, %one : i64
    llvm.store %charged, %work : i64, !llvm.ptr
    %rec = arith.muli %pc, %rec24 : i64
    %base = arith.addi %prog, %rec : i64
    %op = llvm.call @ld64(%base) : (i64) -> i64
    %pa = arith.addi %base, %o8 : i64
    %a = llvm.call @ld64(%pa) : (i64) -> i64
    %pb = arith.addi %base, %o16 : i64
    %b = llvm.call @ld64(%pb) : (i64) -> i64
    %npc = arith.addi %pc, %one : i64
    %is1 = arith.cmpi eq, %op, %one : i64
    cf.cond_br %is1, ^char, ^check2
  ^char:
    %in = arith.cmpi ult, %pos, %end : i64
    cf.cond_br %in, ^charcmp, ^fail
  ^charcmp:
    %cb = llvm.call @load_byte(%text, %pos) : (i64, i64) -> i64
    %exact_char = arith.cmpi eq, %cb, %a : i64
    cf.cond_br %exact_char, ^check_raw, ^char_case
  ^char_case:
    %icp = llvm.mlir.addressof @g_ignorecase : !llvm.ptr
    %ic = llvm.load %icp : !llvm.ptr -> i64
    %fold = arith.cmpi ne, %ic, %z : i64
    cf.cond_br %fold, ^char_fold, ^fail
  ^char_fold:
    %cf = llvm.call @fold_byte(%cb) : (i64) -> i64
    %af = llvm.call @fold_byte(%a) : (i64) -> i64
    %same = arith.cmpi eq, %cf, %af : i64
    cf.cond_br %same, ^check_raw, ^fail
  ^check_raw:
    %raw = arith.cmpi ne, %b, %z : i64
    cf.cond_br %raw, ^raw_literal, ^advance1
  ^raw_literal:
    %unit = llvm.call @rx_decode_at(%text, %pos, %end) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %scalar = llvm.extractvalue %unit[0] : !llvm.struct<(i64,i64)>
    %malformed = arith.cmpi slt, %scalar, %z : i64
    cf.cond_br %malformed, ^advance1, ^fail
  ^advance1:
    %np = arith.addi %pos, %one : i64
    cf.br ^step(%npc, %np : i64,i64)
  ^advance0:
    cf.br ^step(%npc, %pos : i64,i64)
  ^check2:
    %is2 = arith.cmpi eq, %op, %two : i64
    cf.cond_br %is2, ^any, ^check3
  ^any:
    %in2 = arith.cmpi ult, %pos, %end : i64
    cf.cond_br %in2, ^anycmp, ^fail
  ^anycmp:
    %ab = llvm.call @load_byte(%text, %pos) : (i64, i64) -> i64
    %nl = llvm.mlir.constant(10 : i64) : i64
    %notnl = arith.cmpi ne, %ab, %nl : i64
    cf.cond_br %notnl, ^advance_scalar, ^fail
  ^advance_scalar:
    %width = llvm.call @rx_utf8_width(%text, %pos, %end) : (i64,i64,i64) -> i64
    cf.br ^advance_width(%width : i64)
  ^advance_width(%matched_width: i64):
    %after_scalar = arith.addi %pos, %matched_width : i64
    cf.br ^step(%npc, %after_scalar : i64,i64)
  ^check3:
    %is3 = arith.cmpi eq, %op, %three : i64
    cf.cond_br %is3, ^cls, ^check4
  ^check4:
    %is4 = arith.cmpi eq, %op, %four : i64
    cf.cond_br %is4, ^clsneg, ^check5
  ^cls:
    %in3 = arith.cmpi ult, %pos, %end : i64
    cf.cond_br %in3, ^clstest(%z : i64), ^fail
  ^clsneg:
    %in4 = arith.cmpi ult, %pos, %end : i64
    cf.cond_br %in4, ^clstest(%one : i64), ^fail
  ^clstest(%neg: i64):
    %at = llvm.call @rx_class_addr(%a) : (i64) -> i64
    %bb = llvm.call @load_byte(%text, %pos) : (i64,i64) -> i64
    %ascii_limit = llvm.mlir.constant(128 : i64) : i64
    %ascii = arith.cmpi ult, %bb, %ascii_limit : i64
    cf.cond_br %ascii, ^class_ascii, ^class_unicode
  ^class_ascii:
    %ascii_hit = llvm.call @rx_class_test_ascii(%at, %bb) : (i64,i64) -> i64
    cf.br ^class_result(%ascii_hit, %one : i64,i64)
  ^class_unicode:
    %decoded = llvm.call @rx_decode_at(%text, %pos, %end) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %cp = llvm.extractvalue %decoded[0] : !llvm.struct<(i64,i64)>
    %class_width = llvm.extractvalue %decoded[1] : !llvm.struct<(i64,i64)>
    %all = llvm.call @load_u64(%at, %four) : (i64,i64) -> i64
    %includes_all = arith.cmpi ne, %all, %z : i64
    cf.cond_br %includes_all, ^class_result(%one, %class_width : i64,i64), ^class_ranges
  ^class_ranges:
    %first_range = llvm.call @load_u64(%at, %two) : (i64,i64) -> i64
    %range_end = llvm.call @load_u64(%at, %three) : (i64,i64) -> i64
    %rangesp = llvm.mlir.addressof @g_rx_ranges : !llvm.ptr
    %ranges = llvm.load %rangesp : !llvm.ptr -> i64
    cf.br ^class_range(%first_range, %charged : i64,i64)
  ^class_range(%offset: i64, %work_left: i64):
    %has_range = arith.cmpi ult, %offset, %range_end : i64
    cf.cond_br %has_range, ^class_charge, ^class_range_result(%z : i64)
  ^class_charge:
    %can_test = arith.cmpi ugt, %work_left, %z : i64
    cf.cond_br %can_test, ^class_interval, ^exhausted
  ^class_interval:
    %left_in_range = arith.subi %work_left, %one : i64
    %addr = arith.addi %ranges, %offset : i64
    %ptr = llvm.inttoptr %addr : i64 to !llvm.ptr
    %hi_ptr = llvm.getelementptr %ptr[%one] : (!llvm.ptr,i64) -> !llvm.ptr,i32
    %lo32 = llvm.load %ptr : !llvm.ptr -> i32
    %hi32 = llvm.load %hi_ptr : !llvm.ptr -> i32
    %lo = arith.extui %lo32 : i32 to i64
    %hi = arith.extui %hi32 : i32 to i64
    %above = arith.cmpi uge, %cp, %lo : i64
    %below = arith.cmpi ule, %cp, %hi : i64
    %inside = arith.andi %above, %below : i1
    %next_range = arith.addi %offset, %o8 : i64
    cf.cond_br %inside, ^class_range_hit, ^class_range(%next_range, %left_in_range : i64,i64)
  ^class_range_hit:
    cf.br ^class_range_finish(%one, %left_in_range : i64,i64)
  ^class_range_result(%range_hit: i64):
    cf.br ^class_range_finish(%range_hit, %work_left : i64,i64)
  ^class_range_finish(%range_result: i64, %spent: i64):
    llvm.store %spent, %work : i64, !llvm.ptr
    cf.br ^class_result(%range_result, %class_width : i64,i64)
  ^class_result(%hit: i64, %accepted_width: i64):
    %accept = arith.cmpi ne, %hit, %neg : i64
    cf.cond_br %accept, ^advance_width(%accepted_width : i64), ^fail
  ^check5:
    %is5 = arith.cmpi eq, %op, %five : i64
    cf.cond_br %is5, ^bol, ^check6
  ^bol:
    %atz = arith.cmpi eq, %pos, %z : i64
    cf.cond_br %atz, ^advance0, ^bolprev
  ^bolprev:
    %prev = arith.subi %pos, %one : i64
    %pbb = llvm.call @load_byte(%text, %prev) : (i64, i64) -> i64
    %nl2 = llvm.mlir.constant(10 : i64) : i64
    %isnl = arith.cmpi eq, %pbb, %nl2 : i64
    cf.cond_br %isnl, ^advance0, ^fail
  ^check6:
    %is6 = arith.cmpi eq, %op, %six : i64
    cf.cond_br %is6, ^eol, ^check7
  ^eol:
    %atend = arith.cmpi uge, %pos, %end : i64
    cf.cond_br %atend, ^advance0, ^eoltest
  ^eoltest:
    %eb = llvm.call @load_byte(%text, %pos) : (i64, i64) -> i64
    %nl3 = llvm.mlir.constant(10 : i64) : i64
    %isnl2 = arith.cmpi eq, %eb, %nl3 : i64
    cf.cond_br %isnl2, ^advance0, ^fail
  ^check7:
    %is7 = arith.cmpi eq, %op, %seven : i64
    cf.cond_br %is7, ^boundary, ^check8
  ^boundary:
    %atstart = arith.cmpi eq, %pos, %z : i64
    cf.cond_br %atstart, ^boundary_right(%z : i64), ^boundary_left
  ^boundary_left:
    %prev2 = arith.subi %pos, %one : i64
    %pb2 = llvm.call @load_byte(%text, %prev2) : (i64,i64) -> i64
    %pw0 = llvm.call @is_word_byte(%pb2) : (i64) -> i64
    cf.br ^boundary_right(%pw0 : i64)
  ^boundary_right(%pw: i64):
    %atend2 = arith.cmpi uge, %pos, %end : i64
    cf.cond_br %atend2, ^boundary_cmp(%z : i64), ^boundary_byte
  ^boundary_byte:
    %cw0 = llvm.call @load_byte(%text, %pos) : (i64,i64) -> i64
    %cw1 = llvm.call @is_word_byte(%cw0) : (i64) -> i64
    cf.br ^boundary_cmp(%cw1 : i64)
  ^boundary_cmp(%cw: i64):
    %bw = arith.xori %pw, %cw : i64
    %wantb = arith.cmpi eq, %bw, %a : i64
    cf.cond_br %wantb, ^advance0, ^fail
  ^check8:
    %is8 = arith.cmpi eq, %op, %eight : i64
    cf.cond_br %is8, ^save, ^check9
  ^save:
    %slotoff = arith.muli %a, %o8 : i64
    %slotaddr = arith.addi %caps, %slotoff : i64
    %old = llvm.call @ld64(%slotaddr) : (i64) -> i64
    %sw = llvm.call @st64(%slotaddr, %pos) : (i64, i64) -> i64
    %sr = llvm.call @rx_match_at(%prog, %npc, %text, %pos, %end, %caps, %left, %work) : (i64,i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %sok = arith.cmpi sge, %sr, %z : i64
    cf.cond_br %sok, ^saveret(%sr : i64), ^saverestore(%sr : i64)
  ^saverestore(%failed: i64):
    %rest = llvm.call @st64(%slotaddr, %old) : (i64, i64) -> i64
    llvm.return %failed : i64
  ^saveret(%good: i64):
    llvm.return %good : i64
  ^check9:
    %is9 = arith.cmpi eq, %op, %nine : i64
    cf.cond_br %is9, ^split, ^check10
  ^split:
    // SAVE rolls back its own slot on failure; a failed branch leaves all
    // capture slots unchanged, so the next branch needs no snapshot.
    %first = llvm.call @rx_match_at(%prog, %a, %text, %pos, %end, %caps, %left, %work) : (i64,i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %no_match = arith.cmpi eq, %first, %m1 : i64
    cf.cond_br %no_match, ^second, ^firstok
  ^firstok:
    llvm.return %first : i64
  ^second:
    cf.br ^step(%b, %pos : i64,i64)
  ^check10:
    %is10 = arith.cmpi eq, %op, %ten : i64
    cf.cond_br %is10, ^jump, ^check11
  ^jump:
    cf.br ^step(%a, %pos : i64,i64)
  ^check11:
    %is11 = arith.cmpi eq, %op, %eleven : i64
    cf.cond_br %is11, ^mtch, ^backref
  ^mtch:
    llvm.return %pos : i64
  ^backref:
    %repeat = llvm.mlir.constant(13 : i64) : i64
    %is_repeat = arith.cmpi eq, %op, %repeat : i64
    cf.cond_br %is_repeat, ^loop_guard, ^checkref
  ^loop_guard:
    %rp = llvm.mlir.addressof @g_rx_repeat_positions : !llvm.ptr
    %slots = llvm.load %rp : !llvm.ptr -> i64
    %array = llvm.inttoptr %slots : i64 to !llvm.ptr
    %slot = llvm.getelementptr %array[%pc] : (!llvm.ptr,i64) -> !llvm.ptr,i64
    %saved = llvm.load %slot : !llvm.ptr -> i64
    %position = arith.addi %pos, %one : i64
    %empty_iteration = arith.cmpi eq, %saved, %position : i64
    cf.cond_br %empty_iteration, ^second, ^enter_loop
  ^enter_loop:
    llvm.store %position, %slot : i64, !llvm.ptr
    %loop_result = llvm.call @rx_match_at(%prog, %a, %text, %pos, %end, %caps, %left, %work) : (i64,i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    llvm.store %saved, %slot : i64, !llvm.ptr
    %loop_miss = arith.cmpi eq, %loop_result, %m1 : i64
    cf.cond_br %loop_miss, ^second, ^loop_done
  ^loop_done:
    llvm.return %loop_result : i64
  ^checkref:
    %is12 = arith.cmpi eq, %op, %twelve : i64
    cf.cond_br %is12, ^refbody, ^fail
  ^refbody:
    %soff = arith.muli %a, %sixteen : i64
    %saddr = arith.addi %caps, %soff : i64
    %start = llvm.call @ld64(%saddr) : (i64) -> i64
    %eaddr = arith.addi %saddr, %o8 : i64
    %stop = llvm.call @ld64(%eaddr) : (i64) -> i64
    %set = arith.cmpi sge, %start, %z : i64
    %hase = arith.cmpi sge, %stop, %start : i64
    %both = arith.andi %set, %hase : i1
    %reflen = arith.subi %stop, %start : i64
    %room = arith.subi %end, %pos : i64
    %fits = arith.cmpi ule, %reflen, %room : i64
    %possible = arith.andi %both, %fits : i1
    cf.cond_br %possible, ^refinit, ^fail
  ^refinit:
    %icp2 = llvm.mlir.addressof @g_ignorecase : !llvm.ptr
    %ic2 = llvm.load %icp2 : !llvm.ptr -> i64
    %fold2 = arith.cmpi ne, %ic2, %z : i64
    cf.br ^refloop(%start, %pos, %charged : i64,i64,i64)
  ^refloop(%j: i64, %out: i64, %fuel: i64):
    %done = arith.cmpi eq, %j, %stop : i64
    cf.cond_br %done, ^advref, ^refcharge
  ^refcharge:
    %have = arith.cmpi ugt, %fuel, %z : i64
    cf.cond_br %have, ^refread, ^exhausted
  ^refread:
    %used = arith.subi %fuel, %one : i64
    %rb = llvm.call @load_byte(%text, %j) : (i64, i64) -> i64
    %ob = llvm.call @load_byte(%text, %out) : (i64, i64) -> i64
    %exact = arith.cmpi eq, %rb, %ob : i64
    cf.cond_br %exact, ^refnext, ^refcase
  ^refcase:
    cf.cond_br %fold2, ^reffold, ^refmiss
  ^reffold:
    %rf = llvm.call @fold_byte(%rb) : (i64) -> i64
    %of = llvm.call @fold_byte(%ob) : (i64) -> i64
    %same2 = arith.cmpi eq, %rf, %of : i64
    cf.cond_br %same2, ^refnext, ^refmiss
  ^refnext:
    %jn = arith.addi %j, %one : i64
    %on = arith.addi %out, %one : i64
    cf.br ^refloop(%jn, %on, %used : i64,i64,i64)
  ^refmiss:
    llvm.store %used, %work : i64, !llvm.ptr
    cf.br ^fail
  ^advref:
    llvm.store %fuel, %work : i64, !llvm.ptr
    %empty_ref = arith.cmpi eq, %out, %pos : i64
    cf.cond_br %empty_ref, ^follow_ref, ^check_ref_boundary
  ^check_ref_boundary:
    // Matching malformed bytes verbatim must not consume the prefix of a
    // well-formed scalar. Later atoms assume the cursor is on a boundary.
    %scalar_start = llvm.call @utf8_scalar_start(%text, %end, %out) : (i64,i64,i64) -> i64
    %at_boundary = arith.cmpi eq, %scalar_start, %out : i64
    cf.cond_br %at_boundary, ^follow_ref, ^fail
  ^follow_ref:
    cf.br ^step(%npc, %out : i64,i64)
  ^fail:
    llvm.return %m1 : i64
  ^exhausted:
    llvm.return %m2 : i64
  }

  llvm.func internal @rx_report_limit() -> i64 {
    %error = llvm.mlir.constant(-2 : i64) : i64
    %msg = llvm.mlir.addressof @m_regex_limit : !llvm.ptr
    %len = llvm.mlir.constant(28 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr,i64) -> i64
    llvm.return %error : i64
  }

  llvm.mlir.global internal constant @m_regex_limit("Pattern match limit exceeded") : !llvm.array<28 x i8>

  llvm.func @rx_caps_clear(%caps: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %twenty = llvm.mlir.constant(20 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    cf.br ^loop(%z : i64)
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %twenty : i64
    cf.cond_br %done, ^out, ^body(%i : i64)
  ^body(%j: i64):
    %off = arith.muli %j, %eight : i64
    %at = arith.addi %caps, %off : i64
    %w = llvm.call @st64(%at, %m1) : (i64, i64) -> i64
    %n = arith.addi %j, %one : i64
    cf.br ^loop(%n : i64)
  ^out:
    llvm.return %z : i64
  }

  llvm.func @rx_search(%prog: i64, %from: i64, %limit: i64, %caps: i64) -> i64 {
    %forward = arith.constant false
    %hit = llvm.call @rx_scan(%prog, %from, %limit, %limit, %caps, %forward) : (i64,i64,i64,i64,i64,i1) -> i64
    llvm.return %hit : i64
  }

  llvm.func internal @rx_decode_at(%text: i64, %pos: i64, %end: i64) -> !llvm.struct<(i64,i64)> {
    %addr = arith.addi %text, %pos : i64
    %available = arith.subi %end, %pos : i64
    %pair = llvm.call @utf8_decode(%addr, %available) : (i64,i64) -> !llvm.struct<(i64,i64)>
    llvm.return %pair : !llvm.struct<(i64,i64)>
  }

  llvm.func internal @rx_utf8_width(%text: i64, %pos: i64, %end: i64) -> i64 {
    %pair = llvm.call @rx_decode_at(%text, %pos, %end) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %used = llvm.extractvalue %pair[1] : !llvm.struct<(i64,i64)>
    llvm.return %used : i64
  }

  // Candidate bounds are independent of the text end. Wrapping must not
  // change '$' or discard a match crossing the original cursor.
  llvm.func internal @rx_scan(%prog: i64, %low: i64, %high: i64,
                              %limit: i64, %caps: i64, %reverse: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %depth = llvm.mlir.constant(8000 : i64) : i64
    %budget = llvm.mlir.constant(65536 : i64) : i64
    %per_byte = llvm.mlir.constant(64 : i64) : i64
    %max_span = llvm.mlir.constant(144115188075854848 : i64) : i64
    %exhausted_result = llvm.mlir.constant(-2 : i64) : i64
    %work = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %sp = llvm.mlir.addressof @g_rx_match_start : !llvm.ptr
    %ep = llvm.mlir.addressof @g_rx_match_end : !llvm.ptr
    llvm.store %m1, %sp : i64, !llvm.ptr
    llvm.store %m1, %ep : i64, !llvm.ptr
    %empty = arith.cmpi ugt, %low, %high : i64
    %first = arith.select %reverse, %high, %low : i64
    %last = arith.select %reverse, %low, %high : i64
    cf.cond_br %empty, ^miss, ^init
  ^init:
    // The document does not change while matching or backtracking.
    %text = llvm.call @pt_borrow_text() : () -> i64
    %clr = llvm.call @rx_caps_clear(%caps) : (i64) -> i64
    %span = arith.subi %high, %low : i64
    %bounded = arith.minui %span, %max_span : i64
    %allowance = arith.muli %bounded, %per_byte : i64
    %scan_budget = arith.addi %allowance, %budget : i64
    cf.br ^try(%first, %scan_budget : i64,i64)
  ^try(%q: i64, %scan_work: i64):
    %candidate_work = arith.minui %budget, %scan_work : i64
    llvm.store %candidate_work, %work : i64, !llvm.ptr
    %r = llvm.call @rx_match_at(%prog, %z, %text, %q, %limit, %caps, %depth, %work) : (i64,i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %missed = arith.cmpi eq, %r, %m1 : i64
    cf.cond_br %missed, ^next, ^result
  ^result:
    %hit_test = arith.cmpi sge, %r, %z : i64
    cf.cond_br %hit_test, ^hit(%q, %r : i64,i64), ^limit_hit
  ^limit_hit:
    llvm.return %r : i64
  ^next:
    %done = arith.cmpi eq, %q, %last : i64
    cf.cond_br %done, ^miss, ^account
  ^account:
    %unused = llvm.load %work : !llvm.ptr -> i64
    %cost = arith.subi %candidate_work, %unused : i64
    %balance = arith.subi %scan_work, %cost : i64
    %has_work = arith.cmpi ne, %balance, %z : i64
    cf.cond_br %has_work, ^step, ^scan_limit
  ^scan_limit:
    llvm.return %exhausted_result : i64
  ^step:
    cf.cond_br %reverse, ^back, ^forward
  ^back:
    %previous = llvm.call @utf8_prev_at(%q, %low) : (i64,i64) -> i64
    cf.br ^try(%previous, %balance : i64,i64)
  ^forward:
    %n = llvm.call @rx_utf8_width(%text, %q, %limit) : (i64,i64,i64) -> i64
    %following = arith.addi %q, %n : i64
    %past = arith.cmpi ugt, %following, %high : i64
    cf.cond_br %past, ^miss, ^try(%following, %balance : i64,i64)
  ^hit(%st: i64, %en: i64):
    llvm.store %st, %sp : i64, !llvm.ptr
    llvm.store %en, %ep : i64, !llvm.ptr
    %cw0 = llvm.call @st64(%caps, %st) : (i64, i64) -> i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %capend = arith.addi %caps, %c8 : i64
    %cw1 = llvm.call @st64(%capend, %en) : (i64, i64) -> i64
    llvm.return %st : i64
  ^miss:
    llvm.return %m1 : i64
  }

  llvm.func @rx_capture(%caps: i64, %slot: i64) -> i64 attributes {no_inline} {
    %z = llvm.mlir.constant(0 : i64) : i64
    %o8 = llvm.mlir.constant(8 : i64) : i64
    %sixteen = llvm.mlir.constant(16 : i64) : i64
    %off = arith.muli %slot, %sixteen : i64
    %at = arith.addi %caps, %off : i64
    %start = llvm.call @ld64(%at) : (i64) -> i64
    %ea = arith.addi %at, %o8 : i64
    %end = llvm.call @ld64(%ea) : (i64) -> i64
    %ep = llvm.mlir.addressof @g_rx_match_end : !llvm.ptr
    llvm.store %end, %ep : i64, !llvm.ptr
    llvm.return %start : i64
  }

  llvm.func internal @rx_meta_byte(%byte: i64) -> i1 {
    cf.switch %byte : i64, [
      default: ^literal,
      36: ^meta, 40: ^meta, 41: ^meta, 42: ^meta, 43: ^meta, 46: ^meta,
      63: ^meta, 91: ^meta, 92: ^meta, 94: ^meta, 123: ^meta, 124: ^meta
    ]
  ^meta:
    %yes = arith.constant true
    llvm.return %yes : i1
  ^literal:
    %no = arith.constant false
    llvm.return %no : i1
  }

  llvm.func @rx_has_meta(%pat: i64, %len: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    cf.br ^loop(%zero : i64)
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %len : i64
    cf.cond_br %done, ^no, ^body
  ^body:
    %byte = llvm.call @load_byte(%pat, %i) : (i64,i64) -> i64
    %meta = llvm.call @rx_meta_byte(%byte) : (i64) -> i1
    %next = arith.addi %i, %one : i64
    cf.cond_br %meta, ^yes, ^loop(%next : i64)
  ^yes:
    llvm.return %one : i64
  ^no:
    llvm.return %zero : i64
  }

