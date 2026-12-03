  llvm.func @find_tab(%base: i64, %start: i64, %end: i64) -> i64 {
    %tab = llvm.mlir.constant(9 : i64) : i64
    %at = llvm.call @scan_byte_to(%base, %start, %end, %tab) : (i64,i64,i64,i64) -> i64
    llvm.return %at : i64
  }

  llvm.mlir.global internal constant @m_oil_trash_list_error("Could not load Trash listing") : !llvm.array<28 x i8>

  llvm.func @oil_trash_save_return_cwd() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %ap = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %active = llvm.load %ap : !llvm.ptr -> i64
    %listing = arith.cmpi ne, %active, %zero : i64
    cf.cond_br %listing, ^oil_cwd, ^process_cwd
  ^oil_cwd:
    %cwdp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %oil = llvm.load %cwdp : !llvm.ptr -> i64
    %len = llvm.call @strlen(%oil) : (i64) -> i64
    cf.br ^reserve(%oil, %len : i64, i64)
  ^process_cwd:
    %bufp = llvm.mlir.addressof @g_oil_path2 : !llvm.ptr
    %buf = llvm.load %bufp : !llvm.ptr -> i64
    %c4096 = llvm.mlir.constant(4096 : i64) : i64
    %rlen = llvm.call @sys_getcwd(%buf, %c4096) : (i64,i64) -> i64
    %cwd_bad = arith.cmpi slt, %rlen, %zero : i64
    cf.cond_br %cwd_bad, ^return(%rlen : i64), ^cwd_ready
  ^cwd_ready:
    %cwd_len = arith.subi %rlen, %one : i64
    cf.br ^reserve(%buf, %cwd_len : i64, i64)
  ^reserve(%cwd: i64, %len2: i64):
    %need = arith.addi %len2, %one : i64
    %rp = llvm.mlir.addressof @g_trash_return_cwd : !llvm.ptr
    %rc = llvm.mlir.addressof @g_trash_return_cwd_cap : !llvm.ptr
    %r = llvm.call @ensure_mapping(%rp, %rc, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %bad = arith.cmpi slt, %r, %zero : i64
    cf.cond_br %bad, ^return(%r : i64), ^save
  ^save:
    %ret = llvm.load %rp : !llvm.ptr -> i64
    %cp = llvm.call @memcpy(%ret, %cwd, %need) : (i64,i64,i64) -> i64
    cf.br ^return(%zero : i64)
  ^return(%status: i64):
    llvm.return %status : i64
  }

  llvm.func @oil_trash_toggle() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %ng = llvm.call @oil_nav_guard() : () -> i64
    %blocked = arith.cmpi ne, %ng, %c0 : i64
    cf.cond_br %blocked, ^blockedret, ^go
  ^blockedret:
    llvm.return %c0 : i64
  ^go:
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %tvp = llvm.mlir.addressof @g_trash_view : !llvm.ptr
    %tv = llvm.load %tvp : !llvm.ptr -> i64
    %on = arith.cmpi ne, %tv, %c0 : i64
    cf.cond_br %on, ^leave, ^enter
  ^leave:
    llvm.store %c0, %tvp : i64, !llvm.ptr
    %rp = llvm.mlir.addressof @g_trash_return_cwd : !llvm.ptr
    %ret = llvm.load %rp : !llvm.ptr -> i64
    %ld = llvm.call @oil_open_listing(%ret, %c0) : (i64,i64) -> i64
    %leave_failed = arith.cmpi slt, %ld, %c0 : i64
    cf.cond_br %leave_failed, ^restore_view(%ld : i64), ^left
  ^left:
    %agp = llvm.mlir.addressof @g_trash_aggregate : !llvm.ptr
    llvm.store %c0, %agp : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^enter:
    %save = llvm.call @oil_trash_save_return_cwd() : () -> i64
    %save_failed = arith.cmpi slt, %save, %c0 : i64
    cf.cond_br %save_failed, ^unavail, ^lookup
  ^lookup:
    %ocp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %ocp : !llvm.ptr -> i64
    %op = llvm.mlir.addressof @s_op_trash_path : !llvm.ptr
    %opi = llvm.ptrtoint %op : !llvm.ptr to i64
    %orp = llvm.mlir.addressof @g_remote_out : !llvm.ptr
    %out = llvm.load %orp : !llvm.ptr -> i64
    %orc = llvm.mlir.addressof @g_remote_out_cap : !llvm.ptr
    %cap = llvm.load %orc : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_remote_out_len : !llvm.ptr
    %rc = llvm.call @oil_trash_capture(%opi, %cwd, %c0, %out, %cap, %lp) : (i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %bad = arith.cmpi slt, %rc, %c0 : i64
    cf.cond_br %bad, ^unavail, ^ready
  ^ready:
    %path_len = llvm.load %lp : !llvm.ptr -> i64
    %fp = llvm.mlir.addressof @g_trash_files_url : !llvm.ptr
    %fc = llvm.mlir.addressof @g_trash_files_url_cap : !llvm.ptr
    %need = arith.addi %path_len, %c1 : i64
    %alloc = llvm.call @ensure_mapping(%fp, %fc, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %alloc_failed = arith.cmpi slt, %alloc, %c0 : i64
    cf.cond_br %alloc_failed, ^unavail, ^save_files
  ^save_files:
    %fb = llvm.load %fp : !llvm.ptr -> i64
    %cp = llvm.call @copy_cstr(%out, %fb) : (i64,i64) -> i64
    llvm.store %c1, %tvp : i64, !llvm.ptr
    %agp2 = llvm.mlir.addressof @g_trash_aggregate : !llvm.ptr
    llvm.store %c0, %agp2 : i64, !llvm.ptr
    %ld2 = llvm.call @oil_open_listing(%fb, %c0) : (i64,i64) -> i64
    %enter_failed = arith.cmpi slt, %ld2, %c0 : i64
    cf.cond_br %enter_failed, ^restore_view(%ld2 : i64), ^entered
  ^entered:
    llvm.return %c0 : i64
  ^restore_view(%failure: i64):
    llvm.store %tv, %tvp : i64, !llvm.ptr
    llvm.return %failure : i64
  ^unavail:
    %mu = llvm.mlir.addressof @m_oil_trash_unavailable : !llvm.ptr
    %c44 = llvm.mlir.constant(44 : i64) : i64
    %su = llvm.call @set_status_global(%mu, %c44) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @oil_trash_apply(%srcid: i64, %dst: i64, %is_delete: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c4096 = llvm.mlir.constant(4096 : i64) : i64
    %del = arith.cmpi ne, %is_delete, %c0 : i64
    %name = llvm.call @oil_name(%srcid) : (i64) -> i64
    %agp = llvm.mlir.addressof @g_trash_aggregate : !llvm.ptr
    %ag = llvm.load %agp : !llvm.ptr -> i64
    %isagg = arith.cmpi ne, %ag, %c0 : i64
    cf.cond_br %isagg, ^agg, ^view
  ^view:
    %fp = llvm.mlir.addressof @g_trash_files_url : !llvm.ptr
    %files = llvm.load %fp : !llvm.ptr -> i64
    %rm = llvm.call @remote_is(%files) : (i64) -> i64
    %isrem = arith.cmpi ne, %rm, %c0 : i64
    cf.cond_br %isrem, ^remote_path(%files : i64), ^local(%files : i64)
  ^remote_path(%base: i64):
    %bp = llvm.mlir.addressof @g_oil_fullpath : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %src = llvm.call @path_join(%buf, %base, %name) : (i64,i64,i64) -> i64
    %kind = llvm.call @oil_field(%srcid, %c8) : (i64,i64) -> i64
    %prefix = llvm.call @oil_qualify_s3_dir(%src, %rm, %kind) : (i64,i64,i64) -> i1
    %restore = arith.cmpi eq, %is_delete, %c0 : i64
    %restore_prefix = arith.andi %prefix, %restore : i1
    cf.cond_br %restore_prefix, ^prefix_destination, ^view_dispatch(%dst : i64)
  ^prefix_destination:
    %dp = llvm.mlir.addressof @g_oil_path2 : !llvm.ptr
    %dest = llvm.load %dp : !llvm.ptr -> i64
    %copy = llvm.call @copy_cstr(%dst, %dest) : (i64,i64) -> i64
    %add_slash = llvm.call @ensure_trailing_slash(%dest) : (i64) -> i64
    cf.br ^view_dispatch(%dest : i64)
  ^view_dispatch(%restore_dest: i64):
    %rop = llvm.mlir.addressof @s_op_trash_restore : !llvm.ptr
    %dop = llvm.mlir.addressof @s_op_trash_rm_remote : !llvm.ptr
    cf.cond_br %del, ^viewop(%dop, %c0 : !llvm.ptr, i64), ^viewop(%rop, %restore_dest : !llvm.ptr, i64)
  ^viewop(%op: !llvm.ptr, %arg: i64):
    %opi = llvm.ptrtoint %op : !llvm.ptr to i64
    %outp = llvm.mlir.addressof @g_clip_out : !llvm.ptr
    %out = llvm.load %outp : !llvm.ptr -> i64
    %oc = llvm.mlir.addressof @g_clip_out_cap : !llvm.ptr
    %cap = llvm.load %oc : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_clip_out_len : !llvm.ptr
    %rc = llvm.call @oil_trash_capture(%opi, %src, %arg, %out, %cap, %lp) : (i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    llvm.return %rc : i64
  ^local(%local_files: i64):
    %bp2 = llvm.mlir.addressof @g_oil_fullpath : !llvm.ptr
    %buf2 = llvm.load %bp2 : !llvm.ptr -> i64
    %local_src = llvm.call @path_join(%buf2, %local_files, %name) : (i64,i64,i64) -> i64
    cf.br ^local_action(%local_src : i64)
  ^agg:
    %hp = llvm.mlir.addressof @g_oil_has_parent : !llvm.ptr
    %hv = llvm.load %hp : !llvm.ptr -> i64
    %line = arith.addi %srcid, %hv : i64
    %ap = llvm.mlir.addressof @g_trash_aliases : !llvm.ptr
    %ab = llvm.load %ap : !llvm.ptr -> i64
    %off = arith.muli %line, %c4096 : i64
    %alias = arith.addi %ab, %off : i64
    cf.br ^local_action(%alias : i64)
  ^local_action(%payload: i64):
    %src_ptr = llvm.inttoptr %payload : i64 to !llvm.ptr
    %dst_ptr = llvm.inttoptr %dst : i64 to !llvm.ptr
    %status = llvm.call @oil_trash_local_action(%src_ptr, %dst_ptr, %del) : (!llvm.ptr,!llvm.ptr,i1) -> i64
    llvm.return %status : i64
  }

  llvm.func @oil_trash_apply_rename(%srcid: i64, %dst: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %r = llvm.call @oil_trash_apply(%srcid, %dst, %z) : (i64,i64,i64) -> i64
    llvm.return %r : i64
  }

  llvm.func @oil_trash_apply_delete(%srcid: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %r = llvm.call @oil_trash_apply(%srcid, %z, %one) : (i64,i64,i64) -> i64
    llvm.return %r : i64
  }

  // Validate before reserving space, then decode into reserved slots. A
  // refresh reply can prefix the selected record with '>' without changing
  // the alias or source fields used by operations and previews.
  llvm.func internal @oil_trash_scan(%out: i64, %len: i64, %commit_limit: i64, %names_len: !llvm.ptr, %selection: !llvm.ptr) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %marker = llvm.mlir.constant(62 : i64) : i64
    %record_bytes = llvm.mlir.constant(128 : i64) : i64
    %slot_bytes = llvm.mlir.constant(4096 : i64) : i64
    %write = arith.cmpi ne, %commit_limit, %zero : i64
    %np = llvm.mlir.addressof @g_oil_name : !llvm.ptr
    %name = llvm.load %np : !llvm.ptr -> i64
    %tp = llvm.mlir.addressof @g_oil_tmp : !llvm.ptr
    %tmp = llvm.load %tp : !llvm.ptr -> i64
    %dp = llvm.mlir.addressof @g_oil_dirbuf : !llvm.ptr
    %scratch = llvm.load %dp : !llvm.ptr -> i64
    %ap = llvm.mlir.addressof @g_trash_aliases : !llvm.ptr
    %aliases = llvm.load %ap : !llvm.ptr -> i64
    %sp = llvm.mlir.addressof @g_trash_sources : !llvm.ptr
    %sources = llvm.load %sp : !llvm.ptr -> i64
    %clear = llvm.call @memset(%tmp, %zero, %record_bytes) : (i64,i64,i64) -> i64
    cf.br ^loop(%zero, %zero, %zero : i64, i64, i64)
  ^loop(%pos: i64, %count: i64, %bytes: i64):
    %eof = arith.cmpi uge, %pos, %len : i64
    %at_capacity = arith.cmpi eq, %count, %commit_limit : i64
    %full = arith.andi %at_capacity, %write : i1
    %done = arith.ori %eof, %full : i1
    cf.cond_br %done, ^finish, ^line
  ^line:
    %end = llvm.call @line_end_at(%out, %len, %pos) : (i64,i64,i64) -> i64
    %incomplete = arith.cmpi eq, %end, %len : i64
    cf.cond_br %incomplete, ^finish, ^header
  ^header:
    %first = llvm.call @load_byte(%out, %pos) : (i64,i64) -> i64
    %marked = arith.cmpi eq, %first, %marker : i64
    %skip = arith.extui %marked : i1 to i64
    %record = arith.addi %pos, %skip : i64
    %start = llvm.call @oil_record_header(%out, %record, %end, %tmp) : (i64,i64,i64,i64) -> i64
    %invalid_head = arith.cmpi slt, %start, %zero : i64
    cf.cond_br %invalid_head, ^next(%count, %bytes : i64, i64), ^fields
  ^fields:
    %row = arith.addi %count, %one : i64
    %off = arith.muli %row, %slot_bytes : i64
    %alias_slot = arith.addi %aliases, %off : i64
    %source_slot = arith.addi %sources, %off : i64
    %alias = arith.select %write, %alias_slot, %scratch : i64
    %source = arith.select %write, %source_slot, %scratch : i64
    %nl = llvm.call @oil_record_name(%out, %start, %end, %name, %alias, %source) : (i64,i64,i64,i64,i64,i64) -> i64
    %invalid_name = arith.cmpi slt, %nl, %zero : i64
    cf.cond_br %invalid_name, ^next(%count, %bytes : i64, i64), ^accept
  ^accept:
    %name_bytes = arith.addi %nl, %one : i64
    %total_bytes = arith.addi %bytes, %name_bytes : i64
    cf.cond_br %write, ^add, ^next(%row, %total_bytes : i64, i64)
  ^add:
    %id = llvm.call @oil_add_entry(%name, %nl) : (i64,i64) -> i64
    %failed = arith.cmpi slt, %id, %zero : i64
    cf.cond_br %failed, ^error, ^check_selection
  ^check_selection:
    cf.cond_br %marked, ^select, ^next(%row, %total_bytes : i64, i64)
  ^select:
    llvm.store %row, %selection : i64, !llvm.ptr
    cf.br ^next(%row, %total_bytes : i64, i64)
  ^next(%next_count: i64, %next_bytes: i64):
    %next_pos = arith.addi %end, %one : i64
    cf.br ^loop(%next_pos, %next_count, %next_bytes : i64, i64, i64)
  ^finish:
    llvm.store %bytes, %names_len : i64, !llvm.ptr
    llvm.return %count : i64
  ^error:
    llvm.return %id : i64
  }

  llvm.func @oil_trash_reserve(%count: i64, %names_bytes: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %slot_bytes = llvm.mlir.constant(4096 : i64) : i64
    %rows = arith.addi %count, %one : i64
    %meta_bytes = arith.muli %rows, %slot_bytes : i64
    %ap = llvm.mlir.addressof @g_trash_aliases : !llvm.ptr
    %ac = llvm.mlir.addressof @g_trash_aliases_cap : !llvm.ptr
    %ar = llvm.call @ensure_mapping(%ap, %ac, %meta_bytes) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %alias_bad = arith.cmpi slt, %ar, %zero : i64
    cf.cond_br %alias_bad, ^return(%ar : i64), ^sources
  ^sources:
    %sp = llvm.mlir.addressof @g_trash_sources : !llvm.ptr
    %sc = llvm.mlir.addressof @g_trash_sources_cap : !llvm.ptr
    %sr = llvm.call @ensure_mapping(%sp, %sc, %meta_bytes) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %source_bad = arith.cmpi slt, %sr, %zero : i64
    cf.cond_br %source_bad, ^return(%sr : i64), ^entries
  ^entries:
    %er = llvm.call @oil_ensure_entries(%count) : (i64) -> i64
    %entries_bad = arith.cmpi slt, %er, %zero : i64
    cf.cond_br %entries_bad, ^return(%er : i64), ^names
  ^names:
    %np = llvm.mlir.addressof @g_oil_names : !llvm.ptr
    %nc = llvm.mlir.addressof @g_oil_names_cap : !llvm.ptr
    %nr = llvm.call @ensure_mapping(%np, %nc, %names_bytes) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %names_bad = arith.cmpi slt, %nr, %zero : i64
    cf.cond_br %names_bad, ^return(%nr : i64), ^listing
  ^listing:
    %or = llvm.call @oil_reserve_listing(%count, %names_bytes, %one) : (i64,i64,i64) -> i64
    cf.br ^return(%or : i64)
  ^return(%result: i64):
    llvm.return %result : i64
  }

  llvm.func @oil_trash_aggregate_load() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %atvp = llvm.mlir.addressof @g_trash_view : !llvm.ptr
    %tv = llvm.load %atvp : !llvm.ptr -> i64
    %already_trash = arith.cmpi ne, %tv, %c0 : i64
    %aagp = llvm.mlir.addressof @g_trash_aggregate : !llvm.ptr
    %av = llvm.load %aagp : !llvm.ptr -> i64
    %refresh = arith.cmpi ne, %av, %c0 : i64
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    cf.cond_br %refresh, ^selected_row, ^capture(%c0, %c0 : i64, i64)
  ^selected_row:
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %id = llvm.call @oil_entry_at_row(%line) : (i64) -> i64
    %has_entry = arith.cmpi sge, %id, %c0 : i64
    cf.cond_br %has_entry, ^selected_alias, ^capture(%line, %c0 : i64, i64)
  ^selected_alias:
    %ap = llvm.mlir.addressof @g_trash_aliases : !llvm.ptr
    %aliases = llvm.load %ap : !llvm.ptr -> i64
    %slot_bytes = llvm.mlir.constant(4096 : i64) : i64
    %slot = arith.addi %id, %c1 : i64
    %off = arith.muli %slot, %slot_bytes : i64
    %alias = arith.addi %aliases, %off : i64
    cf.br ^capture(%line, %alias : i64, i64)
  ^capture(%old_row: i64, %old_alias: i64):
    %op = llvm.mlir.addressof @s_op_trash_list : !llvm.ptr
    %opi = llvm.ptrtoint %op : !llvm.ptr to i64
    %orp = llvm.mlir.addressof @g_remote_out : !llvm.ptr
    %out = llvm.load %orp : !llvm.ptr -> i64
    %orc = llvm.mlir.addressof @g_remote_out_cap : !llvm.ptr
    %cap = llvm.load %orc : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_remote_out_len : !llvm.ptr
    %rc = llvm.call @oil_trash_capture(%opi, %old_alias, %c0, %out, %cap, %lp) : (i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %bad = arith.cmpi slt, %rc, %c0 : i64
    cf.cond_br %bad, ^fail(%rc : i64), ^reserve
  ^reserve:
    %len = llvm.load %lp : !llvm.ptr -> i64
    %bytesp = llvm.alloca %c1 x i64 : (i64) -> !llvm.ptr
    %selection = llvm.alloca %c1 x i64 : (i64) -> !llvm.ptr
    llvm.store %c0, %selection : i64, !llvm.ptr
    %count = llvm.call @oil_trash_scan(%out, %len, %c0, %bytesp, %selection) : (i64,i64,i64,!llvm.ptr,!llvm.ptr) -> i64
    %bytes = llvm.load %bytesp : !llvm.ptr -> i64
    %alloc = llvm.call @oil_trash_reserve(%count, %bytes) : (i64,i64) -> i64
    %alloc_failed = arith.cmpi slt, %alloc, %c0 : i64
    cf.cond_br %alloc_failed, ^fail(%alloc : i64), ^keep_or_save
  ^keep_or_save:
    cf.cond_br %already_trash, ^commit, ^save
  ^save:
    %saved = llvm.call @oil_trash_save_return_cwd() : () -> i64
    %save_failed = arith.cmpi slt, %saved, %c0 : i64
    cf.cond_br %save_failed, ^fail(%saved : i64), ^commit
  ^commit:
    %cp = llvm.mlir.addressof @g_oil_count : !llvm.ptr
    %nlp = llvm.mlir.addressof @g_oil_names_len : !llvm.ptr
    llvm.store %c0, %cp : i64, !llvm.ptr
    llvm.store %c0, %nlp : i64, !llvm.ptr
    %empty = arith.cmpi eq, %count, %c0 : i64
    cf.cond_br %empty, ^finish, ^fill
  ^fill:
    %written = llvm.call @oil_trash_scan(%out, %len, %count, %bytesp, %selection) : (i64,i64,i64,!llvm.ptr,!llvm.ptr) -> i64
    %write_failed = arith.cmpi slt, %written, %c0 : i64
    cf.cond_br %write_failed, ^fail(%written : i64), ^finish
  ^finish:
    %hp = llvm.mlir.addressof @g_oil_has_parent : !llvm.ptr
    llvm.store %c1, %hp : i64, !llvm.ptr
    %bl = llvm.call @oil_build_listing() : () -> i64
    %build_failed = arith.cmpi slt, %bl, %c0 : i64
    cf.cond_br %build_failed, ^fail(%bl : i64), ^show
  ^show:
    %cwp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cw = llvm.load %cwp : !llvm.ptr -> i64
    %tap = llvm.mlir.addressof @s_trash_all : !llvm.ptr
    %tai = llvm.ptrtoint %tap : !llvm.ptr to i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %tcp = llvm.call @copy_bytes(%cw, %tai, %c16) : (i64,i64,i64) -> i64
    %tzz = llvm.call @store_byte(%cw, %c16, %c0) : (i64,i64,i64) -> i64
    %path = llvm.call @set_path_from(%cw) : (i64) -> i64
    %aact = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    llvm.store %c1, %aact : i64, !llvm.ptr
    %amode = llvm.mlir.addressof @g_mode : !llvm.ptr
    %c4m = llvm.mlir.constant(4 : i64) : i64
    llvm.store %c4m, %amode : i64, !llvm.ptr
    %ffp = llvm.mlir.addressof @g_oil_file_from_oil : !llvm.ptr
    llvm.store %c0, %ffp : i64, !llvm.ptr
    llvm.store %c1, %atvp : i64, !llvm.ptr
    llvm.store %c1, %aagp : i64, !llvm.ptr
    %retained = llvm.load %selection : !llvm.ptr -> i64
    %matched = arith.cmpi ne, %retained, %c0 : i64
    cf.cond_br %matched, ^selected_origin, ^fallback
  ^selected_origin:
    %selected_id = arith.subi %retained, %c1 : i64
    %op2 = llvm.mlir.addressof @g_oil_line_origin : !llvm.ptr
    %origins = llvm.load %op2 : !llvm.ptr -> i64
    cf.br ^find(%c1 : i64)
  ^find(%row: i64):
    %visible_id = llvm.call @load_u64(%origins, %row) : (i64,i64) -> i64
    %hit = arith.cmpi eq, %selected_id, %visible_id : i64
    %next_row = arith.addi %row, %c1 : i64
    cf.cond_br %hit, ^position(%row : i64), ^find(%next_row : i64)
  ^fallback:
    %clamped = arith.minui %old_row, %count : i64
    cf.br ^position(%clamped : i64)
  ^position(%row_index: i64):
    %cursor = llvm.call @line_start(%row_index) : (i64) -> i64
    llvm.store %cursor, %curp : i64, !llvm.ptr
    %asp2 = llvm.mlir.addressof @m_oil_ready : !llvm.ptr
    %c54 = llvm.mlir.constant(54 : i64) : i64
    %ast = llvm.call @set_status_global(%asp2, %c54) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  ^fail(%err: i64):
    %message = llvm.mlir.addressof @m_oil_trash_list_error : !llvm.ptr
    %msg_len = llvm.mlir.constant(28 : i64) : i64
    %status = llvm.call @set_status_global(%message, %msg_len) : (!llvm.ptr,i64) -> i64
    llvm.return %err : i64
  }

