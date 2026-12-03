// Count-aware motions, operator-pending state and operator application.

  llvm.func @motion_apply(%count: i64, %kind: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %up = llvm.mlir.constant(3 : i64) : i64
    %down = llvm.mlir.constant(4 : i64) : i64
    %dollar = llvm.mlir.constant(10 : i64) : i64
    %under = llvm.mlir.constant(18 : i64) : i64
    %high = llvm.mlir.constant(24 : i64) : i64
    %low = llvm.mlir.constant(26 : i64) : i64
    %plus = llvm.mlir.constant(27 : i64) : i64
    %column = llvm.mlir.constant(28 : i64) : i64
    %g_under = llvm.mlir.constant(31 : i64) : i64
    %iscol = arith.cmpi eq, %kind, %column : i64
    cf.cond_br %iscol, ^docol, ^check_screen
  ^docol:
    %col = arith.maxui %count, %one : i64
    %gc = llvm.call @goto_column(%col) : (i64) -> i64
    llvm.return %z : i64
  ^check_screen:
    %c = llvm.call @clamp_count(%count) : (i64) -> i64
    %at_least_high = arith.cmpi uge, %kind, %high : i64
    %at_most_low = arith.cmpi ule, %kind, %low : i64
    %is_screen = arith.andi %at_least_high, %at_most_low : i1
    cf.cond_br %is_screen, ^screen, ^check_vertical
  ^screen:
    %which = arith.subi %kind, %high : i64
    %screen_pos = llvm.call @screen_move(%which, %c) : (i64,i64) -> i64
    llvm.return %z : i64
  ^check_vertical:
    %is_up = arith.cmpi eq, %kind, %up : i64
    %is_down = arith.cmpi eq, %kind, %down : i64
    %vertical = arith.ori %is_up, %is_down : i1
    cf.cond_br %vertical, ^vertical, ^check_edge
  ^vertical:
    %negative = arith.subi %z, %c : i64
    %signed = arith.select %is_up, %negative, %c : i64
    %vpos = llvm.call @page_move(%signed) : (i64) -> i64
    llvm.return %z : i64
  ^check_edge:
    %is_dollar = arith.cmpi eq, %kind, %dollar : i64
    %is_g_under = arith.cmpi eq, %kind, %g_under : i64
    %to_end = arith.ori %is_dollar, %is_g_under : i1
    %is_under = arith.cmpi eq, %kind, %under : i64
    %is_plus = arith.cmpi eq, %kind, %plus : i64
    %to_start = arith.ori %is_under, %is_plus : i1
    %is_edge = arith.ori %to_end, %to_start : i1
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    cf.cond_br %is_edge, ^line_edge, ^loop(%z : i64)
  ^line_edge:
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %less = arith.subi %c, %one : i64
    %delta = arith.select %is_plus, %c, %less : i64
    %rows = llvm.call @real_line_count() : () -> i64
    %last = arith.subi %rows, %one : i64
    %bound = arith.maxui %last, %line : i64
    %target = llvm.call @fold_offset_line(%line, %delta, %bound) : (i64, i64, i64) -> i64
    %pos = llvm.call @line_start(%target) : (i64) -> i64
    llvm.store %pos, %curp : i64, !llvm.ptr
    cf.cond_br %to_start, ^nonblank, ^check_g_under
  ^nonblank:
    %first = llvm.call @first_nonblank_core() : () -> i64
    llvm.return %z : i64
  ^check_g_under:
    cf.cond_br %is_g_under, ^last_nonblank, ^last_char
  ^last_nonblank:
    %lb = llvm.call @last_nonblank() : () -> i64
    llvm.return %z : i64
  ^last_char:
    %lc = llvm.call @line_end_normal() : () -> i64
    llvm.return %z : i64
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %c : i64
    cf.cond_br %done, ^out, ^body
  ^body:
    %before = llvm.load %curp : !llvm.ptr -> i64
    %res = llvm.call @motion_once(%kind) : (i64) -> i64
    %after = llvm.load %curp : !llvm.ptr -> i64
    %stalled = arith.cmpi eq, %before, %after : i64
    %ni = arith.addi %i, %one : i64
    cf.cond_br %stalled, ^out, ^loop(%ni : i64)
  ^out:
    llvm.return %z : i64
  }

  llvm.func @clamp_count(%count: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %big = llvm.mlir.constant(100000 : i64) : i64
    %empty = arith.cmpi eq, %count, %z : i64
    %over = arith.cmpi ugt, %count, %big : i64
    %c1 = arith.select %empty, %one, %count : i64
    %c2 = arith.select %over, %big, %c1 : i64
    llvm.return %c2 : i64
  }

  llvm.func internal @motion_once(%kind: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %five = llvm.mlir.constant(5 : i64) : i64
    %six = llvm.mlir.constant(6 : i64) : i64
    %seven = llvm.mlir.constant(7 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %nine = llvm.mlir.constant(9 : i64) : i64
    %thirteen = llvm.mlir.constant(13 : i64) : i64
    %fourteen = llvm.mlir.constant(14 : i64) : i64
    %k1 = arith.cmpi eq, %kind, %one : i64
    cf.cond_br %k1, ^left, ^k2
  ^k2:
    %k2v = arith.cmpi eq, %kind, %two : i64
    cf.cond_br %k2v, ^right, ^k5
  ^k5:
    %k5v = arith.cmpi eq, %kind, %five : i64
    cf.cond_br %k5v, ^wfwd, ^k6
  ^k6:
    %k6v = arith.cmpi eq, %kind, %six : i64
    cf.cond_br %k6v, ^wback, ^k7
  ^k7:
    %k7v = arith.cmpi eq, %kind, %seven : i64
    cf.cond_br %k7v, ^wend, ^k8
  ^k8:
    %k8v = arith.cmpi eq, %kind, %eight : i64
    cf.cond_br %k8v, ^lstart, ^k9
  ^k9:
    %k9v = arith.cmpi eq, %kind, %nine : i64
    cf.cond_br %k9v, ^nblank, ^k13
  ^k13:
    %k13v = arith.cmpi eq, %kind, %thirteen : i64
    cf.cond_br %k13v, ^halfdown, ^k14
  ^k14:
    %k14v = arith.cmpi eq, %kind, %fourteen : i64
    cf.cond_br %k14v, ^halfup, ^k15
  ^k15:
    %c15 = llvm.mlir.constant(15 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c17 = llvm.mlir.constant(17 : i64) : i64
    %c19 = llvm.mlir.constant(19 : i64) : i64
    %c20 = llvm.mlir.constant(20 : i64) : i64
    %c21 = llvm.mlir.constant(21 : i64) : i64
    %c22 = llvm.mlir.constant(22 : i64) : i64
    %c23 = llvm.mlir.constant(23 : i64) : i64
    %c29 = llvm.mlir.constant(29 : i64) : i64
    %c30 = llvm.mlir.constant(30 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %k15v = arith.cmpi eq, %kind, %c15 : i64
    cf.cond_br %k15v, ^bwfwd, ^k16
  ^k16:
    %k16v = arith.cmpi eq, %kind, %c16 : i64
    cf.cond_br %k16v, ^bwback, ^k17
  ^k17:
    %k17v = arith.cmpi eq, %kind, %c17 : i64
    cf.cond_br %k17v, ^bwend, ^k19
  ^k19:
    %k19v = arith.cmpi eq, %kind, %c19 : i64
    cf.cond_br %k19v, ^matchb, ^k20
  ^k20:
    %k20v = arith.cmpi eq, %kind, %c20 : i64
    cf.cond_br %k20v, ^parback, ^k21
  ^k21:
    %k21v = arith.cmpi eq, %kind, %c21 : i64
    cf.cond_br %k21v, ^parfwd, ^k22
  ^k22:
    %k22v = arith.cmpi eq, %kind, %c22 : i64
    cf.cond_br %k22v, ^sentback, ^k23
  ^k23:
    %k23v = arith.cmpi eq, %kind, %c23 : i64
    cf.cond_br %k23v, ^sentfwd, ^k29
  ^k29:
    %isk29 = arith.cmpi eq, %kind, %c29 : i64
    cf.cond_br %isk29, ^word_end_back, ^k30
  ^k30:
    %isk30 = arith.cmpi eq, %kind, %c30 : i64
    cf.cond_br %isk30, ^bigword_end_back, ^out
  ^bwfwd:
    %rb1 = llvm.call @bigword_forward() : () -> i64
    cf.br ^out
  ^bwback:
    %rb2 = llvm.call @bigword_backward() : () -> i64
    cf.br ^out
  ^bwend:
    %rb3 = llvm.call @bigword_end() : () -> i64
    cf.br ^out
  ^matchb:
    %rb4 = llvm.call @match_bracket() : () -> i64
    cf.br ^out
  ^parback:
    %rb5 = llvm.call @paragraph_move(%m1) : (i64) -> i64
    cf.br ^out
  ^parfwd:
    %rb6 = llvm.call @paragraph_move(%one) : (i64) -> i64
    cf.br ^out
  ^sentback:
    %rb7 = llvm.call @sentence_move(%m1) : (i64) -> i64
    cf.br ^out
  ^sentfwd:
    %rb8 = llvm.call @sentence_move(%one) : (i64) -> i64
    cf.br ^out
  ^word_end_back:
    %ge = llvm.call @word_end_backward() : () -> i64
    cf.br ^out
  ^bigword_end_back:
    %gE = llvm.call @bigword_end_backward() : () -> i64
    cf.br ^out
  ^left:
    %r = llvm.call @move_left_normal() : () -> i64
    cf.br ^out
  ^right:
    %r2 = llvm.call @move_right_normal() : () -> i64
    cf.br ^out
  ^wfwd:
    %r5 = llvm.call @word_forward() : () -> i64
    cf.br ^out
  ^wback:
    %r6 = llvm.call @word_backward() : () -> i64
    cf.br ^out
  ^wend:
    %r7 = llvm.call @word_end() : () -> i64
    cf.br ^out
  ^lstart:
    %r8 = llvm.call @line_start_core() : () -> i64
    cf.br ^out
  ^nblank:
    %r9 = llvm.call @first_nonblank_core() : () -> i64
    cf.br ^out
  ^halfdown:
    %rowsp = llvm.mlir.addressof @g_rows : !llvm.ptr
    %rows = llvm.load %rowsp : !llvm.ptr -> i64
    %t = arith.subi %rows, %two : i64
    %half = arith.divui %t, %two : i64
    %h0 = arith.cmpi eq, %half, %z : i64
    %h1 = arith.select %h0, %one, %half : i64
    %r13 = llvm.call @page_move(%h1) : (i64) -> i64
    cf.br ^out
  ^halfup:
    %rowsp2 = llvm.mlir.addressof @g_rows : !llvm.ptr
    %rows2 = llvm.load %rowsp2 : !llvm.ptr -> i64
    %t2 = arith.subi %rows2, %two : i64
    %h2 = arith.divui %t2, %two : i64
    %hzero = arith.cmpi eq, %h2, %z : i64
    %h3 = arith.select %hzero, %one, %h2 : i64
    %neg = arith.subi %z, %h3 : i64
    %r14 = llvm.call @page_move(%neg) : (i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %z : i64
  }

// Apply operator (%op: 1=d, 2=y, 3=c, 4=>, 5=<, 6==, 7=g~, 8=gu, 9=gU)
// to half-open byte range [start, end).
  llvm.func @apply_operator(%op: i64, %start: i64, %end: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %five = llvm.mlir.constant(5 : i64) : i64
    %six = llvm.mlir.constant(6 : i64) : i64
    %seven = llvm.mlir.constant(7 : i64) : i64
    %nine = llvm.mlir.constant(9 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    // Check indent ops 4, 5, 6
    %is_ind = arith.cmpi uge, %op, %four : i64
    %le_six = arith.cmpi ule, %op, %six : i64
    %do_ind = arith.andi %is_ind, %le_six : i1
    cf.cond_br %do_ind, ^indent_op, ^chk_case
  ^indent_op:
    %fl = llvm.call @current_line(%start) : (i64) -> i64
    %em1 = arith.subi %end, %one : i64
    %haslen = arith.cmpi ugt, %end, %start : i64
    %epos = arith.select %haslen, %em1, %start : i64
    %ll = llvm.call @current_line(%epos) : (i64) -> i64
    %is4 = arith.cmpi eq, %op, %four : i64
    %is5 = arith.cmpi eq, %op, %five : i64
    %d1 = arith.select %is4, %one, %z : i64
    %dir = arith.select %is5, %m1, %d1 : i64
    %ir = llvm.call @indent_line_range(%fl, %ll, %dir) : (i64, i64, i64) -> i64
    llvm.return %ir : i64
  ^chk_case:
    %ge7 = arith.cmpi uge, %op, %seven : i64
    %le9 = arith.cmpi ule, %op, %nine : i64
    %do_case = arith.andi %ge7, %le9 : i1
    cf.cond_br %do_case, ^case_op, ^chk_dyc
  ^case_op:
    %cmode = arith.subi %op, %seven : i64
    %cr = llvm.call @case_transform(%start, %end, %cmode) : (i64, i64, i64) -> i64
    %cp_c = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %start, %cp_c : i64, !llvm.ptr
    llvm.return %z : i64
  ^chk_dyc:
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %lp : !llvm.ptr -> i64
    %bounded_end = arith.minui %end, %doclen : i64
    %valid = arith.cmpi ult, %start, %bounded_end : i64
    cf.cond_br %valid, ^copy, ^empty
  ^copy:
    %start_line = llvm.call @current_line(%start) : (i64) -> i64
    %end_line = llvm.call @current_line(%bounded_end) : (i64) -> i64
    %removed = arith.subi %end_line, %start_line : i64
    %origin = arith.addi %start_line, %one : i64
    %characterwise = arith.constant false
    %applied = llvm.call @operator_transfer(%op, %start, %bounded_end, %start, %bounded_end, %origin, %removed, %characterwise) : (i64,i64,i64,i64,i64,i64,i64,i1) -> i64
    llvm.return %applied : i64
  ^empty:
    llvm.return %z : i64
  }

  // An empty selection is still a valid insertion point for change.
  // Motion failures do not use this path.
  llvm.func internal @apply_character_selection(%op: i64, %start: i64, %end: i64) -> i64 {
    %three = llvm.mlir.constant(3 : i64) : i64
    %change = arith.cmpi eq, %op, %three : i64
    %empty = arith.cmpi eq, %start, %end : i64
    %insert = arith.andi %change, %empty : i1
    cf.cond_br %insert, ^insert, ^apply
  ^insert:
    %namep = llvm.mlir.addressof @g_reg_name : !llvm.ptr
    %name = llvm.load %namep : !llvm.ptr -> i64
    %status = llvm.call @reg_selection_status(%name) : (i64) -> i64
    %zero = arith.constant 0 : i64
    %supported = arith.cmpi sge, %status, %zero : i64
    cf.cond_br %supported, ^enter, ^rejected
  ^rejected:
    llvm.return %status : i64
  ^enter:
    %cursor = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %start, %cursor : i64, !llvm.ptr
    %entered = llvm.call @enter_insert() : () -> i64
    llvm.return %entered : i64
  ^apply:
    %result = llvm.call @apply_operator(%op, %start, %end) : (i64,i64,i64) -> i64
    llvm.return %result : i64
  }

  // Keep register bytes independent of the deletion's boundary adjustment.
  // A final unterminated row can require removing its preceding newline.
  llvm.func internal @apply_line_operator(%op: i64, %first: i64, %want: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %real = llvm.call @real_line_count() : () -> i64
    %past = arith.cmpi uge, %first, %real : i64
    cf.cond_br %past, ^empty, ^span
  ^span:
    %available = arith.subi %real, %first : i64
    %count = arith.minui %want, %available : i64
    %after_row = arith.addi %first, %count : i64
    %start = llvm.call @line_start(%first) : (i64) -> i64
    %end = llvm.call @line_start(%after_row) : (i64) -> i64
    %display = llvm.call @line_count_now() : () -> i64
    %terminated = arith.cmpi ult, %after_row, %display : i64
    %lf = arith.extui %terminated : i1 to i64
    %payload_end = arith.subi %end, %lf : i64
    %non_register = arith.cmpi uge, %op, %four : i64
    cf.cond_br %non_register, ^transform, ^transfer
  ^transform:
    %changed = llvm.call @apply_operator(%op, %start, %end) : (i64,i64,i64) -> i64
    llvm.return %changed : i64
  ^transfer:
    %change = arith.cmpi eq, %op, %three : i64
    %nonfirst = arith.cmpi ne, %first, %zero : i64
    %unterminated = arith.cmpi eq, %lf, %zero : i64
    %last_nonfirst = arith.andi %nonfirst, %unterminated : i1
    %previous = arith.subi %start, %one : i64
    %delete_start = arith.select %last_nonfirst, %previous, %start : i64
    %cut_start = arith.select %change, %start, %delete_start : i64
    %cut_end = arith.select %change, %payload_end, %end : i64
    %next_row = arith.addi %first, %one : i64
    %other_rows = arith.subi %count, %one : i64
    %origin = arith.select %change, %next_row, %first : i64
    %rows = arith.select %change, %other_rows, %count : i64
    %linewise = arith.constant true
    %applied = llvm.call @operator_transfer(%op, %start, %payload_end, %cut_start, %cut_end, %origin, %rows, %linewise) : (i64,i64,i64,i64,i64,i64,i64,i1) -> i64
    llvm.return %applied : i64
  ^empty:
    llvm.return %zero : i64
  }

  llvm.func internal @operator_transfer(%op: i64, %reg_start: i64, %reg_end: i64, %cut_start: i64,
                                       %cut_end: i64, %origin: i64, %rows: i64, %linewise: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %yank = arith.cmpi eq, %op, %two : i64
    %change = arith.cmpi eq, %op, %three : i64
    %len = arith.subi %cut_end, %cut_start : i64
    %has_cut = arith.cmpi ne, %len, %zero : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %line_change = arith.andi %change, %linewise : i1
    %save_empty = arith.ori %yank, %line_change : i1
    %want_register = arith.ori %save_empty, %has_cut : i1
    %not_yank = arith.cmpi ne, %op, %two : i64
    %mutates = arith.andi %not_yank, %has_cut : i1
    cf.cond_br %mutates, ^reserve_history, ^register_check
  ^reserve_history:
    // A failed undo reservation must not publish a register write.
    %undo = llvm.call @history_reserve() : () -> i64
    %no_undo = arith.cmpi slt, %undo, %zero : i64
    cf.cond_br %no_undo, ^history_error, ^register_check
  ^history_error:
    %reported = llvm.call @edit_memory_error(%undo) : (i64) -> i64
    cf.br ^failed(%reported : i64)
  ^register_check:
    cf.cond_br %want_register, ^save_register, ^maybe_insert
  ^save_register:
    %base = llvm.call @pt_borrow_text() : () -> i64
    %from = arith.addi %base, %reg_start : i64
    %bytes = arith.subi %reg_end, %reg_start : i64
    %saved = llvm.call @reg_save(%from, %bytes, %linewise, %yank) : (i64,i64,i1,i1) -> i64
    %bad = arith.cmpi slt, %saved, %zero : i64
    cf.cond_br %bad, ^failed(%saved : i64), ^saved_register
  ^saved_register:
    cf.cond_br %yank, ^report, ^check_cut
  ^check_cut:
    cf.cond_br %has_cut, ^snapshot, ^maybe_insert
  ^snapshot:
    llvm.call @history_capture_reserved() : () -> ()
    %igp = llvm.mlir.addressof @g_insert_group : !llvm.ptr
    llvm.store %one, %igp : i64, !llvm.ptr
    %deleted = llvm.call @pt_delete(%cut_start, %len) : (i64,i64) -> i64
    %origins = llvm.call @oil_origin_delete(%origin, %rows) : (i64,i64) -> i64
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dp : i64, !llvm.ptr
    %iv = llvm.call @col_cache_invalidate() : () -> i64
    cf.cond_br %change, ^insert, ^after_delete
  ^after_delete:
    llvm.store %zero, %igp : i64, !llvm.ptr
    cf.cond_br %linewise, ^line_cursor, ^char_cursor
  ^line_cursor:
    %real = llvm.call @real_line_count() : () -> i64
    %last = arith.subi %real, %one : i64
    %target = arith.minui %origin, %last : i64
    %pos = llvm.call @line_start(%target) : (i64) -> i64
    llvm.store %pos, %curp : i64, !llvm.ptr
    %nonblank = llvm.call @first_nonblank_core() : () -> i64
    cf.br ^report
  ^char_cursor:
    %line = llvm.call @current_line(%cut_start) : (i64) -> i64
    %end = llvm.call @line_end_offset(%line) : (i64) -> i64
    %at_end = arith.cmpi eq, %cut_start, %end : i64
    cf.cond_br %at_end, ^char_back, ^place(%cut_start : i64)
  ^char_back:
    %start = llvm.call @line_start(%line) : (i64) -> i64
    %last_char = llvm.call @utf8_prev_at(%end, %start) : (i64,i64) -> i64
    cf.br ^place(%last_char : i64)
  ^place(%p: i64):
    llvm.store %p, %curp : i64, !llvm.ptr
    cf.br ^report
  ^maybe_insert:
    cf.cond_br %change, ^insert, ^no_edit
  ^insert:
    llvm.store %cut_start, %curp : i64, !llvm.ptr
    %in = llvm.call @enter_insert() : () -> i64
    llvm.return %zero : i64
  ^report:
    %yank_msg = llvm.mlir.addressof @m_yanked : !llvm.ptr
    %del_msg = llvm.mlir.addressof @m_deleted : !llvm.ptr
    %six = llvm.mlir.constant(6 : i64) : i64
    %seven = llvm.mlir.constant(7 : i64) : i64
    %message = arith.select %yank, %yank_msg, %del_msg : !llvm.ptr
    %msglen = arith.select %yank, %six, %seven : i64
    %status = llvm.call @set_status_global(%message, %msglen) : (!llvm.ptr,i64) -> i64
    cf.br ^no_edit
  ^failed(%error: i64):
    llvm.return %error : i64
  ^no_edit:
    llvm.return %zero : i64
  }

  // Keep the count before the operator separate from the motion count.
  llvm.mlir.global internal @g_operator_count(0 : i64) : i64

  llvm.func internal @operator_begin(%op: i64) -> () {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %countp = llvm.mlir.addressof @g_count : !llvm.ptr
    %count = llvm.load %countp : !llvm.ptr -> i64
    %saved = llvm.mlir.addressof @g_operator_count : !llvm.ptr
    llvm.store %count, %saved : i64, !llvm.ptr
    llvm.store %zero, %countp : i64, !llvm.ptr
    %opp = llvm.mlir.addressof @g_op : !llvm.ptr
    llvm.store %op, %opp : i64, !llvm.ptr
    llvm.return
  }

  llvm.func internal @apply_line_motion(%op: i64, %origin: i64, %target: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %first = arith.minui %origin, %target : i64
    %last_line = arith.maxui %origin, %target : i64
    %last = llvm.call @fold_closed_end(%last_line) : (i64) -> i64
    %delta = arith.subi %last, %first : i64
    %rows = arith.addi %delta, %one : i64
    %result = llvm.call @apply_line_operator(%op, %first, %rows) : (i64,i64,i64) -> i64
    llvm.return %result : i64
  }

  // Motions supply cursor positions; operators use half-open byte offsets.
  llvm.func internal @apply_char_motion(%op: i64, %before: i64, %after: i64, %inclusive: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %first = arith.minui %before, %after : i64
    %last = arith.maxui %before, %after : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %before, %curp : i64, !llvm.ptr
    cf.cond_br %inclusive, ^check_char, ^apply(%last : i64)
  ^check_char:
    %doclenp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %doclenp : !llvm.ptr -> i64
    %inside = arith.cmpi ult, %last, %doclen : i64
    cf.cond_br %inside, ^check_lf, ^apply(%last : i64)
  ^check_lf:
    %byte = llvm.call @doc_byte_at(%last) : (i64) -> i64
    %line_end = arith.cmpi eq, %byte, %lf : i64
    cf.cond_br %line_end, ^apply(%last : i64), ^extend
  ^extend:
    %next = llvm.call @word_next(%last) : (i64) -> i64
    cf.br ^apply(%next : i64)
  ^apply(%end: i64):
    %result = llvm.call @apply_operator(%op, %first, %end) : (i64,i64,i64) -> i64
    %yank = arith.cmpi eq, %op, %two : i64
    %ok = arith.cmpi sge, %result, %zero : i64
    %move = arith.andi %yank, %ok : i1
    cf.cond_br %move, ^yanked, ^done
  ^yanked:
    llvm.store %first, %curp : i64, !llvm.ptr
    cf.br ^done
  ^done:
    llvm.return %result : i64
  }

  llvm.func internal @g_motion_kind(%key: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %e = llvm.mlir.constant(101 : i64) : i64
    %E = llvm.mlir.constant(69 : i64) : i64
    %under = llvm.mlir.constant(95 : i64) : i64
    %ge = llvm.mlir.constant(29 : i64) : i64
    %gE = llvm.mlir.constant(30 : i64) : i64
    %g_under = llvm.mlir.constant(31 : i64) : i64
    %is_e = arith.cmpi eq, %key, %e : i64
    %is_E = arith.cmpi eq, %key, %E : i64
    %is_under = arith.cmpi eq, %key, %under : i64
    %k1 = arith.select %is_e, %ge, %zero : i64
    %k2 = arith.select %is_E, %gE, %k1 : i64
    %kind = arith.select %is_under, %g_under, %k2 : i64
    llvm.return %kind : i64
  }

  // cw/cW on text include the remainder of the selected word, not following space.
  llvm.func internal @change_word_end(%start: i64, %limit: i64, %big: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %first = llvm.call @doc_byte_at(%start) : (i64) -> i64
    %kind = llvm.call @is_word_byte(%first) : (i64) -> i64
    %next = llvm.call @word_next(%start) : (i64) -> i64
    cf.br ^scan(%next : i64)
  ^scan(%p: i64):
    %end = arith.cmpi uge, %p, %limit : i64
    cf.cond_br %end, ^done(%p : i64), ^test
  ^test:
    %byte = llvm.call @doc_byte_at(%p) : (i64) -> i64
    %space = llvm.call @is_ws_byte(%byte) : (i64) -> i64
    %nonblank = arith.cmpi eq, %space, %zero : i64
    cf.cond_br %nonblank, ^check, ^done(%p : i64)
  ^check:
    cf.cond_br %big, ^advance, ^same_kind
  ^same_kind:
    %category = llvm.call @is_word_byte(%byte) : (i64) -> i64
    %same = arith.cmpi eq, %category, %kind : i64
    cf.cond_br %same, ^advance, ^done(%p : i64)
  ^advance:
    %after = llvm.call @word_next(%p) : (i64) -> i64
    cf.br ^scan(%after : i64)
  ^done(%result: i64):
    llvm.return %result : i64
  }

  llvm.func @motion_kind(%k: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %five = llvm.mlir.constant(5 : i64) : i64
    %six = llvm.mlir.constant(6 : i64) : i64
    %seven = llvm.mlir.constant(7 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %nine = llvm.mlir.constant(9 : i64) : i64
    %ten = llvm.mlir.constant(10 : i64) : i64
    %twelve = llvm.mlir.constant(12 : i64) : i64
    %c15 = llvm.mlir.constant(15 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c17 = llvm.mlir.constant(17 : i64) : i64
    %c18 = llvm.mlir.constant(18 : i64) : i64
    %c19 = llvm.mlir.constant(19 : i64) : i64
    %c20 = llvm.mlir.constant(20 : i64) : i64
    %c21 = llvm.mlir.constant(21 : i64) : i64
    %c22 = llvm.mlir.constant(22 : i64) : i64
    %c23 = llvm.mlir.constant(23 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c25 = llvm.mlir.constant(25 : i64) : i64
    %c26 = llvm.mlir.constant(26 : i64) : i64
    %c27 = llvm.mlir.constant(27 : i64) : i64
    %c28 = llvm.mlir.constant(28 : i64) : i64
    %kh = llvm.mlir.constant(104 : i64) : i64
    %kl = llvm.mlir.constant(108 : i64) : i64
    %kj = llvm.mlir.constant(106 : i64) : i64
    %kk = llvm.mlir.constant(107 : i64) : i64
    %kw = llvm.mlir.constant(119 : i64) : i64
    %kb = llvm.mlir.constant(98 : i64) : i64
    %ke = llvm.mlir.constant(101 : i64) : i64
    %k0 = llvm.mlir.constant(48 : i64) : i64
    %kcaret = llvm.mlir.constant(94 : i64) : i64
    %kdollar = llvm.mlir.constant(36 : i64) : i64
    %kG = llvm.mlir.constant(71 : i64) : i64
    %kW = llvm.mlir.constant(87 : i64) : i64
    %kB = llvm.mlir.constant(66 : i64) : i64
    %kE = llvm.mlir.constant(69 : i64) : i64
    %kunder = llvm.mlir.constant(95 : i64) : i64
    %kpct = llvm.mlir.constant(37 : i64) : i64
    %klb = llvm.mlir.constant(123 : i64) : i64
    %krb = llvm.mlir.constant(125 : i64) : i64
    %klp = llvm.mlir.constant(40 : i64) : i64
    %krp = llvm.mlir.constant(41 : i64) : i64
    %kH = llvm.mlir.constant(72 : i64) : i64
    %kM = llvm.mlir.constant(77 : i64) : i64
    %kL = llvm.mlir.constant(76 : i64) : i64
    %kplus = llvm.mlir.constant(43 : i64) : i64
    %kcr = llvm.mlir.constant(13 : i64) : i64
    %kpipe = llvm.mlir.constant(124 : i64) : i64
    %e1 = arith.cmpi eq, %k, %kh : i64
    %e2 = arith.cmpi eq, %k, %kl : i64
    %e3 = arith.cmpi eq, %k, %kj : i64
    %e4 = arith.cmpi eq, %k, %kk : i64
    %e5 = arith.cmpi eq, %k, %kw : i64
    %e6 = arith.cmpi eq, %k, %kb : i64
    %e7 = arith.cmpi eq, %k, %ke : i64
    %e8 = arith.cmpi eq, %k, %k0 : i64
    %e9 = arith.cmpi eq, %k, %kcaret : i64
    %e10 = arith.cmpi eq, %k, %kdollar : i64
    %e12 = arith.cmpi eq, %k, %kG : i64
    %e15 = arith.cmpi eq, %k, %kW : i64
    %e16 = arith.cmpi eq, %k, %kB : i64
    %e17 = arith.cmpi eq, %k, %kE : i64
    %e18 = arith.cmpi eq, %k, %kunder : i64
    %e19 = arith.cmpi eq, %k, %kpct : i64
    %e20 = arith.cmpi eq, %k, %klb : i64
    %e21 = arith.cmpi eq, %k, %krb : i64
    %e22 = arith.cmpi eq, %k, %klp : i64
    %e23 = arith.cmpi eq, %k, %krp : i64
    %e24 = arith.cmpi eq, %k, %kH : i64
    %e25 = arith.cmpi eq, %k, %kM : i64
    %e26 = arith.cmpi eq, %k, %kL : i64
    %e27a = arith.cmpi eq, %k, %kplus : i64
    %e27b = arith.cmpi eq, %k, %kcr : i64
    %e27 = arith.ori %e27a, %e27b : i1
    %e28 = arith.cmpi eq, %k, %kpipe : i64
    %v = arith.select %e1, %one, %z : i64
    %v2 = arith.select %e2, %two, %v : i64
    %v3 = arith.select %e3, %four, %v2 : i64
    %v4 = arith.select %e4, %three, %v3 : i64
    %v5 = arith.select %e5, %five, %v4 : i64
    %v6 = arith.select %e6, %six, %v5 : i64
    %v7 = arith.select %e7, %seven, %v6 : i64
    %v8 = arith.select %e8, %eight, %v7 : i64
    %v9 = arith.select %e9, %nine, %v8 : i64
    %v10 = arith.select %e10, %ten, %v9 : i64
    %v12 = arith.select %e12, %twelve, %v10 : i64
    %v15 = arith.select %e15, %c15, %v12 : i64
    %v16 = arith.select %e16, %c16, %v15 : i64
    %v17 = arith.select %e17, %c17, %v16 : i64
    %v18 = arith.select %e18, %c18, %v17 : i64
    %v19 = arith.select %e19, %c19, %v18 : i64
    %v20 = arith.select %e20, %c20, %v19 : i64
    %v21 = arith.select %e21, %c21, %v20 : i64
    %v22 = arith.select %e22, %c22, %v21 : i64
    %v23 = arith.select %e23, %c23, %v22 : i64
    %v24 = arith.select %e24, %c24, %v23 : i64
    %v25 = arith.select %e25, %c25, %v24 : i64
    %v26 = arith.select %e26, %c26, %v25 : i64
    %v27 = arith.select %e27, %c27, %v26 : i64
    %v28 = arith.select %e28, %c28, %v27 : i64
    llvm.return %v28 : i64
  }

  llvm.func @op_pending_key(%k: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %c15 = llvm.mlir.constant(15 : i64) : i64
    %c18 = llvm.mlir.constant(18 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c26 = llvm.mlir.constant(26 : i64) : i64
    %c27 = llvm.mlir.constant(27 : i64) : i64
    %c31 = llvm.mlir.constant(31 : i64) : i64
    %d = llvm.mlir.constant(100 : i64) : i64
    %y = llvm.mlir.constant(121 : i64) : i64
    %c = llvm.mlir.constant(99 : i64) : i64
    %kgt = llvm.mlir.constant(62 : i64) : i64
    %klt = llvm.mlir.constant(60 : i64) : i64
    %keq = llvm.mlir.constant(61 : i64) : i64
    %ktilde = llvm.mlir.constant(126 : i64) : i64
    %ku = llvm.mlir.constant(117 : i64) : i64
    %kU = llvm.mlir.constant(85 : i64) : i64
    %kg = llvm.mlir.constant(103 : i64) : i64
    %fkey = llvm.mlir.constant(102 : i64) : i64
    %Fkey = llvm.mlir.constant(70 : i64) : i64
    %tkey = llvm.mlir.constant(116 : i64) : i64
    %Tkey = llvm.mlir.constant(84 : i64) : i64
    %ksemi = llvm.mlir.constant(59 : i64) : i64
    %kcomma = llvm.mlir.constant(44 : i64) : i64
    %ikey = llvm.mlir.constant(105 : i64) : i64
    %akey = llvm.mlir.constant(97 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %five = llvm.mlir.constant(5 : i64) : i64
    %six = llvm.mlir.constant(6 : i64) : i64
    %seven = llvm.mlir.constant(7 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %nine = llvm.mlir.constant(9 : i64) : i64
    %ten = llvm.mlir.constant(10 : i64) : i64
    %twelve = llvm.mlir.constant(12 : i64) : i64
    %c17 = llvm.mlir.constant(17 : i64) : i64
    %c19 = llvm.mlir.constant(19 : i64) : i64
    %opp = llvm.mlir.addressof @g_op : !llvm.ptr
    %opv = llvm.load %opp : !llvm.ptr -> i64
    %cp = llvm.mlir.addressof @g_count : !llvm.ptr
    %count = llvm.load %cp : !llvm.ptr -> i64
    %saved_countp = llvm.mlir.addressof @g_operator_count : !llvm.ptr
    %saved_count = llvm.load %saved_countp : !llvm.ptr -> i64
    %first_count = llvm.call @clamp_count(%saved_count) : (i64) -> i64
    %second_count = llvm.call @clamp_count(%count) : (i64) -> i64
    %combined = arith.muli %first_count, %second_count : i64
    %cntv = llvm.call @clamp_count(%combined) : (i64) -> i64
    %raw_count = arith.ori %count, %saved_count : i64
    %default_count = arith.cmpi eq, %raw_count, %z : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %before = llvm.load %curp : !llvm.ptr -> i64
    %isd = arith.cmpi eq, %opv, %one : i64
    %isy = arith.cmpi eq, %opv, %two : i64
    %isc = arith.cmpi eq, %opv, %three : i64
    %isgt = arith.cmpi eq, %opv, %four : i64
    %islt = arith.cmpi eq, %opv, %five : i64
    %iseq = arith.cmpi eq, %opv, %six : i64
    %istil = arith.cmpi eq, %opv, %seven : i64
    %islow = arith.cmpi eq, %opv, %eight : i64
    %isup = arith.cmpi eq, %opv, %nine : i64
    %s1 = arith.select %isd, %d, %z : i64
    %s2 = arith.select %isy, %y, %s1 : i64
    %s3 = arith.select %isc, %c, %s2 : i64
    %s4 = arith.select %isgt, %kgt, %s3 : i64
    %s5 = arith.select %islt, %klt, %s4 : i64
    %s6 = arith.select %iseq, %keq, %s5 : i64
    %s7 = arith.select %istil, %ktilde, %s6 : i64
    %s8 = arith.select %islow, %ku, %s7 : i64
    %s9 = arith.select %isup, %kU, %s8 : i64
    %same = arith.cmpi eq, %k, %s9 : i64
    cf.cond_br %same, ^linewise, ^chk_g_op
  ^linewise:
    %line = llvm.call @current_line(%before) : (i64) -> i64
    %line_count = llvm.call @real_line_count() : () -> i64
    %final_line = arith.subi %line_count, %one : i64
    %repetitions = arith.subi %cntv, %one : i64
    %line_bound = arith.maxui %line, %final_line : i64
    %endpoint = llvm.call @fold_offset_line(%line, %repetitions, %line_bound) : (i64, i64, i64) -> i64
    %r = llvm.call @apply_line_motion(%opv, %line, %endpoint) : (i64, i64, i64) -> i64
    cf.br ^finish(%r : i64)
  ^chk_g_op:
    %isg = arith.cmpi eq, %k, %kg : i64
    cf.cond_br %isg, ^g_submotion, ^keycheck
  ^g_submotion:
    %g_ascii = arith.constant false
    %gk = llvm.call @read_command_arg(%g_ascii) : (i1) -> i64
    %isgg = arith.cmpi eq, %gk, %kg : i64
    cf.cond_br %isgg, ^g_gg, ^g_char
  ^g_gg:
    %gln = llvm.call @current_line(%before) : (i64) -> i64
    %real = llvm.call @real_line_count() : () -> i64
    %last = arith.subi %real, %one : i64
    %requested = arith.subi %cntv, %one : i64
    %target = arith.minui %requested, %last : i64
    %visible = llvm.call @fold_closed_start(%target) : (i64) -> i64
    %gr1 = llvm.call @apply_line_motion(%opv, %gln, %visible) : (i64,i64,i64) -> i64
    cf.br ^finish(%gr1 : i64)
  ^g_char:
    %g_kind = llvm.call @g_motion_kind(%gk) : (i64) -> i64
    %g_valid = arith.cmpi ne, %g_kind, %z : i64
    cf.cond_br %g_valid, ^g_run, ^reset
  ^g_run:
    %gr2 = llvm.call @motion_apply(%cntv, %g_kind) : (i64,i64) -> i64
    %isgu = arith.cmpi eq, %g_kind, %c31 : i64
    %g_after = llvm.load %curp : !llvm.ptr -> i64
    %g_moved = arith.cmpi ne, %g_after, %before : i64
    // A backward word motion must find an endpoint. g_ can include its start.
    %g_ok = arith.ori %g_moved, %isgu : i1
    %g_inclusive = arith.constant true
    cf.cond_br %g_ok, ^apply_chars(%g_after, %g_inclusive : i64, i1), ^reset
  ^keycheck:
    %minus = llvm.mlir.constant(45 : i64) : i64
    %is_minus = arith.cmpi eq, %k, %minus : i64
    %regular_kind = llvm.call @motion_kind(%k) : (i64) -> i64
    %kind12 = arith.select %is_minus, %three, %regular_kind : i64
    %isobj = arith.cmpi eq, %k, %ikey : i64
    %isobj2 = arith.cmpi eq, %k, %akey : i64
    %objany = arith.ori %isobj, %isobj2 : i1
    cf.cond_br %objany, ^object, ^motion
  ^object:
    %obj_ascii = arith.constant false
    %objch = llvm.call @read_command_arg(%obj_ascii) : (i1) -> i64
    %outer = arith.select %isobj2, %one, %z : i64
    %found = llvm.call @text_object(%objch, %outer, %cntv, %z, %z) : (i64,i64,i64,i64,i64) -> i64
    %ok = arith.cmpi ne, %found, %z : i64
    cf.cond_br %ok, ^applyobj, ^reset
  ^applyobj:
    %os = llvm.mlir.addressof @g_op_start : !llvm.ptr
    %oe = llvm.mlir.addressof @g_op_end : !llvm.ptr
    %st2 = llvm.load %os : !llvm.ptr -> i64
    %en2 = llvm.load %oe : !llvm.ptr -> i64
    %kp = llvm.mlir.addressof @g_op_kind : !llvm.ptr
    %objkind = llvm.load %kp : !llvm.ptr -> i64
    %linewise = arith.cmpi eq, %objkind, %two : i64
    cf.cond_br %linewise, ^object_lines, ^object_chars
  ^object_lines:
    %empty = arith.cmpi ule, %en2, %st2 : i64
    cf.cond_br %empty, ^reset, ^object_rows
  ^object_rows:
    %first = llvm.call @current_line(%st2) : (i64) -> i64
    %final_byte = arith.subi %en2, %one : i64
    %object_last = llvm.call @current_line(%final_byte) : (i64) -> i64
    %distance = arith.subi %object_last, %first : i64
    %object_count = arith.addi %distance, %one : i64
    %lr = llvm.call @apply_line_operator(%opv, %first, %object_count) : (i64,i64,i64) -> i64
    cf.br ^finish(%lr : i64)
  ^object_chars:
    %ro = llvm.call @apply_character_selection(%opv, %st2, %en2) : (i64,i64,i64) -> i64
    cf.br ^finish(%ro : i64)
  ^motion:
    %has = arith.cmpi ne, %kind12, %z : i64
    cf.cond_br %has, ^range_kind, ^findcheck
  ^range_kind:
    %is_up = arith.cmpi eq, %kind12, %three : i64
    %is_down = arith.cmpi eq, %kind12, %four : i64
    %is_last = arith.cmpi eq, %kind12, %twelve : i64
    %is_under = arith.cmpi eq, %kind12, %c18 : i64
    %is_plus = arith.cmpi eq, %kind12, %c27 : i64
    %screen_a = arith.cmpi uge, %kind12, %c24 : i64
    %screen_b = arith.cmpi ule, %kind12, %c26 : i64
    %is_screen = arith.andi %screen_a, %screen_b : i1
    %vertical = arith.ori %is_up, %is_down : i1
    %relative = arith.ori %is_under, %is_plus : i1
    %line_a = arith.ori %vertical, %relative : i1
    %line_b = arith.ori %is_screen, %is_last : i1
    %whole_line = arith.ori %line_a, %line_b : i1
    cf.cond_br %whole_line, ^relative_rows, ^check_bounded
  ^relative_rows:
    %origin = llvm.call @current_line(%before) : (i64) -> i64
    %rows = llvm.call @real_line_count() : () -> i64
    %last_row = arith.subi %rows, %one : i64
    %less = arith.subi %cntv, %one : i64
    cf.cond_br %is_screen, ^screen_row, ^not_screen
  ^screen_row:
    %which = arith.subi %kind12, %c24 : i64
    %screen_row = llvm.call @screen_motion_line(%which, %cntv) : (i64,i64) -> i64
    cf.br ^apply_rows(%origin, %screen_row : i64,i64)
  ^not_screen:
    cf.cond_br %is_last, ^absolute_row, ^offset_row
  ^absolute_row:
    %bounded = arith.minui %less, %last_row : i64
    %absolute = arith.select %default_count, %last_row, %bounded : i64
    %visible_absolute = llvm.call @fold_closed_start(%absolute) : (i64) -> i64
    cf.br ^apply_rows(%origin, %visible_absolute : i64,i64)
  ^offset_row:
    %delta = arith.select %is_under, %less, %cntv : i64
    %negative_delta = arith.subi %z, %delta : i64
    %signed_delta = arith.select %is_up, %negative_delta, %delta : i64
    %forward_bound = arith.maxui %last_row, %origin : i64
    %dest = llvm.call @fold_offset_line(%origin, %signed_delta, %forward_bound) : (i64, i64, i64) -> i64
    %moved = arith.cmpi ne, %dest, %origin : i64
    %one_under = arith.cmpi eq, %cntv, %one : i64
    %allow_same = arith.andi %is_under, %one_under : i1
    %viable = arith.ori %moved, %allow_same : i1
    cf.cond_br %viable, ^apply_rows(%origin, %dest : i64,i64), ^reset
  ^apply_rows(%from_row: i64, %to_row: i64):
    %applied = llvm.call @apply_line_motion(%opv, %from_row, %to_row) : (i64,i64,i64) -> i64
    cf.br ^finish(%applied : i64)
  ^check_bounded:
    %is_right = arith.cmpi eq, %kind12, %two : i64
    %is_dollar = arith.cmpi eq, %kind12, %ten : i64
    %bounded_motion = arith.ori %is_right, %is_dollar : i1
    cf.cond_br %bounded_motion, ^bounded_row, ^check_word
  ^bounded_row:
    %row = llvm.call @current_line(%before) : (i64) -> i64
    cf.cond_br %is_right, ^right_row, ^dollar_row
  ^right_row:
    // Unlike normal l, an exclusive operator endpoint may reach the line end.
    %right_limit = llvm.call @line_end_offset(%row) : (i64) -> i64
    cf.br ^right_scan(%before, %cntv : i64,i64)
  ^right_scan(%pos: i64, %left: i64):
    %at_end = arith.cmpi uge, %pos, %right_limit : i64
    %all = arith.cmpi eq, %left, %z : i64
    %right_done = arith.ori %at_end, %all : i1
    %exclusive = arith.constant false
    cf.cond_br %right_done, ^apply_chars(%pos, %exclusive : i64,i1), ^right_step
  ^right_step:
    %next = llvm.call @word_next(%pos) : (i64) -> i64
    %remaining = arith.subi %left, %one : i64
    cf.br ^right_scan(%next, %remaining : i64,i64)
  ^dollar_row:
    %dollar_target = llvm.call @counted_eol_row(%row, %cntv) : (i64,i64) -> i64
    %dollar_end = llvm.call @line_end_offset(%dollar_target) : (i64) -> i64
    %dollar_is_empty = arith.cmpi eq, %dollar_end, %before : i64
    %empty_change = arith.andi %dollar_is_empty, %isc : i1
    cf.cond_br %empty_change, ^insert, ^dollar_apply
  ^insert:
    %entered = llvm.call @apply_character_selection(%opv, %before, %before) : (i64,i64,i64) -> i64
    cf.br ^finish(%entered : i64)
  ^dollar_apply:
    %indent_a = arith.cmpi uge, %opv, %four : i64
    %indent_b = arith.cmpi ule, %opv, %six : i64
    %indent = arith.andi %indent_a, %indent_b : i1
    %exclude = arith.constant false
    cf.cond_br %indent, ^apply_rows(%row, %dollar_target : i64,i64), ^apply_chars(%dollar_end, %exclude : i64,i1)
  ^check_word:
    %is_w = arith.cmpi eq, %kind12, %five : i64
    %is_W = arith.cmpi eq, %kind12, %c15 : i64
    %word = arith.ori %is_w, %is_W : i1
    cf.cond_br %word, ^word_bounds, ^domotion
  ^word_bounds:
    %preceding = arith.subi %cntv, %one : i64
    %has_prefix = arith.cmpi ne, %preceding, %z : i64
    %word_exclusive = arith.constant false
    cf.cond_br %isc, ^check_word_change, ^word_prefix
  ^check_word_change:
    %origin_line = llvm.call @current_line(%before) : (i64) -> i64
    %origin_limit = llvm.call @line_end_offset(%origin_line) : (i64) -> i64
    %has_origin_char = arith.cmpi ult, %before, %origin_limit : i64
    cf.cond_br %has_origin_char, ^check_origin_class, ^change_eol
  ^change_eol:
    cf.cond_br %has_prefix, ^word_prefix, ^insert
  ^check_origin_class:
    %origin_byte = llvm.call @doc_byte_at(%before) : (i64) -> i64
    %whitespace = llvm.call @is_ws_byte(%origin_byte) : (i64) -> i64
    %on_space = arith.cmpi ne, %whitespace, %z : i64
    cf.cond_br %on_space, ^word_prefix, ^word_change
  ^word_change:
    // From text, cw/cW count word ends, not empty-line word starts.
    %first_end = llvm.call @change_word_end(%before, %origin_limit, %is_W) : (i64,i64,i1) -> i64
    cf.cond_br %has_prefix, ^change_more, ^apply_chars(%first_end, %word_exclusive : i64,i1)
  ^change_more:
    %last_char = llvm.call @utf8_prev_at(%first_end, %before) : (i64,i64) -> i64
    llvm.store %last_char, %curp : i64, !llvm.ptr
    %end_kind = arith.select %is_W, %c17, %seven : i64
    %more = llvm.call @motion_apply(%preceding, %end_kind) : (i64,i64) -> i64
    %end_word = llvm.load %curp : !llvm.ptr -> i64
    %word_inclusive = arith.constant true
    cf.br ^apply_chars(%end_word, %word_inclusive : i64,i1)
  ^word_prefix:
    cf.cond_br %has_prefix, ^word_seek, ^word_step
  ^word_seek:
    %seek = llvm.call @motion_apply(%preceding, %kind12) : (i64,i64) -> i64
    cf.br ^word_step
  ^word_step:
    %word_here = llvm.load %curp : !llvm.ptr -> i64
    %word_line = llvm.call @current_line(%word_here) : (i64) -> i64
    %word_limit = llvm.call @line_end_offset(%word_line) : (i64) -> i64
    %has_word = arith.cmpi ult, %word_here, %word_limit : i64
    %advance_word = llvm.call @motion_once(%kind12) : (i64) -> i64
    %word_after = llvm.load %curp : !llvm.ptr -> i64
    // If the last w/W crosses a line break, end at that row's terminator.
    // An empty row still has a break to cross, not a partial word to trim.
    %bounded_word_end = arith.minui %word_after, %word_limit : i64
    %word_end_pos = arith.select %has_word, %bounded_word_end, %word_after : i64
    cf.br ^apply_chars(%word_end_pos, %word_exclusive : i64,i1)
  ^domotion:
    %column_key = arith.constant 124 : i64
    %is_column = arith.cmpi eq, %k, %column_key : i64
    cf.cond_br %is_column, ^operator_column, ^regular_motion
  ^operator_column:
    // Absolute columns use the requested count, not the repeat-motion cap.
    %column_limit = arith.constant 999999999999999999 : i128
    %left_count = arith.maxui %saved_count, %one : i64
    %right_count = arith.maxui %count, %one : i64
    %left_wide = arith.extui %left_count : i64 to i128
    %right_wide = arith.extui %right_count : i64 to i128
    %product = arith.muli %left_wide, %right_wide : i128
    %bounded_product = arith.minui %product, %column_limit : i128
    %column = arith.trunci %bounded_product : i128 to i64
    %column_result = llvm.call @goto_column(%column) : (i64) -> i64
    %column_end = llvm.load %curp : !llvm.ptr -> i64
    %column_exclusive = arith.constant false
    cf.br ^apply_chars(%column_end, %column_exclusive : i64,i1)
  ^regular_motion:
    %mv = llvm.call @motion_apply(%cntv, %kind12) : (i64, i64) -> i64
    %after = llvm.load %curp : !llvm.ptr -> i64
    %is_e = arith.cmpi eq, %kind12, %seven : i64
    %is_E = arith.cmpi eq, %kind12, %c17 : i64
    %is_percent = arith.cmpi eq, %kind12, %c19 : i64
    %word_end = arith.ori %is_e, %is_E : i1
    %inclusive = arith.ori %word_end, %is_percent : i1
    %unchanged = arith.cmpi eq, %before, %after : i64
    %no_match = arith.andi %unchanged, %is_percent : i1
    cf.cond_br %no_match, ^reset, ^apply_chars(%after, %inclusive : i64,i1)
  ^apply_chars(%char_end: i64, %inclusive_end: i1):
    %rv = llvm.call @apply_char_motion(%opv, %before, %char_end, %inclusive_end) : (i64,i64,i64,i1) -> i64
    cf.br ^finish(%rv : i64)
  ^findcheck:
    %isf = arith.cmpi eq, %k, %fkey : i64
    %isF = arith.cmpi eq, %k, %Fkey : i64
    %ist = arith.cmpi eq, %k, %tkey : i64
    %isT = arith.cmpi eq, %k, %Tkey : i64
    %issemi = arith.cmpi eq, %k, %ksemi : i64
    %iscomma = arith.cmpi eq, %k, %kcomma : i64
    %findany1 = arith.ori %isf, %isF : i1
    %findany2 = arith.ori %ist, %isT : i1
    %findany3 = arith.ori %findany1, %findany2 : i1
    %frep = arith.ori %issemi, %iscomma : i1
    %findany = arith.ori %findany3, %frep : i1
    cf.cond_br %findany, ^findmotion(%frep, %iscomma : i1, i1), ^reset
  ^findmotion(%isrep: i1, %isrev: i1):
    cf.cond_br %isrep, ^findrep(%isrev : i1), ^findfresh
  ^findrep(%rev: i1):
    %revv = arith.extui %rev : i1 to i64
    llvm.store %cntv, %cp : i64, !llvm.ptr
    %fr = llvm.call @find_repeat(%revv) : (i64) -> i64
    cf.br ^findchk(%revv, %fr : i64,i64)
  ^findfresh:
    %fm = llvm.call @find_motion(%k, %cntv) : (i64, i64) -> i64
    cf.br ^findchk(%z, %fm : i64,i64)
  ^findchk(%direction_flip: i64, %find_result: i64):
    %findok = arith.cmpi sgt, %find_result, %z : i64
    cf.cond_br %findok, ^applyfind, ^finish(%find_result : i64)
  ^applyfind:
    %find_pos = llvm.load %curp : !llvm.ptr -> i64
    %backp = llvm.mlir.addressof @g_find_back : !llvm.ptr
    %back = llvm.load %backp : !llvm.ptr -> i64
    %direction = arith.xori %back, %direction_flip : i64
    %forwards = arith.cmpi eq, %direction, %z : i64
    cf.br ^apply_chars(%find_pos, %forwards : i64,i1)
  ^reset:
    cf.br ^finish(%z : i64)
  ^finish(%operator_status: i64):
    llvm.store %z, %opp : i64, !llvm.ptr
    llvm.store %z, %cp : i64, !llvm.ptr
    llvm.store %z, %saved_countp : i64, !llvm.ptr
    %prfp = llvm.mlir.addressof @g_prefix : !llvm.ptr
    llvm.store %z, %prfp : i64, !llvm.ptr
    llvm.call @reg_clear_selection() : () -> ()
    llvm.return %operator_status : i64
  }

  llvm.func @indent_line_range(%first: i64, %last_req: i64, %dir: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %max_length = arith.constant 9223372036854775807 : i128
    %zero_growth = arith.constant 0 : i128
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %space = llvm.mlir.constant(32 : i64) : i64
    %tab = llvm.mlir.constant(9 : i64) : i64
    %nlines = llvm.call @line_count_now() : () -> i64
    %maxln = arith.subi %nlines, %one : i64
    %past = arith.cmpi ugt, %last_req, %maxln : i64
    %lastidx = arith.select %past, %maxln, %last_req : i64
    %has_rows = arith.cmpi ule, %first, %lastidx : i64
    cf.cond_br %has_rows, ^setup, ^finish(%z : i64)
  ^setup:
    %swp = llvm.mlir.addressof @g_shiftwidth : !llvm.ptr
    %sw = llvm.load %swp : !llvm.ptr -> i64
    %etp = llvm.mlir.addressof @g_expandtab : !llvm.ptr
    %et = llvm.load %etp : !llvm.ptr -> i64
    %right = arith.cmpi eq, %dir, %one : i64
    %left = arith.cmpi eq, %dir, %m1 : i64
    %expand = arith.cmpi ne, %et, %z : i64
    %indent = arith.select %expand, %sw, %one : i64
    cf.cond_br %left, ^walk(%lastidx, %z : i64,i64), ^measure
  ^measure:
    cf.cond_br %right, ^measure_shift, ^measure_normalize(%first, %zero_growth : i64,i128)
  ^measure_shift:
    %span = arith.subi %lastidx, %first : i64
    %rows = arith.addi %span, %one : i64
    %wide_rows = arith.extui %rows : i64 to i128
    %wide_indent = arith.extui %indent : i64 to i128
    %added = arith.muli %wide_rows, %wide_indent : i128
    cf.br ^reserve(%added, %indent : i128,i64)
  ^measure_normalize(%row: i64, %needed: i128):
    %head = llvm.call @line_start(%row) : (i64) -> i64
    %padding = llvm.call @indent_padding(%head, %sw) : (i64,i64) -> i64
    %wide_padding = arith.extui %padding : i64 to i128
    %total = arith.addi %needed, %wide_padding : i128
    %done = arith.cmpi eq, %row, %lastidx : i64
    %next = arith.addi %row, %one : i64
    cf.cond_br %done, ^normalize_size, ^measure_normalize(%next, %total : i64,i128)
  ^normalize_size:
    %nothing = arith.cmpi eq, %total, %zero_growth : i128
    cf.cond_br %nothing, ^finish(%z : i64), ^reserve(%total, %sw : i128,i64)
  ^reserve(%growth: i128, %template_size: i64):
    // Horizontal whitespace doesn't grow the newline index. Reserve the
    // final text size before the first splice can capture undo or edit a row.
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %dlp : !llvm.ptr -> i64
    %wide_bytes = arith.extui %doclen : i64 to i128
    %sum = arith.addi %wide_bytes, %growth : i128
    %overflow = arith.cmpi ugt, %sum, %max_length : i128
    cf.cond_br %overflow, ^too_large, ^reserve_text
  ^too_large:
    %error_size = arith.constant -75 : i64
    cf.br ^error(%error_size : i64)
  ^reserve_text:
    %length = arith.trunci %sum : i128 to i64
    %reserved = llvm.call @pt_reserve_text(%length) : (i64) -> i64
    %reserve_failed = arith.cmpi slt, %reserved, %z : i64
    cf.cond_br %reserve_failed, ^error(%reserved : i64), ^fill
  ^fill:
    %template = llvm.alloca %template_size x i8 : (i64) -> !llvm.ptr
    %text = llvm.ptrtoint %template : !llvm.ptr to i64
    %tabs = arith.cmpi eq, %et, %z : i64
    %indent_tabs = arith.andi %right, %tabs : i1
    %byte = arith.select %indent_tabs, %tab, %space : i64
    %filled = llvm.call @fill_bytes(%text, %byte, %template_size) : (i64,i64,i64) -> i64
    cf.br ^walk(%lastidx, %text : i64,i64)
  ^walk(%ln: i64, %src: i64):
    %start = llvm.call @line_start(%ln) : (i64) -> i64
    cf.cond_br %right, ^splice(%z, %indent : i64,i64), ^measure_row
  ^measure_row:
    cf.cond_br %left, ^trim_row, ^normalize_row
  ^trim_row:
    %indent_end = llvm.call @indent_ws_end(%start) : (i64) -> i64
    %width = arith.subi %indent_end, %start : i64
    %removed = arith.minui %width, %sw : i64
    cf.br ^check_edit(%removed, %z : i64,i64)
  ^normalize_row:
    %pad = llvm.call @indent_padding(%start, %sw) : (i64,i64) -> i64
    cf.br ^check_edit(%z, %pad : i64,i64)
  ^check_edit(%cut: i64, %add: i64):
    %edits = arith.ori %cut, %add : i64
    %noop = arith.cmpi eq, %edits, %z : i64
    cf.cond_br %noop, ^next_row, ^splice(%cut, %add : i64,i64)
  ^splice(%remove_bytes: i64, %add_bytes: i64):
    %result_edit = llvm.call @pt_replace_in_group(%start, %remove_bytes, %src, %add_bytes) : (i64,i64,i64,i64) -> i64
    %failed = arith.cmpi slt, %result_edit, %z : i64
    cf.cond_br %failed, ^error(%result_edit : i64), ^changed
  ^changed:
    %invalidated = llvm.call @col_cache_invalidate() : () -> i64
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dp : i64, !llvm.ptr
    cf.br ^next_row
  ^next_row:
    %complete = arith.cmpi eq, %ln, %first : i64
    %prev = arith.subi %ln, %one : i64
    cf.cond_br %complete, ^finish(%z : i64), ^walk(%prev, %src : i64,i64)
  ^error(%err: i64):
    %reported = llvm.call @edit_memory_error(%err) : (i64) -> i64
    cf.br ^finish(%reported : i64)
  ^finish(%result: i64):
    %group = llvm.mlir.addressof @g_insert_group : !llvm.ptr
    llvm.store %z, %group : i64, !llvm.ptr
    llvm.return %result : i64
  }

  llvm.func internal @indent_padding(%start: i64, %shiftwidth: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %indent_end = llvm.call @indent_ws_end(%start) : (i64) -> i64
    %width = arith.subi %indent_end, %start : i64
    %remainder = arith.remui %width, %shiftwidth : i64
    %aligned = arith.cmpi eq, %remainder, %zero : i64
    %unaligned_padding = arith.subi %shiftwidth, %remainder : i64
    %padding = arith.select %aligned, %zero, %unaligned_padding : i64
    llvm.return %padding : i64
  }

  llvm.func @fill_bytes(%buf: i64, %b: i64, %n: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    cf.br ^loop(%z : i64)
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %n : i64
    cf.cond_br %done, ^out, ^body(%i : i64)
  ^body(%j: i64):
    %st = llvm.call @store_byte(%buf, %j, %b) : (i64,i64,i64) -> i64
    %nj = arith.addi %j, %one : i64
    cf.br ^loop(%nj : i64)
  ^out:
    llvm.return %buf : i64
  }

  llvm.func @indent_ws_end(%start: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %space = llvm.mlir.constant(32 : i64) : i64
    %tab = llvm.mlir.constant(9 : i64) : i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dl = llvm.load %dlp : !llvm.ptr -> i64
    cf.br ^loop(%start : i64)
  ^loop(%p: i64):
    %end = arith.cmpi uge, %p, %dl : i64
    cf.cond_br %end, ^out(%p : i64), ^test(%p : i64)
  ^test(%q: i64):
    %b = llvm.call @doc_byte_at(%q) : (i64) -> i64
    %issp = arith.cmpi eq, %b, %space : i64
    %istb = arith.cmpi eq, %b, %tab : i64
    %ws = arith.ori %issp, %istb : i1
    %nq = arith.addi %q, %one : i64
    cf.cond_br %ws, ^loop(%nq : i64), ^out(%q : i64)
  ^out(%r: i64):
    llvm.return %r : i64
  }
