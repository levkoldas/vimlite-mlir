  // Caller reserves up to twice the source length. Filename escapes never
  // inject a physical row separator into the editable listing.
  llvm.func internal @oil_encode_name(%dst: i64, %src: i64, %len: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %slash = llvm.mlir.constant(92 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %cr = llvm.mlir.constant(13 : i64) : i64
    %tab = llvm.mlir.constant(9 : i64) : i64
    %n = llvm.mlir.constant(110 : i64) : i64
    %r = llvm.mlir.constant(114 : i64) : i64
    %t = llvm.mlir.constant(116 : i64) : i64
    cf.br ^loop(%zero, %zero : i64,i64)
  ^loop(%i: i64, %at: i64):
    %done = arith.cmpi uge, %i, %len : i64
    cf.cond_br %done, ^return(%at : i64), ^encode
  ^encode:
    %b = llvm.call @load_byte(%src, %i) : (i64,i64) -> i64
    %backslash = arith.cmpi eq, %b, %slash : i64
    %is_lf = arith.cmpi eq, %b, %lf : i64
    %is_cr = arith.cmpi eq, %b, %cr : i64
    %is_tab = arith.cmpi eq, %b, %tab : i64
    %c1 = arith.select %backslash, %slash, %zero : i64
    %c2 = arith.select %is_lf, %n, %c1 : i64
    %c3 = arith.select %is_cr, %r, %c2 : i64
    %code = arith.select %is_tab, %t, %c3 : i64
    %escaped = arith.cmpi ne, %code, %zero : i64
    cf.cond_br %escaped, ^escape, ^write(%b, %at : i64,i64)
  ^escape:
    %p = llvm.call @store_byte(%dst, %at, %slash) : (i64,i64,i64) -> i64
    %pos = arith.addi %at, %one : i64
    cf.br ^write(%code, %pos : i64,i64)
  ^write(%byte: i64, %off: i64):
    %w = llvm.call @store_byte(%dst, %off, %byte) : (i64,i64,i64) -> i64
    %ni = arith.addi %i, %one : i64
    %next = arith.addi %off, %one : i64
    cf.br ^loop(%ni, %next : i64,i64)
  ^return(%size: i64):
    llvm.return %size : i64
  }

  llvm.func internal @oil_reserve_listing(%count: i64, %names: i64, %parent: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %rows0 = arith.addi %count, %parent : i64
    %rows = arith.maxui %rows0, %one : i64
    %origin_bytes = arith.muli %rows, %eight : i64
    %dp = llvm.mlir.addressof @g_oil_display : !llvm.ptr
    %dc = llvm.mlir.addressof @g_oil_display_cap : !llvm.ptr
    %origins = llvm.call @ensure_mapping(%dp, %dc, %origin_bytes) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %orig_bad = arith.cmpi slt, %origins, %zero : i64
    cf.cond_br %orig_bad, ^out(%origins : i64), ^index
  ^index:
    %nl = llvm.mlir.addressof @g_doc_nl : !llvm.ptr
    %nc = llvm.mlir.addressof @g_doc_nl_cap : !llvm.ptr
    %n = arith.subi %origin_bytes, %eight : i64
    %index_result = llvm.call @ensure_mapping(%nl, %nc, %n) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %index_bad = arith.cmpi slt, %index_result, %zero : i64
    cf.cond_br %index_bad, ^out(%index_result : i64), ^text
  ^text:
    // Each stored name already accounts for one NUL. Two bytes per stored
    // byte cover its escaped spelling, an optional slash and the separator.
    %name_bytes = arith.muli %names, %two : i64
    %bytes = arith.addi %name_bytes, %four : i64
    %bp = llvm.mlir.addressof @g_pt_io : !llvm.ptr
    %bc = llvm.mlir.addressof @g_pt_io_cap : !llvm.ptr
    %reserved = llvm.call @ensure_mapping(%bp, %bc, %bytes) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    cf.br ^out(%reserved : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func @oil_build_listing() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %length_off = llvm.mlir.constant(120 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %parent_id = llvm.mlir.constant(-2 : i64) : i64
    %blank_id = llvm.mlir.constant(-1 : i64) : i64
    %hp = llvm.mlir.addressof @g_oil_has_parent : !llvm.ptr
    %parent = llvm.load %hp : !llvm.ptr -> i64
    %cp = llvm.mlir.addressof @g_oil_count : !llvm.ptr
    %count = llvm.load %cp : !llvm.ptr -> i64
    %np = llvm.mlir.addressof @g_oil_names_len : !llvm.ptr
    %names = llvm.load %np : !llvm.ptr -> i64
    %reserved = llvm.call @oil_reserve_listing(%count, %names, %parent) : (i64,i64,i64) -> i64
    %failed = arith.cmpi slt, %reserved, %zero : i64
    cf.cond_br %failed, ^return(%reserved : i64), ^prepare
  ^prepare:
    %dp = llvm.mlir.addressof @g_oil_display : !llvm.ptr
    %staged = llvm.load %dp : !llvm.ptr -> i64
    %skip = arith.muli %parent, %eight : i64
    %display = arith.addi %staged, %skip : i64
    llvm.call @oil_sort_display(%display, %count) : (i64,i64) -> ()
    %bp = llvm.mlir.addressof @g_pt_io : !llvm.ptr
    %out = llvm.load %bp : !llvm.ptr -> i64
    %has_parent = arith.cmpi ne, %parent, %zero : i64
    %empty = arith.cmpi eq, %count, %zero : i64
    cf.cond_br %has_parent, ^parent_row, ^maybe_blank
  ^parent_row:
    %parent_origin = llvm.call @st64(%staged, %parent_id) : (i64,i64) -> i64
    %pp = llvm.mlir.addressof @s_dotdot : !llvm.ptr
    %dots = llvm.ptrtoint %pp : !llvm.ptr to i64
    %copied = llvm.call @memcpy(%out, %dots, %three) : (i64,i64,i64) -> i64
    cf.br ^rows(%zero, %three : i64,i64)
  ^maybe_blank:
    cf.cond_br %empty, ^blank, ^rows(%zero, %zero : i64,i64)
  ^blank:
    %blank_origin = llvm.call @st64(%staged, %blank_id) : (i64,i64) -> i64
    cf.br ^publish(%zero : i64)
  ^rows(%i: i64, %at: i64):
    %done = arith.cmpi eq, %i, %count : i64
    cf.cond_br %done, ^publish(%at : i64), ^separator
  ^separator:
    %row = arith.addi %i, %parent : i64
    %first = arith.cmpi eq, %row, %zero : i64
    cf.cond_br %first, ^name(%at : i64), ^newline
  ^newline:
    %added = llvm.call @store_byte(%out, %at, %lf) : (i64,i64,i64) -> i64
    %next = arith.addi %at, %one : i64
    cf.br ^name(%next : i64)
  ^name(%start: i64):
    %id = llvm.call @load_u64(%display, %i) : (i64,i64) -> i64
    %src = llvm.call @oil_name(%id) : (i64) -> i64
    %len = llvm.call @oil_field(%id, %length_off) : (i64,i64) -> i64
    %dst = arith.addi %out, %start : i64
    %used = llvm.call @oil_encode_name(%dst, %src, %len) : (i64,i64,i64) -> i64
    %end = arith.addi %start, %used : i64
    %type = llvm.call @oil_field(%id, %eight) : (i64,i64) -> i64
    %is_dir = arith.cmpi eq, %type, %one : i64
    %ni = arith.addi %i, %one : i64
    cf.cond_br %is_dir, ^dir, ^rows(%ni, %end : i64,i64)
  ^dir:
    %marked = llvm.call @store_byte(%out, %end, %slash) : (i64,i64,i64) -> i64
    %after = arith.addi %end, %one : i64
    cf.br ^rows(%ni, %after : i64,i64)
  ^publish(%text_len: i64):
    %adopt = arith.constant true
    %loaded = llvm.call @pt_install_text(%out, %text_len, %adopt) : (i64,i64,i1) -> i64
    %bad = arith.cmpi slt, %loaded, %zero : i64
    cf.cond_br %bad, ^return(%loaded : i64), ^origins
  ^origins:
    // The sorted IDs already occupy their final row slots; publish the
    // mapping only once the replacement text has been installed.
    %op = llvm.mlir.addressof @g_oil_line_origin : !llvm.ptr
    %oc = llvm.mlir.addressof @g_oil_line_origin_cap : !llvm.ptr
    %dc = llvm.mlir.addressof @g_oil_display_cap : !llvm.ptr
    %mapped = llvm.call @history_swap_word(%op, %dp) : (!llvm.ptr,!llvm.ptr) -> i64
    %capacity = llvm.call @history_swap_word(%oc, %dc) : (!llvm.ptr,!llvm.ptr) -> i64
    %lc = arith.addi %count, %parent : i64
    %rows1 = arith.maxui %lc, %one : i64
    %ocp = llvm.mlir.addressof @g_oil_line_origin_count : !llvm.ptr
    llvm.store %rows1, %ocp : i64, !llvm.ptr
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %dirtyp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %zero, %curp : i64, !llvm.ptr
    llvm.store %zero, %dirtyp : i64, !llvm.ptr
    %invalidated = llvm.call @col_cache_invalidate() : () -> i64
    %history = llvm.call @history_clear() : () -> i64
    %copy_len = llvm.mlir.addressof @g_oil_copy_paths_len : !llvm.ptr
    llvm.store %zero, %copy_len : i64, !llvm.ptr
    %chmod_count = llvm.mlir.addressof @g_oil_chmod_count : !llvm.ptr
    llvm.store %zero, %chmod_count : i64, !llvm.ptr
    %external = llvm.call @oil_ext_clear() : () -> i64
    cf.br ^return(%zero : i64)
  ^return(%result: i64):
    llvm.return %result : i64
  }
