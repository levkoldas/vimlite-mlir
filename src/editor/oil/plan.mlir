  llvm.mlir.global internal constant @m_oil_bad_name("Invalid or oversized Oil filename") : !llvm.array<33 x i8>
  llvm.mlir.global internal constant @m_oil_bad_origins("Oil row identities changed; undo or refresh") : !llvm.array<43 x i8>

  // Decode an editable name; a Trash restore may supply a full destination path.
  llvm.func internal @oil_parse_line(%row: i64, %limit: i64, %allow_path: i1) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c46 = llvm.mlir.constant(46 : i64) : i64
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %c92 = llvm.mlir.constant(92 : i64) : i64
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c110 = llvm.mlir.constant(110 : i64) : i64
    %c13 = llvm.mlir.constant(13 : i64) : i64
    %c114 = llvm.mlir.constant(114 : i64) : i64
    %c9 = llvm.mlir.constant(9 : i64) : i64
    %c116 = llvm.mlir.constant(116 : i64) : i64
    %bad_name = llvm.mlir.constant(-1 : i64) : i64
    %st = llvm.call @line_start(%row) : (i64) -> i64
    %lc = llvm.call @line_count_now() : () -> i64
    %nxt = arith.addi %row, %c1 : i64
    %has = arith.cmpi ult, %nxt, %lc : i64
    %np = llvm.mlir.addressof @g_oil_name : !llvm.ptr
    %name = llvm.load %np : !llvm.ptr -> i64
    %dp = llvm.mlir.addressof @g_oil_cur_dir : !llvm.ptr
    llvm.store %c0, %dp : i64, !llvm.ptr
    cf.cond_br %has, ^mid, ^last
  ^mid:
    %ns = llvm.call @line_start(%nxt) : (i64) -> i64
    %e = arith.subi %ns, %c1 : i64
    cf.br ^decode(%e : i64)
  ^last:
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dl = llvm.load %dlp : !llvm.ptr -> i64
    cf.br ^decode(%dl : i64)
  ^decode(%end: i64):
    cf.br ^loop(%st, %c0 : i64, i64)
  ^loop(%i: i64, %len: i64):
    %done = arith.cmpi eq, %i, %end : i64
    cf.cond_br %done, ^finish(%len : i64), ^byte
  ^byte:
    %b = llvm.call @doc_byte_at(%i) : (i64) -> i64
    %slash = arith.cmpi eq, %b, %c47 : i64
    %next = arith.addi %i, %c1 : i64
    cf.cond_br %slash, ^directory, ^plain
  ^directory:
    %last_slash = arith.cmpi eq, %next, %end : i64
    %nonempty = arith.cmpi ne, %len, %c0 : i64
    %marker = arith.andi %last_slash, %nonempty : i1
    cf.cond_br %marker, ^dir_marker, ^path_slash
  ^path_slash:
    cf.cond_br %allow_path, ^check(%next, %b : i64, i64), ^invalid
  ^dir_marker:
    llvm.store %c1, %dp : i64, !llvm.ptr
    cf.br ^finish(%len : i64)
  ^plain:
    %backslash = arith.cmpi eq, %b, %c92 : i64
    cf.cond_br %backslash, ^escape, ^check(%next, %b : i64, i64)
  ^escape:
    %tail = arith.cmpi eq, %next, %end : i64
    cf.cond_br %tail, ^invalid, ^code
  ^code:
    %ch = llvm.call @doc_byte_at(%next) : (i64) -> i64
    %is0 = arith.cmpi eq, %ch, %c92 : i64
    %m0 = arith.select %is0, %c92, %c0 : i64
    %is1 = arith.cmpi eq, %ch, %c110 : i64
    %m1 = arith.select %is1, %c10, %m0 : i64
    %is2 = arith.cmpi eq, %ch, %c114 : i64
    %m2 = arith.select %is2, %c13, %m1 : i64
    %is3 = arith.cmpi eq, %ch, %c116 : i64
    %m3 = arith.select %is3, %c9, %m2 : i64
    %after = arith.addi %next, %c1 : i64
    cf.br ^check(%after, %m3 : i64, i64)
  ^check(%advance: i64, %decoded: i64):
    %nonzero = arith.cmpi ne, %decoded, %c0 : i64
    %fits = arith.cmpi ult, %len, %limit : i64
    %valid = arith.andi %nonzero, %fits : i1
    cf.cond_br %valid, ^store, ^invalid
  ^store:
    %w = llvm.call @store_byte(%name, %len, %decoded) : (i64, i64, i64) -> i64
    %newlen = arith.addi %len, %c1 : i64
    cf.br ^loop(%advance, %newlen : i64, i64)
  ^finish(%size: i64):
    %z = llvm.call @store_byte(%name, %size, %c0) : (i64, i64, i64) -> i64
    %short = arith.cmpi ule, %size, %c2 : i64
    cf.cond_br %short, ^dot, ^out
  ^dot:
    %a = llvm.call @load_byte(%name, %c0) : (i64, i64) -> i64
    %ad = arith.cmpi eq, %a, %c46 : i64
    cf.cond_br %ad, ^dotcheck, ^out
  ^dotcheck:
    %b2 = llvm.call @load_byte(%name, %c1) : (i64, i64) -> i64
    %bd = arith.cmpi eq, %b2, %c46 : i64
    %onlydot = arith.cmpi eq, %size, %c1 : i64
    %special = arith.ori %onlydot, %bd : i1
    cf.cond_br %special, ^invalid, ^out
  ^out:
    llvm.return %size : i64
  ^invalid:
    llvm.return %bad_name : i64
  }

  llvm.func @oil_str_eq(%a: i64, %b: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    cf.br ^loop(%c0 : i64)
  ^loop(%i: i64):
    %ca = llvm.call @load_byte(%a, %i) : (i64,i64) -> i64
    %cb = llvm.call @load_byte(%b, %i) : (i64,i64) -> i64
    %eq = arith.cmpi eq, %ca, %cb : i64
    cf.cond_br %eq, ^same(%i, %ca : i64, i64), ^no
  ^same(%i2: i64, %ca2: i64):
    %z = arith.cmpi eq, %ca2, %c0 : i64
    cf.cond_br %z, ^yes, ^next(%i2 : i64)
  ^next(%i3: i64):
    %n = arith.addi %i3, %c1 : i64
    cf.br ^loop(%n : i64)
  ^yes:
    llvm.return %c1 : i64
  ^no:
    llvm.return %c0 : i64
  }

  llvm.func @oil_add_plan_name(%src: i64, %len: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %lp = llvm.mlir.addressof @g_oil_plan_names_len : !llvm.ptr
    %old = llvm.load %lp : !llvm.ptr -> i64
    %need = arith.addi %old, %len : i64
    %need2 = arith.addi %need, %c1 : i64
    %np = llvm.mlir.addressof @g_oil_plan_names : !llvm.ptr
    %nc = llvm.mlir.addressof @g_oil_plan_names_cap : !llvm.ptr
    %r = llvm.call @ensure_mapping(%np, %nc, %need2) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %bad = arith.cmpi slt, %r, %c0 : i64
    cf.cond_br %bad, ^fail(%r : i64), ^append
  ^append:
    %base = llvm.load %np : !llvm.ptr -> i64
    %dst = arith.addi %base, %old : i64
    %cp = llvm.call @memcpy(%dst, %src, %len) : (i64,i64,i64) -> i64
    %za = arith.addi %dst, %len : i64
    %z = llvm.call @store_byte(%za, %c0, %c0) : (i64,i64,i64) -> i64
    llvm.store %need2, %lp : i64, !llvm.ptr
    llvm.return %old : i64
  ^fail(%err: i64):
    llvm.return %err : i64
  }

  llvm.func @oil_plan_add(%type: i64, %src: i64, %name: i64, %namelen: i64, %kind: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %cp = llvm.mlir.addressof @g_oil_plan_count : !llvm.ptr
    %count = llvm.load %cp : !llvm.ptr -> i64
    %need = arith.muli %count, %c32 : i64
    %need2 = arith.addi %need, %c32 : i64
    %op = llvm.mlir.addressof @g_oil_ops : !llvm.ptr
    %oc = llvm.mlir.addressof @g_oil_ops_cap : !llvm.ptr
    %r = llvm.call @ensure_mapping(%op, %oc, %need2) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %bad = arith.cmpi slt, %r, %c0 : i64
    cf.cond_br %bad, ^fail(%r : i64), ^name
  ^name:
    %nameoff = llvm.call @oil_add_plan_name(%name, %namelen) : (i64,i64) -> i64
    %name_bad = arith.cmpi slt, %nameoff, %c0 : i64
    cf.cond_br %name_bad, ^fail(%nameoff : i64), ^append
  ^append:
    %base = llvm.load %op : !llvm.ptr -> i64
    %rec = arith.addi %base, %need : i64
    %q1 = llvm.call @st64(%rec, %type) : (i64,i64) -> i64
    %a8 = arith.addi %rec, %c8 : i64
    %q2 = llvm.call @st64(%a8, %src) : (i64,i64) -> i64
    %a16 = arith.addi %rec, %c16 : i64
    %q3 = llvm.call @st64(%a16, %nameoff) : (i64,i64) -> i64
    %a24 = arith.addi %rec, %c24 : i64
    %q4 = llvm.call @st64(%a24, %kind) : (i64,i64) -> i64
    %count2 = arith.addi %count, %c1 : i64
    llvm.store %count2, %cp : i64, !llvm.ptr
    llvm.return %count : i64
  ^fail(%err: i64):
    llvm.return %err : i64
  }

  llvm.func @oil_build_plan() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %m2 = llvm.mlir.constant(-2 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c3b = llvm.mlir.constant(3 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c5 = llvm.mlir.constant(5 : i64) : i64
    %copy_header = llvm.mlir.constant(24 : i64) : i64
    %ext_tag = llvm.mlir.constant(-9223372036854775808 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %pc = llvm.mlir.addressof @g_oil_plan_count : !llvm.ptr
    %pnl = llvm.mlir.addressof @g_oil_plan_names_len : !llvm.ptr
    %confp = llvm.mlir.addressof @g_oil_confirm_pending : !llvm.ptr
    llvm.store %c0, %pc : i64, !llvm.ptr
    llvm.store %c0, %pnl : i64, !llvm.ptr
    llvm.store %c0, %confp : i64, !llvm.ptr
    %cwdp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %cwdp : !llvm.ptr -> i64
    %remote = llvm.call @remote_is(%cwd) : (i64) -> i64
    %is_remote = arith.cmpi ne, %remote, %c0 : i64
    %c255 = llvm.mlir.constant(255 : i64) : i64
    %c1023 = llvm.mlir.constant(1023 : i64) : i64
    %s3 = llvm.mlir.constant(9 : i64) : i64
    %c1024 = llvm.mlir.constant(1024 : i64) : i64
    %is_s3 = arith.cmpi eq, %remote, %s3 : i64
    %posix_limit = arith.select %is_remote, %c1023, %c255 : i64
    %remote_limit = arith.select %is_s3, %c1024, %posix_limit : i64
    %tv = llvm.mlir.addressof @g_trash_view : !llvm.ptr
    %trash = llvm.load %tv : !llvm.ptr -> i64
    %is_trash = arith.cmpi ne, %trash, %c0 : i64
    %name_limit = arith.select %is_trash, %posix_limit, %remote_limit : i64
    %orig_limit = arith.select %is_trash, %c1023, %name_limit : i64
    %no_path = llvm.mlir.constant(false) : i1
    %lc = llvm.call @line_count_now() : () -> i64
    %op = llvm.mlir.addressof @g_oil_line_origin : !llvm.ptr
    %ob = llvm.load %op : !llvm.ptr -> i64
    %ocp = llvm.mlir.addressof @g_oil_line_origin_count : !llvm.ptr
    %oc = llvm.load %ocp : !llvm.ptr -> i64
    %tracked = arith.cmpi eq, %lc, %oc : i64
    cf.cond_br %tracked, ^reserve, ^bad_origins
  ^reserve:
    %cntp = llvm.mlir.addressof @g_oil_count : !llvm.ptr
    %ocount = llvm.load %cntp : !llvm.ptr -> i64
    %extp = llvm.mlir.addressof @g_ext_count : !llvm.ptr
    %ext_count = llvm.load %extp : !llvm.ptr -> i64
    %usp = llvm.mlir.addressof @g_oil_used : !llvm.ptr
    %usc = llvm.mlir.addressof @g_oil_used_cap : !llvm.ptr
    %ur = llvm.call @ensure_mapping(%usp, %usc, %ocount) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %used_bad = arith.cmpi slt, %ur, %c0 : i64
    cf.cond_br %used_bad, ^memory(%ur : i64), ^clear_used
  ^clear_used:
    %ub = llvm.load %usp : !llvm.ptr -> i64
    %ms = llvm.call @memset(%ub, %c0, %ocount) : (i64,i64,i64) -> i64
    cf.br ^rows(%c0 : i64)
  ^rows(%row: i64):
    %done = arith.cmpi uge, %row, %lc : i64
    cf.cond_br %done, ^deletes(%c0 : i64), ^rowbody(%row : i64)
  ^rowbody(%row2: i64):
    %off = arith.muli %row2, %c8 : i64
    %oa = arith.addi %ob, %off : i64
    %id = llvm.call @ld64(%oa) : (i64) -> i64
    %isparent = arith.cmpi eq, %id, %m2 : i64
    cf.cond_br %isparent, ^parent(%row2 : i64), ^classify(%row2, %id : i64, i64)
  ^parent(%prow: i64):
    // Joining another row onto ../ must not silently drop the other identity.
    %pstart = llvm.call @line_start(%prow) : (i64) -> i64
    %pn = arith.addi %prow, %c1 : i64
    %pmid = arith.cmpi ult, %pn, %lc : i64
    cf.cond_br %pmid, ^parent_mid, ^parent_last
  ^parent_mid:
    %ns = llvm.call @line_start(%pn) : (i64) -> i64
    %pe = arith.subi %ns, %c1 : i64
    cf.br ^parent_check(%pe : i64)
  ^parent_last:
    %dlp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %dl = llvm.load %dlp : !llvm.ptr -> i64
    cf.br ^parent_check(%dl : i64)
  ^parent_check(%parent_end: i64):
    %parent_len = arith.subi %parent_end, %pstart : i64
    %parent_size = arith.cmpi eq, %parent_len, %c3b : i64
    cf.cond_br %parent_size, ^parent_text, ^bad_origins
  ^parent_text:
    %dot = llvm.mlir.constant(46 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %pm = arith.addi %pstart, %c1 : i64
    %ps = arith.addi %pstart, %c2 : i64
    %pb0 = llvm.call @doc_byte_at(%pstart) : (i64) -> i64
    %pb1 = llvm.call @doc_byte_at(%pm) : (i64) -> i64
    %pb2 = llvm.call @doc_byte_at(%ps) : (i64) -> i64
    %pd0 = arith.cmpi eq, %pb0, %dot : i64
    %pd1 = arith.cmpi eq, %pb1, %dot : i64
    %pd2 = arith.cmpi eq, %pb2, %slash : i64
    %pdots = arith.andi %pd0, %pd1 : i1
    %valid_parent = arith.andi %pdots, %pd2 : i1
    cf.cond_br %valid_parent, ^nextrow(%prow : i64), ^bad_origins
  ^classify(%crow: i64, %origin: i64):
    %neg = arith.cmpi slt, %origin, %c0 : i64
    cf.cond_br %neg, ^negid, ^check_original
  ^negid:
    %isnew = arith.cmpi eq, %origin, %m1 : i64
    cf.cond_br %isnew, ^newrow(%crow : i64), ^chkext
  ^chkext:
    %ext_id = arith.subi %origin, %ext_tag : i64
    %isext = arith.cmpi ult, %ext_id, %ext_count : i64
    cf.cond_br %isext, ^extrow, ^copyrow(%crow, %origin : i64, i64)
  ^extrow:
    %ext_ln = llvm.call @oil_parse_line(%crow, %name_limit, %no_path) : (i64, i64, i1) -> i64
    %ext_invalid = arith.cmpi slt, %ext_ln, %c0 : i64
    cf.cond_br %ext_invalid, ^bad_name, ^maybe_ext
  ^maybe_ext:
    %ext_blank = arith.cmpi eq, %ext_ln, %c0 : i64
    cf.cond_br %ext_blank, ^nextrow(%crow : i64), ^add_ext
  ^add_ext:
    %ext_np = llvm.mlir.addressof @g_oil_name : !llvm.ptr
    %ext_name = llvm.load %ext_np : !llvm.ptr -> i64
    %ext_op = llvm.call @oil_plan_add(%c5, %ext_id, %ext_name, %ext_ln, %c0) : (i64,i64,i64,i64,i64) -> i64
    cf.br ^added(%ext_op, %crow : i64, i64)
  ^check_original:
    %inrange = arith.cmpi ult, %origin, %ocount : i64
    cf.cond_br %inrange, ^original_seen, ^bad_origins
  ^original_seen:
    %ua = arith.addi %ub, %origin : i64
    %seen = llvm.call @load_byte(%ua, %c0) : (i64,i64) -> i64
    %duplicate = arith.cmpi ne, %seen, %c0 : i64
    cf.cond_br %duplicate, ^bad_origins, ^origrow
  ^origrow:
    %ln = llvm.call @oil_parse_line(%crow, %orig_limit, %is_trash) : (i64, i64, i1) -> i64
    %invalid_original = arith.cmpi slt, %ln, %c0 : i64
    cf.cond_br %invalid_original, ^bad_name, ^mark
  ^mark:
    %blank_original = arith.cmpi eq, %ln, %c0 : i64
    %state = arith.select %blank_original, %c2, %c1 : i64
    %mv = llvm.call @store_byte(%ua, %c0, %state) : (i64,i64,i64) -> i64
    cf.cond_br %blank_original, ^nextrow(%crow : i64), ^compare
  ^compare:
    // A retained row keeps the original kind, including S3 prefixes without /.
    %np = llvm.mlir.addressof @g_oil_name : !llvm.ptr
    %name = llvm.load %np : !llvm.ptr -> i64
    %oname = llvm.call @oil_name(%origin) : (i64) -> i64
    %eq = llvm.call @oil_str_eq(%oname, %name) : (i64,i64) -> i64
    %same = arith.cmpi ne, %eq, %c0 : i64
    cf.cond_br %same, ^nextrow(%crow : i64), ^rename
  ^rename:
    %rename_kind = llvm.call @oil_field(%origin, %c8) : (i64,i64) -> i64
    %p = llvm.call @oil_plan_add(%c1, %origin, %name, %ln, %rename_kind) : (i64,i64,i64,i64,i64) -> i64
    cf.br ^added(%p, %crow : i64, i64)
  ^copyrow(%row8: i64, %negid: i64):
    %ln4 = llvm.call @oil_parse_line(%row8, %name_limit, %no_path) : (i64, i64, i1) -> i64
    %invalid_copy = arith.cmpi slt, %ln4, %c0 : i64
    cf.cond_br %invalid_copy, ^bad_name, ^maybe_copy
  ^maybe_copy:
    %blank_copy = arith.cmpi eq, %ln4, %c0 : i64
    cf.cond_br %blank_copy, ^nextrow(%row8 : i64), ^docopy(%row8, %negid, %ln4 : i64, i64, i64)
  ^docopy(%row9: i64, %negid2: i64, %ln5: i64):
    %pathlp = llvm.mlir.addressof @g_oil_copy_paths_len : !llvm.ptr
    %pathlen = llvm.load %pathlp : !llvm.ptr -> i64
    %tag = arith.subi %c0, %negid2 : i64
    %pathoff = arith.subi %tag, %c3b : i64
    %pathstart = arith.addi %pathoff, %copy_header : i64
    %valid_path = arith.cmpi ult, %pathstart, %pathlen : i64
    cf.cond_br %valid_path, ^copy_source, ^bad_origins
  ^copy_source:
    %record = llvm.call @oil_copy_record(%pathoff) : (i64) -> i64
    %kind = llvm.call @ld64(%record) : (i64) -> i64
    %np2 = llvm.mlir.addressof @g_oil_name : !llvm.ptr
    %nm2 = llvm.load %np2 : !llvm.ptr -> i64
    %p2 = llvm.call @oil_plan_add(%c4, %pathoff, %nm2, %ln5, %kind) : (i64,i64,i64,i64,i64) -> i64
    cf.br ^added(%p2, %row9 : i64, i64)
  ^newrow(%row10: i64):
    %ln6 = llvm.call @oil_parse_line(%row10, %name_limit, %no_path) : (i64, i64, i1) -> i64
    %invalid_name = arith.cmpi slt, %ln6, %c0 : i64
    cf.cond_br %invalid_name, ^bad_name, ^maybe_create
  ^maybe_create:
    %z3 = arith.cmpi eq, %ln6, %c0 : i64
    cf.cond_br %z3, ^nextrow(%row10 : i64), ^docreate(%row10, %ln6 : i64, i64)
  ^docreate(%row11: i64, %ln7: i64):
    %np3 = llvm.mlir.addressof @g_oil_name : !llvm.ptr
    %nm3 = llvm.load %np3 : !llvm.ptr -> i64
    %dgp = llvm.mlir.addressof @g_oil_cur_dir : !llvm.ptr
    %dv = llvm.load %dgp : !llvm.ptr -> i64
    %p3 = llvm.call @oil_plan_add(%c3b, %dv, %nm3, %ln7, %dv) : (i64,i64,i64,i64,i64) -> i64
    cf.br ^added(%p3, %row11 : i64, i64)
  ^added(%result: i64, %added_row: i64):
    %add_failed = arith.cmpi slt, %result, %c0 : i64
    cf.cond_br %add_failed, ^memory(%result : i64), ^nextrow(%added_row : i64)
  ^nextrow(%row12: i64):
    %rn = arith.addi %row12, %c1 : i64
    cf.br ^rows(%rn : i64)

  ^deletes(%id6: i64):
    %done2 = arith.cmpi uge, %id6, %ocount : i64
    cf.cond_br %done2, ^finish, ^delcheck(%id6 : i64)
  ^delcheck(%id7: i64):
    %ub3 = llvm.load %usp : !llvm.ptr -> i64
    %ua2 = arith.addi %ub3, %id7 : i64
    %used = llvm.call @load_byte(%ua2, %c0) : (i64,i64) -> i64
    %isused = arith.cmpi eq, %used, %c1 : i64
    cf.cond_br %isused, ^delnext(%id7 : i64), ^adddel(%id7 : i64)
  ^adddel(%id8: i64):
    %p4 = llvm.call @oil_plan_add(%c2, %id8, %c0, %c0, %c0) : (i64,i64,i64,i64,i64) -> i64
    %del_failed = arith.cmpi slt, %p4, %c0 : i64
    cf.cond_br %del_failed, ^memory(%p4 : i64), ^delnext(%id8 : i64)
  ^delnext(%id9: i64):
    %in = arith.addi %id9, %c1 : i64
    cf.br ^deletes(%in : i64)

  ^finish:
    %pcount = llvm.load %pc : !llvm.ptr -> i64
    %chp = llvm.mlir.addressof @g_oil_chmod_count : !llvm.ptr
    %chv = llvm.load %chp : !llvm.ptr -> i64
    %pending = arith.addi %pcount, %chv : i64
    %none = arith.cmpi eq, %pending, %c0 : i64
    cf.cond_br %none, ^clean, ^confirm
  ^clean:
    %mp = llvm.mlir.addressof @m_oil_clean : !llvm.ptr
    %c20 = llvm.mlir.constant(20 : i64) : i64
    %st = llvm.call @set_status_global(%mp, %c20) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  ^confirm:
    llvm.store %c1, %confp : i64, !llvm.ptr
    %mp2 = llvm.mlir.addressof @m_oil_confirm : !llvm.ptr
    %c30 = llvm.mlir.constant(30 : i64) : i64
    %st2 = llvm.call @set_status_global(%mp2, %c30) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  ^bad_name:
    %bad_msg = llvm.mlir.addressof @m_oil_bad_name : !llvm.ptr
    %bad_len = llvm.mlir.constant(33 : i64) : i64
    %bad_status = llvm.call @set_status_global(%bad_msg, %bad_len) : (!llvm.ptr, i64) -> i64
    cf.br ^failure(%m1 : i64)
  ^bad_origins:
    %origin_msg = llvm.mlir.addressof @m_oil_bad_origins : !llvm.ptr
    %origin_len = llvm.mlir.constant(43 : i64) : i64
    %origin_status = llvm.call @set_status_global(%origin_msg, %origin_len) : (!llvm.ptr, i64) -> i64
    cf.br ^failure(%m1 : i64)
  ^memory(%err: i64):
    %reported = llvm.call @edit_memory_error(%err) : (i64) -> i64
    cf.br ^failure(%err : i64)
  ^failure(%err_result: i64):
    llvm.store %c0, %pc : i64, !llvm.ptr
    llvm.store %c0, %pnl : i64, !llvm.ptr
    llvm.return %err_result : i64
  }

  // Permissions are staged by entry identity. Skip rows being deleted, and
  // apply to the original path before the rename pass moves that identity.
  llvm.func internal @oil_apply_chmods(%apply: i1, %cwd: i64, %full: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %dirfd = llvm.mlir.constant(-100 : i64) : i64
    %stale = llvm.mlir.constant(-116 : i64) : i64
    %unsupported = llvm.mlir.constant(-95 : i64) : i64
    %cp = llvm.mlir.addressof @g_oil_chmod_count : !llvm.ptr
    %count = llvm.load %cp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %count, %zero : i64
    cf.cond_br %empty, ^out(%zero : i64), ^listing
  ^listing:
    %scheme = llvm.call @remote_is(%cwd) : (i64) -> i64
    %remote = arith.cmpi ne, %scheme, %zero : i64
    %ssh_scheme = arith.constant 10 : i64
    %ssh = arith.cmpi eq, %scheme, %ssh_scheme : i64
    %denied = arith.xori %remote, %ssh : i1
    cf.cond_br %denied, ^out(%unsupported : i64), ^prepare
  ^prepare:
    %entryp = llvm.mlir.addressof @g_oil_count : !llvm.ptr
    %entries = llvm.load %entryp : !llvm.ptr -> i64
    %usedp = llvm.mlir.addressof @g_oil_used : !llvm.ptr
    %used = llvm.load %usedp : !llvm.ptr -> i64
    %ip = llvm.mlir.addressof @g_oil_chmod_ids : !llvm.ptr
    %ids = llvm.load %ip : !llvm.ptr -> i64
    %mp = llvm.mlir.addressof @g_oil_chmod_modes : !llvm.ptr
    %modes = llvm.load %mp : !llvm.ptr -> i64
    %lenp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    cf.br ^loop(%zero : i64)
  ^loop(%i: i64):
    %done = arith.cmpi eq, %i, %count : i64
    cf.cond_br %done, ^out(%zero : i64), ^entry
  ^entry:
    %off = arith.muli %i, %eight : i64
    %ia = arith.addi %ids, %off : i64
    %id = llvm.call @ld64(%ia) : (i64) -> i64
    %in_range = arith.cmpi ult, %id, %entries : i64
    cf.cond_br %in_range, ^check_keep, ^out(%stale : i64)
  ^check_keep:
    %state = llvm.call @load_byte(%used, %id) : (i64,i64) -> i64
    %kept = arith.cmpi eq, %state, %one : i64
    cf.cond_br %kept, ^kind, ^next
  ^kind:
    %kind_value = llvm.call @oil_field(%id, %eight) : (i64,i64) -> i64
    %symlink = arith.cmpi eq, %kind_value, %two : i64
    cf.cond_br %symlink, ^out(%unsupported : i64), ^path
  ^path:
    %name = llvm.call @oil_name(%id) : (i64) -> i64
    %target = llvm.call @path_join(%full, %cwd, %name) : (i64,i64,i64) -> i64
    // SSH listings do not carry local device/inode identities.
    cf.cond_br %ssh, ^apply_check, ^identity
  ^identity:
    %same = llvm.call @oil_entry_identity(%id, %target) : (i64,i64) -> i1
    cf.cond_br %same, ^apply_check, ^out(%stale : i64)
  ^apply_check:
    cf.cond_br %apply, ^chmod, ^next
  ^chmod:
    %ma = arith.addi %modes, %off : i64
    %mode = llvm.call @ld64(%ma) : (i64) -> i64
    cf.cond_br %ssh, ^chmod_ssh, ^chmod_local
  ^chmod_ssh:
    %verb = llvm.mlir.addressof @s_op_chmod : !llvm.ptr
    %op = llvm.ptrtoint %verb : !llvm.ptr to i64
    %remote_rc = llvm.call @oil_transport(%op, %target, %mode, %zero, %zero, %zero, %zero, %lenp) : (i64,i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    cf.br ^status(%remote_rc : i64)
  ^chmod_local:
    %r = llvm.call @sys_fchmodat(%dirfd, %target, %mode, %zero) : (i64,i64,i64,i64) -> i64
    cf.br ^status(%r : i64)
  ^status(%rc: i64):
    %bad = arith.cmpi slt, %rc, %zero : i64
    cf.cond_br %bad, ^out(%rc : i64), ^next
  ^next:
    %following = arith.addi %i, %one : i64
    cf.br ^loop(%following : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func @oil_remove_tree(%path: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %cwd = llvm.mlir.constant(-100 : i64) : i64
    %r = llvm.call @oil_walk_tree(%cwd, %path, %cwd, %zero, %zero, %zero, %zero, %zero) : (i64,i64,i64,i64,i64,i64,i64,i64) -> i64
    llvm.return %r : i64
  }

  // Preserve exclusive creation of the leaf, including when creating parents.
  llvm.func @oil_mkdir_p(%path: i64, %mode: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %slash = arith.constant 47 : i64
    %cwd = arith.constant -100 : i64
    %missing = arith.constant -2 : i64
    %exists = arith.constant -17 : i64
    %direct = llvm.call @sys_mkdirat(%cwd, %path, %mode) : (i64,i64,i64) -> i64
    %need_parents = arith.cmpi eq, %direct, %missing : i64
    cf.cond_br %need_parents, ^scratch, ^out(%direct : i64)
  ^scratch:
    %n = llvm.call @strlen(%path) : (i64) -> i64
    %size = arith.addi %n, %one : i64
    %bytes = llvm.alloca %size x i8 : (i64) -> !llvm.ptr
    %buf = llvm.ptrtoint %bytes : !llvm.ptr to i64
    %copy = llvm.call @memcpy(%buf, %path, %size) : (i64,i64,i64) -> i64
    %end = llvm.call @oil_fs_trim_len(%path) : (i64) -> i64
    cf.br ^scan(%one : i64)
  ^scan(%at: i64):
    %more = arith.cmpi ult, %at, %end : i64
    cf.cond_br %more, ^find, ^leaf
  ^find:
    %sep = llvm.call @scan_byte_to(%buf, %at, %end, %slash) : (i64,i64,i64,i64) -> i64
    %found = arith.cmpi ult, %sep, %end : i64
    cf.cond_br %found, ^prefix, ^leaf
  ^prefix:
    %prev = arith.subi %sep, %one : i64
    %prior = llvm.call @load_byte(%buf, %prev) : (i64,i64) -> i64
    %repeated = arith.cmpi eq, %prior, %slash : i64
    cf.cond_br %repeated, ^advance, ^mkdir
  ^mkdir:
    %terminator = llvm.call @store_byte(%buf, %sep, %zero) : (i64,i64,i64) -> i64
    %rc = llvm.call @sys_mkdirat(%cwd, %buf, %mode) : (i64,i64,i64) -> i64
    %restore = llvm.call @store_byte(%buf, %sep, %slash) : (i64,i64,i64) -> i64
    %ok = arith.cmpi eq, %rc, %zero : i64
    %present = arith.cmpi eq, %rc, %exists : i64
    %ready = arith.ori %ok, %present : i1
    cf.cond_br %ready, ^advance, ^out(%rc : i64)
  ^advance:
    %next = arith.addi %sep, %one : i64
    cf.br ^scan(%next : i64)
  ^leaf:
    %created = llvm.call @sys_mkdirat(%cwd, %path, %mode) : (i64,i64,i64) -> i64
    cf.br ^out(%created : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func @oil_copy_file(%sparent: i64, %src: i64, %dparent: i64, %dst: i64, %perm: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %size = llvm.mlir.constant(16384 : i64) : i64
    %interrupted = llvm.mlir.constant(-4 : i64) : i64
    %io_error = llvm.mlir.constant(-5 : i64) : i64
    // O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC
    %in_flags = llvm.mlir.constant(657408 : i64) : i64
    // O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC
    %out_flags = llvm.mlir.constant(524481 : i64) : i64
    %in = llvm.call @sys_openat(%sparent, %src, %in_flags, %zero) : (i64,i64,i64,i64) -> i64
    %in_bad = arith.cmpi slt, %in, %zero : i64
    cf.cond_br %in_bad, ^ret(%in : i64), ^destination
  ^destination:
    %out = llvm.call @sys_openat(%dparent, %dst, %out_flags, %perm) : (i64,i64,i64,i64) -> i64
    %out_bad = arith.cmpi slt, %out, %zero : i64
    cf.cond_br %out_bad, ^open_failed, ^start
  ^open_failed:
    %ci = llvm.call @sys_close(%in) : (i64) -> i64
    cf.br ^ret(%out : i64)
  ^start:
    %bp = llvm.mlir.addressof @g_oil_dirbuf : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    cf.br ^read
  ^read:
    %n = llvm.call @sys_read(%in, %buf, %size) : (i64,i64,i64) -> i64
    %retry = arith.cmpi eq, %n, %interrupted : i64
    cf.cond_br %retry, ^read, ^read_result
  ^read_result:
    %eof_or_error = arith.cmpi sle, %n, %zero : i64
    cf.cond_br %eof_or_error, ^close(%n : i64), ^write(%buf, %n : i64, i64)
  ^write(%at: i64, %left: i64):
    %w = llvm.call @sys_write(%out, %at, %left) : (i64,i64,i64) -> i64
    %write_retry = arith.cmpi eq, %w, %interrupted : i64
    cf.cond_br %write_retry, ^write(%at, %left : i64, i64), ^write_result
  ^write_result:
    %write_bad = arith.cmpi sle, %w, %zero : i64
    %no_progress = arith.cmpi eq, %w, %zero : i64
    %write_error = arith.select %no_progress, %io_error, %w : i64
    cf.cond_br %write_bad, ^close(%write_error : i64), ^advance
  ^advance:
    %next = arith.addi %at, %w : i64
    %remaining = arith.subi %left, %w : i64
    %done = arith.cmpi eq, %remaining, %zero : i64
    cf.cond_br %done, ^read, ^write(%next, %remaining : i64, i64)
  ^close(%r: i64):
    %copied = arith.cmpi eq, %r, %zero : i64
    cf.cond_br %copied, ^set_mode, ^finish(%r : i64)
  ^set_mode:
    %set = llvm.call @oil_fs_fchmod(%out, %perm) : (i64,i64) -> i64
    cf.br ^finish(%set : i64)
  ^finish(%status_before_close: i64):
    %cr_in = llvm.call @sys_close(%in) : (i64) -> i64
    %cr_out = llvm.call @sys_close(%out) : (i64) -> i64
    %had_error = arith.cmpi slt, %status_before_close, %zero : i64
    %out_error = arith.cmpi slt, %cr_out, %zero : i64
    %close_result = arith.select %out_error, %cr_out, %cr_in : i64
    %result = arith.select %had_error, %status_before_close, %close_result : i64
    %failed = arith.cmpi slt, %result, %zero : i64
    cf.cond_br %failed, ^discard, ^ret(%result : i64)
  ^discard:
    // Only discard a file this copy created successfully with O_EXCL.
    %removed = llvm.call @sys_unlinkat(%dparent, %dst, %zero) : (i64,i64,i64) -> i64
    cf.br ^ret(%result : i64)
  ^ret(%status: i64):
    llvm.return %status : i64
  }

  llvm.func @oil_copy_symlink(%sparent: i64, %src: i64, %dparent: i64, %dst: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %size = llvm.mlir.constant(4096 : i64) : i64
    %too_long = llvm.mlir.constant(-36 : i64) : i64
    %sp = llvm.mlir.addressof @g_oil_dirbuf : !llvm.ptr
    %buf = llvm.load %sp : !llvm.ptr -> i64
    %n = llvm.call @sys_readlinkat(%sparent, %src, %buf, %size) : (i64,i64,i64,i64) -> i64
    %bad = arith.cmpi slt, %n, %zero : i64
    cf.cond_br %bad, ^out(%n : i64), ^check
  ^check:
    %truncated = arith.cmpi eq, %n, %size : i64
    cf.cond_br %truncated, ^out(%too_long : i64), ^link
  ^link:
    %z = llvm.call @store_byte(%buf, %n, %zero) : (i64,i64,i64) -> i64
    %r = llvm.call @sys_symlinkat(%buf, %dparent, %dst) : (i64,i64,i64) -> i64
    cf.br ^out(%r : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // A null destination selects post-order removal. Child names are relative
  // to open directories and stay in the parent's getdents buffer until return.
  // A positive result encodes the copied root directory's deferred mode + 1.
  llvm.func @oil_walk_tree(%sparent: i64, %src: i64, %dparent: i64, %dst: i64, %depth: i64, %rootino: i64, %rootdev: i64, %policy: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c19 = llvm.mlir.constant(19 : i64) : i64
    %c18 = llvm.mlir.constant(18 : i64) : i64
    %dt_dir = llvm.mlir.constant(4 : i64) : i64
    %eisdir = llvm.mlir.constant(-21 : i64) : i64
    %dot = llvm.mlir.constant(46 : i64) : i64
    %max_depth = llvm.mlir.constant(512 : i64) : i64
    %batch_size = llvm.mlir.constant(1024 : i64) : i64
    %interrupted = llvm.mlir.constant(-4 : i64) : i64
    %invalid = llvm.mlir.constant(-22 : i64) : i64
    %too_deep = llvm.mlir.constant(-40 : i64) : i64
    %type_mask = llvm.mlir.constant(61440 : i64) : i64
    %regular = llvm.mlir.constant(32768 : i64) : i64
    %directory = llvm.mlir.constant(16384 : i64) : i64
    %symlink = llvm.mlir.constant(40960 : i64) : i64
    %perm_mask = llvm.mlir.constant(4095 : i64) : i64
    %dir_perm = llvm.mlir.constant(448 : i64) : i64
    %nofollow = llvm.mlir.constant(256 : i64) : i64
    %empty_path = llvm.mlir.constant(4096 : i64) : i64
    %stat_mask = llvm.mlir.constant(259 : i64) : i64 // STATX_TYPE | STATX_MODE | STATX_INO
    %rmdir_flag = llvm.mlir.constant(512 : i64) : i64
    // O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC
    %dir_flags = llvm.mlir.constant(720896 : i64) : i64
    %removing = arith.cmpi eq, %dst, %zero : i64
    %at_root = arith.cmpi eq, %depth, %zero : i64
    %private_remove = arith.cmpi eq, %policy, %two : i64
    %stp = llvm.mlir.addressof @g_oil_statx : !llvm.ptr
    %st = llvm.load %stp : !llvm.ptr -> i64
    %st_mode = llvm.mlir.constant(28 : i64) : i64
    %st_ino = llvm.mlir.constant(32 : i64) : i64
    %st_dev = llvm.mlir.constant(136 : i64) : i64
    %mode_at = arith.addi %st, %st_mode : i64
    %ino_at = arith.addi %st, %st_ino : i64
    %dev_at = arith.addi %st, %st_dev : i64
    %sr = llvm.call @sys_statx(%sparent, %src, %nofollow, %stat_mask, %st) : (i64,i64,i64,i64,i64) -> i64
    %stat_bad = arith.cmpi slt, %sr, %zero : i64
    cf.cond_br %stat_bad, ^ret(%sr : i64), ^classify
  ^classify:
    %mode = llvm.call @ld16(%mode_at) : (i64) -> i64
    %type = arith.andi %mode, %type_mask : i64
    %is_dir = arith.cmpi eq, %type, %directory : i64
    %dir_mode = arith.andi %mode, %perm_mask : i64
    cf.cond_br %is_dir, ^check_depth, ^leaf
  ^leaf:
    cf.cond_br %removing, ^unlink, ^copy_leaf
  ^unlink:
    %ur = llvm.call @sys_unlinkat(%sparent, %src, %zero) : (i64,i64,i64) -> i64
    cf.br ^ret(%ur : i64)
  ^copy_leaf:
    %is_reg = arith.cmpi eq, %type, %regular : i64
    cf.cond_br %is_reg, ^file, ^check_link
  ^file:
    %perm = arith.andi %mode, %perm_mask : i64
    %fr = llvm.call @oil_copy_file(%sparent, %src, %dparent, %dst, %perm) : (i64,i64,i64,i64,i64) -> i64
    cf.br ^ret(%fr : i64)
  ^check_link:
    %is_link = arith.cmpi eq, %type, %symlink : i64
    cf.cond_br %is_link, ^link, ^ret(%invalid : i64)
  ^link:
    %lr = llvm.call @oil_copy_symlink(%sparent, %src, %dparent, %dst) : (i64,i64,i64,i64) -> i64
    cf.br ^ret(%lr : i64)
  ^check_depth:
    %limit = arith.cmpi uge, %depth, %max_depth : i64
    cf.cond_br %limit, ^ret(%too_deep : i64), ^check_root
  ^check_root:
    %no_root = arith.ori %at_root, %removing : i1
    cf.cond_br %no_root, ^prepare_open, ^check_identity
  ^check_identity:
    // Do not recurse into the new destination if it is inside the source.
    %ino = llvm.call @ld64(%ino_at) : (i64) -> i64
    %dev = llvm.call @ld64(%dev_at) : (i64) -> i64
    %same_ino = arith.cmpi eq, %ino, %rootino : i64
    %same_dev = arith.cmpi eq, %dev, %rootdev : i64
    %is_dest = arith.andi %same_ino, %same_dev : i1
    cf.cond_br %is_dest, ^ret(%invalid : i64), ^prepare_open
  ^prepare_open:
    cf.cond_br %private_remove, ^make_accessible, ^open_dir
  ^make_accessible:
    %access = llvm.call @oil_fs_chmod_nofollow(%sparent, %src, %dir_perm) : (i64,i64,i64) -> i64
    %access_bad = arith.cmpi slt, %access, %zero : i64
    cf.cond_br %access_bad, ^ret(%access : i64), ^open_dir
  ^open_dir:
    %sfd = llvm.call @sys_openat(%sparent, %src, %dir_flags, %zero) : (i64,i64,i64,i64) -> i64
    %open_bad = arith.cmpi slt, %sfd, %zero : i64
    cf.cond_br %open_bad, ^ret(%sfd : i64), ^choose_dir
  ^choose_dir:
    cf.cond_br %removing, ^start(%zero, %rootino, %rootdev : i64, i64, i64), ^guard
  ^guard:
    cf.cond_br %at_root, ^stat_stage, ^mkdir(%rootino, %rootdev : i64, i64)
  ^stat_stage:
    // Reject entering the private wrapper, before copying any of its contents.
    %name_len = llvm.call @strlen(%dst) : (i64) -> i64
    %empty = arith.addi %dst, %name_len : i64
    %ds = llvm.call @sys_statx(%dparent, %empty, %empty_path, %stat_mask, %st) : (i64,i64,i64,i64,i64) -> i64
    %ds_bad = arith.cmpi slt, %ds, %zero : i64
    cf.cond_br %ds_bad, ^close_src(%ds : i64), ^root_ready
  ^root_ready:
    %stage_ino = llvm.call @ld64(%ino_at) : (i64) -> i64
    %stage_dev = llvm.call @ld64(%dev_at) : (i64) -> i64
    cf.br ^mkdir(%stage_ino, %stage_dev : i64, i64)
  ^mkdir(%guard_ino: i64, %guard_dev: i64):
    %mk = llvm.call @sys_mkdirat(%dparent, %dst, %dir_perm) : (i64,i64,i64) -> i64
    %mkdir_bad = arith.cmpi slt, %mk, %zero : i64
    cf.cond_br %mkdir_bad, ^close_src(%mk : i64), ^make_dest_accessible
  ^make_dest_accessible:
    %access_dest = llvm.call @oil_fs_chmod_nofollow(%dparent, %dst, %dir_perm) : (i64,i64,i64) -> i64
    %dest_access_bad = arith.cmpi slt, %access_dest, %zero : i64
    cf.cond_br %dest_access_bad, ^close_src(%access_dest : i64), ^open_dest
  ^open_dest:
    %dfd = llvm.call @sys_openat(%dparent, %dst, %dir_flags, %zero) : (i64,i64,i64,i64) -> i64
    %dest_bad = arith.cmpi slt, %dfd, %zero : i64
    cf.cond_br %dest_bad, ^close_src(%dfd : i64), ^start(%dfd, %guard_ino, %guard_dev : i64, i64, i64)
  ^start(%to: i64, %dest_ino: i64, %dest_dev: i64):
    %bufp = llvm.alloca %batch_size x i8 : (i64) -> !llvm.ptr
    %buf = llvm.ptrtoint %bufp : !llvm.ptr to i64
    %child_depth = arith.addi %depth, %one : i64
    cf.br ^read
  ^read:
    %n = llvm.call @sys_getdents64(%sfd, %buf, %batch_size) : (i64,i64,i64) -> i64
    %retry = arith.cmpi eq, %n, %interrupted : i64
    cf.cond_br %retry, ^read, ^read_result
  ^read_result:
    %done = arith.cmpi sle, %n, %zero : i64
    cf.cond_br %done, ^finish(%n : i64), ^batch(%zero : i64)
  ^batch(%off: i64):
    %past = arith.cmpi uge, %off, %n : i64
    cf.cond_br %past, ^read, ^entry
  ^entry:
    %ent = arith.addi %buf, %off : i64
    %rl_at = arith.addi %ent, %c16 : i64
    %rlen = llvm.call @ld16(%rl_at) : (i64) -> i64
    %next_off = arith.addi %off, %rlen : i64
    %name = arith.addi %ent, %c19 : i64
    %first = llvm.call @load_byte(%name, %zero) : (i64,i64) -> i64
    %starts_dot = arith.cmpi eq, %first, %dot : i64
    cf.cond_br %starts_dot, ^dot_entry, ^child
  ^dot_entry:
    %second = llvm.call @load_byte(%name, %one) : (i64,i64) -> i64
    %single = arith.cmpi eq, %second, %zero : i64
    cf.cond_br %single, ^batch(%next_off : i64), ^double_check
  ^double_check:
    %second_dot = arith.cmpi eq, %second, %dot : i64
    cf.cond_br %second_dot, ^double_dot, ^child
  ^double_dot:
    %third = llvm.call @load_byte(%name, %two) : (i64,i64) -> i64
    %double = arith.cmpi eq, %third, %zero : i64
    cf.cond_br %double, ^batch(%next_off : i64), ^child
  ^child:
    cf.cond_br %removing, ^remove_entry, ^descend
  ^remove_entry:
    %dt_at = arith.addi %ent, %c18 : i64
    %dt = llvm.call @load_byte(%dt_at, %zero) : (i64,i64) -> i64
    %dir_hint = arith.cmpi eq, %dt, %dt_dir : i64
    cf.cond_br %dir_hint, ^descend, ^unlink_entry
  ^unlink_entry:
    // unlink never follows a symlink; a directory (including DT_UNKNOWN or a
    // name replaced since getdents) still needs the post-order walk.
    %unlink_rc = llvm.call @sys_unlinkat(%sfd, %name, %zero) : (i64,i64,i64) -> i64
    %became_dir = arith.cmpi eq, %unlink_rc, %eisdir : i64
    cf.cond_br %became_dir, ^descend, ^child_status(%unlink_rc : i64)
  ^descend:
    %child_dst = arith.select %removing, %zero, %name : i64
    %child_policy = arith.select %private_remove, %two, %zero : i64
    %r = llvm.call @oil_walk_tree(%sfd, %name, %to, %child_dst, %child_depth, %dest_ino, %dest_dev, %child_policy) : (i64,i64,i64,i64,i64,i64,i64,i64) -> i64
    cf.br ^child_status(%r : i64)
  ^child_status(%child_rc: i64):
    %child_bad = arith.cmpi slt, %child_rc, %zero : i64
    cf.cond_br %child_bad, ^finish(%child_rc : i64), ^batch(%next_off : i64)
  ^finish(%scan_result: i64):
    cf.cond_br %removing, ^close_src(%scan_result : i64), ^dir_copied
  ^dir_copied:
    %scan_ok = arith.cmpi eq, %scan_result, %zero : i64
    cf.cond_br %scan_ok, ^check_dir_mode, ^close_dest(%to, %scan_result : i64, i64)
  ^check_dir_mode:
    cf.cond_br %at_root, ^root_mode, ^set_dir_mode
  ^root_mode:
    // A cross-parent rename needs write permission to change the directory's ..
    // entry. Keep the root's private mode until publication if needed.
    %owner_write = llvm.mlir.constant(128 : i64) : i64
    %writable = arith.andi %dir_mode, %owner_write : i64
    %defer = arith.cmpi eq, %writable, %zero : i64
    %mode_result = arith.addi %dir_mode, %one : i64
    cf.cond_br %defer, ^close_dest(%to, %mode_result : i64, i64), ^set_dir_mode
  ^set_dir_mode:
    %set_mode = llvm.call @oil_fs_fchmod(%to, %dir_mode) : (i64,i64) -> i64
    cf.br ^close_dest(%to, %set_mode : i64, i64)
  ^close_dest(%dest_fd: i64, %dest_result: i64):
    %dc = llvm.call @sys_close(%dest_fd) : (i64) -> i64
    %dc_failed = arith.cmpi slt, %dc, %zero : i64
    %dest_error = arith.minsi %dest_result, %dc : i64
    %dest_status = arith.select %dc_failed, %dest_error, %dest_result : i64
    cf.br ^close_src(%dest_status : i64)
  ^close_src(%src_result: i64):
    %sc = llvm.call @sys_close(%sfd) : (i64) -> i64
    %sc_failed = arith.cmpi slt, %sc, %zero : i64
    %src_error = arith.minsi %src_result, %sc : i64
    %src_status = arith.select %sc_failed, %src_error, %src_result : i64
    %ok = arith.cmpi eq, %src_status, %zero : i64
    %remove_dir = arith.andi %removing, %ok : i1
    cf.cond_br %remove_dir, ^rmdir, ^ret(%src_status : i64)
  ^rmdir:
    %rd = llvm.call @sys_unlinkat(%sparent, %src, %rmdir_flag) : (i64,i64,i64) -> i64
    cf.br ^ret(%rd : i64)
  ^ret(%status: i64):
    llvm.return %status : i64
  }

  llvm.func internal @oil_local_identity(%path: i64, %inode: i64, %device: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %dirfd = llvm.mlir.constant(-100 : i64) : i64
    %nofollow = llvm.mlir.constant(256 : i64) : i64
    %stat_mask = llvm.mlir.constant(256 : i64) : i64 // STATX_INO
    %sp = llvm.mlir.addressof @g_oil_statx : !llvm.ptr
    %stat = llvm.load %sp : !llvm.ptr -> i64
    %r = llvm.call @sys_statx(%dirfd, %path, %nofollow, %stat_mask, %stat) : (i64,i64,i64,i64,i64) -> i64
    %failed = arith.cmpi slt, %r, %zero : i64
    cf.cond_br %failed, ^missing, ^check
  ^check:
    %ino_off = llvm.mlir.constant(32 : i64) : i64
    %dev_off = llvm.mlir.constant(136 : i64) : i64
    %ia = arith.addi %stat, %ino_off : i64
    %da = arith.addi %stat, %dev_off : i64
    %actual_inode = llvm.call @ld64(%ia) : (i64) -> i64
    %actual_device = llvm.call @ld64(%da) : (i64) -> i64
    %mask = llvm.call @ld32(%stat) : (i64) -> i64
    %ino_mask = arith.andi %mask, %stat_mask : i64
    %has_inode = arith.cmpi ne, %ino_mask, %zero : i64
    %same_inode = arith.cmpi eq, %actual_inode, %inode : i64
    %same_device = arith.cmpi eq, %actual_device, %device : i64
    %same_id = arith.andi %same_inode, %same_device : i1
    %same = arith.andi %same_id, %has_inode : i1
    llvm.return %same : i1
  ^missing:
    %no = llvm.mlir.constant(false) : i1
    llvm.return %no : i1
  }

  llvm.func internal @oil_entry_identity(%id: i64, %path: i64) -> i1 {
    %ino_off = llvm.mlir.constant(104 : i64) : i64
    %dev_off = llvm.mlir.constant(112 : i64) : i64
    %ino = llvm.call @oil_field(%id, %ino_off) : (i64,i64) -> i64
    %dev = llvm.call @oil_field(%id, %dev_off) : (i64,i64) -> i64
    %same = llvm.call @oil_local_identity(%path, %ino, %dev) : (i64,i64,i64) -> i1
    llvm.return %same : i1
  }

  llvm.func internal @oil_copy_record(%off: i64) -> i64 {
    %pp = llvm.mlir.addressof @g_oil_copy_paths : !llvm.ptr
    %base = llvm.load %pp : !llvm.ptr -> i64
    %record = arith.addi %base, %off : i64
    llvm.return %record : i64
  }

  llvm.func internal @oil_copy_identity(%record: i64, %path: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %sixteen = llvm.mlir.constant(16 : i64) : i64
    %ia = arith.addi %record, %eight : i64
    %ino = llvm.call @ld64(%ia) : (i64) -> i64
    %has_inode = arith.cmpi ne, %ino, %zero : i64
    cf.cond_br %has_inode, ^check, ^unverified
  ^check:
    %da = arith.addi %record, %sixteen : i64
    %dev = llvm.call @ld64(%da) : (i64) -> i64
    %same = llvm.call @oil_local_identity(%path, %ino, %dev) : (i64,i64,i64) -> i1
    llvm.return %same : i1
  ^unverified:
    // Remote backends do not expose a stable inode for comparison.
    %yes = llvm.mlir.constant(true) : i1
    llvm.return %yes : i1
  }

  llvm.func internal @oil_entry_basename(%path: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %len = llvm.call @strlen(%path) : (i64) -> i64
    %slash = llvm.call @path_last_slash(%path, %len) : (i64,i64) -> i64
    %start = arith.addi %slash, %one : i64
    %name = arith.addi %path, %start : i64
    llvm.return %name : i64
  }

  llvm.func internal @oil_stat_parent(%path: i64, %basename: i64, %stat: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %dirfd = llvm.mlir.constant(-100 : i64) : i64
    %mask = llvm.mlir.constant(256 : i64) : i64 // STATX_INO
    // Keep the slash and let the kernel resolve any aliases of the parent.
    %first = llvm.call @load_byte(%basename, %zero) : (i64,i64) -> i64
    %split = llvm.call @store_byte(%basename, %zero, %zero) : (i64,i64,i64) -> i64
    %result = llvm.call @sys_statx(%dirfd, %path, %zero, %mask, %stat) : (i64,i64,i64,i64,i64) -> i64
    %restore = llvm.call @store_byte(%basename, %zero, %first) : (i64,i64,i64) -> i64
    %ok = arith.cmpi eq, %result, %zero : i64
    cf.cond_br %ok, ^check_mask, ^failed
  ^check_mask:
    %stat_mask = llvm.call @ld32(%stat) : (i64) -> i64
    %reported = arith.andi %stat_mask, %mask : i64
    %has_inode = arith.cmpi ne, %reported, %zero : i64
    llvm.return %has_inode : i1
  ^failed:
    %no = llvm.mlir.constant(false) : i1
    llvm.return %no : i1
  }

  // Walk the resolved directory hierarchy, not the path's text: a parent
  // reached through a symlink or .. still belongs to the same source tree.
  llvm.func internal @oil_directory_outside(%path: i64, %end: i64, %inode: i64, %device: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %cwd = llvm.mlir.constant(-100 : i64) : i64
    %no_mount = llvm.mlir.constant(-1 : i64) : i64
    %open_flags = llvm.mlir.constant(2162688 : i64) : i64 // O_PATH | O_DIRECTORY
    %empty_path = llvm.mlir.constant(4096 : i64) : i64 // AT_EMPTY_PATH
    %stat_mask = llvm.mlir.constant(4352 : i64) : i64 // STATX_INO | STATX_MNT_ID
    %inode_off = llvm.mlir.constant(32 : i64) : i64
    %device_off = llvm.mlir.constant(136 : i64) : i64
    %mount_off = llvm.mlir.constant(144 : i64) : i64
    %sp = llvm.mlir.addressof @g_oil_statx : !llvm.ptr
    %stat = llvm.load %sp : !llvm.ptr -> i64
    %ia = arith.addi %stat, %inode_off : i64
    %da = arith.addi %stat, %device_off : i64
    %ma = arith.addi %stat, %mount_off : i64
    %dotdot = llvm.mlir.addressof @s_dotdot : !llvm.ptr
    %parent = llvm.ptrtoint %dotdot : !llvm.ptr to i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %empty = arith.addi %parent, %three : i64
    %no = llvm.mlir.constant(false) : i1
    %yes = llvm.mlir.constant(true) : i1
    %first = llvm.call @load_byte(%end, %zero) : (i64,i64) -> i64
    %split = llvm.call @store_byte(%end, %zero, %zero) : (i64,i64,i64) -> i64
    %fd = llvm.call @sys_openat(%cwd, %path, %open_flags, %zero) : (i64,i64,i64,i64) -> i64
    %restore = llvm.call @store_byte(%end, %zero, %first) : (i64,i64,i64) -> i64
    %opened = arith.cmpi sge, %fd, %zero : i64
    cf.cond_br %opened, ^walk(%fd, %zero, %zero, %no_mount : i64,i64,i64,i64), ^invalid
  ^walk(%current: i64, %prev_inode: i64, %prev_dev: i64, %prev_mount: i64):
    %result = llvm.call @sys_statx(%current, %empty, %empty_path, %stat_mask, %stat) : (i64,i64,i64,i64,i64) -> i64
    %ok = arith.cmpi eq, %result, %zero : i64
    cf.cond_br %ok, ^check_mask, ^finish(%no : i1)
  ^check_mask:
    %reported = llvm.call @ld32(%stat) : (i64) -> i64
    %available = arith.andi %reported, %stat_mask : i64
    %known = arith.cmpi eq, %available, %stat_mask : i64
    cf.cond_br %known, ^check_inode, ^finish(%no : i1)
  ^check_inode:
    %actual_inode = llvm.call @ld64(%ia) : (i64) -> i64
    %actual_device = llvm.call @ld64(%da) : (i64) -> i64
    %actual_mount = llvm.call @ld64(%ma) : (i64) -> i64
    %same_inode = arith.cmpi eq, %actual_inode, %inode : i64
    %same_device = arith.cmpi eq, %actual_device, %device : i64
    %inside = arith.andi %same_inode, %same_device : i1
    cf.cond_br %inside, ^finish(%no : i1), ^check_root
  ^check_root:
    // At the namespace root, opening .. returns the same directory and mount.
    %repeat_inode = arith.cmpi eq, %actual_inode, %prev_inode : i64
    %repeat_device = arith.cmpi eq, %actual_device, %prev_dev : i64
    %repeat_entry = arith.andi %repeat_inode, %repeat_device : i1
    %repeat_mount = arith.cmpi eq, %actual_mount, %prev_mount : i64
    %root = arith.andi %repeat_entry, %repeat_mount : i1
    cf.cond_br %root, ^finish(%yes : i1), ^up
  ^up:
    %next = llvm.call @sys_openat(%current, %parent, %open_flags, %zero) : (i64,i64,i64,i64) -> i64
    %closed = llvm.call @sys_close(%current) : (i64) -> i64
    %next_open = arith.cmpi sge, %next, %zero : i64
    cf.cond_br %next_open, ^walk(%next, %actual_inode, %actual_device, %actual_mount : i64,i64,i64,i64), ^invalid
  ^finish(%outside: i1):
    %released = llvm.call @sys_close(%current) : (i64) -> i64
    %close_ok = arith.cmpi eq, %released, %zero : i64
    %safe = arith.andi %outside, %close_ok : i1
    llvm.return %safe : i1
  ^invalid:
    llvm.return %no : i1
  }

  // Staged copies and clipboard rows both store the identity at offsets 8/16.
  llvm.func internal @oil_copy_dir_outside(%record: i64, %path: i64, %end: i64) -> i1 {
    %eight = llvm.mlir.constant(8 : i64) : i64
    %sixteen = llvm.mlir.constant(16 : i64) : i64
    %ia = arith.addi %record, %eight : i64
    %da = arith.addi %record, %sixteen : i64
    %inode = llvm.call @ld64(%ia) : (i64) -> i64
    %device = llvm.call @ld64(%da) : (i64) -> i64
    %outside = llvm.call @oil_directory_outside(%path, %end, %inode, %device) : (i64,i64,i64,i64) -> i1
    llvm.return %outside : i1
  }

  // Compare the directory entry, not just the file inode: separate hard links
  // can both be moved, but paths through aliases of the same parent cannot.
  llvm.func internal @oil_cut_entry_distinct(%source: i64, %source_name: i64, %other: i64, %other_name: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %equal = llvm.call @oil_str_eq(%source_name, %other_name) : (i64,i64) -> i64
    %same_name = arith.cmpi ne, %equal, %zero : i64
    cf.cond_br %same_name, ^parent, ^distinct
  ^parent:
    %sp = llvm.mlir.addressof @g_oil_statx : !llvm.ptr
    %stat = llvm.load %sp : !llvm.ptr -> i64
    %parent_ok = llvm.call @oil_stat_parent(%source, %source_name, %stat) : (i64,i64,i64) -> i1
    cf.cond_br %parent_ok, ^other_parent, ^conflict
  ^other_parent:
    %inode_off = llvm.mlir.constant(32 : i64) : i64
    %device_off = llvm.mlir.constant(136 : i64) : i64
    %ia = arith.addi %stat, %inode_off : i64
    %da = arith.addi %stat, %device_off : i64
    %inode = llvm.call @ld64(%ia) : (i64) -> i64
    %device = llvm.call @ld64(%da) : (i64) -> i64
    %other_parent_ok = llvm.call @oil_stat_parent(%other, %other_name, %stat) : (i64,i64,i64) -> i1
    cf.cond_br %other_parent_ok, ^compare, ^conflict
  ^compare:
    %other_inode = llvm.call @ld64(%ia) : (i64) -> i64
    %other_device = llvm.call @ld64(%da) : (i64) -> i64
    %inode_differs = arith.cmpi ne, %other_inode, %inode : i64
    %device_differs = arith.cmpi ne, %other_device, %device : i64
    %different = arith.ori %inode_differs, %device_differs : i1
    llvm.return %different : i1
  ^distinct:
    %yes = llvm.mlir.constant(true) : i1
    llvm.return %yes : i1
  ^conflict:
    %no = llvm.mlir.constant(false) : i1
    llvm.return %no : i1
  }

  // A cut competes with a listed rename/delete and other cuts regardless of row
  // order. Copies that leave the source intact are applied before these.
  llvm.func internal @oil_preflight_cut(%id: i64, %index: i64, %count: i64, %ops: i64, %cwd: i64, %scratch: i64, %directory: i1) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %five = llvm.mlir.constant(5 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %stride = llvm.mlir.constant(32 : i64) : i64
    %source = llvm.call @oil_ext_source(%id) : (i64) -> i64
    %name = llvm.call @oil_entry_basename(%source) : (i64) -> i64
    cf.br ^loop(%zero : i64)
  ^loop(%j: i64):
    %done = arith.cmpi eq, %j, %count : i64
    cf.cond_br %done, ^valid, ^op
  ^op:
    %off = arith.muli %j, %stride : i64
    %rec = arith.addi %ops, %off : i64
    %type = llvm.call @ld64(%rec) : (i64) -> i64
    %src_at = arith.addi %rec, %eight : i64
    %src = llvm.call @ld64(%src_at) : (i64) -> i64
    %rename = arith.cmpi eq, %type, %one : i64
    %delete = arith.cmpi eq, %type, %two : i64
    %listed = arith.ori %rename, %delete : i1
    cf.cond_br %listed, ^listed_source, ^check_ext
  ^listed_source:
    %listed_name = llvm.call @oil_name(%src) : (i64) -> i64
    %eq = llvm.call @oil_str_eq(%name, %listed_name) : (i64,i64) -> i64
    %matches = arith.cmpi ne, %eq, %zero : i64
    cf.cond_br %matches, ^listed_path, ^listed_tree
  ^listed_path:
    %listed_path = llvm.call @path_join(%scratch, %cwd, %listed_name) : (i64,i64,i64) -> i64
    %listed_basename = llvm.call @oil_entry_basename(%listed_path) : (i64) -> i64
    %listed_distinct = llvm.call @oil_cut_entry_distinct(%source, %name, %listed_path, %listed_basename) : (i64,i64,i64,i64) -> i1
    cf.cond_br %listed_distinct, ^listed_tree, ^conflict
  ^listed_tree:
    %kind = llvm.call @oil_field(%src, %eight) : (i64,i64) -> i64
    %listed_dir = arith.cmpi eq, %kind, %one : i64
    cf.cond_br %listed_dir, ^verify_listed_tree, ^next
  ^verify_listed_tree:
    %inode_off = llvm.mlir.constant(104 : i64) : i64
    %device_off = llvm.mlir.constant(112 : i64) : i64
    %inode = llvm.call @oil_field(%src, %inode_off) : (i64,i64) -> i64
    %device = llvm.call @oil_field(%src, %device_off) : (i64,i64) -> i64
    %outside_listed = llvm.call @oil_directory_outside(%source, %name, %inode, %device) : (i64,i64,i64,i64) -> i1
    cf.cond_br %outside_listed, ^next, ^conflict
  ^check_ext:
    %external = arith.cmpi eq, %type, %five : i64
    %later = arith.cmpi ugt, %j, %index : i64
    %other_row = arith.cmpi ne, %j, %index : i64
    %check_pair = arith.ori %later, %directory : i1
    %eligible = arith.andi %external, %other_row : i1
    %candidate = arith.andi %eligible, %check_pair : i1
    cf.cond_br %candidate, ^check_cut, ^next
  ^check_cut:
    %cut = llvm.call @oil_ext_is_cut(%src) : (i64) -> i1
    cf.cond_br %cut, ^external_path, ^next
  ^external_path:
    %external_path = llvm.call @oil_ext_source(%src) : (i64) -> i64
    %other_name = llvm.call @oil_entry_basename(%external_path) : (i64) -> i64
    cf.cond_br %later, ^compare, ^check_tree
  ^compare:
    %different = llvm.call @oil_cut_entry_distinct(%source, %name, %external_path, %other_name) : (i64,i64,i64,i64) -> i1
    cf.cond_br %different, ^check_tree, ^conflict
  ^check_tree:
    cf.cond_br %directory, ^verify_tree, ^next
  ^verify_tree:
    %record = llvm.call @oil_ext_record(%id) : (i64) -> i64
    %outside = llvm.call @oil_copy_dir_outside(%record, %external_path, %other_name) : (i64,i64,i64) -> i1
    cf.cond_br %outside, ^next, ^conflict
  ^next:
    %following = arith.addi %j, %one : i64
    cf.br ^loop(%following : i64)
  ^valid:
    %yes = llvm.mlir.constant(true) : i1
    llvm.return %yes : i1
  ^conflict:
    %no = llvm.mlir.constant(false) : i1
    llvm.return %no : i1
  }

  // Reject known conflicts before the first operation. Local operations still
  // use exclusive destinations and recheck sources immediately before use.
  llvm.func internal @oil_preflight(%count: i64, %ops: i64, %names: i64, %cwd: i64, %path: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %five = llvm.mlir.constant(5 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %s3_scheme = llvm.mlir.constant(9 : i64) : i64
    %sixteen = llvm.mlir.constant(16 : i64) : i64
    %twentyfour = llvm.mlir.constant(24 : i64) : i64
    %stride = llvm.mlir.constant(32 : i64) : i64
    %dirfd = llvm.mlir.constant(-100 : i64) : i64
    %nofollow = llvm.mlir.constant(256 : i64) : i64
    %missing = llvm.mlir.constant(-2 : i64) : i64
    %tp = llvm.mlir.addressof @g_trash_view : !llvm.ptr
    %trash_value = llvm.load %tp : !llvm.ptr -> i64
    %trash = arith.cmpi ne, %trash_value, %zero : i64
    %scheme = llvm.call @remote_is(%cwd) : (i64) -> i64
    %remote = arith.cmpi ne, %scheme, %zero : i64
    %s3 = arith.cmpi eq, %scheme, %s3_scheme : i64
    %skip_local = arith.ori %remote, %trash : i1
    %entryp = llvm.mlir.addressof @g_oil_count : !llvm.ptr
    %entries = llvm.load %entryp : !llvm.ptr -> i64
    %statp = llvm.mlir.addressof @g_oil_statx : !llvm.ptr
    %stat = llvm.load %statp : !llvm.ptr -> i64
    cf.br ^loop(%zero : i64)
  ^loop(%i: i64):
    %done = arith.cmpi eq, %i, %count : i64
    cf.cond_br %done, ^valid, ^op
  ^op:
    %off = arith.muli %i, %stride : i64
    %rec = arith.addi %ops, %off : i64
    %type = llvm.call @ld64(%rec) : (i64) -> i64
    %sa = arith.addi %rec, %eight : i64
    %src = llvm.call @ld64(%sa) : (i64) -> i64
    %rename = arith.cmpi eq, %type, %one : i64
    %delete = arith.cmpi eq, %type, %two : i64
    %listed = arith.ori %rename, %delete : i1
    cf.cond_br %listed, ^listed_source, ^stage_source
  ^listed_source:
    cf.cond_br %skip_local, ^destination, ^verify_entry
  ^verify_entry:
    %src_name = llvm.call @oil_name(%src) : (i64) -> i64
    %source = llvm.call @path_join(%path, %cwd, %src_name) : (i64,i64,i64) -> i64
    %same = llvm.call @oil_entry_identity(%src, %source) : (i64,i64) -> i1
    cf.cond_br %same, ^destination, ^invalid
  ^stage_source:
    cf.cond_br %trash, ^invalid, ^check_ext
  ^check_ext:
    %external = arith.cmpi eq, %type, %five : i64
    cf.cond_br %external, ^ext_local, ^check_copy
  ^ext_local:
    cf.cond_br %remote, ^invalid, ^ext_source
  ^ext_source:
    %ext_same = llvm.call @oil_ext_source_valid(%src) : (i64) -> i1
    cf.cond_br %ext_same, ^ext_kind, ^invalid
  ^ext_kind:
    %ext_record = llvm.call @oil_ext_record(%src) : (i64) -> i64
    %ext_directory = llvm.call @oil_ext_is_directory(%ext_record) : (i64) -> i1
    cf.cond_br %ext_directory, ^ext_tree, ^ext_cut
  ^ext_tree:
    %cwd_len = llvm.call @strlen(%cwd) : (i64) -> i64
    %cwd_end = arith.addi %cwd, %cwd_len : i64
    %ext_outside = llvm.call @oil_copy_dir_outside(%ext_record, %cwd, %cwd_end) : (i64,i64,i64) -> i1
    cf.cond_br %ext_outside, ^ext_cut, ^invalid
  ^ext_cut:
    %cut = llvm.call @oil_ext_is_cut(%src) : (i64) -> i1
    cf.cond_br %cut, ^verify_cut, ^destination
  ^verify_cut:
    %cut_valid = llvm.call @oil_preflight_cut(%src, %i, %count, %ops, %cwd, %path, %ext_directory) : (i64,i64,i64,i64,i64,i64,i1) -> i1
    cf.cond_br %cut_valid, ^destination, ^invalid
  ^check_copy:
    %copy = arith.cmpi eq, %type, %four : i64
    cf.cond_br %copy, ^verify_copy, ^destination
  ^verify_copy:
    %copy_record = llvm.call @oil_copy_record(%src) : (i64) -> i64
    %copy_path = arith.addi %copy_record, %twentyfour : i64
    %copy_same = llvm.call @oil_copy_identity(%copy_record, %copy_path) : (i64,i64) -> i1
    cf.cond_br %copy_same, ^copy_kind, ^invalid
  ^copy_kind:
    %copy_kind = llvm.call @ld64(%copy_record) : (i64) -> i64
    %copy_dir = arith.cmpi eq, %copy_kind, %one : i64
    %local_dst = arith.cmpi eq, %scheme, %zero : i64
    %local_tree = arith.andi %copy_dir, %local_dst : i1
    cf.cond_br %local_tree, ^copy_scheme, ^destination
  ^copy_scheme:
    %src_scheme = llvm.call @remote_is(%copy_path) : (i64) -> i64
    %local_tree_source = arith.cmpi eq, %src_scheme, %zero : i64
    cf.cond_br %local_tree_source, ^copy_tree, ^destination
  ^copy_tree:
    %dest_len = llvm.call @strlen(%cwd) : (i64) -> i64
    %dest_end = arith.addi %cwd, %dest_len : i64
    %copy_outside = llvm.call @oil_copy_dir_outside(%copy_record, %cwd, %dest_end) : (i64,i64,i64) -> i1
    cf.cond_br %copy_outside, ^destination, ^invalid
  ^destination:
    cf.cond_br %delete, ^next, ^dest_name
  ^dest_name:
    %na = arith.addi %rec, %sixteen : i64
    %noff = llvm.call @ld64(%na) : (i64) -> i64
    %name = arith.addi %names, %noff : i64
    %ka = arith.addi %rec, %twentyfour : i64
    %kind = llvm.call @ld64(%ka) : (i64) -> i64
    %dir = arith.cmpi eq, %kind, %one : i64
    %prefix = arith.andi %s3, %dir : i1
    cf.br ^duplicates(%zero : i64)
  ^duplicates(%j: i64):
    %previous_done = arith.cmpi eq, %j, %i : i64
    cf.cond_br %previous_done, ^check_existing, ^previous
  ^previous:
    %prev_off = arith.muli %j, %stride : i64
    %prev = arith.addi %ops, %prev_off : i64
    %prev_type = llvm.call @ld64(%prev) : (i64) -> i64
    %prev_del = arith.cmpi eq, %prev_type, %two : i64
    cf.cond_br %prev_del, ^prev_next, ^prev_kind
  ^prev_kind:
    %prev_ka = arith.addi %prev, %twentyfour : i64
    %prev_k = llvm.call @ld64(%prev_ka) : (i64) -> i64
    %prev_dir = arith.cmpi eq, %prev_k, %one : i64
    %prev_prefix = arith.andi %s3, %prev_dir : i1
    %same_kind = arith.cmpi eq, %prefix, %prev_prefix : i1
    cf.cond_br %same_kind, ^compare_prev, ^prev_next
  ^compare_prev:
    %prev_a = arith.addi %prev, %sixteen : i64
    %prev_n = llvm.call @ld64(%prev_a) : (i64) -> i64
    %prev_name = arith.addi %names, %prev_n : i64
    %eq = llvm.call @oil_str_eq(%name, %prev_name) : (i64,i64) -> i64
    %duplicate = arith.cmpi ne, %eq, %zero : i64
    cf.cond_br %duplicate, ^invalid, ^prev_next
  ^prev_next:
    %following = arith.addi %j, %one : i64
    cf.br ^duplicates(%following : i64)
  ^check_existing:
    cf.cond_br %trash, ^next, ^choose
  ^choose:
    cf.cond_br %remote, ^remote_entries(%zero : i64), ^local_target
  ^local_target:
    %target = llvm.call @path_join(%path, %cwd, %name) : (i64,i64,i64) -> i64
    %target_stat = llvm.call @sys_statx(%dirfd, %target, %nofollow, %zero, %stat) : (i64,i64,i64,i64,i64) -> i64
    %absent = arith.cmpi eq, %target_stat, %missing : i64
    cf.cond_br %absent, ^next, ^invalid
  ^remote_entries(%id: i64):
    %listed_done = arith.cmpi eq, %id, %entries : i64
    cf.cond_br %listed_done, ^next, ^remote_kind
  ^remote_kind:
    %listing_kind = llvm.call @oil_field(%id, %eight) : (i64,i64) -> i64
    %listing_dir = arith.cmpi eq, %listing_kind, %one : i64
    %listing_prefix = arith.andi %s3, %listing_dir : i1
    %matches_kind = arith.cmpi eq, %listing_prefix, %prefix : i1
    cf.cond_br %matches_kind, ^remote_name, ^remote_next
  ^remote_name:
    %entry_name = llvm.call @oil_name(%id) : (i64) -> i64
    %same_name = llvm.call @oil_str_eq(%name, %entry_name) : (i64,i64) -> i64
    %occupied = arith.cmpi ne, %same_name, %zero : i64
    cf.cond_br %occupied, ^invalid, ^remote_next
  ^remote_next:
    %next_id = arith.addi %id, %one : i64
    cf.br ^remote_entries(%next_id : i64)
  ^next:
    %next_i = arith.addi %i, %one : i64
    cf.br ^loop(%next_i : i64)
  ^valid:
    %yes = llvm.mlir.constant(true) : i1
    llvm.return %yes : i1
  ^invalid:
    %no = llvm.mlir.constant(false) : i1
    llvm.return %no : i1
  }

  // S3 uses the final slash to distinguish a prefix from a same-named object.
  // Only call this on mutable operation path scratch.
  llvm.func @oil_qualify_s3_dir(%path: i64, %scheme: i64, %kind: i64) -> i1 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %s3 = llvm.mlir.constant(9 : i64) : i64
    %is_s3 = arith.cmpi eq, %scheme, %s3 : i64
    %is_dir = arith.cmpi eq, %kind, %one : i64
    %qualified = arith.andi %is_s3, %is_dir : i1
    cf.cond_br %qualified, ^add_slash, ^done
  ^add_slash:
    %slash = llvm.call @ensure_trailing_slash(%path) : (i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %qualified : i1
  }

  llvm.func @oil_apply_plan() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c5 = llvm.mlir.constant(5 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %create_flags = llvm.mlir.constant(193 : i64) : i64 // O_WRONLY | O_CREAT | O_EXCL
    %c420 = llvm.mlir.constant(420 : i64) : i64
    %c493 = llvm.mlir.constant(493 : i64) : i64
    %cm100 = llvm.mlir.constant(-100 : i64) : i64
    %cnorepl = llvm.mlir.constant(1 : i64) : i64
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %pc = llvm.mlir.addressof @g_oil_plan_count : !llvm.ptr
    %pcount = llvm.load %pc : !llvm.ptr -> i64
    %op = llvm.mlir.addressof @g_oil_ops : !llvm.ptr
    %ob = llvm.load %op : !llvm.ptr -> i64
    %pn = llvm.mlir.addressof @g_oil_plan_names : !llvm.ptr
    %pnb = llvm.load %pn : !llvm.ptr -> i64
    %ocp2 = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %ocp2 : !llvm.ptr -> i64
    %fp = llvm.mlir.addressof @g_oil_fullpath : !llvm.ptr
    %full = llvm.load %fp : !llvm.ptr -> i64
    %ok = llvm.call @oil_preflight(%pcount, %ob, %pnb, %cwd, %full) : (i64,i64,i64,i64,i64) -> i1
    %apply = llvm.mlir.constant(true) : i1
    %verify = llvm.mlir.constant(false) : i1
    cf.cond_br %ok, ^verify_chmods, ^error
  ^verify_chmods:
    %chmod_validation = llvm.call @oil_apply_chmods(%verify, %cwd, %full) : (i1,i64,i64) -> i64
    %chmod_valid = arith.cmpi sge, %chmod_validation, %c0 : i64
    cf.cond_br %chmod_valid, ^loop(%c0, %c4 : i64, i64), ^error
  ^loop(%i: i64, %pass: i64):
    %internal_pass = arith.cmpi eq, %pass, %c4 : i64
    %done = arith.cmpi uge, %i, %pcount : i64
    cf.cond_br %done, ^phase_end, ^op(%i : i64)
  ^phase_end:
    cf.cond_br %internal_pass, ^chmods, ^after_chmods
  ^chmods:
    %permissions = llvm.call @oil_apply_chmods(%apply, %cwd, %full) : (i1,i64,i64) -> i64
    %chmod_ok = arith.cmpi sge, %permissions, %c0 : i64
    cf.cond_br %chmod_ok, ^loop(%c0, %c5 : i64, i64), ^error
  ^after_chmods:
    %external_pass = arith.cmpi eq, %pass, %c5 : i64
    cf.cond_br %external_pass, ^loop(%c0, %c0 : i64, i64), ^success
  ^op(%i2: i64):
    %off = arith.muli %i2, %c32 : i64
    %rec = arith.addi %ob, %off : i64
    %type = llvm.call @ld64(%rec) : (i64) -> i64
    // Keep original paths available to read-only copies. Preserve when each
    // copy sees chmods: internal copies run before them, clipboard copies after.
    %internal_copy = arith.cmpi eq, %type, %c4 : i64
    %fixed_phase = arith.ori %internal_pass, %internal_copy : i1
    cf.cond_br %fixed_phase, ^match_pass(%type : i64), ^check_ext_copy
  ^check_ext_copy:
    %ext_op = arith.cmpi eq, %type, %c5 : i64
    cf.cond_br %ext_op, ^ext_copy_kind, ^match_pass(%c0 : i64)
  ^ext_copy_kind:
    %ext_source_at = arith.addi %rec, %c8 : i64
    %ext_source_id = llvm.call @ld64(%ext_source_at) : (i64) -> i64
    %ext_cut = llvm.call @oil_ext_is_cut(%ext_source_id) : (i64) -> i1
    %ext_phase = arith.select %ext_cut, %c0, %c5 : i64
    cf.br ^match_pass(%ext_phase : i64)
  ^match_pass(%op_phase: i64):
    %matches = arith.cmpi eq, %op_phase, %pass : i64
    cf.cond_br %matches, ^dispatch, ^next(%i2 : i64)
  ^dispatch:
    %is1 = arith.cmpi eq, %type, %c1 : i64
    cf.cond_br %is1, ^rename, ^check2
  ^rename:
    %a8 = arith.addi %rec, %c8 : i64
    %srcid = llvm.call @ld64(%a8) : (i64) -> i64
    %a16 = arith.addi %rec, %c16 : i64
    %noff = llvm.call @ld64(%a16) : (i64) -> i64
    %dstn = arith.addi %pnb, %noff : i64
    %tvp = llvm.mlir.addressof @g_trash_view : !llvm.ptr
    %tvv = llvm.load %tvp : !llvm.ptr -> i64
    %tvon = arith.cmpi ne, %tvv, %c0 : i64
    cf.cond_br %tvon, ^trrename(%srcid, %dstn : i64, i64), ^normalrename
  ^trrename(%tsid: i64, %tdst: i64):
    %trr = llvm.call @oil_trash_apply_rename(%tsid, %tdst) : (i64,i64) -> i64
    %trbad = arith.cmpi slt, %trr, %c0 : i64
    cf.cond_br %trbad, ^error, ^next(%i2 : i64)
  ^normalrename:
    %srcn = llvm.call @oil_name(%srcid) : (i64) -> i64
    %sp1 = llvm.call @path_join(%full, %cwd, %srcn) : (i64,i64,i64) -> i64
    %p2p = llvm.mlir.addressof @g_oil_path2 : !llvm.ptr
    %dbuf = llvm.load %p2p : !llvm.ptr -> i64
    %dp1 = llvm.call @path_join(%dbuf, %cwd, %dstn) : (i64,i64,i64) -> i64
    %rm1 = llvm.call @remote_is(%full) : (i64) -> i64
    %rm2 = llvm.call @remote_is(%dbuf) : (i64) -> i64
    %isr1 = arith.cmpi ne, %rm1, %c0 : i64
    %isr2 = arith.cmpi ne, %rm2, %c0 : i64
    %anyr = arith.ori %isr1, %isr2 : i1
    cf.cond_br %anyr, ^remoterename, ^localrename
  ^remoterename:
    %rename_kind = llvm.call @oil_field(%srcid, %c8) : (i64,i64) -> i64
    %src_prefix = llvm.call @oil_qualify_s3_dir(%full, %rm1, %rename_kind) : (i64,i64,i64) -> i1
    %dst_prefix = llvm.call @oil_qualify_s3_dir(%dbuf, %rm2, %rename_kind) : (i64,i64,i64) -> i1
    %opmv = llvm.mlir.addressof @s_op_mv : !llvm.ptr
    %opmvi = llvm.ptrtoint %opmv : !llvm.ptr to i64
    %ro = llvm.mlir.addressof @g_clip_out : !llvm.ptr
    %rob = llvm.load %ro : !llvm.ptr -> i64
    %roc = llvm.mlir.addressof @g_clip_out_cap : !llvm.ptr
    %rcap = llvm.load %roc : !llvm.ptr -> i64
    %rlp = llvm.mlir.addressof @g_clip_out_len : !llvm.ptr
    %mres = llvm.call @remote_capture(%opmvi, %full, %dbuf, %rob, %rcap, %rlp) : (i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %mbad = arith.cmpi slt, %mres, %c0 : i64
    cf.cond_br %mbad, ^error, ^next(%i2 : i64)
  ^localrename:
    %local_same = llvm.call @oil_entry_identity(%srcid, %full) : (i64,i64) -> i1
    cf.cond_br %local_same, ^move_local, ^error
  ^move_local:
    %r = llvm.call @sys_renameat2(%cm100, %full, %cm100, %dbuf, %cnorepl) : (i64,i64,i64,i64,i64) -> i64
    %bad = arith.cmpi slt, %r, %c0 : i64
    cf.cond_br %bad, ^error, ^next(%i2 : i64)
  ^check2:
    %is2 = arith.cmpi eq, %type, %c2 : i64
    cf.cond_br %is2, ^delete, ^check3
  ^delete:
    %a8b = arith.addi %rec, %c8 : i64
    %srcid2 = llvm.call @ld64(%a8b) : (i64) -> i64
    %tvp2 = llvm.mlir.addressof @g_trash_view : !llvm.ptr
    %tvv2 = llvm.load %tvp2 : !llvm.ptr -> i64
    %tvon2 = arith.cmpi ne, %tvv2, %c0 : i64
    cf.cond_br %tvon2, ^trdelete(%srcid2 : i64), ^normaldelete
  ^trdelete(%tdid: i64):
    %tdr = llvm.call @oil_trash_apply_delete(%tdid) : (i64) -> i64
    %tdbad = arith.cmpi slt, %tdr, %c0 : i64
    cf.cond_br %tdbad, ^error, ^next(%i2 : i64)
  ^normaldelete:
    %srcn2 = llvm.call @oil_name(%srcid2) : (i64) -> i64
    %pp = llvm.call @path_join(%full, %cwd, %srcn2) : (i64,i64,i64) -> i64
    %rmdel = llvm.call @remote_is(%full) : (i64) -> i64
    %isrdel = arith.cmpi ne, %rmdel, %c0 : i64
    cf.cond_br %isrdel, ^delete_ready, ^verify_delete
  ^verify_delete:
    %delete_same = llvm.call @oil_entry_identity(%srcid2, %full) : (i64,i64) -> i1
    cf.cond_br %delete_same, ^delete_ready, ^error
  ^delete_ready:
    %del_kind = llvm.call @oil_field(%srcid2, %c8) : (i64,i64) -> i64
    %del_prefix = llvm.call @oil_qualify_s3_dir(%full, %rmdel, %del_kind) : (i64,i64,i64) -> i1
    %utp = llvm.mlir.addressof @g_use_trash : !llvm.ptr
    %utv = llvm.load %utp : !llvm.ptr -> i64
    %uton = arith.cmpi ne, %utv, %c0 : i64
    cf.cond_br %uton, ^trash_put_delete, ^notrash_delete
  ^trash_put_delete:
    %opp = llvm.mlir.addressof @s_op_trash_put : !llvm.ptr
    %oppi = llvm.ptrtoint %opp : !llvm.ptr to i64
    %tpo = llvm.mlir.addressof @g_clip_out : !llvm.ptr
    %tpob = llvm.load %tpo : !llvm.ptr -> i64
    %tpoc = llvm.mlir.addressof @g_clip_out_cap : !llvm.ptr
    %tpocap = llvm.load %tpoc : !llvm.ptr -> i64
    %tplp = llvm.mlir.addressof @g_clip_out_len : !llvm.ptr
    %tprc = llvm.call @oil_trash_capture(%oppi, %full, %c0, %tpob, %tpocap, %tplp) : (i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %tpbad = arith.cmpi slt, %tprc, %c0 : i64
    cf.cond_br %tpbad, ^error, ^next(%i2 : i64)
  ^notrash_delete:
    cf.cond_br %isrdel, ^remote_delete, ^local_delete
  ^remote_delete:
    %oprm = llvm.mlir.addressof @s_op_rm : !llvm.ptr
    %oprmi = llvm.ptrtoint %oprm : !llvm.ptr to i64
    %do = llvm.mlir.addressof @g_clip_out : !llvm.ptr
    %dob = llvm.load %do : !llvm.ptr -> i64
    %doc = llvm.mlir.addressof @g_clip_out_cap : !llvm.ptr
    %dcap = llvm.load %doc : !llvm.ptr -> i64
    %dlp = llvm.mlir.addressof @g_clip_out_len : !llvm.ptr
    %dres = llvm.call @remote_capture(%oprmi, %full, %c0, %dob, %dcap, %dlp) : (i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %dbad = arith.cmpi slt, %dres, %c0 : i64
    cf.cond_br %dbad, ^error, ^next(%i2 : i64)
  ^local_delete:
    %res = llvm.call @oil_remove_tree(%full) : (i64) -> i64
    %bad2 = arith.cmpi slt, %res, %c0 : i64
    cf.cond_br %bad2, ^error, ^next(%i2 : i64)
  ^check3:
    %is3 = arith.cmpi eq, %type, %c3 : i64
    cf.cond_br %is3, ^create, ^check4
  ^create:
    %a16b = arith.addi %rec, %c16 : i64
    %noff2 = llvm.call @ld64(%a16b) : (i64) -> i64
    %nm = arith.addi %pnb, %noff2 : i64
    %dp2 = llvm.call @path_join(%full, %cwd, %nm) : (i64,i64,i64) -> i64
    %a8c = arith.addi %rec, %c8 : i64
    %isd = llvm.call @ld64(%a8c) : (i64) -> i64
    %diron = arith.cmpi ne, %isd, %c0 : i64
    %rmc = llvm.call @remote_is(%full) : (i64) -> i64
    %isrc = arith.cmpi ne, %rmc, %c0 : i64
    cf.cond_br %isrc, ^remote_create(%diron : i1), ^local_create(%diron : i1)
  ^remote_create(%dirf: i1):
    cf.cond_br %dirf, ^remote_mkdir, ^remote_touch
  ^remote_mkdir:
    %flen = llvm.call @strlen(%full) : (i64) -> i64
    %fsl = arith.addi %full, %flen : i64
    %c47s = llvm.mlir.constant(47 : i64) : i64
    %stsl = llvm.call @store_byte(%fsl, %c0, %c47s) : (i64,i64,i64) -> i64
    %stz = llvm.call @store_byte(%fsl, %c1, %c0) : (i64,i64,i64) -> i64
    %opmk = llvm.mlir.addressof @s_op_mkdir : !llvm.ptr
    %opmki = llvm.ptrtoint %opmk : !llvm.ptr to i64
    cf.br ^remote_run_create(%opmki : i64)
  ^remote_touch:
    %optc = llvm.mlir.addressof @s_op_touch : !llvm.ptr
    %optci = llvm.ptrtoint %optc : !llvm.ptr to i64
    cf.br ^remote_run_create(%optci : i64)
  ^remote_run_create(%opc: i64):
    %rco = llvm.mlir.addressof @g_clip_out : !llvm.ptr
    %rcob = llvm.load %rco : !llvm.ptr -> i64
    %rcoc = llvm.mlir.addressof @g_clip_out_cap : !llvm.ptr
    %rcocap = llvm.load %rcoc : !llvm.ptr -> i64
    %rclp = llvm.mlir.addressof @g_clip_out_len : !llvm.ptr
    %crr = llvm.call @remote_capture(%opc, %full, %c0, %rcob, %rcocap, %rclp) : (i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %crbad = arith.cmpi slt, %crr, %c0 : i64
    cf.cond_br %crbad, ^error, ^next(%i2 : i64)
  ^local_create(%dirf2: i1):
    cf.cond_br %dirf2, ^mkdir, ^mkfile
  ^mkdir:
    %directory_mode = arith.constant 493 : i64
    %r4 = llvm.call @oil_mkdir_p(%full, %directory_mode) : (i64,i64) -> i64
    cf.br ^createcheck(%r4 : i64)
  ^mkfile:
    %fd = llvm.call @sys_openat(%cm100, %full, %create_flags, %c420) : (i64,i64,i64,i64) -> i64
    %fdbad = arith.cmpi slt, %fd, %c0 : i64
    cf.cond_br %fdbad, ^error, ^closefd(%fd : i64)
  ^closefd(%f: i64):
    %cl = llvm.call @sys_close(%f) : (i64) -> i64
    cf.br ^createcheck(%cl : i64)
  ^createcheck(%res2: i64):
    %bad3 = arith.cmpi slt, %res2, %c0 : i64
    cf.cond_br %bad3, ^error, ^next(%i2 : i64)
  ^check4:
    %is4 = arith.cmpi eq, %type, %c4 : i64
    cf.cond_br %is4, ^copyop, ^external_op
  ^external_op:
    %is5 = arith.cmpi eq, %type, %c5 : i64
    cf.cond_br %is5, ^external_copy, ^error
  ^external_copy:
    %ext_src_at = arith.addi %rec, %c8 : i64
    %ext_id = llvm.call @ld64(%ext_src_at) : (i64) -> i64
    %ext_name_at = arith.addi %rec, %c16 : i64
    %ext_off = llvm.call @ld64(%ext_name_at) : (i64) -> i64
    %ext_name = arith.addi %pnb, %ext_off : i64
    %ext_dest = llvm.call @path_join(%full, %cwd, %ext_name) : (i64,i64,i64) -> i64
    %ext_result = llvm.call @oil_ext_apply(%ext_id, %ext_dest) : (i64,i64) -> i64
    %ext_bad = arith.cmpi slt, %ext_result, %c0 : i64
    cf.cond_br %ext_bad, ^error, ^next(%i2 : i64)
  ^copyop:
    %a8d = arith.addi %rec, %c8 : i64
    %source_off = llvm.call @ld64(%a8d) : (i64) -> i64
    %copy_record = llvm.call @oil_copy_record(%source_off) : (i64) -> i64
    %spath = arith.addi %copy_record, %c24 : i64
    %copy_same = llvm.call @oil_copy_identity(%copy_record, %spath) : (i64,i64) -> i1
    cf.cond_br %copy_same, ^srcdone, ^error
  ^srcdone:
    %a16d = arith.addi %rec, %c16 : i64
    %dnoff = llvm.call @ld64(%a16d) : (i64) -> i64
    %dnm = arith.addi %pnb, %dnoff : i64
    %p2pd = llvm.mlir.addressof @g_oil_path2 : !llvm.ptr
    %dbufp = llvm.load %p2pd : !llvm.ptr -> i64
    %dpath = llvm.call @path_join(%dbufp, %cwd, %dnm) : (i64,i64,i64) -> i64
    %rcp1 = llvm.call @remote_is(%spath) : (i64) -> i64
    %rcp2 = llvm.call @remote_is(%dbufp) : (i64) -> i64
    %rc1 = arith.cmpi ne, %rcp1, %c0 : i64
    %rc2 = arith.cmpi ne, %rcp2, %c0 : i64
    %anyrc = arith.ori %rc1, %rc2 : i1
    cf.cond_br %anyrc, ^remote_copy, ^local_copy
  ^remote_copy:
    %kind_addr = arith.addi %rec, %c24 : i64
    %stored = llvm.call @ld64(%kind_addr) : (i64) -> i64
    %sdir = arith.cmpi eq, %stored, %c1 : i64
    cf.cond_br %sdir, ^copy_dir, ^run_copy(%spath : i64)
  ^copy_dir:
    %staged_copy = llvm.call @copy_cstr(%spath, %full) : (i64,i64) -> i64
    %src_slash = llvm.call @ensure_trailing_slash(%full) : (i64) -> i64
    %dst_slash = llvm.call @ensure_trailing_slash(%dbufp) : (i64) -> i64
    cf.br ^run_copy(%full : i64)
  ^run_copy(%copy_src: i64):
    %opcp = llvm.mlir.addressof @s_op_copy : !llvm.ptr
    %opcpi = llvm.ptrtoint %opcp : !llvm.ptr to i64
    %cpo = llvm.mlir.addressof @g_clip_out : !llvm.ptr
    %cpob = llvm.load %cpo : !llvm.ptr -> i64
    %cpoc = llvm.mlir.addressof @g_clip_out_cap : !llvm.ptr
    %cpc = llvm.load %cpoc : !llvm.ptr -> i64
    %cplp = llvm.mlir.addressof @g_clip_out_len : !llvm.ptr
    %cprc = llvm.call @remote_capture(%opcpi, %copy_src, %dbufp, %cpob, %cpc, %cplp) : (i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %cpbad = arith.cmpi slt, %cprc, %c0 : i64
    cf.cond_br %cpbad, ^error, ^next(%i2 : i64)
  ^local_copy:
    %cr = llvm.call @oil_fs_copy(%spath, %dbufp) : (i64,i64) -> i64
    %cok = arith.cmpi sge, %cr, %c0 : i64
    cf.cond_br %cok, ^next(%i2 : i64), ^error
  ^next(%i3: i64):
    %n = arith.addi %i3, %c1 : i64
    cf.br ^loop(%n, %pass : i64, i64)
  ^success:
    llvm.store %c0, %pc : i64, !llvm.ptr
    %confp = llvm.mlir.addressof @g_oil_confirm_pending : !llvm.ptr
    llvm.store %c0, %confp : i64, !llvm.ptr
    %chmodp = llvm.mlir.addressof @g_oil_chmod_count : !llvm.ptr
    llvm.store %c0, %chmodp : i64, !llvm.ptr
    %ld = llvm.call @oil_reload_now() : () -> i64
    %reload_failed = arith.cmpi slt, %ld, %c0 : i64
    cf.cond_br %reload_failed, ^reload_error, ^applied
  ^reload_error:
    llvm.return %ld : i64
  ^applied:
    %mp = llvm.mlir.addressof @m_oil_applied : !llvm.ptr
    %c25 = llvm.mlir.constant(25 : i64) : i64
    %st = llvm.call @set_status_global(%mp, %c25) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  ^error:
    %confp2 = llvm.mlir.addressof @g_oil_confirm_pending : !llvm.ptr
    llvm.store %c0, %confp2 : i64, !llvm.ptr
    %mp2 = llvm.mlir.addressof @m_oil_apply_error : !llvm.ptr
    %c37 = llvm.mlir.constant(37 : i64) : i64
    %st2 = llvm.call @set_status_global(%mp2, %c37) : (!llvm.ptr,i64) -> i64
    llvm.return %c0 : i64
  }

  llvm.func @oil_confirm_key(%k: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c89 = llvm.mlir.constant(89 : i64) : i64
    %c121 = llvm.mlir.constant(121 : i64) : i64
    %cp = llvm.mlir.addressof @g_oil_confirm_pending : !llvm.ptr
    %cv = llvm.load %cp : !llvm.ptr -> i64
    %on = arith.cmpi ne, %cv, %c0 : i64
    cf.cond_br %on, ^go, ^done
  ^go:
    %y1 = arith.cmpi eq, %k, %c121 : i64
    %y2 = arith.cmpi eq, %k, %c89 : i64
    %yes = arith.ori %y1, %y2 : i1
    cf.cond_br %yes, ^apply, ^cancel
  ^apply:
    %r = llvm.call @oil_apply_plan() : () -> i64
    llvm.return %c0 : i64
  ^cancel:
    llvm.store %c0, %cp : i64, !llvm.ptr
    %mp = llvm.mlir.addressof @m_oil_cancelled : !llvm.ptr
    %c27 = llvm.mlir.constant(27 : i64) : i64
    %st = llvm.call @set_status_global(%mp, %c27) : (!llvm.ptr,i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %c0 : i64
  }

  // Pump stdout and stdin together: a helper may produce output before reading
  // any input. Use a socket for stdin so an early close cannot SIGPIPE the editor.
  llvm.func internal @proc_pump_filter(%input: i64, %output: i64, %inptr: i64, %inlen: i64, %outptr: i64, %outcap: i64, %outlenp: !llvm.ptr) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c12 = llvm.mlir.constant(12 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %m2 = llvm.mlir.constant(-2 : i64) : i64
    %m3 = llvm.mlir.constant(-3 : i64) : i64
    %eintr = llvm.mlir.constant(-4 : i64) : i64
    %eagain = llvm.mlir.constant(-11 : i64) : i64
    %poll = llvm.mlir.constant(7 : i64) : i64
    %sendto = llvm.mlir.constant(44 : i64) : i64
    %send_flags = llvm.mlir.constant(16448 : i64) : i64  // MSG_NOSIGNAL | MSG_DONTWAIT
    %discard_size = llvm.mlir.constant(4096 : i64) : i64
    %discardp = llvm.alloca %discard_size x i8 : (i64) -> !llvm.ptr
    %discard = llvm.ptrtoint %discardp : !llvm.ptr to i64
    %pollp = llvm.alloca %c2 x i64 : (i64) -> !llvm.ptr
    %pollfds = llvm.ptrtoint %pollp : !llvm.ptr to i64
    %write_poll = arith.addi %pollfds, %c8 : i64
    %read_revents = arith.addi %pollfds, %c4 : i64
    %read_revents_at = arith.addi %read_revents, %c2 : i64
    %write_revents = arith.addi %pollfds, %c12 : i64
    %write_revents_at = arith.addi %write_revents, %c2 : i64
    %fd_mask = llvm.mlir.constant(4294967295 : i64) : i64
    %pollin = llvm.mlir.constant(4294967296 : i64) : i64  // POLLIN in pollfd.events
    %pollout = llvm.mlir.constant(17179869184 : i64) : i64  // POLLOUT in pollfd.events
    %false = llvm.mlir.constant(false) : i1
    %true = llvm.mlir.constant(true) : i1
    %empty = arith.cmpi eq, %inlen, %c0 : i64
    cf.cond_br %empty, ^close_empty, ^loop(%input, %output, %c0, %c0, %false, %false : i64, i64, i64, i64, i1, i1)
  ^close_empty:
    %close0 = llvm.call @sys_close(%input) : (i64) -> i64
    cf.br ^loop(%m1, %output, %c0, %c0, %false, %false : i64, i64, i64, i64, i1, i1)
  ^loop(%iw: i64, %ord: i64, %sent: i64, %received: i64, %overflow: i1, %write_failed: i1):
    %no_input = arith.cmpi eq, %iw, %m1 : i64
    %no_output = arith.cmpi eq, %ord, %m1 : i64
    %done = arith.andi %no_input, %no_output : i1
    cf.cond_br %done, ^complete, ^input_check
  ^input_check:
    // Without pending stdin there is only one blocking descriptor; read it
    // directly rather than polling before every read.
    cf.cond_br %no_input, ^read, ^poll
  ^poll:
    %read_fd = arith.andi %ord, %fd_mask : i64
    %read_pollfd = arith.ori %read_fd, %pollin : i64
    %set_read = llvm.call @st64(%pollfds, %read_pollfd) : (i64,i64) -> i64
    %write_fd = arith.andi %iw, %fd_mask : i64
    %write_pollfd = arith.ori %write_fd, %pollout : i64
    %set_write = llvm.call @st64(%write_poll, %write_pollfd) : (i64,i64) -> i64
    %ready = vl.syscall %poll(%pollfds, %c2, %m1) : i64
    %interrupted = arith.cmpi eq, %ready, %eintr : i64
    cf.cond_br %interrupted, ^loop(%iw, %ord, %sent, %received, %overflow, %write_failed : i64, i64, i64, i64, i1, i1), ^poll_check
  ^poll_check:
    %poll_failed = arith.cmpi slt, %ready, %c0 : i64
    cf.cond_br %poll_failed, ^fail, ^read_check
  ^read_check:
    %read_flags = llvm.call @ld16(%read_revents_at) : (i64) -> i64
    %read_ready = arith.cmpi ne, %read_flags, %c0 : i64
    cf.cond_br %read_ready, ^read, ^write_check(%ord, %received, %overflow : i64, i64, i1)
  ^read:
    // Drain beyond the cap through EOF, without treating exactly-full output
    // as overflow or making the child's exit status depend on the cap.
    %full = arith.cmpi eq, %received, %outcap : i64
    %dst = arith.addi %outptr, %received : i64
    %rem = arith.subi %outcap, %received : i64
    %read_dst = arith.select %full, %discard, %dst : i64
    %read_len = arith.select %full, %discard_size, %rem : i64
    %n = llvm.call @sys_read(%ord, %read_dst, %read_len) : (i64,i64,i64) -> i64
    %read_retry = arith.cmpi eq, %n, %eintr : i64
    cf.cond_br %read_retry, ^write_check(%ord, %received, %overflow : i64, i64, i1), ^read_result
  ^read_result:
    %read_failed = arith.cmpi slt, %n, %c0 : i64
    cf.cond_br %read_failed, ^fail, ^read_eof
  ^read_eof:
    %eof = arith.cmpi eq, %n, %c0 : i64
    cf.cond_br %eof, ^close_read, ^read_advance
  ^close_read:
    %close1 = llvm.call @sys_close(%ord) : (i64) -> i64
    cf.br ^write_check(%m1, %received, %overflow : i64, i64, i1)
  ^read_advance:
    %end = arith.addi %received, %n : i64
    %kept = arith.select %full, %received, %end : i64
    cf.br ^write_check(%ord, %kept, %full : i64, i64, i1)
  ^write_check(%next_read: i64, %next_received: i64, %next_overflow: i1):
    cf.cond_br %no_input, ^loop(%iw, %next_read, %sent, %next_received, %next_overflow, %write_failed : i64, i64, i64, i64, i1, i1), ^write_poll_check
  ^write_poll_check:
    %write_flags = llvm.call @ld16(%write_revents_at) : (i64) -> i64
    %write_ready = arith.cmpi ne, %write_flags, %c0 : i64
    cf.cond_br %write_ready, ^write, ^loop(%iw, %next_read, %sent, %next_received, %next_overflow, %write_failed : i64, i64, i64, i64, i1, i1)
  ^write:
    %src = arith.addi %inptr, %sent : i64
    %left = arith.subi %inlen, %sent : i64
    %w = vl.syscall %sendto(%iw, %src, %left, %send_flags, %c0, %c0) : i64
    %wrote = arith.cmpi sgt, %w, %c0 : i64
    cf.cond_br %wrote, ^write_advance, ^write_error
  ^write_advance:
    %total = arith.addi %sent, %w : i64
    %sent_all = arith.cmpi eq, %total, %inlen : i64
    cf.cond_br %sent_all, ^close_write(%total, %false : i64, i1), ^loop(%iw, %next_read, %total, %next_received, %next_overflow, %false : i64, i64, i64, i64, i1, i1)
  ^write_error:
    %write_interrupted = arith.cmpi eq, %w, %eintr : i64
    %would_block = arith.cmpi eq, %w, %eagain : i64
    %retry = arith.ori %write_interrupted, %would_block : i1
    cf.cond_br %retry, ^loop(%iw, %next_read, %sent, %next_received, %next_overflow, %false : i64, i64, i64, i64, i1, i1), ^close_write(%sent, %true : i64, i1)
  ^close_write(%total_sent: i64, %failed: i1):
    %close2 = llvm.call @sys_close(%iw) : (i64) -> i64
    cf.br ^loop(%m1, %next_read, %total_sent, %next_received, %next_overflow, %failed : i64, i64, i64, i64, i1, i1)
  ^complete:
    llvm.store %received, %outlenp : i64, !llvm.ptr
    %captured = arith.select %overflow, %m2, %c0 : i64
    %result = arith.select %write_failed, %m1, %captured : i64
    llvm.return %result : i64
  ^fail:
    %close3 = llvm.call @sys_close(%iw) : (i64) -> i64
    %close4 = llvm.call @sys_close(%ord) : (i64) -> i64
    llvm.return %m3 : i64
  }

  llvm.mlir.global internal constant @s_proc_devnull("/dev/null\00") : !llvm.array<10 x i8>

  // Most callers only accept complete output from a successful process.
  // In particular, a remote preview may use a truncated prefix only on success.
  llvm.func @proc_run_filter(%inptr: i64, %inlen: i64, %outptr: i64, %outcap: i64, %outlenp: !llvm.ptr, %merge_stderr: i1) -> i64 {
    %zero = arith.constant 0 : i64
    %truncated = arith.constant -2 : i64
    %capture = llvm.call @proc_capture_status(%inptr, %inlen, %outptr, %outcap, %outlenp, %merge_stderr) : (i64,i64,i64,i64,!llvm.ptr,i1) -> !llvm.struct<(i64,i1)>
    %status = llvm.extractvalue %capture[0] : !llvm.struct<(i64,i1)>
    %overflow = llvm.extractvalue %capture[1] : !llvm.struct<(i64,i1)>
    %success = arith.cmpi eq, %status, %zero : i64
    %limited = arith.andi %success, %overflow : i1
    %result = arith.select %limited, %truncated, %status : i64
    llvm.return %result : i64
  }

  // Keep overflow separate from process status: :make can use diagnostics
  // from a failed build, but only if the capture is complete.
  llvm.func internal @proc_capture_status(%inptr: i64, %inlen: i64, %outptr: i64, %outcap: i64, %outlenp: !llvm.ptr, %merge_stderr: i1) -> !llvm.struct<(i64,i1)> {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %m2 = llvm.mlir.constant(-2 : i64) : i64
    %no_overflow = arith.constant false
    %m3 = llvm.mlir.constant(-3 : i64) : i64
    %c127 = llvm.mlir.constant(127 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %eintr = llvm.mlir.constant(-4 : i64) : i64
    %socketpair = llvm.mlir.constant(53 : i64) : i64
    %fds = llvm.alloca %c2 x i64 : (i64) -> !llvm.ptr
    %f1 = llvm.ptrtoint %fds : !llvm.ptr to i64
    %f2 = arith.addi %f1, %c8 : i64
    llvm.store %c0, %outlenp : i64, !llvm.ptr
    %p1 = vl.syscall %socketpair(%c1, %c1, %c0, %f1) : i64  // AF_UNIX, SOCK_STREAM
    %b1 = arith.cmpi slt, %p1, %c0 : i64
    cf.cond_br %b1, ^fail, ^pipe
  ^pipe:
    %iwa = arith.addi %f1, %c4 : i64
    %ird = llvm.call @ld32(%f1) : (i64) -> i64
    %iw = llvm.call @ld32(%iwa) : (i64) -> i64
    %p2 = llvm.call @sys_pipe2(%f2, %c0) : (i64,i64) -> i64
    %b2 = arith.cmpi slt, %p2, %c0 : i64
    cf.cond_br %b2, ^close_input, ^fork
  ^fork:
    %owa = arith.addi %f2, %c4 : i64
    %ord = llvm.call @ld32(%f2) : (i64) -> i64
    %ow = llvm.call @ld32(%owa) : (i64) -> i64
    %pid = llvm.call @sys_fork() : () -> i64
    %ischild = arith.cmpi eq, %pid, %c0 : i64
    cf.cond_br %ischild, ^child, ^parent
  ^child:
    %csig = llvm.call @term_child_signals() : () -> i64
    %bad_signals = arith.cmpi slt, %csig, %c0 : i64
    cf.cond_br %bad_signals, ^child_fail, ^child_fds
  ^child_fds:
    %x1 = llvm.call @sys_close(%iw) : (i64) -> i64
    %x2 = llvm.call @sys_close(%ord) : (i64) -> i64
    %d1 = llvm.call @sys_dup2(%ird, %c0) : (i64,i64) -> i64
    %bad_stdin = arith.cmpi slt, %d1, %c0 : i64
    cf.cond_br %bad_stdin, ^child_fail, ^stdin_ready
  ^stdin_ready:
    %same_stdin = arith.cmpi eq, %ird, %c0 : i64
    cf.cond_br %same_stdin, ^stdout, ^close_stdin
  ^close_stdin:
    %x3 = llvm.call @sys_close(%ird) : (i64) -> i64
    cf.br ^stdout
  ^stdout:
    %d2 = llvm.call @sys_dup2(%ow, %c1) : (i64,i64) -> i64
    %bad_stdout = arith.cmpi slt, %d2, %c0 : i64
    cf.cond_br %bad_stdout, ^child_fail, ^close_stdout
  ^close_stdout:
    %x4 = llvm.call @sys_close(%ow) : (i64) -> i64
    cf.cond_br %merge_stderr, ^stderr(%c1 : i64), ^discard_stderr
  ^discard_stderr:
    %nullp = llvm.mlir.addressof @s_proc_devnull : !llvm.ptr
    %null = llvm.ptrtoint %nullp : !llvm.ptr to i64
    %discard = llvm.call @sys_open(%null, %c1, %c0) : (i64,i64,i64) -> i64
    %bad_null = arith.cmpi slt, %discard, %c0 : i64
    cf.cond_br %bad_null, ^child_fail, ^stderr(%discard : i64)
  ^stderr(%errfd: i64):
    %d3 = llvm.call @sys_dup2(%errfd, %c2) : (i64,i64) -> i64
    %bad_stderr = arith.cmpi slt, %d3, %c0 : i64
    cf.cond_br %bad_stderr, ^child_fail, ^stderr_ready
  ^stderr_ready:
    %extra = arith.cmpi sgt, %errfd, %c2 : i64
    cf.cond_br %extra, ^close_stderr, ^exec
  ^close_stderr:
    %x5 = llvm.call @sys_close(%errfd) : (i64) -> i64
    cf.br ^exec
  ^exec:
    %avp = llvm.mlir.addressof @g_proc_argv : !llvm.ptr
    %av = llvm.load %avp : !llvm.ptr -> i64
    %helper = llvm.call @ld64(%av) : (i64) -> i64
    %ep = llvm.mlir.addressof @g_envp : !llvm.ptr
    %env = llvm.load %ep : !llvm.ptr -> i64
    %ex = llvm.call @sys_execve(%helper, %av, %env) : (i64,i64,i64) -> i64
    cf.br ^child_fail
  ^child_fail:
    %exf = llvm.call @sys_exit(%c127) : (i64) -> i64
    cf.br ^fail
  ^parent:
    %c1b = llvm.call @sys_close(%ird) : (i64) -> i64
    %c2b = llvm.call @sys_close(%ow) : (i64) -> i64
    %started = arith.cmpi sgt, %pid, %c0 : i64
    cf.cond_br %started, ^pump, ^close_parent
  ^pump:
    %io = llvm.call @proc_pump_filter(%iw, %ord, %inptr, %inlen, %outptr, %outcap, %outlenp) : (i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %fatal = arith.cmpi eq, %io, %m3 : i64
    %stp = llvm.mlir.addressof @g_proc_status : !llvm.ptr
    %sti = llvm.ptrtoint %stp : !llvm.ptr to i64
    cf.cond_br %fatal, ^terminate, ^wait
  ^terminate:
    %sigkill = llvm.mlir.constant(9 : i64) : i64
    %kill = llvm.call @sys_kill(%pid, %sigkill) : (i64,i64) -> i64
    cf.br ^wait
  ^wait:
    %true = llvm.mlir.constant(true) : i1
    %not_fatal = arith.xori %fatal, %true : i1
    %wt = llvm.call @sys_wait4(%pid, %sti, %c0, %c0) : (i64,i64,i64,i64) -> i64
    %interrupted = arith.cmpi eq, %wt, %eintr : i64
    cf.cond_br %interrupted, ^wait, ^wait_check
  ^wait_check:
    %reaped = arith.cmpi eq, %wt, %pid : i64
    %valid_status = arith.andi %reaped, %not_fatal : i1
    cf.cond_br %valid_status, ^status, ^fail
  ^status:
    %st = llvm.call @ld32(%sti) : (i64) -> i64
    %sig = arith.andi %st, %c127 : i64
    %exited = arith.cmpi eq, %sig, %c0 : i64
    %code = arith.shrui %st, %c8 : i64
    %signaled = arith.addi %sig, %c128 : i64
    %child_status = arith.select %exited, %code, %signaled : i64
    %transport_failed = arith.cmpi eq, %io, %m1 : i64
    %status = arith.select %transport_failed, %m1, %child_status : i64
    %overflow = arith.cmpi eq, %io, %m2 : i64
    cf.br ^result(%status, %overflow : i64,i1)
  ^close_parent:
    %c3b = llvm.call @sys_close(%iw) : (i64) -> i64
    %c4b = llvm.call @sys_close(%ord) : (i64) -> i64
    cf.br ^fail
  ^close_input:
    %c5b = llvm.call @sys_close(%ird) : (i64) -> i64
    %c6b = llvm.call @sys_close(%iw) : (i64) -> i64
    cf.br ^fail
  ^fail:
    cf.br ^result(%m1, %no_overflow : i64,i1)
  ^result(%status_value: i64, %output_truncated: i1):
    %empty = llvm.mlir.undef : !llvm.struct<(i64,i1)>
    %with_status = llvm.insertvalue %status_value, %empty[0] : !llvm.struct<(i64,i1)>
    %result = llvm.insertvalue %output_truncated, %with_status[1] : !llvm.struct<(i64,i1)>
    llvm.return %result : !llvm.struct<(i64,i1)>
  }

