// Blockwise Visual edits use inclusive display columns, then round out to byte
// boundaries so neither a tab nor a Unicode glyph can be split.
  llvm.func @enter_visual_block() -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %entered = llvm.call @enter_visual() : () -> i64
    %bp = llvm.mlir.addressof @g_visual_block : !llvm.ptr
    llvm.store %one, %bp : i64, !llvm.ptr
    llvm.call @block_init_corners() : () -> ()
    llvm.return %entered : i64
  }

  llvm.func internal @block_init_corners() {
    %one = llvm.mlir.constant(1 : i64) : i64
    %ap = llvm.mlir.addressof @g_visual_anchor : !llvm.ptr
    %a = llvm.load %ap : !llvm.ptr -> i64
    %row = llvm.call @current_line(%a) : (i64) -> i64
    %col = llvm.call @column_at_offset(%a, %row) : (i64,i64) -> i64
    %cell = llvm.call @block_cell_columns(%a, %row, %col) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %min_right = arith.addi %col, %one : i64
    %left = llvm.extractvalue %cell[0] : !llvm.struct<(i64,i64)>
    %right = llvm.extractvalue %cell[1] : !llvm.struct<(i64,i64)>
    %empty = arith.cmpi eq, %left, %right : i64
    %end = arith.select %empty, %min_right, %right : i64
    %anchor = llvm.insertvalue %end, %cell[1] : !llvm.struct<(i64,i64)>
    %anchor_slot = llvm.mlir.addressof @g_block_anchor_cell : !llvm.ptr
    llvm.store %anchor, %anchor_slot : !llvm.struct<(i64,i64)>, !llvm.ptr
    %override_slot = llvm.mlir.addressof @g_block_cursor_override : !llvm.ptr
    %none = llvm.mlir.zero : !llvm.struct<(i64,i64,i64)>
    llvm.store %none, %override_slot : !llvm.struct<(i64,i64,i64)>, !llvm.ptr
    llvm.return
  }

  // Return the display cell containing the scalar, or an empty interval at
  // EOL. A combining suffix belongs to the cell on its left.
  llvm.func internal @block_cell_columns(%pos: i64, %row: i64, %col: i64) -> !llvm.struct<(i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %down = arith.constant false
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %inside = arith.cmpi ult, %pos, %len : i64
    cf.cond_br %inside, ^decode, ^out(%col, %col : i64,i64)
  ^decode:
    %base = llvm.call @pt_borrow_text() : () -> i64
    %ptr = arith.addi %base, %pos : i64
    %available = arith.subi %len, %pos : i64
    %scalar = llvm.call @utf8_decode(%ptr, %available) : (i64,i64) -> !llvm.struct<(i64,i64)>
    %cp = llvm.extractvalue %scalar[0] : !llvm.struct<(i64,i64)>
    %eol = arith.cmpi eq, %cp, %lf : i64
    cf.cond_br %eol, ^out(%col, %col : i64,i64), ^measure
  ^measure:
    %ts = llvm.call @get_tabstop() : () -> i64
    %width = llvm.call @text_scalar_width(%cp, %col, %ts) : (i64,i64,i64) -> i64
    %mark = arith.cmpi eq, %width, %zero : i64
    %has_base = arith.cmpi ne, %col, %zero : i64
    %attached = arith.andi %mark, %has_base : i1
    %right = arith.addi %col, %width : i64
    cf.cond_br %attached, ^base_cell, ^out(%col, %right : i64,i64)
  ^base_cell:
    %inside_base = arith.subi %col, %one : i64
    %point = llvm.call @line_point_at_column(%row, %inside_base, %down) : (i64,i64,i1) -> !llvm.struct<(i64,i64)>
    %left = llvm.extractvalue %point[1] : !llvm.struct<(i64,i64)>
    cf.br ^out(%left, %col : i64,i64)
  ^out(%from: i64, %to: i64):
    %pair = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %lo = llvm.insertvalue %from, %pair[0] : !llvm.struct<(i64,i64)>
    %result = llvm.insertvalue %to, %lo[1] : !llvm.struct<(i64,i64)>
    llvm.return %result : !llvm.struct<(i64,i64)>
  }

  llvm.func internal @block_cursor_cell(%pos: i64, %row: i64) -> !llvm.struct<(i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %op = llvm.mlir.addressof @g_block_cursor_override : !llvm.ptr
    %override = llvm.load %op : !llvm.ptr -> !llvm.struct<(i64,i64,i64)>
    %landing = llvm.extractvalue %override[0] : !llvm.struct<(i64,i64,i64)>
    %encoded = arith.addi %pos, %one : i64
    %match = arith.cmpi eq, %landing, %encoded : i64
    cf.cond_br %match, ^swapped, ^check_stale
  ^swapped:
    %from = llvm.extractvalue %override[1] : !llvm.struct<(i64,i64,i64)>
    %to = llvm.extractvalue %override[2] : !llvm.struct<(i64,i64,i64)>
    cf.br ^pair(%from, %to : i64,i64)
  ^check_stale:
    %stale = arith.cmpi ne, %landing, %zero : i64
    cf.cond_br %stale, ^forget, ^actual
  ^forget:
    %none = llvm.mlir.zero : !llvm.struct<(i64,i64,i64)>
    llvm.store %none, %op : !llvm.struct<(i64,i64,i64)>, !llvm.ptr
    cf.br ^actual
  ^actual:
    %col = llvm.call @column_at_cursor() : () -> i64
    %cell = llvm.call @block_cell_columns(%pos, %row, %col) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %left = llvm.extractvalue %cell[0] : !llvm.struct<(i64,i64)>
    %right = llvm.extractvalue %cell[1] : !llvm.struct<(i64,i64)>
    %empty = arith.cmpi eq, %left, %right : i64
    cf.cond_br %empty, ^virtual, ^out(%cell : !llvm.struct<(i64,i64)>)
  ^virtual:
    // A remembered goal from before Visual mode does not widen the initial
    // selection on an empty anchor row.
    %ap = llvm.mlir.addressof @g_visual_anchor : !llvm.ptr
    %anchor = llvm.load %ap : !llvm.ptr -> i64
    %same = arith.cmpi eq, %pos, %anchor : i64
    cf.cond_br %same, ^virtual_cell(%left : i64), ^follow_goal
  ^follow_goal:
    %goal = llvm.call @vertical_goal_get() : () -> i64
    %goal_col = arith.maxsi %left, %goal : i64
    cf.br ^virtual_cell(%goal_col : i64)
  ^virtual_cell(%start: i64):
    %end = arith.addi %start, %one : i64
    cf.br ^pair(%start, %end : i64,i64)
  ^pair(%lo: i64, %hi: i64):
    %undef = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %begin = llvm.insertvalue %lo, %undef[0] : !llvm.struct<(i64,i64)>
    %bounds = llvm.insertvalue %hi, %begin[1] : !llvm.struct<(i64,i64)>
    cf.br ^out(%bounds : !llvm.struct<(i64,i64)>)
  ^out(%result: !llvm.struct<(i64,i64)>):
    llvm.return %result : !llvm.struct<(i64,i64)>
  }

  llvm.func internal @block_bounds() -> !llvm.struct<(i64,i64,i64,i64)> {
    %ap = llvm.mlir.addressof @g_visual_anchor : !llvm.ptr
    %a = llvm.load %ap : !llvm.ptr -> i64
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %c = llvm.load %cp : !llvm.ptr -> i64
    %al = llvm.call @current_line(%a) : (i64) -> i64
    %cl = llvm.call @current_line(%c) : (i64) -> i64
    %first = arith.minui %al, %cl : i64
    %last = arith.maxui %al, %cl : i64
    %anchor_slot = llvm.mlir.addressof @g_block_anchor_cell : !llvm.ptr
    %anchor = llvm.load %anchor_slot : !llvm.ptr -> !llvm.struct<(i64,i64)>
    %cursor = llvm.call @block_cursor_cell(%c, %cl) : (i64,i64) -> !llvm.struct<(i64,i64)>
    %acol = llvm.extractvalue %anchor[0] : !llvm.struct<(i64,i64)>
    %ccol = llvm.extractvalue %cursor[0] : !llvm.struct<(i64,i64)>
    %left = arith.minui %acol, %ccol : i64
    %aend = llvm.extractvalue %anchor[1] : !llvm.struct<(i64,i64)>
    %cend = llvm.extractvalue %cursor[1] : !llvm.struct<(i64,i64)>
    %right = arith.maxui %aend, %cend : i64
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64,i64,i64)>
    %r0 = llvm.insertvalue %first, %empty[0] : !llvm.struct<(i64,i64,i64,i64)>
    %r1 = llvm.insertvalue %last, %r0[1] : !llvm.struct<(i64,i64,i64,i64)>
    %r2 = llvm.insertvalue %left, %r1[2] : !llvm.struct<(i64,i64,i64,i64)>
    %r3 = llvm.insertvalue %right, %r2[3] : !llvm.struct<(i64,i64,i64,i64)>
    llvm.return %r3 : !llvm.struct<(i64,i64,i64,i64)>
  }

  llvm.func internal @block_stage(%need: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %p = llvm.mlir.addressof @g_pt_io : !llvm.ptr
    %cap = llvm.mlir.addressof @g_pt_io_cap : !llvm.ptr
    %r = llvm.call @ensure_mapping(%p, %cap, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %bad = arith.cmpi slt, %r, %zero : i64
    cf.cond_br %bad, ^out(%r : i64), ^load
  ^load:
    %buf = llvm.load %p : !llvm.ptr -> i64
    cf.br ^out(%buf : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Preserve the logical corners when a swapped column has no exact byte
  // boundary in the other row (tabs, wide cells, or an EOL clamp).
  llvm.func internal @block_swap_corners(%horizontal: i1) {
    %one = llvm.mlir.constant(1 : i64) : i64
    %ap = llvm.mlir.addressof @g_visual_anchor : !llvm.ptr
    %a = llvm.load %ap : !llvm.ptr -> i64
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %c = llvm.load %cp : !llvm.ptr -> i64
    %anchor_slot = llvm.mlir.addressof @g_block_anchor_cell : !llvm.ptr
    %anchor = llvm.load %anchor_slot : !llvm.ptr -> !llvm.struct<(i64,i64)>
    %crow = llvm.call @current_line(%c) : (i64) -> i64
    %cursor = llvm.call @block_cursor_cell(%c, %crow) : (i64,i64) -> !llvm.struct<(i64,i64)>
    %acol = llvm.extractvalue %anchor[0] : !llvm.struct<(i64,i64)>
    cf.cond_br %horizontal, ^across, ^land(%c, %a : i64,i64)
  ^across:
    %down = arith.constant false
    %arow = llvm.call @current_line(%a) : (i64) -> i64
    %ccol = llvm.extractvalue %cursor[0] : !llvm.struct<(i64,i64)>
    %pa = llvm.call @line_offset_at_column(%arow, %ccol, %down) : (i64,i64,i1) -> i64
    %pc = llvm.call @line_offset_at_column(%crow, %acol, %down) : (i64,i64,i1) -> i64
    cf.br ^land(%pa, %pc : i64,i64)
  ^land(%new_anchor: i64, %new_cursor: i64):
    llvm.store %new_anchor, %ap : i64, !llvm.ptr
    llvm.store %cursor, %anchor_slot : !llvm.struct<(i64,i64)>, !llvm.ptr
    llvm.store %new_cursor, %cp : i64, !llvm.ptr
    %encoded = arith.addi %new_cursor, %one : i64
    %aend = llvm.extractvalue %anchor[1] : !llvm.struct<(i64,i64)>
    %op = llvm.mlir.addressof @g_block_cursor_override : !llvm.ptr
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64,i64)>
    %landing = llvm.insertvalue %encoded, %empty[0] : !llvm.struct<(i64,i64,i64)>
    %with_left = llvm.insertvalue %acol, %landing[1] : !llvm.struct<(i64,i64,i64)>
    %corner = llvm.insertvalue %aend, %with_left[2] : !llvm.struct<(i64,i64,i64)>
    llvm.store %corner, %op : !llvm.struct<(i64,i64,i64)>, !llvm.ptr
    %iv = llvm.call @col_cache_invalidate() : () -> i64
    llvm.call @vertical_goal_store(%new_cursor, %acol) : (i64,i64) -> ()
    llvm.return
  }

  llvm.func internal @block_case(%kind: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %down = arith.constant false
    %up = arith.constant true
    %bounds = llvm.call @block_bounds() : () -> !llvm.struct<(i64,i64,i64,i64)>
    %first = llvm.extractvalue %bounds[0] : !llvm.struct<(i64,i64,i64,i64)>
    %last = llvm.extractvalue %bounds[1] : !llvm.struct<(i64,i64,i64,i64)>
    %left = llvm.extractvalue %bounds[2] : !llvm.struct<(i64,i64,i64,i64)>
    %right = llvm.extractvalue %bounds[3] : !llvm.struct<(i64,i64,i64,i64)>
    %start = llvm.call @line_offset_at_column(%first, %left, %down) : (i64,i64,i1) -> i64
    %end = llvm.call @line_end_offset(%last) : (i64) -> i64
    %len = arith.subi %end, %start : i64
    %empty = arith.cmpi eq, %len, %z : i64
    cf.cond_br %empty, ^moved, ^reserve
  ^reserve:
    %staged = llvm.call @block_stage(%len) : (i64) -> i64
    %bad = arith.cmpi slt, %staged, %z : i64
    cf.cond_br %bad, ^memory, ^begin
  ^memory:
    %error = llvm.call @edit_memory_error(%staged) : (i64) -> i64
    cf.br ^out(%error : i64)
  ^begin:
    %base = llvm.call @pt_borrow_text() : () -> i64
    cf.br ^transform(%first, %start, %start, %down : i64,i64,i64,i1)
  ^advance(%line: i64, %prev: i64, %changed: i1):
    %next = arith.addi %line, %one : i64
    %done = arith.cmpi ugt, %next, %last : i64
    cf.cond_br %done, ^finish, ^locate
  ^locate:
    %point = llvm.call @line_offset_at_column(%next, %left, %down) : (i64,i64,i1) -> i64
    cf.br ^transform(%next, %prev, %point, %changed : i64,i64,i64,i1)
  ^transform(%row: i64, %copied_through: i64, %a: i64, %was_changed: i1):
    %b = llvm.call @line_offset_at_column(%row, %right, %up) : (i64,i64,i1) -> i64
    %width = arith.subi %b, %a : i64
    %no_cells = arith.cmpi eq, %width, %z : i64
    cf.cond_br %no_cells, ^advance(%row, %copied_through, %was_changed : i64,i64,i1), ^retain
  ^retain:
    %gap = arith.subi %a, %copied_through : i64
    %gap_off = arith.subi %copied_through, %start : i64
    %orig = arith.addi %base, %copied_through : i64
    %dest = arith.addi %staged, %gap_off : i64
    %kept = llvm.call @memcpy(%dest, %orig, %gap) : (i64,i64,i64) -> i64
    %src = arith.addi %base, %a : i64
    %off = arith.subi %a, %start : i64
    %dst = arith.addi %staged, %off : i64
    %mapped = llvm.call @case_copy(%src, %dst, %width, %kind) : (i64,i64,i64,i64) -> i1
    %modified = arith.ori %was_changed, %mapped : i1
    cf.br ^advance(%row, %b, %modified : i64,i64,i1)
  ^finish:
    cf.cond_br %changed, ^commit, ^moved
  ^commit:
    %staged_len = arith.subi %prev, %start : i64
    %committed = llvm.call @case_commit(%start, %staged, %staged_len) : (i64,i64,i64) -> i64
    %failed = arith.cmpi slt, %committed, %z : i64
    cf.cond_br %failed, ^out(%committed : i64), ^moved
  ^moved:
    llvm.call @block_land(%start) : (i64) -> ()
    cf.br ^out(%z : i64)
  ^out(%r: i64):
    llvm.return %r : i64
  }

  llvm.func internal @block_land(%position: i64) {
    %lf = llvm.mlir.constant(10 : i64) : i64
    %lenp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %base = llvm.call @pt_borrow_text() : () -> i64
    %cursor = llvm.call @utf8_scalar_start(%base, %len, %position) : (i64,i64,i64) -> i64
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %cursor, %cp : i64, !llvm.ptr
    %byte = llvm.call @doc_byte_at(%cursor) : (i64) -> i64
    %newline = arith.cmpi eq, %byte, %lf : i64
    %eof = arith.cmpi eq, %cursor, %len : i64
    %at_end = arith.ori %newline, %eof : i1
    cf.cond_br %at_end, ^last, ^done
  ^last:
    %moved = llvm.call @move_left_normal() : () -> i64
    cf.br ^done
  ^done:
    %invalid = llvm.call @col_cache_invalidate() : () -> i64
    llvm.call @vertical_goal_reset() : () -> ()
    llvm.return
  }

  // Splice the staged rectangle once: one suffix move, one newline-index
  // update, and one undo point, regardless of the number of selected rows.
  llvm.func internal @block_commit(%start: i64, %end: i64, %buf: i64, %len: i64, %cursor: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %preserve_rows = arith.constant true
    %cut = arith.subi %end, %start : i64
    %changed = llvm.call @pt_replace_with_undo(%start, %cut, %buf, %len, %preserve_rows) : (i64,i64,i64,i64,i1) -> i64
    %bad = arith.cmpi slt, %changed, %zero : i64
    cf.cond_br %bad, ^memory, ^publish
  ^memory:
    %reported = llvm.call @edit_memory_error(%changed) : (i64) -> i64
    cf.br ^out(%reported : i64)
  ^publish:
    llvm.call @block_land(%cursor) : (i64) -> ()
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dp : i64, !llvm.ptr
    cf.br ^out(%zero : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @block_capture_row(%src: i64, %len: i64, %used: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %yp = llvm.mlir.addressof @g_yank_tmp : !llvm.ptr
    %yc = llvm.mlir.addressof @g_yank_tmp_cap : !llvm.ptr
    %end = arith.addi %used, %len : i64
    %need = arith.addi %end, %one : i64
    %space = llvm.call @ensure_mapping(%yp, %yc, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %bad = arith.cmpi slt, %space, %zero : i64
    cf.cond_br %bad, ^out(%space : i64), ^copy
  ^copy:
    %buf = llvm.load %yp : !llvm.ptr -> i64
    %dst = arith.addi %buf, %used : i64
    %copied = llvm.call @memcpy(%dst, %src, %len) : (i64,i64,i64) -> i64
    %delim = llvm.call @store_byte(%buf, %end, %lf) : (i64,i64,i64) -> i64
    cf.br ^out(%need : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @block_capture(%remove: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %block_kind = llvm.mlir.constant(2 : i64) : i64
    %down = arith.constant false
    %up = arith.constant true
    %namep = llvm.mlir.addressof @g_reg_name : !llvm.ptr
    %name = llvm.load %namep : !llvm.ptr -> i64
    %status = llvm.call @reg_selection_status(%name) : (i64) -> i64
    %invalid = arith.cmpi slt, %status, %zero : i64
    cf.cond_br %invalid, ^leave(%status : i64), ^bounds
  ^bounds:
    %bounds = llvm.call @block_bounds() : () -> !llvm.struct<(i64,i64,i64,i64)>
    %first = llvm.extractvalue %bounds[0] : !llvm.struct<(i64,i64,i64,i64)>
    %last_selected = llvm.extractvalue %bounds[1] : !llvm.struct<(i64,i64,i64,i64)>
    %left = llvm.extractvalue %bounds[2] : !llvm.struct<(i64,i64,i64,i64)>
    %right = llvm.extractvalue %bounds[3] : !llvm.struct<(i64,i64,i64,i64)>
    %real = llvm.call @real_line_count() : () -> i64
    %sentinel = arith.cmpi uge, %first, %real : i64
    cf.cond_br %sentinel, ^leave(%zero : i64), ^selection
  ^selection:
    %last_real = arith.subi %real, %one : i64
    %last = arith.minui %last_selected, %last_real : i64
    %keep_register = arith.cmpi sgt, %status, %zero : i64
    %need_rows = arith.ori %remove, %keep_register : i1
    cf.cond_br %need_rows, ^prepare, ^yank_cursor
  ^prepare:
    %start = llvm.call @line_start(%first) : (i64) -> i64
    %end = llvm.call @line_end_offset(%last) : (i64) -> i64
    %span = arith.subi %end, %start : i64
    %base = llvm.call @pt_borrow_text() : () -> i64
    %yp = llvm.mlir.addressof @g_yank_tmp : !llvm.ptr
    cf.cond_br %remove, ^stage, ^rows(%first, %start, %zero, %zero, %zero : i64,i64,i64,i64,i64)
  ^stage:
    %buf = llvm.call @block_stage(%span) : (i64) -> i64
    %failed = arith.cmpi slt, %buf, %zero : i64
    cf.cond_br %failed, ^memory(%buf : i64), ^rows(%first, %start, %zero, %zero, %buf : i64,i64,i64,i64,i64)
  ^rows(%row: i64, %prev: i64, %used: i64, %ylen: i64, %dst: i64):
    %done = arith.cmpi ugt, %row, %last : i64
    cf.cond_br %done, ^finish, ^take
  ^take:
    %a = llvm.call @line_offset_at_column(%row, %left, %down) : (i64,i64,i1) -> i64
    %b = llvm.call @line_offset_at_column(%row, %right, %up) : (i64,i64,i1) -> i64
    cf.cond_br %keep_register, ^capture, ^yanked(%ylen : i64)
  ^capture:
    %bytes = arith.subi %b, %a : i64
    %ys = arith.addi %base, %a : i64
    %captured = llvm.call @block_capture_row(%ys, %bytes, %ylen) : (i64,i64,i64) -> i64
    %bad = arith.cmpi slt, %captured, %zero : i64
    cf.cond_br %bad, ^memory(%captured : i64), ^yanked(%captured : i64)
  ^yanked(%need: i64):
    %next = arith.addi %row, %one : i64
    cf.cond_br %remove, ^retain, ^rows(%next, %prev, %used, %need, %dst : i64,i64,i64,i64,i64)
  ^retain:
    %from = arith.addi %base, %prev : i64
    %out = arith.addi %dst, %used : i64
    %kept = arith.subi %a, %prev : i64
    %keep = llvm.call @memcpy(%out, %from, %kept) : (i64,i64,i64) -> i64
    %new_used = arith.addi %used, %kept : i64
    cf.br ^rows(%next, %b, %new_used, %need, %dst : i64,i64,i64,i64,i64)
  ^finish:
    cf.cond_br %remove, ^delete_size, ^save_register(%zero, %zero : i64,i64)
  ^delete_size:
    %tail = arith.subi %end, %prev : i64
    %new_size = arith.addi %used, %tail : i64
    %changed = arith.cmpi ne, %new_size, %span : i64
    cf.cond_br %changed, ^check_capture, ^leave(%zero : i64)
  ^check_capture:
    cf.cond_br %keep_register, ^reserve_undo, ^edit(%tail, %new_size : i64,i64)
  ^reserve_undo:
    // A shrinking rectangle keeps the document's LF count and text capacity.
    // Reserve undo before publishing its capture; then the splice cannot grow.
    %reserved = llvm.call @history_reserve() : () -> i64
    %undo_failed = arith.cmpi slt, %reserved, %zero : i64
    cf.cond_br %undo_failed, ^memory(%reserved : i64), ^save_register(%tail, %new_size : i64,i64)
  ^save_register(%saved_tail: i64, %saved_size: i64):
    %ybuf = llvm.load %yp : !llvm.ptr -> i64
    %yank = arith.xori %remove, %up : i1
    %stored = llvm.call @reg_store(%ybuf, %ylen, %block_kind, %up, %yank) : (i64,i64,i64,i1,i1) -> i64
    %saved = arith.cmpi sge, %stored, %zero : i64
    cf.cond_br %saved, ^placement, ^leave(%stored : i64)
  ^placement:
    cf.cond_br %remove, ^edit(%saved_tail, %saved_size : i64,i64), ^yank_cursor
  ^yank_cursor:
    %yank_at = llvm.call @line_offset_at_column(%first, %left, %down) : (i64,i64,i1) -> i64
    llvm.call @block_land(%yank_at) : (i64) -> ()
    cf.br ^leave(%zero : i64)
  ^edit(%tail_bytes: i64, %result_size: i64):
    %cursor = llvm.call @line_offset_at_column(%first, %left, %down) : (i64,i64,i1) -> i64
    %from_tail = arith.addi %base, %prev : i64
    %to_tail = arith.addi %dst, %used : i64
    %copied_tail = llvm.call @memcpy(%to_tail, %from_tail, %tail_bytes) : (i64,i64,i64) -> i64
    %result = llvm.call @block_commit(%start, %end, %dst, %result_size, %cursor) : (i64,i64,i64,i64,i64) -> i64
    cf.br ^leave(%result : i64)
  ^memory(%error: i64):
    %reported = llvm.call @edit_memory_error(%error) : (i64) -> i64
    cf.br ^leave(%reported : i64)
  ^leave(%result_code: i64):
    %left_visual = llvm.call @leave_visual() : () -> i64
    llvm.return %result_code : i64
  }

  llvm.func @block_insert_begin(%after: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %bounds = llvm.call @block_bounds() : () -> !llvm.struct<(i64,i64,i64,i64)>
    %first = llvm.extractvalue %bounds[0] : !llvm.struct<(i64,i64,i64,i64)>
    %last = llvm.extractvalue %bounds[1] : !llvm.struct<(i64,i64,i64,i64)>
    %left = llvm.extractvalue %bounds[2] : !llvm.struct<(i64,i64,i64,i64)>
    %right = llvm.extractvalue %bounds[3] : !llvm.struct<(i64,i64,i64,i64)>
    %append = arith.cmpi ne, %after, %zero : i64
    %column = arith.select %append, %right, %left : i64
    %fp = llvm.mlir.addressof @g_block_first_line : !llvm.ptr
    %lp = llvm.mlir.addressof @g_block_last_line : !llvm.ptr
    %cp = llvm.mlir.addressof @g_block_insert_column : !llvm.ptr
    %ins = llvm.mlir.addressof @g_block_insert : !llvm.ptr
    %ap = llvm.mlir.addressof @g_block_insert_after : !llvm.ptr
    llvm.store %first, %fp : i64, !llvm.ptr
    llvm.store %last, %lp : i64, !llvm.ptr
    llvm.store %column, %cp : i64, !llvm.ptr
    llvm.store %one, %ins : i64, !llvm.ptr
    llvm.store %after, %ap : i64, !llvm.ptr
    %entered = llvm.call @enter_command() : () -> i64
    llvm.return %entered : i64
  }

  llvm.func @block_insert_apply() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %literal = arith.constant false
    %bp = llvm.mlir.addressof @g_cmd : !llvm.ptr
    %lp = llvm.mlir.addressof @g_cmd_len : !llvm.ptr
    %src = llvm.load %bp : !llvm.ptr -> i64
    %len = llvm.load %lp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %len, %zero : i64
    cf.cond_br %empty, ^leave(%zero : i64), ^single_line
  ^single_line:
    %newlines = llvm.call @count_lf(%src, %len) : (i64,i64) -> i64
    %multiline = arith.cmpi ne, %newlines, %zero : i64
    cf.cond_br %multiline, ^invalid_text, ^range
  ^invalid_text:
    %msg = llvm.mlir.addressof @m_block_single_line : !llvm.ptr
    %size = llvm.mlir.constant(35 : i64) : i64
    %status_line = llvm.call @set_status_global(%msg, %size) : (!llvm.ptr,i64) -> i64
    cf.br ^leave(%zero : i64)
  ^range:
    %fp = llvm.mlir.addressof @g_block_first_line : !llvm.ptr
    %ep = llvm.mlir.addressof @g_block_last_line : !llvm.ptr
    %cp = llvm.mlir.addressof @g_block_insert_column : !llvm.ptr
    %ap = llvm.mlir.addressof @g_block_insert_after : !llvm.ptr
    %first = llvm.load %fp : !llvm.ptr -> i64
    %last = llvm.load %ep : !llvm.ptr -> i64
    %col = llvm.load %cp : !llvm.ptr -> i64
    %after = llvm.load %ap : !llvm.ptr -> i64
    %pad = arith.cmpi ne, %after, %zero : i64
    %result = llvm.call @block_insert_rows(%first, %last, %col, %src, %len, %one, %literal, %pad, %pad, %col, %last, %literal) : (i64,i64,i64,i64,i64,i64,i1,i1,i1,i64,i64,i1) -> i64
    cf.br ^leave(%result : i64)
  ^leave(%status: i64):
    %ins = llvm.mlir.addressof @g_block_insert : !llvm.ptr
    llvm.store %zero, %ins : i64, !llvm.ptr
    %left = llvm.call @leave_visual() : () -> i64
    llvm.return %status : i64
  }

  llvm.func internal @block_put(%src: i64, %len: i64, %reps: i64, %before: i1) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %yes = arith.constant true
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %cp : !llvm.ptr -> i64
    %first = llvm.call @current_line(%cur) : (i64) -> i64
    %col = llvm.call @column_at_cursor() : () -> i64
    %cell = llvm.call @block_cell_columns(%cur, %first, %col) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %left = llvm.extractvalue %cell[0] : !llvm.struct<(i64,i64)>
    %right = llvm.extractvalue %cell[1] : !llvm.struct<(i64,i64)>
    %dest = arith.select %before, %left, %right : i64
    %rows = llvm.call @count_lf(%src, %len) : (i64,i64) -> i64
    %extra = arith.subi %rows, %one : i64
    %last = arith.addi %first, %extra : i64
    %up = arith.xori %before, %yes : i1
    %no_capture = arith.constant false
    %result = llvm.call @block_insert_rows(%first, %last, %dest, %src, %len, %reps, %yes, %yes, %up, %dest, %last, %no_capture) : (i64,i64,i64,i64,i64,i64,i1,i1,i1,i64,i64,i1) -> i64
    llvm.return %result : i64
  }

  llvm.func internal @block_visual_put(%src: i64, %len: i64, %reps: i64, %kind: i64, %capture: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %down = arith.constant false
    %pad = arith.constant true
    %bounds = llvm.call @block_bounds() : () -> !llvm.struct<(i64,i64,i64,i64)>
    %first = llvm.extractvalue %bounds[0] : !llvm.struct<(i64,i64,i64,i64)>
    %last_selected = llvm.extractvalue %bounds[1] : !llvm.struct<(i64,i64,i64,i64)>
    %left = llvm.extractvalue %bounds[2] : !llvm.struct<(i64,i64,i64,i64)>
    %right = llvm.extractvalue %bounds[3] : !llvm.struct<(i64,i64,i64,i64)>
    %real = llvm.call @real_line_count() : () -> i64
    %sentinel = arith.cmpi uge, %first, %real : i64
    cf.cond_br %sentinel, ^skip, ^selection
  ^skip:
    llvm.return %z : i64
  ^selection:
    // Only source rows can extend the replacement beyond the real rows.
    %last_real = arith.subi %real, %one : i64
    %last = arith.minui %last_selected, %last_real : i64
    %breaks = llvm.call @count_lf(%src, %len) : (i64,i64) -> i64
    %block = arith.cmpi eq, %kind, %two : i64
    %multi = arith.cmpi ne, %breaks, %z : i64
    %stream = arith.ori %block, %multi : i1
    %extra_block = arith.subi %breaks, %one : i64
    %extra = arith.select %block, %extra_block, %breaks : i64
    %end_source = arith.addi %first, %extra : i64
    %bottom = arith.maxui %last, %end_source : i64
    %result = llvm.call @block_insert_rows(%first, %bottom, %left, %src, %len, %reps, %stream, %pad, %down, %right, %last, %capture) : (i64,i64,i64,i64,i64,i64,i1,i1,i1,i64,i64,i1) -> i64
    llvm.return %result : i64
  }

  // A register supplies one LF-terminated source fragment per row; I/A
  // repeats the same text fragment on every selected row instead.
  llvm.func internal @block_insert_rows(%first: i64, %last: i64, %col: i64, %src: i64, %len: i64, %reps: i64, %stream: i1, %pad: i1, %up: i1, %right: i64, %cut_last: i64, %capture: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %unset = llvm.mlir.constant(-1 : i64) : i64
    %nl = llvm.mlir.constant(10 : i64) : i64
    %space = llvm.mlir.constant(32 : i64) : i64
    %max = llvm.mlir.constant(4611686018427387904 : i64) : i64
    %max_copy = arith.divui %max, %reps : i64
    %count = llvm.call @line_count_now() : () -> i64
    %last_doc = arith.subi %count, %one : i64
    %bounded = arith.minui %last, %last_doc : i64
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %lp : !llvm.ptr -> i64
    %start = llvm.call @line_start(%first) : (i64) -> i64
    %end = llvm.call @line_end_offset(%bounded) : (i64) -> i64
    %base = llvm.call @pt_borrow_text() : () -> i64
    %replace = arith.cmpi ugt, %right, %col : i64
    cf.br ^rows(%first, %start, %zero, %zero, %unset, %zero, %zero : i64,i64,i64,i64,i64,i64,i64)
  ^rows(%row: i64, %prev: i64, %used: i64, %read: i64, %cursor: i64, %dst: i64, %ylen: i64):
    %finished = arith.cmpi ugt, %row, %last : i64
    cf.cond_br %finished, ^finish, ^locate
  ^locate:
    %more_lines = arith.cmpi uge, %row, %count : i64
    %yes = arith.constant true
    %selected_row = arith.cmpi ule, %row, %cut_last : i64
    %cut_row = arith.andi %replace, %selected_row : i1
    cf.cond_br %more_lines, ^coordinate(%doclen, %zero, %one, %yes, %doclen : i64,i64,i64,i1,i64), ^existing
  ^existing:
    %point = llvm.call @line_point_at_column(%row, %col, %up) : (i64,i64,i1) -> !llvm.struct<(i64,i64)>
    %at = llvm.extractvalue %point[0] : !llvm.struct<(i64,i64)>
    %cells = llvm.extractvalue %point[1] : !llvm.struct<(i64,i64)>
    %line_end = llvm.call @line_end_offset(%row) : (i64) -> i64
    %at_eol = arith.cmpi eq, %at, %line_end : i64
    cf.cond_br %cut_row, ^find_cut, ^coordinate(%at, %cells, %zero, %at_eol, %at : i64,i64,i64,i1,i64)
  ^find_cut:
    %cut_end = llvm.call @line_offset_at_column(%row, %right, %yes) : (i64,i64,i1) -> i64
    cf.br ^coordinate(%at, %cells, %zero, %at_eol, %cut_end : i64,i64,i64,i1,i64)
  ^coordinate(%at_byte: i64, %at_col: i64, %line_gap: i64, %is_eol: i1, %after_cut: i64):
    %next_row = arith.addi %row, %one : i64
    %before_col = arith.cmpi ult, %at_col, %col : i64
    %short = arith.andi %is_eol, %before_col : i1
    %behind = arith.subi %col, %at_col : i64
    %padding = arith.select %short, %behind, %zero : i64
    // If short, I skips the row; A and register put pad it.
    %not_short = arith.xori %short, %yes : i1
    %can_insert = arith.ori %not_short, %pad : i1
    cf.cond_br %can_insert, ^capture_check, ^rows(%next_row, %prev, %used, %read, %cursor, %dst, %ylen : i64,i64,i64,i64,i64,i64,i64)
  ^capture_check:
    %removed_bytes = arith.subi %after_cut, %at_byte : i64
    %captured = arith.cmpi ne, %ylen, %zero : i64
    %displaced = arith.cmpi ne, %removed_bytes, %zero : i64
    %want_row = arith.ori %captured, %displaced : i1
    %capture_selected = arith.andi %capture, %cut_row : i1
    %save_row = arith.andi %want_row, %capture_selected : i1
    cf.cond_br %save_row, ^capture_row, ^payload(%ylen : i64)
  ^capture_row:
    // Start only when there are displaced bytes. Keep preceding empty rows
    // as delimiters if a later row does contribute text.
    %preceding = arith.subi %row, %first : i64
    %capture_start = arith.select %captured, %ylen, %preceding : i64
    %old = arith.addi %base, %at_byte : i64
    %saved = llvm.call @block_capture_row(%old, %removed_bytes, %capture_start) : (i64,i64,i64) -> i64
    %save_failed = arith.cmpi slt, %saved, %zero : i64
    cf.cond_br %save_failed, ^memory(%saved : i64), ^capture_prefix
  ^capture_prefix:
    %has_prefix = arith.cmpi ne, %capture_start, %ylen : i64
    cf.cond_br %has_prefix, ^fill_prefix, ^payload(%saved : i64)
  ^fill_prefix:
    %yp = llvm.mlir.addressof @g_yank_tmp : !llvm.ptr
    %ybuf = llvm.load %yp : !llvm.ptr -> i64
    %filled_prefix = llvm.call @memset(%ybuf, %nl, %capture_start) : (i64,i64,i64) -> i64
    cf.br ^payload(%saved : i64)
  ^payload(%next_ylen: i64):
    cf.cond_br %stream, ^fragment, ^measure(%len, %read : i64,i64)
  ^fragment:
    %safe_read = arith.minui %read, %len : i64
    %fragment_end = llvm.call @line_end_at(%src, %len, %safe_read) : (i64,i64,i64) -> i64
    %size = arith.subi %fragment_end, %safe_read : i64
    %next_source = arith.addi %fragment_end, %one : i64
    cf.br ^measure(%size, %next_source : i64,i64)
  ^measure(%bytes: i64, %next_read: i64):
    %too_big = arith.cmpi ugt, %bytes, %max_copy : i64
    cf.cond_br %too_big, ^overflow, ^reserve
  ^reserve:
    %copied = arith.muli %bytes, %reps : i64
    %unchanged = arith.subi %at_byte, %prev : i64
    %empty_fragment = arith.cmpi eq, %bytes, %zero : i64
    %without_padding = arith.andi %replace, %empty_fragment : i1
    %spaces = arith.select %without_padding, %zero, %padding : i64
    %gap = arith.addi %line_gap, %spaces : i64
    %prev_end = arith.addi %used, %unchanged : i64
    %text_at = arith.addi %prev_end, %gap : i64
    // A blank register fragment can leave the first row unchanged without
    // moving the landing point to a later row.
    %was_first = arith.cmpi eq, %cursor, %unset : i64
    %new_pos = arith.addi %start, %text_at : i64
    %new_cursor = arith.select %was_first, %new_pos, %cursor : i64
    %added_bytes = arith.ori %copied, %gap : i64
    %row_edit = arith.ori %removed_bytes, %added_bytes : i64
    %no_edit = arith.cmpi eq, %row_edit, %zero : i64
    cf.cond_br %no_edit, ^rows(%next_row, %prev, %used, %next_read, %new_cursor, %dst, %next_ylen : i64,i64,i64,i64,i64,i64,i64), ^stage_edit
  ^stage_edit:
    %new_used = arith.addi %text_at, %copied : i64
    %remaining = arith.subi %end, %after_cut : i64
    %need = arith.addi %new_used, %remaining : i64
    %oversized = arith.cmpi ugt, %need, %max : i64
    cf.cond_br %oversized, ^overflow, ^grow
  ^grow:
    %buf = llvm.call @block_stage(%need) : (i64) -> i64
    %bad = arith.cmpi slt, %buf, %zero : i64
    cf.cond_br %bad, ^memory(%buf : i64), ^copy
  ^copy:
    %orig = arith.addi %base, %prev : i64
    %out = arith.addi %buf, %used : i64
    %keep = llvm.call @memcpy(%out, %orig, %unchanged) : (i64,i64,i64) -> i64
    %adding_line = arith.cmpi ne, %line_gap, %zero : i64
    cf.cond_br %adding_line, ^line_break, ^pad_row
  ^line_break:
    %sep = llvm.call @store_byte(%buf, %prev_end, %nl) : (i64,i64,i64) -> i64
    cf.br ^pad_row
  ^pad_row:
    %pad_at = arith.addi %prev_end, %line_gap : i64
    %pad_dst = arith.addi %buf, %pad_at : i64
    %filled = llvm.call @memset(%pad_dst, %space, %spaces) : (i64,i64,i64) -> i64
    %text_empty = arith.cmpi eq, %bytes, %zero : i64
    cf.cond_br %text_empty, ^inserted, ^repeat
  ^repeat:
    %source = arith.addi %src, %read : i64
    %target = arith.addi %buf, %text_at : i64
    %written = llvm.call @memcpy(%target, %source, %bytes) : (i64,i64,i64) -> i64
    llvm.call @copy_repeat(%target, %bytes, %copied) : (i64,i64,i64) -> ()
    cf.br ^inserted
  ^inserted:
    cf.br ^rows(%next_row, %after_cut, %new_used, %next_read, %new_cursor, %buf, %next_ylen : i64,i64,i64,i64,i64,i64,i64)
  ^finish:
    %tail = arith.subi %end, %prev : i64
    %total = arith.addi %used, %tail : i64
    %consumed_span = arith.subi %prev, %start : i64
    %edit_span = arith.ori %consumed_span, %used : i64
    %edit = arith.cmpi ne, %edit_span, %zero : i64
    cf.cond_br %edit, ^commit, ^out(%zero : i64)
  ^commit:
    %tail_src = arith.addi %base, %prev : i64
    %tail_dst = arith.addi %dst, %used : i64
    %copy_tail = llvm.call @memcpy(%tail_dst, %tail_src, %tail) : (i64,i64,i64) -> i64
    %at_eof = arith.cmpi eq, %end, %doclen : i64
    cf.cond_br %at_eof, ^tail_check, ^splice(%dst, %total : i64,i64)
  ^tail_check:
    // A final blank row needs an LF of its own, not just the preceding
    // row's separator. The only exception is a sole empty document.
    %has_bytes = arith.cmpi ne, %total, %zero : i64
    cf.cond_br %has_bytes, ^tail_byte, ^empty_tail
  ^empty_tail:
    %sole_row = arith.cmpi eq, %start, %zero : i64
    cf.cond_br %sole_row, ^splice(%dst, %total : i64,i64), ^reserve_tail
  ^tail_byte:
    %last_byte = arith.subi %total, %one : i64
    %byte = llvm.call @load_byte(%dst, %last_byte) : (i64,i64) -> i64
    %blank = arith.cmpi eq, %byte, %nl : i64
    cf.cond_br %blank, ^reserve_tail, ^splice(%dst, %total : i64,i64)
  ^reserve_tail:
    %with_lf = arith.addi %total, %one : i64
    %extended = llvm.call @block_stage(%with_lf) : (i64) -> i64
    %extend_failed = arith.cmpi slt, %extended, %zero : i64
    cf.cond_br %extend_failed, ^memory(%extended : i64), ^write_tail
  ^write_tail:
    %written_tail = llvm.call @store_byte(%extended, %total, %nl) : (i64,i64,i64) -> i64
    cf.br ^splice(%extended, %with_lf : i64,i64)
  ^splice(%staged: i64, %new_size: i64):
    %result = llvm.call @block_commit(%start, %end, %staged, %new_size, %cursor) : (i64,i64,i64,i64,i64) -> i64
    cf.br ^publish(%result : i64)
  ^publish(%status_out: i64):
    %ok = arith.cmpi sge, %status_out, %zero : i64
    %have_capture = arith.cmpi ne, %ylen, %zero : i64
    %save_capture = arith.andi %ok, %have_capture : i1
    cf.cond_br %save_capture, ^save_register, ^out(%status_out : i64)
  ^save_register:
    %kind = llvm.mlir.constant(2 : i64) : i64
    llvm.call @reg_publish_capture(%ylen, %kind) : (i64,i64) -> ()
    cf.br ^out(%status_out : i64)
  ^overflow:
    %too_large = llvm.mlir.constant(-75 : i64) : i64
    cf.br ^memory(%too_large : i64)
  ^memory(%error: i64):
    %reported = llvm.call @edit_memory_error(%error) : (i64) -> i64
    cf.br ^out(%reported : i64)
  ^out(%status: i64):
    llvm.return %status : i64
  }

  llvm.mlir.global internal @g_block_anchor_cell() : !llvm.struct<(i64,i64)> {
    %empty = llvm.mlir.zero : !llvm.struct<(i64,i64)>
    llvm.return %empty : !llvm.struct<(i64,i64)>
  }

  llvm.mlir.global internal @g_block_cursor_override() : !llvm.struct<(i64,i64,i64)> {
    %empty = llvm.mlir.zero : !llvm.struct<(i64,i64,i64)>
    llvm.return %empty : !llvm.struct<(i64,i64,i64)>
  }

  llvm.mlir.global internal @g_block_insert_column(0 : i64) : i64
  llvm.mlir.global internal constant @m_block_single_line("Block insert requires a single line") : !llvm.array<35 x i8>
