// ---------------------------------------------------------------------------
// Cursor columns, viewport and rendering
// ---------------------------------------------------------------------------
  // A byte edit can join a formerly malformed lead and continuation bytes.
  // Repair the caret before another key sees what is now a single scalar.
  llvm.func internal @cursor_repair_edit_boundary() {
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cursor = llvm.load %cp : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %in_text = arith.cmpi ult, %cursor, %len : i64
    cf.cond_br %in_text, ^check, ^out
  ^check:
    %text = llvm.call @pt_borrow_text() : () -> i64
    %start = llvm.call @utf8_scalar_start(%text, %len, %cursor) : (i64,i64,i64) -> i64
    %inside = arith.cmpi ult, %start, %cursor : i64
    cf.cond_br %inside, ^mode, ^out
  ^mode:
    %between = llvm.call @cursor_inserting() : () -> i1
    cf.cond_br %between, ^after, ^set(%start : i64)
  ^after:
    %width = llvm.call @utf8_len_at(%start) : (i64) -> i64
    %end = arith.addi %start, %width : i64
    cf.br ^set(%end : i64)
  ^set(%pos: i64):
    llvm.store %pos, %cp : i64, !llvm.ptr
    %invalidated = llvm.call @col_cache_invalidate() : () -> i64
    llvm.call @vertical_goal_reset() : () -> ()
    cf.br ^out
  ^out:
    llvm.return
  }

  llvm.func @column_at_cursor() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cursor = llvm.load %curp : !llvm.ptr -> i64
    %vp = llvm.mlir.addressof @g_col_cache_valid : !llvm.ptr
    %valid = llvm.load %vp : !llvm.ptr -> i64
    %warm = arith.cmpi ne, %valid, %c0 : i64
    cf.cond_br %warm, ^checkcursor, ^cold(%cursor : i64)
  ^checkcursor:
    %ccp = llvm.mlir.addressof @g_col_cache_cursor : !llvm.ptr
    %cached = llvm.load %ccp : !llvm.ptr -> i64
    %samecursor = arith.cmpi eq, %cached, %cursor : i64
    cf.cond_br %samecursor, ^hit, ^cold(%cursor : i64)
  ^hit:
    %cachedcolp = llvm.mlir.addressof @g_col_cache_col : !llvm.ptr
    %cachedcol = llvm.load %cachedcolp : !llvm.ptr -> i64
    llvm.return %cachedcol : i64
  ^cold(%curx: i64):
    %line = llvm.call @current_line(%curx) : (i64) -> i64
    %col = llvm.call @column_at_offset(%curx, %line) : (i64, i64) -> i64
    %stored = llvm.call @col_cache_store(%curx, %line, %col) : (i64,i64,i64) -> i64
    llvm.return %col : i64
  }

  llvm.func internal @column_at_offset(%offset: i64, %line: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %start = llvm.call @line_start(%line) : (i64) -> i64
    %col = llvm.call @column_scan_from(%start, %c0, %offset) : (i64,i64,i64) -> i64
    llvm.return %col : i64
  }

  llvm.func internal @column_scan_from(%start: i64, %start_col: i64, %offset: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %stop = llvm.call @get_tabstop() : () -> i64
    %base = llvm.call @pt_borrow_text() : () -> i64
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %scan_end = arith.minui %offset, %len : i64
    cf.br ^scan(%start, %start_col : i64, i64)
  ^scan(%pos: i64, %col: i64):
    %done = arith.cmpi uge, %pos, %scan_end : i64
    cf.cond_br %done, ^out(%col : i64), ^ascii
  ^ascii:
    %n = llvm.call @doc_ascii_run(%pos, %scan_end) : (i64,i64) -> i64
    %nonzero = arith.cmpi ne, %n, %c0 : i64
    cf.cond_br %nonzero, ^advance(%n, %n : i64, i64), ^scalar
  ^scalar:
    %ptr = arith.addi %base, %pos : i64
    %available = arith.subi %len, %pos : i64
    %decoded = llvm.call @utf8_decode(%ptr, %available) : (i64, i64) -> !llvm.struct<(i64,i64)>
    %cp = llvm.extractvalue %decoded[0] : !llvm.struct<(i64,i64)>
    %bytes = llvm.extractvalue %decoded[1] : !llvm.struct<(i64,i64)>
    %remaining = arith.subi %scan_end, %pos : i64
    %covers_cursor = arith.cmpi ugt, %bytes, %remaining : i64
    cf.cond_br %covers_cursor, ^out(%col : i64), ^measure
  ^measure:
    %w = llvm.call @text_scalar_width(%cp, %col, %stop) : (i64, i64, i64) -> i64
    cf.br ^advance(%bytes, %w : i64, i64)
  ^advance(%used: i64, %width: i64):
    %pos2 = arith.addi %pos, %used : i64
    %col2 = arith.addi %col, %width : i64
    cf.br ^scan(%pos2, %col2 : i64, i64)
  ^out(%col4: i64):
    llvm.return %col4 : i64
  }

  llvm.func internal @line_offset_at_column(%line: i64, %target: i64, %round_up: i1) -> i64 {
    %point = llvm.call @line_point_at_column(%line, %target, %round_up) : (i64,i64,i1) -> !llvm.struct<(i64,i64)>
    %pos = llvm.extractvalue %point[0] : !llvm.struct<(i64,i64)>
    llvm.return %pos : i64
  }

  // Return both the byte boundary and its display column, including at EOL.
  llvm.func internal @line_point_at_column(%line: i64, %target: i64, %round_up: i1) -> !llvm.struct<(i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %tabstop = llvm.call @get_tabstop() : () -> i64
    %base = llvm.call @pt_borrow_text() : () -> i64
    %start = llvm.call @line_start(%line) : (i64) -> i64
    %count = llvm.call @line_count_now() : () -> i64
    %next_line = arith.addi %line, %one : i64
    %has_next = arith.cmpi ult, %next_line, %count : i64
    cf.cond_br %has_next, ^mid, ^last
  ^mid:
    %ns = llvm.call @line_start(%next_line) : (i64) -> i64
    %last_byte = arith.subi %ns, %one : i64
    cf.br ^setup(%last_byte : i64)
  ^last:
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    cf.br ^setup(%len : i64)
  ^setup(%end: i64):
    cf.br ^scan(%start, %zero : i64, i64)
  ^scan(%pos: i64, %col: i64):
    %done = arith.cmpi uge, %pos, %end : i64
    cf.cond_br %done, ^out, ^check_ascii
  ^check_ascii:
    %reached = arith.cmpi uge, %col, %target : i64
    cf.cond_br %reached, ^scalar, ^ascii
  ^ascii:
    %remaining = arith.subi %target, %col : i64
    %run_end = arith.addi %pos, %remaining : i64
    %bound = arith.minui %run_end, %end : i64
    %n = llvm.call @doc_ascii_run(%pos, %bound) : (i64, i64) -> i64
    %has_run = arith.cmpi ne, %n, %zero : i64
    cf.cond_br %has_run, ^advance(%n, %n : i64, i64), ^scalar
  ^scalar:
    %ptr = arith.addi %base, %pos : i64
    %available = arith.subi %end, %pos : i64
    %decoded = llvm.call @utf8_decode(%ptr, %available) : (i64, i64) -> !llvm.struct<(i64,i64)>
    %cp = llvm.extractvalue %decoded[0] : !llvm.struct<(i64,i64)>
    %bytes = llvm.extractvalue %decoded[1] : !llvm.struct<(i64,i64)>
    %w = llvm.call @text_scalar_width(%cp, %col, %tabstop) : (i64, i64, i64) -> i64
    %mark = arith.cmpi eq, %w, %zero : i64
    // Zero-width suffixes stay with the preceding cell, not the next one.
    cf.cond_br %mark, ^advance(%bytes, %w : i64, i64), ^check_cell
  ^check_cell:
    %endcol = arith.addi %col, %w : i64
    %fits = arith.cmpi ule, %endcol, %target : i64
    %advance_cell = arith.ori %fits, %round_up : i1
    %not_reached = arith.cmpi ult, %col, %target : i64
    %consume_cell = arith.andi %advance_cell, %not_reached : i1
    cf.cond_br %consume_cell, ^advance(%bytes, %w : i64, i64), ^out
  ^advance(%used: i64, %width: i64):
    %next = arith.addi %pos, %used : i64
    %next_col = arith.addi %col, %width : i64
    cf.br ^scan(%next, %next_col : i64, i64)
  ^out:
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %with_pos = llvm.insertvalue %pos, %empty[0] : !llvm.struct<(i64,i64)>
    %point = llvm.insertvalue %col, %with_pos[1] : !llvm.struct<(i64,i64)>
    llvm.return %point : !llvm.struct<(i64,i64)>
  }

  // Keep the saved top line if the cursor is already in its visible rows.
  llvm.func internal @fit_view_row(%line: i64, %rowoff: i64, %textrows: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %above = arith.cmpi ult, %line, %rowoff : i64
    cf.cond_br %above, ^out(%line : i64), ^check_bottom
  ^check_bottom:
    %cursor_row = llvm.call @fold_visible_row(%line) : (i64) -> i64
    %top_row = llvm.call @fold_visible_row(%rowoff) : (i64) -> i64
    %bottom = arith.addi %top_row, %textrows : i64
    %past = arith.cmpi uge, %cursor_row, %bottom : i64
    cf.cond_br %past, ^scroll, ^out(%rowoff : i64)
  ^scroll:
    %last_screen_row = arith.subi %textrows, %one : i64
    %new_top = arith.subi %cursor_row, %last_screen_row : i64
    %new_line = llvm.call @fold_visible_line(%new_top) : (i64) -> i64
    cf.br ^out(%new_line : i64)
  ^out(%fitted: i64):
    llvm.return %fitted : i64
  }

  llvm.func internal @cursor_inserting() -> i1 {
    %insert_mode = arith.constant 1 : i64
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    %mode = llvm.load %mp : !llvm.ptr -> i64
    %inserting = arith.cmpi eq, %mode, %insert_mode : i64
    llvm.return %inserting : i1
  }

  // Normal and Visual cursors on a zero-width suffix are drawn on its base.
  // After a tab, its final expanded space is the displayed base.
  // The actual byte position and logical column are unchanged.
  llvm.func internal @document_cursor_cell(%cursor: i64, %inserting: i1) -> !llvm.struct<(i64,i64)> {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %ascii_limit = arith.constant 128 : i64
    %col = llvm.call @column_at_cursor() : () -> i64
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %inside = arith.cmpi ult, %cursor, %len : i64
    cf.cond_br %inside, ^lead, ^out(%col, %one : i64,i64)
  ^lead:
    %base = llvm.call @pt_borrow_text() : () -> i64
    %lead_byte = llvm.call @load_byte(%base, %cursor) : (i64,i64) -> i64
    %ascii = arith.cmpi ult, %lead_byte, %ascii_limit : i64
    cf.cond_br %ascii, ^out(%col, %one : i64,i64), ^measure
  ^measure:
    %ptr = arith.addi %base, %cursor : i64
    %available = arith.subi %len, %cursor : i64
    %decoded = llvm.call @utf8_decode(%ptr, %available) : (i64,i64) -> !llvm.struct<(i64,i64)>
    %cp = llvm.extractvalue %decoded[0] : !llvm.struct<(i64,i64)>
    %width = llvm.call @cp_width(%cp) : (i64) -> i64
    %mark = arith.cmpi eq, %width, %zero : i64
    %has_base = arith.cmpi ne, %col, %zero : i64
    %attached = arith.andi %mark, %has_base : i1
    cf.cond_br %inserting, ^min_width, ^check_attachment
  ^check_attachment:
    cf.cond_br %attached, ^base_cell, ^min_width
  ^min_width:
    %cell_width = arith.maxui %width, %one : i64
    cf.br ^out(%col, %cell_width : i64,i64)
  ^base_cell:
    %line = llvm.call @current_line(%cursor) : (i64) -> i64
    %line_start = llvm.call @line_start(%line) : (i64) -> i64
    %cell = llvm.call @last_display_cell(%cursor, %line_start) : (i64,i64) -> !llvm.struct<(i64,i64)>
    %base_width = llvm.extractvalue %cell[1] : !llvm.struct<(i64,i64)>
    %left = arith.subi %col, %base_width : i64
    cf.br ^out(%left, %base_width : i64,i64)
  ^out(%column: i64, %cells: i64):
    %empty_pair = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %with_col = llvm.insertvalue %column, %empty_pair[0] : !llvm.struct<(i64,i64)>
    %pair = llvm.insertvalue %cells, %with_col[1] : !llvm.struct<(i64,i64)>
    llvm.return %pair : !llvm.struct<(i64,i64)>
  }

  llvm.func internal @screen_cursor_column(%cursor: i64) -> i64 {
    %inserting = llvm.call @cursor_inserting() : () -> i1
    %cell = llvm.call @document_cursor_cell(%cursor, %inserting) : (i64,i1) -> !llvm.struct<(i64,i64)>
    %col = llvm.extractvalue %cell[0] : !llvm.struct<(i64,i64)>
    llvm.return %col : i64
  }

  llvm.func internal @fit_view_col(%cell: !llvm.struct<(i64,i64)>, %coloff: i64, %width: i64, %count: i64) -> i64 {
    %gutter = llvm.call @render_gutter_width(%count, %width) : (i64, i64) -> i64
    %metadata = llvm.call @render_oil_pane_columns(%width, %gutter) : (i64, i64) -> i64
    %prefix = arith.addi %gutter, %metadata : i64
    %cols = arith.subi %width, %prefix : i64
    %col = llvm.extractvalue %cell[0] : !llvm.struct<(i64,i64)>
    %cell_width = llvm.extractvalue %cell[1] : !llvm.struct<(i64,i64)>
    %from = arith.minui %coloff, %col : i64
    %needed = arith.minui %cols, %cell_width : i64
    %after = arith.addi %col, %needed : i64
    %visible_end = arith.maxui %after, %cols : i64
    %min_off = arith.subi %visible_end, %cols : i64
    %new_off = arith.maxui %from, %min_off : i64
    llvm.return %new_off : i64
  }

  // Return the fitted cursor's display column for the renderer.
  llvm.func @adjust_view() -> i64 {
    %textrows = llvm.call @win_text_rows() : () -> i64
    %pane = llvm.call @win_width() : () -> i64
    %listing = llvm.call @render_preview_listing_width(%pane, %textrows) : (i64, i64) -> i64
    %col = llvm.call @fit_document_view(%listing, %textrows) : (i64,i64) -> i64
    llvm.return %col : i64
  }

  llvm.func internal @fit_document_view(%width: i64, %textrows: i64) -> i64 {
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cursor = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cursor) : (i64) -> i64
    llvm.call @fold_reveal(%line) : (i64) -> ()
    %rowoffp = llvm.mlir.addressof @g_rowoff : !llvm.ptr
    %rowoff = llvm.load %rowoffp : !llvm.ptr -> i64
    %new_row = llvm.call @fit_view_row(%line, %rowoff, %textrows) : (i64, i64, i64) -> i64
    llvm.store %new_row, %rowoffp : i64, !llvm.ptr
    %coloffp = llvm.mlir.addressof @g_coloff : !llvm.ptr
    %coloff = llvm.load %coloffp : !llvm.ptr -> i64
    %count = llvm.call @line_count_now() : () -> i64
    %inserting = llvm.call @cursor_inserting() : () -> i1
    %cell = llvm.call @document_cursor_cell(%cursor, %inserting) : (i64,i1) -> !llvm.struct<(i64,i64)>
    %new_col = llvm.call @fit_view_col(%cell, %coloff, %width, %count) : (!llvm.struct<(i64,i64)>,i64,i64,i64) -> i64
    llvm.store %new_col, %coloffp : i64, !llvm.ptr
    %cursor_col = llvm.extractvalue %cell[0] : !llvm.struct<(i64,i64)>
    llvm.return %cursor_col : i64
  }

  llvm.func @emit_spaces(%count: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %space = llvm.mlir.constant(32 : i64) : i64
    %empty = arith.cmpi eq, %count, %zero : i64
    cf.cond_br %empty, ^out(%zero : i64), ^reserve
  ^reserve:
    %tail = llvm.call @output_claim(%count) : (i64) -> i64
    %failed = arith.cmpi slt, %tail, %zero : i64
    cf.cond_br %failed, ^out(%tail : i64), ^fill
  ^fill:
    %filled = llvm.call @memset(%tail, %space, %count) : (i64,i64,i64) -> i64
    cf.br ^out(%zero : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

