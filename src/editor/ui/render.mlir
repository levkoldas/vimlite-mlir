  llvm.func @render_gutter_width(%count: i64, %width: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %np = llvm.mlir.addressof @g_number : !llvm.ptr
    %num = llvm.load %np : !llvm.ptr -> i64
    %rp = llvm.mlir.addressof @g_relativenum : !llvm.ptr
    %rel = llvm.load %rp : !llvm.ptr -> i64
    %flags = arith.ori %num, %rel : i64
    %on = arith.cmpi ne, %flags, %z : i64
    cf.cond_br %on, ^measure, ^none
  ^measure:
    %digits = llvm.call @digits_count(%count) : (i64) -> i64
    %gutter = arith.addi %digits, %one : i64
    %fits = arith.cmpi ult, %gutter, %width : i64
    %result = arith.select %fits, %gutter, %z : i64
    llvm.return %result : i64
  ^none:
    llvm.return %z : i64
  }

  // Metadata stays pinned before the filename, but never crowds it out.
  llvm.func @render_oil_pane_columns(%width: i64, %gutter: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %oap = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oil = llvm.load %oap : !llvm.ptr -> i64
    %active = arith.cmpi ne, %oil, %z : i64
    cf.cond_br %active, ^measure, ^none
  ^measure:
    %columns = llvm.call @oil_columns_width() : () -> i64
    %avail = arith.subi %width, %gutter : i64
    %fits = arith.cmpi ult, %columns, %avail : i64
    %result = arith.select %fits, %columns, %z : i64
    llvm.return %result : i64
  ^none:
    llvm.return %z : i64
  }

  // Render a line in its pane's columns, optionally filling to its border.
  llvm.func internal @render_document_line(%idx: i64, %count: i64, %width: i64, %gutter: i64, %oil_width: i64, %coloff: i64, %pad: i1, %active_pane: i1, %folded: i1) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %tab = llvm.mlir.constant(9 : i64) : i64
    %question = llvm.mlir.constant(63 : i64) : i64
    %hidden = llvm.mlir.constant(false) : i1
    %shown = llvm.mlir.constant(true) : i1
    %start = llvm.call @line_start(%idx) : (i64) -> i64
    %nextidx = arith.addi %idx, %c1 : i64
    %hasnext = arith.cmpi ult, %nextidx, %count : i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %doclen = llvm.load %dlp : !llvm.ptr -> i64
    %tsp = llvm.mlir.addressof @g_tabstop : !llvm.ptr
    %tabstop = llvm.load %tsp : !llvm.ptr -> i64
    cf.cond_br %hasnext, ^mid, ^last
  ^mid:
    %ns = llvm.call @line_start(%nextidx) : (i64) -> i64
    %end = arith.subi %ns, %c1 : i64
    cf.br ^setup(%end : i64)
  ^last:
    cf.br ^setup(%doclen : i64)
  ^setup(%end2: i64):
    llvm.call @visual_prepare_line(%idx, %start, %end2, %active_pane) : (i64,i64,i64,i1) -> ()
    llvm.call @term_link_reset(%start) : (i64) -> ()
    %dap = llvm.mlir.addressof @g_diag_active : !llvm.ptr
    %dav = llvm.load %dap : !llvm.ptr -> i64
    %dlp2 = llvm.mlir.addressof @g_diag_line : !llvm.ptr
    %dln = llvm.load %dlp2 : !llvm.ptr -> i64
    %on1 = arith.cmpi ne, %dav, %c0 : i64
    %on2 = arith.cmpi eq, %dln, %idx : i64
    %on = arith.andi %on1, %on2 : i1
    cf.cond_br %on, ^emitsgr, ^contsetup
  ^emitsgr:
    %sgp = llvm.mlir.addressof @sgr_error : !llvm.ptr
    %sgi = llvm.ptrtoint %sgp : !llvm.ptr to i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %sw = llvm.call @append_output(%sgi, %four) : (i64,i64) -> i64
    cf.br ^contsetup
  ^contsetup:
    %hasgutter = arith.cmpi ne, %gutter, %c0 : i64
    cf.cond_br %hasgutter, ^emitgutter, ^nomore
  ^emitgutter:
    %num = llvm.call @gutter_number(%idx) : (i64) -> i64
    %eg = llvm.call @append_number_padded(%num, %gutter) : (i64,i64) -> i64
    cf.br ^nomore
  ^nomore:
    %hreset0 = llvm.call @hl_reset_line() : () -> i64
    %prefix = arith.addi %gutter, %oil_width : i64
    %textwidth = arith.subi %width, %prefix : i64
    %limit = arith.addi %coloff, %textwidth : i64
    %hasoil = arith.cmpi ne, %oil_width, %c0 : i64
    cf.cond_br %hasoil, ^oilcols, ^begintext
  ^oilcols:
    %sc = llvm.call @render_oil_columns(%idx) : (i64) -> i64
    cf.br ^begintext
  ^begintext:
    %base = llvm.call @pt_borrow_text() : () -> i64
    cf.br ^loop(%start, %c0, %hidden : i64, i64, i1)

  ^loop(%pos: i64, %col: i64, %base_shown: i1):
    %done = arith.cmpi uge, %pos, %end2 : i64
    cf.cond_br %done, ^out(%col : i64), ^prepare
  ^prepare:
    %rbound = llvm.call @style_prepare(%pos, %end2) : (i64, i64) -> i64
    %ptr = arith.addi %base, %pos : i64
    %left = arith.cmpi ult, %col, %coloff : i64
    %boundary = arith.select %left, %coloff, %limit : i64
    %room = arith.subi %boundary, %col : i64
    %run_end = arith.addi %pos, %room : i64
    %bound = arith.minui %run_end, %rbound : i64
    %n = llvm.call @doc_ascii_run(%pos, %bound) : (i64,i64) -> i64
    %has_run = arith.cmpi ne, %n, %c0 : i64
    cf.cond_br %has_run, ^ascii, ^scalar
  ^ascii:
    %lemit = llvm.call @term_link_emit(%pos, %n, %end2, %left) : (i64,i64,i64,i1) -> i64
    %take = llvm.call @term_link_run_limit(%pos, %n) : (i64,i64) -> i64
    %run_pos = arith.addi %pos, %take : i64
    %run_col = arith.addi %col, %take : i64
    cf.cond_br %left, ^loop(%run_pos, %run_col, %hidden : i64, i64, i1), ^emit_run
  ^emit_run:
    %ra = llvm.call @append_output(%ptr, %take) : (i64,i64) -> i64
    cf.br ^loop(%run_pos, %run_col, %shown : i64, i64, i1)

  ^scalar:
    %scalar_close = llvm.call @term_link_close() : () -> i64
    %available = arith.subi %end2, %pos : i64
    %decoded = llvm.call @utf8_decode(%ptr, %available) : (i64, i64) -> !llvm.struct<(i64,i64)>
    %cp = llvm.extractvalue %decoded[0] : !llvm.struct<(i64,i64)>
    %bytes = llvm.extractvalue %decoded[1] : !llvm.struct<(i64,i64)>
    %next = arith.addi %pos, %bytes : i64
    %w = llvm.call @text_scalar_width(%cp, %col, %tabstop) : (i64, i64, i64) -> i64
    %zero = arith.cmpi eq, %w, %c0 : i64
    // A mark belongs to the preceding visible cell, even at the right edge.
    cf.cond_br %zero, ^mark, ^cell
  ^mark:
    cf.cond_br %base_shown, ^raw(%col : i64), ^loop(%next, %col, %hidden : i64, i64, i1)
  ^cell:
    %full = arith.cmpi uge, %col, %limit : i64
    cf.cond_br %full, ^out(%col : i64), ^bounds
  ^bounds:
    %endcol = arith.addi %col, %w : i64
    %before = arith.cmpi ule, %endcol, %coloff : i64
    cf.cond_br %before, ^loop(%next, %endcol, %hidden : i64, i64, i1), ^visible
  ^visible:
    %over = arith.cmpi ugt, %endcol, %limit : i64
    %is_tab = arith.cmpi eq, %cp, %tab : i64
    cf.cond_br %is_tab, ^fill, ^non_tab
  ^non_tab:
    %too_wide = arith.cmpi ugt, %w, %textwidth : i64
    cf.cond_br %too_wide, ^clipped_glyph, ^clip_left
  ^clipped_glyph:
    // A one-cell text pane cannot show either half of a wide glyph, even
    // after scrolling it into view. Show a placeholder without its suffix.
    %clipped = llvm.call @append_char(%question) : (i64) -> i64
    cf.br ^out(%limit : i64)
  ^clip_left:
    cf.cond_br %left, ^fill, ^glyph
  ^fill:
    %from = arith.maxui %col, %coloff : i64
    %to = arith.minui %endcol, %limit : i64
    %nsp = arith.subi %to, %from : i64
    %sp = llvm.call @emit_spaces(%nsp) : (i64) -> i64
    cf.cond_br %over, ^out(%to : i64), ^loop(%next, %to, %is_tab : i64, i64, i1)
  ^glyph:
    cf.cond_br %over, ^out(%col : i64), ^check_printable
  ^check_printable:
    %printable = llvm.call @text_scalar_printable(%cp) : (i64) -> i1
    cf.cond_br %printable, ^raw(%endcol : i64), ^replacement
  ^replacement:
    %substitute = llvm.call @append_char(%question) : (i64) -> i64
    cf.br ^loop(%next, %endcol, %shown : i64, i64, i1)
  ^raw(%next_col: i64):
    %ap = llvm.call @append_output(%ptr, %bytes) : (i64, i64) -> i64
    cf.br ^loop(%next, %next_col, %shown : i64, i64, i1)

  ^out(%lastcol: i64):
    %past_left = arith.cmpi ugt, %lastcol, %coloff : i64
    %drawn = arith.subi %lastcol, %coloff : i64
    %used = arith.select %past_left, %drawn, %c0 : i64
    %lclose = llvm.call @term_link_close() : () -> i64
    %hreset = llvm.call @hl_reset_line() : () -> i64
    %on1b = arith.cmpi ne, %dav, %c0 : i64
    %on2b = arith.cmpi eq, %dln, %idx : i64
    %onb = arith.andi %on1b, %on2b : i1
    cf.cond_br %onb, ^resetr, ^noresetr
  ^resetr:
    %rstp = llvm.mlir.addressof @esc_reset : !llvm.ptr
    %rsti = llvm.ptrtoint %rstp : !llvm.ptr to i64
    %four2 = llvm.mlir.constant(4 : i64) : i64
    %rstw = llvm.call @append_output(%rsti, %four2) : (i64,i64) -> i64
    cf.br ^noresetr
  ^noresetr:
    %remain = arith.subi %textwidth, %used : i64
    %summary_width = llvm.mlir.constant(9 : i64) : i64
    %fits = arith.cmpi uge, %remain, %summary_width : i64
    %show_summary = arith.andi %fits, %folded : i1
    cf.cond_br %show_summary, ^summary, ^fill_line(%remain : i64)
  ^summary:
    %space = llvm.call @emit_spaces(%c1) : (i64) -> i64
    %marker = llvm.mlir.addressof @m_fold_summary : !llvm.ptr
    %marker_size = llvm.mlir.constant(8 : i64) : i64
    %ms = llvm.call @append_global(%marker, %marker_size) : (!llvm.ptr, i64) -> i64
    %remaining_width = arith.subi %remain, %summary_width : i64
    cf.br ^fill_line(%remaining_width : i64)
  ^fill_line(%rem: i64):
    cf.cond_br %pad, ^padding, ^return
  ^padding:
    %apad = llvm.call @emit_spaces(%rem) : (i64) -> i64
    cf.br ^return
  ^return:
    llvm.return %c0 : i64
  }

  llvm.func @input_pending() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %pos = llvm.mlir.addressof @g_in_pos : !llvm.ptr
    %lenp = llvm.mlir.addressof @g_in_len : !llvm.ptr
    %p = llvm.load %pos : !llvm.ptr -> i64
    %l = llvm.load %lenp : !llvm.ptr -> i64
    %queued = arith.cmpi ult, %p, %l : i64
    cf.cond_br %queued, ^yes, ^ask
  ^ask:
    %req = llvm.mlir.constant(21531 : i64) : i64
    %np = llvm.mlir.addressof @g_numbuf : !llvm.ptr
    %buf = llvm.load %np : !llvm.ptr -> i64
    %r = llvm.call @sys_ioctl(%c0, %req, %buf) : (i64,i64,i64) -> i64
    %bad = arith.cmpi slt, %r, %c0 : i64
    cf.cond_br %bad, ^no, ^readcount
  ^readcount:
    %ptr = llvm.inttoptr %buf : i64 to !llvm.ptr
    %cnt32 = llvm.load %ptr : !llvm.ptr -> i32
    %cnt = llvm.zext %cnt32 : i32 to i64
    %has = arith.cmpi ugt, %cnt, %c0 : i64
    cf.cond_br %has, ^yes, ^no
  ^yes:
    llvm.return %c1 : i64
  ^no:
    llvm.return %c0 : i64
  }

  // Scan backward from the editing point, not forward across hidden text.
  // Reserve a cell for '<' only if the last visible glyph can still fit.
  llvm.func internal @prompt_view_start(%src: i64, %len: i64, %room: i64) -> !llvm.struct<(i64,i1)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %ascii_limit = llvm.mlir.constant(128 : i64) : i64
    %fits_by_bytes = arith.cmpi ule, %len, %room : i64
    %true = arith.constant true
    %false = arith.constant false
    cf.cond_br %fits_by_bytes, ^out(%zero, %false : i64,i1), ^walk(%len, %zero, %len, %len : i64,i64,i64,i64)
  ^walk(%end: i64, %cells: i64, %first: i64, %next_first: i64):
    %at_start = arith.cmpi eq, %end, %zero : i64
    cf.cond_br %at_start, ^out(%zero, %false : i64,i1), ^previous
  ^previous:
    %last = arith.subi %end, %one : i64
    %byte = llvm.call @load_byte(%src, %last) : (i64,i64) -> i64
    %ascii = arith.cmpi ult, %byte, %ascii_limit : i64
    cf.cond_br %ascii, ^measure(%last, %one : i64,i64), ^decode
  ^decode:
    %start = llvm.call @utf8_scalar_start(%src, %len, %last) : (i64,i64,i64) -> i64
    %addr = arith.addi %src, %start : i64
    %available = arith.subi %end, %start : i64
    %scalar = llvm.call @utf8_decode(%addr, %available) : (i64,i64) -> !llvm.struct<(i64,i64)>
    %cp = llvm.extractvalue %scalar[0] : !llvm.struct<(i64,i64)>
    %printable = llvm.call @text_scalar_printable(%cp) : (i64) -> i1
    cf.cond_br %printable, ^wide, ^measure(%start, %one : i64,i64)
  ^wide:
    %width = llvm.call @cp_width(%cp) : (i64) -> i64
    cf.br ^measure(%start, %width : i64,i64)
  ^measure(%offset: i64, %added: i64):
    %total = arith.addi %cells, %added : i64
    %fits = arith.cmpi ule, %total, %room : i64
    cf.cond_br %fits, ^advance, ^clipped
  ^advance:
    // A leading combining mark in a clipped suffix belongs to an omitted base.
    %spacing = arith.cmpi ne, %added, %zero : i64
    %visible = arith.select %spacing, %offset, %first : i64
    %without_first = arith.select %spacing, %first, %next_first : i64
    cf.br ^walk(%offset, %total, %visible, %without_first : i64,i64,i64,i64)
  ^clipped:
    %full = arith.cmpi eq, %cells, %room : i64
    %wide_tail_only = arith.cmpi eq, %next_first, %len : i64
    %loses_tail = arith.andi %full, %wide_tail_only : i1
    %retains_tail = arith.xori %loses_tail, %true : i1
    %marker_fits = arith.cmpi ugt, %room, %one : i64
    %mark = arith.andi %marker_fits, %retains_tail : i1
    %make_room = arith.andi %full, %mark : i1
    %view_start = arith.select %make_room, %next_first, %first : i64
    cf.br ^out(%view_start, %mark : i64,i1)
  ^out(%result: i64, %with_marker: i1):
    %undef = llvm.mlir.undef : !llvm.struct<(i64,i1)>
    %start_field = llvm.insertvalue %result, %undef[0] : !llvm.struct<(i64,i1)>
    %view = llvm.insertvalue %with_marker, %start_field[1] : !llvm.struct<(i64,i1)>
    llvm.return %view : !llvm.struct<(i64,i1)>
  }

  llvm.func internal @render_prompt_text(%start: i64, %cols: i64, %prefix: !llvm.ptr,
                                         %bufp: !llvm.ptr, %lenp: !llvm.ptr) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %lead = llvm.call @append_global(%prefix, %one) : (!llvm.ptr,i64) -> i64
    %space = arith.cmpi ugt, %cols, %one : i64
    cf.cond_br %space, ^view, ^prefix_only
  ^view:
    %room = arith.subi %cols, %one : i64
    %src = llvm.load %bufp : !llvm.ptr -> i64
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %view = llvm.call @prompt_view_start(%src, %len, %room) : (i64,i64,i64) -> !llvm.struct<(i64,i1)>
    %from = llvm.extractvalue %view[0] : !llvm.struct<(i64,i1)>
    %mark = llvm.extractvalue %view[1] : !llvm.struct<(i64,i1)>
    cf.cond_br %mark, ^marker, ^text
  ^marker:
    %lt = llvm.mlir.constant(60 : i64) : i64
    %marker_out = llvm.call @append_char(%lt) : (i64) -> i64
    cf.br ^text
  ^text:
    // Combining marks in the draft cannot attach to the prompt or marker.
    %outlp = llvm.mlir.addressof @g_out_len : !llvm.ptr
    %text_start = llvm.load %outlp : !llvm.ptr -> i64
    %prefix_cells = arith.subi %text_start, %start : i64
    %budget = arith.subi %cols, %prefix_cells : i64
    %ptr = arith.addi %src, %from : i64
    %count = arith.subi %len, %from : i64
    %bytes = llvm.call @append_output(%ptr, %count) : (i64,i64) -> i64
    %text_cells = llvm.call @finish_text_span(%text_start, %budget) : (i64,i64) -> i64
    %cells = arith.addi %prefix_cells, %text_cells : i64
    llvm.return %cells : i64
  ^prefix_only:
    llvm.return %one : i64
  }

  llvm.func internal @render_search_prompt(%start: i64, %cols: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %dp = llvm.mlir.addressof @g_search_prompt_dir : !llvm.ptr
    %dir = llvm.load %dp : !llvm.ptr -> i64
    %back = arith.cmpi ne, %dir, %zero : i64
    %slash = llvm.mlir.addressof @s_slash : !llvm.ptr
    %question = llvm.mlir.addressof @s_question : !llvm.ptr
    %prefix = arith.select %back, %question, %slash : !llvm.ptr
    %bufp = llvm.mlir.addressof @g_search : !llvm.ptr
    %lenp = llvm.mlir.addressof @g_search_len : !llvm.ptr
    %cells = llvm.call @render_prompt_text(%start, %cols, %prefix, %bufp, %lenp) : (i64,i64,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    llvm.return %cells : i64
  }

  llvm.func internal @render_command_prompt(%start: i64, %cols: i64) -> i64 {
    %gap = llvm.mlir.constant(2 : i64) : i64
    %colon = llvm.mlir.addressof @s_colon : !llvm.ptr
    %cmdp = llvm.mlir.addressof @g_cmd : !llvm.ptr
    %clp = llvm.mlir.addressof @g_cmd_len : !llvm.ptr
    %cells = llvm.call @render_prompt_text(%start, %cols, %colon, %cmdp, %clp) : (i64,i64,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %remaining = arith.subi %cols, %cells : i64
    %fits = arith.cmpi ugt, %remaining, %gap : i64
    %notice_len = llvm.mlir.addressof @g_cmd_comp_notice_len : !llvm.ptr
    %len = llvm.load %notice_len : !llvm.ptr -> i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    %notice = arith.cmpi ne, %len, %zero : i64
    %show = arith.andi %fits, %notice : i1
    cf.cond_br %show, ^status, ^out
  ^status:
    %space = llvm.call @emit_spaces(%gap) : (i64) -> i64
    %outlp = llvm.mlir.addressof @g_out_len : !llvm.ptr
    %status_start = llvm.load %outlp : !llvm.ptr -> i64
    %noticep = llvm.mlir.addressof @g_cmd_comp_notice : !llvm.ptr
    %src = llvm.load %noticep : !llvm.ptr -> i64
    %status_text = llvm.call @append_output(%src, %len) : (i64,i64) -> i64
    %budget = arith.subi %remaining, %gap : i64
    %status_cells = llvm.call @finish_text_span(%status_start, %budget) : (i64,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %cells : i64
  }

  llvm.func @float_render() -> i64 {
    %active_pane = arith.constant true
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c5 = llvm.mlir.constant(5 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c43 = llvm.mlir.constant(43 : i64) : i64
    %c124 = llvm.mlir.constant(124 : i64) : i64
    %c45c = llvm.mlir.constant(45 : i64) : i64
    %c32c = llvm.mlir.constant(32 : i64) : i64
    %rowsp = llvm.mlir.addressof @g_rows : !llvm.ptr
    %rows = llvm.load %rowsp : !llvm.ptr -> i64
    %colsp = llvm.mlir.addressof @g_cols : !llvm.ptr
    %cols = llvm.load %colsp : !llvm.ptr -> i64
    %lenp = llvm.mlir.addressof @g_out_len : !llvm.ptr
    llvm.store %c0, %lenp : i64, !llvm.ptr
    llvm.call @term_emit_cwd() : () -> ()
    %h = llvm.mlir.addressof @esc_home : !llvm.ptr
    %ah = llvm.call @append_global(%h, %c3) : (!llvm.ptr,i64) -> i64
    %rst = llvm.mlir.addressof @esc_reset : !llvm.ptr
    %ar = llvm.call @append_global(%rst, %c4) : (!llvm.ptr,i64) -> i64
    %ac = llvm.call @term_frame_clear() : () -> i64
    %rvp = llvm.mlir.addressof @g_oil_return_valid : !llvm.ptr
    %rv = llvm.load %rvp : !llvm.ptr -> i64
    %hasbg = arith.cmpi ne, %rv, %c0 : i64
    cf.cond_br %hasbg, ^bg, ^frame
  ^bg:
    %span = llvm.call @oil_return_background() : () -> !llvm.struct<(i64,i64)>
    %buf = llvm.extractvalue %span[0] : !llvm.struct<(i64,i64)>
    %len = llvm.extractvalue %span[1] : !llvm.struct<(i64,i64)>
    %behind = arith.subi %rows, %c2 : i64
    cf.br ^background(%c0, %c1 : i64,i64)
  ^background(%pos: i64, %screen_row: i64):
    %end_text = arith.cmpi uge, %pos, %len : i64
    %end_view = arith.cmpi ugt, %screen_row, %behind : i64
    %done = arith.ori %end_text, %end_view : i1
    cf.cond_br %done, ^frame, ^background_row
  ^background_row:
    %end = llvm.call @line_end_at(%buf, %len, %pos) : (i64,i64,i64) -> i64
    %line_src = arith.addi %buf, %pos : i64
    %line_bytes = arith.subi %end, %pos : i64
    %bc = llvm.call @emit_cup(%screen_row, %c1) : (i64,i64) -> i64
    %text_start = llvm.load %lenp : !llvm.ptr -> i64
    %ab = llvm.call @append_output(%line_src, %line_bytes) : (i64,i64) -> i64
    %cells = llvm.call @finish_text_span(%text_start, %cols) : (i64,i64) -> i64
    %next_pos = arith.addi %end, %c1 : i64
    %next_row = arith.addi %screen_row, %c1 : i64
    cf.br ^background(%next_pos, %next_row : i64,i64)
  ^frame:
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %fw0 = arith.subi %cols, %c4 : i64
    %fw = arith.minui %fw0, %c40 : i64
    %fwb = arith.addi %fw, %c4 : i64
    %rule_width = arith.addi %fw, %c2 : i64
    %sc0 = arith.subi %cols, %fwb : i64
    %sc1 = arith.divui %sc0, %c2 : i64
    %sc = arith.addi %sc1, %c1 : i64
    %th = arith.subi %rows, %c5 : i64
    %fh = arith.minui %c10, %th : i64
    %cursor_col = llvm.call @fit_document_view(%fw, %fh) : (i64,i64) -> i64
    %cnt = llvm.call @line_count_now() : () -> i64
    %gutter = llvm.call @render_gutter_width(%cnt, %fw) : (i64, i64) -> i64
    %oil_width = llvm.call @render_oil_pane_columns(%fw, %gutter) : (i64, i64) -> i64
    %viewport = llvm.call @search_preview_view(%fh, %fw, %cnt, %active_pane) : (i64,i64,i64,i1) -> !llvm.struct<(i64,i64)>
    %rowoff = llvm.extractvalue %viewport[0] : !llvm.struct<(i64,i64)>
    %coloff = llvm.extractvalue %viewport[1] : !llvm.struct<(i64,i64)>
    %view = llvm.call @fold_view_start(%rowoff) : (i64) -> !llvm.struct<(i64,i64,i64)>
    %top_line = llvm.extractvalue %view[0] : !llvm.struct<(i64,i64,i64)>
    %first_span = llvm.extractvalue %view[1] : !llvm.struct<(i64,i64,i64)>
    %span_limit = llvm.extractvalue %view[2] : !llvm.struct<(i64,i64,i64)>
    %pad = llvm.mlir.constant(true) : i1
    %top_cup = llvm.call @emit_cup(%c2, %sc) : (i64,i64) -> i64
    %tl = llvm.call @append_char(%c43) : (i64) -> i64
    cf.br ^top(%c0 : i64)
  ^top(%i: i64):
    %tdone = arith.cmpi uge, %i, %rule_width : i64
    cf.cond_br %tdone, ^topend, ^topd
  ^topd:
    %td = llvm.call @append_char(%c45c) : (i64) -> i64
    %ti = arith.addi %i, %c1 : i64
    cf.br ^top(%ti : i64)
  ^topend:
    %tr = llvm.call @append_char(%c43) : (i64) -> i64
    cf.br ^body(%c0, %top_line, %first_span : i64, i64, i64)
  ^body(%i2: i64, %li2: i64, %pending_span: i64):
    %bdone = arith.cmpi uge, %i2, %fh : i64
    cf.cond_br %bdone, ^bottomstart, ^line
  ^line:
    %row = arith.addi %i2, %c2 : i64
    %rowp1 = arith.addi %row, %c1 : i64
    %line_cup = llvm.call @emit_cup(%rowp1, %sc) : (i64,i64) -> i64
    %bar1 = llvm.call @append_char(%c124) : (i64) -> i64
    %sp1 = llvm.call @append_char(%c32c) : (i64) -> i64
    %step = llvm.call @fold_view_step(%li2, %pending_span, %span_limit) : (i64, i64, i64) -> !llvm.struct<(i64,i64)>
    %next_line = llvm.extractvalue %step[0] : !llvm.struct<(i64,i64)>
    %next_span = llvm.extractvalue %step[1] : !llvm.struct<(i64,i64)>
    %folded = arith.cmpi ne, %next_span, %pending_span : i64
    %ok = arith.cmpi ult, %li2, %cnt : i64
    cf.cond_br %ok, ^draw, ^padline
  ^draw:
    %dr = llvm.call @render_document_line(%li2, %cnt, %fw, %gutter, %oil_width, %coloff, %pad, %active_pane, %folded) : (i64, i64, i64, i64, i64, i64, i1, i1, i1) -> i64
    cf.br ^endline
  ^padline:
    %ps = llvm.call @emit_spaces(%fw) : (i64) -> i64
    cf.br ^endline
  ^endline:
    %bar2 = llvm.call @append_char(%c32c) : (i64) -> i64
    %bar3 = llvm.call @append_char(%c124) : (i64) -> i64
    %ni = arith.addi %i2, %c1 : i64
    cf.br ^body(%ni, %next_line, %next_span : i64, i64, i64)
  ^bottomstart:
    %brow = arith.addi %fh, %c2 : i64
    %brow1 = arith.addi %brow, %c1 : i64
    %bottom_cup = llvm.call @emit_cup(%brow1, %sc) : (i64,i64) -> i64
    %bl = llvm.call @append_char(%c43) : (i64) -> i64
    cf.br ^bot(%c0 : i64)
  ^bot(%i3: i64):
    %bd = arith.cmpi uge, %i3, %rule_width : i64
    cf.cond_br %bd, ^botend, ^botd
  ^botd:
    %bd2 = llvm.call @append_char(%c45c) : (i64) -> i64
    %bi = arith.addi %i3, %c1 : i64
    cf.br ^bot(%bi : i64)
  ^botend:
    %br = llvm.call @append_char(%c43) : (i64) -> i64
    %qf = llvm.call @qf_draw(%rows, %cols) : (i64,i64) -> i1
    %statrow = arith.subi %rows, %c1 : i64
    %status_cup = llvm.call @emit_cup(%statrow, %c1) : (i64,i64) -> i64
    %float_text_start = llvm.load %lenp : !llvm.ptr -> i64
    %olp = llvm.mlir.addressof @s_oil_label : !llvm.ptr
    %aol = llvm.call @append_global(%olp, %c5) : (!llvm.ptr,i64) -> i64
    %ocp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %ocp : !llvm.ptr -> i64
    %cl2 = llvm.call @strlen(%cwd) : (i64) -> i64
    %ap = llvm.call @append_output(%cwd, %cl2) : (i64,i64) -> i64
    %float_text_width = llvm.call @finish_text_span(%float_text_start, %cols) : (i64, i64) -> i64
    %mc = llvm.call @emit_cup(%rows, %c1) : (i64,i64) -> i64
    %message_start = llvm.load %lenp : !llvm.ptr -> i64
    %modep = llvm.mlir.addressof @g_mode : !llvm.ptr
    %mode = llvm.load %modep : !llvm.ptr -> i64
    %is_cmd = arith.cmpi eq, %mode, %c2 : i64
    cf.cond_br %is_cmd, ^command_prompt, ^search_check
  ^command_prompt:
    %cmd_cells = llvm.call @render_command_prompt(%message_start, %cols) : (i64,i64) -> i64
    cf.br ^footer_cursor(%cmd_cells : i64)
  ^search_check:
    %is_search = arith.cmpi eq, %mode, %c3 : i64
    cf.cond_br %is_search, ^search_prompt, ^status
  ^search_prompt:
    %search_cells = llvm.call @render_search_prompt(%message_start, %cols) : (i64,i64) -> i64
    cf.br ^footer_cursor(%search_cells : i64)
  ^status:
    %srcp = llvm.mlir.addressof @g_status : !llvm.ptr
    %sizep = llvm.mlir.addressof @g_status_len : !llvm.ptr
    %src = llvm.load %srcp : !llvm.ptr -> i64
    %size = llvm.load %sizep : !llvm.ptr -> i64
    %msg = llvm.call @append_output(%src, %size) : (i64,i64) -> i64
    %message_cells = llvm.call @finish_text_span(%message_start, %cols) : (i64,i64) -> i64
    cf.cond_br %qf, ^footer_cursor(%message_cells : i64), ^listing_cursor
  ^listing_cursor:
    %cursorp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %byte = llvm.load %cursorp : !llvm.ptr -> i64
    %line_no = llvm.call @current_line(%byte) : (i64) -> i64
    %cursor_row = llvm.call @fold_visible_row(%line_no) : (i64) -> i64
    %top_row = llvm.call @fold_visible_row(%rowoff) : (i64) -> i64
    %row_offset = arith.subi %cursor_row, %top_row : i64
    %screen_y = arith.addi %row_offset, %c3 : i64
    %text_x = arith.subi %cursor_col, %coloff : i64
    %prefix = arith.addi %gutter, %oil_width : i64
    %local_x = arith.addi %text_x, %prefix : i64
    %inner_left = arith.addi %sc, %c2 : i64
    %screen_x = arith.addi %local_x, %inner_left : i64
    %listing_cup = llvm.call @emit_frame_cursor(%screen_y, %screen_x) : (i64,i64) -> i64
    cf.br ^finish
  ^footer_cursor(%footer_width: i64):
    %after = arith.addi %footer_width, %c1 : i64
    %col = arith.minui %cols, %after : i64
    %cursor = llvm.call @emit_frame_cursor(%rows, %col) : (i64,i64) -> i64
    cf.br ^finish
  ^finish:
    %fl = llvm.call @finish_render() : () -> i64
    llvm.return %c0 : i64
  }

  llvm.func internal @oil_float_is_windowed() -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %fap = llvm.mlir.addressof @g_oil_float_active : !llvm.ptr
    %active = llvm.load %fap : !llvm.ptr -> i64
    %open = arith.cmpi ne, %active, %zero : i64
    cf.cond_br %open, ^bounds, ^closed
  ^bounds:
    %ffp = llvm.mlir.addressof @g_oil_float_fullscreen : !llvm.ptr
    %full = llvm.load %ffp : !llvm.ptr -> i64
    %windowed = arith.cmpi eq, %full, %zero : i64
    %rp = llvm.mlir.addressof @g_rows : !llvm.ptr
    %cp = llvm.mlir.addressof @g_cols : !llvm.ptr
    %rows = llvm.load %rp : !llvm.ptr -> i64
    %cols = llvm.load %cp : !llvm.ptr -> i64
    %six = llvm.mlir.constant(6 : i64) : i64
    %tall = arith.cmpi uge, %rows, %six : i64
    %wide = arith.cmpi uge, %cols, %six : i64
    %fits = arith.andi %tall, %wide : i1
    %overlay = arith.andi %windowed, %fits : i1
    llvm.return %overlay : i1
  ^closed:
    %no = arith.constant false
    llvm.return %no : i1
  }

  llvm.func @render() -> i64 {
    %size = llvm.call @get_terminal_size() : () -> i64
    %rendered = llvm.call @render_current_size() : () -> i64
    llvm.return %rendered : i64
  }

  llvm.func internal @render_current_size() -> i64 {
    %active_pane = arith.constant true
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %fpep = llvm.mlir.addressof @g_status_path_end : !llvm.ptr

    llvm.call @search_frame_begin() : () -> ()
    %next_row_csi = llvm.mlir.constant(69 : i64) : i64
    %floating = llvm.call @oil_float_is_windowed() : () -> i1
    cf.cond_br %floating, ^floatdraw, ^normalrender
  ^floatdraw:
    llvm.store %c0, %fpep : i64, !llvm.ptr
    %fr = llvm.call @float_render() : () -> i64
    llvm.return %c0 : i64
  ^normalrender:
    %cursor_col = llvm.call @adjust_view() : () -> i64
    %ctp0 = llvm.mlir.addressof @g_cur_tab : !llvm.ptr
    %ct0 = llvm.load %ctp0 : !llvm.ptr -> i64
    %c24w = llvm.mlir.constant(24 : i64) : i64
    %wc0 = llvm.call @tab_get(%ct0, %c24w) : (i64, i64) -> i64
    %tcp0 = llvm.mlir.addressof @g_tab_count : !llvm.ptr
    %tc0 = llvm.load %tcp0 : !llvm.ptr -> i64
    %multiw = arith.cmpi ugt, %wc0, %c1 : i64
    %multit = arith.cmpi ugt, %tc0, %c1 : i64
    %usemulti = arith.ori %multiw, %multit : i1
    cf.cond_br %usemulti, ^multidraw, ^singlerender
  ^multidraw:
    llvm.store %c0, %fpep : i64, !llvm.ptr
    %mr = llvm.call @render_multi_window(%cursor_col) : (i64) -> i64
    llvm.return %c0 : i64
  ^singlerender:
    %rowsp = llvm.mlir.addressof @g_rows : !llvm.ptr
    %rows = llvm.load %rowsp : !llvm.ptr -> i64
    %textrows = arith.subi %rows, %c2 : i64
    %count = llvm.call @line_count_now() : () -> i64
    %colsp = llvm.mlir.addressof @g_cols : !llvm.ptr
    %cols = llvm.load %colsp : !llvm.ptr -> i64
    %listing_width = llvm.call @render_preview_listing_width(%cols, %textrows) : (i64, i64) -> i64
    %viewport = llvm.call @search_preview_view(%textrows, %listing_width, %count, %active_pane) : (i64,i64,i64,i1) -> !llvm.struct<(i64,i64)>
    %rowoff = llvm.extractvalue %viewport[0] : !llvm.struct<(i64,i64)>
    %coloff = llvm.extractvalue %viewport[1] : !llvm.struct<(i64,i64)>
    %syns = llvm.call @syntax_sync(%rowoff, %textrows) : (i64,i64) -> i64
    %lenp = llvm.mlir.addressof @g_out_len : !llvm.ptr
    llvm.store %c0, %lenp : i64, !llvm.ptr
    %ti = llvm.call @term_emit_title() : () -> i64
    %sy = llvm.call @term_sync_on() : () -> i64
    %lclose = llvm.call @term_link_close() : () -> i64

    %h = llvm.mlir.addressof @esc_home : !llvm.ptr
    %ah = llvm.call @append_global(%h, %c3) : (!llvm.ptr,i64) -> i64
    %r4 = llvm.mlir.constant(4 : i64) : i64
    %rst = llvm.mlir.addressof @esc_reset : !llvm.ptr
    %ar = llvm.call @append_global(%rst, %r4) : (!llvm.ptr,i64) -> i64
    %ac = llvm.call @term_frame_clear() : () -> i64

    %top_row = llvm.call @fold_visible_row(%rowoff) : (i64) -> i64
    %view = llvm.call @fold_view_start(%rowoff) : (i64) -> !llvm.struct<(i64,i64,i64)>
    %top_line = llvm.extractvalue %view[0] : !llvm.struct<(i64,i64,i64)>
    %first_span = llvm.extractvalue %view[1] : !llvm.struct<(i64,i64,i64)>
    %span_limit = llvm.extractvalue %view[2] : !llvm.struct<(i64,i64,i64)>
    %preview_visible = arith.cmpi ult, %listing_width, %cols : i64
    %gutter = llvm.call @render_gutter_width(%count, %listing_width) : (i64, i64) -> i64
    %nump = llvm.mlir.addressof @g_gutter_width : !llvm.ptr
    llvm.store %gutter, %nump : i64, !llvm.ptr
    %oil_width = llvm.call @render_oil_pane_columns(%listing_width, %gutter) : (i64, i64) -> i64
    cf.cond_br %preview_visible, ^setup_preview, ^rows(%c0, %top_line, %first_span : i64, i64, i64)
  ^setup_preview:
    %adj = llvm.call @oil_preview_adjust_rowoff(%textrows) : (i64) -> i64
    cf.br ^rows(%c0, %top_line, %first_span : i64, i64, i64)

  ^rows(%r: i64, %idx: i64, %span: i64):
    %done = arith.cmpi uge, %r, %textrows : i64
    cf.cond_br %done, ^status, ^rowbody

  ^rowbody:
    %step = llvm.call @fold_view_step(%idx, %span, %span_limit) : (i64, i64, i64) -> !llvm.struct<(i64,i64)>
    %next_line = llvm.extractvalue %step[0] : !llvm.struct<(i64,i64)>
    %next_span = llvm.extractvalue %step[1] : !llvm.struct<(i64,i64)>
    %folded = arith.cmpi ne, %next_span, %span : i64
    %exists = arith.cmpi ult, %idx, %count : i64
    cf.cond_br %exists, ^line, ^emptycheck

  ^line:
    %rl = llvm.call @render_document_line(%idx, %count, %listing_width, %gutter, %oil_width, %coloff, %preview_visible, %active_pane, %folded) : (i64, i64, i64, i64, i64, i64, i1, i1, i1) -> i64
    cf.cond_br %preview_visible, ^previewrow, ^next_row

  ^emptycheck:
    cf.cond_br %preview_visible, ^emptyrow, ^tilde
  ^emptyrow:
    %emptysp = llvm.call @emit_spaces(%listing_width) : (i64) -> i64
    cf.br ^previewrow
  ^previewrow:
    %other_width = arith.subi %cols, %listing_width : i64
    %preview_width = arith.subi %other_width, %c1 : i64
    %pr = llvm.call @render_oil_preview_row(%r, %preview_width) : (i64, i64) -> i64
    cf.br ^next_row

  ^tilde:
    %tp = llvm.mlir.addressof @s_tilde : !llvm.ptr
    %at = llvm.call @append_global(%tp, %c1) : (!llvm.ptr,i64) -> i64
    cf.br ^next_row

  ^next_row:
    // The frame is already clear. Erasing from a wrap-pending cursor would
    // remove the just-drawn margin cell. CNL also avoids depending on ONLCR.
    %advance_row = llvm.call @append_csi(%next_row_csi) : (i64) -> i64
    %rn = arith.addi %r, %c1 : i64
    cf.br ^rows(%rn, %next_line, %next_span : i64, i64, i64)

  ^status:
    %qf = llvm.call @qf_draw(%rows, %cols) : (i64,i64) -> i1
    cf.cond_br %qf, ^status_move, ^status_content
  ^status_move:
    %status_row = arith.subi %rows, %c1 : i64
    %status_cup = llvm.call @emit_cup(%status_row, %c1) : (i64,i64) -> i64
    cf.br ^status_content
  ^status_content:
    %revp = llvm.mlir.addressof @esc_rev : !llvm.ptr
    %arv = llvm.call @append_global(%revp, %r4) : (!llvm.ptr,i64) -> i64
    %status_start = llvm.load %lenp : !llvm.ptr -> i64
    %dirtyp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    %dirty = llvm.load %dirtyp : !llvm.ptr -> i64
    %isdirty = arith.cmpi ne, %dirty, %c0 : i64
    cf.cond_br %isdirty, ^dirtymark, ^modelabel
  ^dirtymark:
    %dmp = llvm.mlir.addressof @s_dirty_mark : !llvm.ptr
    %r4b = llvm.mlir.constant(4 : i64) : i64
    %ad = llvm.call @append_global(%dmp, %r4b) : (!llvm.ptr,i64) -> i64
    cf.br ^modelabel
  ^modelabel:
    cf.cond_br %preview_visible, ^previewlabel, ^notpreview
  ^previewlabel:
    %pvp2 = llvm.mlir.addressof @s_preview : !llvm.ptr
    %c9p = llvm.mlir.constant(9 : i64) : i64
    %apv = llvm.call @append_global(%pvp2, %c9p) : (!llvm.ptr,i64) -> i64
    cf.br ^filelabel
  ^notpreview:
    %modep = llvm.mlir.addressof @g_mode : !llvm.ptr
    %mode = llvm.load %modep : !llvm.ptr -> i64
    %oap2 = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oa2 = llvm.load %oap2 : !llvm.ptr -> i64
    %inoil = arith.cmpi ne, %oa2, %c0 : i64
    %isinsert = arith.cmpi eq, %mode, %c1 : i64
    cf.cond_br %isinsert, ^insertlabel, ^checkoil
  ^checkoil:
    cf.cond_br %inoil, ^oillabel, ^normallabel
  ^oillabel:
    %olp = llvm.mlir.addressof @s_oil_label : !llvm.ptr
    %c5l = llvm.mlir.constant(5 : i64) : i64
    %aol = llvm.call @append_global(%olp, %c5l) : (!llvm.ptr,i64) -> i64
    cf.br ^filelabel
  ^insertlabel:
    %ilp = llvm.mlir.addressof @s_insert : !llvm.ptr
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %ail = llvm.call @append_global(%ilp, %c8) : (!llvm.ptr,i64) -> i64
    cf.br ^filelabel
  ^normallabel:
    %nlp2 = llvm.mlir.addressof @s_normal : !llvm.ptr
    %c8b = llvm.mlir.constant(8 : i64) : i64
    %anl = llvm.call @append_global(%nlp2, %c8b) : (!llvm.ptr,i64) -> i64
    cf.br ^filelabel
  ^filelabel:
    %path_start = llvm.call @finish_text_span(%status_start, %cols) : (i64,i64) -> i64
    %path_output_start = llvm.load %lenp : !llvm.ptr -> i64
    %fpsp = llvm.mlir.addressof @g_status_path_start : !llvm.ptr
    %path_room = arith.subi %cols, %path_start : i64
    llvm.store %path_start, %fpsp : i64, !llvm.ptr
    %has_path_room = arith.cmpi ne, %path_room, %c0 : i64
    cf.cond_br %has_path_room, ^path_kind, ^position
  ^path_kind:
    %oap3 = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oa3 = llvm.load %oap3 : !llvm.ptr -> i64
    %inoil2 = arith.cmpi ne, %oa3, %c0 : i64
    cf.cond_br %inoil2, ^oilpath, ^checknamed
  ^checknamed:
    %pnp = llvm.mlir.addressof @g_path_nonempty : !llvm.ptr
    %pn = llvm.load %pnp : !llvm.ptr -> i64
    %named = arith.cmpi ne, %pn, %c0 : i64
    cf.cond_br %named, ^named, ^unnamed
  ^oilpath:
    %ocpp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %ocwd = llvm.load %ocpp : !llvm.ptr -> i64
    %oclen = llvm.call @strlen(%ocwd) : (i64) -> i64
    %aoc = llvm.call @append_output(%ocwd, %oclen) : (i64,i64) -> i64
    cf.br ^position
  ^named:
    %pp = llvm.mlir.addressof @g_path : !llvm.ptr
    %path = llvm.load %pp : !llvm.ptr -> i64
    %plen = llvm.call @strlen(%path) : (i64) -> i64
    %ap2 = llvm.call @append_output(%path, %plen) : (i64,i64) -> i64
    cf.br ^position
  ^unnamed:
    %unp = llvm.mlir.addressof @s_unnamed : !llvm.ptr
    %c9 = llvm.mlir.constant(9 : i64) : i64
    %au = llvm.call @append_global(%unp, %c9) : (!llvm.ptr,i64) -> i64
    cf.br ^position

  ^position:
    %path_cells = llvm.call @finish_text_span(%path_output_start, %path_room) : (i64, i64) -> i64
    %path_end = arith.addi %path_start, %path_cells : i64
    llvm.store %path_end, %fpep : i64, !llvm.ptr
    %position_room = arith.subi %cols, %path_end : i64
    %has_position_room = arith.cmpi ne, %position_room, %c0 : i64
    cf.cond_br %has_position_room, ^coordinates, ^status_done
  ^coordinates:
    %position_start = llvm.load %lenp : !llvm.ptr -> i64
    %sp3 = llvm.mlir.addressof @s_spaces : !llvm.ptr
    %asp = llvm.call @append_global(%sp3, %c3) : (!llvm.ptr,i64) -> i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cursor = llvm.load %curp : !llvm.ptr -> i64
    %cline = llvm.call @current_line(%cursor) : (i64) -> i64
    %cl1 = arith.addi %cline, %c1 : i64
    %an1 = llvm.call @append_number(%cl1) : (i64) -> i64
    %slp = llvm.mlir.addressof @s_slash : !llvm.ptr
    %asl = llvm.call @append_global(%slp, %c1) : (!llvm.ptr,i64) -> i64
    %lc = llvm.call @line_count_now() : () -> i64
    %an2 = llvm.call @append_number(%lc) : (i64) -> i64
    %colp = llvm.mlir.addressof @s_colon : !llvm.ptr
    %acl = llvm.call @append_global(%colp, %c1) : (!llvm.ptr,i64) -> i64
    %col = llvm.call @column_at_cursor() : () -> i64
    %col1 = arith.addi %col, %c1 : i64
    %an3 = llvm.call @append_number(%col1) : (i64) -> i64
    %position_cells = llvm.call @finish_text_span(%position_start, %position_room) : (i64, i64) -> i64
    cf.br ^status_done
  ^status_done:
    %rst2 = llvm.mlir.addressof @esc_reset : !llvm.ptr
    %r4c = llvm.mlir.constant(4 : i64) : i64
    %ar2 = llvm.call @append_global(%rst2, %r4c) : (!llvm.ptr,i64) -> i64
    %advance_status = llvm.call @append_csi(%next_row_csi) : (i64) -> i64
    cf.br ^message

  ^message:
    %message_start = llvm.load %lenp : !llvm.ptr -> i64
    %modep2 = llvm.mlir.addressof @g_mode : !llvm.ptr
    %mode2 = llvm.load %modep2 : !llvm.ptr -> i64
    %iscmd = arith.cmpi eq, %mode2, %c2 : i64
    cf.cond_br %iscmd, ^cmdprompt, ^notcmd
  ^cmdprompt:
    %cmd_cells = llvm.call @render_command_prompt(%message_start, %cols) : (i64,i64) -> i64
    cf.br ^move_prompt_cursor(%cmd_cells : i64)
  ^notcmd:
    %issearch = arith.cmpi eq, %mode2, %c3 : i64
    cf.cond_br %issearch, ^searchprompt, ^plainmsg
  ^searchprompt:
    %search_cells = llvm.call @render_search_prompt(%message_start, %cols) : (i64,i64) -> i64
    cf.br ^move_prompt_cursor(%search_cells : i64)
  ^plainmsg:
    %cfp0 = llvm.mlir.addressof @g_oil_confirm_pending : !llvm.ptr
    %cfv0 = llvm.load %cfp0 : !llvm.ptr -> i64
    %cfon0 = arith.cmpi ne, %cfv0, %c0 : i64
    cf.cond_br %cfon0, ^statmsg, ^trashcheck
  ^trashcheck:
    %tvp = llvm.mlir.addressof @g_trash_view : !llvm.ptr
    %tvv = llvm.load %tvp : !llvm.ptr -> i64
    %tvon = arith.cmpi ne, %tvv, %c0 : i64
    cf.cond_br %tvon, ^trashrow, ^statmsg
  ^trashrow:
    %tcup = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %tcur = llvm.load %tcup : !llvm.ptr -> i64
    %tline = llvm.call @current_line(%tcur) : (i64) -> i64
    %torigin_countp = llvm.mlir.addressof @g_oil_line_origin_count : !llvm.ptr
    %torigin_count = llvm.load %torigin_countp : !llvm.ptr -> i64
    %tvalid = arith.cmpi ult, %tline, %torigin_count : i64
    cf.cond_br %tvalid, ^trashid, ^statmsg
  ^trashid:
    %top = llvm.mlir.addressof @g_oil_line_origin : !llvm.ptr
    %tob = llvm.load %top : !llvm.ptr -> i64
    %tc8 = llvm.mlir.constant(8 : i64) : i64
    %toff = arith.muli %tline, %tc8 : i64
    %taddr = arith.addi %tob, %toff : i64
    %tid = llvm.call @ld64(%taddr) : (i64) -> i64
    %texists = arith.cmpi sge, %tid, %c0 : i64
    cf.cond_br %texists, ^trashmsg, ^statmsg
  ^trashmsg:
    %agp = llvm.mlir.addressof @g_trash_aggregate : !llvm.ptr
    %agv = llvm.load %agp : !llvm.ptr -> i64
    %isagg = arith.cmpi ne, %agv, %c0 : i64
    cf.cond_br %isagg, ^aggmsg, ^remotemsg
  ^remotemsg:
    %rcp = llvm.mlir.addressof @g_trash_return_cwd : !llvm.ptr
    %rc = llvm.load %rcp : !llvm.ptr -> i64
    %rmt = llvm.call @remote_is(%rc) : (i64) -> i64
    %isr = arith.cmpi ne, %rmt, %c0 : i64
    cf.cond_br %isr, ^rsrc(%rc : i64), ^statmsg
  ^rsrc(%rc2: i64):
    %nm0 = llvm.call @oil_name(%tid) : (i64) -> i64
    %bp0 = llvm.mlir.addressof @g_oil_path2 : !llvm.ptr
    %bb0 = llvm.load %bp0 : !llvm.ptr -> i64
    %base0 = llvm.call @remote_source_base(%rc2, %bb0) : (i64,i64) -> i64
    %fp0 = llvm.mlir.addressof @g_oil_fullpath : !llvm.ptr
    %fb0 = llvm.load %fp0 : !llvm.ptr -> i64
    %full0 = llvm.call @path_join(%fb0, %bb0, %nm0) : (i64,i64,i64) -> i64
    cf.br ^srcmsg(%fb0 : i64)
  ^aggmsg:
    %aline = arith.addi %tid, %c1 : i64
    %asrcp0 = llvm.mlir.addressof @g_trash_sources : !llvm.ptr
    %asrcbase = llvm.load %asrcp0 : !llvm.ptr -> i64
    %acoff = llvm.mlir.constant(4096 : i64) : i64
    %aoff = arith.muli %aline, %acoff : i64
    %asrcp = arith.addi %asrcbase, %aoff : i64
    %ab0 = llvm.call @load_byte(%asrcp, %c0) : (i64,i64) -> i64
    %ahas = arith.cmpi ne, %ab0, %c0 : i64
    cf.cond_br %ahas, ^srcmsg(%asrcp : i64), ^statmsg
  ^srcmsg(%spath: i64):
    // Context must not replace an operation result on the same status row.
    %msgp = llvm.mlir.addressof @g_status : !llvm.ptr
    %msg = llvm.load %msgp : !llvm.ptr -> i64
    %msglenp = llvm.mlir.addressof @g_status_len : !llvm.ptr
    %msglen = llvm.load %msglenp : !llvm.ptr -> i64
    %ma = llvm.call @append_output(%msg, %msglen) : (i64, i64) -> i64
    %anymsg = arith.cmpi ne, %msglen, %c0 : i64
    %gap = arith.select %anymsg, %c2, %c0 : i64
    %c8p = llvm.mlir.constant(8 : i64) : i64
    cf.br ^source_detail
  ^source_detail:
    %ga = llvm.call @emit_spaces(%gap) : (i64) -> i64
    %pfp = llvm.mlir.addressof @m_source_prefix : !llvm.ptr
    %apf = llvm.call @append_global(%pfp, %c8p) : (!llvm.ptr,i64) -> i64
    %sl = llvm.call @strlen(%spath) : (i64) -> i64
    %apu = llvm.call @append_output(%spath, %sl) : (i64,i64) -> i64
    cf.br ^cursorpos
  ^statmsg:
    %stp = llvm.mlir.addressof @g_status : !llvm.ptr
    %status = llvm.load %stp : !llvm.ptr -> i64
    %stlp = llvm.mlir.addressof @g_status_len : !llvm.ptr
    %statlen = llvm.load %stlp : !llvm.ptr -> i64
    %asm = llvm.call @append_output(%status, %statlen) : (i64,i64) -> i64
    cf.br ^cursorpos

  ^move_prompt_cursor(%prompt_cells: i64):
    %after_prompt = arith.addi %prompt_cells, %c1 : i64
    %prompt_col = arith.minui %after_prompt, %cols : i64
    %prompt_cup = llvm.call @emit_frame_cursor(%rows, %prompt_col) : (i64,i64) -> i64
    cf.br ^finish

  ^cursorpos:
    %message_cells = llvm.call @finish_text_span(%message_start, %cols) : (i64, i64) -> i64
    cf.cond_br %preview_visible, ^prevcursor, ^doccursor
  ^prevcursor:
    %preview_left = arith.addi %listing_width, %c1 : i64
    %image_span = arith.subi %cols, %preview_left : i64
    %image = llvm.call @term_image_draw(%c0, %preview_left, %image_span, %textrows) : (i64, i64, i64, i64) -> i64
    %pc = llvm.call @render_oil_preview_cursor(%c0, %preview_left) : (i64, i64) -> i64
    cf.br ^finish

  ^doccursor:
    %curp2 = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cursor2 = llvm.load %curp2 : !llvm.ptr -> i64
    %line2 = llvm.call @current_line(%cursor2) : (i64) -> i64
    %cursor_row = llvm.call @fold_visible_row(%line2) : (i64) -> i64
    %crow = arith.subi %cursor_row, %top_row : i64
    %crow1 = arith.addi %crow, %c1 : i64
    %textcol = arith.subi %cursor_col, %coloff : i64
    %prefix_width = arith.addi %gutter, %oil_width : i64
    %doccol = arith.addi %textcol, %prefix_width : i64
    %right = arith.subi %cols, %c1 : i64
    %over = arith.cmpi ugt, %doccol, %right : i64
    %visiblecol = arith.select %over, %right, %doccol : i64
    %ccol = arith.addi %visiblecol, %c1 : i64
    %cup = llvm.call @emit_frame_cursor(%crow1, %ccol) : (i64,i64) -> i64
    cf.br ^finish
  ^finish:
    %fl = llvm.call @finish_render() : () -> i64
    llvm.return %c0 : i64
  }

