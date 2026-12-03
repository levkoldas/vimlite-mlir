// ---------------------------------------------------------------------------
// Real Vim windows, binary split trees, tabpages, and multi-window rendering
// ---------------------------------------------------------------------------
  llvm.mlir.global internal constant @m_window_limit("Too many windows") : !llvm.array<16 x i8>
  llvm.mlir.global internal constant @m_tab_limit("Too many tabs") : !llvm.array<13 x i8>
  llvm.mlir.global internal constant @m_last_window("Cannot close last window") : !llvm.array<24 x i8>

  // Preview consumes part of the active Oil pane, not terminal-wide columns.
  llvm.func @render_preview_listing_width(%width: i64, %textrows: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %oap = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oil = llvm.load %oap : !llvm.ptr -> i64
    %pvp = llvm.mlir.addressof @g_oil_preview_active : !llvm.ptr
    %preview = llvm.load %pvp : !llvm.ptr -> i64
    %is_oil = arith.cmpi ne, %oil, %z : i64
    %preview_on = arith.cmpi ne, %preview, %z : i64
    %has_rows = arith.cmpi ne, %textrows, %z : i64
    %enabled = arith.andi %is_oil, %preview_on : i1
    %visible = arith.andi %enabled, %has_rows : i1
    cf.cond_br %visible, ^split, ^full
  ^split:
    %lw = llvm.call @oil_preview_left_width(%width) : (i64) -> i64
    llvm.return %lw : i64
  ^full:
    llvm.return %width : i64
  }

  llvm.func @render_oil_preview_row(%row: i64, %width: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %barp = llvm.mlir.addressof @s_bar : !llvm.ptr
    %bar = llvm.call @append_global(%barp, %one) : (!llvm.ptr, i64) -> i64
    %rp = llvm.mlir.addressof @g_oil_preview_rowoff : !llvm.ptr
    %ro = llvm.load %rp : !llvm.ptr -> i64
    %idx = arith.addi %ro, %row : i64
    %rendered = llvm.call @render_preview_line(%idx, %width) : (i64, i64) -> i64
    llvm.return %rendered : i64
  }

  llvm.func @render_oil_preview_cursor(%top: i64, %left: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %cp = llvm.mlir.addressof @g_oil_preview_cursor : !llvm.ptr
    %cursor = llvm.load %cp : !llvm.ptr -> i64
    %rp = llvm.mlir.addressof @g_oil_preview_rowoff : !llvm.ptr
    %rowoff = llvm.load %rp : !llvm.ptr -> i64
    %delta = arith.subi %cursor, %rowoff : i64
    %y = arith.addi %top, %delta : i64
    %row = arith.addi %y, %one : i64
    %col = arith.addi %left, %one : i64
    %cup = llvm.call @emit_frame_cursor(%row, %col) : (i64,i64) -> i64
    llvm.return %cup : i64
  }

// ---------------------------------------------------------------------------
// Struct accessors: Window (128B, max 64), Node (64B, max 128), Tab (64B, max 32)
// ---------------------------------------------------------------------------
// Window offsets:
//   0: active    8: buf_idx   16: cursor   24: rowoff   32: coloff
//   40: top      48: left     56: height   64: width    72: tab_idx
//   80: node_idx 88: alt_buf 96: goal_col 104: goal_cursor_plus_one
//   112: goal_edit_version     120: goal_tabstop
  llvm.func @win_addr(%idx: i64) -> i64 {
    %stride = llvm.mlir.constant(128 : i64) : i64
    %wp = llvm.mlir.addressof @g_wins : !llvm.ptr
    %base = llvm.load %wp : !llvm.ptr -> i64
    %off = arith.muli %idx, %stride : i64
    %addr = arith.addi %base, %off : i64
    llvm.return %addr : i64
  }

  llvm.func @win_get(%idx: i64, %off: i64) -> i64 {
    %base = llvm.call @win_addr(%idx) : (i64) -> i64
    %a = arith.addi %base, %off : i64
    %v = llvm.call @ld64(%a) : (i64) -> i64
    llvm.return %v : i64
  }

  llvm.func @win_set(%idx: i64, %off: i64, %val: i64) -> i64 {
    %base = llvm.call @win_addr(%idx) : (i64) -> i64
    %a = arith.addi %base, %off : i64
    %v = llvm.call @st64(%a, %val) : (i64, i64) -> i64
    llvm.return %v : i64
  }

// Node offsets:
//   0: active   8: kind (0=leaf,1=vsplit,2=hsplit)   16: win_idx
//   24: left    32: right                             40: parent
//   48: extra_min_height                              56: extra_min_width
  llvm.func @node_addr(%idx: i64) -> i64 {
    %stride = llvm.mlir.constant(64 : i64) : i64
    %np = llvm.mlir.addressof @g_nodes : !llvm.ptr
    %base = llvm.load %np : !llvm.ptr -> i64
    %off = arith.muli %idx, %stride : i64
    %addr = arith.addi %base, %off : i64
    llvm.return %addr : i64
  }

  llvm.func @node_get(%idx: i64, %off: i64) -> i64 {
    %base = llvm.call @node_addr(%idx) : (i64) -> i64
    %a = arith.addi %base, %off : i64
    %v = llvm.call @ld64(%a) : (i64) -> i64
    llvm.return %v : i64
  }

  llvm.func @node_set(%idx: i64, %off: i64, %val: i64) -> i64 {
    %base = llvm.call @node_addr(%idx) : (i64) -> i64
    %a = arith.addi %base, %off : i64
    %v = llvm.call @st64(%a, %val) : (i64, i64) -> i64
    llvm.return %v : i64
  }

