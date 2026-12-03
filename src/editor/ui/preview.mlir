  llvm.mlir.global internal constant @s_oil_image_unavailable("[Image preview unavailable]") : !llvm.array<27 x i8>
  llvm.mlir.global internal constant @m_preview_failed("Could not load preview") : !llvm.array<22 x i8>
  llvm.mlir.global internal constant @m_preview_truncated("Preview truncated") : !llvm.array<17 x i8>

  llvm.mlir.global internal @g_oil_preview_entry(0 : i64) : i64
  llvm.mlir.global internal @g_oil_preview_render_row(0 : i64) : i64
  llvm.mlir.global internal @g_oil_preview_render_byte(0 : i64) : i64
  llvm.mlir.global internal @g_oil_preview_top_row(0 : i64) : i64
  llvm.mlir.global internal @g_oil_preview_top_byte(0 : i64) : i64
  llvm.mlir.global internal @g_oil_preview_max_width(0 : i64) : i64
  llvm.mlir.global internal @g_oil_preview_width_tabstop(0 : i64) : i64

  llvm.func @preview_count() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %cp = llvm.mlir.addressof @g_oil_preview_lines : !llvm.ptr
    %cached = llvm.load %cp : !llvm.ptr -> i64
    %known = arith.cmpi sge, %cached, %c0 : i64
    cf.cond_br %known, ^out(%cached : i64), ^measure
  ^measure:
    %lp = llvm.mlir.addressof @g_oil_preview_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %len, %c0 : i64
    cf.cond_br %empty, ^out(%c0 : i64), ^scan
  ^scan:
    %bp = llvm.mlir.addressof @g_oil_preview : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %count = llvm.call @count_lf(%buf, %len) : (i64,i64) -> i64
    %off = arith.subi %len, %c1 : i64
    %lastb = llvm.call @load_byte(%buf, %off) : (i64,i64) -> i64
    %lastnl = arith.cmpi eq, %lastb, %c10 : i64
    %extra = arith.select %lastnl, %c0, %c1 : i64
    %total = arith.addi %count, %extra : i64
    llvm.store %total, %cp : i64, !llvm.ptr
    cf.br ^out(%total : i64)
  ^out(%lines: i64):
    llvm.return %lines : i64
  }
  // A preview needs a listing column, a separator, and a preview column.
  llvm.func @oil_preview_left_width(%width: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %room = arith.cmpi ugt, %width, %two : i64
    %avail = arith.subi %width, %one : i64
    %half = arith.divui %avail, %two : i64
    %left = arith.select %room, %half, %width : i64
    llvm.return %left : i64
  }

  // Match local text buffers: CRLF is one line ending, but bare CR is a cell.
  llvm.func internal @preview_decode(%ptr: i64, %available: i64) -> !llvm.struct<(i64,i64)> {
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %cr = llvm.mlir.constant(13 : i64) : i64
    %scalar = llvm.call @utf8_decode(%ptr, %available) : (i64, i64) -> !llvm.struct<(i64,i64)>
    %cp = llvm.extractvalue %scalar[0] : !llvm.struct<(i64,i64)>
    %carriage = arith.cmpi eq, %cp, %cr : i64
    %has_next = arith.cmpi ugt, %available, %one : i64
    %maybe_pair = arith.andi %carriage, %has_next : i1
    cf.cond_br %maybe_pair, ^check_lf, ^out(%scalar : !llvm.struct<(i64,i64)>)
  ^check_lf:
    %next = llvm.call @load_byte(%ptr, %one) : (i64, i64) -> i64
    %pair = arith.cmpi eq, %next, %lf : i64
    %code = arith.select %pair, %lf, %cr : i64
    %size = arith.select %pair, %two, %one : i64
    %with_code = llvm.insertvalue %code, %scalar[0] : !llvm.struct<(i64,i64)>
    %decoded = llvm.insertvalue %size, %with_code[1] : !llvm.struct<(i64,i64)>
    cf.br ^out(%decoded : !llvm.struct<(i64,i64)>)
  ^out(%value: !llvm.struct<(i64,i64)>):
    llvm.return %value : !llvm.struct<(i64,i64)>
  }

  llvm.func @preview_max_line() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %tabstop = llvm.call @get_tabstop() : () -> i64
    %tabp = llvm.mlir.addressof @g_oil_preview_width_tabstop : !llvm.ptr
    %cached_tabstop = llvm.load %tabp : !llvm.ptr -> i64
    %wp = llvm.mlir.addressof @g_oil_preview_max_width : !llvm.ptr
    %known = arith.cmpi eq, %cached_tabstop, %tabstop : i64
    cf.cond_br %known, ^cached, ^start
  ^cached:
    %width = llvm.load %wp : !llvm.ptr -> i64
    llvm.return %width : i64
  ^start:
    %lp = llvm.mlir.addressof @g_oil_preview_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %bp = llvm.mlir.addressof @g_oil_preview : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    cf.br ^loop(%c0, %c0, %c0 : i64, i64, i64)
  ^loop(%i: i64, %cur: i64, %max: i64):
    %done = arith.cmpi uge, %i, %len : i64
    cf.cond_br %done, ^fin(%cur, %max : i64, i64), ^body
  ^body:
    %p = arith.addi %buf, %i : i64
    %available = arith.subi %len, %i : i64
    %decoded = llvm.call @preview_decode(%p, %available) : (i64, i64) -> !llvm.struct<(i64,i64)>
    %cp = llvm.extractvalue %decoded[0] : !llvm.struct<(i64,i64)>
    %nb = llvm.extractvalue %decoded[1] : !llvm.struct<(i64,i64)>
    %next_i = arith.addi %i, %nb : i64
    %nl = arith.cmpi eq, %cp, %c10 : i64
    cf.cond_br %nl, ^flush, ^measure
  ^flush:
    %nm = arith.maxui %cur, %max : i64
    cf.br ^loop(%next_i, %c0, %nm : i64, i64, i64)
  ^measure:
    %w = llvm.call @text_scalar_width(%cp, %cur, %tabstop) : (i64, i64, i64) -> i64
    %col = arith.addi %cur, %w : i64
    cf.br ^loop(%next_i, %col, %max : i64, i64, i64)
  ^fin(%last_width: i64, %max_width: i64):
    %r = arith.maxui %last_width, %max_width : i64
    llvm.store %r, %wp : i64, !llvm.ptr
    llvm.store %tabstop, %tabp : i64, !llvm.ptr
    llvm.return %r : i64
  }

  llvm.func @render_preview_line(%idx: i64, %width: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %tab = llvm.mlir.constant(9 : i64) : i64
    %nl_cp = llvm.mlir.constant(10 : i64) : i64
    %question = llvm.mlir.constant(63 : i64) : i64
    %hidden = llvm.mlir.constant(false) : i1
    %shown = llvm.mlir.constant(true) : i1
    %lp = llvm.mlir.addressof @g_oil_preview_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %bp = llvm.mlir.addressof @g_oil_preview : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    // Sequential draws start at the latest line; redraws and backward pages
    // start at the previous viewport edge instead of rescanning the prefix.
    %rowp = llvm.mlir.addressof @g_oil_preview_render_row : !llvm.ptr
    %bytep = llvm.mlir.addressof @g_oil_preview_render_byte : !llvm.ptr
    %old_row = llvm.load %rowp : !llvm.ptr -> i64
    %old_byte = llvm.load %bytep : !llvm.ptr -> i64
    %toprowp = llvm.mlir.addressof @g_oil_preview_top_row : !llvm.ptr
    %topbytep = llvm.mlir.addressof @g_oil_preview_top_byte : !llvm.ptr
    %old_top_row = llvm.load %toprowp : !llvm.ptr -> i64
    %old_top_byte = llvm.load %topbytep : !llvm.ptr -> i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %first = arith.cmpi eq, %idx, %c0 : i64
    cf.cond_br %first, ^save(%c0 : i64), ^anchor
  ^anchor:
    %before_top = arith.cmpi ult, %idx, %old_top_row : i64
    cf.cond_br %before_top, ^rewind(%old_top_row, %old_top_byte : i64, i64), ^forward_anchor
  ^forward_anchor:
    %forward = arith.cmpi uge, %idx, %old_row : i64
    %from_row = arith.select %forward, %old_row, %old_top_row : i64
    %from_byte = arith.select %forward, %old_byte, %old_top_byte : i64
    cf.br ^seek(%from_row, %from_byte : i64, i64)
  ^rewind(%rewind_row: i64, %start_at: i64):
    %reached = arith.cmpi eq, %rewind_row, %idx : i64
    cf.cond_br %reached, ^save(%start_at : i64), ^rewind_line
  ^rewind_line:
    %prev_row = arith.subi %rewind_row, %one : i64
    // Skip the previous line's own terminator. Since idx is nonzero,
    // there is another LF before it that marks the previous line's start.
    %terminator = arith.subi %start_at, %one : i64
    %lf_byte = arith.constant 10 : i8
    %prior_lf = llvm.call @scan_byte_reverse(%buf, %c0, %terminator, %lf_byte) : (i64, i64, i64, i8) -> i64
    %prev_start = arith.addi %prior_lf, %one : i64
    cf.br ^rewind(%prev_row, %prev_start : i64, i64)
  ^seek(%row: i64, %at: i64):
    %found = arith.cmpi eq, %row, %idx : i64
    %past = arith.cmpi eq, %at, %len : i64
    %stop = arith.ori %found, %past : i1
    cf.cond_br %stop, ^save(%at : i64), ^seek_next
  ^seek_next:
    %end = llvm.call @line_end_at(%buf, %len, %at) : (i64, i64, i64) -> i64
    %after = arith.addi %end, %one : i64
    %next_start = arith.minui %after, %len : i64
    %next_row = arith.addi %row, %one : i64
    cf.br ^seek(%next_row, %next_start : i64, i64)
  ^save(%start: i64):
    llvm.store %idx, %rowp : i64, !llvm.ptr
    llvm.store %start, %bytep : i64, !llvm.ptr
    %rowoffp = llvm.mlir.addressof @g_oil_preview_rowoff : !llvm.ptr
    %rowoff = llvm.load %rowoffp : !llvm.ptr -> i64
    %at_top = arith.cmpi eq, %idx, %rowoff : i64
    cf.cond_br %at_top, ^save_top, ^columns
  ^save_top:
    llvm.store %idx, %toprowp : i64, !llvm.ptr
    llvm.store %start, %topbytep : i64, !llvm.ptr
    %coloff = llvm.mlir.addressof @g_oil_preview_coloff : !llvm.ptr
    %offset = llvm.load %coloff : !llvm.ptr -> i64
    %scrolled = arith.cmpi ne, %offset, %c0 : i64
    cf.cond_br %scrolled, ^clamp_col, ^columns
  ^clamp_col:
    %max_width = llvm.call @preview_max_line() : () -> i64
    %whole_width = arith.maxui %max_width, %width : i64
    %max_offset = arith.subi %whole_width, %width : i64
    %clamped = arith.minui %offset, %max_offset : i64
    llvm.store %clamped, %coloff : i64, !llvm.ptr
    cf.br ^columns
  ^columns:
    %cop = llvm.mlir.addressof @g_oil_preview_coloff : !llvm.ptr
    %co = llvm.load %cop : !llvm.ptr -> i64
    %limit = arith.addi %co, %width : i64
    %tabstop = llvm.call @get_tabstop() : () -> i64
    cf.br ^loop(%start, %c0, %hidden : i64, i64, i1)
  ^loop(%pos: i64, %col: i64, %base_shown: i1):
    %at_end = arith.cmpi uge, %pos, %len : i64
    cf.cond_br %at_end, ^pad(%col : i64), ^decode
  ^decode:
    %ptr = arith.addi %buf, %pos : i64
    %available = arith.subi %len, %pos : i64
    %decoded = llvm.call @preview_decode(%ptr, %available) : (i64, i64) -> !llvm.struct<(i64,i64)>
    %cp = llvm.extractvalue %decoded[0] : !llvm.struct<(i64,i64)>
    %nb = llvm.extractvalue %decoded[1] : !llvm.struct<(i64,i64)>
    %nl = arith.cmpi eq, %cp, %nl_cp : i64
    cf.cond_br %nl, ^pad(%col : i64), ^measure
  ^measure:
    %next = arith.addi %pos, %nb : i64
    %w = llvm.call @text_scalar_width(%cp, %col, %tabstop) : (i64, i64, i64) -> i64
    %mark = arith.cmpi eq, %w, %c0 : i64
    cf.cond_br %mark, ^combining, ^cell
  ^combining:
    cf.cond_br %base_shown, ^raw(%col : i64), ^loop(%next, %col, %hidden : i64, i64, i1)
  ^cell:
    %full = arith.cmpi uge, %col, %limit : i64
    cf.cond_br %full, ^pad(%col : i64), ^bounds
  ^bounds:
    %r = arith.addi %col, %w : i64
    %left_of_view = arith.cmpi ule, %r, %co : i64
    cf.cond_br %left_of_view, ^loop(%next, %r, %hidden : i64, i64, i1), ^visible
  ^visible:
    %is_tab = arith.cmpi eq, %cp, %tab : i64
    %left = arith.cmpi ult, %col, %co : i64
    %as_spaces = arith.ori %is_tab, %left : i1
    %over = arith.cmpi ugt, %r, %limit : i64
    cf.cond_br %as_spaces, ^spaces, ^check_right
  ^spaces:
    %from = arith.maxui %col, %co : i64
    %to = arith.minui %r, %limit : i64
    %ns = arith.subi %to, %from : i64
    %sp = llvm.call @emit_spaces(%ns) : (i64) -> i64
    cf.cond_br %over, ^pad(%to : i64), ^loop(%next, %to, %is_tab : i64, i64, i1)
  ^check_right:
    cf.cond_br %over, ^pad(%col : i64), ^check_printable
  ^check_printable:
    %printable = llvm.call @text_scalar_printable(%cp) : (i64) -> i1
    cf.cond_br %printable, ^raw(%r : i64), ^replacement
  ^raw(%next_col: i64):
    %ap = llvm.call @append_output(%ptr, %nb) : (i64, i64) -> i64
    cf.br ^loop(%next, %next_col, %shown : i64, i64, i1)
  ^replacement:
    %sub = llvm.call @append_char(%question) : (i64) -> i64
    cf.br ^loop(%next, %r, %shown : i64, i64, i1)
  ^pad(%stop_col: i64):
    %inside = arith.cmpi ugt, %stop_col, %co : i64
    %used = arith.select %inside, %stop_col, %co : i64
    %rem = arith.subi %limit, %used : i64
    %spaces = llvm.call @emit_spaces(%rem) : (i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @oil_preview_clear() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %lp = llvm.mlir.addressof @g_oil_preview_len : !llvm.ptr
    %cp = llvm.mlir.addressof @g_oil_preview_cursor : !llvm.ptr
    %rp = llvm.mlir.addressof @g_oil_preview_rowoff : !llvm.ptr
    %op = llvm.mlir.addressof @g_oil_preview_coloff : !llvm.ptr
    %ip = llvm.mlir.addressof @g_oil_image_len : !llvm.ptr
    %zp = llvm.mlir.addressof @g_oil_preview_z : !llvm.ptr
    %linesp = llvm.mlir.addressof @g_oil_preview_lines : !llvm.ptr
    %rowp = llvm.mlir.addressof @g_oil_preview_render_row : !llvm.ptr
    %bytep = llvm.mlir.addressof @g_oil_preview_render_byte : !llvm.ptr
    %toprowp = llvm.mlir.addressof @g_oil_preview_top_row : !llvm.ptr
    %topbytep = llvm.mlir.addressof @g_oil_preview_top_byte : !llvm.ptr
    %tabp = llvm.mlir.addressof @g_oil_preview_width_tabstop : !llvm.ptr
    %unknown = llvm.mlir.constant(-1 : i64) : i64
    llvm.store %unknown, %linesp : i64, !llvm.ptr
    llvm.store %c0, %rowp : i64, !llvm.ptr
    llvm.store %c0, %bytep : i64, !llvm.ptr
    llvm.store %c0, %toprowp : i64, !llvm.ptr
    llvm.store %c0, %topbytep : i64, !llvm.ptr
    llvm.store %c0, %tabp : i64, !llvm.ptr
    llvm.store %c0, %ip : i64, !llvm.ptr
    llvm.store %c0, %zp : i64, !llvm.ptr
    llvm.store %c0, %lp : i64, !llvm.ptr
    llvm.store %c0, %cp : i64, !llvm.ptr
    llvm.store %c0, %rp : i64, !llvm.ptr
    llvm.store %c0, %op : i64, !llvm.ptr
    llvm.return %c0 : i64
  }

  llvm.func internal @preview_append_name(%name: i64, %nlen: i64, %isdir: i1) -> i1 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %bp = llvm.mlir.addressof @g_oil_preview : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_oil_preview_len : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %cp = llvm.mlir.addressof @g_oil_preview_cap : !llvm.ptr
    %cap = llvm.load %cp : !llvm.ptr -> i64
    // Encode directly when the worst case fits. Near the end, use the
    // actual escaped size so complete names aren't dropped needlessly.
    %extra = arith.select %isdir, %two, %one : i64
    %worst = arith.muli %nlen, %two : i64
    %required = arith.addi %worst, %extra : i64
    %remaining = arith.subi %cap, %len : i64
    %dst = arith.addi %buf, %len : i64
    %fits = arith.cmpi ule, %required, %remaining : i64
    cf.cond_br %fits, ^encode, ^check_minimum
  ^check_minimum:
    %minimum = arith.addi %nlen, %extra : i64
    %room = arith.cmpi ule, %minimum, %remaining : i64
    cf.cond_br %room, ^encode_scratch, ^full
  ^encode_scratch:
    %scratchp = llvm.alloca %worst x i8 : (i64) -> !llvm.ptr
    %scratch = llvm.ptrtoint %scratchp : !llvm.ptr to i64
    %actual = llvm.call @oil_encode_name(%scratch, %name, %nlen) : (i64, i64, i64) -> i64
    %needed = arith.addi %actual, %extra : i64
    %fits_exactly = arith.cmpi ule, %needed, %remaining : i64
    cf.cond_br %fits_exactly, ^copy, ^full
  ^copy:
    %copied = llvm.call @memcpy(%dst, %scratch, %actual) : (i64, i64, i64) -> i64
    cf.br ^finish_name(%actual : i64)
  ^encode:
    %used = llvm.call @oil_encode_name(%dst, %name, %nlen) : (i64, i64, i64) -> i64
    cf.br ^finish_name(%used : i64)
  ^finish_name(%size: i64):
    %end = arith.addi %len, %size : i64
    cf.cond_br %isdir, ^directory, ^newline(%end : i64)
  ^directory:
    %w = llvm.call @store_byte(%buf, %end, %slash) : (i64, i64, i64) -> i64
    %after_slash = arith.addi %end, %one : i64
    cf.br ^newline(%after_slash : i64)
  ^newline(%pos: i64):
    %nl = llvm.call @store_byte(%buf, %pos, %lf) : (i64, i64, i64) -> i64
    %after_nl = arith.addi %pos, %one : i64
    llvm.store %after_nl, %lp : i64, !llvm.ptr
    %saved = llvm.mlir.constant(true) : i1
    llvm.return %saved : i1
  ^full:
    %not_saved = llvm.mlir.constant(false) : i1
    llvm.return %not_saved : i1
  }

  llvm.func internal @oil_preview_scan_dir(%fd: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %reclen_at = llvm.mlir.constant(16 : i64) : i64
    %name_at = llvm.mlir.constant(19 : i64) : i64
    %dot = llvm.mlir.constant(46 : i64) : i64
    %batch_size = llvm.mlir.constant(16384 : i64) : i64
    %eintr = llvm.mlir.constant(-4 : i64) : i64
    %dp = llvm.mlir.addressof @g_oil_dirbuf : !llvm.ptr
    %dbuf = llvm.load %dp : !llvm.ptr -> i64
    %hp = llvm.mlir.addressof @g_oil_show_hidden : !llvm.ptr
    %show = llvm.load %hp : !llvm.ptr -> i64
    %hide = arith.cmpi eq, %show, %zero : i64
    cf.br ^read
  ^read:
    %rr = llvm.call @sys_getdents64(%fd, %dbuf, %batch_size) : (i64, i64, i64) -> i64
    %interrupted = arith.cmpi eq, %rr, %eintr : i64
    cf.cond_br %interrupted, ^read, ^read_status
  ^read_status:
    %done = arith.cmpi sle, %rr, %zero : i64
    cf.cond_br %done, ^close(%rr : i64), ^batch(%zero : i64)
  ^batch(%b: i64):
    %past = arith.cmpi uge, %b, %rr : i64
    cf.cond_br %past, ^read, ^entry
  ^entry:
    %record = arith.addi %dbuf, %b : i64
    %record_lenp = arith.addi %record, %reclen_at : i64
    %rlen = llvm.call @ld16(%record_lenp) : (i64) -> i64
    %name = arith.addi %record, %name_at : i64
    %first = llvm.call @load_byte(%name, %zero) : (i64, i64) -> i64
    %starts_dot = arith.cmpi eq, %first, %dot : i64
    cf.cond_br %starts_dot, ^hidden, ^type
  ^hidden:
    cf.cond_br %hide, ^next, ^dot_entries
  ^dot_entries:
    %second = llvm.call @load_byte(%name, %one) : (i64, i64) -> i64
    %is_dot = arith.cmpi eq, %second, %zero : i64
    %maybe_dotdot = arith.cmpi eq, %second, %dot : i64
    cf.cond_br %is_dot, ^next, ^dotdot_check
  ^dotdot_check:
    cf.cond_br %maybe_dotdot, ^dotdot, ^type
  ^dotdot:
    %third = llvm.call @load_byte(%name, %two) : (i64, i64) -> i64
    %is_dotdot = arith.cmpi eq, %third, %zero : i64
    cf.cond_br %is_dotdot, ^next, ^type
  ^type:
    %dflag = llvm.call @oil_dirent_is_dir(%fd, %record, %name) : (i64,i64,i64) -> i1
    %nlen = llvm.call @strlen(%name) : (i64) -> i64
    %saved = llvm.call @preview_append_name(%name, %nlen, %dflag) : (i64, i64, i1) -> i1
    cf.cond_br %saved, ^next, ^close(%one : i64)
  ^next:
    %b2 = arith.addi %b, %rlen : i64
    cf.br ^batch(%b2 : i64)
  ^close(%result: i64):
    %cl = llvm.call @sys_close(%fd) : (i64) -> i64
    llvm.return %result : i64
  }

  // Overflow keeps a prefix only when the helper completed successfully.
  llvm.func internal @remote_preview_capture(%op: i64, %url: i64, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %overflow = llvm.mlir.constant(-2 : i64) : i64
    %rc = llvm.call @remote_capture(%op, %url, %zero, %out, %cap, %lenp) : (i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %truncated = arith.cmpi eq, %rc, %overflow : i64
    %result = arith.select %truncated, %one, %rc : i64
    llvm.return %result : i64
  }

  llvm.func internal @remote_preview_dir(%url: i64, %scheme: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %dot = llvm.mlir.constant(46 : i64) : i64
    %op = llvm.mlir.addressof @s_op_list : !llvm.ptr
    %opi = llvm.ptrtoint %op : !llvm.ptr to i64
    %orp = llvm.mlir.addressof @g_remote_out : !llvm.ptr
    %out = llvm.load %orp : !llvm.ptr -> i64
    %orc = llvm.mlir.addressof @g_remote_out_cap : !llvm.ptr
    %cap = llvm.load %orc : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_remote_out_len : !llvm.ptr
    %rc = llvm.call @remote_preview_capture(%opi, %url, %out, %cap, %lp) : (i64,i64,i64,i64,!llvm.ptr) -> i64
    %bad = arith.cmpi slt, %rc, %c0 : i64
    cf.cond_br %bad, ^return(%rc : i64), ^init
  ^init:
    %len = llvm.load %lp : !llvm.ptr -> i64
    %np = llvm.mlir.addressof @g_oil_name : !llvm.ptr
    %name = llvm.load %np : !llvm.ptr -> i64
    %tp = llvm.mlir.addressof @g_oil_tmp : !llvm.ptr
    %tmp = llvm.load %tp : !llvm.ptr -> i64
    %kind_at = arith.addi %tmp, %c8 : i64
    %hp = llvm.mlir.addressof @g_oil_show_hidden : !llvm.ptr
    %show = llvm.load %hp : !llvm.ptr -> i64
    %hide = arith.cmpi eq, %show, %c0 : i64
    %not_trash = arith.constant false
    %hex_limit = llvm.call @oil_remote_name_hex_limit(%scheme, %not_trash) : (i64,i1) -> i64
    cf.br ^parse(%c0 : i64)
  ^parse(%pos: i64):
    %done = arith.cmpi uge, %pos, %len : i64
    cf.cond_br %done, ^return(%rc : i64), ^line
  ^line:
    %end = llvm.call @line_end_at(%out, %len, %pos) : (i64,i64,i64) -> i64
    %incomplete = arith.cmpi eq, %end, %len : i64
    cf.cond_br %incomplete, ^return(%rc : i64), ^decode
  ^decode:
    %nl = llvm.call @oil_parse_remote_record(%out, %pos, %end, %name, %tmp, %c0, %hex_limit) : (i64,i64,i64,i64,i64,i64,i64) -> i64
    %invalid = arith.cmpi slt, %nl, %c0 : i64
    cf.cond_br %invalid, ^next, ^visible
  ^visible:
    %first = llvm.call @load_byte(%name, %c0) : (i64, i64) -> i64
    %starts_dot = arith.cmpi eq, %first, %dot : i64
    %skip = arith.andi %starts_dot, %hide : i1
    cf.cond_br %skip, ^next, ^append
  ^append:
    %kind = llvm.call @ld64(%kind_at) : (i64) -> i64
    %isdir = arith.cmpi eq, %kind, %c1 : i64
    %saved = llvm.call @preview_append_name(%name, %nl, %isdir) : (i64, i64, i1) -> i1
    cf.cond_br %saved, ^next, ^return(%c1 : i64)
  ^next:
    %pn = arith.addi %end, %c1 : i64
    cf.br ^parse(%pn : i64)
  ^return(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @remote_preview_file(%url: i64) -> i64 {
    %op = llvm.mlir.addressof @s_op_get : !llvm.ptr
    %opi = llvm.ptrtoint %op : !llvm.ptr to i64
    %bp = llvm.mlir.addressof @g_oil_preview : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %cp = llvm.mlir.addressof @g_oil_preview_cap : !llvm.ptr
    %cap = llvm.load %cp : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_oil_preview_len : !llvm.ptr
    %rc = llvm.call @remote_preview_capture(%opi, %url, %buf, %cap, %lp) : (i64,i64,i64,i64,!llvm.ptr) -> i64
    llvm.return %rc : i64
  }

  llvm.func internal @oil_preview_local(%path: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %cwd = llvm.mlir.constant(-100 : i64) : i64
    // O_CLOEXEC | O_NONBLOCK | O_NOCTTY: a replaced path cannot make
    // the editor wait for a FIFO writer or acquire a controlling terminal.
    %flags = llvm.mlir.constant(526592 : i64) : i64
    %fd = llvm.call @sys_openat(%cwd, %path, %flags, %zero) : (i64, i64, i64, i64) -> i64
    %failed = arith.cmpi slt, %fd, %zero : i64
    cf.cond_br %failed, ^out(%fd : i64), ^stat
  ^stat:
    %empty_path = llvm.mlir.constant(4096 : i64) : i64
    %stat_type = llvm.mlir.constant(1 : i64) : i64
    %mo = llvm.mlir.constant(28 : i64) : i64
    %dir = llvm.mlir.constant(16384 : i64) : i64
    %type_mask = llvm.mlir.constant(61440 : i64) : i64
    %reg = llvm.mlir.constant(32768 : i64) : i64
    %pn = llvm.call @strlen(%path) : (i64) -> i64
    %empty = arith.addi %path, %pn : i64
    %stp = llvm.mlir.addressof @g_oil_statx : !llvm.ptr
    %st = llvm.load %stp : !llvm.ptr -> i64
    %rc = llvm.call @sys_statx(%fd, %empty, %empty_path, %stat_type, %st) : (i64, i64, i64, i64, i64) -> i64
    %bad = arith.cmpi slt, %rc, %zero : i64
    cf.cond_br %bad, ^close(%rc : i64), ^check_type
  ^check_type:
    %mp = arith.addi %st, %mo : i64
    %mode = llvm.call @ld16(%mp) : (i64) -> i64
    %kind = arith.andi %mode, %type_mask : i64
    %regular = arith.cmpi eq, %kind, %reg : i64
    %is_dir = arith.cmpi eq, %kind, %dir : i64
    cf.cond_br %regular, ^start, ^directory_check
  ^directory_check:
    %unsupported = llvm.mlir.constant(-95 : i64) : i64
    cf.cond_br %is_dir, ^directory, ^close(%unsupported : i64)
  ^directory:
    %scanned = llvm.call @oil_preview_scan_dir(%fd) : (i64) -> i64
    cf.br ^out(%scanned : i64)
  ^start:
    %bp = llvm.mlir.addressof @g_oil_preview : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %cp = llvm.mlir.addressof @g_oil_preview_cap : !llvm.ptr
    %cap = llvm.load %cp : !llvm.ptr -> i64
    %eintr = llvm.mlir.constant(-4 : i64) : i64
    %true = llvm.mlir.constant(true) : i1
    cf.br ^read(%zero : i64)
  ^read(%n: i64):
    %full = arith.cmpi eq, %n, %cap : i64
    cf.cond_br %full, ^probe_setup, ^chunk
  ^probe_setup:
    %scratchp = llvm.alloca %one x i8 : (i64) -> !llvm.ptr
    %scratch = llvm.ptrtoint %scratchp : !llvm.ptr to i64
    cf.br ^probe
  ^probe:
    %tail = llvm.call @sys_read(%fd, %scratch, %one) : (i64, i64, i64) -> i64
    %again = arith.cmpi eq, %tail, %eintr : i64
    cf.cond_br %again, ^probe, ^probe_status
  ^probe_status:
    %probe_error = arith.cmpi slt, %tail, %zero : i64
    cf.cond_br %probe_error, ^close(%tail : i64), ^probe_done
  ^probe_done:
    %complete_file = arith.cmpi eq, %tail, %zero : i64
    cf.br ^prepare(%n, %complete_file : i64, i1)
  ^chunk:
    %dst = arith.addi %buf, %n : i64
    %remaining = arith.subi %cap, %n : i64
    %r = llvm.call @sys_read(%fd, %dst, %remaining) : (i64, i64, i64) -> i64
    %retry = arith.cmpi eq, %r, %eintr : i64
    cf.cond_br %retry, ^read(%n : i64), ^result
  ^result:
    %err = arith.cmpi slt, %r, %zero : i64
    cf.cond_br %err, ^close(%r : i64), ^more
  ^more:
    %eof = arith.cmpi eq, %r, %zero : i64
    %used = arith.addi %n, %r : i64
    cf.cond_br %eof, ^prepare(%used, %true : i64, i1), ^read(%used : i64)
  ^prepare(%len: i64, %complete: i1):
    %closed = llvm.call @sys_close(%fd) : (i64) -> i64
    %img = llvm.call @term_image_prepare(%buf, %len, %complete) : (i64, i64, i1) -> i64
    %image = arith.cmpi sgt, %img, %zero : i64
    cf.cond_br %image, ^out(%zero : i64), ^nonimage
  ^nonimage:
    %unavailable = arith.cmpi slt, %img, %zero : i64
    %partial = arith.select %complete, %zero, %one : i64
    cf.cond_br %unavailable, ^notice, ^text(%len, %partial : i64, i64)
  ^notice:
    %noticep = llvm.mlir.addressof @s_oil_image_unavailable : !llvm.ptr
    %src = llvm.ptrtoint %noticep : !llvm.ptr to i64
    %size = llvm.mlir.constant(27 : i64) : i64
    %copy = llvm.call @memcpy(%buf, %src, %size) : (i64, i64, i64) -> i64
    cf.br ^text(%size, %zero : i64, i64)
  ^text(%text_len: i64, %text_result: i64):
    %lp = llvm.mlir.addressof @g_oil_preview_len : !llvm.ptr
    llvm.store %text_len, %lp : i64, !llvm.ptr
    cf.br ^out(%text_result : i64)
  ^close(%error: i64):
    %cl = llvm.call @sys_close(%fd) : (i64) -> i64
    cf.br ^out(%error : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @oil_agg_preview(%id: i64) -> i64 {
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c4096 = llvm.mlir.constant(4096 : i64) : i64
    %row = arith.addi %id, %c1 : i64
    %ap = llvm.mlir.addressof @g_trash_aliases : !llvm.ptr
    %ab = llvm.load %ap : !llvm.ptr -> i64
    %off = arith.muli %row, %c4096 : i64
    %alias = arith.addi %ab, %off : i64
    %result = llvm.call @oil_preview_local(%alias) : (i64) -> i64
    llvm.return %result : i64
  }

  llvm.func @oil_preview_load(%force: i1) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %path_cap = llvm.mlir.constant(4096 : i64) : i64
    %missing = llvm.mlir.constant(-95 : i64) : i64
    %too_long = llvm.mlir.constant(-36 : i64) : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %id = llvm.call @oil_entry_at_row(%line) : (i64) -> i64
    %entryp = llvm.mlir.addressof @g_oil_preview_entry : !llvm.ptr
    %old_id = llvm.load %entryp : !llvm.ptr -> i64
    %changed = arith.cmpi ne, %id, %old_id : i64
    %reload = arith.ori %changed, %force : i1
    cf.cond_br %reload, ^load, ^unchanged
  ^unchanged:
    llvm.return %c0 : i64
  ^load:
    llvm.store %id, %entryp : i64, !llvm.ptr
    %clr = llvm.call @oil_preview_clear() : () -> i64
    %valid_id = arith.cmpi sge, %id, %c0 : i64
    cf.cond_br %valid_id, ^kind, ^failed(%missing : i64)
  ^kind:
    %agp = llvm.mlir.addressof @g_trash_aggregate : !llvm.ptr
    %agv = llvm.load %agp : !llvm.ptr -> i64
    %isag = arith.cmpi ne, %agv, %c0 : i64
    cf.cond_br %isag, ^aggpv, ^normalpv
  ^aggpv:
    %agr = llvm.call @oil_agg_preview(%id) : (i64) -> i64
    cf.br ^check(%agr : i64)
  ^normalpv:
    %name = llvm.call @oil_name(%id) : (i64) -> i64
    %nlen = llvm.call @strlen(%name) : (i64) -> i64
    %ocp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %ocp : !llvm.ptr -> i64
    %clen = llvm.call @strlen(%cwd) : (i64) -> i64
    %last = arith.subi %clen, %c1 : i64
    %end = llvm.call @load_byte(%cwd, %last) : (i64, i64) -> i64
    %has_slash = arith.cmpi eq, %end, %slash : i64
    %sep = arith.select %has_slash, %c0, %c1 : i64
    %prefix = arith.addi %clen, %sep : i64
    %length = arith.addi %prefix, %nlen : i64
    %fits = arith.cmpi ult, %length, %path_cap : i64
    cf.cond_br %fits, ^join, ^failed(%too_long : i64)
  ^join:
    %p2p = llvm.mlir.addressof @g_oil_path2 : !llvm.ptr
    %full = llvm.load %p2p : !llvm.ptr -> i64
    %joined = llvm.call @path_join(%full, %cwd, %name) : (i64, i64, i64) -> i64
    %rm = llvm.call @remote_is(%cwd) : (i64) -> i64
    %remote = arith.cmpi ne, %rm, %c0 : i64
    cf.cond_br %remote, ^remote, ^local
  ^remote:
    %etype = llvm.call @oil_field(%id, %c8) : (i64,i64) -> i64
    %isdir = arith.cmpi eq, %etype, %c1 : i64
    cf.cond_br %isdir, ^rdir, ^rfile
  ^rdir:
    %rpd = llvm.call @remote_preview_dir(%full, %rm) : (i64,i64) -> i64
    cf.br ^check(%rpd : i64)
  ^rfile:
    %rpf = llvm.call @remote_preview_file(%full) : (i64) -> i64
    cf.br ^check(%rpf : i64)
  ^local:
    %pv = llvm.call @oil_preview_local(%full) : (i64) -> i64
    cf.br ^check(%pv : i64)
  ^check(%status: i64):
    %error = arith.cmpi slt, %status, %c0 : i64
    cf.cond_br %error, ^failed(%status : i64), ^check_truncated
  ^check_truncated:
    %truncated = arith.cmpi ne, %status, %c0 : i64
    cf.cond_br %truncated, ^truncated, ^done
  ^truncated:
    %truncated_msg = llvm.mlir.addressof @m_preview_truncated : !llvm.ptr
    %c17 = llvm.mlir.constant(17 : i64) : i64
    %ts = llvm.call @set_status_global(%truncated_msg, %c17) : (!llvm.ptr, i64) -> i64
    llvm.return %c0 : i64
  ^failed(%result: i64):
    %lp = llvm.mlir.addressof @g_oil_preview_len : !llvm.ptr
    llvm.store %c0, %lp : i64, !llvm.ptr
    %um = llvm.mlir.addressof @m_oil_preview_unavailable : !llvm.ptr
    %c39 = llvm.mlir.constant(39 : i64) : i64
    %absent = arith.cmpi eq, %result, %missing : i64
    %fm = llvm.mlir.addressof @m_preview_failed : !llvm.ptr
    %c22 = llvm.mlir.constant(22 : i64) : i64
    %msg = arith.select %absent, %um, %fm : !llvm.ptr
    %msg_len = arith.select %absent, %c39, %c22 : i64
    %us = llvm.call @set_status_global(%msg, %msg_len) : (!llvm.ptr, i64) -> i64
    llvm.return %result : i64
  ^done:
    %clear_status = llvm.call @set_status_len(%c0) : (i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @oil_preview_close() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %ap = llvm.mlir.addressof @g_oil_preview_active : !llvm.ptr
    llvm.store %c0, %ap : i64, !llvm.ptr
    %cl = llvm.call @oil_preview_clear() : () -> i64
    llvm.return %c0 : i64
  }

  llvm.func @oil_preview_toggle() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %ap = llvm.mlir.addressof @g_oil_preview_active : !llvm.ptr
    %a = llvm.load %ap : !llvm.ptr -> i64
    %on = arith.cmpi ne, %a, %c0 : i64
    cf.cond_br %on, ^close, ^open
  ^close:
    %cl = llvm.call @oil_preview_close() : () -> i64
    llvm.return %c0 : i64
  ^open:
    %force = arith.constant true
    %ld = llvm.call @oil_preview_load(%force) : (i1) -> i64
    %good = arith.cmpi eq, %ld, %c0 : i64
    cf.cond_br %good, ^activate, ^done
  ^activate:
    llvm.store %c1, %ap : i64, !llvm.ptr
    cf.br ^done
  ^done:
    llvm.return %c0 : i64
  }

  llvm.func @oil_preview_move(%delta: i64, %textrows: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %cnt = llvm.call @preview_count() : () -> i64
    %empty = arith.cmpi eq, %cnt, %c0 : i64
    cf.cond_br %empty, ^done, ^clamp
  ^clamp:
    %cp = llvm.mlir.addressof @g_oil_preview_cursor : !llvm.ptr
    %cur = llvm.load %cp : !llvm.ptr -> i64
    %want = arith.addi %cur, %delta : i64
    %neg = arith.cmpi slt, %want, %c0 : i64
    %last = arith.subi %cnt, %c1 : i64
    %over = arith.cmpi sgt, %want, %last : i64
    %w0 = arith.select %neg, %c0, %want : i64
    %new = arith.select %over, %last, %w0 : i64
    llvm.store %new, %cp : i64, !llvm.ptr
    %adjust = llvm.call @oil_preview_adjust_rowoff(%textrows) : (i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %c0 : i64
  }

  llvm.func @oil_preview_adjust_rowoff(%textrows: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %cp = llvm.mlir.addressof @g_oil_preview_cursor : !llvm.ptr
    %cur = llvm.load %cp : !llvm.ptr -> i64
    %rp = llvm.mlir.addressof @g_oil_preview_rowoff : !llvm.ptr
    %old = llvm.load %rp : !llvm.ptr -> i64
    %above = arith.cmpi ult, %cur, %old : i64
    %limit = arith.addi %old, %textrows : i64
    %below = arith.cmpi uge, %cur, %limit : i64
    %one_past = arith.addi %cur, %one : i64
    %bottom = arith.subi %one_past, %textrows : i64
    %new_bottom = arith.select %below, %bottom, %old : i64
    %new = arith.select %above, %cur, %new_bottom : i64
    llvm.store %new, %rp : i64, !llvm.ptr
    llvm.return %new : i64
  }

