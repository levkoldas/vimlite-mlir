// Text objects and character-find motions.

  llvm.mlir.global internal constant @tag_comment_prefix("--") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @tag_cdata_prefix("[CDATA[") : !llvm.array<7 x i8>

  llvm.mlir.global internal constant @m_find_miss("No matching character") : !llvm.array<21 x i8>

  llvm.func internal @find_miss() -> i64 {
    %message = llvm.mlir.addressof @m_find_miss : !llvm.ptr
    %length = arith.constant 21 : i64
    %reported = llvm.call @set_status_global(%message, %length) : (!llvm.ptr,i64) -> i64
    %failed = arith.constant -1 : i64
    llvm.return %failed : i64
  }

  // A match returns 1, explicit cancellation returns 0, and a missing
  // operand or match returns an error that stops scripted key playback.
  llvm.func @find_motion(%k: i64, %count: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %escape = llvm.mlir.constant(27 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %cr = llvm.mlir.constant(13 : i64) : i64
    %F = llvm.mlir.constant(70 : i64) : i64
    %t = llvm.mlir.constant(116 : i64) : i64
    %T = llvm.mlir.constant(84 : i64) : i64
    %unicode = arith.constant true
    %input = llvm.call @read_command_arg(%unicode) : (i1) -> i64
    %scalar = arith.cmpi sgt, %input, %zero : i64
    %cancel = arith.cmpi eq, %input, %escape : i64
    %linefeed = arith.cmpi eq, %input, %lf : i64
    %return = arith.cmpi eq, %input, %cr : i64
    %invalid_a = arith.ori %cancel, %linefeed : i1
    %invalid = arith.ori %invalid_a, %return : i1
    %f = arith.constant false
    %valid = arith.cmpi eq, %invalid, %f : i1
    %use = arith.andi %scalar, %valid : i1
    cf.cond_br %use, ^run(%input : i64), ^cancelled
  ^run(%target: i64):
    %is_F = arith.cmpi eq, %k, %F : i64
    %is_t = arith.cmpi eq, %k, %t : i64
    %is_T = arith.cmpi eq, %k, %T : i64
    %back = arith.ori %is_F, %is_T : i1
    %till = arith.ori %is_t, %is_T : i1
    %tp = llvm.mlir.addressof @g_find_target : !llvm.ptr
    %backp = llvm.mlir.addressof @g_find_back : !llvm.ptr
    %tillp = llvm.mlir.addressof @g_find_till : !llvm.ptr
    %back_v = arith.extui %back : i1 to i64
    %till_v = arith.extui %till : i1 to i64
    llvm.store %target, %tp : i64, !llvm.ptr
    llvm.store %back_v, %backp : i64, !llvm.ptr
    llvm.store %till_v, %tillp : i64, !llvm.ptr
    %fresh = arith.constant false
    %found = llvm.call @find_on_line(%target, %count, %back, %till, %fresh) : (i64,i64,i1,i1,i1) -> i64
    llvm.return %found : i64
  ^cancelled:
    %status = arith.minsi %input, %zero : i64
    llvm.return %status : i64
  }

  llvm.func @find_repeat(%reverse: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %tp = llvm.mlir.addressof @g_find_target : !llvm.ptr
    %target = llvm.load %tp : !llvm.ptr -> i64
    %none = arith.cmpi eq, %target, %zero : i64
    cf.cond_br %none, ^missing, ^run
  ^run:
    %cntp = llvm.mlir.addressof @g_count : !llvm.ptr
    %raw_count = llvm.load %cntp : !llvm.ptr -> i64
    %count = llvm.call @clamp_count(%raw_count) : (i64) -> i64
    %backp = llvm.mlir.addressof @g_find_back : !llvm.ptr
    %tillp = llvm.mlir.addressof @g_find_till : !llvm.ptr
    %back_v = llvm.load %backp : !llvm.ptr -> i64
    %till_v = llvm.load %tillp : !llvm.ptr -> i64
    %direction = arith.xori %back_v, %reverse : i64
    %back = arith.cmpi ne, %direction, %zero : i64
    %till = arith.cmpi ne, %till_v, %zero : i64
    // A single repeat must move past an adjacent till target. A counted
    // repeat can count that target because its final match is farther away.
    %one = llvm.mlir.constant(1 : i64) : i64
    %single = arith.cmpi eq, %count, %one : i64
    %skip = arith.andi %till, %single : i1
    %found = llvm.call @find_on_line(%target, %count, %back, %till, %skip) : (i64,i64,i1,i1,i1) -> i64
    llvm.return %found : i64
  ^missing:
    %failed = llvm.call @find_miss() : () -> i64
    llvm.return %failed : i64
  }

  // Scan scalar boundaries and publish only after all requested matches exist.
  llvm.func internal @find_on_line(%target: i64, %count: i64, %back: i1, %till: i1, %skip_adjacent: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %not_skip = arith.constant false
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %start = llvm.call @line_start(%line) : (i64) -> i64
    %end = llvm.call @line_end_offset(%line) : (i64) -> i64
    %base = llvm.call @pt_borrow_text() : () -> i64
    %ascii_end = llvm.mlir.constant(128 : i64) : i64
    %ascii = arith.cmpi ult, %target, %ascii_end : i64
    cf.cond_br %back, ^from_previous, ^from_next
  ^from_previous:
    cf.cond_br %ascii, ^ascii_backward, ^scan(%cur, %count, %skip_adjacent : i64,i64,i1)
  ^ascii_backward:
    %room = arith.cmpi ugt, %cur, %start : i64
    cf.cond_br %room, ^search_back, ^out
  ^search_back:
    %needle = arith.trunci %target : i64 to i8
    %skip_before = arith.extui %skip_adjacent : i1 to i64
    %first_back = arith.subi %cur, %skip_before : i64
    cf.br ^find_byte_back(%first_back, %count : i64,i64)
  ^find_byte_back(%upper: i64, %left_back: i64):
    %at_back = llvm.call @scan_byte_reverse(%base, %start, %upper, %needle) : (i64,i64,i64,i8) -> i64
    %miss_back = arith.cmpi slt, %at_back, %zero : i64
    cf.cond_br %miss_back, ^out, ^byte_found_back
  ^byte_found_back:
    %last_back = arith.cmpi eq, %left_back, %one : i64
    %following_back = arith.addi %at_back, %one : i64
    %rest_back = arith.subi %left_back, %one : i64
    cf.cond_br %last_back, ^endpoint(%at_back, %following_back : i64,i64), ^find_byte_back(%at_back, %rest_back : i64,i64)
  ^from_next:
    %next = llvm.call @word_next(%cur) : (i64) -> i64
    cf.cond_br %ascii, ^ascii_forward, ^scan(%next, %count, %skip_adjacent : i64,i64,i1)
  ^ascii_forward:
    // An ASCII target cannot occur inside a UTF-8 scalar. Skip the first
    // byte when repeating a till-motion that would otherwise stay put.
    %skip_bytes = arith.extui %skip_adjacent : i1 to i64
    %first = arith.addi %next, %skip_bytes : i64
    cf.br ^find_byte(%first, %count : i64,i64)
  ^find_byte(%from: i64, %left: i64):
    %at = llvm.call @scan_byte_to(%base, %from, %end, %target) : (i64,i64,i64,i64) -> i64
    %miss = arith.cmpi eq, %at, %end : i64
    cf.cond_br %miss, ^out, ^byte_found
  ^byte_found:
    %last = arith.cmpi eq, %left, %one : i64
    %following = arith.addi %at, %one : i64
    %rest = arith.subi %left, %one : i64
    cf.cond_br %last, ^endpoint(%at, %following : i64,i64), ^find_byte(%following, %rest : i64,i64)
  ^scan(%edge: i64, %remaining: i64, %skip: i1):
    cf.cond_br %back, ^scan_back, ^scan_forward
  ^scan_back:
    %past = arith.cmpi ule, %edge, %start : i64
    cf.cond_br %past, ^out, ^previous_scalar
  ^previous_scalar:
    %prev = llvm.call @utf8_prev_at(%edge, %start) : (i64,i64) -> i64
    cf.br ^candidate(%prev : i64)
  ^scan_forward:
    %at_end = arith.cmpi uge, %edge, %end : i64
    cf.cond_br %at_end, ^out, ^candidate(%edge : i64)
  ^candidate(%pos: i64):
    %address = arith.addi %base, %pos : i64
    %available = arith.subi %end, %pos : i64
    %decoded = llvm.call @utf8_decode(%address, %available) : (i64,i64) -> !llvm.struct<(i64,i64)>
    %scalar_value = llvm.extractvalue %decoded[0] : !llvm.struct<(i64,i64)>
    %scalar_bytes = llvm.extractvalue %decoded[1] : !llvm.struct<(i64,i64)>
    cf.br ^compare(%scalar_value, %scalar_bytes : i64,i64)
  ^compare(%cp: i64, %bytes: i64):
    %after = arith.addi %pos, %bytes : i64
    %next_edge = arith.select %back, %pos, %after : i64
    %match = arith.cmpi eq, %cp, %target : i64
    %use = arith.cmpi eq, %skip, %not_skip : i1
    %hit = arith.andi %match, %use : i1
    cf.cond_br %hit, ^found, ^scan(%next_edge, %remaining, %not_skip : i64,i64,i1)
  ^found:
    %more = arith.subi %remaining, %one : i64
    %done = arith.cmpi eq, %remaining, %one : i64
    cf.cond_br %done, ^endpoint(%pos, %after : i64,i64), ^scan(%next_edge, %more, %not_skip : i64,i64,i1)
  ^endpoint(%found_at: i64, %found_end: i64):
    cf.cond_br %till, ^till_endpoint, ^publish(%found_at : i64)
  ^till_endpoint:
    cf.cond_br %back, ^publish(%found_end : i64), ^till_forward
  ^till_forward:
    %before = llvm.call @utf8_prev_at(%found_at, %start) : (i64,i64) -> i64
    cf.br ^publish(%before : i64)
  ^publish(%dest: i64):
    llvm.store %dest, %curp : i64, !llvm.ptr
    llvm.call @vertical_goal_reset() : () -> ()
    llvm.return %one : i64
  ^out:
    %failed = llvm.call @find_miss() : () -> i64
    llvm.return %failed : i64
  }

// Set [g_op_start, g_op_end) and g_op_kind for the object introduced by %ch.
// A nonzero selection end supplies an existing characterwise Visual range.
  llvm.func @text_object(%ch: i64, %outer: i64, %count: i64, %selection_start: i64, %selection_end: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %w = llvm.mlir.constant(119 : i64) : i64
    %W = llvm.mlir.constant(87 : i64) : i64
    %p = llvm.mlir.constant(112 : i64) : i64
    %s = llvm.mlir.constant(115 : i64) : i64
    %t = llvm.mlir.constant(116 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %around = arith.cmpi ne, %outer, %z : i64
    %small = arith.cmpi eq, %ch, %w : i64
    %big = arith.cmpi eq, %ch, %W : i64
    %isword = arith.ori %small, %big : i1
    cf.cond_br %isword, ^word, ^parchk
  ^word:
    %wr = llvm.call @word_object(%cur, %big, %around, %count) : (i64,i1,i1,i64) -> i64
    llvm.return %wr : i64
  ^parchk:
    %ispar = arith.cmpi eq, %ch, %p : i64
    cf.cond_br %ispar, ^paragraph, ^sentchk
  ^sentchk:
    %iss = arith.cmpi eq, %ch, %s : i64
    cf.cond_br %iss, ^dosent, ^tagchk
  ^dosent:
    %sr = llvm.call @sentence_object(%cur, %around, %count) : (i64,i1,i64) -> i64
    llvm.return %sr : i64
  ^tagchk:
    %ist = arith.cmpi eq, %ch, %t : i64
    cf.cond_br %ist, ^dotag, ^pairchk
  ^dotag:
    %tr = llvm.call @tag_object(%cur, %around, %count, %selection_start, %selection_end) : (i64,i1,i64,i64,i64) -> i64
    llvm.return %tr : i64
  ^pairchk:
    %opch = llvm.call @pair_open(%ch) : (i64) -> i64
    %haspair = arith.cmpi ne, %opch, %z : i64
    cf.cond_br %haspair, ^dopair, ^linecheck
  ^dopair:
    %clch = llvm.call @pair_close(%ch) : (i64) -> i64
    %pr = llvm.call @paired_object(%opch, %clch, %cur, %around, %count, %selection_start, %selection_end) : (i64,i64,i64,i1,i64,i64,i64) -> i64
    llvm.return %pr : i64
  ^linecheck:
    %l = arith.constant 108 : i64
    %is_line = arith.cmpi eq, %ch, %l : i64
    cf.cond_br %is_line, ^line, ^fail
  ^line:
    %line_selection = llvm.call @line_object(%cur, %around) : (i64,i1) -> i64
    llvm.return %line_selection : i64
  ^paragraph:
    %par = llvm.call @paragraph_object(%cur, %around, %count) : (i64,i1,i64) -> i64
    llvm.return %par : i64
  ^fail:
    llvm.return %z : i64
  }

  llvm.func internal @line_object(%cur: i64, %around: i1) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    cf.cond_br %around, ^all, ^inner
  ^all:
    %lenp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %all_rows = llvm.call @object_range(%zero, %len, %two) : (i64,i64,i64) -> i64
    llvm.return %all_rows : i64
  ^inner:
    %row = llvm.call @current_line(%cur) : (i64) -> i64
    %start = llvm.call @line_start(%row) : (i64) -> i64
    %end = llvm.call @line_end_offset(%row) : (i64) -> i64
    %first = llvm.call @indent_ws_end(%start) : (i64) -> i64
    %has_content = arith.cmpi ult, %first, %end : i64
    cf.cond_br %has_content, ^trim, ^blank
  ^trim:
    %last = llvm.call @object_space_left(%end, %first) : (i64,i64) -> i64
    %trimmed = llvm.call @object_range(%first, %last, %one) : (i64,i64,i64) -> i64
    llvm.return %trimmed : i64
  ^blank:
    llvm.return %zero : i64
  }

  llvm.func internal @object_range(%start: i64, %end: i64, %kind: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %sp = llvm.mlir.addressof @g_op_start : !llvm.ptr
    %ep = llvm.mlir.addressof @g_op_end : !llvm.ptr
    %kp = llvm.mlir.addressof @g_op_kind : !llvm.ptr
    llvm.store %start, %sp : i64, !llvm.ptr
    llvm.store %end, %ep : i64, !llvm.ptr
    llvm.store %kind, %kp : i64, !llvm.ptr
    llvm.return %one : i64
  }

  llvm.func internal @object_extends(%lo: i64, %hi: i64, %selection_start: i64, %selection_end: i64) -> i1 {
    %zero = arith.constant 0 : i64
    %inactive = arith.cmpi eq, %selection_end, %zero : i64
    %covers_start = arith.cmpi ule, %lo, %selection_start : i64
    %covers_end = arith.cmpi uge, %hi, %selection_end : i64
    %covers = arith.andi %covers_start, %covers_end : i1
    %earlier = arith.cmpi ult, %lo, %selection_start : i64
    %later = arith.cmpi ugt, %hi, %selection_end : i64
    %larger = arith.ori %earlier, %later : i1
    %extends = arith.andi %covers, %larger : i1
    %ok = arith.ori %inactive, %extends : i1
    llvm.return %ok : i1
  }

  llvm.func @line_is_blank(%line: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %nl = llvm.mlir.constant(10 : i64) : i64
    %cr = llvm.mlir.constant(13 : i64) : i64
    %st = llvm.call @line_start(%line) : (i64) -> i64
    %b = llvm.call @doc_byte_at(%st) : (i64) -> i64
    %isnl = arith.cmpi eq, %b, %nl : i64
    %iscr = arith.cmpi eq, %b, %cr : i64
    %blank = arith.ori %isnl, %iscr : i1
    %v = arith.select %blank, %one, %z : i64
    llvm.return %v : i64
  }

  llvm.func internal @paragraph_blank(%line: i64) -> i1 {
    %start = llvm.call @line_start(%line) : (i64) -> i64
    %lenp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %blank = llvm.call @paragraph_blank_at(%start, %len) : (i64,i64) -> i1
    llvm.return %blank : i1
  }

  llvm.func internal @paragraph_blank_at(%start: i64, %limit: i64) -> i1 {
    %one = arith.constant 1 : i64
    %cr = arith.constant 13 : i64
    %lf = arith.constant 10 : i64
    %true = arith.constant true
    %false = arith.constant false
    %content = llvm.call @indent_ws_end(%start) : (i64) -> i64
    %eof = arith.cmpi uge, %content, %limit : i64
    cf.cond_br %eof, ^out(%true : i1), ^byte
  ^byte:
    %b = llvm.call @doc_byte_at(%content) : (i64) -> i64
    %newline = arith.cmpi eq, %b, %lf : i64
    cf.cond_br %newline, ^out(%true : i1), ^check_cr
  ^check_cr:
    %is_cr = arith.cmpi eq, %b, %cr : i64
    cf.cond_br %is_cr, ^after_cr, ^out(%false : i1)
  ^after_cr:
    %after = arith.addi %content, %one : i64
    %at_end = arith.cmpi uge, %after, %limit : i64
    cf.cond_br %at_end, ^out(%true : i1), ^check_lf
  ^check_lf:
    %next = llvm.call @doc_byte_at(%after) : (i64) -> i64
    %blank = arith.cmpi eq, %next, %lf : i64
    cf.br ^out(%blank : i1)
  ^out(%result: i1):
    llvm.return %result : i1
  }

  llvm.func internal @paragraph_run_start(%line: i64, %blank: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    cf.br ^back(%line : i64)
  ^back(%first: i64):
    %top = arith.cmpi eq, %first, %zero : i64
    cf.cond_br %top, ^out, ^previous
  ^previous:
    %prev = arith.subi %first, %one : i64
    %prev_blank = llvm.call @paragraph_blank(%prev) : (i64) -> i1
    %same = arith.cmpi eq, %prev_blank, %blank : i1
    cf.cond_br %same, ^back(%prev : i64), ^out
  ^out:
    llvm.return %first : i64
  }

  llvm.func internal @paragraph_run_end(%line: i64, %rows: i64, %blank: i1) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    cf.br ^forward(%line : i64)
  ^forward(%pos: i64):
    %bottom = arith.cmpi uge, %pos, %rows : i64
    cf.cond_br %bottom, ^out, ^after
  ^after:
    %row_blank = llvm.call @paragraph_blank(%pos) : (i64) -> i1
    %same = arith.cmpi eq, %row_blank, %blank : i1
    %next = arith.addi %pos, %one : i64
    cf.cond_br %same, ^forward(%next : i64), ^out
  ^out:
    llvm.return %pos : i64
  }

  llvm.func internal @paragraph_object(%cur: i64, %around: i1, %count: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %true = arith.constant true
    %false = arith.constant false
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %rows = llvm.call @real_line_count() : () -> i64
    %past = arith.cmpi uge, %line, %rows : i64
    cf.cond_br %past, ^fail, ^initial
  ^initial:
    %blank = llvm.call @paragraph_blank(%line) : (i64) -> i1
    %start = llvm.call @paragraph_run_start(%line, %blank) : (i64,i1) -> i64
    %end = llvm.call @paragraph_run_end(%line, %rows, %blank) : (i64,i64,i1) -> i64
    cf.cond_br %around, ^outer_start, ^inner(%end, %blank, %count : i64,i1,i64)
  ^inner(%stop: i64, %previous_blank: i1, %left: i64):
    %last = arith.cmpi eq, %left, %one : i64
    cf.cond_br %last, ^range(%start, %stop : i64,i64), ^inner_more
  ^inner_more:
    %has_rows = arith.cmpi ult, %stop, %rows : i64
    cf.cond_br %has_rows, ^inner_next, ^fail
  ^inner_next:
    %next_blank = arith.xori %previous_blank, %true : i1
    %next = llvm.call @paragraph_run_end(%stop, %rows, %next_blank) : (i64,i64,i1) -> i64
    %rest = arith.subi %left, %one : i64
    cf.br ^inner(%next, %next_blank, %rest : i64,i1,i64)
  ^outer_start:
    // Starting in blanks takes leading separators; starting in text takes
    // trailing separators (or leading ones at EOF).
    cf.cond_br %blank, ^outer_next(%end, %count : i64,i64), ^outer_body(%end, %count : i64,i64)
  ^outer_next(%pos: i64, %remaining: i64):
    %has_body = arith.cmpi ult, %pos, %rows : i64
    cf.cond_br %has_body, ^outer_scan, ^outer_eof
  ^outer_scan:
    %body_end = llvm.call @paragraph_run_end(%pos, %rows, %false) : (i64,i64,i1) -> i64
    cf.br ^outer_body(%body_end, %remaining : i64,i64)
  ^outer_eof:
    %single = arith.cmpi eq, %count, %one : i64
    %only_blanks = arith.andi %single, %blank : i1
    cf.cond_br %only_blanks, ^range(%start, %rows : i64,i64), ^fail
  ^outer_body(%right: i64, %wanted: i64):
    %done = arith.cmpi eq, %wanted, %one : i64
    cf.cond_br %done, ^outer_finish, ^outer_more
  ^outer_more:
    %following = llvm.call @paragraph_run_end(%right, %rows, %true) : (i64,i64,i1) -> i64
    %less = arith.subi %wanted, %one : i64
    cf.br ^outer_next(%following, %less : i64,i64)
  ^outer_finish:
    cf.cond_br %blank, ^range(%start, %right : i64,i64), ^outer_tail
  ^outer_tail:
    %at_end = arith.cmpi eq, %right, %rows : i64
    cf.cond_br %at_end, ^leading, ^outer_separator
  ^outer_separator:
    %after = llvm.call @paragraph_run_end(%right, %rows, %true) : (i64,i64,i1) -> i64
    cf.br ^range(%start, %after : i64,i64)
  ^leading:
    %leading_start = llvm.call @paragraph_run_start(%start, %true) : (i64,i1) -> i64
    cf.br ^range(%leading_start, %right : i64,i64)
  ^range(%lo: i64, %hi: i64):
    %lo_off = llvm.call @line_start(%lo) : (i64) -> i64
    %hi_off = llvm.call @line_start(%hi) : (i64) -> i64
    %ok = llvm.call @object_range(%lo_off, %hi_off, %two) : (i64,i64,i64) -> i64
    llvm.return %ok : i64
  ^fail:
    llvm.return %zero : i64
  }

  // Non-ASCII bytes share a class, so a class boundary cannot split a scalar.
  llvm.func internal @word_object_run_end(%base: i64, %pos: i64, %limit: i64, %big: i1, %class: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %after_first = arith.addi %pos, %one : i64
    // When a count reaches an empty row, its LF is a run by itself.
    %first_byte = llvm.call @load_byte(%base, %pos) : (i64,i64) -> i64
    %empty_row = arith.cmpi eq, %first_byte, %lf : i64
    cf.cond_br %empty_row, ^one_byte, ^scan(%after_first : i64)
  ^one_byte:
    llvm.return %after_first : i64
  ^scan(%at: i64):
    %past = arith.cmpi uge, %at, %limit : i64
    cf.cond_br %past, ^out, ^byte
  ^byte:
    %b = llvm.call @load_byte(%base, %at) : (i64,i64) -> i64
    %kind = llvm.call @word_byte_class(%b, %big) : (i64,i1) -> i64
    %same = arith.cmpi eq, %kind, %class : i64
    %same_row = arith.cmpi ne, %b, %lf : i64
    %keep = arith.andi %same, %same_row : i1
    %next = arith.addi %at, %one : i64
    cf.cond_br %keep, ^scan(%next : i64), ^out
  ^out:
    llvm.return %at : i64
  }

  llvm.func internal @word_object(%cur: i64, %big: i1, %around: i1, %count: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %false = arith.constant false
    %lenp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %inside = arith.cmpi ult, %cur, %len : i64
    cf.cond_br %inside, ^class, ^fail
  ^class:
    %base = llvm.call @pt_borrow_text() : () -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %start = llvm.call @line_start(%line) : (i64) -> i64
    %end = llvm.call @line_end_offset(%line) : (i64) -> i64
    %on_break = arith.cmpi eq, %cur, %end : i64
    %last_byte_pos = arith.subi %len, %one : i64
    %last_byte = llvm.call @load_byte(%base, %last_byte_pos) : (i64,i64) -> i64
    %final_break = arith.cmpi eq, %last_byte, %lf : i64
    %limit = arith.select %final_break, %last_byte_pos, %len : i64
    %b = llvm.call @load_byte(%base, %cur) : (i64,i64) -> i64
    %wanted = llvm.call @word_byte_class(%b, %big) : (i64,i1) -> i64
    cf.br ^back(%cur : i64)
  ^back(%left: i64):
    %at_start = arith.cmpi ule, %left, %start : i64
    cf.cond_br %at_start, ^begin, ^prior
  ^prior:
    %prev = arith.subi %left, %one : i64
    %prev_byte = llvm.call @load_byte(%base, %prev) : (i64,i64) -> i64
    %prev_class = llvm.call @word_byte_class(%prev_byte, %big) : (i64,i1) -> i64
    %prev_same = arith.cmpi eq, %prev_class, %wanted : i64
    cf.cond_br %prev_same, ^back(%prev : i64), ^begin
  ^begin:
    %on_word = arith.cmpi ne, %wanted, %zero : i64
    cf.br ^slot(%cur, %wanted, %count, %on_break : i64,i64,i64,i1)
  ^slot(%pos: i64, %kind: i64, %remaining: i64, %empty_start: i1):
    // A blank row has no inner word, but can precede a counted word.
    cf.cond_br %empty_start, ^slot_end(%pos : i64), ^read_run
  ^read_run:
    %run_stop = llvm.call @word_object_run_end(%base, %pos, %limit, %big, %kind) : (i64,i64,i64,i1,i64) -> i64
    cf.br ^slot_end(%run_stop : i64)
  ^slot_end(%run_end: i64):
    %has_word = arith.cmpi ne, %kind, %zero : i64
    cf.cond_br %around, ^outer, ^selected(%run_end, %run_end : i64,i64)
  ^outer:
    cf.cond_br %has_word, ^after_word, ^seek_word(%run_end : i64)
  ^after_word:
    %more_bytes = arith.cmpi ult, %run_end, %limit : i64
    cf.cond_br %more_bytes, ^trailing, ^selected(%run_end, %run_end : i64,i64)
  ^trailing:
    %trail_byte = llvm.call @load_byte(%base, %run_end) : (i64,i64) -> i64
    %trail_class = llvm.call @word_byte_class(%trail_byte, %big) : (i64,i1) -> i64
    %trail_space = arith.cmpi eq, %trail_class, %zero : i64
    %not_break = arith.cmpi ne, %trail_byte, %lf : i64
    %trailing_space = arith.andi %trail_space, %not_break : i1
    cf.cond_br %trailing_space, ^consume_space, ^selected(%run_end, %run_end : i64,i64)
  ^consume_space:
    %space_end = llvm.call @word_object_run_end(%base, %run_end, %limit, %big, %zero) : (i64,i64,i64,i1,i64) -> i64
    cf.br ^selected(%run_end, %space_end : i64,i64)
  ^seek_word(%seek: i64):
    // An around object starting in whitespace counts the next word, not
    // the whitespace, and does not also take that word's trailing space.
    %past = arith.cmpi uge, %seek, %limit : i64
    cf.cond_br %past, ^fail, ^seek_byte
  ^seek_byte:
    %seek_b = llvm.call @load_byte(%base, %seek) : (i64,i64) -> i64
    %seek_class = llvm.call @word_byte_class(%seek_b, %big) : (i64,i1) -> i64
    %space = arith.cmpi eq, %seek_class, %zero : i64
    %seek_next = arith.addi %seek, %one : i64
    %seek_lf = arith.cmpi eq, %seek_b, %lf : i64
    %advanced = arith.cmpi ugt, %seek, %pos : i64
    %possible_empty = arith.andi %seek_lf, %advanced : i1
    cf.cond_br %possible_empty, ^seek_empty, ^seek_classified
  ^seek_empty:
    %prior_pos = arith.subi %seek, %one : i64
    %prior_byte = llvm.call @load_byte(%base, %prior_pos) : (i64,i64) -> i64
    %empty = arith.cmpi eq, %prior_byte, %lf : i64
    cf.cond_br %empty, ^selected(%seek_next, %seek_next : i64,i64), ^seek_classified
  ^seek_classified:
    cf.cond_br %space, ^seek_word(%seek_next : i64), ^seek_end
  ^seek_end:
    %word_end = llvm.call @word_object_run_end(%base, %seek, %limit, %big, %seek_class) : (i64,i64,i64,i1,i64) -> i64
    cf.br ^selected(%word_end, %word_end : i64,i64)
  ^selected(%content_end: i64, %right: i64):
    %done = arith.cmpi eq, %remaining, %one : i64
    cf.cond_br %done, ^finish, ^advance
  ^advance:
    %has_more = arith.cmpi ult, %right, %limit : i64
    cf.cond_br %has_more, ^separator, ^fail
  ^separator:
    %after = llvm.call @load_byte(%base, %right) : (i64,i64) -> i64
    %row_break = arith.cmpi eq, %after, %lf : i64
    %after_break = arith.addi %right, %one : i64
    %next_pos = arith.select %row_break, %after_break, %right : i64
    %in_doc = arith.cmpi ult, %next_pos, %limit : i64
    cf.cond_br %in_doc, ^read_next, ^fail
  ^read_next:
    %next_byte = llvm.call @load_byte(%base, %next_pos) : (i64,i64) -> i64
    %next_class = llvm.call @word_byte_class(%next_byte, %big) : (i64,i1) -> i64
    %rest = arith.subi %remaining, %one : i64
    cf.br ^slot(%next_pos, %next_class, %rest, %false : i64,i64,i64,i1)
  ^finish:
    %no_trailing = arith.cmpi eq, %right, %content_end : i64
    %outer_word = arith.andi %around, %on_word : i1
    %take_leading = arith.andi %outer_word, %no_trailing : i1
    cf.cond_br %take_leading, ^leading, ^range(%left : i64)
  ^leading:
    %lead = llvm.call @object_space_left(%left, %start) : (i64,i64) -> i64
    %not_indent = arith.cmpi ugt, %lead, %start : i64
    %first = arith.select %not_indent, %lead, %left : i64
    cf.br ^range(%first : i64)
  ^range(%lo: i64):
    %ok = llvm.call @object_range(%lo, %right, %one) : (i64,i64,i64) -> i64
    llvm.return %ok : i64
  ^fail:
    llvm.return %zero : i64
  }

  llvm.func internal @object_space_left(%start: i64, %floor: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %space = llvm.mlir.constant(32 : i64) : i64
    %tab = llvm.mlir.constant(9 : i64) : i64
    cf.br ^loop(%start : i64)
  ^loop(%pos: i64):
    %at_start = arith.cmpi ule, %pos, %floor : i64
    cf.cond_br %at_start, ^out, ^step
  ^step:
    %prev = arith.subi %pos, %one : i64
    %b = llvm.call @doc_byte_at(%prev) : (i64) -> i64
    %sp = arith.cmpi eq, %b, %space : i64
    %tb = arith.cmpi eq, %b, %tab : i64
    %ws = arith.ori %sp, %tb : i1
    cf.cond_br %ws, ^loop(%prev : i64), ^out
  ^out:
    llvm.return %pos : i64
  }

  llvm.func @pair_open(%ch: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c91 = llvm.mlir.constant(91 : i64) : i64
    %c123 = llvm.mlir.constant(123 : i64) : i64
    %c60 = llvm.mlir.constant(60 : i64) : i64
    %c34 = llvm.mlir.constant(34 : i64) : i64
    %c39 = llvm.mlir.constant(39 : i64) : i64
    %c96 = llvm.mlir.constant(96 : i64) : i64
    %c41 = llvm.mlir.constant(41 : i64) : i64
    %c93 = llvm.mlir.constant(93 : i64) : i64
    %c125 = llvm.mlir.constant(125 : i64) : i64
    %c62 = llvm.mlir.constant(62 : i64) : i64
    %c98 = llvm.mlir.constant(98 : i64) : i64
    %c66 = llvm.mlir.constant(66 : i64) : i64
    %p1 = arith.cmpi eq, %ch, %c40 : i64
    %p2 = arith.cmpi eq, %ch, %c41 : i64
    %p3 = arith.cmpi eq, %ch, %c98 : i64
    %any1a = arith.ori %p1, %p2 : i1
    %any1 = arith.ori %any1a, %p3 : i1
    %b1 = arith.cmpi eq, %ch, %c91 : i64
    %b2 = arith.cmpi eq, %ch, %c93 : i64
    %any2 = arith.ori %b1, %b2 : i1
    %c1 = arith.cmpi eq, %ch, %c123 : i64
    %c2 = arith.cmpi eq, %ch, %c125 : i64
    %c3 = arith.cmpi eq, %ch, %c66 : i64
    %any3a = arith.ori %c1, %c2 : i1
    %any3 = arith.ori %any3a, %c3 : i1
    %a1 = arith.cmpi eq, %ch, %c60 : i64
    %a2 = arith.cmpi eq, %ch, %c62 : i64
    %any4 = arith.ori %a1, %a2 : i1
    %dq = arith.cmpi eq, %ch, %c34 : i64
    %sq = arith.cmpi eq, %ch, %c39 : i64
    %bt = arith.cmpi eq, %ch, %c96 : i64
    %o1 = arith.select %any1, %c40, %z : i64
    %o2 = arith.select %any2, %c91, %o1 : i64
    %o3 = arith.select %any3, %c123, %o2 : i64
    %o4 = arith.select %any4, %c60, %o3 : i64
    %o5 = arith.select %dq, %c34, %o4 : i64
    %o6 = arith.select %sq, %c39, %o5 : i64
    %r = arith.select %bt, %c96, %o6 : i64
    llvm.return %r : i64
  }

  llvm.func @pair_close(%ch: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c91 = llvm.mlir.constant(91 : i64) : i64
    %c123 = llvm.mlir.constant(123 : i64) : i64
    %c60 = llvm.mlir.constant(60 : i64) : i64
    %c41 = llvm.mlir.constant(41 : i64) : i64
    %c93 = llvm.mlir.constant(93 : i64) : i64
    %c125 = llvm.mlir.constant(125 : i64) : i64
    %c62 = llvm.mlir.constant(62 : i64) : i64
    %c34 = llvm.mlir.constant(34 : i64) : i64
    %c39 = llvm.mlir.constant(39 : i64) : i64
    %c96 = llvm.mlir.constant(96 : i64) : i64
    %c98 = llvm.mlir.constant(98 : i64) : i64
    %c66 = llvm.mlir.constant(66 : i64) : i64
    %p1 = arith.cmpi eq, %ch, %c40 : i64
    %p2 = arith.cmpi eq, %ch, %c41 : i64
    %p3 = arith.cmpi eq, %ch, %c98 : i64
    %any1a = arith.ori %p1, %p2 : i1
    %any1 = arith.ori %any1a, %p3 : i1
    %b1 = arith.cmpi eq, %ch, %c91 : i64
    %b2 = arith.cmpi eq, %ch, %c93 : i64
    %any2 = arith.ori %b1, %b2 : i1
    %c1 = arith.cmpi eq, %ch, %c123 : i64
    %c2 = arith.cmpi eq, %ch, %c125 : i64
    %c3 = arith.cmpi eq, %ch, %c66 : i64
    %any3a = arith.ori %c1, %c2 : i1
    %any3 = arith.ori %any3a, %c3 : i1
    %a1 = arith.cmpi eq, %ch, %c60 : i64
    %a2 = arith.cmpi eq, %ch, %c62 : i64
    %any4 = arith.ori %a1, %a2 : i1
    %dq = arith.cmpi eq, %ch, %c34 : i64
    %sq = arith.cmpi eq, %ch, %c39 : i64
    %bt = arith.cmpi eq, %ch, %c96 : i64
    %o1 = arith.select %any1, %c41, %z : i64
    %o2 = arith.select %any2, %c93, %o1 : i64
    %o3 = arith.select %any3, %c125, %o2 : i64
    %o4 = arith.select %any4, %c62, %o3 : i64
    %o5 = arith.select %dq, %c34, %o4 : i64
    %o6 = arith.select %sq, %c39, %o5 : i64
    %r = arith.select %bt, %c96, %o6 : i64
    llvm.return %r : i64
  }

  // Quotes are paired left to right on one line, with backslash parity.
  llvm.func internal @quote_object(%quote: i64, %cur: i64, %around: i1, %count: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %none = llvm.mlir.constant(-1 : i64) : i64
    %slash = llvm.mlir.constant(92 : i64) : i64
    %false = arith.constant false
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %start = llvm.call @line_start(%line) : (i64) -> i64
    %end = llvm.call @line_end_offset(%line) : (i64) -> i64
    cf.br ^scan(%start, %none, %none, %false : i64,i64,i64,i1)
  ^scan(%pos: i64, %open: i64, %previous_close: i64, %escaped: i1):
    %past = arith.cmpi uge, %pos, %end : i64
    cf.cond_br %past, ^fail, ^byte
  ^byte:
    %b = llvm.call @doc_byte_at(%pos) : (i64) -> i64
    %next = arith.addi %pos, %one : i64
    %unescaped = arith.cmpi eq, %escaped, %false : i1
    %q = arith.cmpi eq, %b, %quote : i64
    %hit = arith.andi %unescaped, %q : i1
    %bs = arith.cmpi eq, %b, %slash : i64
    %escape_next = arith.andi %unescaped, %bs : i1
    cf.cond_br %hit, ^delimiter, ^scan(%next, %open, %previous_close, %escape_next : i64,i64,i64,i1)
  ^delimiter:
    %has_open = arith.cmpi ne, %open, %none : i64
    cf.cond_br %has_open, ^pair, ^opening
  ^opening:
    %has_previous = arith.cmpi ne, %previous_close, %none : i64
    %ahead = arith.cmpi ugt, %pos, %cur : i64
    %gap = arith.andi %has_previous, %ahead : i1
    cf.cond_br %gap, ^bounds(%previous_close, %pos : i64,i64), ^scan(%next, %pos, %previous_close, %false : i64,i64,i64,i1)
  ^pair:
    %contains = arith.cmpi uge, %pos, %cur : i64
    cf.cond_br %contains, ^bounds(%open, %pos : i64,i64), ^scan(%next, %none, %pos, %false : i64,i64,i64,i1)
  ^bounds(%lo: i64, %hi: i64):
    %inside = arith.addi %lo, %one : i64
    cf.cond_br %around, ^outer, ^inner
  ^inner:
    // A counted inner quote includes the delimiters, but not outside space.
    %counted = arith.cmpi ugt, %count, %one : i64
    %after_quote = arith.addi %hi, %one : i64
    cf.cond_br %counted, ^range(%lo, %after_quote : i64,i64), ^range(%inside, %hi : i64,i64)
  ^outer:
    %after = arith.addi %hi, %one : i64
    %trailing = llvm.call @indent_ws_end(%after) : (i64) -> i64
    %has_trailing = arith.cmpi ugt, %trailing, %after : i64
    cf.cond_br %has_trailing, ^range(%lo, %trailing : i64,i64), ^leading
  ^leading:
    %leading = llvm.call @object_space_left(%lo, %start) : (i64,i64) -> i64
    cf.br ^range(%leading, %after : i64,i64)
  ^range(%first: i64, %last: i64):
    %ok = llvm.call @object_range(%first, %last, %one) : (i64,i64,i64) -> i64
    llvm.return %ok : i64
  ^fail:
    llvm.return %zero : i64
  }

  // Return +1 for an opening delimiter, -1 for a closing delimiter.
  llvm.func internal @pair_delta(%base: i64, %pos: i64, %open: i64, %close: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %minus_one = llvm.mlir.constant(-1 : i64) : i64
    %slash = llvm.mlir.constant(92 : i64) : i64
    %b = llvm.call @load_byte(%base, %pos) : (i64,i64) -> i64
    %opens = arith.cmpi eq, %b, %open : i64
    %closes = arith.cmpi eq, %b, %close : i64
    %delimiter = arith.ori %opens, %closes : i1
    cf.cond_br %delimiter, ^back(%pos : i64), ^out(%zero : i64)
  ^back(%at: i64):
    %start = arith.cmpi eq, %at, %zero : i64
    cf.cond_br %start, ^parity, ^prev
  ^prev:
    %prev_pos = arith.subi %at, %one : i64
    %prev_byte = llvm.call @load_byte(%base, %prev_pos) : (i64,i64) -> i64
    %escape = arith.cmpi eq, %prev_byte, %slash : i64
    cf.cond_br %escape, ^back(%prev_pos : i64), ^parity
  ^parity:
    %distance = arith.subi %pos, %at : i64
    %odd = arith.andi %distance, %one : i64
    %escaped = arith.cmpi ne, %odd, %zero : i64
    %sign = arith.select %opens, %one, %minus_one : i64
    %delta = arith.select %escaped, %zero, %sign : i64
    cf.br ^out(%delta : i64)
  ^out(%r: i64):
    llvm.return %r : i64
  }

  llvm.func internal @paired_object(%open: i64, %close: i64, %cur: i64, %around: i1, %count: i64, %selection_start: i64, %selection_end: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %minus_one = llvm.mlir.constant(-1 : i64) : i64
    %same = arith.cmpi eq, %open, %close : i64
    cf.cond_br %same, ^quote, ^generic
  ^quote:
    %qr = llvm.call @quote_object(%open, %cur, %around, %count) : (i64,i64,i1,i64) -> i64
    llvm.return %qr : i64
  ^generic:
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dlen = llvm.load %lp : !llvm.ptr -> i64
    %text = llvm.call @pt_borrow_text() : () -> i64
    %in_visual = arith.cmpi ne, %selection_end, %z : i64
    %origin = arith.select %in_visual, %selection_start, %cur : i64
    %inside = arith.cmpi ult, %origin, %dlen : i64
    cf.cond_br %inside, ^initial, ^fail
  ^initial:
    %at_cursor = llvm.call @pair_delta(%text, %origin, %open, %close) : (i64,i64,i64,i64) -> i64
    %at_open = arith.cmpi eq, %at_cursor, %one : i64
    %include = arith.extui %at_open : i1 to i64
    %edge = arith.addi %origin, %include : i64
    cf.br ^back(%edge, %z, %count, %z : i64,i64,i64,i64)
  ^back(%end: i64, %depth: i64, %left: i64, %resume: i64):
    %at_start = arith.cmpi eq, %end, %z : i64
    cf.cond_br %at_start, ^look_ahead, ^previous
  ^previous:
    %prev = arith.subi %end, %one : i64
    %delta = llvm.call @pair_delta(%text, %prev, %open, %close) : (i64,i64,i64,i64) -> i64
    %next_depth = arith.subi %depth, %delta : i64
    %unmatched = arith.cmpi slt, %next_depth, %z : i64
    cf.cond_br %unmatched, ^enclosing, ^back(%prev, %next_depth, %left, %resume : i64,i64,i64,i64)
  ^enclosing:
    %remaining = arith.subi %left, %one : i64
    %found = arith.cmpi eq, %remaining, %z : i64
    cf.cond_br %found, ^forward(%prev, %resume : i64,i64), ^back(%prev, %z, %remaining, %resume : i64,i64,i64,i64)
  ^look_ahead:
    %not_close = arith.cmpi ne, %at_cursor, %minus_one : i64
    %single = arith.cmpi eq, %count, %one : i64
    %first_search = arith.cmpi eq, %resume, %z : i64
    %next_pair = arith.andi %single, %not_close : i1
    %can_look = arith.andi %first_search, %next_pair : i1
    cf.cond_br %can_look, ^seek, ^fail
  ^seek:
    %cur_line = llvm.call @current_line(%origin) : (i64) -> i64
    %line_end = llvm.call @line_end_offset(%cur_line) : (i64) -> i64
    %after_cur = arith.addi %origin, %one : i64
    cf.br ^seek_open(%after_cur : i64)
  ^seek_open(%from: i64):
    %opener = llvm.call @scan_byte_to(%text, %from, %line_end, %open) : (i64,i64,i64,i64) -> i64
    %missing = arith.cmpi eq, %opener, %line_end : i64
    cf.cond_br %missing, ^fail, ^check_open
  ^check_open:
    %opener_delta = llvm.call @pair_delta(%text, %opener, %open, %close) : (i64,i64,i64,i64) -> i64
    %real_open = arith.cmpi eq, %opener_delta, %one : i64
    %after_candidate = arith.addi %opener, %one : i64
    cf.cond_br %real_open, ^forward(%opener, %z : i64,i64), ^seek_open(%after_candidate : i64)
  ^forward(%opening: i64, %resume_at: i64):
    %after_open = arith.addi %opening, %one : i64
    %from_open = arith.maxui %after_open, %resume_at : i64
    cf.br ^scan(%from_open, %z : i64,i64)
  ^scan(%pos: i64, %nested: i64):
    %eof = arith.cmpi uge, %pos, %dlen : i64
    cf.cond_br %eof, ^fail, ^byte
  ^byte:
    %forward_delta = llvm.call @pair_delta(%text, %pos, %open, %close) : (i64,i64,i64,i64) -> i64
    %depth_after = arith.addi %nested, %forward_delta : i64
    %matched = arith.cmpi slt, %depth_after, %z : i64
    %next = arith.addi %pos, %one : i64
    cf.cond_br %matched, ^bounds(%pos, %next : i64,i64), ^scan(%next, %depth_after : i64,i64)
  ^bounds(%closing: i64, %after_close: i64):
    cf.cond_br %around, ^range(%opening, %after_close : i64,i64), ^inner
  ^inner:
    %line_open = llvm.call @current_line(%opening) : (i64) -> i64
    %line_close = llvm.call @current_line(%closing) : (i64) -> i64
    %same_line = arith.cmpi eq, %line_open, %line_close : i64
    cf.cond_br %same_line, ^range(%after_open, %closing : i64,i64), ^multiline
  ^multiline:
    %open_end = llvm.call @line_end_offset(%line_open) : (i64) -> i64
    %only_break = arith.cmpi eq, %after_open, %open_end : i64
    %skip_break = arith.extui %only_break : i1 to i64
    %first = arith.addi %after_open, %skip_break : i64
    %close_start = llvm.call @line_start(%line_close) : (i64) -> i64
    %close_content = llvm.call @indent_ws_end(%close_start) : (i64) -> i64
    %indented_close = arith.cmpi eq, %close_content, %closing : i64
    // Preserve one delimiter-line break, not both surrounding the body.
    %close_break = arith.subi %close_start, %one : i64
    %before_close_row = arith.addi %close_break, %skip_break : i64
    %last = arith.select %indented_close, %before_close_row, %closing : i64
    %bounded_last = arith.maxui %first, %last : i64
    cf.br ^range(%first, %bounded_last : i64,i64)
  ^range(%lo: i64, %hi: i64):
    // For an enclosing pair, neither scan needs to revisit the matched pair.
    %extends = llvm.call @object_extends(%lo, %hi, %selection_start, %selection_end) : (i64,i64,i64,i64) -> i1
    cf.cond_br %extends, ^commit, ^back(%opening, %z, %one, %after_close : i64,i64,i64,i64)
  ^commit:
    %ok = llvm.call @object_range(%lo, %hi, %one) : (i64,i64,i64) -> i64
    llvm.return %ok : i64
  ^fail:
    llvm.return %z : i64
  }

  llvm.func internal @sentence_closer(%byte: i64) -> i1 {
    %double = llvm.mlir.constant(34 : i64) : i64
    %single = llvm.mlir.constant(39 : i64) : i64
    %paren = llvm.mlir.constant(41 : i64) : i64
    %bracket = llvm.mlir.constant(93 : i64) : i64
    %dq = arith.cmpi eq, %byte, %double : i64
    %sq = arith.cmpi eq, %byte, %single : i64
    %rp = arith.cmpi eq, %byte, %paren : i64
    %rb = arith.cmpi eq, %byte, %bracket : i64
    %quotes = arith.ori %dq, %sq : i1
    %brackets = arith.ori %rp, %rb : i1
    %close = arith.ori %quotes, %brackets : i1
    llvm.return %close : i1
  }

  // A sentence mark terminates only before whitespace or EOF, optionally
  // followed by closing quotes and brackets.
  llvm.func internal @sentence_break(%base: i64, %pos: i64, %limit: i64, %b: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %dot = llvm.mlir.constant(46 : i64) : i64
    %bang = llvm.mlir.constant(33 : i64) : i64
    %question = llvm.mlir.constant(63 : i64) : i64
    %d = arith.cmpi eq, %b, %dot : i64
    %e = arith.cmpi eq, %b, %bang : i64
    %q = arith.cmpi eq, %b, %question : i64
    %de = arith.ori %d, %e : i1
    %mark = arith.ori %de, %q : i1
    %next = arith.addi %pos, %one : i64
    cf.cond_br %mark, ^closers(%next : i64), ^out(%pos : i64)
  ^closers(%end: i64):
    %eof = arith.cmpi uge, %end, %limit : i64
    cf.cond_br %eof, ^out(%end : i64), ^test
  ^test:
    %c = llvm.call @load_byte(%base, %end) : (i64,i64) -> i64
    %close = llvm.call @sentence_closer(%c) : (i64) -> i1
    %after = arith.addi %end, %one : i64
    cf.cond_br %close, ^closers(%after : i64), ^space
  ^space:
    %ws = llvm.call @is_ws_byte(%c) : (i64) -> i64
    %blank = arith.cmpi ne, %ws, %zero : i64
    %boundary = arith.select %blank, %end, %pos : i64
    cf.br ^out(%boundary : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // %pos is the LF at the end of a nonfinal row.
  llvm.func internal @sentence_blank_after(%pos: i64, %limit: i64) -> i1 {
    %one = arith.constant 1 : i64
    %after = arith.addi %pos, %one : i64
    %blank = llvm.call @paragraph_blank_at(%after, %limit) : (i64,i64) -> i1
    llvm.return %blank : i1
  }

  llvm.func internal @sentence_content_end(%base: i64, %word: i64, %limit: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    cf.br ^forward(%word, %word : i64,i64)
  ^forward(%scan: i64, %content_end: i64):
    %eof = arith.cmpi uge, %scan, %limit : i64
    cf.cond_br %eof, ^out(%content_end : i64), ^step
  ^step:
    %byte = llvm.call @load_byte(%base, %scan) : (i64,i64) -> i64
    %row_end = arith.cmpi eq, %byte, %lf : i64
    cf.cond_br %row_end, ^end_row, ^mark
  ^end_row:
    %block_end = llvm.call @sentence_blank_after(%scan, %limit) : (i64,i64) -> i1
    cf.cond_br %block_end, ^out(%content_end : i64), ^keep
  ^mark:
    %end = llvm.call @sentence_break(%base, %scan, %limit, %byte) : (i64,i64,i64,i64) -> i64
    %is_break = arith.cmpi ne, %end, %scan : i64
    cf.cond_br %is_break, ^out(%end : i64), ^keep
  ^keep:
    %ws = llvm.call @is_ws_byte(%byte) : (i64) -> i64
    %text = arith.cmpi eq, %ws, %zero : i64
    %after = arith.addi %scan, %one : i64
    %new_end = arith.select %text, %after, %content_end : i64
    cf.br ^forward(%after, %new_end : i64,i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Follow separators to the next sentence. For the final around endpoint,
  // preserve blank lines that separate paragraphs.
  llvm.func internal @sentence_space_end(%base: i64, %start: i64, %limit: i64, %stop_at_blank: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    cf.br ^scan(%start : i64)
  ^scan(%pos: i64):
    %eof = arith.cmpi uge, %pos, %limit : i64
    cf.cond_br %eof, ^out, ^byte
  ^byte:
    %b = llvm.call @load_byte(%base, %pos) : (i64,i64) -> i64
    %is_lf = arith.cmpi eq, %b, %lf : i64
    %check_blank = arith.andi %is_lf, %stop_at_blank : i1
    cf.cond_br %check_blank, ^row, ^ws
  ^row:
    %block_end = llvm.call @sentence_blank_after(%pos, %limit) : (i64,i64) -> i1
    cf.cond_br %block_end, ^out, ^ws
  ^ws:
    %kind = llvm.call @is_ws_byte(%b) : (i64) -> i64
    %space = arith.cmpi ne, %kind, %zero : i64
    %next = arith.addi %pos, %one : i64
    cf.cond_br %space, ^scan(%next : i64), ^out
  ^out:
    llvm.return %pos : i64
  }

  llvm.func internal @sentence_object(%cur: i64, %around: i1, %count: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %false = arith.constant false
    %true = arith.constant true
    %inner = arith.cmpi eq, %around, %false : i1
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dl = llvm.load %dlp : !llvm.ptr -> i64
    %inside = arith.cmpi ult, %cur, %dl : i64
    cf.cond_br %inside, ^bound, ^fail
  ^bound:
    %base = llvm.call @pt_borrow_text() : () -> i64
    %last = arith.subi %dl, %one : i64
    %last_byte = llvm.call @load_byte(%base, %last) : (i64,i64) -> i64
    %terminated = arith.cmpi eq, %last_byte, %lf : i64
    %limit = arith.select %terminated, %last, %dl : i64
    %editable = arith.cmpi ult, %cur, %limit : i64
    cf.cond_br %editable, ^initial, ^fail
  ^initial:
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %blank = llvm.call @paragraph_blank(%line) : (i64) -> i1
    cf.cond_br %blank, ^blank_rows, ^back(%cur, %line : i64,i64)
  ^blank_rows:
    %blank_line = llvm.call @paragraph_run_start(%line, %true) : (i64,i1) -> i64
    %blank_start = llvm.call @line_start(%blank_line) : (i64) -> i64
    %single = arith.cmpi eq, %count, %one : i64
    %only_blanks = arith.andi %inner, %single : i1
    cf.cond_br %only_blanks, ^blank_range, ^start(%blank_start, %true : i64,i1)
  ^blank_range:
    %rows = llvm.call @real_line_count() : () -> i64
    %next_line = llvm.call @paragraph_run_end(%line, %rows, %true) : (i64,i64,i1) -> i64
    %next_start = llvm.call @line_start(%next_line) : (i64) -> i64
    %blank_end = arith.minui %next_start, %limit : i64
    cf.br ^range(%blank_start, %blank_end : i64,i64)
  ^back(%pos: i64, %row: i64):
    %at_start = arith.cmpi eq, %pos, %zero : i64
    cf.cond_br %at_start, ^start(%zero, %false : i64,i1), ^previous
  ^previous:
    %prev = arith.subi %pos, %one : i64
    %prev_byte = llvm.call @load_byte(%base, %prev) : (i64,i64) -> i64
    %prev_break = arith.cmpi eq, %prev_byte, %lf : i64
    cf.cond_br %prev_break, ^prev_row, ^prior_mark
  ^prev_row:
    %prev_line = arith.subi %row, %one : i64
    %prev_blank = llvm.call @paragraph_blank(%prev_line) : (i64) -> i1
    cf.cond_br %prev_blank, ^start(%pos, %false : i64,i1), ^back(%prev, %prev_line : i64,i64)
  ^prior_mark:
    %br = llvm.call @sentence_break(%base, %prev, %limit, %prev_byte) : (i64,i64,i64,i64) -> i64
    %has_break = arith.cmpi ne, %br, %prev : i64
    %before = arith.cmpi ule, %br, %cur : i64
    %prior = arith.andi %has_break, %before : i1
    cf.cond_br %prior, ^mark_start, ^back(%prev, %row : i64,i64)
  ^mark_start:
    // An immediately following LF belongs to the preceding sentence's row.
    %separator_byte = llvm.call @load_byte(%base, %br) : (i64,i64) -> i64
    %starts_with_lf = arith.cmpi eq, %separator_byte, %lf : i64
    %prior_row = arith.cmpi ult, %br, %cur : i64
    %skip_lf = arith.andi %starts_with_lf, %prior_row : i1
    %skip = arith.extui %skip_lf : i1 to i64
    %separator = arith.addi %br, %skip : i64
    cf.br ^start(%separator, %true : i64,i1)
  ^start(%sep: i64, %has_prior: i1):
    %word = llvm.call @sentence_space_end(%base, %sep, %limit, %false) : (i64,i64,i64,i1) -> i64
    %on_space = arith.cmpi ult, %cur, %word : i64
    %between = arith.andi %on_space, %has_prior : i1
    %no_sentence = arith.cmpi eq, %word, %limit : i64
    %first = arith.select %on_space, %sep, %word : i64
    cf.cond_br %no_sentence, ^range(%first, %word : i64,i64), ^leading
  ^leading:
    %count_leading = arith.andi %between, %inner : i1
    %needed = arith.extui %count_leading : i1 to i64
    %remaining = arith.subi %count, %needed : i64
    %only_space = arith.cmpi eq, %remaining, %zero : i64
    cf.cond_br %only_space, ^range(%first, %word : i64,i64), ^body(%word, %remaining : i64,i64)
  ^body(%from: i64, %left: i64):
    %sentence_end = llvm.call @sentence_content_end(%base, %from, %limit) : (i64,i64,i64) -> i64
    %done = arith.cmpi eq, %left, %one : i64
    cf.cond_br %done, ^finish, ^more
  ^more:
    %next = llvm.call @sentence_space_end(%base, %sentence_end, %limit, %false) : (i64,i64,i64,i1) -> i64
    %has_space = arith.cmpi ugt, %next, %sentence_end : i64
    %count_space = arith.andi %inner, %has_space : i1
    %space_slot = arith.extui %count_space : i1 to i64
    %after_body = arith.subi %left, %one : i64
    %rest = arith.subi %after_body, %space_slot : i64
    %only_separator = arith.cmpi eq, %rest, %zero : i64
    %eof = arith.cmpi eq, %next, %limit : i64
    cf.cond_br %only_separator, ^range(%first, %next : i64,i64), ^continue
  ^continue:
    cf.cond_br %eof, ^finish, ^body(%next, %rest : i64,i64)
  ^finish:
    %not_between = arith.cmpi eq, %between, %false : i1
    %extend = arith.andi %around, %not_between : i1
    cf.cond_br %extend, ^trailing, ^range(%first, %sentence_end : i64,i64)
  ^trailing:
    %right = llvm.call @sentence_space_end(%base, %sentence_end, %limit, %true) : (i64,i64,i64,i1) -> i64
    %extended = arith.cmpi ugt, %right, %sentence_end : i64
    %lo = arith.select %extended, %first, %sep : i64
    cf.br ^range(%lo, %right : i64,i64)
  ^range(%lo2: i64, %hi: i64):
    %ok = llvm.call @object_range(%lo2, %hi, %one) : (i64,i64,i64) -> i64
    llvm.return %ok : i64
  ^fail:
    llvm.return %zero : i64
  }

  llvm.func internal @tag_name_byte(%b: i64, %initial: i1) -> i1 {
    %c9 = llvm.mlir.constant(9 : i64) : i64
    %c25 = llvm.mlir.constant(25 : i64) : i64
    %upper_bit = llvm.mlir.constant(32 : i64) : i64
    %dash = llvm.mlir.constant(45 : i64) : i64
    %dot = llvm.mlir.constant(46 : i64) : i64
    %digit = llvm.mlir.constant(48 : i64) : i64
    %colon = llvm.mlir.constant(58 : i64) : i64
    %underscore = llvm.mlir.constant(95 : i64) : i64
    %a = llvm.mlir.constant(97 : i64) : i64
    %high = llvm.mlir.constant(128 : i64) : i64
    %false = arith.constant false
    %lower = arith.ori %b, %upper_bit : i64
    %letter_index = arith.subi %lower, %a : i64
    %is_letter = arith.cmpi ule, %letter_index, %c25 : i64
    %is_high = arith.cmpi uge, %b, %high : i64
    %is_colon = arith.cmpi eq, %b, %colon : i64
    %is_underscore = arith.cmpi eq, %b, %underscore : i64
    %word = arith.ori %is_letter, %is_high : i1
    %punct = arith.ori %is_colon, %is_underscore : i1
    %first = arith.ori %word, %punct : i1
    %digit_index = arith.subi %b, %digit : i64
    %is_digit = arith.cmpi ule, %digit_index, %c9 : i64
    %is_dash = arith.cmpi eq, %b, %dash : i64
    %is_dot = arith.cmpi eq, %b, %dot : i64
    %punct2 = arith.ori %is_dash, %is_dot : i1
    %more = arith.ori %is_digit, %punct2 : i1
    %eligible = arith.select %initial, %false, %more : i1
    %valid = arith.ori %first, %eligible : i1
    llvm.return %valid : i1
  }

  // Comments and CDATA repeat their tail byte; processing instructions do not.
  llvm.func internal @tag_skip_section(%base: i64, %from: i64, %limit: i64, %tail: i64, %repeat_tail: i1) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %extra = arith.extui %repeat_tail : i1 to i64
    %width = arith.addi %one, %extra : i64
    %gt = llvm.mlir.constant(62 : i64) : i64
    %first = arith.addi %from, %width : i64
    cf.br ^scan(%first : i64)
  ^scan(%start: i64):
    %pos = llvm.call @scan_byte_to(%base, %start, %limit, %gt) : (i64,i64,i64,i64) -> i64
    %past = arith.cmpi eq, %pos, %limit : i64
    cf.cond_br %past, ^out(%limit : i64), ^tail_byte
  ^tail_byte:
    %next = arith.addi %pos, %one : i64
    %prev = arith.subi %pos, %one : i64
    %b = llvm.call @load_byte(%base, %prev) : (i64,i64) -> i64
    %match = arith.cmpi eq, %b, %tail : i64
    cf.cond_br %match, ^check_width, ^scan(%next : i64)
  ^check_width:
    cf.cond_br %repeat_tail, ^second_byte, ^out(%next : i64)
  ^second_byte:
    %head = arith.subi %pos, %width : i64
    %b1 = llvm.call @load_byte(%base, %head) : (i64,i64) -> i64
    %twice = arith.cmpi eq, %b1, %tail : i64
    cf.cond_br %twice, ^out(%next : i64), ^scan(%next : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Find a tag token, returning (start, end, name start, name length, kind).
  // Skip self-closing tags, comments, CDATA and declarations.
  llvm.func internal @tag_next(%base: i64, %from: i64, %search_end: i64, %limit: i64) -> !llvm.struct<(i64,i64,i64,i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %seven = llvm.mlir.constant(7 : i64) : i64
    %bang = llvm.mlir.constant(33 : i64) : i64
    %dq = llvm.mlir.constant(34 : i64) : i64
    %sq = llvm.mlir.constant(39 : i64) : i64
    %dash = llvm.mlir.constant(45 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %lt = llvm.mlir.constant(60 : i64) : i64
    %gt = llvm.mlir.constant(62 : i64) : i64
    %question = llvm.mlir.constant(63 : i64) : i64
    %lb = llvm.mlir.constant(91 : i64) : i64
    %rb = llvm.mlir.constant(93 : i64) : i64
    %true = arith.constant true
    %false = arith.constant false
    %scan_limit = arith.minui %search_end, %limit : i64
    cf.br ^scan(%from : i64)
  ^scan(%scan_from: i64):
    %pos = llvm.call @scan_byte_to(%base, %scan_from, %scan_limit, %lt) : (i64,i64,i64,i64) -> i64
    %past = arith.cmpi eq, %pos, %scan_limit : i64
    %next = arith.addi %pos, %one : i64
    %short = arith.cmpi uge, %next, %limit : i64
    %done = arith.ori %past, %short : i1
    cf.cond_br %done, ^out(%zero, %zero, %zero, %zero, %zero : i64,i64,i64,i64,i64), ^prefix
  ^prefix:
    %head = llvm.call @load_byte(%base, %next) : (i64,i64) -> i64
    %declaration = arith.cmpi eq, %head, %bang : i64
    %processing = arith.cmpi eq, %head, %question : i64
    %close = arith.cmpi eq, %head, %slash : i64
    %after_prefix = arith.addi %next, %one : i64
    cf.cond_br %processing, ^skip_processing, ^special_check
  ^skip_processing:
    %after_processing = llvm.call @tag_skip_section(%base, %after_prefix, %limit, %question, %false) : (i64,i64,i64,i64,i1) -> i64
    cf.br ^scan(%after_processing : i64)
  ^special_check:
    cf.cond_br %declaration, ^special_kind, ^name_start
  ^special_kind:
    %has_prefix = arith.cmpi ult, %after_prefix, %limit : i64
    cf.cond_br %has_prefix, ^special_char, ^attrs(%after_prefix, %zero, %zero, %zero, %zero, %zero : i64,i64,i64,i64,i64,i64)
  ^special_char:
    %marker = llvm.call @load_byte(%base, %after_prefix) : (i64,i64) -> i64
    %comment = arith.cmpi eq, %marker, %dash : i64
    %cdata = arith.cmpi eq, %marker, %lb : i64
    %is_section = arith.ori %comment, %cdata : i1
    cf.cond_br %is_section, ^section_prefix, ^attrs(%after_prefix, %zero, %zero, %zero, %zero, %zero : i64,i64,i64,i64,i64,i64)
  ^section_prefix:
    %prefix_len = arith.select %comment, %two, %seven : i64
    %available = arith.subi %limit, %after_prefix : i64
    %enough = arith.cmpi uge, %available, %prefix_len : i64
    cf.cond_br %enough, ^section_test, ^attrs(%after_prefix, %zero, %zero, %zero, %zero, %zero : i64,i64,i64,i64,i64,i64)
  ^section_test:
    %comment_ptr = llvm.mlir.addressof @tag_comment_prefix : !llvm.ptr
    %cdata_ptr = llvm.mlir.addressof @tag_cdata_prefix : !llvm.ptr
    %expected_ptr = arith.select %comment, %comment_ptr, %cdata_ptr : !llvm.ptr
    %expected = llvm.ptrtoint %expected_ptr : !llvm.ptr to i64
    %prefix_ptr = arith.addi %base, %after_prefix : i64
    %prefix_match = llvm.call @str_eq_n(%expected, %prefix_ptr, %prefix_len) : (i64,i64,i64) -> i64
    %section_match = arith.cmpi ne, %prefix_match, %zero : i64
    cf.cond_br %section_match, ^section, ^attrs(%after_prefix, %zero, %zero, %zero, %zero, %zero : i64,i64,i64,i64,i64,i64)
  ^section:
    %tail = arith.select %comment, %dash, %rb : i64
    %content = arith.addi %after_prefix, %prefix_len : i64
    %after_section = llvm.call @tag_skip_section(%base, %content, %limit, %tail, %true) : (i64,i64,i64,i64,i1) -> i64
    cf.br ^scan(%after_section : i64)
  ^name_start:
    %name = arith.select %close, %after_prefix, %next : i64
    %name_past = arith.cmpi uge, %name, %limit : i64
    cf.cond_br %name_past, ^scan(%name : i64), ^name_first
  ^name_first:
    %first = llvm.call @load_byte(%base, %name) : (i64,i64) -> i64
    %valid = llvm.call @tag_name_byte(%first, %true) : (i64,i1) -> i1
    %after_first = arith.addi %name, %one : i64
    %kind = arith.select %close, %two, %one : i64
    cf.cond_br %valid, ^name_tail(%after_first : i64), ^scan(%next : i64)
  ^name_tail(%end: i64):
    %name_end = arith.cmpi uge, %end, %limit : i64
    cf.cond_br %name_end, ^scan(%end : i64), ^name_byte
  ^name_byte:
    %nb = llvm.call @load_byte(%base, %end) : (i64,i64) -> i64
    %part = llvm.call @tag_name_byte(%nb, %false) : (i64,i1) -> i1
    %advance = arith.addi %end, %one : i64
    cf.cond_br %part, ^name_tail(%advance : i64), ^name_done
  ^name_done:
    %gt_after_name = arith.cmpi eq, %nb, %gt : i64
    %slash_after_name = arith.cmpi eq, %nb, %slash : i64
    %name_ws = llvm.call @is_ws_byte(%nb) : (i64) -> i64
    %ws_after_name = arith.cmpi ne, %name_ws, %zero : i64
    %delimiter = arith.ori %gt_after_name, %slash_after_name : i1
    %separated = arith.ori %delimiter, %ws_after_name : i1
    %len = arith.subi %end, %name : i64
    cf.cond_br %separated, ^attrs(%end, %name, %len, %kind, %zero, %zero : i64,i64,i64,i64,i64,i64), ^scan(%end : i64)
  ^attrs(%at: i64, %begin: i64, %size: i64, %type: i64, %quote: i64, %last: i64):
    %eof = arith.cmpi uge, %at, %limit : i64
    cf.cond_br %eof, ^scan(%at : i64), ^attr_byte
  ^attr_byte:
    %ab = llvm.call @load_byte(%base, %at) : (i64,i64) -> i64
    %an = arith.addi %at, %one : i64
    %quoted = arith.cmpi ne, %quote, %zero : i64
    cf.cond_br %quoted, ^quoted_byte, ^unquoted_byte
  ^quoted_byte:
    %end_quote = arith.cmpi eq, %ab, %quote : i64
    %new_quote = arith.select %end_quote, %zero, %quote : i64
    cf.br ^attrs(%an, %begin, %size, %type, %new_quote, %last : i64,i64,i64,i64,i64,i64)
  ^unquoted_byte:
    %end_tag = arith.cmpi eq, %ab, %gt : i64
    cf.cond_br %end_tag, ^finished, ^attr_check
  ^attr_check:
    %restart = arith.cmpi eq, %ab, %lt : i64
    %ws = llvm.call @is_ws_byte(%ab) : (i64) -> i64
    %blank = arith.cmpi ne, %ws, %zero : i64
    %close_tag = arith.cmpi eq, %type, %two : i64
    %not_blank = arith.cmpi eq, %blank, %false : i1
    %invalid_close = arith.andi %close_tag, %not_blank : i1
    %invalid = arith.ori %restart, %invalid_close : i1
    cf.cond_br %invalid, ^scan(%at : i64), ^attr_keep
  ^attr_keep:
    %is_dq = arith.cmpi eq, %ab, %dq : i64
    %is_sq = arith.cmpi eq, %ab, %sq : i64
    %is_quote = arith.ori %is_dq, %is_sq : i1
    %q = arith.select %is_quote, %ab, %zero : i64
    %last_nonblank = arith.select %blank, %last, %ab : i64
    cf.br ^attrs(%an, %begin, %size, %type, %q, %last_nonblank : i64,i64,i64,i64,i64,i64)
  ^finished:
    %unnamed = arith.cmpi eq, %type, %zero : i64
    %self_closing = arith.cmpi eq, %last, %slash : i64
    %ignore = arith.ori %unnamed, %self_closing : i1
    cf.cond_br %ignore, ^scan(%an : i64), ^out(%pos, %an, %begin, %size, %type : i64,i64,i64,i64,i64)
  ^out(%os: i64, %oe: i64, %name_offset: i64, %name_size: i64, %token: i64):
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64,i64,i64,i64)>
    %r0 = llvm.insertvalue %os, %empty[0] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %r1 = llvm.insertvalue %oe, %r0[1] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %r2 = llvm.insertvalue %name_offset, %r1[2] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %r3 = llvm.insertvalue %name_size, %r2[3] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %r4 = llvm.insertvalue %token, %r3[4] : !llvm.struct<(i64,i64,i64,i64,i64)>
    llvm.return %r4 : !llvm.struct<(i64,i64,i64,i64,i64)>
  }

  // Three offsets per opening tag; ordinary nesting fits in inline storage.
  llvm.func internal @tag_stack_at(%local: i64, %spill: i64, %index: i64) -> i64 {
    %inline = llvm.mlir.constant(16 : i64) : i64
    %stride = llvm.mlir.constant(24 : i64) : i64
    %spilled = arith.cmpi uge, %index, %inline : i64
    %extra = arith.subi %index, %inline : i64
    %slot = arith.select %spilled, %extra, %index : i64
    %storage = arith.select %spilled, %spill, %local : i64
    %offset = arith.muli %slot, %stride : i64
    %address = arith.addi %storage, %offset : i64
    llvm.return %address : i64
  }

  // Match ASCII case in HTML-style names without folding non-ASCII bytes.
  llvm.func internal @tag_names_equal(%open: i64, %close: i64, %size: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %letters = llvm.mlir.constant(25 : i64) : i64
    %case_bit = llvm.mlir.constant(32 : i64) : i64
    %a = llvm.mlir.constant(97 : i64) : i64
    %true = arith.constant true
    %false = arith.constant false
    cf.br ^scan(%zero : i64)
  ^scan(%i: i64):
    %done = arith.cmpi eq, %i, %size : i64
    cf.cond_br %done, ^out(%true : i1), ^byte
  ^byte:
    %b1 = llvm.call @load_byte(%open, %i) : (i64,i64) -> i64
    %b2 = llvm.call @load_byte(%close, %i) : (i64,i64) -> i64
    %identical = arith.cmpi eq, %b1, %b2 : i64
    %next = arith.addi %i, %one : i64
    cf.cond_br %identical, ^scan(%next : i64), ^fold
  ^fold:
    %lower1 = arith.ori %b1, %case_bit : i64
    %lower2 = arith.ori %b2, %case_bit : i64
    %index = arith.subi %lower1, %a : i64
    %letter = arith.cmpi ule, %index, %letters : i64
    %equal = arith.cmpi eq, %lower1, %lower2 : i64
    %match = arith.andi %letter, %equal : i1
    cf.cond_br %match, ^scan(%next : i64), ^out(%false : i1)
  ^out(%result: i1):
    llvm.return %result : i1
  }

  llvm.func internal @tag_object(%cur: i64, %around: i1, %count: i64, %selection_start: i64, %selection_end: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %inline = llvm.mlir.constant(16 : i64) : i64
    %stride = llvm.mlir.constant(24 : i64) : i64
    %local_words = llvm.mlir.constant(48 : i64) : i64
    %storage = llvm.alloca %local_words x i64 : (i64) -> !llvm.ptr
    %local = llvm.ptrtoint %storage : !llvm.ptr to i64
    %spillp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %capp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    llvm.store %zero, %spillp : i64, !llvm.ptr
    llvm.store %zero, %capp : i64, !llvm.ptr
    %base = llvm.call @pt_borrow_text() : () -> i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %dlp : !llvm.ptr -> i64
    %in_visual = arith.cmpi ne, %selection_end, %zero : i64
    %origin = arith.select %in_visual, %selection_start, %cur : i64
    %origin_end = arith.addi %origin, %one : i64
    cf.br ^scan(%zero, %zero, %count : i64,i64,i64)
  ^scan(%pos: i64, %depth: i64, %remaining: i64):
    %empty_stack = arith.cmpi eq, %depth, %zero : i64
    %search_end = arith.select %empty_stack, %origin_end, %len : i64
    %tag = llvm.call @tag_next(%base, %pos, %search_end, %len) : (i64,i64,i64,i64) -> !llvm.struct<(i64,i64,i64,i64,i64)>
    %kind = llvm.extractvalue %tag[4] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %none = arith.cmpi eq, %kind, %zero : i64
    cf.cond_br %none, ^out(%zero : i64), ^token
  ^token:
    %start = llvm.extractvalue %tag[0] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %end = llvm.extractvalue %tag[1] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %name = llvm.extractvalue %tag[2] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %size = llvm.extractvalue %tag[3] : !llvm.struct<(i64,i64,i64,i64,i64)>
    %opening = arith.cmpi eq, %kind, %one : i64
    cf.cond_br %opening, ^push, ^seek_close(%depth : i64)
  ^push:
    %next_depth = arith.addi %depth, %one : i64
    %needs_spill = arith.cmpi uge, %depth, %inline : i64
    cf.cond_br %needs_spill, ^allocate, ^store
  ^allocate:
    %entries = arith.subi %next_depth, %inline : i64
    %need = arith.muli %entries, %stride : i64
    %allocation = llvm.call @ensure_mapping(%spillp, %capp, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %allocation, %zero : i64
    cf.cond_br %failed, ^error, ^store
  ^error:
    %reported = llvm.call @edit_memory_error(%allocation) : (i64) -> i64
    cf.br ^out(%zero : i64)
  ^store:
    %spill_write = llvm.load %spillp : !llvm.ptr -> i64
    %slot = llvm.call @tag_stack_at(%local, %spill_write, %depth) : (i64,i64,i64) -> i64
    %saved_start = llvm.call @store_u64(%slot, %zero, %start) : (i64,i64,i64) -> i64
    %saved_end = llvm.call @store_u64(%slot, %one, %end) : (i64,i64,i64) -> i64
    %saved_size = llvm.call @store_u64(%slot, %two, %size) : (i64,i64,i64) -> i64
    cf.br ^scan(%end, %next_depth, %remaining : i64,i64,i64)
  ^seek_close(%left: i64):
    %no_open = arith.cmpi eq, %left, %zero : i64
    cf.cond_br %no_open, ^scan(%end, %depth, %remaining : i64,i64,i64), ^read_open
  ^read_open:
    %index = arith.subi %left, %one : i64
    %spill_read = llvm.load %spillp : !llvm.ptr -> i64
    %entry = llvm.call @tag_stack_at(%local, %spill_read, %index) : (i64,i64,i64) -> i64
    %open_size = llvm.call @load_u64(%entry, %two) : (i64,i64) -> i64
    %same_size = arith.cmpi eq, %size, %open_size : i64
    cf.cond_br %same_size, ^compare, ^seek_close(%index : i64)
  ^compare:
    %open = llvm.call @load_u64(%entry, %zero) : (i64,i64) -> i64
    %open_name = arith.addi %open, %one : i64
    %open_name_ptr = arith.addi %base, %open_name : i64
    %close_name_ptr = arith.addi %base, %name : i64
    %match = llvm.call @tag_names_equal(%open_name_ptr, %close_name_ptr, %size) : (i64,i64,i64) -> i1
    cf.cond_br %match, ^matched, ^seek_close(%index : i64)
  ^matched:
    %after_open = arith.cmpi ule, %open, %origin : i64
    %before_close = arith.cmpi ult, %origin, %end : i64
    %enclosed = arith.andi %after_open, %before_close : i1
    cf.cond_br %enclosed, ^count_match, ^scan(%end, %index, %remaining : i64,i64,i64)
  ^count_match:
    %done = arith.cmpi eq, %remaining, %one : i64
    %rest = arith.subi %remaining, %one : i64
    cf.cond_br %done, ^range, ^scan(%end, %index, %rest : i64,i64,i64)
  ^range:
    %open_end = llvm.call @load_u64(%entry, %one) : (i64,i64) -> i64
    // Repeating an inner tag first includes its delimiters.
    %same_start = arith.cmpi eq, %open_end, %selection_start : i64
    %same_end = arith.cmpi eq, %start, %selection_end : i64
    %same_range = arith.andi %same_start, %same_end : i1
    %repeat_inner = arith.andi %in_visual, %same_range : i1
    %include_tags = arith.ori %around, %repeat_inner : i1
    %lo = arith.select %include_tags, %open, %open_end : i64
    %hi = arith.select %include_tags, %end, %start : i64
    %extends = llvm.call @object_extends(%lo, %hi, %selection_start, %selection_end) : (i64,i64,i64,i64) -> i1
    cf.cond_br %extends, ^commit, ^scan(%end, %index, %one : i64,i64,i64)
  ^commit:
    %ok = llvm.call @object_range(%lo, %hi, %one) : (i64,i64,i64) -> i64
    cf.br ^out(%ok : i64)
  ^out(%result: i64):
    %spill = llvm.load %spillp : !llvm.ptr -> i64
    %cap = llvm.load %capp : !llvm.ptr -> i64
    %unmapped = llvm.call @buf_unmap(%spill, %cap) : (i64,i64) -> i64
    llvm.return %result : i64
  }