// Tab offsets:
//   0: active   8: root_node   16: active_win   24: win_count
//   32: owned Oil working-directory override (0 when unset)
  llvm.func @tab_addr(%idx: i64) -> i64 {
    %stride = llvm.mlir.constant(64 : i64) : i64
    %tp = llvm.mlir.addressof @g_tabs : !llvm.ptr
    %base = llvm.load %tp : !llvm.ptr -> i64
    %off = arith.muli %idx, %stride : i64
    %addr = arith.addi %base, %off : i64
    llvm.return %addr : i64
  }

  llvm.func @tab_get(%idx: i64, %off: i64) -> i64 {
    %base = llvm.call @tab_addr(%idx) : (i64) -> i64
    %a = arith.addi %base, %off : i64
    %v = llvm.call @ld64(%a) : (i64) -> i64
    llvm.return %v : i64
  }

  llvm.func @tab_set(%idx: i64, %off: i64, %val: i64) -> i64 {
    %base = llvm.call @tab_addr(%idx) : (i64) -> i64
    %a = arith.addi %base, %off : i64
    %v = llvm.call @st64(%a, %val) : (i64, i64) -> i64
    llvm.return %v : i64
  }

  llvm.func internal @tab_oil_cwd() -> i64 {
    %cwd_field = llvm.mlir.constant(32 : i64) : i64
    %tp = llvm.mlir.addressof @g_cur_tab : !llvm.ptr
    %tab = llvm.load %tp : !llvm.ptr -> i64
    %cwd = llvm.call @tab_get(%tab, %cwd_field) : (i64, i64) -> i64
    llvm.return %cwd : i64
  }

  llvm.func internal @tab_set_oil_cwd(%cwd: i64) -> i1 {
    %cwd_field = llvm.mlir.constant(32 : i64) : i64
    %src = llvm.inttoptr %cwd : i64 to !llvm.ptr
    %copy = llvm.call @strdup(%src) : (!llvm.ptr) -> !llvm.ptr
    %null = llvm.mlir.zero : !llvm.ptr
    %copied = llvm.icmp "ne" %copy, %null : !llvm.ptr
    cf.cond_br %copied, ^replace, ^out
  ^replace:
    %tp = llvm.mlir.addressof @g_cur_tab : !llvm.ptr
    %tab = llvm.load %tp : !llvm.ptr -> i64
    %old = llvm.call @tab_get(%tab, %cwd_field) : (i64, i64) -> i64
    %owned = llvm.ptrtoint %copy : !llvm.ptr to i64
    %saved = llvm.call @tab_set(%tab, %cwd_field, %owned) : (i64, i64, i64) -> i64
    %previous = llvm.inttoptr %old : i64 to !llvm.ptr
    llvm.call @free(%previous) : (!llvm.ptr) -> ()
    cf.br ^out
  ^out:
    llvm.return %copied : i1
  }

  llvm.func @win_alloc() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %max = llvm.mlir.constant(64 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %c88 = llvm.mlir.constant(88 : i64) : i64
    cf.br ^loop(%z : i64)
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %max : i64
    cf.cond_br %done, ^fail, ^chk(%i : i64)
  ^chk(%i2: i64):
    %a = llvm.call @win_get(%i2, %z) : (i64, i64) -> i64
    %free = arith.cmpi eq, %a, %z : i64
    %ni = arith.addi %i2, %one : i64
    cf.cond_br %free, ^init(%i2 : i64), ^loop(%ni : i64)
  ^init(%slot: i64):
    %addr = llvm.call @win_addr(%slot) : (i64) -> i64
    %clr = llvm.call @memset(%addr, %z, %c128) : (i64, i64, i64) -> i64
    %s0 = llvm.call @win_set(%slot, %z, %one) : (i64, i64, i64) -> i64
    %s1 = llvm.call @win_set(%slot, %c88, %m1) : (i64, i64, i64) -> i64
    llvm.return %slot : i64
  ^fail:
    %msg = llvm.mlir.addressof @m_window_limit : !llvm.ptr
    %len = llvm.mlir.constant(16 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr, i64) -> i64
    llvm.return %m1 : i64
  }

  llvm.func @node_alloc() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %max = llvm.mlir.constant(128 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    cf.br ^loop(%z : i64)
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %max : i64
    cf.cond_br %done, ^fail, ^chk(%i : i64)
  ^chk(%i2: i64):
    %a = llvm.call @node_get(%i2, %z) : (i64, i64) -> i64
    %free = arith.cmpi eq, %a, %z : i64
    %ni = arith.addi %i2, %one : i64
    cf.cond_br %free, ^init(%i2 : i64), ^loop(%ni : i64)
  ^init(%slot: i64):
    %addr = llvm.call @node_addr(%slot) : (i64) -> i64
    %clr = llvm.call @memset(%addr, %z, %c64) : (i64, i64, i64) -> i64
    %s0 = llvm.call @node_set(%slot, %z, %one) : (i64, i64, i64) -> i64
    %s1 = llvm.call @node_set(%slot, %c40, %m1) : (i64, i64, i64) -> i64
    llvm.return %slot : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func @tab_alloc() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %max = llvm.mlir.constant(32 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    cf.br ^loop(%z : i64)
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %max : i64
    cf.cond_br %done, ^fail, ^chk(%i : i64)
  ^chk(%i2: i64):
    %a = llvm.call @tab_get(%i2, %z) : (i64, i64) -> i64
    %free = arith.cmpi eq, %a, %z : i64
    %ni = arith.addi %i2, %one : i64
    cf.cond_br %free, ^init(%i2 : i64), ^loop(%ni : i64)
  ^init(%slot: i64):
    %addr = llvm.call @tab_addr(%slot) : (i64) -> i64
    %clr = llvm.call @memset(%addr, %z, %c64) : (i64, i64, i64) -> i64
    %s0 = llvm.call @tab_set(%slot, %z, %one) : (i64, i64, i64) -> i64
    llvm.return %slot : i64
  ^fail:
    %msg = llvm.mlir.addressof @m_tab_limit : !llvm.ptr
    %len = llvm.mlir.constant(13 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr, i64) -> i64
    llvm.return %m1 : i64
  }

  // Save current window's cursor/rowoff/coloff.
  llvm.func @win_save_active() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %cw = llvm.load %cwp : !llvm.ptr -> i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %rop = llvm.mlir.addressof @g_rowoff : !llvm.ptr
    %ro = llvm.load %rop : !llvm.ptr -> i64
    %cop = llvm.mlir.addressof @g_coloff : !llvm.ptr
    %co = llvm.load %cop : !llvm.ptr -> i64
    %s1 = llvm.call @win_set(%cw, %c16, %cur) : (i64, i64, i64) -> i64
    %s2 = llvm.call @win_set(%cw, %c24, %ro) : (i64, i64, i64) -> i64
    %s3 = llvm.call @win_set(%cw, %c32, %co) : (i64, i64, i64) -> i64
    llvm.return %z : i64
  }

  // New views inherit the source history and alternate buffer, but only a
  // split without a path continues the source's in-progress vertical motion.
  llvm.func internal @win_init_child_view(%w: i64, %buf: i64, %clone_goal: i1) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c88 = llvm.mlir.constant(88 : i64) : i64
    %c96 = llvm.mlir.constant(96 : i64) : i64
    %c104 = llvm.mlir.constant(104 : i64) : i64
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %cw = llvm.load %cwp : !llvm.ptr -> i64
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %cb = llvm.load %cbp : !llvm.ptr -> i64
    %svb = llvm.call @buf_save_active() : () -> i64
    %svw = llvm.call @win_save_active() : () -> i64
    llvm.call @jump_copy_to_window(%w) : (i64) -> ()
    %view = llvm.call @win_init_buffer_view(%w, %buf) : (i64, i64) -> i64
    %nr = llvm.call @buf_get(%cb, %c16) : (i64, i64) -> i64
    %old_alt = llvm.call @win_get(%cw, %c88) : (i64, i64) -> i64
    %same_buf = arith.cmpi eq, %buf, %cb : i64
    %alt = arith.select %same_buf, %old_alt, %nr : i64
    %saved = llvm.call @win_set(%w, %c88, %alt) : (i64, i64, i64) -> i64
    cf.cond_br %clone_goal, ^check_goal, ^out
  ^check_goal:
    %landing = llvm.call @win_get(%cw, %c104) : (i64, i64) -> i64
    %has_goal = arith.cmpi ne, %landing, %zero : i64
    cf.cond_br %has_goal, ^copy_goal, ^out
  ^copy_goal:
    %source = llvm.call @win_addr(%cw) : (i64) -> i64
    %target = llvm.call @win_addr(%w) : (i64) -> i64
    %source_goal = arith.addi %source, %c96 : i64
    %target_goal = arith.addi %target, %c96 : i64
    %copied = llvm.call @memcpy(%target_goal, %source_goal, %c32) : (i64, i64, i64) -> i64
    cf.br ^out
  ^out:
    llvm.return
  }


  // Load a saved window view without changing focus or input mode.
  llvm.func @win_load_view(%w: i64) -> i64 {
    %fit = arith.constant true
    %cursor = llvm.call @win_load_saved_view(%w, %fit, %fit) : (i64, i1, i1) -> i64
    llvm.return %cursor : i64
  }

  llvm.func internal @win_load_saved_view(%w: i64, %fit: i1, %activate: i1) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c56 = llvm.mlir.constant(56 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %bidx = llvm.call @win_get(%w, %c8) : (i64, i64) -> i64
    %ld = llvm.call @buf_load_slot(%bidx) : (i64) -> i64
    %wcur = llvm.call @win_get(%w, %c16) : (i64, i64) -> i64
    %wro = llvm.call @win_get(%w, %c24) : (i64, i64) -> i64
    %wco = llvm.call @win_get(%w, %c32) : (i64, i64) -> i64
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dl = llvm.load %dlp : !llvm.ptr -> i64
    %text = llvm.call @pt_borrow_text() : () -> i64
    cf.cond_br %activate, ^normal_boundary, ^scalar_boundary
  ^normal_boundary:
    %normal = llvm.call @normal_cursor_at(%text, %dl, %wcur) : (i64,i64,i64) -> i64
    cf.br ^set_cursor(%normal : i64)
  ^scalar_boundary:
    // Drawing must not reinterpret the active cursor as a Normal cursor.
    %scalar = llvm.call @utf8_scalar_start(%text, %dl, %wcur) : (i64,i64,i64) -> i64
    cf.br ^set_cursor(%scalar : i64)
  ^set_cursor(%cur: i64):
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    llvm.store %cur, %curp : i64, !llvm.ptr
    // The active view was already fitted by adjust_view before a frame.
    // Other panes may have changed size, or their shared buffer may be stale.
    // Fit for both drawing and activation without changing the saved offsets.
    cf.cond_br %fit, ^normalize, ^restore(%wro, %wco : i64, i64)
  ^normalize:
    %visible_cursor = llvm.call @fold_snap_cursor() : () -> i64
    %line = llvm.call @current_line(%visible_cursor) : (i64) -> i64
    %height = llvm.call @win_get(%w, %c56) : (i64, i64) -> i64
    %usable = arith.maxui %height, %two : i64
    %textrows = arith.subi %usable, %one : i64
    %width = llvm.call @win_get(%w, %c64) : (i64, i64) -> i64
    %columns = arith.maxui %width, %one : i64
    %count = llvm.call @line_count_now() : () -> i64
    %stale = arith.cmpi uge, %wro, %count : i64
    cf.cond_br %stale, ^fit_tail, ^fit_view(%wro : i64)
  ^fit_tail:
    %last = arith.subi %count, %one : i64
    %last_row = llvm.call @fold_visible_row(%last) : (i64) -> i64
    %rows = arith.addi %last_row, %one : i64
    %visible = arith.minui %rows, %textrows : i64
    %tail = arith.subi %rows, %visible : i64
    %top_line = llvm.call @fold_visible_line(%tail) : (i64) -> i64
    cf.br ^fit_view(%top_line : i64)
  ^fit_view(%preferred_row: i64):
    %rowoff = llvm.call @fit_view_row(%line, %preferred_row, %textrows) : (i64, i64, i64) -> i64
    %inserting = arith.constant false
    %cell = llvm.call @document_cursor_cell(%visible_cursor, %inserting) : (i64,i1) -> !llvm.struct<(i64,i64)>
    %fitted_col = llvm.call @fit_view_col(%cell, %wco, %columns, %count) : (!llvm.struct<(i64,i64)>,i64,i64,i64) -> i64
    cf.br ^restore(%rowoff, %fitted_col : i64, i64)
  ^restore(%row: i64, %coloff: i64):
    %rop = llvm.mlir.addressof @g_rowoff : !llvm.ptr
    llvm.store %row, %rop : i64, !llvm.ptr
    %cop = llvm.mlir.addressof @g_coloff : !llvm.ptr
    llvm.store %coloff, %cop : i64, !llvm.ptr
    %cursor = llvm.load %curp : !llvm.ptr -> i64
    llvm.return %cursor : i64
  }

  llvm.func internal @win_set_focus(%w: i64) {
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    llvm.store %w, %cwp : i64, !llvm.ptr
    %ctp = llvm.mlir.addressof @g_cur_tab : !llvm.ptr
    %ct = llvm.load %ctp : !llvm.ptr -> i64
    %ts = llvm.call @tab_set(%ct, %c16, %w) : (i64, i64, i64) -> i64
    llvm.return
  }

  // Set focus to a window whose predecessor has already been saved.
  llvm.func internal @win_focus(%w: i64) -> i64 {
    llvm.call @win_set_focus(%w) : (i64) -> ()
    // A newly visible pane needs its new height when restoring a stale view.
    %layout = llvm.call @layout_compute() : () -> i64
    %view = llvm.call @win_load_view(%w) : (i64) -> i64
    %mode = llvm.call @buf_enter_mode() : () -> i64
    llvm.return %mode : i64
  }

  llvm.func @win_activate(%w: i64) -> i64 {
    %svb = llvm.call @buf_save_active() : () -> i64
    %svw = llvm.call @win_save_active() : () -> i64
    %focus = llvm.call @win_focus(%w) : (i64) -> i64
    llvm.return %focus : i64
  }

  // Cache the extra space required beyond one pane (two rows, one column).
  // A zeroed leaf therefore already has the correct minima.
  llvm.func internal @layout_update_minima(%node: i64) {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c56 = llvm.mlir.constant(56 : i64) : i64
    cf.br ^walk(%node : i64)
  ^walk(%n: i64):
    %root_parent = arith.cmpi slt, %n, %z : i64
    cf.cond_br %root_parent, ^out, ^update
  ^update:
    %kind = llvm.call @node_get(%n, %c8) : (i64, i64) -> i64
    %vertical = arith.cmpi eq, %kind, %one : i64
    %first = llvm.call @node_get(%n, %c24) : (i64, i64) -> i64
    %second = llvm.call @node_get(%n, %c32) : (i64, i64) -> i64
    %h1 = llvm.call @node_get(%first, %c48) : (i64, i64) -> i64
    %h2 = llvm.call @node_get(%second, %c48) : (i64, i64) -> i64
    %w1 = llvm.call @node_get(%first, %c56) : (i64, i64) -> i64
    %w2 = llvm.call @node_get(%second, %c56) : (i64, i64) -> i64
    %hsum = arith.addi %h1, %h2 : i64
    %wsum = arith.addi %w1, %w2 : i64
    %stacked = arith.addi %hsum, %two : i64
    // A side-by-side split also needs a separator column.
    %adjacent = arith.addi %wsum, %two : i64
    %shared_h = arith.maxui %h1, %h2 : i64
    %shared_w = arith.maxui %w1, %w2 : i64
    %extra_h = arith.select %vertical, %shared_h, %stacked : i64
    %extra_w = arith.select %vertical, %adjacent, %shared_w : i64
    %saved_h = llvm.call @node_set(%n, %c48, %extra_h) : (i64, i64, i64) -> i64
    %saved_w = llvm.call @node_set(%n, %c56, %extra_w) : (i64, i64, i64) -> i64
    %parent = llvm.call @node_get(%n, %c40) : (i64, i64) -> i64
    cf.br ^walk(%parent : i64)
  ^out:
    llvm.return
  }

  llvm.func internal @layout_first_size(%first: i64, %second: i64, %vertical: i1,
                                        %project: i1, %available: i64, %focused_leaf: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %height_field = llvm.mlir.constant(48 : i64) : i64
    %width_field = llvm.mlir.constant(56 : i64) : i64
    %field = arith.select %vertical, %width_field, %height_field : i64
    %base = arith.select %vertical, %one, %two : i64
    cf.cond_br %project, ^projected, ^cached
  ^projected:
    %cross_field = arith.select %vertical, %height_field, %width_field : i64
    %first_extra = llvm.call @layout_projected_extra(%first, %vertical, %field, %cross_field, %focused_leaf) : (i64, i1, i64, i64, i64) -> i64
    %second_extra = llvm.call @layout_projected_extra(%second, %vertical, %field, %cross_field, %focused_leaf) : (i64, i1, i64, i64, i64) -> i64
    cf.br ^size(%first_extra, %second_extra : i64, i64)
  ^cached:
    %first_cached = llvm.call @node_get(%first, %field) : (i64, i64) -> i64
    %second_cached = llvm.call @node_get(%second, %field) : (i64, i64) -> i64
    cf.br ^size(%first_cached, %second_cached : i64, i64)
  ^size(%extra_first: i64, %extra_second: i64):
    // The two children's minimum sizes do not include their own separator.
    %min_first = arith.addi %base, %extra_first : i64
    %min_second = arith.addi %base, %extra_second : i64
    %needed = arith.addi %min_first, %min_second : i64
    %fits = arith.cmpi ule, %needed, %available : i64
    %half = arith.divui %available, %two : i64
    cf.cond_br %fits, ^full, ^partial
  ^full:
    %max_first = arith.subi %available, %min_second : i64
    %enough_first = arith.maxui %half, %min_first : i64
    %balanced = arith.minui %enough_first, %max_first : i64
    llvm.return %balanced : i64
  ^partial:
    // A further pane needs two cells along the split axis. Do not waste
    // one on each side when those cells could keep another pane visible.
    %other_min = arith.minui %min_second, %half : i64
    %max_left = arith.subi %available, %other_min : i64
    %left = arith.minui %min_first, %max_left : i64
    %extra = arith.subi %left, %base : i64
    %remainder = arith.remui %extra, %two : i64
    %aligned = arith.subi %left, %remainder : i64
    llvm.return %aligned : i64
  }

  // If a split cannot fit both children, keep the branch containing focus.
  // Outside the focused subtree, prefer the first child in layout order.
  llvm.func internal @layout_uses_second_child(%first: i64, %second: i64, %focused_leaf: i64) -> i1 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    cf.br ^walk(%focused_leaf : i64)
  ^walk(%node: i64):
    %is_second = arith.cmpi eq, %node, %second : i64
    %is_first = arith.cmpi eq, %node, %first : i64
    %outside = arith.cmpi slt, %node, %z : i64
    %stop = arith.ori %is_first, %outside : i1
    %done = arith.ori %is_second, %stop : i1
    cf.cond_br %done, ^out, ^up
  ^up:
    %parent = llvm.call @node_get(%node, %c40) : (i64, i64) -> i64
    cf.br ^walk(%parent : i64)
  ^out:
    llvm.return %is_second : i1
  }

  // When no perpendicular split can fit, reserve space only for its surviving
  // branch. Otherwise a hidden subtree can crowd visible panes out.
  llvm.func internal @layout_projected_extra(%node: i64, %vertical: i1, %field: i64,
                                             %cross_field: i64, %focused_leaf: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    cf.br ^measure(%node : i64)
  ^measure(%current: i64):
    %extra = llvm.call @node_get(%current, %field) : (i64, i64) -> i64
    %cross_extra = llvm.call @node_get(%current, %cross_field) : (i64, i64) -> i64
    %along = arith.cmpi ne, %extra, %zero : i64
    %across = arith.cmpi ne, %cross_extra, %zero : i64
    %mixed = arith.andi %along, %across : i1
    cf.cond_br %mixed, ^split, ^out(%extra : i64)
  ^split:
    %first = llvm.call @node_get(%current, %c24) : (i64, i64) -> i64
    %second = llvm.call @node_get(%current, %c32) : (i64, i64) -> i64
    %kind = llvm.call @node_get(%current, %c8) : (i64, i64) -> i64
    %is_vertical = arith.cmpi eq, %kind, %one : i64
    %same_axis = arith.cmpi eq, %is_vertical, %vertical : i1
    cf.cond_br %same_axis, ^combine, ^collapse
  ^combine:
    %left = llvm.call @layout_projected_extra(%first, %vertical, %field, %cross_field, %focused_leaf) : (i64, i1, i64, i64, i64) -> i64
    %right = llvm.call @layout_projected_extra(%second, %vertical, %field, %cross_field, %focused_leaf) : (i64, i1, i64, i64, i64) -> i64
    %children = arith.addi %left, %right : i64
    %total = arith.addi %children, %two : i64
    cf.br ^out(%total : i64)
  ^collapse:
    %keep_second = llvm.call @layout_uses_second_child(%first, %second, %focused_leaf) : (i64, i64, i64) -> i1
    %survivor = arith.select %keep_second, %second, %first : i64
    cf.br ^measure(%survivor : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // A zero-sized rectangle hides a pane without removing its window or view.
  llvm.func internal @layout_compute_node(%node: i64, %top: i64, %left: i64, %height: i64, %width: i64, %focused_leaf: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %none = llvm.mlir.constant(-1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c56 = llvm.mlir.constant(56 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64

    %kind = llvm.call @node_get(%node, %c8) : (i64, i64) -> i64
    %isleaf = arith.cmpi eq, %kind, %z : i64
    cf.cond_br %isleaf, ^leaf, ^split
  ^leaf:
    %w = llvm.call @node_get(%node, %c16) : (i64, i64) -> i64
    %s1 = llvm.call @win_set(%w, %c40, %top) : (i64, i64, i64) -> i64
    %s2 = llvm.call @win_set(%w, %c48, %left) : (i64, i64, i64) -> i64
    %s3 = llvm.call @win_set(%w, %c56, %height) : (i64, i64, i64) -> i64
    %s4 = llvm.call @win_set(%w, %c64, %width) : (i64, i64, i64) -> i64
    llvm.return %z : i64
  ^split:
    %lc = llvm.call @node_get(%node, %c24) : (i64, i64) -> i64
    %rc = llvm.call @node_get(%node, %c32) : (i64, i64) -> i64
    %isv = arith.cmpi eq, %kind, %one : i64
    %short = arith.cmpi ult, %height, %four : i64
    %narrow = arith.cmpi ult, %width, %three : i64
    %cramped = arith.select %isv, %narrow, %short : i1
    cf.cond_br %cramped, ^collapse, ^divide
  ^collapse:
    %second = llvm.call @layout_uses_second_child(%lc, %rc, %focused_leaf) : (i64, i64, i64) -> i1
    %visible = arith.select %second, %rc, %lc : i64
    %hidden = arith.select %second, %lc, %rc : i64
    %hide = llvm.call @layout_compute_node(%hidden, %top, %left, %z, %z, %none) : (i64, i64, i64, i64, i64, i64) -> i64
    %show = llvm.call @layout_compute_node(%visible, %top, %left, %height, %width, %focused_leaf) : (i64, i64, i64, i64, i64, i64) -> i64
    llvm.return %z : i64
  ^divide:
    cf.cond_br %isv, ^vsplit, ^hsplit
  ^vsplit:
    // Keep a separator column outside the children's usable widths.
    %wm1 = arith.subi %width, %one : i64
    %lw = llvm.call @layout_first_size(%lc, %rc, %isv, %short, %wm1, %focused_leaf) : (i64, i64, i1, i1, i64, i64) -> i64
    %rleft = arith.addi %left, %lw : i64
    %rleft1 = arith.addi %rleft, %one : i64
    %rw = arith.subi %wm1, %lw : i64
    %r1 = llvm.call @layout_compute_node(%lc, %top, %left, %height, %lw, %focused_leaf) : (i64, i64, i64, i64, i64, i64) -> i64
    %r2 = llvm.call @layout_compute_node(%rc, %top, %rleft1, %height, %rw, %focused_leaf) : (i64, i64, i64, i64, i64, i64) -> i64
    llvm.return %z : i64
  ^hsplit:
    %th = llvm.call @layout_first_size(%lc, %rc, %isv, %narrow, %height, %focused_leaf) : (i64, i64, i1, i1, i64, i64) -> i64
    %btop = arith.addi %top, %th : i64
    %bh = arith.subi %height, %th : i64
    %r3 = llvm.call @layout_compute_node(%lc, %top, %left, %th, %width, %focused_leaf) : (i64, i64, i64, i64, i64, i64) -> i64
    %r4 = llvm.call @layout_compute_node(%rc, %btop, %left, %bh, %width, %focused_leaf) : (i64, i64, i64, i64, i64, i64) -> i64
    llvm.return %z : i64
  }

  // Leave room for a text row, a pane status row, and the command line.
  llvm.func internal @tabline_visible(%rows: i64, %count: i64) -> i1 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %multiple = arith.cmpi ugt, %count, %one : i64
    %fits = arith.cmpi uge, %rows, %four : i64
    %visible = arith.andi %multiple, %fits : i1
    llvm.return %visible : i1
  }

  llvm.func @layout_compute() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c80 = llvm.mlir.constant(80 : i64) : i64
    %rowsp = llvm.mlir.addressof @g_rows : !llvm.ptr
    %rows = llvm.load %rowsp : !llvm.ptr -> i64
    %colsp = llvm.mlir.addressof @g_cols : !llvm.ptr
    %cols = llvm.load %colsp : !llvm.ptr -> i64
    %tcp = llvm.mlir.addressof @g_tab_count : !llvm.ptr
    %tc = llvm.load %tcp : !llvm.ptr -> i64
    %has_tline = llvm.call @tabline_visible(%rows, %tc) : (i64, i64) -> i1
    %top = arith.select %has_tline, %one, %z : i64
    %sub = arith.select %has_tline, %two, %one : i64
    %avail = arith.subi %rows, %sub : i64
    %ctp = llvm.mlir.addressof @g_cur_tab : !llvm.ptr
    %ct = llvm.load %ctp : !llvm.ptr -> i64
    %root = llvm.call @tab_get(%ct, %c8) : (i64, i64) -> i64
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %cw = llvm.load %cwp : !llvm.ptr -> i64
    %leaf = llvm.call @win_get(%cw, %c80) : (i64, i64) -> i64
    %r = llvm.call @layout_compute_node(%root, %top, %z, %avail, %cols, %leaf) : (i64, i64, i64, i64, i64, i64) -> i64
    llvm.return %z : i64
  }

  // Return active window's text rows (height - 1) and width.
  llvm.func @win_text_rows() -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %c56 = llvm.mlir.constant(56 : i64) : i64
    %lc = llvm.call @layout_compute() : () -> i64
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %cw = llvm.load %cwp : !llvm.ptr -> i64
    %h = llvm.call @win_get(%cw, %c56) : (i64, i64) -> i64
    %tr0 = arith.subi %h, %one : i64
    %low = arith.cmpi slt, %tr0, %one : i64
    %tr = arith.select %low, %one, %tr0 : i64
    llvm.return %tr : i64
  }

  llvm.func @win_width() -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %lc = llvm.call @layout_compute() : () -> i64
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %cw = llvm.load %cwp : !llvm.ptr -> i64
    %w = llvm.call @win_get(%cw, %c64) : (i64, i64) -> i64
    %low = arith.cmpi slt, %w, %one : i64
    %res = arith.select %low, %one, %w : i64
    llvm.return %res : i64
  }

  // Hit-test pane text, excluding status lines and vertical separators.
  llvm.func internal @win_text_at(%row: i64, %col: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %none = llvm.mlir.constant(-1 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c56 = llvm.mlir.constant(56 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c72 = llvm.mlir.constant(72 : i64) : i64
    %tp = llvm.mlir.addressof @g_cur_tab : !llvm.ptr
    %tab = llvm.load %tp : !llvm.ptr -> i64
    %layout = llvm.call @layout_compute() : () -> i64
    cf.br ^loop(%zero : i64)
  ^loop(%i: i64):
    %end = arith.cmpi eq, %i, %c64 : i64
    cf.cond_br %end, ^miss, ^slot
  ^slot:
    %used = llvm.call @win_get(%i, %zero) : (i64,i64) -> i64
    %owner = llvm.call @win_get(%i, %c72) : (i64,i64) -> i64
    %live = arith.cmpi ne, %used, %zero : i64
    %current = arith.cmpi eq, %owner, %tab : i64
    %candidate = arith.andi %live, %current : i1
    cf.cond_br %candidate, ^hit_test, ^next
  ^hit_test:
    %top = llvm.call @win_get(%i, %c40) : (i64,i64) -> i64
    %left = llvm.call @win_get(%i, %c48) : (i64,i64) -> i64
    %height = llvm.call @win_get(%i, %c56) : (i64,i64) -> i64
    %width = llvm.call @win_get(%i, %c64) : (i64,i64) -> i64
    %bounded_height = arith.maxui %height, %one : i64
    %text_height = arith.subi %bounded_height, %one : i64
    %r = arith.subi %row, %top : i64
    %c = arith.subi %col, %left : i64
    %y_inside = arith.cmpi ult, %r, %text_height : i64
    %x_inside = arith.cmpi ult, %c, %width : i64
    %inside = arith.andi %y_inside, %x_inside : i1
    cf.cond_br %inside, ^hit, ^next
  ^next:
    %new = arith.addi %i, %one : i64
    cf.br ^loop(%new : i64)
  ^hit:
    llvm.return %i : i64
  ^miss:
    llvm.return %none : i64
  }

  // Find the first or last window in a subtree, in screen layout order.
  llvm.func internal @node_edge_win(%node: i64, %last: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %child = arith.select %last, %c32, %c24 : i64
    cf.br ^loop(%node : i64)
  ^loop(%n: i64):
    %k = llvm.call @node_get(%n, %c8) : (i64, i64) -> i64
    %leaf = arith.cmpi eq, %k, %z : i64
    cf.cond_br %leaf, ^done(%n : i64), ^descend(%n : i64)
  ^descend(%n2: i64):
    %lc = llvm.call @node_get(%n2, %child) : (i64, i64) -> i64
    cf.br ^loop(%lc : i64)
  ^done(%ln: i64):
    %w = llvm.call @node_get(%ln, %c16) : (i64, i64) -> i64
    llvm.return %w : i64
  }

  // Free all nodes & windows in subtree rooted at %node.
  llvm.func @node_free_subtree(%node: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %k = llvm.call @node_get(%node, %c8) : (i64, i64) -> i64
    %leaf = arith.cmpi eq, %k, %z : i64
    cf.cond_br %leaf, ^fleaf, ^fsplit
  ^fleaf:
    %w = llvm.call @node_get(%node, %c16) : (i64, i64) -> i64
    %sw = llvm.call @win_set(%w, %z, %z) : (i64, i64, i64) -> i64
    %sn = llvm.call @node_set(%node, %z, %z) : (i64, i64, i64) -> i64
    llvm.return %z : i64
  ^fsplit:
    %lc = llvm.call @node_get(%node, %c24) : (i64, i64) -> i64
    %rc = llvm.call @node_get(%node, %c32) : (i64, i64) -> i64
    %r1 = llvm.call @node_free_subtree(%lc) : (i64) -> i64
    %r2 = llvm.call @node_free_subtree(%rc) : (i64) -> i64
    %sn2 = llvm.call @node_set(%node, %z, %z) : (i64, i64, i64) -> i64
    llvm.return %z : i64
  }

  // Split the active window:
  //   %dir: 1 = vertical (side-by-side), 2 = horizontal (top/bottom)
  //   %path: 0 to share current buffer, or C-string path to open
  //   %make_empty: 1 to create a fresh empty buffer (:new / :vnew)
  llvm.func @win_split(%dir: i64, %path: i64, %make_empty: i64) -> i64 {
    %require_existing = arith.constant false
    %result = llvm.call @win_split_for_path(%dir, %path, %make_empty, %require_existing) : (i64,i64,i64,i1) -> i64
    llvm.return %result : i64
  }

  llvm.func internal @win_split_for_path(%dir: i64, %path: i64, %make_empty: i64, %require_existing: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c72 = llvm.mlir.constant(72 : i64) : i64
    %c80 = llvm.mlir.constant(80 : i64) : i64

    %false = arith.constant false
    %nw = llvm.call @win_alloc() : () -> i64
    %win_ok = arith.cmpi sge, %nw, %z : i64
    cf.cond_br %win_ok, ^alloc_leaf, ^fail
  ^alloc_leaf:
    %nleaf = llvm.call @node_alloc() : () -> i64
    %leaf_ok = arith.cmpi sge, %nleaf, %z : i64
    cf.cond_br %leaf_ok, ^alloc_split, ^release_win
  ^alloc_split:
    %nsplit = llvm.call @node_alloc() : () -> i64
    %split_ok = arith.cmpi sge, %nsplit, %z : i64
    cf.cond_br %split_ok, ^prepare, ^release_leaf
  ^prepare:
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %cb = llvm.load %cbp : !llvm.ptr -> i64
    %empty = arith.cmpi ne, %make_empty, %z : i64
    %requested_path = arith.select %empty, %z, %path : i64
    %named = arith.cmpi ne, %requested_path, %z : i64
    %new_view = arith.ori %empty, %named : i1
    cf.cond_br %new_view, ^open_buf, ^wire(%cb : i64)
  ^open_buf:
    %loaded = llvm.call @buf_open_for_view(%requested_path, %false, %require_existing, %false) : (i64,i1,i1,i1) -> i64
    %load_ok = arith.cmpi sge, %loaded, %z : i64
    cf.cond_br %load_ok, ^wire(%loaded : i64), ^release_split
  ^release_split:
    %rs = llvm.call @node_set(%nsplit, %z, %z) : (i64, i64, i64) -> i64
    cf.br ^release_leaf
  ^release_leaf:
    %rl = llvm.call @node_set(%nleaf, %z, %z) : (i64, i64, i64) -> i64
    cf.br ^release_win
  ^release_win:
    %rw = llvm.call @win_set(%nw, %z, %z) : (i64, i64, i64) -> i64
    cf.br ^fail
  ^fail:
    llvm.return %z : i64
  ^wire(%target: i64):
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %cw = llvm.load %cwp : !llvm.ptr -> i64
    %ctp = llvm.mlir.addressof @g_cur_tab : !llvm.ptr
    %ct = llvm.load %ctp : !llvm.ptr -> i64

    // Existing leaf & its parent
    %oleaf = llvm.call @win_get(%cw, %c80) : (i64, i64) -> i64
    %par = llvm.call @node_get(%oleaf, %c40) : (i64, i64) -> i64

    %true = arith.constant true
    %clone_goal = arith.xori %new_view, %true : i1
    llvm.call @win_init_child_view(%nw, %target, %clone_goal) : (i64, i64, i1) -> ()
    %ws5 = llvm.call @win_set(%nw, %c72, %ct) : (i64, i64, i64) -> i64
    %ws6 = llvm.call @win_set(%nw, %c80, %nleaf) : (i64, i64, i64) -> i64

    // New leaf node -> nw, parent = nsplit
    %nl1 = llvm.call @node_set(%nleaf, %c8, %z) : (i64, i64, i64) -> i64
    %nl2 = llvm.call @node_set(%nleaf, %c16, %nw) : (i64, i64, i64) -> i64
    %nl3 = llvm.call @node_set(%nleaf, %c40, %nsplit) : (i64, i64, i64) -> i64

    // New split node: kind = dir, left = oleaf, right = nleaf, parent = par
    %ns1 = llvm.call @node_set(%nsplit, %c8, %dir) : (i64, i64, i64) -> i64
    %ns2 = llvm.call @node_set(%nsplit, %c24, %oleaf) : (i64, i64, i64) -> i64
    %ns3 = llvm.call @node_set(%nsplit, %c32, %nleaf) : (i64, i64, i64) -> i64
    %ns4 = llvm.call @node_set(%nsplit, %c40, %par) : (i64, i64, i64) -> i64

    // Update oleaf's parent -> nsplit
    %op1 = llvm.call @node_set(%oleaf, %c40, %nsplit) : (i64, i64, i64) -> i64

    // Attach nsplit into par (or tab root if par < 0)
    %isroot = arith.cmpi slt, %par, %z : i64
    cf.cond_br %isroot, ^setroot, ^setchild
  ^setroot:
    %tr = llvm.call @tab_set(%ct, %c8, %nsplit) : (i64, i64, i64) -> i64
    cf.br ^incwin
  ^setchild:
    %plc = llvm.call @node_get(%par, %c24) : (i64, i64) -> i64
    %wasleft = arith.cmpi eq, %plc, %oleaf : i64
    %choff = arith.select %wasleft, %c24, %c32 : i64
    %sc = llvm.call @node_set(%par, %choff, %nsplit) : (i64, i64, i64) -> i64
    cf.br ^incwin
  ^incwin:
    llvm.call @layout_update_minima(%nsplit) : (i64) -> ()
    %wc = llvm.call @tab_get(%ct, %c24) : (i64, i64) -> i64
    %wc1 = arith.addi %wc, %one : i64
    %swcnt = llvm.call @tab_set(%ct, %c24, %wc1) : (i64, i64, i64) -> i64
    %listed = llvm.call @buf_set(%target, %c8, %one) : (i64, i64, i64) -> i64
    %different = arith.cmpi ne, %target, %cb : i64
    %update_alternate = arith.andi %named, %different : i1
    cf.cond_br %update_alternate, ^remember_target, ^focus
  ^remember_target:
    // A named split also sets the file alternate in the source window.
    %alt_field = llvm.mlir.constant(88 : i64) : i64
    %target_nr = llvm.call @buf_get(%target, %c16) : (i64, i64) -> i64
    %alternate = llvm.call @win_set(%cw, %alt_field, %target_nr) : (i64, i64, i64) -> i64
    cf.br ^focus
  ^focus:
    %act = llvm.call @win_focus(%nw) : (i64) -> i64
    llvm.return %z : i64
  }

  // Close the active window (or current tab if it's the last window in the tab).
  // The final window cannot be closed this way. :quit has its own exit path.
  llvm.func @win_close(%force: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c80 = llvm.mlir.constant(80 : i64) : i64

    %ctp = llvm.mlir.addressof @g_cur_tab : !llvm.ptr
    %ct = llvm.load %ctp : !llvm.ptr -> i64
    %wc = llvm.call @tab_get(%ct, %c24) : (i64, i64) -> i64
    %multiwin = arith.cmpi ugt, %wc, %one : i64
    cf.cond_br %multiwin, ^closewin, ^chktabs
  ^chktabs:
    %tcp = llvm.mlir.addressof @g_tab_count : !llvm.ptr
    %tc = llvm.load %tcp : !llvm.ptr -> i64
    %multitab = arith.cmpi ugt, %tc, %one : i64
    cf.cond_br %multitab, ^closetab, ^lastall
  ^closetab:
    %tpp = llvm.mlir.addressof @g_tab_cur_pos : !llvm.ptr
    %pos = llvm.load %tpp : !llvm.ptr -> i64
    %tcres = llvm.call @tab_close_at(%pos, %force) : (i64, i64) -> i64
    llvm.return %one : i64
  ^lastall:
    %msg = llvm.mlir.addressof @m_last_window : !llvm.ptr
    %len = llvm.mlir.constant(24 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr, i64) -> i64
    llvm.return %z : i64
  ^dirtyerr:
    %dp = llvm.mlir.addressof @m_dirty : !llvm.ptr
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %st = llvm.call @set_status_global(%dp, %c47) : (!llvm.ptr, i64) -> i64
    llvm.return %one : i64
  ^closewin:
    %canw = llvm.call @buf_can_abandon(%force) : (i64) -> i64
    %okw = arith.cmpi ne, %canw, %z : i64
    cf.cond_br %okw, ^remove, ^dirtyerr
  ^remove:
    %sv = llvm.call @buf_save_active() : () -> i64
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %cw = llvm.load %cwp : !llvm.ptr -> i64
    %leaf = llvm.call @win_get(%cw, %c80) : (i64, i64) -> i64
    %par = llvm.call @node_get(%leaf, %c40) : (i64, i64) -> i64
    %gpar = llvm.call @node_get(%par, %c40) : (i64, i64) -> i64
    %plc = llvm.call @node_get(%par, %c24) : (i64, i64) -> i64
    %prc = llvm.call @node_get(%par, %c32) : (i64, i64) -> i64
    %isleft = arith.cmpi eq, %plc, %leaf : i64
    %sib = arith.select %isleft, %prc, %plc : i64

    // Reparent %sib to %gpar
    %sp1 = llvm.call @node_set(%sib, %c40, %gpar) : (i64, i64, i64) -> i64
    %groot = arith.cmpi slt, %gpar, %z : i64
    cf.cond_br %groot, ^setsibroot, ^setsibchild
  ^setsibroot:
    %tr = llvm.call @tab_set(%ct, %c8, %sib) : (i64, i64, i64) -> i64
    cf.br ^cleanup
  ^setsibchild:
    %glc = llvm.call @node_get(%gpar, %c24) : (i64, i64) -> i64
    %pwasleft = arith.cmpi eq, %glc, %par : i64
    %goff = arith.select %pwasleft, %c24, %c32 : i64
    %sg = llvm.call @node_set(%gpar, %goff, %sib) : (i64, i64, i64) -> i64
    cf.br ^cleanup
  ^cleanup:
    llvm.call @layout_update_minima(%gpar) : (i64) -> ()
    // Free leaf, parent, and window cw
    %fl = llvm.call @node_set(%leaf, %z, %z) : (i64, i64, i64) -> i64
    %fp = llvm.call @node_set(%par, %z, %z) : (i64, i64, i64) -> i64
    %fw = llvm.call @win_set(%cw, %z, %z) : (i64, i64, i64) -> i64
    %wc1 = arith.subi %wc, %one : i64
    %swc = llvm.call @tab_set(%ct, %c24, %wc1) : (i64, i64, i64) -> i64
    // Prefer the leaf next to the removed window at the sibling boundary.
    %left_sibling = arith.cmpi ne, %plc, %leaf : i64
    %nextw = llvm.call @node_edge_win(%sib, %left_sibling) : (i64, i1) -> i64
    %act = llvm.call @win_focus(%nextw) : (i64) -> i64
    llvm.return %one : i64
  }

  // Unlike :close!, :q! discards changes when closing the last view of a buffer.
  llvm.func @win_quit(%force: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %buf = llvm.load %cbp : !llvm.ptr -> i64
    %closed = llvm.call @win_close(%force) : (i64) -> i64
    %forced = arith.cmpi ne, %force, %z : i64
    %handled = arith.cmpi ne, %closed, %z : i64
    %check = arith.andi %forced, %handled : i1
    cf.cond_br %check, ^dirty, ^out
  ^dirty:
    %d = llvm.call @buf_get(%buf, %c40) : (i64, i64) -> i64
    %modified = arith.cmpi ne, %d, %z : i64
    cf.cond_br %modified, ^views, ^out
  ^views:
    %count = llvm.call @buf_window_count(%buf) : (i64) -> i64
    %detached = arith.cmpi eq, %count, %z : i64
    cf.cond_br %detached, ^discard, ^out
  ^discard:
    %freed = llvm.call @buf_dispose(%buf) : (i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %closed : i64
  }

  // Check all closing views together, before removing any of them. Windows
  // in the selected tab are closing unless %invert selects the other tabs.
  llvm.func internal @can_close_views(%tab: i64, %invert: i1, %keep_win: i64, %force: i64) -> i1 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c72 = llvm.mlir.constant(72 : i64) : i64
    %maxw = llvm.mlir.constant(64 : i64) : i64
    %hp = llvm.mlir.addressof @g_hidden : !llvm.ptr
    %hidden = llvm.load %hp : !llvm.ptr -> i64
    %allow = arith.ori %hidden, %force : i64
    %can_hide = arith.cmpi ne, %allow, %z : i64
    cf.cond_br %can_hide, ^yes, ^prepare
  ^prepare:
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %current = llvm.load %cbp : !llvm.ptr -> i64
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    %current_dirty = llvm.load %dp : !llvm.ptr -> i64
    cf.br ^scan(%z, %z, %z : i64, i64, i64)
  ^scan(%w: i64, %closing: i64, %surviving: i64):
    // Each bit represents one buffer slot. Only surviving views protect an
    // unsaved buffer: two views that both close cannot protect one another.
    %end = arith.cmpi uge, %w, %maxw : i64
    cf.cond_br %end, ^checked, ^active_window
  ^active_window:
    %active = llvm.call @win_get(%w, %z) : (i64, i64) -> i64
    %on = arith.cmpi ne, %active, %z : i64
    %nextw = arith.addi %w, %one : i64
    cf.cond_br %on, ^view, ^scan(%nextw, %closing, %surviving : i64, i64, i64)
  ^view:
    %win_tab = llvm.call @win_get(%w, %c72) : (i64, i64) -> i64
    %buf = llvm.call @win_get(%w, %c8) : (i64, i64) -> i64
    %bit = arith.shli %one, %buf : i64
    %in_tab = arith.cmpi eq, %win_tab, %tab : i64
    %selected = arith.xori %in_tab, %invert : i1
    %not_kept = arith.cmpi ne, %w, %keep_win : i64
    %will_close = arith.andi %selected, %not_kept : i1
    cf.cond_br %will_close, ^closing_view, ^surviving_view
  ^closing_view:
    %stored_dirty = llvm.call @buf_get(%buf, %c40) : (i64, i64) -> i64
    %is_current = arith.cmpi eq, %buf, %current : i64
    %d = arith.select %is_current, %current_dirty, %stored_dirty : i64
    %dirty = arith.cmpi ne, %d, %z : i64
    %dirty_bit = arith.select %dirty, %bit, %z : i64
    %new_closing = arith.ori %closing, %dirty_bit : i64
    cf.br ^scan(%nextw, %new_closing, %surviving : i64, i64, i64)
  ^surviving_view:
    %new_surviving = arith.ori %surviving, %bit : i64
    cf.br ^scan(%nextw, %closing, %new_surviving : i64, i64, i64)
  ^checked:
    %still_visible = arith.andi %closing, %surviving : i64
    %can_close = arith.cmpi eq, %still_visible, %closing : i64
    cf.cond_br %can_close, ^yes, ^dirtyerr
  ^dirtyerr:
    %msg = llvm.mlir.addressof @m_dirty : !llvm.ptr
    %len = llvm.mlir.constant(47 : i64) : i64
    %status = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr, i64) -> i64
    %no = arith.constant false
    llvm.return %no : i1
  ^yes:
    %ok = arith.constant true
    llvm.return %ok : i1
  }

  // Close all other windows in the current tab (:only / Ctrl-W o).
  llvm.func @win_only(%force: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c80 = llvm.mlir.constant(80 : i64) : i64
    %ctp = llvm.mlir.addressof @g_cur_tab : !llvm.ptr
    %ct = llvm.load %ctp : !llvm.ptr -> i64
    %wc = llvm.call @tab_get(%ct, %c24) : (i64, i64) -> i64
    %multi = arith.cmpi ugt, %wc, %one : i64
    cf.cond_br %multi, ^check, ^done
  ^check:
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %cw = llvm.load %cwp : !llvm.ptr -> i64
    %same_tab = arith.constant false
    %can_close = llvm.call @can_close_views(%ct, %same_tab, %cw, %force) : (i64, i1, i64, i64) -> i1
    cf.cond_br %can_close, ^close, ^done
  ^close:
    %keep_leaf = llvm.call @win_get(%cw, %c80) : (i64, i64) -> i64
    %root = llvm.call @tab_get(%ct, %c8) : (i64, i64) -> i64
    %rfree = llvm.call @node_free_except(%root, %keep_leaf) : (i64, i64) -> i64
    %sp = llvm.call @node_set(%keep_leaf, %c40, %m1) : (i64, i64, i64) -> i64
    %tr = llvm.call @tab_set(%ct, %c8, %keep_leaf) : (i64, i64, i64) -> i64
    %tw = llvm.call @tab_set(%ct, %c24, %one) : (i64, i64, i64) -> i64
    %lc = llvm.call @layout_compute() : () -> i64
    cf.br ^done
  ^done:
    llvm.return %z : i64
  }

  llvm.func @node_free_except(%node: i64, %keep: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %same = arith.cmpi eq, %node, %keep : i64
    cf.cond_br %same, ^done, ^chk
  ^chk:
    %k = llvm.call @node_get(%node, %c8) : (i64, i64) -> i64
    %leaf = arith.cmpi eq, %k, %z : i64
    cf.cond_br %leaf, ^freen, ^recurse
  ^recurse:
    %lc = llvm.call @node_get(%node, %c24) : (i64, i64) -> i64
    %rc = llvm.call @node_get(%node, %c32) : (i64, i64) -> i64
    %r1 = llvm.call @node_free_except(%lc, %keep) : (i64, i64) -> i64
    %r2 = llvm.call @node_free_except(%rc, %keep) : (i64, i64) -> i64
    cf.br ^release_parent
  ^freen:
    %freed = llvm.call @node_free_subtree(%node) : (i64) -> i64
    cf.br ^done
  ^release_parent:
    %sn = llvm.call @node_set(%node, %z, %z) : (i64, i64, i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %z : i64
  }

  // Find a neighboring leaf in layout order, optionally wrapping at the root.
  llvm.func internal @win_order_neighbor(%leaf: i64, %backward: i1, %wrap: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    // Forward traversal steps right from the nearest left ancestor.
    %from = arith.select %backward, %c32, %c24 : i64
    %to = arith.select %backward, %c24, %c32 : i64
    cf.br ^up(%leaf : i64)
  ^up(%node: i64):
    %parent = llvm.call @node_get(%node, %c40) : (i64, i64) -> i64
    %has_parent = arith.cmpi sge, %parent, %z : i64
    cf.cond_br %has_parent, ^try_sibling, ^edge
  ^edge:
    cf.cond_br %wrap, ^descend(%node : i64), ^missing
  ^missing:
    llvm.return %m1 : i64
  ^try_sibling:
    %origin = llvm.call @node_get(%parent, %from) : (i64, i64) -> i64
    %has_sibling = arith.cmpi eq, %node, %origin : i64
    cf.cond_br %has_sibling, ^use_sibling, ^up(%parent : i64)
  ^use_sibling:
    %sibling = llvm.call @node_get(%parent, %to) : (i64, i64) -> i64
    cf.br ^descend(%sibling : i64)
  ^descend(%root: i64):
    %target = llvm.call @node_edge_win(%root, %backward) : (i64, i1) -> i64
    llvm.return %target : i64
  }

  llvm.func internal @win_focus_edge(%last: i1) {
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %tabp = llvm.mlir.addressof @g_cur_tab : !llvm.ptr
    %tab = llvm.load %tabp : !llvm.ptr -> i64
    %root = llvm.call @tab_get(%tab, %c8) : (i64, i64) -> i64
    %target = llvm.call @node_edge_win(%root, %last) : (i64, i1) -> i64
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %cw = llvm.load %cwp : !llvm.ptr -> i64
    %same = arith.cmpi eq, %target, %cw : i64
    cf.cond_br %same, ^out, ^go
  ^go:
    %act = llvm.call @win_activate(%target) : (i64) -> i64
    cf.br ^out
  ^out:
    llvm.return
  }

  // A count selects an absolute window ordinal, for either cycle direction.
  llvm.func internal @win_cycle(%dir: i64, %number: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c80 = llvm.mlir.constant(80 : i64) : i64
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %cw = llvm.load %cwp : !llvm.ptr -> i64
    %counted = arith.cmpi ne, %number, %z : i64
    cf.cond_br %counted, ^first, ^cycle
  ^cycle:
    %leaf = llvm.call @win_get(%cw, %c80) : (i64, i64) -> i64
    %backward = arith.cmpi slt, %dir, %z : i64
    %wrap = arith.constant true
    %next_win = llvm.call @win_order_neighbor(%leaf, %backward, %wrap) : (i64, i1, i1) -> i64
    cf.br ^select(%next_win : i64)
  ^first:
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %tabp = llvm.mlir.addressof @g_cur_tab : !llvm.ptr
    %tab = llvm.load %tabp : !llvm.ptr -> i64
    %win_count = llvm.call @tab_get(%tab, %c24) : (i64, i64) -> i64
    %last_ordinal = arith.cmpi uge, %number, %win_count : i64
    cf.cond_br %last_ordinal, ^last, ^walk
  ^last:
    llvm.call @win_focus_edge(%last_ordinal) : (i1) -> ()
    cf.br ^out
  ^walk:
    %forward = arith.constant false
    %root = llvm.call @tab_get(%tab, %c8) : (i64, i64) -> i64
    %start = llvm.call @node_edge_win(%root, %forward) : (i64, i1) -> i64
    cf.br ^ordinal(%start, %number : i64, i64)
  ^ordinal(%w: i64, %remaining: i64):
    %at_target = arith.cmpi eq, %remaining, %one : i64
    cf.cond_br %at_target, ^select(%w : i64), ^advance
  ^advance:
    %node = llvm.call @win_get(%w, %c80) : (i64, i64) -> i64
    %next = llvm.call @win_order_neighbor(%node, %forward, %forward) : (i64, i1, i1) -> i64
    %rest = arith.subi %remaining, %one : i64
    cf.br ^ordinal(%next, %rest : i64, i64)
  ^select(%target: i64):
    %same = arith.cmpi eq, %target, %cw : i64
    cf.cond_br %same, ^out, ^go
  ^go:
    %act = llvm.call @win_activate(%target) : (i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %z : i64
  }

  // Move focus to adjacent window: %dir = 0 (left/h), 1 (down/j), 2 (up/k), 3 (right/l).
  llvm.func @win_move_dir(%dir: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c56 = llvm.mlir.constant(56 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c72 = llvm.mlir.constant(72 : i64) : i64
    %max = llvm.mlir.constant(64 : i64) : i64

    %lc = llvm.call @layout_compute() : () -> i64
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %cw = llvm.load %cwp : !llvm.ptr -> i64
    %ctp = llvm.mlir.addressof @g_cur_tab : !llvm.ptr
    %ct = llvm.load %ctp : !llvm.ptr -> i64
    %ctop = llvm.call @win_get(%cw, %c40) : (i64, i64) -> i64
    %cleft = llvm.call @win_get(%cw, %c48) : (i64, i64) -> i64
    %ch = llvm.call @win_get(%cw, %c56) : (i64, i64) -> i64
    %cw2 = llvm.call @win_get(%cw, %c64) : (i64, i64) -> i64
    %cbot = arith.addi %ctop, %ch : i64
    %cright = arith.addi %cleft, %cw2 : i64

    %leftward = arith.cmpi eq, %dir, %z : i64
    %upward = arith.cmpi eq, %dir, %two : i64
    %rightward = arith.cmpi eq, %dir, %three : i64
    %horizontal = arith.ori %leftward, %rightward : i1
    %negative = arith.ori %leftward, %upward : i1
    %near = arith.select %horizontal, %cleft, %ctop : i64
    %far = arith.select %horizontal, %cright, %cbot : i64
    %origin = arith.select %negative, %near, %far : i64
    %cross_start = arith.select %horizontal, %ctop, %cleft : i64
    %cross_end = arith.select %horizontal, %cbot, %cright : i64
    cf.cond_br %horizontal, ^cursor_row, ^cursor_col
  ^cursor_row:
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cursor = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cursor) : (i64) -> i64
    %rowoffp = llvm.mlir.addressof @g_rowoff : !llvm.ptr
    %rowoff = llvm.load %rowoffp : !llvm.ptr -> i64
    %line_row = llvm.call @fold_visible_row(%line) : (i64) -> i64
    %start_row = llvm.call @fold_visible_row(%rowoff) : (i64) -> i64
    %line_in_view = arith.maxui %line_row, %start_row : i64
    %row = arith.subi %line_in_view, %start_row : i64
    cf.br ^start(%row : i64)
  ^cursor_col:
    %column_cursorp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %column_cursor = llvm.load %column_cursorp : !llvm.ptr -> i64
    %col = llvm.call @screen_cursor_column(%column_cursor) : (i64) -> i64
    %coloffp = llvm.mlir.addressof @g_coloff : !llvm.ptr
    %coloff = llvm.load %coloffp : !llvm.ptr -> i64
    %col_in_view = arith.maxui %col, %coloff : i64
    %rel_col = arith.subi %col_in_view, %coloff : i64
    %gutterp = llvm.mlir.addressof @g_gutter_width : !llvm.ptr
    %gutter = llvm.load %gutterp : !llvm.ptr -> i64
    %screen_col = arith.addi %rel_col, %gutter : i64
    cf.br ^start(%screen_col : i64)
  ^start(%offset: i64):
    %screen = arith.addi %cross_start, %offset : i64
    %cross_last = arith.subi %cross_end, %one : i64
    %point = arith.minui %screen, %cross_last : i64
    cf.br ^loop(%z, %m1, %m1, %m1 : i64, i64, i64, i64)
  ^loop(%i: i64, %best: i64, %bdist: i64, %bcross: i64):
    %done = arith.cmpi uge, %i, %max : i64
    cf.cond_br %done, ^finish(%best : i64), ^chk
  ^chk:
    %wa = llvm.call @win_get(%i, %z) : (i64, i64) -> i64
    %wt = llvm.call @win_get(%i, %c72) : (i64, i64) -> i64
    %b1 = arith.cmpi ne, %wa, %z : i64
    %b2 = arith.cmpi eq, %wt, %ct : i64
    %ok = arith.andi %b1, %b2 : i1
    cf.cond_br %ok, ^eval, ^next(%best, %bdist, %bcross : i64, i64, i64)
  ^eval:
    %wtop = llvm.call @win_get(%i, %c40) : (i64, i64) -> i64
    %wleft = llvm.call @win_get(%i, %c48) : (i64, i64) -> i64
    %wh = llvm.call @win_get(%i, %c56) : (i64, i64) -> i64
    %ww = llvm.call @win_get(%i, %c64) : (i64, i64) -> i64
    %wbot = arith.addi %wtop, %wh : i64
    %wright = arith.addi %wleft, %ww : i64

    %wnear = arith.select %horizontal, %wleft, %wtop : i64
    %wfar = arith.select %horizontal, %wright, %wbot : i64
    %edge = arith.select %negative, %wfar, %wnear : i64
    %before = arith.cmpi ule, %edge, %origin : i64
    %after = arith.cmpi uge, %edge, %origin : i64
    %beside = arith.select %negative, %before, %after : i1
    %wstart = arith.select %horizontal, %wtop, %wleft : i64
    %wend = arith.select %horizontal, %wbot, %wright : i64
    %overlap_start = arith.cmpi ult, %wstart, %cross_end : i64
    %overlap_end = arith.cmpi ult, %cross_start, %wend : i64
    %overlap = arith.andi %overlap_start, %overlap_end : i1
    %visible = arith.cmpi ne, %ww, %z : i64
    %match = arith.andi %beside, %overlap : i1
    %eligible = arith.andi %match, %visible : i1
    cf.cond_br %eligible, ^compare, ^next(%best, %bdist, %bcross : i64, i64, i64)
  ^compare:
    %forward = arith.subi %edge, %origin : i64
    %back = arith.subi %origin, %edge : i64
    %dist = arith.select %negative, %back, %forward : i64
    // Along the same edge, prefer the pane aligned with the screen cursor.
    %wlast = arith.subi %wend, %one : i64
    %low = arith.minui %point, %wlast : i64
    %high = arith.maxui %point, %wstart : i64
    %cross = arith.subi %high, %low : i64
    %closer = arith.cmpi ult, %dist, %bdist : i64
    %tie = arith.cmpi eq, %dist, %bdist : i64
    %better_aligned = arith.cmpi ult, %cross, %bcross : i64
    %tiebreak = arith.andi %tie, %better_aligned : i1
    %take = arith.ori %closer, %tiebreak : i1
    %nb = arith.select %take, %i, %best : i64
    %nd = arith.select %take, %dist, %bdist : i64
    %nc = arith.select %take, %cross, %bcross : i64
    cf.br ^next(%nb, %nd, %nc : i64, i64, i64)
  ^next(%pick: i64, %distance: i64, %alignment: i64):
    %ni = arith.addi %i, %one : i64
    cf.br ^loop(%ni, %pick, %distance, %alignment : i64, i64, i64, i64)
  ^finish(%winner: i64):
    %found = arith.cmpi sge, %winner, %z : i64
    cf.cond_br %found, ^go(%winner : i64), ^out
  ^go(%w2: i64):
    %act = llvm.call @win_activate(%w2) : (i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %z : i64
  }

// ---------------------------------------------------------------------------
// Tabpages (never refuse switching on dirty buffers!)
// ---------------------------------------------------------------------------
  llvm.func @tab_activate_pos(%pos: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %tcp = llvm.mlir.addressof @g_tab_count : !llvm.ptr
    %tc = llvm.load %tcp : !llvm.ptr -> i64
    %valid = arith.cmpi ult, %pos, %tc : i64
    %posp = llvm.mlir.addressof @g_tab_cur_pos : !llvm.ptr
    %current = llvm.load %posp : !llvm.ptr -> i64
    %other = arith.cmpi ne, %current, %pos : i64
    %change = arith.andi %valid, %other : i1
    cf.cond_br %change, ^go, ^out
  ^go:
    // Save current window & buffer before leaving current tab
    %svb = llvm.call @buf_save_active() : () -> i64
    %svw = llvm.call @win_save_active() : () -> i64
    %loaded = llvm.call @tab_load_pos(%pos) : (i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %z : i64
  }

  llvm.func internal @tab_at(%pos: i64) -> i64 {
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %top = llvm.mlir.addressof @g_tab_order : !llvm.ptr
    %base = llvm.load %top : !llvm.ptr -> i64
    %off = arith.muli %pos, %c8 : i64
    %addr = arith.addi %base, %off : i64
    %tab = llvm.call @ld64(%addr) : (i64) -> i64
    llvm.return %tab : i64
  }

  // Load an existing tab after its predecessor's view has been saved.
  llvm.func @tab_load_pos(%pos: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64

    %tpp = llvm.mlir.addressof @g_tab_cur_pos : !llvm.ptr
    llvm.store %pos, %tpp : i64, !llvm.ptr
    %tid = llvm.call @tab_at(%pos) : (i64) -> i64
    %ctp = llvm.mlir.addressof @g_cur_tab : !llvm.ptr
    llvm.store %tid, %ctp : i64, !llvm.ptr

    %awin = llvm.call @tab_get(%tid, %c16) : (i64, i64) -> i64
    %focused = llvm.call @win_focus(%awin) : (i64) -> i64
    llvm.return %z : i64
  }

  // Move by a signed number of tabs, wrapping in tabline order.
  llvm.func @tab_cycle(%delta: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %tcp = llvm.mlir.addressof @g_tab_count : !llvm.ptr
    %tc = llvm.load %tcp : !llvm.ptr -> i64
    %multi = arith.cmpi ugt, %tc, %one : i64
    cf.cond_br %multi, ^go, ^out
  ^go:
    %tpp = llvm.mlir.addressof @g_tab_cur_pos : !llvm.ptr
    %cur = llvm.load %tpp : !llvm.ptr -> i64
    %step = arith.remsi %delta, %tc : i64
    %base = arith.addi %cur, %tc : i64
    %shifted = arith.addi %base, %step : i64
    %pos = arith.remui %shifted, %tc : i64
    %activated = llvm.call @tab_activate_pos(%pos) : (i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %z : i64
  }

  llvm.func @tab_goto(%one_based: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %pos = arith.subi %one_based, %one : i64
    %r = llvm.call @tab_activate_pos(%pos) : (i64) -> i64
    llvm.return %r : i64
  }

  // Open a new tabpage (:tabnew [file] / :tabe [file] / Oil Ctrl-T).
  // %path == 0 creates a new empty unnamed buffer; otherwise opens/reuses %path.
  llvm.func @tab_new_path(%path: i64) -> i64 {
    %require_existing = arith.constant false
    %result = llvm.call @tab_new_for_path(%path, %require_existing) : (i64,i1) -> i64
    llvm.return %result : i64
  }

  llvm.func internal @tab_new_for_path(%path: i64, %require_existing: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c72 = llvm.mlir.constant(72 : i64) : i64
    %c80 = llvm.mlir.constant(80 : i64) : i64
    %false = llvm.mlir.constant(false) : i1

    %tcp = llvm.mlir.addressof @g_tab_count : !llvm.ptr
    %tc = llvm.load %tcp : !llvm.ptr -> i64
    %nt = llvm.call @tab_alloc() : () -> i64
    %tab_ok = arith.cmpi sge, %nt, %z : i64
    cf.cond_br %tab_ok, ^alloc_win, ^out
  ^alloc_win:
    %nw = llvm.call @win_alloc() : () -> i64
    %win_ok = arith.cmpi sge, %nw, %z : i64
    cf.cond_br %win_ok, ^alloc_node, ^release_tab
  ^alloc_node:
    %nn = llvm.call @node_alloc() : () -> i64
    %node_ok = arith.cmpi sge, %nn, %z : i64
    cf.cond_br %node_ok, ^prepare, ^release_win
  ^prepare:
    %loaded = llvm.call @buf_open_for_view(%path, %false, %require_existing, %false) : (i64,i1,i1,i1) -> i64
    %load_ok = arith.cmpi sge, %loaded, %z : i64
    cf.cond_br %load_ok, ^wire(%loaded : i64), ^release_node
  ^release_node:
    %rn = llvm.call @node_set(%nn, %z, %z) : (i64, i64, i64) -> i64
    cf.br ^release_win
  ^release_win:
    %rw = llvm.call @win_set(%nw, %z, %z) : (i64, i64, i64) -> i64
    cf.br ^release_tab
  ^release_tab:
    %rt = llvm.call @tab_set(%nt, %z, %z) : (i64, i64, i64) -> i64
    cf.br ^out
  ^wire(%buf: i64):
    llvm.call @win_init_child_view(%nw, %buf, %false) : (i64, i64, i1) -> ()
    // Leaf node -> nw
    %n1 = llvm.call @node_set(%nn, %c8, %z) : (i64, i64, i64) -> i64
    %n2 = llvm.call @node_set(%nn, %c16, %nw) : (i64, i64, i64) -> i64
    %n3 = llvm.call @node_set(%nn, %c40, %m1) : (i64, i64, i64) -> i64
    // Window -> buf, tab = nt, node = nn
    %w2 = llvm.call @win_set(%nw, %c72, %nt) : (i64, i64, i64) -> i64
    %w3 = llvm.call @win_set(%nw, %c80, %nn) : (i64, i64, i64) -> i64
    // Tab -> root = nn, active_win = nw, win_count = 1
    %t1 = llvm.call @tab_set(%nt, %c8, %nn) : (i64, i64, i64) -> i64
    %t2 = llvm.call @tab_set(%nt, %c16, %nw) : (i64, i64, i64) -> i64
    %t3 = llvm.call @tab_set(%nt, %c24, %one) : (i64, i64, i64) -> i64

    // Insert %nt right after g_tab_cur_pos in g_tab_order
    %tpp = llvm.mlir.addressof @g_tab_cur_pos : !llvm.ptr
    %curpos = llvm.load %tpp : !llvm.ptr -> i64
    %inspos = arith.addi %curpos, %one : i64
    %top = llvm.mlir.addressof @g_tab_order : !llvm.ptr
    %obase = llvm.load %top : !llvm.ptr -> i64
    cf.br ^shift(%tc : i64)
  ^shift(%i: i64):
    %done = arith.cmpi ule, %i, %inspos : i64
    cf.cond_br %done, ^insert, ^sbody(%i : i64)
  ^sbody(%i2: i64):
    %prev = arith.subi %i2, %one : i64
    %poff = arith.muli %prev, %c8 : i64
    %ioff = arith.muli %i2, %c8 : i64
    %pa = arith.addi %obase, %poff : i64
    %ia = arith.addi %obase, %ioff : i64
    %pv = llvm.call @ld64(%pa) : (i64) -> i64
    %sv = llvm.call @st64(%ia, %pv) : (i64, i64) -> i64
    cf.br ^shift(%prev : i64)
  ^insert:
    %insoff = arith.muli %inspos, %c8 : i64
    %insa = arith.addi %obase, %insoff : i64
    %st = llvm.call @st64(%insa, %nt) : (i64, i64) -> i64
    %ntc = arith.addi %tc, %one : i64
    llvm.store %ntc, %tcp : i64, !llvm.ptr
    // Activate new tab
    %act = llvm.call @tab_load_pos(%inspos) : (i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %z : i64
  }

  llvm.func @tab_new() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %r = llvm.call @tab_new_path(%z) : (i64) -> i64
    llvm.return %r : i64
  }

  llvm.func internal @tab_release(%tab: i64) {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %root_field = llvm.mlir.constant(8 : i64) : i64
    %cwd_field = llvm.mlir.constant(32 : i64) : i64
    %root = llvm.call @tab_get(%tab, %root_field) : (i64, i64) -> i64
    %released = llvm.call @node_free_subtree(%root) : (i64) -> i64
    %cwd = llvm.call @tab_get(%tab, %cwd_field) : (i64, i64) -> i64
    %owned = llvm.inttoptr %cwd : i64 to !llvm.ptr
    llvm.call @free(%owned) : (!llvm.ptr) -> ()
    %clear = llvm.call @tab_set(%tab, %cwd_field, %zero) : (i64, i64, i64) -> i64
    %inactive = llvm.call @tab_set(%tab, %zero, %zero) : (i64, i64, i64) -> i64
    llvm.return
  }

  // Close one tab. An unaddressed close (including the last split) passes
  // the current position; addressed closes can leave the active view intact.
  llvm.func internal @tab_close_at(%pos: i64, %force: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %tcp = llvm.mlir.addressof @g_tab_count : !llvm.ptr
    %tc = llvm.load %tcp : !llvm.ptr -> i64
    %multi = arith.cmpi ugt, %tc, %one : i64
    cf.cond_br %multi, ^prepare, ^last
  ^last:
    %mp = llvm.mlir.addressof @m_last_tab : !llvm.ptr
    %c21 = llvm.mlir.constant(21 : i64) : i64
    %st = llvm.call @set_status_global(%mp, %c21) : (!llvm.ptr, i64) -> i64
    llvm.return %z : i64
  ^prepare:
    %ct = llvm.call @tab_at(%pos) : (i64) -> i64
    %same_tab = arith.constant false
    %can_close = llvm.call @can_close_views(%ct, %same_tab, %m1, %force) : (i64, i1, i64, i64) -> i1
    cf.cond_br %can_close, ^check_current, ^refused
  ^refused:
    llvm.return %z : i64
  ^check_current:
    %tpp = llvm.mlir.addressof @g_tab_cur_pos : !llvm.ptr
    %current = llvm.load %tpp : !llvm.ptr -> i64
    %closing_current = arith.cmpi eq, %current, %pos : i64
    cf.cond_br %closing_current, ^save, ^close
  ^save:
    %svb = llvm.call @buf_save_active() : () -> i64
    cf.br ^close
  ^close:
    llvm.call @tab_release(%ct) : (i64) -> ()

    %top = llvm.mlir.addressof @g_tab_order : !llvm.ptr
    %obase = llvm.load %top : !llvm.ptr -> i64
    %ntc = arith.subi %tc, %one : i64
    cf.br ^shift(%pos : i64)
  ^shift(%i: i64):
    %done = arith.cmpi uge, %i, %ntc : i64
    cf.cond_br %done, ^finish, ^sbody(%i : i64)
  ^sbody(%i2: i64):
    %nxt = arith.addi %i2, %one : i64
    %noff = arith.muli %nxt, %c8 : i64
    %ioff = arith.muli %i2, %c8 : i64
    %na = arith.addi %obase, %noff : i64
    %ia = arith.addi %obase, %ioff : i64
    %nv = llvm.call @ld64(%na) : (i64) -> i64
    %sv = llvm.call @st64(%ia, %nv) : (i64, i64) -> i64
    cf.br ^shift(%nxt : i64)
  ^finish:
    llvm.store %ntc, %tcp : i64, !llvm.ptr
    cf.cond_br %closing_current, ^activate, ^keep
  ^keep:
    %removed_before = arith.cmpi ult, %pos, %current : i64
    %shift = arith.extui %removed_before : i1 to i64
    %kept_pos = arith.subi %current, %shift : i64
    llvm.store %kept_pos, %tpp : i64, !llvm.ptr
    llvm.return %z : i64
  ^activate:
    %lastp = arith.subi %ntc, %one : i64
    %newpos = arith.minui %pos, %lastp : i64
    %act = llvm.call @tab_load_pos(%newpos) : (i64) -> i64
    llvm.return %z : i64
  }

  // Close all tabs except the addressed tab (:tabonly).
  llvm.func internal @tab_only_at(%pos: i64, %force: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %tcp = llvm.mlir.addressof @g_tab_count : !llvm.ptr
    %tc = llvm.load %tcp : !llvm.ptr -> i64
    %multi = arith.cmpi ugt, %tc, %one : i64
    cf.cond_br %multi, ^do, ^out
  ^do:
    %ct = llvm.call @tab_at(%pos) : (i64) -> i64
    %other_tabs = arith.constant true
    %can_close = llvm.call @can_close_views(%ct, %other_tabs, %m1, %force) : (i64, i1, i64, i64) -> i1
    cf.cond_br %can_close, ^check_current, ^out
  ^check_current:
    %tpp = llvm.mlir.addressof @g_tab_cur_pos : !llvm.ptr
    %current = llvm.load %tpp : !llvm.ptr -> i64
    %same = arith.cmpi eq, %current, %pos : i64
    cf.cond_br %same, ^close, ^save
  ^save:
    %svb = llvm.call @buf_save_active() : () -> i64
    cf.br ^close
  ^close:
    %top = llvm.mlir.addressof @g_tab_order : !llvm.ptr
    %obase = llvm.load %top : !llvm.ptr -> i64
    cf.br ^loop(%z : i64)
  ^loop(%i: i64):
    %done = arith.cmpi uge, %i, %tc : i64
    cf.cond_br %done, ^fin, ^chk(%i : i64)
  ^chk(%i2: i64):
    %off = arith.muli %i2, %c8 : i64
    %addr = arith.addi %obase, %off : i64
    %tid = llvm.call @ld64(%addr) : (i64) -> i64
    %keep = arith.cmpi eq, %tid, %ct : i64
    %ni = arith.addi %i2, %one : i64
    cf.cond_br %keep, ^loop(%ni : i64), ^kill(%tid, %ni : i64, i64)
  ^kill(%tid2: i64, %ni2: i64):
    llvm.call @tab_release(%tid2) : (i64) -> ()
    cf.br ^loop(%ni2 : i64)
  ^fin:
    %st0 = llvm.call @st64(%obase, %ct) : (i64, i64) -> i64
    llvm.store %one, %tcp : i64, !llvm.ptr
    cf.cond_br %same, ^keep, ^activate
  ^keep:
    llvm.store %z, %tpp : i64, !llvm.ptr
    cf.br ^out
  ^activate:
    %active = llvm.call @tab_load_pos(%z) : (i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %z : i64
  }

// ---------------------------------------------------------------------------
// Oil split/tab entrypoints built cleanly on real windows & tabpages
// ---------------------------------------------------------------------------
  // A staged name or synthetic parent row does not identify a file to open.
  llvm.func internal @oil_window_file_path() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %limit = llvm.mlir.constant(4096 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %id = llvm.call @oil_entry_at_row(%line) : (i64) -> i64
    %entry = arith.cmpi sge, %id, %z : i64
    cf.cond_br %entry, ^kind, ^none
  ^kind:
    %type = llvm.call @oil_field(%id, %c8) : (i64, i64) -> i64
    %isdir = arith.cmpi eq, %type, %one : i64
    cf.cond_br %isdir, ^none, ^check_path
  ^check_path:
    %name = llvm.call @oil_name(%id) : (i64) -> i64
    %ocp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %ocp : !llvm.ptr -> i64
    %name_len = llvm.call @strlen(%name) : (i64) -> i64
    %cwd_len = llvm.call @strlen(%cwd) : (i64) -> i64
    %tail = arith.subi %cwd_len, %one : i64
    %last = llvm.call @load_byte(%cwd, %tail) : (i64, i64) -> i64
    %trailing_slash = arith.cmpi eq, %last, %slash : i64
    %separator = arith.select %trailing_slash, %z, %one : i64
    %prefix_len = arith.addi %cwd_len, %separator : i64
    %first = llvm.call @load_byte(%name, %z) : (i64, i64) -> i64
    %absolute = arith.cmpi eq, %first, %slash : i64
    %prefix = arith.select %absolute, %z, %prefix_len : i64
    %total = arith.addi %prefix, %name_len : i64
    %fits = arith.cmpi ult, %total, %limit : i64
    cf.cond_br %fits, ^join, ^too_long
  ^too_long:
    %long = llvm.mlir.constant(-36 : i64) : i64
    %reported = llvm.call @document_open_error(%long) : (i64) -> i64
    cf.br ^none
  ^join:
    %p2p = llvm.mlir.addressof @g_oil_path2 : !llvm.ptr
    %full = llvm.load %p2p : !llvm.ptr -> i64
    %path = llvm.call @path_join(%full, %cwd, %name) : (i64, i64, i64) -> i64
    llvm.return %path : i64
  ^none:
    llvm.return %z : i64
  }

  llvm.func @oil_edit_split_open(%dir: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %path = llvm.call @oil_window_file_path() : () -> i64
    %valid = arith.cmpi ne, %path, %z : i64
    cf.cond_br %valid, ^open, ^done
  ^open:
    %required = arith.constant true
    %split = llvm.call @win_split_for_path(%dir, %path, %z, %required) : (i64,i64,i64,i1) -> i64
    cf.br ^done
  ^done:
    llvm.return %z : i64
  }

  llvm.func @oil_tab_open() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %path = llvm.call @oil_window_file_path() : () -> i64
    %valid = arith.cmpi ne, %path, %z : i64
    cf.cond_br %valid, ^open, ^done
  ^open:
    %required = arith.constant true
    %tab = llvm.call @tab_new_for_path(%path, %required) : (i64,i1) -> i64
    cf.br ^done
  ^done:
    llvm.return %z : i64
  }

// ---------------------------------------------------------------------------
// Tabline and multi-window pane rendering
// ---------------------------------------------------------------------------
  llvm.func @emit_cup(%row1: i64, %col1: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %esc = llvm.mlir.constant(27 : i64) : i64
    %lb = llvm.mlir.constant(91 : i64) : i64
    %semi = llvm.mlir.constant(59 : i64) : i64
    %hh = llvm.mlir.constant(72 : i64) : i64
    %a1 = llvm.call @append_char(%esc) : (i64) -> i64
    %a2 = llvm.call @append_char(%lb) : (i64) -> i64
    %a3 = llvm.call @append_number(%row1) : (i64) -> i64
    %a4 = llvm.call @append_char(%semi) : (i64) -> i64
    %a5 = llvm.call @append_number(%col1) : (i64) -> i64
    %a6 = llvm.call @append_char(%hh) : (i64) -> i64
    llvm.return %z : i64
  }

  llvm.func @render_tabline() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c43 = llvm.mlir.constant(43 : i64) : i64
    %c58 = llvm.mlir.constant(58 : i64) : i64
    %c360 = llvm.mlir.constant(360 : i64) : i64
    %c368 = llvm.mlir.constant(368 : i64) : i64

    %cup = llvm.call @emit_cup(%one, %one) : (i64, i64) -> i64
    %tcp = llvm.mlir.addressof @g_tab_count : !llvm.ptr
    %tc = llvm.load %tcp : !llvm.ptr -> i64
    %tpp = llvm.mlir.addressof @g_tab_cur_pos : !llvm.ptr
    %curpos = llvm.load %tpp : !llvm.ptr -> i64
    %top = llvm.mlir.addressof @g_tab_order : !llvm.ptr
    %obase = llvm.load %top : !llvm.ptr -> i64
    %out_lenp = llvm.mlir.addressof @g_out_len : !llvm.ptr
    %line_start = llvm.load %out_lenp : !llvm.ptr -> i64
    %colsp = llvm.mlir.addressof @g_cols : !llvm.ptr
    %cols = llvm.load %colsp : !llvm.ptr -> i64
    %current_number = arith.addi %curpos, %one : i64
    %current_digits = llvm.call @digits_count(%current_number) : (i64) -> i64
    %current_min = arith.addi %current_digits, %c4 : i64
    %compact = arith.cmpi ult, %cols, %current_min : i64
    cf.cond_br %compact, ^number_only, ^loop(%z, %z : i64, i64)
  ^number_only:
    %compact_rev = llvm.mlir.addressof @esc_rev : !llvm.ptr
    %compact_style = llvm.call @append_global(%compact_rev, %c4) : (!llvm.ptr, i64) -> i64
    %number_start = llvm.load %out_lenp : !llvm.ptr -> i64
    %compact_num = llvm.call @append_number(%current_number) : (i64) -> i64
    %compact_drawn = llvm.call @finish_text_span(%number_start, %cols) : (i64, i64) -> i64
    %compact_reset = llvm.mlir.addressof @esc_reset : !llvm.ptr
    %compact_normal = llvm.call @append_global(%compact_reset, %c4) : (!llvm.ptr, i64) -> i64
    cf.br ^endline
  ^loop(%i: i64, %used: i64):
    %done = arith.cmpi uge, %i, %tc : i64
    %full = arith.cmpi uge, %used, %cols : i64
    // A long earlier label must not make the active tab disappear.
    %pending = arith.cmpi ule, %i, %curpos : i64
    %left = arith.subi %cols, %used : i64
    %crowded = arith.cmpi ult, %left, %current_min : i64
    %has_prefix = arith.cmpi ne, %used, %z : i64
    %blocked = arith.andi %pending, %crowded : i1
    %restart = arith.andi %blocked, %has_prefix : i1
    cf.cond_br %restart, ^show_current, ^check_end
  ^show_current:
    llvm.store %line_start, %out_lenp : i64, !llvm.ptr
    cf.br ^loop(%curpos, %z : i64, i64)
  ^check_end:
    %stop_tabs = arith.ori %done, %full : i1
    cf.cond_br %stop_tabs, ^endline, ^tab(%i : i64)
  ^tab(%i2: i64):
    %off = arith.muli %i2, %c8 : i64
    %taddr = arith.addi %obase, %off : i64
    %tid = llvm.call @ld64(%taddr) : (i64) -> i64
    %awin = llvm.call @tab_get(%tid, %c16) : (i64, i64) -> i64
    %bidx = llvm.call @win_get(%awin, %c8) : (i64, i64) -> i64
    %iscur = arith.cmpi eq, %i2, %curpos : i64
    cf.cond_br %iscur, ^rev, ^plain
  ^rev:
    %rp = llvm.mlir.addressof @esc_rev : !llvm.ptr
    %ar = llvm.call @append_global(%rp, %c4) : (!llvm.ptr, i64) -> i64
    cf.br ^label
  ^plain:
    %rsp = llvm.mlir.addressof @esc_reset : !llvm.ptr
    %ar2 = llvm.call @append_global(%rsp, %c4) : (!llvm.ptr, i64) -> i64
    cf.br ^label
  ^label:
    %label_start = llvm.load %out_lenp : !llvm.ptr -> i64
    %sp1 = llvm.call @append_char(%c32) : (i64) -> i64
    %num = arith.addi %i2, %one : i64
    %an = llvm.call @append_number(%num) : (i64) -> i64
    %col = llvm.call @append_char(%c58) : (i64) -> i64
    %isoil = llvm.call @buf_get(%bidx, %c360) : (i64, i64) -> i64
    %oilon = arith.cmpi ne, %isoil, %z : i64
    cf.cond_br %oilon, ^oilname, ^filename
  ^oilname:
    %olp = llvm.mlir.addressof @s_oil_label : !llvm.ptr
    %c5 = llvm.mlir.constant(5 : i64) : i64
    %ao = llvm.call @append_global(%olp, %c5) : (!llvm.ptr, i64) -> i64
    cf.br ^dirtychk
  ^filename:
    %ne = llvm.call @buf_get(%bidx, %c32) : (i64, i64) -> i64
    %hasn = arith.cmpi ne, %ne, %z : i64
    cf.cond_br %hasn, ^pathbase, ^noname
  ^pathbase:
    %p = llvm.call @buf_get(%bidx, %c24) : (i64, i64) -> i64
    %plen = llvm.call @strlen(%p) : (i64) -> i64
    %sl = llvm.call @path_last_slash(%p, %plen) : (i64, i64) -> i64
    %hassl = arith.cmpi sge, %sl, %z : i64
    %baseoff = arith.addi %sl, %one : i64
    %startoff = arith.select %hassl, %baseoff, %z : i64
    %bptr = arith.addi %p, %startoff : i64
    %blen = arith.subi %plen, %startoff : i64
    %ap = llvm.call @append_output(%bptr, %blen) : (i64, i64) -> i64
    cf.br ^dirtychk
  ^noname:
    %unp = llvm.mlir.addressof @s_unnamed : !llvm.ptr
    %c9 = llvm.mlir.constant(9 : i64) : i64
    %au = llvm.call @append_global(%unp, %c9) : (!llvm.ptr, i64) -> i64
    cf.br ^dirtychk
  ^dirtychk:
    %d = llvm.call @buf_get(%bidx, %c40) : (i64, i64) -> i64
    %isd = arith.cmpi ne, %d, %z : i64
    cf.cond_br %isd, ^plus, ^closelabel
  ^plus:
    %sp2 = llvm.call @append_char(%c32) : (i64) -> i64
    %pl = llvm.call @append_char(%c43) : (i64) -> i64
    cf.br ^closelabel
  ^closelabel:
    %sp3 = llvm.call @append_char(%c32) : (i64) -> i64
    %remaining = arith.subi %cols, %used : i64
    %drawn = llvm.call @finish_text_span(%label_start, %remaining) : (i64, i64) -> i64
    %next_col = arith.addi %used, %drawn : i64
    %rsp2 = llvm.mlir.addressof @esc_reset : !llvm.ptr
    %ar3 = llvm.call @append_global(%rsp2, %c4) : (!llvm.ptr, i64) -> i64
    %ni = arith.addi %i2, %one : i64
    cf.br ^loop(%ni, %next_col : i64, i64)
  ^endline:
    // The enclosing frame is already clear; EL here can erase the last digit
    // or label cell when it occupies the right margin.
    llvm.return %z : i64
  }

  // Render a single window pane (text rows + vertical border + statusline).
  llvm.func @render_window_pane(%w: i64, %active_w: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c56 = llvm.mlir.constant(56 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64

    %top = llvm.call @win_get(%w, %c40) : (i64, i64) -> i64
    %left = llvm.call @win_get(%w, %c48) : (i64, i64) -> i64
    %height = llvm.call @win_get(%w, %c56) : (i64, i64) -> i64
    %width = llvm.call @win_get(%w, %c64) : (i64, i64) -> i64

    %isact = arith.cmpi eq, %w, %active_w : i64
    %fit = arith.cmpi ne, %w, %active_w : i64
    %activate = arith.constant false
    %wcur = llvm.call @win_load_saved_view(%w, %fit, %activate) : (i64, i1, i1) -> i64
    %trows = arith.subi %height, %one : i64

    cf.cond_br %isact, ^active_geometry, ^geometry(%width : i64)
  ^active_geometry:
    %active_width = llvm.call @render_preview_listing_width(%width, %trows) : (i64, i64) -> i64
    cf.br ^geometry(%active_width : i64)
  ^geometry(%listing_width: i64):
    %preview = arith.cmpi ult, %listing_width, %width : i64
    %count = llvm.call @line_count_now() : () -> i64
    %viewport = llvm.call @search_preview_view(%trows, %listing_width, %count, %isact) : (i64,i64,i64,i1) -> !llvm.struct<(i64,i64)>
    %rowoff = llvm.extractvalue %viewport[0] : !llvm.struct<(i64,i64)>
    %coloff = llvm.extractvalue %viewport[1] : !llvm.struct<(i64,i64)>
    %view = llvm.call @fold_view_start(%rowoff) : (i64) -> !llvm.struct<(i64,i64,i64)>
    %top_line = llvm.extractvalue %view[0] : !llvm.struct<(i64,i64,i64)>
    %first_span = llvm.extractvalue %view[1] : !llvm.struct<(i64,i64,i64)>
    %span_limit = llvm.extractvalue %view[2] : !llvm.struct<(i64,i64,i64)>
    %syns = llvm.call @syntax_sync(%rowoff, %trows) : (i64,i64) -> i64
    %bidx = llvm.call @win_get(%w, %c8) : (i64, i64) -> i64
    %svs = llvm.call @buf_save_slot(%bidx) : (i64) -> i64
    %gutter = llvm.call @render_gutter_width(%count, %listing_width) : (i64, i64) -> i64
    %oil_width = llvm.call @render_oil_pane_columns(%listing_width, %gutter) : (i64, i64) -> i64
    %pad = llvm.mlir.constant(true) : i1
    %colsp = llvm.mlir.addressof @g_cols : !llvm.ptr
    %tcols = llvm.load %colsp : !llvm.ptr -> i64
    %rend = arith.addi %left, %width : i64
    %hasbar = arith.cmpi ult, %rend, %tcols : i64
    %col1 = arith.addi %left, %one : i64
    cf.cond_br %preview, ^prepare_preview, ^rloop(%z, %top_line, %first_span : i64, i64, i64)
  ^prepare_preview:
    %adj = llvm.call @oil_preview_adjust_rowoff(%trows) : (i64) -> i64
    cf.br ^rloop(%z, %top_line, %first_span : i64, i64, i64)
  ^rloop(%r: i64, %idx: i64, %span: i64):
    %done = arith.cmpi uge, %r, %trows : i64
    cf.cond_br %done, ^statline, ^rbody
  ^rbody:
    %srow = arith.addi %top, %r : i64
    %srow1 = arith.addi %srow, %one : i64
    %cup = llvm.call @emit_cup(%srow1, %col1) : (i64, i64) -> i64
    %step = llvm.call @fold_view_step(%idx, %span, %span_limit) : (i64, i64, i64) -> !llvm.struct<(i64,i64)>
    %next_line = llvm.extractvalue %step[0] : !llvm.struct<(i64,i64)>
    %next_span = llvm.extractvalue %step[1] : !llvm.struct<(i64,i64)>
    %folded = arith.cmpi ne, %next_span, %span : i64
    %exists = arith.cmpi ult, %idx, %count : i64
    cf.cond_br %exists, ^docline, ^emptycheck
  ^docline:
    %dlr = llvm.call @render_document_line(%idx, %count, %listing_width, %gutter, %oil_width, %coloff, %pad, %isact, %folded) : (i64, i64, i64, i64, i64, i64, i1, i1, i1) -> i64
    cf.cond_br %preview, ^previewrow, ^bar
  ^emptycheck:
    cf.cond_br %preview, ^emptyrow, ^tilde
  ^emptyrow:
    %emptysp = llvm.call @emit_spaces(%listing_width) : (i64) -> i64
    cf.br ^previewrow
  ^previewrow:
    %remaining = arith.subi %width, %listing_width : i64
    %preview_width = arith.subi %remaining, %one : i64
    %pr = llvm.call @render_oil_preview_row(%r, %preview_width) : (i64, i64) -> i64
    cf.br ^bar
  ^tilde:
    %tp = llvm.mlir.addressof @s_tilde : !llvm.ptr
    %at = llvm.call @append_global(%tp, %one) : (!llvm.ptr, i64) -> i64
    %wm1 = arith.subi %width, %one : i64
    %es = llvm.call @emit_spaces(%wm1) : (i64) -> i64
    cf.br ^bar
  ^bar:
    cf.cond_br %hasbar, ^emitbar, ^rnext
  ^emitbar:
    %bp = llvm.mlir.addressof @s_bar : !llvm.ptr
    %ab = llvm.call @append_global(%bp, %one) : (!llvm.ptr, i64) -> i64
    cf.br ^rnext
  ^rnext:
    %nr = arith.addi %r, %one : i64
    cf.br ^rloop(%nr, %next_line, %next_span : i64, i64, i64)
  ^statline:
    cf.cond_br %preview, ^preview_image, ^panestatus
  ^preview_image:
    %image_start = arith.addi %col1, %listing_width : i64
    %image_width = arith.subi %rend, %image_start : i64
    %image = llvm.call @term_image_draw(%top, %image_start, %image_width, %trows) : (i64, i64, i64, i64) -> i64
    cf.br ^panestatus
  ^panestatus:
    %statrow0 = arith.addi %top, %trows : i64
    %statrow1 = arith.addi %statrow0, %one : i64
    %cup2 = llvm.call @emit_cup(%statrow1, %col1) : (i64, i64) -> i64
    %revp = llvm.mlir.addressof @esc_rev : !llvm.ptr
    %ar = llvm.call @append_global(%revp, %c4) : (!llvm.ptr, i64) -> i64
    // Record output length before statusline text so we can pad/clip cleanly
    %olp = llvm.mlir.addressof @g_out_len : !llvm.ptr
    %start_out = llvm.load %olp : !llvm.ptr -> i64
    %dirtyp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    %dirty = llvm.load %dirtyp : !llvm.ptr -> i64
    %isdirty = arith.cmpi ne, %dirty, %z : i64
    cf.cond_br %isdirty, ^sdirty, ^smode
  ^sdirty:
    %dmp = llvm.mlir.addressof @s_dirty_mark : !llvm.ptr
    %ad = llvm.call @append_global(%dmp, %c4) : (!llvm.ptr, i64) -> i64
    cf.br ^smode
  ^smode:
    %oap = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %oa = llvm.load %oap : !llvm.ptr -> i64
    %inoil = arith.cmpi ne, %oa, %z : i64
    cf.cond_br %preview, ^spreview, ^checkoil
  ^spreview:
    %svp = llvm.mlir.addressof @s_preview : !llvm.ptr
    %p9 = llvm.mlir.constant(9 : i64) : i64
    %av = llvm.call @append_global(%svp, %p9) : (!llvm.ptr, i64) -> i64
    cf.br ^sname
  ^checkoil:
    cf.cond_br %inoil, ^soil, ^snotoil
  ^soil:
    %olp2 = llvm.mlir.addressof @s_oil_label : !llvm.ptr
    %c5 = llvm.mlir.constant(5 : i64) : i64
    %ao = llvm.call @append_global(%olp2, %c5) : (!llvm.ptr, i64) -> i64
    cf.br ^sname
  ^snotoil:
    %mp = llvm.mlir.addressof @g_mode : !llvm.ptr
    %mode = llvm.load %mp : !llvm.ptr -> i64
    %isins0 = arith.cmpi eq, %mode, %one : i64
    %isins = arith.andi %isins0, %isact : i1
    cf.cond_br %isins, ^sins, ^snorm
  ^sins:
    %ilp = llvm.mlir.addressof @s_insert : !llvm.ptr
    %ai = llvm.call @append_global(%ilp, %c8) : (!llvm.ptr, i64) -> i64
    cf.br ^sname
  ^snorm:
    %nlp = llvm.mlir.addressof @s_normal : !llvm.ptr
    %an = llvm.call @append_global(%nlp, %c8) : (!llvm.ptr, i64) -> i64
    cf.br ^sname
  ^sname:
    cf.cond_br %inoil, ^soilpath, ^schkname
  ^soilpath:
    %ocp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %ocwd = llvm.load %ocp : !llvm.ptr -> i64
    %oclen = llvm.call @strlen(%ocwd) : (i64) -> i64
    %aoc = llvm.call @append_output(%ocwd, %oclen) : (i64, i64) -> i64
    cf.br ^spos
  ^schkname:
    %pnp = llvm.mlir.addressof @g_path_nonempty : !llvm.ptr
    %pn = llvm.load %pnp : !llvm.ptr -> i64
    %named = arith.cmpi ne, %pn, %z : i64
    cf.cond_br %named, ^snamed, ^sunnamed
  ^snamed:
    %pp = llvm.mlir.addressof @g_path : !llvm.ptr
    %path = llvm.load %pp : !llvm.ptr -> i64
    %plen = llvm.call @strlen(%path) : (i64) -> i64
    %ap = llvm.call @append_output(%path, %plen) : (i64, i64) -> i64
    cf.br ^spos
  ^sunnamed:
    %unp = llvm.mlir.addressof @s_unnamed : !llvm.ptr
    %c9 = llvm.mlir.constant(9 : i64) : i64
    %au = llvm.call @append_global(%unp, %c9) : (!llvm.ptr, i64) -> i64
    cf.br ^spos
  ^spos:
    %sp3 = llvm.mlir.addressof @s_spaces : !llvm.ptr
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %asp = llvm.call @append_global(%sp3, %c3) : (!llvm.ptr, i64) -> i64
    %cline = llvm.call @current_line(%wcur) : (i64) -> i64
    %cl1 = arith.addi %cline, %one : i64
    %an1 = llvm.call @append_number(%cl1) : (i64) -> i64
    %slp = llvm.mlir.addressof @s_slash : !llvm.ptr
    %asl = llvm.call @append_global(%slp, %one) : (!llvm.ptr, i64) -> i64
    %an2 = llvm.call @append_number(%count) : (i64) -> i64
    %written = llvm.call @finish_text_span(%start_out, %width) : (i64, i64) -> i64
    %rem = arith.subi %width, %written : i64
    %es2 = llvm.call @emit_spaces(%rem) : (i64) -> i64
    %rstp = llvm.mlir.addressof @esc_reset : !llvm.ptr
    %arst = llvm.call @append_global(%rstp, %c4) : (!llvm.ptr, i64) -> i64
    cf.cond_br %hasbar, ^statbar, ^out
  ^statbar:
    %bp2 = llvm.mlir.addressof @s_bar : !llvm.ptr
    %ab2 = llvm.call @append_global(%bp2, %one) : (!llvm.ptr, i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %gutter : i64
  }

  // Render all panes of the current tab (called when win_count > 1 or tab_count > 1).
  llvm.func @render_multi_window(%cursor_col: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c56 = llvm.mlir.constant(56 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c72 = llvm.mlir.constant(72 : i64) : i64
    %maxw = llvm.mlir.constant(64 : i64) : i64

    %svb = llvm.call @buf_save_active() : () -> i64
    %svw = llvm.call @win_save_active() : () -> i64
    %lc = llvm.call @layout_compute() : () -> i64

    %lenp = llvm.mlir.addressof @g_out_len : !llvm.ptr
    llvm.store %z, %lenp : i64, !llvm.ptr
    %ti = llvm.call @term_emit_title() : () -> i64
    %sy = llvm.call @term_sync_on() : () -> i64
    %lcl = llvm.call @term_link_close() : () -> i64
    %h = llvm.mlir.addressof @esc_home : !llvm.ptr
    %ah = llvm.call @append_global(%h, %c3) : (!llvm.ptr, i64) -> i64
    %rst = llvm.mlir.addressof @esc_reset : !llvm.ptr
    %ar = llvm.call @append_global(%rst, %c4) : (!llvm.ptr, i64) -> i64
    %ac = llvm.call @term_frame_clear() : () -> i64

    // Draw tabline if > 1 tabs
    %tcp = llvm.mlir.addressof @g_tab_count : !llvm.ptr
    %tc = llvm.load %tcp : !llvm.ptr -> i64
    %rowsp = llvm.mlir.addressof @g_rows : !llvm.ptr
    %rows = llvm.load %rowsp : !llvm.ptr -> i64
    %hastabs = llvm.call @tabline_visible(%rows, %tc) : (i64, i64) -> i1
    cf.cond_br %hastabs, ^tline, ^panes
  ^tline:
    %tl = llvm.call @render_tabline() : () -> i64
    cf.br ^panes
  ^panes:
    %ctp = llvm.mlir.addressof @g_cur_tab : !llvm.ptr
    %ct = llvm.load %ctp : !llvm.ptr -> i64
    %cwp = llvm.mlir.addressof @g_cur_win : !llvm.ptr
    %cw = llvm.load %cwp : !llvm.ptr -> i64
    %modep = llvm.mlir.addressof @g_mode : !llvm.ptr
    %saved_mode = llvm.load %modep : !llvm.ptr -> i64

    cf.br ^wloop(%z, %z : i64, i64)
  ^wloop(%i: i64, %active_gutter: i64):
    %done = arith.cmpi uge, %i, %maxw : i64
    cf.cond_br %done, ^restore, ^wchk(%i : i64)
  ^wchk(%i2: i64):
    %wa = llvm.call @win_get(%i2, %z) : (i64, i64) -> i64
    %wt = llvm.call @win_get(%i2, %c72) : (i64, i64) -> i64
    %b1 = arith.cmpi ne, %wa, %z : i64
    %b2 = arith.cmpi eq, %wt, %ct : i64
    %ok = arith.andi %b1, %b2 : i1
    cf.cond_br %ok, ^visible, ^wnext(%i2, %active_gutter : i64, i64)
  ^visible:
    %width = llvm.call @win_get(%i2, %c64) : (i64, i64) -> i64
    %has_width = arith.cmpi ne, %width, %z : i64
    cf.cond_br %has_width, ^draw(%i2 : i64), ^wnext(%i2, %active_gutter : i64, i64)
  ^draw(%i3: i64):
    %gutter = llvm.call @render_window_pane(%i3, %cw) : (i64, i64) -> i64
    %is_active = arith.cmpi eq, %i3, %cw : i64
    %next_gutter = arith.select %is_active, %gutter, %active_gutter : i64
    cf.br ^wnext(%i3, %next_gutter : i64, i64)
  ^wnext(%i4: i64, %gw: i64):
    %ni = arith.addi %i4, %one : i64
    cf.br ^wloop(%ni, %gw : i64, i64)
  ^restore:
    // Restore active window state after drawing the other panes.
    %already_fitted = arith.constant false
    %acur = llvm.call @win_load_saved_view(%cw, %already_fitted, %already_fitted) : (i64, i1, i1) -> i64
    %rop = llvm.mlir.addressof @g_rowoff : !llvm.ptr
    %aro = llvm.load %rop : !llvm.ptr -> i64
    %cop = llvm.mlir.addressof @g_coloff : !llvm.ptr
    %aco = llvm.load %cop : !llvm.ptr -> i64
    llvm.store %saved_mode, %modep : i64, !llvm.ptr
    %gwp = llvm.mlir.addressof @g_gutter_width : !llvm.ptr
    llvm.store %active_gutter, %gwp : i64, !llvm.ptr

    // Draw command / message line on bottom row (g_rows)
    %colsp = llvm.mlir.addressof @g_cols : !llvm.ptr
    %cols = llvm.load %colsp : !llvm.ptr -> i64
    %qf = llvm.call @qf_draw(%rows, %cols) : (i64,i64) -> i1
    %cupm = llvm.call @emit_cup(%rows, %one) : (i64, i64) -> i64
    %eolp = llvm.mlir.addressof @esc_eol : !llvm.ptr
    %ae = llvm.call @append_global(%eolp, %c3) : (!llvm.ptr, i64) -> i64
    %message_start = llvm.load %lenp : !llvm.ptr -> i64

    %c2 = llvm.mlir.constant(2 : i64) : i64
    %iscmd = arith.cmpi eq, %saved_mode, %c2 : i64
    cf.cond_br %iscmd, ^cmdmsg, ^chksearch
  ^cmdmsg:
    %cmd_cells = llvm.call @render_command_prompt(%message_start, %cols) : (i64,i64) -> i64
    cf.br ^prompt_cursor(%cmd_cells : i64)
  ^chksearch:
    %iss = arith.cmpi eq, %saved_mode, %c3 : i64
    cf.cond_br %iss, ^smsg, ^plainmsg
  ^smsg:
    %search_cells = llvm.call @render_search_prompt(%message_start, %cols) : (i64,i64) -> i64
    cf.br ^prompt_cursor(%search_cells : i64)
  ^prompt_cursor(%cells: i64):
    %after_prompt = arith.addi %cells, %one : i64
    %prompt_col = arith.minui %after_prompt, %cols : i64
    %prompt_cup = llvm.call @emit_frame_cursor(%rows, %prompt_col) : (i64,i64) -> i64
    cf.br ^finish
  ^plainmsg:
    %stp = llvm.mlir.addressof @g_status : !llvm.ptr
    %stbuf = llvm.load %stp : !llvm.ptr -> i64
    %stlp = llvm.mlir.addressof @g_status_len : !llvm.ptr
    %stlen = llvm.load %stlp : !llvm.ptr -> i64
    %asm = llvm.call @append_output(%stbuf, %stlen) : (i64, i64) -> i64
    %message_cells = llvm.call @finish_text_span(%message_start, %cols) : (i64, i64) -> i64

    // Position cursor inside active window
    %wtop = llvm.call @win_get(%cw, %c40) : (i64, i64) -> i64
    %wleft = llvm.call @win_get(%cw, %c48) : (i64, i64) -> i64
    %wheight = llvm.call @win_get(%cw, %c56) : (i64, i64) -> i64
    %wwidth = llvm.call @win_get(%cw, %c64) : (i64, i64) -> i64
    %textrows = arith.subi %wheight, %one : i64
    %listing_width = llvm.call @render_preview_listing_width(%wwidth, %textrows) : (i64, i64) -> i64
    %preview = arith.cmpi ult, %listing_width, %wwidth : i64
    cf.cond_br %preview, ^prevcursor, ^doccursor
  ^prevcursor:
    %bar_left = arith.addi %wleft, %listing_width : i64
    %preview_left = arith.addi %bar_left, %one : i64
    %pc = llvm.call @render_oil_preview_cursor(%wtop, %preview_left) : (i64, i64) -> i64
    cf.br ^finish
  ^doccursor:
    %cline = llvm.call @current_line(%acur) : (i64) -> i64
    %cursor_row = llvm.call @fold_visible_row(%cline) : (i64) -> i64
    %top_row = llvm.call @fold_visible_row(%aro) : (i64) -> i64
    %drow0 = arith.subi %cursor_row, %top_row : i64
    %drow1 = arith.addi %wtop, %drow0 : i64
    %drow = arith.addi %drow1, %one : i64
    %dcol0 = arith.subi %cursor_col, %aco : i64
    %oil_width = llvm.call @render_oil_pane_columns(%wwidth, %active_gutter) : (i64, i64) -> i64
    %prefix = arith.addi %oil_width, %active_gutter : i64
    %col0 = arith.addi %prefix, %dcol0 : i64
    %right = arith.subi %wwidth, %one : i64
    %over = arith.cmpi ugt, %col0, %right : i64
    %pane_col = arith.select %over, %right, %col0 : i64
    %dcol2 = arith.addi %wleft, %pane_col : i64
    %dcol = arith.addi %dcol2, %one : i64
    %cupd = llvm.call @emit_frame_cursor(%drow, %dcol) : (i64,i64) -> i64
    cf.br ^finish
  ^finish:
    %fl = llvm.call @finish_render() : () -> i64
    llvm.return %z : i64
  }
