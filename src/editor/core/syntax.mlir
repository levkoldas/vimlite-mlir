  llvm.func internal @style_prepare(%pos: i64, %limit: i64) -> i64 {
    %visp = llvm.mlir.addressof @g_visual_span_active : !llvm.ptr
    %vis = llvm.load %visp : !llvm.ptr -> i1
    %search = llvm.call @search_highlighting() : () -> i1
    cf.cond_br %search, ^search, ^syntax(%limit : i64)
  ^search:
    %range = llvm.call @search_highlight_range(%pos) : (i64) -> !llvm.struct<(i64,i64)>
    %start = llvm.extractvalue %range[0] : !llvm.struct<(i64,i64)>
    %end = llvm.extractvalue %range[1] : !llvm.struct<(i64,i64)>
    %before = arith.cmpi ult, %pos, %start : i64
    %before_end = arith.cmpi ult, %pos, %end : i64
    %edge = arith.select %before, %start, %end : i64
    %bound = arith.minui %edge, %limit : i64
    cf.cond_br %before, ^syntax(%bound : i64), ^check_match
  ^check_match:
    %yellow = llvm.mlir.constant(7 : i64) : i64
    cf.cond_br %before_end, ^apply(%yellow, %bound : i64,i64), ^syntax(%limit : i64)
  ^syntax(%stop: i64):
    %zero = llvm.mlir.constant(0 : i64) : i64
    %cp = llvm.mlir.addressof @g_hl_count : !llvm.ptr
    %count = llvm.load %cp : !llvm.ptr -> i64
    %has_syntax = arith.cmpi ne, %count, %zero : i64
    cf.cond_br %has_syntax, ^lookup, ^plain
  ^lookup:
    %span = llvm.call @syntax_style_span(%pos, %stop, %count) : (i64,i64,i64) -> !llvm.struct<(i64,i64)>
    %style = llvm.extractvalue %span[0] : !llvm.struct<(i64,i64)>
    %span_end = llvm.extractvalue %span[1] : !llvm.struct<(i64,i64)>
    cf.br ^apply(%style, %span_end : i64,i64)
  ^plain:
    // With search enabled there may still be a previous match's style to clear.
    cf.cond_br %search, ^apply(%zero, %stop : i64,i64), ^visual_check(%stop : i64)
  ^apply(%color: i64, %next: i64):
    llvm.call @hl_apply(%color) : (i64) -> ()
    cf.br ^visual_check(%next : i64)
  ^visual_check(%bound_out: i64):
    cf.cond_br %vis, ^visual, ^out(%bound_out : i64)
  ^visual:
    %rb = llvm.call @visual_style(%pos, %bound_out) : (i64,i64) -> i64
    cf.br ^out(%rb : i64)
  ^out(%r: i64):
    llvm.return %r : i64
  }

  llvm.func @visual_is_active() -> i64 {
    %ap = llvm.mlir.addressof @g_visual_active : !llvm.ptr
    %v = llvm.load %ap : !llvm.ptr -> i64
    llvm.return %v : i64
  }

  llvm.mlir.global internal @g_visual_span_active(false) : i1
  llvm.mlir.global internal @g_visual_span_start(0 : i64) : i64
  llvm.mlir.global internal @g_visual_span_end(0 : i64) : i64
  llvm.mlir.global internal @g_visual_reversed(false) : i1
  llvm.mlir.global internal constant @esc_reverse_off("\1B[27m") : !llvm.array<5 x i8>

  llvm.func internal @visual_prepare_line(%row: i64, %start: i64, %end: i64, %active_pane: i1) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %active = llvm.call @visual_is_active() : () -> i64
    %on = arith.cmpi ne, %active, %zero : i64
    %selected_pane = arith.andi %on, %active_pane : i1
    cf.cond_br %selected_pane, ^selection, ^idle
  ^selection:
    %bp = llvm.mlir.addressof @g_visual_block : !llvm.ptr
    %block = llvm.load %bp : !llvm.ptr -> i64
    %is_block = arith.cmpi ne, %block, %zero : i64
    cf.cond_br %is_block, ^rectangle, ^linear
  ^rectangle:
    %rect = llvm.call @block_bounds() : () -> !llvm.struct<(i64,i64,i64,i64)>
    %top = llvm.extractvalue %rect[0] : !llvm.struct<(i64,i64,i64,i64)>
    %bottom = llvm.extractvalue %rect[1] : !llvm.struct<(i64,i64,i64,i64)>
    %below = arith.cmpi uge, %row, %top : i64
    %above = arith.cmpi ule, %row, %bottom : i64
    %within = arith.andi %below, %above : i1
    cf.cond_br %within, ^edges, ^span(%end, %end : i64,i64)
  ^edges:
    %left = llvm.extractvalue %rect[2] : !llvm.struct<(i64,i64,i64,i64)>
    %right = llvm.extractvalue %rect[3] : !llvm.struct<(i64,i64,i64,i64)>
    %down = arith.constant false
    %up = arith.constant true
    %a = llvm.call @line_offset_at_column(%row, %left, %down) : (i64,i64,i1) -> i64
    %b = llvm.call @line_offset_at_column(%row, %right, %up) : (i64,i64,i1) -> i64
    cf.br ^span(%a, %b : i64,i64)
  ^linear:
    %ap = llvm.mlir.addressof @g_visual_anchor : !llvm.ptr
    %anchor = llvm.load %ap : !llvm.ptr -> i64
    %cp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cursor = llvm.load %cp : !llvm.ptr -> i64
    %lo = arith.minui %anchor, %cursor : i64
    %hi = arith.maxui %anchor, %cursor : i64
    %lwp = llvm.mlir.addressof @g_visual_linewise : !llvm.ptr
    %lw = llvm.load %lwp : !llvm.ptr -> i64
    %linewise = arith.cmpi ne, %lw, %zero : i64
    cf.cond_br %linewise, ^whole_lines, ^characters
  ^whole_lines:
    %first = llvm.call @current_line(%lo) : (i64) -> i64
    %last = llvm.call @current_line(%hi) : (i64) -> i64
    %after = arith.cmpi uge, %row, %first : i64
    %before = arith.cmpi ule, %row, %last : i64
    %selected = arith.andi %after, %before : i1
    %left_edge = arith.select %selected, %start, %end : i64
    cf.br ^span(%left_edge, %end : i64,i64)
  ^characters:
    %next = llvm.call @visual_char_end(%hi) : (i64) -> i64
    %from = arith.maxui %start, %lo : i64
    %to = arith.minui %end, %next : i64
    cf.br ^span(%from, %to : i64,i64)
  ^span(%from_byte: i64, %to_byte: i64):
    %has_span = arith.cmpi ult, %from_byte, %to_byte : i64
    %sp = llvm.mlir.addressof @g_visual_span_start : !llvm.ptr
    %ep = llvm.mlir.addressof @g_visual_span_end : !llvm.ptr
    llvm.store %from_byte, %sp : i64, !llvm.ptr
    llvm.store %to_byte, %ep : i64, !llvm.ptr
    cf.br ^publish(%has_span : i1)
  ^idle:
    cf.br ^publish(%selected_pane : i1)
  ^publish(%paint: i1):
    %span_active = llvm.mlir.addressof @g_visual_span_active : !llvm.ptr
    llvm.store %paint, %span_active : i1, !llvm.ptr
    llvm.return
  }

  llvm.func internal @visual_style(%pos: i64, %limit: i64) -> i64 {
    %sp = llvm.mlir.addressof @g_visual_span_start : !llvm.ptr
    %ep = llvm.mlir.addressof @g_visual_span_end : !llvm.ptr
    %start = llvm.load %sp : !llvm.ptr -> i64
    %end = llvm.load %ep : !llvm.ptr -> i64
    %before = arith.cmpi ult, %pos, %start : i64
    %in_range = arith.cmpi ult, %pos, %end : i64
    cf.cond_br %in_range, ^clip, ^clear(%limit : i64)
  ^clip:
    %edge = arith.select %before, %start, %end : i64
    %bound = arith.minui %edge, %limit : i64
    cf.cond_br %before, ^clear(%bound : i64), ^reverse
  ^reverse:
    %mark = llvm.mlir.addressof @g_visual_reversed : !llvm.ptr
    %already = llvm.load %mark : !llvm.ptr -> i1
    cf.cond_br %already, ^painted, ^paint
  ^paint:
    %rp = llvm.mlir.addressof @esc_rev : !llvm.ptr
    %four = llvm.mlir.constant(4 : i64) : i64
    %emit = llvm.call @append_global(%rp, %four) : (!llvm.ptr,i64) -> i64
    %yes = arith.constant true
    llvm.store %yes, %mark : i1, !llvm.ptr
    cf.br ^painted
  ^painted:
    llvm.return %bound : i64
  ^clear(%last: i64):
    llvm.call @visual_clear_style() : () -> ()
    llvm.return %last : i64
  }

  llvm.func internal @visual_clear_style() {
    %p = llvm.mlir.addressof @g_visual_reversed : !llvm.ptr
    %on = llvm.load %p : !llvm.ptr -> i1
    cf.cond_br %on, ^clear, ^out
  ^clear:
    %escape = llvm.mlir.addressof @esc_reverse_off : !llvm.ptr
    %five = llvm.mlir.constant(5 : i64) : i64
    %emit = llvm.call @append_global(%escape, %five) : (!llvm.ptr,i64) -> i64
    %off = arith.constant false
    llvm.store %off, %p : i1, !llvm.ptr
    cf.br ^out
  ^out:
    llvm.return
  }


  llvm.func @hl_num_end(%p: i64, %end: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %d0 = llvm.mlir.constant(48 : i64) : i64
    %d9 = llvm.mlir.constant(57 : i64) : i64
    cf.br ^loop(%p : i64)
  ^loop(%q: i64):
    %done = arith.cmpi uge, %q, %end : i64
    cf.cond_br %done, ^out(%q : i64), ^body(%q : i64)
  ^body(%q2: i64):
    %b = llvm.call @load_byte(%q2, %z) : (i64, i64) -> i64
    %ge = arith.cmpi uge, %b, %d0 : i64
    %le = arith.cmpi ule, %b, %d9 : i64
    %digit = arith.andi %ge, %le : i1
    cf.cond_br %digit, ^next(%q2 : i64), ^out(%q2 : i64)
  ^next(%q3: i64):
    %q4 = arith.addi %q3, %one : i64
    cf.br ^loop(%q4 : i64)
  ^out(%r: i64):
    llvm.return %r : i64
  }

  llvm.func internal @search_frame_begin() {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %none = llvm.mlir.constant(-1 : i64) : i64
    %bufp = llvm.mlir.addressof @g_hl_scan_buffer : !llvm.ptr
    llvm.store %none, %bufp : i64, !llvm.ptr
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    %mode = llvm.load %mp : !llvm.ptr -> i64
    %prompt = arith.cmpi eq, %mode, %three : i64
    %ip = llvm.mlir.addressof @g_incsearch : !llvm.ptr
    %inc = llvm.load %ip : !llvm.ptr -> i64
    %preview_on = arith.cmpi ne, %inc, %zero : i64
    %preview = arith.andi %prompt, %preview_on : i1
    cf.cond_br %preview, ^preview_buffer, ^check
  ^preview_buffer:
    %curp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %buf = llvm.load %curp : !llvm.ptr -> i64
    llvm.store %buf, %bufp : i64, !llvm.ptr
    %startp = llvm.mlir.addressof @g_hl_scan_start : !llvm.ptr
    %endp = llvm.mlir.addressof @g_hl_scan_end : !llvm.ptr
    llvm.call @incsearch_preview(%startp, %endp) : (!llvm.ptr,!llvm.ptr) -> ()
    cf.br ^set(%one : i64)
  ^check:
    %hp = llvm.mlir.addressof @g_hlsearch : !llvm.ptr
    %hl = llvm.load %hp : !llvm.ptr -> i64
    %enabled = arith.cmpi ne, %hl, %zero : i64
    %sp = llvm.mlir.addressof @g_hl_search_suppressed : !llvm.ptr
    %suppressed = llvm.load %sp : !llvm.ptr -> i64
    %allowed = arith.cmpi eq, %suppressed, %zero : i64
    %show = arith.andi %enabled, %allowed : i1
    cf.cond_br %show, ^pattern, ^set(%zero : i64)
  ^pattern:
    %lp = llvm.mlir.addressof @g_last_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %len, %zero : i64
    cf.cond_br %empty, ^set(%zero : i64), ^classify
  ^classify:
    %rp = llvm.mlir.addressof @g_search_is_regex : !llvm.ptr
    %rk = llvm.load %rp : !llvm.ptr -> i64
    %regex = arith.cmpi ne, %rk, %zero : i64
    cf.cond_br %regex, ^prepare_regex, ^set(%two : i64)
  ^prepare_regex:
    %compiled = llvm.call @search_prepare_program() : () -> i1
    %kind = arith.select %compiled, %three, %zero : i64
    cf.br ^set(%kind : i64)
  ^set(%state: i64):
    %kp = llvm.mlir.addressof @g_hl_scan_kind : !llvm.ptr
    llvm.store %state, %kp : i64, !llvm.ptr
    llvm.return
  }

  llvm.func internal @search_highlighting() -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %kp = llvm.mlir.addressof @g_hl_scan_kind : !llvm.ptr
    %state = llvm.load %kp : !llvm.ptr -> i64
    %enabled = arith.cmpi ne, %state, %zero : i64
    llvm.return %enabled : i1
  }

  // Keep the next nonempty match while rendering increasing offsets. Restart
  // only for a new frame, a different buffer, or a pane moving backward.
  llvm.func internal @search_highlight_range(%pos: i64) -> !llvm.struct<(i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %none = llvm.mlir.constant(-1 : i64) : i64
    %kp = llvm.mlir.addressof @g_hl_scan_kind : !llvm.ptr
    %kind = llvm.load %kp : !llvm.ptr -> i64
    %preview = arith.cmpi eq, %kind, %one : i64
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %current = llvm.load %cbp : !llvm.ptr -> i64
    %bp = llvm.mlir.addressof @g_hl_scan_buffer : !llvm.ptr
    %buffer = llvm.load %bp : !llvm.ptr -> i64
    %sp = llvm.mlir.addressof @g_hl_scan_start : !llvm.ptr
    %ep = llvm.mlir.addressof @g_hl_scan_end : !llvm.ptr
    %different = arith.cmpi ne, %current, %buffer : i64
    cf.cond_br %preview, ^span, ^cached
  ^span:
    cf.cond_br %different, ^out(%none, %none : i64,i64), ^read_span
  ^read_span:
    %hs = llvm.load %sp : !llvm.ptr -> i64
    %he = llvm.load %ep : !llvm.ptr -> i64
    cf.br ^out(%hs, %he : i64,i64)
  ^cached:
    %qp = llvm.mlir.addressof @g_hl_scan_pos : !llvm.ptr
    %before = llvm.load %qp : !llvm.ptr -> i64
    %backwards = arith.cmpi ult, %pos, %before : i64
    %restart = arith.ori %different, %backwards : i1
    llvm.store %current, %bp : i64, !llvm.ptr
    llvm.store %pos, %qp : i64, !llvm.ptr
    cf.cond_br %restart, ^scan(%zero : i64), ^reuse
  ^reuse:
    %st = llvm.load %sp : !llvm.ptr -> i64
    %en = llvm.load %ep : !llvm.ptr -> i64
    %covered = arith.cmpi ult, %pos, %en : i64
    cf.cond_br %covered, ^out(%st, %en : i64,i64), ^scan(%en : i64)
  ^scan(%from: i64):
    %literal = arith.cmpi eq, %kind, %two : i64
    cf.cond_br %literal, ^literal_scan, ^regex_scan
  ^literal_scan:
    %lastp = llvm.mlir.addressof @g_last_len : !llvm.ptr
    %lastlen = llvm.load %lastp : !llvm.ptr -> i64
    cf.br ^literal_candidate(%from : i64)
  ^literal_candidate(%lit_at: i64):
    %lit_hit = llvm.call @search_literal_from(%lit_at, %lastlen) : (i64,i64) -> i64
    %lit_found = arith.cmpi sge, %lit_hit, %zero : i64
    cf.cond_br %lit_found, ^literal_match, ^store(%none, %none : i64,i64)
  ^literal_match:
    %lit_end = arith.addi %lit_hit, %lastlen : i64
    %lit_relevant = arith.cmpi ugt, %lit_end, %pos : i64
    cf.cond_br %lit_relevant, ^store(%lit_hit, %lit_end : i64,i64), ^literal_candidate(%lit_end : i64)
  ^regex_scan:
    %pp = llvm.mlir.addressof @g_rx_prog : !llvm.ptr
    %prog = llvm.load %pp : !llvm.ptr -> i64
    %cp = llvm.mlir.addressof @g_rx_caps : !llvm.ptr
    %caps = llvm.load %cp : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %mp = llvm.mlir.addressof @g_rx_match_end : !llvm.ptr
    cf.br ^candidate(%from : i64)
  ^candidate(%at: i64):
    %hit = llvm.call @rx_search(%prog, %at, %len, %caps) : (i64,i64,i64,i64) -> i64
    %found = arith.cmpi sge, %hit, %zero : i64
    cf.cond_br %found, ^match, ^store(%none, %none : i64,i64)
  ^match:
    %end = llvm.load %mp : !llvm.ptr -> i64
    %nonempty = arith.cmpi ult, %hit, %end : i64
    %past_pos = arith.cmpi ugt, %end, %pos : i64
    %relevant = arith.andi %nonempty, %past_pos : i1
    cf.cond_br %relevant, ^store(%hit, %end : i64,i64), ^skip_match
  ^skip_match:
    cf.cond_br %nonempty, ^candidate(%end : i64), ^skip_empty
  ^skip_empty:
    %bytes = llvm.call @utf8_len_at(%hit) : (i64) -> i64
    %next = arith.addi %hit, %bytes : i64
    cf.br ^candidate(%next : i64)
  ^store(%start: i64, %stop: i64):
    llvm.store %start, %sp : i64, !llvm.ptr
    llvm.store %stop, %ep : i64, !llvm.ptr
    cf.br ^out(%start, %stop : i64,i64)
  ^out(%first: i64, %last: i64):
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %a = llvm.insertvalue %first, %empty[0] : !llvm.struct<(i64,i64)>
    %pair = llvm.insertvalue %last, %a[1] : !llvm.struct<(i64,i64)>
    llvm.return %pair : !llvm.struct<(i64,i64)>
  }

  // One partition search yields both the current style and its next boundary.
  // The cache stores three i32 values per span: start, exclusive end, style.
  // Sorted and disjoint spans have monotone ends, so a probe only loads one field.
  llvm.func internal @syntax_style_span(%pos: i64, %limit: i64, %count: i64) -> !llvm.struct<(i64,i64)> {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %rec = llvm.mlir.constant(12 : i64) : i64
    %endoff = llvm.mlir.constant(4 : i64) : i64
    %styleoff = llvm.mlir.constant(8 : i64) : i64
    %sp = llvm.mlir.addressof @g_hl_spans : !llvm.ptr
    %base = llvm.load %sp : !llvm.ptr -> i64
    cf.br ^loop(%zero, %count : i64,i64)
  ^loop(%lo: i64, %hi: i64):
    %done = arith.cmpi eq, %lo, %hi : i64
    cf.cond_br %done, ^pick, ^mid
  ^mid:
    %delta = arith.subi %hi, %lo : i64
    %half = arith.shrui %delta, %one : i64
    %idx = arith.addi %lo, %half : i64
    %off = arith.muli %idx, %rec : i64
    %ptr = arith.addi %base, %off : i64
    %ep = arith.addi %ptr, %endoff : i64
    %end = llvm.call @ld32(%ep) : (i64) -> i64
    %past = arith.cmpi uge, %pos, %end : i64
    %next = arith.addi %idx, %one : i64
    %nlo = arith.select %past, %next, %lo : i64
    %nhi = arith.select %past, %hi, %idx : i64
    cf.br ^loop(%nlo, %nhi : i64,i64)
  ^pick:
    %found = arith.cmpi ult, %lo, %count : i64
    cf.cond_br %found, ^entry, ^result(%zero, %limit : i64,i64)
  ^entry:
    %offset = arith.muli %lo, %rec : i64
    %entry = arith.addi %base, %offset : i64
    %first = llvm.call @ld32(%entry) : (i64) -> i64
    %before = arith.cmpi ult, %pos, %first : i64
    %gap_end = arith.minui %first, %limit : i64
    cf.cond_br %before, ^result(%zero, %gap_end : i64,i64), ^hit
  ^hit:
    %lastp = arith.addi %entry, %endoff : i64
    %last = llvm.call @ld32(%lastp) : (i64) -> i64
    %stop = arith.minui %last, %limit : i64
    %colorp = arith.addi %entry, %styleoff : i64
    %color = llvm.call @ld32(%colorp) : (i64) -> i64
    cf.br ^result(%color, %stop : i64,i64)
  ^result(%style: i64, %bound: i64):
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i64)>
    %a = llvm.insertvalue %style, %empty[0] : !llvm.struct<(i64,i64)>
    %pair = llvm.insertvalue %bound, %a[1] : !llvm.struct<(i64,i64)>
    llvm.return %pair : !llvm.struct<(i64,i64)>
  }

  // Only change the attributes owned by this overlay. Visual reverse and
  // diagnostics' underline may still be active on the same cells.
  llvm.func internal @hl_apply(%style: i64) {
    %z = arith.constant 0 : i64
    %five = arith.constant 5 : i64
    %search = arith.constant 7 : i64
    %ap = llvm.mlir.addressof @g_hl_active : !llvm.ptr
    %old = llvm.load %ap : !llvm.ptr -> i64
    %same = arith.cmpi eq, %style, %old : i64
    cf.cond_br %same, ^done, ^change
  ^change:
    %plain = arith.cmpi eq, %style, %z : i64
    %old_bg = arith.cmpi eq, %old, %search : i64
    %new_bg = arith.cmpi eq, %style, %search : i64
    %leaves_fg = arith.ori %plain, %new_bg : i1
    cf.cond_br %old_bg, ^reset_bg, ^check_fg
  ^check_fg:
    %had_fg = arith.cmpi ne, %old, %z : i64
    %clear_fg = arith.andi %had_fg, %leaves_fg : i1
    cf.cond_br %clear_fg, ^reset_fg, ^emit
  ^reset_fg:
    %fg = llvm.mlir.addressof @sgr_default_fg : !llvm.ptr
    cf.br ^reset(%fg : !llvm.ptr)
  ^reset_bg:
    %bg = llvm.mlir.addressof @sgr_default_bg : !llvm.ptr
    cf.br ^reset(%bg : !llvm.ptr)
  ^reset(%escape: !llvm.ptr):
    %reset_len = llvm.call @append_global(%escape, %five) : (!llvm.ptr,i64) -> i64
    cf.br ^emit
  ^emit:
    cf.cond_br %plain, ^store, ^col
  ^col:
    %two = arith.constant 2 : i64
    %three = arith.constant 3 : i64
    %four = arith.constant 4 : i64
    %six = arith.constant 6 : i64
    %shp = llvm.mlir.addressof @s_search_hl : !llvm.ptr
    %sh = llvm.ptrtoint %shp : !llvm.ptr to i64
    %kp = llvm.mlir.addressof @sgr_keyword : !llvm.ptr
    %k = llvm.ptrtoint %kp : !llvm.ptr to i64
    %sp2 = llvm.mlir.addressof @sgr_string : !llvm.ptr
    %s = llvm.ptrtoint %sp2 : !llvm.ptr to i64
    %cp3 = llvm.mlir.addressof @sgr_comment : !llvm.ptr
    %c = llvm.ptrtoint %cp3 : !llvm.ptr to i64
    %np4 = llvm.mlir.addressof @sgr_number : !llvm.ptr
    %n = llvm.ptrtoint %np4 : !llvm.ptr to i64
    %tp5 = llvm.mlir.addressof @sgr_type : !llvm.ptr
    %t = llvm.ptrtoint %tp5 : !llvm.ptr to i64
    %fp6 = llvm.mlir.addressof @sgr_function : !llvm.ptr
    %f = llvm.ptrtoint %fp6 : !llvm.ptr to i64
    %e2 = arith.cmpi eq, %style, %two : i64
    %e3 = arith.cmpi eq, %style, %three : i64
    %e4 = arith.cmpi eq, %style, %four : i64
    %e5 = arith.cmpi eq, %style, %five : i64
    %e6 = arith.cmpi eq, %style, %six : i64
    %v2 = arith.select %e2, %s, %k : i64
    %v3 = arith.select %e3, %c, %v2 : i64
    %v4 = arith.select %e4, %n, %v3 : i64
    %v5 = arith.select %e5, %t, %v4 : i64
    %v6 = arith.select %e6, %f, %v5 : i64
    %v7 = arith.select %new_bg, %sh, %v6 : i64
    %w = llvm.call @append_output(%v7, %five) : (i64, i64) -> i64
    cf.br ^store
  ^store:
    llvm.store %style, %ap : i64, !llvm.ptr
    cf.br ^done
  ^done:
    llvm.return
  }

  llvm.func @hl_reset_line() -> i64 {
    llvm.call @visual_clear_style() : () -> ()
    %z = llvm.mlir.constant(0 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %ap = llvm.mlir.addressof @g_hl_active : !llvm.ptr
    %active = llvm.load %ap : !llvm.ptr -> i64
    %on = arith.cmpi ne, %active, %z : i64
    cf.cond_br %on, ^yes, ^no
  ^yes:
    %rp = llvm.mlir.addressof @esc_reset : !llvm.ptr
    %ri = llvm.ptrtoint %rp : !llvm.ptr to i64
    %rw = llvm.call @append_output(%ri, %four) : (i64, i64) -> i64
    llvm.store %z, %ap : i64, !llvm.ptr
    cf.br ^no
  ^no:
    llvm.return %z : i64
  }


  llvm.mlir.global internal constant @s_grammar_lua("lua\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_grammar_md("md\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_grammar_vim("vim\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_grammar_scm("query\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @s_grammar_py("python\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_grammar_rs("rust\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_grammar_js("javascript\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @s_grammar_ts("typescript\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @s_grammar_tsx("tsx\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_grammar_json("json\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_grammar_sh("bash\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @m_syntax_timeout("Syntax highlighting timed out for this buffer") : !llvm.array<45 x i8>
  llvm.mlir.global internal constant @m_syntax_failed("Syntax highlighting failed") : !llvm.array<26 x i8>
  llvm.mlir.global internal constant @m_syntax_incompatible("Incompatible Tree-sitter grammar") : !llvm.array<32 x i8>
  llvm.mlir.global internal constant @s_lang_jsx("javascriptreact\00") : !llvm.array<16 x i8>
  llvm.mlir.global internal constant @s_lang_tsx("typescriptreact\00") : !llvm.array<16 x i8>

  // Both consumers share one suffix lookup; aliases produce the same grammar key.
  llvm.func internal @file_language(%path: i64, %lsp: i1) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %eight = arith.constant 8 : i64
    %c = llvm.mlir.addressof @s_lang_c : !llvm.ptr
    %c_id = llvm.ptrtoint %c : !llvm.ptr to i64
    %fallback = arith.select %lsp, %c_id, %z : i64
    %len = llvm.call @strlen(%path) : (i64) -> i64
    cf.br ^scan(%len, %z, %z : i64, i64, i64)
  ^scan(%i: i64, %width: i64, %suffix: i64):
    %start = arith.cmpi eq, %i, %z : i64
    cf.cond_br %start, ^out(%fallback : i64), ^byte
  ^byte:
    %j = arith.subi %i, %one : i64
    %b = llvm.call @load_byte(%path, %j) : (i64, i64) -> i64
    cf.switch %b : i64, [
      default: ^check_width,
      46: ^dispatch,
      47: ^out(%fallback : i64)
    ]
  ^check_width:
    %long = arith.cmpi eq, %width, %eight : i64
    cf.cond_br %long, ^out(%fallback : i64), ^pack
  ^pack:
    %shifted = arith.shli %suffix, %eight : i64
    %key = arith.ori %shifted, %b : i64
    %next = arith.addi %width, %one : i64
    cf.br ^scan(%j, %next, %key : i64, i64, i64)
  ^dispatch:
    // Little-endian packed ASCII, so the final eight bytes fit without hashing.
    cf.switch %suffix : i64, [
      default: ^out(%fallback : i64),
      0x63: ^out(%c_id : i64), 0x68: ^out(%c_id : i64), // c, h
      0x61756c: ^lua, // lua
      0x646d: ^md, 0x6e776f646b72616d: ^md, // md, markdown
      0x6d6976: ^vim, 0x6d6373: ^scm, // vim, scm
      0x7970: ^py, 0x7372: ^rs, // py, rs
      0x707063: ^cpp, 0x6363: ^cpp, 0x787863: ^cpp, // cpp, cc, cxx
      0x707068: ^cpp, 0x6868: ^cpp, 0x787868: ^cpp, // hpp, hh, hxx
      0x6f67: ^go, // go
      0x736a: ^js, 0x736a6d: ^js, 0x736a63: ^js, 0x78736a: ^jsx, // js, mjs, cjs, jsx
      0x7374: ^ts, 0x73746d: ^ts, 0x737463: ^ts, 0x787374: ^tsx, // ts, mts, cts, tsx
      0x6e6f736a: ^json, // json
      0x6873: ^sh, 0x68736162: ^sh // sh, bash
    ]
  ^lua:
    %lua_g = llvm.mlir.addressof @s_grammar_lua : !llvm.ptr
    cf.br ^pick(%lua_g, %c : !llvm.ptr, !llvm.ptr)
  ^md:
    %md_g = llvm.mlir.addressof @s_grammar_md : !llvm.ptr
    cf.br ^pick(%md_g, %c : !llvm.ptr, !llvm.ptr)
  ^vim:
    %vim_g = llvm.mlir.addressof @s_grammar_vim : !llvm.ptr
    cf.br ^pick(%vim_g, %c : !llvm.ptr, !llvm.ptr)
  ^scm:
    %scm_g = llvm.mlir.addressof @s_grammar_scm : !llvm.ptr
    cf.br ^pick(%scm_g, %c : !llvm.ptr, !llvm.ptr)
  ^py:
    %py_g = llvm.mlir.addressof @s_grammar_py : !llvm.ptr
    %py_l = llvm.mlir.addressof @s_lang_python : !llvm.ptr
    cf.br ^pick(%py_g, %py_l : !llvm.ptr, !llvm.ptr)
  ^rs:
    %rs_g = llvm.mlir.addressof @s_grammar_rs : !llvm.ptr
    %rs_l = llvm.mlir.addressof @s_lang_rust : !llvm.ptr
    cf.br ^pick(%rs_g, %rs_l : !llvm.ptr, !llvm.ptr)
  ^cpp:
    %cpp_id = llvm.mlir.addressof @s_lang_cpp : !llvm.ptr
    cf.br ^out_ptr(%cpp_id : !llvm.ptr)
  ^go:
    %go_id = llvm.mlir.addressof @s_lang_go : !llvm.ptr
    cf.br ^out_ptr(%go_id : !llvm.ptr)
  ^js:
    %js_g = llvm.mlir.addressof @s_grammar_js : !llvm.ptr
    %js_l = llvm.mlir.addressof @s_lang_js : !llvm.ptr
    cf.br ^pick(%js_g, %js_l : !llvm.ptr, !llvm.ptr)
  ^jsx:
    %jsx_g = llvm.mlir.addressof @s_grammar_js : !llvm.ptr
    %jsx_l = llvm.mlir.addressof @s_lang_jsx : !llvm.ptr
    cf.br ^pick(%jsx_g, %jsx_l : !llvm.ptr, !llvm.ptr)
  ^ts:
    %ts_g = llvm.mlir.addressof @s_grammar_ts : !llvm.ptr
    %ts_l = llvm.mlir.addressof @s_lang_ts : !llvm.ptr
    cf.br ^pick(%ts_g, %ts_l : !llvm.ptr, !llvm.ptr)
  ^tsx:
    %tsx_g = llvm.mlir.addressof @s_grammar_tsx : !llvm.ptr
    %tsx_l = llvm.mlir.addressof @s_lang_tsx : !llvm.ptr
    cf.br ^pick(%tsx_g, %tsx_l : !llvm.ptr, !llvm.ptr)
  ^json:
    %json_g = llvm.mlir.addressof @s_grammar_json : !llvm.ptr
    cf.br ^pick(%json_g, %c : !llvm.ptr, !llvm.ptr)
  ^sh:
    %sh_g = llvm.mlir.addressof @s_grammar_sh : !llvm.ptr
    cf.br ^pick(%sh_g, %c : !llvm.ptr, !llvm.ptr)
  ^pick(%grammar: !llvm.ptr, %language: !llvm.ptr):
    %id = arith.select %lsp, %language, %grammar : !llvm.ptr
    cf.br ^out_ptr(%id : !llvm.ptr)
  ^out_ptr(%ptr: !llvm.ptr):
    %p = llvm.ptrtoint %ptr : !llvm.ptr to i64
    cf.br ^out(%p : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // A cache built with closed folds cannot cover lines newly revealed.
  llvm.func internal @syntax_invalidate_spans() {
    %zero = arith.constant 0 : i64
    %end = llvm.mlir.addressof @g_hl_range_end : !llvm.ptr
    llvm.store %zero, %end : i64, !llvm.ptr
    llvm.return
  }

  // Synchronize Tree-sitter spans for the pane being drawn.
  llvm.func @syntax_sync(%rowoff: i64, %textrows: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %pad = llvm.mlir.constant(4096 : i64) : i64
    %maxdoc = llvm.mlir.constant(4294967295 : i64) : i64
    %sdp = llvm.mlir.addressof @g_syntax_dirty : !llvm.ptr
    %rsp = llvm.mlir.addressof @g_hl_range_start : !llvm.ptr
    %rep = llvm.mlir.addressof @g_hl_range_end : !llvm.ptr
    %timeoutp = llvm.mlir.addressof @g_syntax_timed_out : !llvm.ptr
    %timed_out = llvm.load %timeoutp : !llvm.ptr -> i64
    %disabled = arith.cmpi ne, %timed_out, %z : i64
    cf.cond_br %disabled, ^clear, ^check_oil
  ^check_oil:
    %oap = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oa = llvm.load %oap : !llvm.ptr -> i64
    %isoil = arith.cmpi ne, %oa, %z : i64
    cf.cond_br %isoil, ^clear, ^chkpath
  ^chkpath:
    %pnp = llvm.mlir.addressof @g_path_nonempty : !llvm.ptr
    %pn = llvm.load %pnp : !llvm.ptr -> i64
    %noname = arith.cmpi eq, %pn, %z : i64
    cf.cond_br %noname, ^clear, ^chkdoc
  ^chkdoc:
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dl = llvm.load %dlp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %dl, %z : i64
    %too_large = arith.cmpi ugt, %dl, %maxdoc : i64
    %skip = arith.ori %empty, %too_large : i1
    cf.cond_br %skip, ^clear, ^chkext
  ^chkext:
    %pp = llvm.mlir.addressof @g_path : !llvm.ptr
    %path = llvm.load %pp : !llvm.ptr -> i64
    %syntax_language = arith.constant false
    %ext = llvm.call @file_language(%path, %syntax_language) : (i64, i1) -> i64
    %hasext = arith.cmpi ne, %ext, %z : i64
    cf.cond_br %hasext, ^viewport, ^clear

  ^viewport:
    %lc = llvm.call @line_count_now() : () -> i64
    %lastln = arith.subi %lc, %one : i64
    %top_line = arith.minui %rowoff, %lastln : i64
    %top_row = llvm.call @fold_visible_row(%top_line) : (i64) -> i64
    %sline = llvm.call @fold_visible_line(%top_row) : (i64) -> i64
    %vis_s = llvm.call @line_start(%sline) : (i64) -> i64
    // End after the last rendered physical line, not after any fold whose
    // header happens to be that line or the next. Byte padding is applied later.
    %rows = arith.maxui %textrows, %one : i64
    %last_row = arith.addi %top_row, %rows : i64
    %last_row_index = arith.subi %last_row, %one : i64
    %last_line = llvm.call @fold_visible_line(%last_row_index) : (i64) -> i64
    %eline1 = arith.addi %last_line, %one : i64
    %e_in = arith.cmpi ult, %eline1, %lc : i64
    cf.cond_br %e_in, ^vis_mid, ^vis_ready(%dl : i64)
  ^vis_mid:
    %ve = llvm.call @line_start(%eline1) : (i64) -> i64
    cf.br ^vis_ready(%ve : i64)
  ^vis_ready(%vis_e: i64):
    %dirty = llvm.load %sdp : !llvm.ptr -> i64
    %isdirty = arith.cmpi ne, %dirty, %z : i64
    cf.cond_br %isdirty, ^work, ^check_cache
  ^check_cache:
    %cs = llvm.load %rsp : !llvm.ptr -> i64
    %ce = llvm.load %rep : !llvm.ptr -> i64
    %valid_cache = arith.cmpi ugt, %ce, %cs : i64
    %cov1 = arith.cmpi ule, %cs, %vis_s : i64
    %cov2 = arith.cmpi uge, %ce, %vis_e : i64
    %cov = arith.andi %cov1, %cov2 : i1
    %hit = arith.andi %valid_cache, %cov : i1
    cf.cond_br %hit, ^done, ^work

  ^work:
    // The span cache is per buffer, and the native backend owns the most
    // recently used tree. Only a cache miss needs to visit that tree.
    %now = llvm.call @monotonic_millis() : () -> i64
    %bad_clock = arith.cmpi slt, %now, %z : i64
    %budget = arith.constant 2000 : i64
    %deadline = arith.addi %now, %budget : i64
    cf.cond_br %bad_clock, ^failure, ^collect
  ^collect:
    // Pad viewport range by +/- 4096 bytes so small scrolls hit cache.
    %gtpad = arith.cmpi ugt, %vis_s, %pad : i64
    %vsp = arith.subi %vis_s, %pad : i64
    %qs = arith.select %gtpad, %vsp, %z : i64
    %vep = arith.addi %vis_e, %pad : i64
    %over = arith.cmpi ugt, %vep, %dl : i64
    %qe = arith.select %over, %dl, %vep : i64
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %cb = llvm.load %cbp : !llvm.ptr -> i64
    %from = arith.trunci %qs : i64 to i32
    %to = arith.trunci %qe : i64 to i32
    %len = arith.trunci %dl : i64 to i32
    %status = llvm.call @syntax_tree_sync(%ext, %cb, %isdirty, %len, %from, %to, %deadline) : (i64,i64,i1,i32,i32,i32,i64) -> i64
    cf.switch %status : i64, [
      default: ^failure,
      0: ^cache,
      -110: ^timeout,
      -22: ^incompatible
    ]
  ^cache:
    llvm.store %qs, %rsp : i64, !llvm.ptr
    llvm.store %z, %sdp : i64, !llvm.ptr
    llvm.store %qe, %rep : i64, !llvm.ptr
    cf.br ^done
  ^timeout:
    llvm.store %one, %timeoutp : i64, !llvm.ptr
    %st = llvm.call @syntax_stop() : () -> i64
    %timeout_msg = llvm.mlir.addressof @m_syntax_timeout : !llvm.ptr
    %timeout_len = arith.constant 45 : i64
    cf.br ^report(%timeout_msg, %timeout_len : !llvm.ptr,i64)
  ^incompatible:
    %abi_msg = llvm.mlir.addressof @m_syntax_incompatible : !llvm.ptr
    %abi_len = arith.constant 32 : i64
    cf.br ^report(%abi_msg, %abi_len : !llvm.ptr,i64)
  ^failure:
    %failure_msg = llvm.mlir.addressof @m_syntax_failed : !llvm.ptr
    %failure_len = arith.constant 26 : i64
    cf.br ^report(%failure_msg, %failure_len : !llvm.ptr,i64)
  ^report(%message: !llvm.ptr, %size: i64):
    %shown = llvm.call @set_status_global(%message, %size) : (!llvm.ptr,i64) -> i64
    cf.br ^clear
  ^clear:
    %hcp = llvm.mlir.addressof @g_hl_count : !llvm.ptr
    llvm.store %z, %hcp : i64, !llvm.ptr
    llvm.store %z, %sdp : i64, !llvm.ptr
    llvm.store %z, %rsp : i64, !llvm.ptr
    llvm.store %z, %rep : i64, !llvm.ptr
    cf.br ^done
  ^done:
    llvm.return %z : i64
  }

  llvm.mlir.global internal @sgr_keyword("\1B[34m") : !llvm.array<5 x i8>
  llvm.mlir.global internal @sgr_string("\1B[32m") : !llvm.array<5 x i8>
  llvm.mlir.global internal @sgr_comment("\1B[90m") : !llvm.array<5 x i8>
  llvm.mlir.global internal @sgr_number("\1B[33m") : !llvm.array<5 x i8>
  llvm.mlir.global internal @sgr_type("\1B[36m") : !llvm.array<5 x i8>
  llvm.mlir.global internal @sgr_function("\1B[35m") : !llvm.array<5 x i8>
  llvm.mlir.global internal @sgr_error("\1B[4m") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @sgr_default_fg("\1B[39m") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @sgr_default_bg("\1B[49m") : !llvm.array<5 x i8>

  llvm.mlir.global internal constant @s_lang_c("c\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @s_uri_pre("file://\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_def_kind("DEF \00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @s_hover_kind("HOVER \00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_comp_kind("COMP \00") : !llvm.array<6 x i8>

  llvm.mlir.global internal constant @s_def_status("LSP: definition") : !llvm.array<15 x i8>


  llvm.mlir.global internal @g_ignorecase(0 : i64) : i64

  llvm.mlir.global internal @g_out_len(0 : i64) : i64
  llvm.mlir.global internal @g_out_cap(0 : i64) : i64

  llvm.mlir.global internal @g_mode(0 : i64) : i64
  llvm.mlir.global internal @g_dirty(0 : i64) : i64
  llvm.mlir.global internal @g_quit(0 : i64) : i64
  llvm.mlir.global internal @g_rowoff(0 : i64) : i64
  llvm.mlir.global internal @g_coloff(0 : i64) : i64
  llvm.mlir.global internal @g_rows(24 : i64) : i64
  llvm.mlir.global internal @g_cols(80 : i64) : i64
  llvm.mlir.global internal @g_status_len(0 : i64) : i64
  llvm.mlir.global internal @g_path_nonempty(0 : i64) : i64

  llvm.mlir.global internal @g_cmd_len(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_return(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_hist(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_hist_cap(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_hist_count(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_hist_next(0 : i64) : i64
  llvm.mlir.global internal @g_hist_age(0 : i64) : i64
  llvm.mlir.global internal @g_hist_draft(0 : i64) : i64
  llvm.mlir.global internal @g_hist_draft_cap(0 : i64) : i64
  llvm.mlir.global internal @g_hist_draft_len(0 : i64) : i64
  llvm.mlir.global internal constant @m_prompt_history_memory("Could not allocate prompt history") : !llvm.array<33 x i8>
  llvm.mlir.global internal constant @s_number("number\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_nonumber("nonumber\00") : !llvm.array<9 x i8>
  llvm.mlir.global internal constant @s_relativenumber("relativenumber\00") : !llvm.array<15 x i8>
  llvm.mlir.global internal constant @s_norelativenumber("norelativenumber\00") : !llvm.array<17 x i8>
  llvm.mlir.global internal constant @s_ignorecase("ignorecase\00") : !llvm.array<11 x i8>
  llvm.mlir.global internal constant @s_noignorecase("noignorecase\00") : !llvm.array<13 x i8>
  llvm.mlir.global internal constant @cmd_e("e\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @cmd_edit("edit\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @cmd_w("w\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @cmd_q("q\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @cmd_qq("q!\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @cmd_oil("Oil\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal @g_search_len(0 : i64) : i64
  llvm.mlir.global internal @g_last_len(0 : i64) : i64
  llvm.mlir.global internal @g_search_dir(0 : i64) : i64
  llvm.mlir.global internal @g_search_prompt_dir(0 : i64) : i64
  llvm.mlir.global internal @g_search_prompt_count(1 : i64) : i64
  llvm.mlir.global internal @g_search_is_regex(0 : i64) : i64
  llvm.mlir.global internal @g_search_hist(0 : i64) : i64
  llvm.mlir.global internal @g_search_hist_cap(0 : i64) : i64
  llvm.mlir.global internal @g_search_hist_count(0 : i64) : i64
  llvm.mlir.global internal @g_search_hist_next(0 : i64) : i64

  llvm.mlir.global internal @g_in_pos(0 : i64) : i64
  llvm.mlir.global internal @g_in_len(0 : i64) : i64
  llvm.mlir.global internal @g_pending(0 : i64) : i64
  llvm.mlir.global internal @g_pending_key(0 : i64) : i64

// ---------------------------------------------------------------------------
// Terminal integration state.  caps is what the terminal advertised, enabled
// is what we actually turned on.  All event payloads are published in globals
// because read_key() returns a single i64 sentinel.
// ---------------------------------------------------------------------------
  llvm.mlir.global internal @g_term_caps(0 : i64) : i64
  llvm.mlir.global internal @g_term_disabled(0 : i64) : i64
  llvm.mlir.global internal @g_term_enabled(0 : i64) : i64
  llvm.mlir.global internal @g_focused(1 : i64) : i64
  llvm.mlir.global internal @g_force_render(0 : i64) : i64
  llvm.mlir.global internal @g_sync_active(0 : i64) : i64
  llvm.mlir.global internal @g_pointer_shape(0 : i64) : i64
  llvm.mlir.global internal @g_notify_hash(0 : i64) : i64
  llvm.mlir.global internal @g_notify_len(0 : i64) : i64
  llvm.mlir.global internal @g_status_path_start(0 : i64) : i64
  llvm.mlir.global internal @g_status_path_end(0 : i64) : i64

  llvm.mlir.global internal @g_paste_buf(0 : i64) : i64
  llvm.mlir.global internal @g_paste_cap(0 : i64) : i64

  llvm.mlir.global internal @g_mouse_buttons(0 : i64) : i64
  llvm.mlir.global internal @g_mouse_cx(0 : i64) : i64
  llvm.mlir.global internal @g_mouse_cy(0 : i64) : i64
  llvm.mlir.global internal @g_mouse_press(0 : i64) : i64

  llvm.mlir.global internal @g_kb_flags(0 : i64) : i64
  llvm.mlir.global internal @g_key_mod(1 : i64) : i64
  llvm.mlir.global internal @g_key_event(1 : i64) : i64
  llvm.mlir.global internal @g_key_value(0 : i64) : i64
  llvm.mlir.global internal @g_key_text_len(0 : i64) : i64
  llvm.mlir.global internal @g_key_buf(0 : i64) : i64
  llvm.mlir.global internal @g_key_buf_cap(0 : i64) : i64

  llvm.mlir.global internal @g_query_buf(0 : i64) : i64
  llvm.mlir.global internal @g_query_cap(0 : i64) : i64
  llvm.mlir.global internal @g_query_len(0 : i64) : i64
  llvm.mlir.global internal @g_query_pos(0 : i64) : i64
  llvm.mlir.global internal @g_query_raw(0 : i64) : i64
  llvm.mlir.global internal @g_query_raw_cap(0 : i64) : i64

  llvm.mlir.global internal @g_link_active(0 : i64) : i64
  llvm.mlir.global internal @g_link_start(0 : i64) : i64
  llvm.mlir.global internal @g_link_end(0 : i64) : i64

  llvm.mlir.global internal @g_title_buf(0 : i64) : i64
  llvm.mlir.global internal @g_title_buf_cap(0 : i64) : i64
  llvm.mlir.global internal @g_title_len(-1 : i64) : i64
  llvm.mlir.global internal @g_term_parse_pos(0 : i64) : i64
  llvm.mlir.global internal @g_csi_buf(0 : i64) : i64
  llvm.mlir.global internal @g_csi_cap(0 : i64) : i64

  llvm.mlir.global internal @g_prefix(0 : i64) : i64
  llvm.mlir.global internal @g_sigset(0 : i64) : i64
  llvm.mlir.global internal @g_count(0 : i64) : i64
  llvm.mlir.global internal @g_op(0 : i64) : i64
  llvm.mlir.global internal @g_op_kind(0 : i64) : i64
  llvm.mlir.global internal @g_op_start(0 : i64) : i64
  llvm.mlir.global internal @g_op_end(0 : i64) : i64
  llvm.mlir.global internal @g_incsearch(0 : i64) : i64
  llvm.mlir.global internal @g_hlsearch(0 : i64) : i64
  llvm.mlir.global internal @g_expandtab(0 : i64) : i64
  llvm.mlir.global internal @g_tabstop(8 : i64) : i64
  llvm.mlir.global internal @g_shiftwidth(8 : i64) : i64
  llvm.mlir.global internal @g_visual_block(0 : i64) : i64
  llvm.mlir.global internal @g_block_insert(0 : i64) : i64
  llvm.mlir.global internal @g_block_insert_after(0 : i64) : i64
  llvm.mlir.global internal @g_block_first_line(0 : i64) : i64
  llvm.mlir.global internal @g_block_last_line(0 : i64) : i64
  llvm.mlir.global internal @g_search_restore(0 : i64) : i64
  llvm.mlir.global internal @g_search_restore_cap(0 : i64) : i64
  llvm.mlir.global internal @g_search_restore_len(0 : i64) : i64
  llvm.mlir.global internal @g_rx_prog(0 : i64) : i64
  llvm.mlir.global internal @g_rx_prog_cap(0 : i64) : i64
  llvm.mlir.global internal @g_rx_prog_len(0 : i64) : i64
  llvm.mlir.global internal @g_rx_search_program(0 : i64) : i64
  llvm.mlir.global internal @g_hl_search_suppressed(0 : i64) : i64
  llvm.mlir.global internal @g_hl_scan_kind(0 : i64) : i64
  llvm.mlir.global internal @g_hl_scan_buffer(-1 : i64) : i64
  llvm.mlir.global internal @g_hl_scan_pos(0 : i64) : i64
  llvm.mlir.global internal @g_hl_scan_start(0 : i64) : i64
  llvm.mlir.global internal @g_hl_scan_end(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_out(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_out_cap(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_argv_str(0 : i64) : i64
  llvm.mlir.global internal @g_cmd_argv_str_cap(0 : i64) : i64
  llvm.mlir.global internal @g_qf_positions(0 : i64) : i64
  llvm.mlir.global internal @g_qf_positions_cap(0 : i64) : i64
  llvm.mlir.global internal @g_qf_positions_count(0 : i64) : i64
  llvm.mlir.global internal @g_rx_classes(0 : i64) : i64
  llvm.mlir.global internal @g_rx_classes_cap(0 : i64) : i64
  llvm.mlir.global internal @g_rx_caps(0 : i64) : i64
  llvm.mlir.global internal @g_rx_caps_cap(0 : i64) : i64
  llvm.mlir.global internal @g_rx_match_start(-1 : i64) : i64
  llvm.mlir.global internal @g_rx_match_end(-1 : i64) : i64
  llvm.mlir.global internal @g_folds(0 : i64) : i64
  llvm.mlir.global internal @g_folds_cap(0 : i64) : i64
  llvm.mlir.global internal @g_fold_count(0 : i64) : i64
  llvm.mlir.global internal @g_sub_out(0 : i64) : i64
  llvm.mlir.global internal @g_sub_out_cap(0 : i64) : i64
  llvm.mlir.global internal @g_sub_out_len(0 : i64) : i64
  llvm.mlir.global internal @g_find_target(0 : i64) : i64
  llvm.mlir.global internal @g_find_back(0 : i64) : i64
  llvm.mlir.global internal @g_find_till(0 : i64) : i64
  llvm.mlir.global internal @g_rx_pat(0 : i64) : i64
  llvm.mlir.global internal @g_rx_pat_len(0 : i64) : i64
  llvm.mlir.global internal @g_rx_pos(0 : i64) : i64
  llvm.mlir.global internal @g_rx_err(0 : i64) : i64
  llvm.mlir.global internal @g_rx_group(0 : i64) : i64
  llvm.mlir.global internal @g_rx_class_count(0 : i64) : i64
  llvm.mlir.global internal @g_rx_alt(0 : i64) : i64
  llvm.mlir.global internal @g_rx_parse_depth(0 : i64) : i64
  llvm.mlir.global internal @g_rx_alt_cap(0 : i64) : i64
  llvm.mlir.global internal @g_rx_repeat_positions(0 : i64) : i64
  llvm.mlir.global internal @g_rx_repeat_cap(0 : i64) : i64
  llvm.mlir.global internal @g_rx_alt_end(0 : i64) : i64
  llvm.mlir.global internal @g_rx_num_end(0 : i64) : i64
  llvm.mlir.global internal @g_replace(0 : i64) : i64
  llvm.mlir.global internal @g_insert_group(0 : i64) : i64

