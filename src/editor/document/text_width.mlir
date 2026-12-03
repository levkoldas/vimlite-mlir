// ---------------------------------------------------------------------------
// UTF-8 width and byte length
// ---------------------------------------------------------------------------
  llvm.func @get_tabstop() -> i64 {
    %p = llvm.mlir.addressof @g_tabstop : !llvm.ptr
    %v = llvm.load %p : !llvm.ptr -> i64
    llvm.return %v : i64
  }

  // Number of bytes in a valid UTF-8 lead, or zero if it cannot start a scalar.
  llvm.func internal @utf8_lead_length(%b: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %c194 = llvm.mlir.constant(194 : i64) : i64
    %c224 = llvm.mlir.constant(224 : i64) : i64
    %c240 = llvm.mlir.constant(240 : i64) : i64
    %c245 = llvm.mlir.constant(245 : i64) : i64
    %ascii = arith.cmpi ult, %b, %c128 : i64
    cf.cond_br %ascii, ^ret(%one : i64), ^multi
  ^multi:
    %range = arith.subi %b, %c194 : i64
    %allowed = arith.subi %c245, %c194 : i64
    %valid = arith.cmpi ult, %range, %allowed : i64
    cf.cond_br %valid, ^length, ^ret(%zero : i64)
  ^length:
    %short = arith.cmpi ult, %b, %c224 : i64
    %medium = arith.cmpi ult, %b, %c240 : i64
    %long_len = arith.select %medium, %three, %four : i64
    %len = arith.select %short, %two, %long_len : i64
    cf.br ^ret(%len : i64)
  ^ret(%n: i64):
    llvm.return %n : i64
  }

  llvm.func internal @is_unicode_scalar(%cp: i64) -> i1 {
    %surrogate = llvm.mlir.constant(55296 : i64) : i64
    %surrogate_size = llvm.mlir.constant(2048 : i64) : i64
    %past_unicode = llvm.mlir.constant(1114112 : i64) : i64
    %delta = arith.subi %cp, %surrogate : i64
    %not_surrogate = arith.cmpi uge, %delta, %surrogate_size : i64
    %in_range = arith.cmpi ult, %cp, %past_unicode : i64
    %valid = arith.andi %not_surrogate, %in_range : i1
    llvm.return %valid : i1
  }

  // Decode the next scalar from a nonempty byte span. Malformed input consumes
  // exactly one byte and returns -1, so it cannot hide valid text or separators.
  llvm.func internal @utf8_decode(%ptr: i64, %available: i64) -> !llvm.struct<(i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %six = llvm.mlir.constant(6 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c127 = llvm.mlir.constant(127 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %min_three = llvm.mlir.constant(2048 : i64) : i64
    %min_four = llvm.mlir.constant(65536 : i64) : i64
    %invalid = llvm.mlir.constant(-1 : i64) : i64
    %b = llvm.call @load_byte(%ptr, %zero) : (i64, i64) -> i64
    %ascii = arith.cmpi ult, %b, %c128 : i64
    cf.cond_br %ascii, ^result(%b, %one : i64, i64), ^multibyte
  ^multibyte:
    %len = llvm.call @utf8_lead_length(%b) : (i64) -> i64
    %has_lead = arith.cmpi ne, %len, %zero : i64
    %complete = arith.cmpi ule, %len, %available : i64
    %enough = arith.andi %has_lead, %complete : i1
    cf.cond_br %enough, ^start, ^result(%invalid, %one : i64, i64)
  ^start:
    %mask = arith.shrui %c127, %len : i64
    %prefix = arith.andi %b, %mask : i64
    cf.br ^tail(%one, %prefix : i64, i64)
  ^tail(%index: i64, %value: i64):
    %b_next = llvm.call @load_byte(%ptr, %index) : (i64, i64) -> i64
    %bits = arith.subi %b_next, %c128 : i64
    %valid_tail = arith.cmpi ult, %bits, %c64 : i64
    %shift = arith.shli %value, %six : i64
    %next_value = arith.ori %shift, %bits : i64
    %next_index = arith.addi %index, %one : i64
    cf.cond_br %valid_tail, ^more, ^result(%invalid, %one : i64, i64)
  ^more:
    %done = arith.cmpi eq, %next_index, %len : i64
    cf.cond_br %done, ^scalar, ^tail(%next_index, %next_value : i64, i64)
  ^scalar:
    %short = arith.cmpi eq, %len, %two : i64
    %medium = arith.cmpi eq, %len, %three : i64
    %min_long = arith.select %medium, %min_three, %min_four : i64
    %minimum = arith.select %short, %c128, %min_long : i64
    %not_overlong = arith.cmpi uge, %next_value, %minimum : i64
    %in_range = llvm.call @is_unicode_scalar(%next_value) : (i64) -> i1
    %valid = arith.andi %not_overlong, %in_range : i1
    cf.cond_br %valid, ^result(%next_value, %len : i64, i64), ^result(%invalid, %one : i64, i64)
  ^result(%cp: i64, %used: i64):
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %with_cp = llvm.insertvalue %cp, %empty[0] : !llvm.struct<(i64,i64)>
    %pair = llvm.insertvalue %used, %with_cp[1] : !llvm.struct<(i64,i64)>
    llvm.return %pair : !llvm.struct<(i64,i64)>
  }

  // Clamp to EOF or find the start of the containing UTF-8 scalar. A
  // malformed byte occupies its own position.
  llvm.func internal @utf8_scalar_start(%buf: i64, %len: i64, %offset: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %index = arith.minui %offset, %len : i64
    %end_of_text = arith.cmpi eq, %index, %len : i64
    cf.cond_br %end_of_text, ^out(%index : i64), ^scan(%index, %three : i64,i64)
  ^scan(%at: i64, %remaining: i64):
    %b = llvm.call @load_byte(%buf, %at) : (i64,i64) -> i64
    %low = arith.subi %b, %c128 : i64
    %continuation = arith.cmpi ult, %low, %c64 : i64
    %has_prev = arith.cmpi ne, %at, %zero : i64
    %within_scalar = arith.cmpi ne, %remaining, %zero : i64
    %may_continue = arith.andi %has_prev, %within_scalar : i1
    %rewind = arith.andi %continuation, %may_continue : i1
    cf.cond_br %rewind, ^previous, ^candidate
  ^previous:
    %prev = arith.subi %at, %one : i64
    %left = arith.subi %remaining, %one : i64
    cf.br ^scan(%prev, %left : i64,i64)
  ^candidate:
    %unchanged = arith.cmpi eq, %at, %index : i64
    cf.cond_br %unchanged, ^out(%index : i64), ^decode
  ^decode:
    %ptr = arith.addi %buf, %at : i64
    %available = arith.subi %len, %at : i64
    %scalar = llvm.call @utf8_decode(%ptr, %available) : (i64,i64) -> !llvm.struct<(i64,i64)>
    %width = llvm.extractvalue %scalar[1] : !llvm.struct<(i64,i64)>
    %end = arith.addi %at, %width : i64
    %contains = arith.cmpi ugt, %end, %index : i64
    %start = arith.select %contains, %at, %index : i64
    cf.br ^out(%start : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Controls and malformed bytes render as one printable replacement cell.
  llvm.func internal @text_scalar_printable(%cp: i64) -> i1 {
    %space = llvm.mlir.constant(32 : i64) : i64
    %del = llvm.mlir.constant(127 : i64) : i64
    %c1_end = llvm.mlir.constant(160 : i64) : i64
    %lo = arith.cmpi uge, %cp, %space : i64
    %hi = arith.cmpi ult, %cp, %del : i64
    %ascii = arith.andi %lo, %hi : i1
    %unicode = arith.cmpi sge, %cp, %c1_end : i64
    %printable = arith.ori %ascii, %unicode : i1
    llvm.return %printable : i1
  }

  llvm.func internal @text_scalar_width(%cp: i64, %col: i64, %tabstop: i64) -> i64 {
    %tab = llvm.mlir.constant(9 : i64) : i64
    %is_tab = arith.cmpi eq, %cp, %tab : i64
    cf.cond_br %is_tab, ^expand, ^scalar
  ^expand:
    %mod = arith.remui %col, %tabstop : i64
    %tab_width = arith.subi %tabstop, %mod : i64
    llvm.return %tab_width : i64
  ^scalar:
    %width = llvm.call @cp_width(%cp) : (i64) -> i64
    llvm.return %width : i64
  }

  llvm.func @utf8_len_at(%off: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %inside = arith.cmpi ult, %off, %len : i64
    cf.cond_br %inside, ^decode, ^past_end
  ^decode:
    %base = llvm.call @pt_borrow_text() : () -> i64
    %ptr = arith.addi %base, %off : i64
    %available = arith.subi %len, %off : i64
    %pair = llvm.call @utf8_decode(%ptr, %available) : (i64, i64) -> !llvm.struct<(i64,i64)>
    %n = llvm.extractvalue %pair[1] : !llvm.struct<(i64,i64)>
    llvm.return %n : i64
  ^past_end:
    llvm.return %one : i64
  }

  // Given a boundary after a scalar, find its start. A stray continuation byte
  // is one byte, not part of the nearest lead.
  llvm.func internal @utf8_prev_at(%off: i64, %floor: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %inside = arith.cmpi ugt, %off, %floor : i64
    cf.cond_br %inside, ^start, ^result(%off : i64)
  ^start:
    %last = arith.subi %off, %one : i64
    %base = llvm.call @pt_borrow_text() : () -> i64
    cf.br ^scan(%last, %one : i64, i64)
  ^scan(%pos: i64, %bytes: i64):
    %b = llvm.call @load_byte(%base, %pos) : (i64, i64) -> i64
    %low = arith.subi %b, %c128 : i64
    %continuation = arith.cmpi ult, %low, %c64 : i64
    cf.cond_br %continuation, ^back, ^candidate
  ^back:
    %more = arith.cmpi ult, %bytes, %four : i64
    %above = arith.cmpi ugt, %pos, %floor : i64
    %scan_more = arith.andi %more, %above : i1
    %prev = arith.subi %pos, %one : i64
    %count = arith.addi %bytes, %one : i64
    cf.cond_br %scan_more, ^scan(%prev, %count : i64, i64), ^result(%last : i64)
  ^candidate:
    %single = arith.cmpi eq, %bytes, %one : i64
    cf.cond_br %single, ^result(%last : i64), ^validate
  ^validate:
    %ptr = arith.addi %base, %pos : i64
    %decoded = llvm.call @utf8_decode(%ptr, %bytes) : (i64, i64) -> !llvm.struct<(i64,i64)>
    %used = llvm.extractvalue %decoded[1] : !llvm.struct<(i64,i64)>
    %match = arith.cmpi eq, %used, %bytes : i64
    %begin = arith.select %match, %pos, %last : i64
    cf.br ^result(%begin : i64)
  ^result(%offset: i64):
    llvm.return %offset : i64
  }

  // A display-column motion clamped to EOL should land on the last cell's
  // base, not on a zero-width suffix. An empty or mark-only line uses its start.
  llvm.func internal @last_display_cell_at(%end: i64, %start: i64) -> i64 {
    %cell = llvm.call @last_display_cell(%end, %start) : (i64,i64) -> !llvm.struct<(i64,i64)>
    %pos = llvm.extractvalue %cell[0] : !llvm.struct<(i64,i64)>
    llvm.return %pos : i64
  }

  // Also return the base's scalar width, without tab expansion.
  llvm.func internal @last_display_cell(%end: i64, %start: i64) -> !llvm.struct<(i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %empty = arith.cmpi eq, %end, %start : i64
    cf.cond_br %empty, ^out(%start, %zero : i64,i64), ^previous(%end : i64)
  ^previous(%limit: i64):
    %at = llvm.call @utf8_prev_at(%limit, %start) : (i64,i64) -> i64
    %bytes = arith.subi %limit, %at : i64
    // Single-byte scalars (including malformed bytes) always occupy a cell.
    %single = arith.cmpi eq, %bytes, %one : i64
    cf.cond_br %single, ^out(%at, %one : i64,i64), ^measure
  ^measure:
    %base = llvm.call @pt_borrow_text() : () -> i64
    %ptr = arith.addi %base, %at : i64
    %decoded = llvm.call @utf8_decode(%ptr, %bytes) : (i64,i64) -> !llvm.struct<(i64,i64)>
    %cp = llvm.extractvalue %decoded[0] : !llvm.struct<(i64,i64)>
    %width = llvm.call @cp_width(%cp) : (i64) -> i64
    %mark = arith.cmpi eq, %width, %zero : i64
    %not_first = arith.cmpi ugt, %at, %start : i64
    %skip = arith.andi %mark, %not_first : i1
    cf.cond_br %skip, ^previous(%at : i64), ^out(%at, %width : i64,i64)
  ^out(%pos: i64, %cells: i64):
    %empty_pair = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %with_pos = llvm.insertvalue %pos, %empty_pair[0] : !llvm.struct<(i64,i64)>
    %pair = llvm.insertvalue %cells, %with_pos[1] : !llvm.struct<(i64,i64)>
    llvm.return %pair : !llvm.struct<(i64,i64)>
  }

