// ---------------------------------------------------------------------------
// Motions
// ---------------------------------------------------------------------------
// Move one codepoint left, never past %floor.  %floor is the line start in
// normal mode and byte zero in insert mode.
  llvm.func @move_left(%floor: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %prev = llvm.call @utf8_prev_at(%cur, %floor) : (i64, i64) -> i64
    %moved = arith.cmpi ne, %prev, %cur : i64
    cf.cond_br %moved, ^land, ^done
  ^land:
    llvm.call @vertical_goal_reset() : () -> ()
    llvm.store %prev, %curp : i64, !llvm.ptr
    cf.br ^done
  ^done:
    llvm.return %c0 : i64
  }

  llvm.func @move_left_normal() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %atstart = arith.cmpi eq, %cur, %c0 : i64
    cf.cond_br %atstart, ^done, ^go
  ^go:
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %floor = llvm.call @line_start(%line) : (i64) -> i64
    %r = llvm.call @move_left(%floor) : (i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %c0 : i64
  }

  llvm.func @move_left_insert() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %r = llvm.call @move_left(%c0) : (i64) -> i64
    llvm.return %c0 : i64
  }

// Move one codepoint right.  %block_nl refuses to land on a newline (normal
// mode); %clamp limits the destination to the document end (insert mode).
  llvm.func @move_right(%block_nl: i64, %clamp: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dl = llvm.load %dlp : !llvm.ptr -> i64
    %eof = arith.cmpi uge, %cur, %dl : i64
    cf.cond_br %eof, ^done, ^check
  ^check:
    %checkn = arith.cmpi ne, %block_nl, %c0 : i64
    cf.cond_br %checkn, ^linebreak(%cur : i64), ^advance
  ^linebreak(%at: i64):
    %b = llvm.call @doc_byte_at(%at) : (i64) -> i64
    %nl = arith.cmpi eq, %b, %c10 : i64
    cf.cond_br %nl, ^done, ^advance
  ^advance:
    %n = llvm.call @utf8_len_at(%cur) : (i64) -> i64
    %nc = arith.addi %cur, %n : i64
    %do_clamp = arith.cmpi ne, %clamp, %c0 : i64
    cf.cond_br %do_clamp, ^clamp, ^limit
  ^clamp:
    %pastc = arith.cmpi ugt, %nc, %dl : i64
    %bounded = arith.select %pastc, %dl, %nc : i64
    llvm.store %bounded, %curp : i64, !llvm.ptr
    llvm.call @vertical_goal_reset() : () -> ()
    cf.br ^done
  ^limit:
    %past = arith.cmpi uge, %nc, %dl : i64
    cf.cond_br %past, ^done, ^checknl(%nc : i64)
  ^checknl(%nc2: i64):
    %checknl2 = arith.cmpi ne, %block_nl, %c0 : i64
    cf.cond_br %checknl2, ^nlbyte(%nc2 : i64), ^store(%nc2 : i64)
  ^nlbyte(%nc3: i64):
    %b2 = llvm.call @doc_byte_at(%nc3) : (i64) -> i64
    %nl2 = arith.cmpi eq, %b2, %c10 : i64
    cf.cond_br %nl2, ^done, ^store(%nc3 : i64)
  ^store(%p: i64):
    llvm.store %p, %curp : i64, !llvm.ptr
    llvm.call @vertical_goal_reset() : () -> ()
    cf.br ^done
  ^done:
    llvm.return %c0 : i64
  }

  llvm.func @move_right_normal() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %r = llvm.call @move_right(%one, %c0) : (i64,i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @move_right_insert() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %r = llvm.call @move_right(%c0, %one) : (i64,i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @line_start_core() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    llvm.call @vertical_goal_reset() : () -> ()
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %ls = llvm.call @line_start(%line) : (i64) -> i64
    llvm.store %ls, %curp : i64, !llvm.ptr
    llvm.return %c0 : i64
  }

  llvm.func internal @line_end_offset(%line: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %count = llvm.call @line_count_now() : () -> i64
    %next = arith.addi %line, %one : i64
    %has_next = arith.cmpi ult, %next, %count : i64
    cf.cond_br %has_next, ^terminated, ^last
  ^terminated:
    %ns = llvm.call @line_start(%next) : (i64) -> i64
    %end = arith.subi %ns, %one : i64
    llvm.return %end : i64
  ^last:
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dl = llvm.load %dlp : !llvm.ptr -> i64
    llvm.return %dl : i64
  }

  llvm.func internal @counted_eol_row(%row: i64, %count: i64) -> i64 {
    %one = arith.constant 1 : i64
    %rows = llvm.call @real_line_count() : () -> i64
    %last = arith.subi %rows, %one : i64
    %ceiling = arith.maxui %row, %last : i64
    %remaining = arith.subi %count, %one : i64
    %available = arith.subi %ceiling, %row : i64
    %step = arith.minui %available, %remaining : i64
    %target = arith.addi %row, %step : i64
    llvm.return %target : i64
  }

  llvm.func @line_end_core() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    llvm.call @vertical_goal_reset() : () -> ()
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %end = llvm.call @line_end_offset(%line) : (i64) -> i64
    llvm.store %end, %curp : i64, !llvm.ptr
    llvm.return %zero : i64
  }

  llvm.func @line_end_normal() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %start = llvm.call @line_start(%line) : (i64) -> i64
    %end = llvm.call @line_end_offset(%line) : (i64) -> i64
    %last = llvm.call @last_display_cell_at(%end, %start) : (i64,i64) -> i64
    llvm.store %last, %curp : i64, !llvm.ptr
    %end_goal = llvm.mlir.constant(-1 : i64) : i64
    llvm.call @vertical_goal_store(%last, %end_goal) : (i64,i64) -> ()
    llvm.return %zero : i64
  }

  llvm.func @first_nonblank_core() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    llvm.call @vertical_goal_reset() : () -> ()
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %start = llvm.call @line_start(%line) : (i64) -> i64
    %indent = llvm.call @indent_ws_end(%start) : (i64) -> i64
    %no_indent = arith.cmpi eq, %indent, %start : i64
    cf.cond_br %no_indent, ^done(%indent : i64), ^bound
  ^bound:
    %end = llvm.call @line_end_offset(%line) : (i64) -> i64
    %only_indent = arith.cmpi eq, %indent, %end : i64
    %one = arith.constant 1 : i64
    %last_blank = arith.subi %indent, %one : i64
    %pos = arith.select %only_indent, %last_blank, %indent : i64
    cf.br ^done(%pos : i64)
  ^done(%dest: i64):
    llvm.store %dest, %curp : i64, !llvm.ptr
    llvm.return %c0 : i64
  }

  llvm.func internal @goto_line_jump(%line: i64) -> i64 {
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %before = llvm.load %curp : !llvm.ptr -> i64
    %start = llvm.call @line_start(%line) : (i64) -> i64
    llvm.store %start, %curp : i64, !llvm.ptr
    %r = llvm.call @first_nonblank_core() : () -> i64
    llvm.call @fold_reveal(%line) : (i64) -> ()
    llvm.call @jump_record_if_moved(%before) : (i64) -> ()
    llvm.return %r : i64
  }

  llvm.func internal @vertical_goal_clear_window(%w: i64) {
    %field = llvm.mlir.constant(104 : i64) : i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    %cleared = llvm.call @win_set(%w, %field, %zero) : (i64,i64,i64) -> i64
    llvm.return
  }

  llvm.func internal @vertical_goal_reset() {
    %wp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %win = llvm.load %wp : !llvm.ptr -> i64
    llvm.call @vertical_goal_clear_window(%win) : (i64) -> ()
    llvm.return
  }

  // A goal belongs to one view and to the text and display geometry where
  // the last vertical landing occurred. -1 requests the last cell.
  llvm.func internal @vertical_goal_store(%cursor: i64, %goal: i64) {
    %one = llvm.mlir.constant(1 : i64) : i64
    %c96 = llvm.mlir.constant(96 : i64) : i64
    %c104 = llvm.mlir.constant(104 : i64) : i64
    %c112 = llvm.mlir.constant(112 : i64) : i64
    %c120 = llvm.mlir.constant(120 : i64) : i64
    %wp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %win = llvm.load %wp : !llvm.ptr -> i64
    %vp = llvm.mlir.addressof @g_lsp_version : !llvm.ptr
    %version = llvm.load %vp : !llvm.ptr -> i64
    %tabstop = llvm.call @get_tabstop() : () -> i64
    %landing = arith.addi %cursor, %one : i64
    %g = llvm.call @win_set(%win, %c96, %goal) : (i64,i64,i64) -> i64
    %p = llvm.call @win_set(%win, %c104, %landing) : (i64,i64,i64) -> i64
    %v = llvm.call @win_set(%win, %c112, %version) : (i64,i64,i64) -> i64
    %ts = llvm.call @win_set(%win, %c120, %tabstop) : (i64,i64,i64) -> i64
    llvm.return
  }

  llvm.func internal @vertical_goal_get() -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %c96 = llvm.mlir.constant(96 : i64) : i64
    %c104 = llvm.mlir.constant(104 : i64) : i64
    %c112 = llvm.mlir.constant(112 : i64) : i64
    %c120 = llvm.mlir.constant(120 : i64) : i64
    %wp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %win = llvm.load %wp : !llvm.ptr -> i64
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cursor = llvm.load %cp : !llvm.ptr -> i64
    %encoded = arith.addi %cursor, %one : i64
    %expected = llvm.call @win_get(%win, %c104) : (i64,i64) -> i64
    %same_cursor = arith.cmpi eq, %expected, %encoded : i64
    cf.cond_br %same_cursor, ^geometry, ^actual
  ^geometry:
    %vp = llvm.mlir.addressof @g_lsp_version : !llvm.ptr
    %version = llvm.load %vp : !llvm.ptr -> i64
    %old_version = llvm.call @win_get(%win, %c112) : (i64,i64) -> i64
    %tabstop = llvm.call @get_tabstop() : () -> i64
    %old_tabstop = llvm.call @win_get(%win, %c120) : (i64,i64) -> i64
    %same_document = arith.cmpi eq, %version, %old_version : i64
    %same_tabstop = arith.cmpi eq, %tabstop, %old_tabstop : i64
    %valid = arith.andi %same_document, %same_tabstop : i1
    cf.cond_br %valid, ^saved, ^actual
  ^saved:
    %goal = llvm.call @win_get(%win, %c96) : (i64,i64) -> i64
    llvm.return %goal : i64
  ^actual:
    %actual_col = llvm.call @column_at_cursor() : () -> i64
    llvm.return %actual_col : i64
  }

  llvm.func @set_cursor_on_line(%target: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %end_goal = llvm.mlir.constant(-1 : i64) : i64
    %newline = llvm.mlir.constant(10 : i64) : i64
    %down = arith.constant false
    %desired = llvm.call @vertical_goal_get() : () -> i64
    %at_end = arith.cmpi eq, %desired, %end_goal : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    cf.cond_br %at_end, ^line_end, ^point
  ^line_end:
    %end = llvm.call @line_end_offset(%target) : (i64) -> i64
    cf.br ^check_boundary(%end : i64)
  ^point:
    %point_result = llvm.call @line_point_at_column(%target, %desired, %down) : (i64,i64,i1) -> !llvm.struct<(i64,i64)>
    %offset = llvm.extractvalue %point_result[0] : !llvm.struct<(i64,i64)>
    %column = llvm.extractvalue %point_result[1] : !llvm.struct<(i64,i64)>
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    %mode = llvm.load %mp : !llvm.ptr -> i64
    %normal = arith.cmpi eq, %mode, %zero : i64
    cf.cond_br %normal, ^normal_bound, ^cache
  ^normal_bound:
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %dlp : !llvm.ptr -> i64
    %eof = arith.cmpi eq, %offset, %len : i64
    %byte = llvm.call @doc_byte_at(%offset) : (i64) -> i64
    %lf = arith.cmpi eq, %byte, %newline : i64
    %boundary = arith.ori %eof, %lf : i1
    cf.cond_br %boundary, ^check_boundary(%offset : i64), ^cache
  ^check_boundary(%boundary_offset: i64):
    %start = llvm.call @line_start(%target) : (i64) -> i64
    %last = llvm.call @last_display_cell_at(%boundary_offset, %start) : (i64,i64) -> i64
    cf.br ^land(%last : i64)
  ^cache:
    %primed = llvm.call @col_cache_store(%offset, %target, %column) : (i64,i64,i64) -> i64
    cf.br ^land(%offset : i64)
  ^land(%destination: i64):
    llvm.store %destination, %curp : i64, !llvm.ptr
    llvm.call @vertical_goal_store(%destination, %desired) : (i64,i64) -> ()
    llvm.return %zero : i64
  }

  llvm.func @move_up() -> i64 {
    %delta = llvm.mlir.constant(-1 : i64) : i64
    %r = llvm.call @page_move(%delta) : (i64) -> i64
    llvm.return %r : i64
  }

  llvm.func @move_down() -> i64 {
    %delta = llvm.mlir.constant(1 : i64) : i64
    %r = llvm.call @page_move(%delta) : (i64) -> i64
    llvm.return %r : i64
  }

  llvm.func @page_move(%delta: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %count = llvm.call @line_count_now() : () -> i64
    %last = arith.subi %count, %c1 : i64
    %target = llvm.call @fold_offset_line(%line, %delta, %last) : (i64, i64, i64) -> i64
    %moved = arith.cmpi ne, %target, %line : i64
    cf.cond_br %moved, ^move, ^out
  ^move:
    %r = llvm.call @set_cursor_on_line(%target) : (i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %c0 : i64
  }

  llvm.func @is_word_byte(%b: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %ca = llvm.mlir.constant(97 : i64) : i64
    %cz = llvm.mlir.constant(122 : i64) : i64
    %cA = llvm.mlir.constant(65 : i64) : i64
    %cZ = llvm.mlir.constant(90 : i64) : i64
    %c0d = llvm.mlir.constant(48 : i64) : i64
    %c9d = llvm.mlir.constant(57 : i64) : i64
    %cus = llvm.mlir.constant(95 : i64) : i64
    %hi = arith.cmpi uge, %b, %c128 : i64
    cf.cond_br %hi, ^yes, ^lower
  ^lower:
    %la = arith.cmpi uge, %b, %ca : i64
    %lz = arith.cmpi ule, %b, %cz : i64
    %l = arith.andi %la, %lz : i1
    cf.cond_br %l, ^yes, ^upper
  ^upper:
    %ua = arith.cmpi uge, %b, %cA : i64
    %uz = arith.cmpi ule, %b, %cZ : i64
    %u = arith.andi %ua, %uz : i1
    cf.cond_br %u, ^yes, ^digit
  ^digit:
    %da = arith.cmpi uge, %b, %c0d : i64
    %dz = arith.cmpi ule, %b, %c9d : i64
    %d = arith.andi %da, %dz : i1
    cf.cond_br %d, ^yes, ^under
  ^under:
    %us = arith.cmpi eq, %b, %cus : i64
    cf.cond_br %us, ^yes, ^no
  ^yes:
    llvm.return %c1 : i64
  ^no:
    llvm.return %c0 : i64
  }

  llvm.func @word_next(%p: i64) -> i64 {
    %n = llvm.call @utf8_len_at(%p) : (i64) -> i64
    %r = arith.addi %p, %n : i64
    llvm.return %r : i64
  }

  llvm.func @word_prev(%p: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %prev = llvm.call @utf8_prev_at(%p, %c0) : (i64, i64) -> i64
    llvm.return %prev : i64
  }

  llvm.func @is_ws_byte(%b: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %sp = llvm.mlir.constant(32 : i64) : i64
    %tb = llvm.mlir.constant(9 : i64) : i64
    %nl = llvm.mlir.constant(10 : i64) : i64
    %cr = llvm.mlir.constant(13 : i64) : i64
    %a = arith.cmpi eq, %b, %sp : i64
    %c = arith.cmpi eq, %b, %tb : i64
    %d = arith.cmpi eq, %b, %nl : i64
    %e = arith.cmpi eq, %b, %cr : i64
    %ab = arith.ori %a, %c : i1
    %de = arith.ori %d, %e : i1
    %ws = arith.ori %ab, %de : i1
    %r = arith.select %ws, %one, %z : i64
    llvm.return %r : i64
  }

  // Every byte of a non-ASCII scalar is in the same word class.
  llvm.func internal @word_byte_class(%byte: i64, %big: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %ws = llvm.call @is_ws_byte(%byte) : (i64) -> i64
    %blank = arith.cmpi ne, %ws, %zero : i64
    cf.cond_br %blank, ^space, ^text
  ^space:
    llvm.return %zero : i64
  ^text:
    %word_byte = llvm.call @is_word_byte(%byte) : (i64) -> i64
    %keyword = arith.cmpi ne, %word_byte, %zero : i64
    %word = arith.ori %big, %keyword : i1
    %class = arith.select %word, %one, %two : i64
    llvm.return %class : i64
  }

  // Distinguish an empty line from whitespace. Each empty line is a
  // separate stop for word-start motions and for backward word ends.
  llvm.func internal @motion_word_class(%pos: i64, %big: i1) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %empty_line = arith.constant 3 : i64
    %newline = arith.constant 10 : i64
    %byte = llvm.call @doc_byte_at(%pos) : (i64) -> i64
    %lf = arith.cmpi eq, %byte, %newline : i64
    cf.cond_br %lf, ^check_start, ^classify
  ^classify:
    %class = llvm.call @word_byte_class(%byte, %big) : (i64,i1) -> i64
    llvm.return %class : i64
  ^check_start:
    %first = arith.cmpi eq, %pos, %zero : i64
    cf.cond_br %first, ^out(%empty_line : i64), ^check_previous
  ^check_previous:
    %previous = arith.subi %pos, %one : i64
    %prior_byte = llvm.call @doc_byte_at(%previous) : (i64) -> i64
    %empty = arith.cmpi eq, %prior_byte, %newline : i64
    %kind = arith.select %empty, %empty_line, %zero : i64
    cf.br ^out(%kind : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Normal w/W stop on the final scalar, but an exclusive operator
  // endpoint must include that scalar without consuming the final LF.
  llvm.func internal @word_motion_eof(%exclusive: i1) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %rows = llvm.call @real_line_count() : () -> i64
    %row = arith.subi %rows, %one : i64
    %end = llvm.call @line_end_offset(%row) : (i64) -> i64
    %opp = llvm.mlir.addressof @g_op : !llvm.ptr
    %op = llvm.load %opp : !llvm.ptr -> i64
    %pending = arith.cmpi ne, %op, %zero : i64
    %keep_end = arith.andi %pending, %exclusive : i1
    cf.cond_br %keep_end, ^out(%end : i64), ^last
  ^last:
    %start = llvm.call @line_start(%row) : (i64) -> i64
    %last = llvm.call @utf8_prev_at(%end, %start) : (i64,i64) -> i64
    cf.br ^out(%last : i64)
  ^out(%pos: i64):
    llvm.return %pos : i64
  }

  llvm.func internal @word_motion_forward(%big: i1, %to_end: i1) -> i64 {
    %zero = arith.constant 0 : i64
    %empty_line = arith.constant 3 : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %eof = arith.cmpi uge, %cur, %len : i64
    cf.cond_br %eof, ^done, ^start
  ^start:
    cf.cond_br %to_end, ^seek_next(%cur, %zero : i64,i64), ^start_class
  ^start_class:
    %initial = llvm.call @motion_word_class(%cur, %big) : (i64,i1) -> i64
    cf.br ^seek_next(%cur, %initial : i64,i64)
  ^seek_next(%at: i64, %run_class: i64):
    %next = llvm.call @word_next(%at) : (i64) -> i64
    %past = arith.cmpi uge, %next, %len : i64
    cf.cond_br %past, ^eof_limit, ^seek
  ^seek:
    %class = llvm.call @motion_word_class(%next, %big) : (i64,i1) -> i64
    %space = arith.cmpi eq, %class, %zero : i64
    %empty = arith.cmpi eq, %class, %empty_line : i64
    cf.cond_br %to_end, ^find_end, ^find_start
  ^find_start:
    %same = arith.cmpi eq, %class, %run_class : i64
    %not_empty = arith.cmpi ne, %class, %empty_line : i64
    %in_run = arith.andi %same, %not_empty : i1
    %skip = arith.ori %in_run, %space : i1
    // Whitespace ends the current run, even if the next word has the same class.
    cf.cond_br %skip, ^seek_next(%next, %class : i64,i64), ^land(%next : i64)
  ^find_end:
    %no_word = arith.ori %space, %empty : i1
    cf.cond_br %no_word, ^seek_next(%next, %zero : i64,i64), ^end_step(%next : i64)
  ^end_step(%last: i64):
    %after = llvm.call @word_next(%last) : (i64) -> i64
    %at_eof = arith.cmpi uge, %after, %len : i64
    cf.cond_br %at_eof, ^land(%last : i64), ^end_check
  ^end_check:
    %after_class = llvm.call @motion_word_class(%after, %big) : (i64,i1) -> i64
    %in_word = arith.cmpi eq, %after_class, %class : i64
    cf.cond_br %in_word, ^end_step(%after : i64), ^land(%last : i64)
  ^eof_limit:
    %exclusive = arith.constant true
    %want_boundary = arith.xori %to_end, %exclusive : i1
    %limit = llvm.call @word_motion_eof(%want_boundary) : (i1) -> i64
    cf.br ^land(%limit : i64)
  ^land(%dest: i64):
    %moved = arith.cmpi ne, %dest, %cur : i64
    cf.cond_br %moved, ^store, ^done
  ^store:
    llvm.store %dest, %curp : i64, !llvm.ptr
    llvm.call @vertical_goal_reset() : () -> ()
    cf.br ^done
  ^done:
    llvm.return %zero : i64
  }

  llvm.func internal @word_motion_backward(%big: i1, %to_end: i1) -> i64 {
    %zero = arith.constant 0 : i64
    %empty_line = arith.constant 3 : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %at_start = arith.cmpi eq, %cur, %zero : i64
    cf.cond_br %at_start, ^done, ^start
  ^start:
    cf.cond_br %to_end, ^skip_current_check, ^seek_step(%cur : i64)
  ^skip_current_check:
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %inside = arith.cmpi ult, %cur, %len : i64
    cf.cond_br %inside, ^current_class, ^seek_step(%cur : i64)
  ^current_class:
    %initial = llvm.call @motion_word_class(%cur, %big) : (i64,i1) -> i64
    %text = arith.cmpi ne, %initial, %zero : i64
    %not_empty = arith.cmpi ne, %initial, %empty_line : i64
    %skip_current = arith.andi %text, %not_empty : i1
    cf.cond_br %skip_current, ^skip_run(%cur : i64), ^seek_step(%cur : i64)
  ^skip_run(%here: i64):
    %prior = llvm.call @word_prev(%here) : (i64) -> i64
    %prior_class = llvm.call @motion_word_class(%prior, %big) : (i64,i1) -> i64
    %same = arith.cmpi eq, %prior_class, %initial : i64
    %start_of_doc = arith.cmpi eq, %prior, %zero : i64
    cf.cond_br %start_of_doc, ^land(%zero : i64), ^skip_check
  ^skip_check:
    cf.cond_br %same, ^skip_run(%prior : i64), ^seek(%prior, %prior_class : i64,i64)
  ^seek_step(%at: i64):
    %prev = llvm.call @word_prev(%at) : (i64) -> i64
    %class = llvm.call @motion_word_class(%prev, %big) : (i64,i1) -> i64
    cf.br ^seek(%prev, %class : i64,i64)
  ^seek(%pos: i64, %kind: i64):
    %at_zero = arith.cmpi eq, %pos, %zero : i64
    cf.cond_br %at_zero, ^land(%pos : i64), ^check_space
  ^check_space:
    %space = arith.cmpi eq, %kind, %zero : i64
    cf.cond_br %space, ^seek_step(%pos : i64), ^check_start
  ^check_start:
    %empty = arith.cmpi eq, %kind, %empty_line : i64
    %stop = arith.ori %to_end, %empty : i1
    cf.cond_br %stop, ^land(%pos : i64), ^start_step(%pos : i64)
  ^start_step(%last: i64):
    %before = llvm.call @word_prev(%last) : (i64) -> i64
    %before_class = llvm.call @motion_word_class(%before, %big) : (i64,i1) -> i64
    %in_word = arith.cmpi eq, %before_class, %kind : i64
    %can_retreat = arith.cmpi ne, %before, %zero : i64
    %scan = arith.andi %in_word, %can_retreat : i1
    %dest = arith.select %in_word, %before, %last : i64
    cf.cond_br %scan, ^start_step(%before : i64), ^land(%dest : i64)
  ^land(%result: i64):
    llvm.store %result, %curp : i64, !llvm.ptr
    llvm.call @vertical_goal_reset() : () -> ()
    cf.br ^done
  ^done:
    llvm.return %zero : i64
  }

  llvm.func @word_forward() -> i64 {
    %small = arith.constant false
    %r = llvm.call @word_motion_forward(%small, %small) : (i1,i1) -> i64
    llvm.return %r : i64
  }

  llvm.func @word_backward() -> i64 {
    %small = arith.constant false
    %r = llvm.call @word_motion_backward(%small, %small) : (i1,i1) -> i64
    llvm.return %r : i64
  }

  llvm.func @word_end() -> i64 {
    %small = arith.constant false
    %end = arith.constant true
    %r = llvm.call @word_motion_forward(%small, %end) : (i1,i1) -> i64
    llvm.return %r : i64
  }

  llvm.func @bigword_forward() -> i64 {
    %big = arith.constant true
    %start = arith.constant false
    %r = llvm.call @word_motion_forward(%big, %start) : (i1,i1) -> i64
    llvm.return %r : i64
  }

  llvm.func @bigword_backward() -> i64 {
    %big = arith.constant true
    %start = arith.constant false
    %r = llvm.call @word_motion_backward(%big, %start) : (i1,i1) -> i64
    llvm.return %r : i64
  }

  llvm.func @bigword_end() -> i64 {
    %big = arith.constant true
    %r = llvm.call @word_motion_forward(%big, %big) : (i1,i1) -> i64
    llvm.return %r : i64
  }

  llvm.func @word_end_backward() -> i64 {
    %small = arith.constant false
    %end = arith.constant true
    %r = llvm.call @word_motion_backward(%small, %end) : (i1,i1) -> i64
    llvm.return %r : i64
  }

  llvm.func @bigword_end_backward() -> i64 {
    %big = arith.constant true
    %r = llvm.call @word_motion_backward(%big, %big) : (i1,i1) -> i64
    llvm.return %r : i64
  }

  // g_: last non-blank character on current line
  llvm.func @last_nonblank() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %sp = llvm.mlir.constant(32 : i64) : i64
    %tb = llvm.mlir.constant(9 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %ln = llvm.call @current_line(%cur) : (i64) -> i64
    %ls = llvm.call @line_start(%ln) : (i64) -> i64
    %end = llvm.call @line_end_offset(%ln) : (i64) -> i64
    cf.br ^loop(%end : i64)
  ^loop(%p: i64):
    %atls = arith.cmpi eq, %p, %ls : i64
    cf.cond_br %atls, ^set(%p : i64), ^test
  ^test:
    %prev = arith.subi %p, %one : i64
    %b = llvm.call @doc_byte_at(%prev) : (i64) -> i64
    %issp = arith.cmpi eq, %b, %sp : i64
    %istb = arith.cmpi eq, %b, %tb : i64
    %ws = arith.ori %issp, %istb : i1
    cf.cond_br %ws, ^loop(%prev : i64), ^scalar
  ^scalar:
    %last = llvm.call @utf8_prev_at(%p, %ls) : (i64,i64) -> i64
    cf.br ^set(%last : i64)
  ^set(%pf: i64):
    llvm.store %pf, %curp : i64, !llvm.ptr
    llvm.call @vertical_goal_reset() : () -> ()
    llvm.return %z : i64
  }

  // | : go to a 1-based display column without resting on the line break.
  llvm.func @goto_column(%col1: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %round_down = llvm.mlir.constant(false) : i1
    %target = arith.subi %col1, %one : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %pos = llvm.call @line_offset_at_column(%line, %target, %round_down) : (i64,i64,i1) -> i64
    %end = llvm.call @line_end_offset(%line) : (i64) -> i64
    %at_end = arith.cmpi eq, %pos, %end : i64
    cf.cond_br %at_end, ^back, ^done(%pos : i64)
  ^back:
    %start = llvm.call @line_start(%line) : (i64) -> i64
    %last = llvm.call @last_display_cell_at(%pos, %start) : (i64,i64) -> i64
    cf.br ^done(%last : i64)
  ^done(%dest: i64):
    llvm.store %dest, %curp : i64, !llvm.ptr
    llvm.call @vertical_goal_store(%dest, %target) : (i64,i64) -> ()
    llvm.return %zero : i64
  }

  // H (0), M (1), L (2): select a viewport row independently of cursor placement.
  llvm.func internal @screen_motion_line(%which: i64, %count: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %rop = llvm.mlir.addressof @g_rowoff : !llvm.ptr
    %ro = llvm.load %rop : !llvm.ptr -> i64
    %top_row = llvm.call @fold_visible_row(%ro) : (i64) -> i64
    %tr = llvm.call @win_text_rows() : () -> i64
    %lc = llvm.call @real_line_count() : () -> i64
    %lastdoc = arith.subi %lc, %one : i64
    %last_row = llvm.call @fold_visible_row(%lastdoc) : (i64) -> i64
    %vis_end0 = arith.addi %top_row, %tr : i64
    %vis_end1 = arith.subi %vis_end0, %one : i64
    %bot = arith.minui %vis_end1, %last_row : i64
    %top = arith.minui %top_row, %bot : i64
    %span = arith.subi %bot, %top : i64
    %half = arith.divui %span, %two : i64
    %mid = arith.addi %top, %half : i64
    %delta0 = arith.subi %count, %one : i64
    %delta = arith.minui %delta0, %span : i64
    %high = arith.addi %top, %delta : i64
    %low = arith.subi %bot, %delta : i64
    %isM = arith.cmpi eq, %which, %one : i64
    %isL = arith.cmpi eq, %which, %two : i64
    %t1 = arith.select %isM, %mid, %high : i64
    %target = arith.select %isL, %low, %t1 : i64
    %target_line = llvm.call @fold_visible_line(%target) : (i64) -> i64
    llvm.return %target_line : i64
  }

  llvm.func internal @screen_move(%which: i64, %count: i64) -> i64 {
    %target = llvm.call @screen_motion_line(%which, %count) : (i64,i64) -> i64
    %r = llvm.call @goto_line_jump(%target) : (i64) -> i64
    llvm.return %r : i64
  }

  // zz (0), zt (1), zb (2): scroll window around cursor line
  llvm.func @scroll_view(%which: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %ln = llvm.call @current_line(%cur) : (i64) -> i64
    %row = llvm.call @fold_visible_row(%ln) : (i64) -> i64
    %tr = llvm.call @win_text_rows() : () -> i64
    %half = arith.divui %tr, %two : i64
    %top_c0 = arith.subi %row, %half : i64
    %neg_c = arith.cmpi slt, %top_c0, %z : i64
    %top_c = arith.select %neg_c, %z, %top_c0 : i64
    %trm1 = arith.subi %tr, %one : i64
    %top_b0 = arith.subi %row, %trm1 : i64
    %neg_b = arith.cmpi slt, %top_b0, %z : i64
    %top_b = arith.select %neg_b, %z, %top_b0 : i64
    %isT = arith.cmpi eq, %which, %one : i64
    %isB = arith.cmpi eq, %which, %two : i64
    %r1 = arith.select %isT, %row, %top_c : i64
    %top_row = arith.select %isB, %top_b, %r1 : i64
    %ro = llvm.call @fold_visible_line(%top_row) : (i64) -> i64
    %rop = llvm.mlir.addressof @g_rowoff : !llvm.ptr
    llvm.store %ro, %rop : i64, !llvm.ptr
    llvm.return %z : i64
  }

  // Ctrl-E (+1) / Ctrl-Y (-1): scroll viewport by delta lines
  llvm.func @scroll_line(%delta: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %rop = llvm.mlir.addressof @g_rowoff : !llvm.ptr
    %ro = llvm.load %rop : !llvm.ptr -> i64
    %lc = llvm.call @line_count_now() : () -> i64
    %last = arith.subi %lc, %one : i64
    %top_line = llvm.call @fold_offset_line(%ro, %delta, %last) : (i64, i64, i64) -> i64
    llvm.store %top_line, %rop : i64, !llvm.ptr
    %nr = llvm.call @fold_visible_row(%top_line) : (i64) -> i64
    // Keep cursor within visible rows [nr, nr + tr - 1]
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %ln = llvm.call @current_line(%cur) : (i64) -> i64
    %row = llvm.call @fold_visible_row(%ln) : (i64) -> i64
    %tr = llvm.call @win_text_rows() : () -> i64
    %bot0 = arith.addi %nr, %tr : i64
    %bot = arith.subi %bot0, %one : i64
    %above = arith.cmpi ult, %row, %nr : i64
    cf.cond_br %above, ^clamp_top, ^chk_bot
  ^clamp_top:
    %s1 = llvm.call @set_cursor_on_line(%top_line) : (i64) -> i64
    llvm.return %z : i64
  ^chk_bot:
    %below = arith.cmpi ugt, %row, %bot : i64
    cf.cond_br %below, ^clamp_bot, ^done
  ^clamp_bot:
    %bottom_line = llvm.call @fold_visible_line(%bot) : (i64) -> i64
    %s2 = llvm.call @set_cursor_on_line(%bottom_line) : (i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %z : i64
  }

  // %: jump to matching bracket (), [], {}
  llvm.func @match_bracket() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %nl = llvm.mlir.constant(10 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c41 = llvm.mlir.constant(41 : i64) : i64
    %c91 = llvm.mlir.constant(91 : i64) : i64
    %c93 = llvm.mlir.constant(93 : i64) : i64
    %c123 = llvm.mlir.constant(123 : i64) : i64
    %c125 = llvm.mlir.constant(125 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dl = llvm.load %dlp : !llvm.ptr -> i64
    // Scan forward on current line from cur until a bracket or newline
    cf.br ^find(%cur : i64)
  ^find(%p: i64):
    %eof = arith.cmpi uge, %p, %dl : i64
    cf.cond_br %eof, ^done, ^ftest(%p : i64)
  ^ftest(%p2: i64):
    %b = llvm.call @doc_byte_at(%p2) : (i64) -> i64
    %isnl = arith.cmpi eq, %b, %nl : i64
    cf.cond_br %isnl, ^done, ^fbr(%p2, %b : i64, i64)
  ^fbr(%p3: i64, %b2: i64):
    %o1 = arith.cmpi eq, %b2, %c40 : i64
    %o2 = arith.cmpi eq, %b2, %c91 : i64
    %o3 = arith.cmpi eq, %b2, %c123 : i64
    %isopen1 = arith.ori %o1, %o2 : i1
    %isopen = arith.ori %isopen1, %o3 : i1
    cf.cond_br %isopen, ^fwdstart(%p3, %b2, %o1, %o2 : i64, i64, i1, i1), ^chkclose(%p3, %b2 : i64, i64)
  ^chkclose(%p4: i64, %b3: i64):
    %cl1 = arith.cmpi eq, %b3, %c41 : i64
    %cl2 = arith.cmpi eq, %b3, %c93 : i64
    %cl3 = arith.cmpi eq, %b3, %c125 : i64
    %iscl1 = arith.ori %cl1, %cl2 : i1
    %iscl = arith.ori %iscl1, %cl3 : i1
    %np = arith.addi %p4, %one : i64
    cf.cond_br %iscl, ^backstart(%p4, %b3, %cl1, %cl2 : i64, i64, i1, i1), ^find(%np : i64)
  ^fwdstart(%fp0: i64, %ob: i64, %is40: i1, %is91: i1):
    %t1 = arith.select %is40, %c41, %c125 : i64
    %cb = arith.select %is91, %c93, %t1 : i64
    %fp1 = arith.addi %fp0, %one : i64
    cf.br ^fwd(%fp1, %z, %ob, %cb : i64, i64, i64, i64)
  ^fwd(%fp: i64, %d: i64, %ob2: i64, %cb2: i64):
    %feof = arith.cmpi uge, %fp, %dl : i64
    cf.cond_br %feof, ^done, ^fstep(%fp, %d, %ob2, %cb2 : i64, i64, i64, i64)
  ^fstep(%fp2: i64, %d2: i64, %ob3: i64, %cb3: i64):
    %fb = llvm.call @doc_byte_at(%fp2) : (i64) -> i64
    %eqo = arith.cmpi eq, %fb, %ob3 : i64
    %eqc = arith.cmpi eq, %fb, %cb3 : i64
    %fnext = arith.addi %fp2, %one : i64
    cf.cond_br %eqo, ^finc(%fnext, %d2, %ob3, %cb3 : i64, i64, i64, i64), ^fchk(%fp2, %fnext, %d2, %ob3, %cb3, %eqc : i64, i64, i64, i64, i64, i1)
  ^finc(%fn1: i64, %d3: i64, %ob4: i64, %cb4: i64):
    %nd = arith.addi %d3, %one : i64
    cf.br ^fwd(%fn1, %nd, %ob4, %cb4 : i64, i64, i64, i64)
  ^fchk(%fcur: i64, %fn2: i64, %d4: i64, %ob5: i64, %cb5: i64, %eqc2: i1):
    cf.cond_br %eqc2, ^fhit(%fcur, %fn2, %d4, %ob5, %cb5 : i64, i64, i64, i64, i64), ^fwd(%fn2, %d4, %ob5, %cb5 : i64, i64, i64, i64)
  ^fhit(%fcur2: i64, %fn3: i64, %d5: i64, %ob6: i64, %cb6: i64):
    %dz = arith.cmpi eq, %d5, %z : i64
    %dm1 = arith.subi %d5, %one : i64
    cf.cond_br %dz, ^jump(%fcur2 : i64), ^fwd(%fn3, %dm1, %ob6, %cb6 : i64, i64, i64, i64)
  ^backstart(%bp0: i64, %clb: i64, %is41: i1, %is93: i1):
    %u1 = arith.select %is41, %c40, %c123 : i64
    %opb = arith.select %is93, %c91, %u1 : i64
    cf.br ^back(%bp0, %z, %opb, %clb : i64, i64, i64, i64)
  ^back(%bp: i64, %bd: i64, %opb2: i64, %clb2: i64):
    %at0 = arith.cmpi eq, %bp, %z : i64
    cf.cond_br %at0, ^done, ^bstep(%bp, %bd, %opb2, %clb2 : i64, i64, i64, i64)
  ^bstep(%bp2: i64, %bd2: i64, %opb3: i64, %clb3: i64):
    %bprev = arith.subi %bp2, %one : i64
    %bb = llvm.call @doc_byte_at(%bprev) : (i64) -> i64
    %eqcl = arith.cmpi eq, %bb, %clb3 : i64
    %eqop = arith.cmpi eq, %bb, %opb3 : i64
    cf.cond_br %eqcl, ^binc(%bprev, %bd2, %opb3, %clb3 : i64, i64, i64, i64), ^bchk(%bprev, %bd2, %opb3, %clb3, %eqop : i64, i64, i64, i64, i1)
  ^binc(%bn1: i64, %bd3: i64, %opb4: i64, %clb4: i64):
    %nbd = arith.addi %bd3, %one : i64
    cf.br ^back(%bn1, %nbd, %opb4, %clb4 : i64, i64, i64, i64)
  ^bchk(%bcur: i64, %bd4: i64, %opb5: i64, %clb5: i64, %eqop2: i1):
    cf.cond_br %eqop2, ^bhit(%bcur, %bd4, %opb5, %clb5 : i64, i64, i64, i64), ^back(%bcur, %bd4, %opb5, %clb5 : i64, i64, i64, i64)
  ^bhit(%bcur2: i64, %bd5: i64, %opb6: i64, %clb6: i64):
    %bdz = arith.cmpi eq, %bd5, %z : i64
    %bdm1 = arith.subi %bd5, %one : i64
    cf.cond_br %bdz, ^jump(%bcur2 : i64), ^back(%bcur2, %bdm1, %opb6, %clb6 : i64, i64, i64, i64)
  ^jump(%dest: i64):
    llvm.store %dest, %curp : i64, !llvm.ptr
    llvm.call @vertical_goal_reset() : () -> ()
    llvm.call @jump_record_if_moved(%cur) : (i64) -> ()
    cf.br ^done
  ^done:
    llvm.return %z : i64
  }

  // { (-1) / } (+1): paragraph backward / forward
  llvm.func @paragraph_move(%dir: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %ln = llvm.call @current_line(%cur) : (i64) -> i64
    %cnt = llvm.call @line_count_now() : () -> i64
    %last = arith.subi %cnt, %one : i64
    %fwd = arith.cmpi sgt, %dir, %z : i64
    cf.cond_br %fwd, ^f_entry(%ln : i64), ^b_skipblank(%ln : i64)
  ^f_entry(%fe: i64):
    %feb = llvm.call @line_is_blank(%fe) : (i64) -> i64
    %feisb = arith.cmpi ne, %feb, %z : i64
    cf.cond_br %feisb, ^f_skipblank(%fe : i64), ^f_findblank(%fe : i64)
  ^f_skipblank(%fl: i64):
    %n1 = arith.addi %fl, %one : i64
    %atend = arith.cmpi uge, %n1, %cnt : i64
    cf.cond_br %atend, ^goto_end, ^f_chk1(%n1 : i64)
  ^f_chk1(%fl2: i64):
    %bl = llvm.call @line_is_blank(%fl2) : (i64) -> i64
    %isb = arith.cmpi ne, %bl, %z : i64
    cf.cond_br %isb, ^f_skipblank(%fl2 : i64), ^f_findblank(%fl2 : i64)
  ^f_findblank(%fl3: i64):
    %n2 = arith.addi %fl3, %one : i64
    %atend2 = arith.cmpi uge, %n2, %cnt : i64
    cf.cond_br %atend2, ^goto_end, ^f_chk2(%n2 : i64)
  ^f_chk2(%fl4: i64):
    %bl2 = llvm.call @line_is_blank(%fl4) : (i64) -> i64
    %isb2 = arith.cmpi ne, %bl2, %z : i64
    cf.cond_br %isb2, ^goto_line(%fl4 : i64), ^f_findblank(%fl4 : i64)
  ^goto_end:
    %el = llvm.call @line_start(%last) : (i64) -> i64
    llvm.store %el, %curp : i64, !llvm.ptr
    llvm.call @vertical_goal_reset() : () -> ()
    llvm.call @jump_record_if_moved(%cur) : (i64) -> ()
    llvm.return %z : i64
  ^b_skipblank(%bln: i64):
    %atz = arith.cmpi eq, %bln, %z : i64
    cf.cond_br %atz, ^goto_line(%z : i64), ^b_chk1(%bln : i64)
  ^b_chk1(%bln2: i64):
    %p1 = arith.subi %bln2, %one : i64
    %bl3 = llvm.call @line_is_blank(%p1) : (i64) -> i64
    %isb3 = arith.cmpi ne, %bl3, %z : i64
    cf.cond_br %isb3, ^b_skipblank(%p1 : i64), ^b_findblank(%p1 : i64)
  ^b_findblank(%bln3: i64):
    %atz2 = arith.cmpi eq, %bln3, %z : i64
    cf.cond_br %atz2, ^goto_line(%z : i64), ^b_chk2(%bln3 : i64)
  ^b_chk2(%bln4: i64):
    %p2 = arith.subi %bln4, %one : i64
    %bl4 = llvm.call @line_is_blank(%p2) : (i64) -> i64
    %isb4 = arith.cmpi ne, %bl4, %z : i64
    cf.cond_br %isb4, ^goto_line(%p2 : i64), ^b_findblank(%p2 : i64)
  ^goto_line(%tln: i64):
    %off = llvm.call @line_start(%tln) : (i64) -> i64
    llvm.store %off, %curp : i64, !llvm.ptr
    llvm.call @vertical_goal_reset() : () -> ()
    llvm.call @jump_record_if_moved(%cur) : (i64) -> ()
    llvm.return %z : i64
  }

  // ( (-1) / ) (+1): sentence backward / forward
  llvm.func @sentence_move(%dir: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dl = llvm.load %dlp : !llvm.ptr -> i64
    %text = llvm.call @pt_borrow_text() : () -> i64
    %fwd = arith.cmpi sgt, %dir, %z : i64
    cf.cond_br %fwd, ^forward_start(%cur : i64), ^back(%cur : i64)
  ^forward_start(%start: i64):
    // A cursor on a closing quote or bracket may still be in the sentence
    // just before that punctuation. Include its terminating mark in the scan.
    %after_start = arith.cmpi ugt, %start, %z : i64
    %before_end = arith.cmpi ult, %start, %dl : i64
    %can_retreat = arith.andi %after_start, %before_end : i1
    cf.cond_br %can_retreat, ^maybe_closer, ^forward(%start : i64)
  ^maybe_closer:
    %initial = llvm.call @load_byte(%text, %start) : (i64,i64) -> i64
    %closer = llvm.call @sentence_closer(%initial) : (i64) -> i1
    %before = arith.subi %start, %one : i64
    cf.cond_br %closer, ^forward_start(%before : i64), ^forward(%start : i64)
  ^forward(%pos: i64):
    %eof = arith.cmpi uge, %pos, %dl : i64
    cf.cond_br %eof, ^set(%dl : i64), ^forward_test
  ^forward_test:
    %byte = llvm.call @load_byte(%text, %pos) : (i64,i64) -> i64
    %end = llvm.call @sentence_break(%text, %pos, %dl, %byte) : (i64,i64,i64,i64) -> i64
    %has_break = arith.cmpi ne, %end, %pos : i64
    %next = arith.addi %pos, %one : i64
    cf.cond_br %has_break, ^forward_space(%end : i64), ^forward(%next : i64)
  ^forward_space(%after: i64):
    %past = arith.cmpi uge, %after, %dl : i64
    cf.cond_br %past, ^set(%dl : i64), ^forward_byte
  ^forward_byte:
    %ch = llvm.call @load_byte(%text, %after) : (i64,i64) -> i64
    %ws = llvm.call @is_ws_byte(%ch) : (i64) -> i64
    %blank = arith.cmpi ne, %ws, %z : i64
    %following = arith.addi %after, %one : i64
    cf.cond_br %blank, ^forward_space(%following : i64), ^set(%after : i64)
  ^back(%edge: i64):
    %at_start = arith.cmpi eq, %edge, %z : i64
    cf.cond_br %at_start, ^set(%z : i64), ^back_test
  ^back_test:
    %prev = arith.subi %edge, %one : i64
    %prior_byte = llvm.call @load_byte(%text, %prev) : (i64,i64) -> i64
    %prior_end = llvm.call @sentence_break(%text, %prev, %dl, %prior_byte) : (i64,i64,i64,i64) -> i64
    %has_prior = arith.cmpi ne, %prior_end, %prev : i64
    cf.cond_br %has_prior, ^back_space(%prior_end : i64), ^back(%prev : i64)
  ^back_space(%candidate: i64):
    // At the start of a sentence, skip its boundary and seek the previous one.
    %not_before = arith.cmpi uge, %candidate, %cur : i64
    cf.cond_br %not_before, ^back(%prev : i64), ^back_byte
  ^back_byte:
    %prior = llvm.call @load_byte(%text, %candidate) : (i64,i64) -> i64
    %prior_ws = llvm.call @is_ws_byte(%prior) : (i64) -> i64
    %prior_blank = arith.cmpi ne, %prior_ws, %z : i64
    %next_prior = arith.addi %candidate, %one : i64
    cf.cond_br %prior_blank, ^back_space(%next_prior : i64), ^set(%candidate : i64)
  ^set(%dest: i64):
    %over = arith.cmpi uge, %dest, %dl : i64
    cf.cond_br %over, ^last, ^place(%dest : i64)
  ^last:
    %count = llvm.call @real_line_count() : () -> i64
    %last_row = arith.subi %count, %one : i64
    %row_start = llvm.call @line_start(%last_row) : (i64) -> i64
    %row_end = llvm.call @line_end_offset(%last_row) : (i64) -> i64
    %last_char = llvm.call @utf8_prev_at(%row_end, %row_start) : (i64,i64) -> i64
    cf.br ^place(%last_char : i64)
  ^place(%final: i64):
    llvm.store %final, %curp : i64, !llvm.ptr
    llvm.call @vertical_goal_reset() : () -> ()
    llvm.call @jump_record_if_moved(%cur) : (i64) -> ()
    llvm.return %z : i64
  }

