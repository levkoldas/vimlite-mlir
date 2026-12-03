  // %path is the writable, length-checked scratch path from the paste parser.
  llvm.func internal @oil_ext_add(%path: i64, %cut: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %slash = arith.constant 47 : i64
    %lead = llvm.call @load_byte(%path, %c0) : (i64,i64) -> i64
    %absolute = arith.cmpi eq, %lead, %slash : i64
    cf.cond_br %absolute, ^trim_path(%path : i64), ^anchor
  ^anchor:
    %fp = llvm.mlir.addressof @g_oil_fullpath : !llvm.ptr
    %resolved = llvm.load %fp : !llvm.ptr -> i64
    %anchored = llvm.call @prepare_document_path(%path, %resolved) : (i64,i64) -> i64
    %bad_path = arith.cmpi slt, %anchored, %c0 : i64
    cf.cond_br %bad_path, ^fail(%anchored : i64), ^trim_path(%resolved : i64)
  ^trim_path(%dst: i64):
    // Linux follows a directory symlink with a trailing slash even when the
    // copy/remove walk requests AT_SYMLINK_NOFOLLOW.
    %len = llvm.call @strlen(%dst) : (i64) -> i64
    cf.br ^trim(%len : i64)
  ^trim(%end: i64):
    %root_or_empty = arith.cmpi ule, %end, %c1 : i64
    cf.cond_br %root_or_empty, ^save(%end : i64), ^last
  ^last:
    %last_off = arith.subi %end, %c1 : i64
    %last_byte = llvm.call @load_byte(%dst, %last_off) : (i64,i64) -> i64
    %trailing = arith.cmpi eq, %last_byte, %slash : i64
    cf.cond_br %trailing, ^trim(%last_off : i64), ^save(%end : i64)
  ^save(%length: i64):
    %z = llvm.call @store_byte(%dst, %length, %c0) : (i64,i64,i64) -> i64
    %dirfd = llvm.mlir.constant(-100 : i64) : i64
    %nofollow = llvm.mlir.constant(256 : i64) : i64
    %mask = llvm.mlir.constant(257 : i64) : i64 // STATX_TYPE | STATX_INO
    %sptr = llvm.mlir.addressof @g_oil_statx : !llvm.ptr
    %stat = llvm.load %sptr : !llvm.ptr -> i64
    %sr = llvm.call @sys_statx(%dirfd, %dst, %nofollow, %mask, %stat) : (i64,i64,i64,i64,i64) -> i64
    %bad_stat = arith.cmpi slt, %sr, %c0 : i64
    cf.cond_br %bad_stat, ^fail(%sr : i64), ^record
  ^record:
    %c32 = arith.constant 32 : i64
    %eight = arith.constant 8 : i64
    %sixteen = arith.constant 16 : i64
    %twentyfour = arith.constant 24 : i64
    %mode_off = arith.constant 28 : i64
    %dev_off = arith.constant 136 : i64
    %inode_at = arith.addi %stat, %c32 : i64
    %device_at = arith.addi %stat, %dev_off : i64
    %mode_at = arith.addi %stat, %mode_off : i64
    %inode = llvm.call @ld64(%inode_at) : (i64) -> i64
    %device = llvm.call @ld64(%device_at) : (i64) -> i64
    %mode = llvm.call @ld16(%mode_at) : (i64) -> i64
    %separator = llvm.call @path_last_slash(%dst, %length) : (i64,i64) -> i64
    %name_start = arith.addi %separator, %c1 : i64
    %name = arith.addi %dst, %name_start : i64
    %len_name = arith.subi %length, %name_start : i64
    %empty_name = arith.cmpi eq, %len_name, %c0 : i64
    %invalid = llvm.mlir.constant(-22 : i64) : i64
    cf.cond_br %empty_name, ^fail(%invalid : i64), ^dot_check
  ^dot_check:
    %dot = llvm.mlir.constant(46 : i64) : i64
    %a = llvm.call @load_byte(%name, %c0) : (i64,i64) -> i64
    %b = llvm.call @load_byte(%name, %c1) : (i64,i64) -> i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %is_dot = arith.cmpi eq, %a, %dot : i64
    %second_dot = arith.cmpi eq, %b, %dot : i64
    %is_one = arith.cmpi eq, %len_name, %c1 : i64
    %is_two = arith.cmpi eq, %len_name, %two : i64
    %dotdot = arith.andi %is_two, %second_dot : i1
    %only_dots = arith.ori %is_one, %dotdot : i1
    %dot_entry = arith.andi %is_dot, %only_dots : i1
    cf.cond_br %dot_entry, ^fail(%invalid : i64), ^reserve_paths
  ^reserve_paths:
    %cp = llvm.mlir.addressof @g_ext_count : !llvm.ptr
    %cnt = llvm.load %cp : !llvm.ptr -> i64
    %idx = arith.addi %cnt, %c1 : i64
    %offset = llvm.call @oil_ext_path_offset(%cnt) : (i64) -> i64
    %bytes = arith.addi %length, %c1 : i64
    %need = arith.addi %offset, %bytes : i64
    %sp = llvm.mlir.addressof @g_ext_srcs : !llvm.ptr
    %sc = llvm.mlir.addressof @g_ext_srcs_cap : !llvm.ptr
    %er = llvm.call @ensure_mapping(%sp, %sc, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %src_failed = arith.cmpi slt, %er, %c0 : i64
    cf.cond_br %src_failed, ^fail(%er : i64), ^reserve_records
  ^reserve_records:
    %ecp = llvm.mlir.addressof @g_ext_cut : !llvm.ptr
    %ecc = llvm.mlir.addressof @g_ext_cut_cap : !llvm.ptr
    %stride = arith.constant 40 : i64
    %record_need = arith.muli %idx, %stride : i64
    %cut_alloc = llvm.call @ensure_mapping(%ecp, %ecc, %record_need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %cut_failed = arith.cmpi slt, %cut_alloc, %c0 : i64
    cf.cond_br %cut_failed, ^fail(%cut_alloc : i64), ^publish
  ^publish:
    %base = llvm.load %sp : !llvm.ptr -> i64
    %stored_path = arith.addi %base, %offset : i64
    %copy = llvm.call @memcpy(%stored_path, %dst, %bytes) : (i64,i64,i64) -> i64
    %recordp = llvm.call @oil_ext_record(%cnt) : (i64) -> i64
    %ri = arith.addi %recordp, %eight : i64
    %rd = arith.addi %recordp, %sixteen : i64
    %rm = arith.addi %recordp, %twentyfour : i64
    %rend = arith.addi %recordp, %c32 : i64
    %st = llvm.call @st64(%recordp, %cut) : (i64,i64) -> i64
    %si = llvm.call @st64(%ri, %inode) : (i64,i64) -> i64
    %sd = llvm.call @st64(%rd, %device) : (i64,i64) -> i64
    %sm = llvm.call @st64(%rm, %mode) : (i64,i64) -> i64
    %se = llvm.call @st64(%rend, %need) : (i64,i64) -> i64
    llvm.store %idx, %cp : i64, !llvm.ptr
    llvm.return %c0 : i64
  ^fail(%status: i64):
    llvm.return %status : i64
  }

  // NUL-terminated paths are packed in a separate arena. The preceding
  // record's end is this path's offset, so rolling back the count also
  // rolls back the arena without changing the offsets of surviving paths.
  llvm.func internal @oil_ext_path_offset(%id: i64) -> i64 {
    %zero = arith.constant 0 : i64
    %first = arith.cmpi eq, %id, %zero : i64
    cf.cond_br %first, ^start, ^previous
  ^start:
    llvm.return %zero : i64
  ^previous:
    %one = arith.constant 1 : i64
    %end_field = arith.constant 32 : i64
    %prior_id = arith.subi %id, %one : i64
    %prior = llvm.call @oil_ext_record(%prior_id) : (i64) -> i64
    %end_at = arith.addi %prior, %end_field : i64
    %end = llvm.call @ld64(%end_at) : (i64) -> i64
    llvm.return %end : i64
  }

  llvm.func internal @oil_ext_source(%id: i64) -> i64 {
    %off = llvm.call @oil_ext_path_offset(%id) : (i64) -> i64
    %p = llvm.mlir.addressof @g_ext_srcs : !llvm.ptr
    %base = llvm.load %p : !llvm.ptr -> i64
    %source = arith.addi %base, %off : i64
    llvm.return %source : i64
  }

  // Metadata and source records remain stable for the lifetime of the listing,
  // including while their row lives only in the undo snapshot.
  llvm.func internal @oil_ext_record(%id: i64) -> i64 {
    %stride = llvm.mlir.constant(40 : i64) : i64
    %p = llvm.mlir.addressof @g_ext_cut : !llvm.ptr
    %base = llvm.load %p : !llvm.ptr -> i64
    %off = arith.muli %id, %stride : i64
    %record = arith.addi %base, %off : i64
    llvm.return %record : i64
  }

  llvm.func @oil_ext_clear() -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %cp = llvm.mlir.addressof @g_ext_count : !llvm.ptr
    llvm.store %c0, %cp : i64, !llvm.ptr
    llvm.return %c0 : i64
  }

  llvm.func internal @oil_ext_source_valid(%id: i64) -> i1 {
    %eight = llvm.mlir.constant(8 : i64) : i64
    %sixteen = llvm.mlir.constant(16 : i64) : i64
    %src = llvm.call @oil_ext_source(%id) : (i64) -> i64
    %rec = llvm.call @oil_ext_record(%id) : (i64) -> i64
    %ia = arith.addi %rec, %eight : i64
    %da = arith.addi %rec, %sixteen : i64
    %inode = llvm.call @ld64(%ia) : (i64) -> i64
    %device = llvm.call @ld64(%da) : (i64) -> i64
    %valid = llvm.call @oil_local_identity(%src, %inode, %device) : (i64,i64,i64) -> i1
    llvm.return %valid : i1
  }

  llvm.func internal @oil_ext_is_cut(%id: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %rec = llvm.call @oil_ext_record(%id) : (i64) -> i64
    %cut = llvm.call @ld64(%rec) : (i64) -> i64
    %is_cut = arith.cmpi ne, %cut, %zero : i64
    llvm.return %is_cut : i1
  }

  llvm.func internal @oil_ext_is_directory(%record: i64) -> i1 {
    %mode_off = llvm.mlir.constant(24 : i64) : i64
    %kind_mask = llvm.mlir.constant(61440 : i64) : i64
    %dir_mode = llvm.mlir.constant(16384 : i64) : i64
    %ma = arith.addi %record, %mode_off : i64
    %mode = llvm.call @ld64(%ma) : (i64) -> i64
    %kind = arith.andi %mode, %kind_mask : i64
    %is_dir = arith.cmpi eq, %kind, %dir_mode : i64
    llvm.return %is_dir : i1
  }

  llvm.func internal @oil_ext_apply(%id: i64, %dst: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %stale = llvm.mlir.constant(-116 : i64) : i64
    %valid = llvm.call @oil_ext_source_valid(%id) : (i64) -> i1
    cf.cond_br %valid, ^copy, ^out(%stale : i64)
  ^copy:
    %src = llvm.call @oil_ext_source(%id) : (i64) -> i64
    %cr = llvm.call @oil_fs_copy(%src, %dst) : (i64,i64) -> i64
    %failed = arith.cmpi slt, %cr, %zero : i64
    cf.cond_br %failed, ^out(%cr : i64), ^cut
  ^cut:
    %is_cut = llvm.call @oil_ext_is_cut(%id) : (i64) -> i1
    cf.cond_br %is_cut, ^verify, ^out(%zero : i64)
  ^verify:
    %same = llvm.call @oil_ext_source_valid(%id) : (i64) -> i1
    cf.cond_br %same, ^remove, ^out(%stale : i64)
  ^remove:
    %removed = llvm.call @oil_remove_tree(%src) : (i64) -> i64
    cf.br ^out(%removed : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func @oil_basename_copy(%path: i64, %dst: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %len = llvm.call @strlen(%path) : (i64) -> i64
    cf.br ^trim(%len : i64)
  ^trim(%l: i64):
    %z = arith.cmpi eq, %l, %c0 : i64
    cf.cond_br %z, ^copy(%c0, %c0 : i64, i64), ^last(%l : i64)
  ^last(%l2: i64):
    %li = arith.subi %l2, %c1 : i64
    %la = arith.addi %path, %li : i64
    %b = llvm.call @load_byte(%la, %c0) : (i64,i64) -> i64
    %is = arith.cmpi eq, %b, %c47 : i64
    cf.cond_br %is, ^trim(%li : i64), ^scan(%li : i64)
  ^scan(%i: i64):
    %z2 = arith.cmpi slt, %i, %c0 : i64
    cf.cond_br %z2, ^copy(%c0, %l : i64, i64), ^peek(%i : i64)
  ^peek(%i2: i64):
    %a = arith.addi %path, %i2 : i64
    %b2 = llvm.call @load_byte(%a, %c0) : (i64,i64) -> i64
    %is2 = arith.cmpi eq, %b2, %c47 : i64
    cf.cond_br %is2, ^found(%i2 : i64), ^prev(%i2 : i64)
  ^prev(%i3: i64):
    %n = arith.subi %i3, %c1 : i64
    cf.br ^scan(%n : i64)
  ^found(%slash: i64):
    %st = arith.addi %slash, %c1 : i64
    cf.br ^copy(%st, %l : i64, i64)
  ^copy(%start: i64, %end: i64):
    %n2 = arith.subi %end, %start : i64
    %src = arith.addi %path, %start : i64
    %cb = llvm.call @copy_bytes(%dst, %src, %n2) : (i64,i64,i64) -> i64
    %za = arith.addi %dst, %n2 : i64
    %zz = llvm.call @store_byte(%za, %c0, %c0) : (i64,i64,i64) -> i64
    llvm.return %n2 : i64
  }

  llvm.func @oil_clip_prepare(%paste: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c13 = llvm.mlir.constant(13 : i64) : i64
    %c14 = llvm.mlir.constant(14 : i64) : i64
    %c17 = llvm.mlir.constant(17 : i64) : i64
    %c18 = llvm.mlir.constant(18 : i64) : i64
    %isp = arith.cmpi ne, %paste, %c0 : i64
    cf.cond_br %isp, ^pasteside, ^copyside
  ^copyside:
    %cp = llvm.mlir.addressof @s_env_clip_copy : !llvm.ptr
    %cpi = llvm.ptrtoint %cp : !llvm.ptr to i64
    %h = llvm.call @env_find(%cpi, %c13) : (i64,i64) -> i64
    %ap = llvm.mlir.addressof @s_env_clip_copy_arg : !llvm.ptr
    %api = llvm.ptrtoint %ap : !llvm.ptr to i64
    %a = llvm.call @env_find(%api, %c17) : (i64,i64) -> i64
    cf.br ^fill(%h, %a : i64, i64)
  ^pasteside:
    %pp = llvm.mlir.addressof @s_env_clip_paste : !llvm.ptr
    %ppi = llvm.ptrtoint %pp : !llvm.ptr to i64
    %hp = llvm.call @env_find(%ppi, %c14) : (i64,i64) -> i64
    %pap = llvm.mlir.addressof @s_env_clip_paste_arg : !llvm.ptr
    %papi = llvm.ptrtoint %pap : !llvm.ptr to i64
    %pa = llvm.call @env_find(%papi, %c18) : (i64,i64) -> i64
    cf.br ^fill(%hp, %pa : i64, i64)
  ^fill(%helper: i64, %arge: i64):
    %z = arith.cmpi eq, %helper, %c0 : i64
    cf.cond_br %z, ^nope, ^set
  ^set:
    %pp2 = llvm.mlir.addressof @g_proc_argv : !llvm.ptr
    %av = llvm.load %pp2 : !llvm.ptr -> i64
    %s0 = llvm.call @st64(%av, %helper) : (i64,i64) -> i64
    %a1 = arith.addi %av, %c8 : i64
    %s1 = llvm.call @st64(%a1, %arge) : (i64,i64) -> i64
    %a2 = arith.addi %av, %c16 : i64
    %s2 = llvm.call @st64(%a2, %c0) : (i64,i64) -> i64
    llvm.return %c1 : i64
  ^nope:
    llvm.return %c0 : i64
  }

  // The Desktop Entry Specification defines a colon-separated list of names.
  llvm.func internal @oil_clip_gnome_desktop(%names: i64) -> i1 {
    %zero = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %five = arith.constant 5 : i64
    %colon = arith.constant 58 : i64
    %gnome = llvm.mlir.addressof @s_gnome : !llvm.ptr
    %label = llvm.ptrtoint %gnome : !llvm.ptr to i64
    %length = llvm.call @strlen(%names) : (i64) -> i64
    cf.br ^scan(%zero : i64)
  ^scan(%start: i64):
    %end = llvm.call @scan_byte_to(%names, %start, %length, %colon) : (i64,i64,i64,i64) -> i64
    %size = arith.subi %end, %start : i64
    %fits = arith.cmpi eq, %size, %five : i64
    cf.cond_br %fits, ^compare, ^next
  ^compare:
    %name = arith.addi %names, %start : i64
    %eq = llvm.call @str_eq_n(%name, %label, %five) : (i64,i64,i64) -> i64
    %matched = arith.cmpi ne, %eq, %zero : i64
    cf.cond_br %matched, ^found, ^next
  ^next:
    %last = arith.cmpi eq, %end, %length : i64
    %following = arith.addi %end, %one : i64
    cf.cond_br %last, ^absent, ^scan(%following : i64)
  ^found:
    %yes = arith.constant true
    llvm.return %yes : i1
  ^absent:
    %no = arith.constant false
    llvm.return %no : i1
  }

  llvm.func @uri_encode(%src: i64, %dst: i64, %pos0: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c3 = llvm.mlir.constant(3 : i64) : i64
    %c4 = llvm.mlir.constant(4 : i64) : i64
    %c15 = llvm.mlir.constant(15 : i64) : i64
    %c37 = llvm.mlir.constant(37 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c57 = llvm.mlir.constant(57 : i64) : i64
    %c65 = llvm.mlir.constant(65 : i64) : i64
    %c90 = llvm.mlir.constant(90 : i64) : i64
    %c97 = llvm.mlir.constant(97 : i64) : i64
    %c122 = llvm.mlir.constant(122 : i64) : i64
    %c47 = llvm.mlir.constant(47 : i64) : i64
    %c45 = llvm.mlir.constant(45 : i64) : i64
    %c95 = llvm.mlir.constant(95 : i64) : i64
    %c46 = llvm.mlir.constant(46 : i64) : i64
    %c126 = llvm.mlir.constant(126 : i64) : i64
    cf.br ^loop(%c0, %pos0 : i64, i64)
  ^loop(%i: i64, %pos: i64):
    %p = arith.addi %src, %i : i64
    %b = llvm.call @load_byte(%p, %c0) : (i64,i64) -> i64
    %z = arith.cmpi eq, %b, %c0 : i64
    cf.cond_br %z, ^out(%pos : i64), ^check(%i, %pos, %b : i64, i64, i64)
  ^check(%i2: i64, %pos2: i64, %b2: i64):
    %n1 = arith.cmpi uge, %b2, %c48 : i64
    %n2 = arith.cmpi ule, %b2, %c57 : i64
    %n3 = arith.cmpi uge, %b2, %c65 : i64
    %n4 = arith.cmpi ule, %b2, %c90 : i64
    %n5 = arith.cmpi uge, %b2, %c97 : i64
    %n6 = arith.cmpi ule, %b2, %c122 : i64
    %a1 = arith.andi %n1, %n2 : i1
    %a2 = arith.andi %n3, %n4 : i1
    %a3 = arith.andi %n5, %n6 : i1
    %a4 = arith.ori %a1, %a2 : i1
    %alnum = arith.ori %a4, %a3 : i1
    %s1 = arith.cmpi eq, %b2, %c47 : i64
    %s2 = arith.cmpi eq, %b2, %c45 : i64
    %s3 = arith.cmpi eq, %b2, %c95 : i64
    %s4 = arith.cmpi eq, %b2, %c46 : i64
    %s5 = arith.cmpi eq, %b2, %c126 : i64
    %s12 = arith.ori %s1, %s2 : i1
    %s34 = arith.ori %s3, %s4 : i1
    %s1234 = arith.ori %s12, %s34 : i1
    %safe = arith.ori %s1234, %s5 : i1
    %keep = arith.ori %alnum, %safe : i1
    cf.cond_br %keep, ^raw(%i2, %pos2, %b2 : i64, i64, i64), ^pct(%i2, %pos2, %b2 : i64, i64, i64)
  ^raw(%i3: i64, %pos3: i64, %b3: i64):
    %d = arith.addi %dst, %pos3 : i64
    %st = llvm.call @store_byte(%d, %c0, %b3) : (i64,i64,i64) -> i64
    %i4 = arith.addi %i3, %c1 : i64
    %p4 = arith.addi %pos3, %c1 : i64
    cf.br ^loop(%i4, %p4 : i64, i64)
  ^pct(%i5: i64, %pos5: i64, %b4: i64):
    %d1 = arith.addi %dst, %pos5 : i64
    %st1 = llvm.call @store_byte(%d1, %c0, %c37) : (i64,i64,i64) -> i64
    %hi = arith.shrui %b4, %c4 : i64
    %lo = arith.andi %b4, %c15 : i64
    %hc = llvm.call @hex_digit_upper(%hi) : (i64) -> i64
    %lc = llvm.call @hex_digit_upper(%lo) : (i64) -> i64
    %a1b = arith.addi %pos5, %c1 : i64
    %d2 = arith.addi %dst, %a1b : i64
    %st2 = llvm.call @store_byte(%d2, %c0, %hc) : (i64,i64,i64) -> i64
    %a2b = arith.addi %pos5, %c2 : i64
    %d3 = arith.addi %dst, %a2b : i64
    %st3 = llvm.call @store_byte(%d3, %c0, %lc) : (i64,i64,i64) -> i64
    %i6 = arith.addi %i5, %c1 : i64
    %p6 = arith.addi %pos5, %c3 : i64
    cf.br ^loop(%i6, %p6 : i64, i64)
  ^out(%pos7: i64):
    llvm.return %pos7 : i64
  }

  llvm.func @hex_digit_upper(%v: i64) -> i64 {
    %c10 = llvm.mlir.constant(10 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c55 = llvm.mlir.constant(55 : i64) : i64
    %big = arith.cmpi uge, %v, %c10 : i64
    %letter = arith.addi %v, %c55 : i64
    %digit = arith.addi %v, %c48 : i64
    %r = arith.select %big, %letter, %digit : i64
    llvm.return %r : i64
  }

  llvm.func @uri_decode(%src: i64, %len: i64, %dst: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %n = llvm.call @decode_hex_pairs(%src, %len, %dst, %one) : (i64,i64,i64,i64) -> i64
    llvm.return %n : i64
  }

  llvm.func @hex_value(%c: i64) -> i64 {
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c57 = llvm.mlir.constant(57 : i64) : i64
    %c65 = llvm.mlir.constant(65 : i64) : i64
    %c70 = llvm.mlir.constant(70 : i64) : i64
    %c97 = llvm.mlir.constant(97 : i64) : i64
    %c102 = llvm.mlir.constant(102 : i64) : i64
    %d = arith.subi %c, %c48 : i64
    %is1 = arith.cmpi uge, %c, %c48 : i64
    %is2 = arith.cmpi ule, %c, %c57 : i64
    %is3 = arith.cmpi uge, %c, %c65 : i64
    %is4 = arith.cmpi ule, %c, %c70 : i64
    %is5 = arith.cmpi uge, %c, %c97 : i64
    %is6 = arith.cmpi ule, %c, %c102 : i64
    %a1 = arith.andi %is1, %is2 : i1
    %a2 = arith.andi %is3, %is4 : i1
    %a3 = arith.andi %is5, %is6 : i1
    %c55 = llvm.mlir.constant(55 : i64) : i64
    %c87 = llvm.mlir.constant(87 : i64) : i64
    %dh = arith.subi %c, %c55 : i64
    %dl = arith.subi %c, %c87 : i64
    %v1 = arith.select %a2, %dh, %d : i64
    %v2 = arith.select %a3, %dl, %v1 : i64
    %letters = arith.ori %a2, %a3 : i1
    %valid = arith.ori %a1, %letters : i1
    %invalid = llvm.mlir.constant(-1 : i64) : i64
    %value = arith.select %valid, %v2, %invalid : i64
    llvm.return %value : i64
  }

  // Publish one text splice and one origin vector update for a whole paste.
  llvm.func internal @oil_append_ext_rows(%first: i64, %count: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %eight = llvm.mlir.constant(8 : i64) : i64
    %newline = llvm.mlir.constant(10 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %ext_tag = llvm.mlir.constant(-9223372036854775808 : i64) : i64
    %invalid = llvm.mlir.constant(-22 : i64) : i64
    %lp = llvm.mlir.addressof @g_doclen : !llvm.ptr
    %len = llvm.load %lp : !llvm.ptr -> i64
    %ocp = llvm.mlir.addressof @g_oil_line_origin_count : !llvm.ptr
    %origins = llvm.load %ocp : !llvm.ptr -> i64
    %rows = llvm.call @line_count_now() : () -> i64
    %tracked = arith.cmpi eq, %origins, %rows : i64
    cf.cond_br %tracked, ^prepare, ^out(%invalid : i64)
  ^prepare:
    %starting_empty = arith.cmpi eq, %len, %zero : i64
    %start_row = arith.select %starting_empty, %zero, %rows : i64
    %row_count = arith.subi %count, %first : i64
    %last_row = arith.addi %start_row, %row_count : i64
    %last_index = arith.subi %last_row, %one : i64
    %reserved = llvm.call @oil_origin_ensure(%last_index) : (i64) -> i64
    %reserve_failed = arith.cmpi slt, %reserved, %zero : i64
    cf.cond_br %reserve_failed, ^out(%reserved : i64), ^scratch
  ^scratch:
    %io = llvm.mlir.addressof @g_pt_io : !llvm.ptr
    %ioc = llvm.mlir.addressof @g_pt_io_cap : !llvm.ptr
    %np = llvm.mlir.addressof @g_oil_name : !llvm.ptr
    %name = llvm.load %np : !llvm.ptr -> i64
    cf.br ^rows(%first, %zero : i64, i64)
  ^rows(%i: i64, %written: i64):
    %source = llvm.call @oil_ext_source(%i) : (i64) -> i64
    %n = llvm.call @oil_basename_copy(%source, %name) : (i64,i64) -> i64
    %worst_name = arith.muli %n, %two : i64
    %with_name = arith.addi %written, %worst_name : i64
    %need = arith.addi %with_name, %two : i64
    %alloc = llvm.call @ensure_mapping(%io, %ioc, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %alloc_failed = arith.cmpi slt, %alloc, %zero : i64
    cf.cond_br %alloc_failed, ^out(%alloc : i64), ^encode
  ^encode:
    %buf = llvm.load %io : !llvm.ptr -> i64
    %dst = arith.addi %buf, %written : i64
    %first_record = arith.cmpi eq, %i, %first : i64
    %skip_separator = arith.andi %starting_empty, %first_record : i1
    cf.cond_br %skip_separator, ^name(%dst : i64), ^separator
  ^separator:
    %delim = llvm.call @store_byte(%dst, %zero, %newline) : (i64,i64,i64) -> i64
    %text = arith.addi %dst, %one : i64
    cf.br ^name(%text : i64)
  ^name(%text_dst: i64):
    %encoded = llvm.call @oil_encode_name(%text_dst, %name, %n) : (i64,i64,i64) -> i64
    %end = arith.addi %text_dst, %encoded : i64
    %rec = llvm.call @oil_ext_record(%i) : (i64) -> i64
    %is_dir = llvm.call @oil_ext_is_directory(%rec) : (i64) -> i1
    cf.cond_br %is_dir, ^mark_dir, ^next(%end : i64)
  ^mark_dir:
    %mark = llvm.call @store_byte(%end, %zero, %slash) : (i64,i64,i64) -> i64
    %marked = arith.addi %end, %one : i64
    cf.br ^next(%marked : i64)
  ^next(%encoded_end: i64):
    %next_i = arith.addi %i, %one : i64
    %used = arith.subi %encoded_end, %buf : i64
    %done = arith.cmpi eq, %next_i, %count : i64
    cf.cond_br %done, ^snapshot, ^rows(%next_i, %used : i64, i64)
  ^snapshot:
    %preserve_rows = arith.constant false
    %inserted = llvm.call @pt_replace_with_undo(%len, %zero, %buf, %used, %preserve_rows) : (i64,i64,i64,i64,i1) -> i64
    %insert_failed = arith.cmpi slt, %inserted, %zero : i64
    cf.cond_br %insert_failed, ^out(%inserted : i64), ^publish
  ^publish:
    %op = llvm.mlir.addressof @g_oil_line_origin : !llvm.ptr
    %base = llvm.load %op : !llvm.ptr -> i64
    cf.br ^origins(%first, %start_row : i64, i64)
  ^origins(%id: i64, %row: i64):
    %origin = arith.addi %ext_tag, %id : i64
    %off = arith.muli %row, %eight : i64
    %oa = arith.addi %base, %off : i64
    %stored = llvm.call @st64(%oa, %origin) : (i64,i64) -> i64
    %next_id = arith.addi %id, %one : i64
    %next_row = arith.addi %row, %one : i64
    %all = arith.cmpi eq, %next_id, %count : i64
    cf.cond_br %all, ^finish, ^origins(%next_id, %next_row : i64, i64)
  ^finish:
    llvm.store %last_row, %ocp : i64, !llvm.ptr
    %dp = llvm.mlir.addressof @g_dirty : !llvm.ptr
    llvm.store %one, %dp : i64, !llvm.ptr
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %last_start = llvm.call @line_start(%last_index) : (i64) -> i64
    llvm.store %last_start, %curp : i64, !llvm.ptr
    %invalidated = llvm.call @col_cache_invalidate() : () -> i64
    cf.br ^out(%zero : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @oil_clip_local_cwd() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %cp = llvm.mlir.addressof @g_oil_cwd : !llvm.ptr
    %cwd = llvm.load %cp : !llvm.ptr -> i64
    %first = llvm.call @load_byte(%cwd, %zero) : (i64,i64) -> i64
    %absolute = arith.cmpi eq, %first, %slash : i64
    %tp = llvm.mlir.addressof @g_trash_view : !llvm.ptr
    %trash = llvm.load %tp : !llvm.ptr -> i64
    %ordinary = arith.cmpi eq, %trash, %zero : i64
    %local = arith.andi %absolute, %ordinary : i1
    %result = arith.select %local, %cwd, %zero : i64
    llvm.return %result : i64
  }

  llvm.func @oil_clipboard_copy() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %seven = llvm.mlir.constant(7 : i64) : i64
    %plain = llvm.mlir.addressof @s_file_uri : !llvm.ptr
    %cwd = llvm.call @oil_clip_local_cwd() : () -> i64
    %local = arith.cmpi ne, %cwd, %zero : i64
    cf.cond_br %local, ^entry, ^unavail
  ^entry:
    %curp = llvm.mlir.addressof @g_cursor : !llvm.ptr
    %cur = llvm.load %curp : !llvm.ptr -> i64
    %line = llvm.call @current_line(%cur) : (i64) -> i64
    %id = llvm.call @oil_entry_at_row(%line) : (i64) -> i64
    %valid = arith.cmpi sge, %id, %zero : i64
    cf.cond_br %valid, ^path, ^unavail
  ^path:
    %name = llvm.call @oil_name(%id) : (i64) -> i64
    %fp = llvm.mlir.addressof @g_oil_fullpath : !llvm.ptr
    %full = llvm.load %fp : !llvm.ptr -> i64
    %joined = llvm.call @path_join(%full, %cwd, %name) : (i64,i64,i64) -> i64
    %path_len = llvm.call @strlen(%full) : (i64) -> i64
    %path_limit = llvm.mlir.constant(4096 : i64) : i64
    %fits = arith.cmpi ult, %path_len, %path_limit : i64
    cf.cond_br %fits, ^transport, ^unavail
  ^transport:
    %osc52_cap = llvm.mlir.constant(128 : i64) : i64
    %has52 = llvm.call @term_cap(%osc52_cap) : (i64) -> i64
    %osc = arith.cmpi ne, %has52, %zero : i64
    cf.cond_br %osc, ^encode(%plain, %seven : !llvm.ptr, i64), ^helper
  ^helper:
    %prep = llvm.call @oil_clip_prepare(%zero) : (i64) -> i64
    %ready = arith.cmpi ne, %prep, %zero : i64
    cf.cond_br %ready, ^desktop, ^unavail
  ^desktop:
    %dp = llvm.mlir.addressof @s_env_desktop : !llvm.ptr
    %di = llvm.ptrtoint %dp : !llvm.ptr to i64
    %envlen = llvm.mlir.constant(19 : i64) : i64
    %desk = llvm.call @env_find(%di, %envlen) : (i64,i64) -> i64
    %hasdesk = arith.cmpi ne, %desk, %zero : i64
    cf.cond_br %hasdesk, ^desktop_kind, ^encode(%plain, %seven : !llvm.ptr, i64)
  ^desktop_kind:
    %gnome = llvm.call @oil_clip_gnome_desktop(%desk) : (i64) -> i1
    %gnome_prefix = llvm.mlir.addressof @s_uri_gnome : !llvm.ptr
    %gnome_len = llvm.mlir.constant(12 : i64) : i64
    cf.cond_br %gnome, ^encode(%gnome_prefix, %gnome_len : !llvm.ptr, i64), ^encode(%plain, %seven : !llvm.ptr, i64)
  ^encode(%prefix: !llvm.ptr, %prefix_len: i64):
    %bp = llvm.mlir.addressof @g_oil_clipboard : !llvm.ptr
    %buf = llvm.load %bp : !llvm.ptr -> i64
    %prefix_src = llvm.ptrtoint %prefix : !llvm.ptr to i64
    %copied = llvm.call @copy_bytes(%buf, %prefix_src, %prefix_len) : (i64,i64,i64) -> i64
    %len = llvm.call @uri_encode(%full, %buf, %prefix_len) : (i64,i64,i64) -> i64
    cf.cond_br %osc, ^osc52copy, ^run
  ^osc52copy:
    %added = llvm.call @append_osc52(%buf, %len) : (i64,i64) -> i64
    %failed = arith.cmpi slt, %added, %zero : i64
    cf.cond_br %failed, ^unavail, ^flush
  ^flush:
    %flushed = llvm.call @flush_output() : () -> i64
    %sent = arith.cmpi eq, %flushed, %zero : i64
    cf.cond_br %sent, ^done, ^unavail
  ^run:
    %op = llvm.mlir.addressof @g_clip_out : !llvm.ptr
    %out = llvm.load %op : !llvm.ptr -> i64
    %oc = llvm.mlir.addressof @g_clip_out_cap : !llvm.ptr
    %cap = llvm.load %oc : !llvm.ptr -> i64
    %lp = llvm.mlir.addressof @g_clip_out_len : !llvm.ptr
    %merge_stderr = llvm.mlir.constant(false) : i1
    %rc = llvm.call @proc_run_filter(%buf, %len, %out, %cap, %lp, %merge_stderr) : (i64,i64,i64,i64,!llvm.ptr,i1) -> i64
    %ok = arith.cmpi eq, %rc, %zero : i64
    cf.cond_br %ok, ^done, ^unavail
  ^done:
    %mp = llvm.mlir.addressof @m_oil_clipboard_copied : !llvm.ptr
    %message_len = llvm.mlir.constant(37 : i64) : i64
    %status = llvm.call @set_status_global(%mp, %message_len) : (!llvm.ptr,i64) -> i64
    llvm.return %zero : i64
  ^unavail:
    %err = llvm.call @oil_clip_unavailable() : () -> i64
    llvm.return %err : i64
  }

  llvm.func internal @oil_clip_unavailable() -> i64 {
    %message = llvm.mlir.addressof @m_oil_clipboard_unavailable : !llvm.ptr
    %length = llvm.mlir.constant(48 : i64) : i64
    %status = llvm.call @set_status_global(%message, %length) : (!llvm.ptr,i64) -> i64
    llvm.return %status : i64
  }

  llvm.func internal @oil_clip_line_length(%buf: i64, %start: i64, %end: i64, %len: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %cr = llvm.mlir.constant(13 : i64) : i64
    %raw = arith.subi %end, %start : i64
    %nonempty = arith.cmpi ne, %start, %end : i64
    %has_lf = arith.cmpi ult, %end, %len : i64
    %can_trim = arith.andi %nonempty, %has_lf : i1
    cf.cond_br %can_trim, ^trim, ^out(%raw : i64)
  ^trim:
    %last = arith.subi %end, %one : i64
    %byte = llvm.call @load_byte(%buf, %last) : (i64,i64) -> i64
    %trailing_cr = arith.cmpi eq, %byte, %cr : i64
    %trimmed = arith.select %trailing_cr, %last, %end : i64
    %length = arith.subi %trimmed, %start : i64
    cf.br ^out(%length : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Return the absolute path's byte offset, 0 for plain paths, or -1 for
  // malformed/nonlocal file URIs. Check the authority before percent decoding.
  llvm.func internal @oil_clip_file_uri_path(%line: i64, %len: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %five = llvm.mlir.constant(5 : i64) : i64
    %six = llvm.mlir.constant(6 : i64) : i64
    %seven = llvm.mlir.constant(7 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %fits = arith.cmpi uge, %len, %five : i64
    cf.cond_br %fits, ^scheme, ^out(%zero : i64)
  ^scheme:
    %sp = llvm.mlir.addressof @s_file_uri : !llvm.ptr
    %scheme_text = llvm.ptrtoint %sp : !llvm.ptr to i64
    %file = llvm.call @search_folded_equal(%line, %scheme_text, %five) : (i64,i64,i64) -> i1
    cf.cond_br %file, ^check_path, ^out(%zero : i64)
  ^check_path:
    %has_path = arith.cmpi ugt, %len, %five : i64
    cf.cond_br %has_path, ^first_slash, ^bad
  ^first_slash:
    %first = llvm.call @load_byte(%line, %five) : (i64,i64) -> i64
    %absolute = arith.cmpi eq, %first, %slash : i64
    cf.cond_br %absolute, ^check_authority, ^bad
  ^check_authority:
    %has_second = arith.cmpi ugt, %len, %six : i64
    cf.cond_br %has_second, ^second_slash, ^out(%five : i64)
  ^second_slash:
    %second = llvm.call @load_byte(%line, %six) : (i64,i64) -> i64
    %authority = arith.cmpi eq, %second, %slash : i64
    cf.cond_br %authority, ^check_host, ^out(%five : i64)
  ^check_host:
    %has_host_or_path = arith.cmpi ugt, %len, %seven : i64
    cf.cond_br %has_host_or_path, ^host, ^bad
  ^host:
    %after = llvm.call @load_byte(%line, %seven) : (i64,i64) -> i64
    %empty_host = arith.cmpi eq, %after, %slash : i64
    cf.cond_br %empty_host, ^out(%seven : i64), ^check_localhost
  ^check_localhost:
    %host_end = llvm.mlir.constant(16 : i64) : i64
    %fits_localhost = arith.cmpi ugt, %len, %host_end : i64
    cf.cond_br %fits_localhost, ^localhost, ^bad
  ^localhost:
    %separator = llvm.call @load_byte(%line, %host_end) : (i64,i64) -> i64
    %host_sep = arith.cmpi eq, %separator, %slash : i64
    %hp = llvm.mlir.addressof @s_localhost : !llvm.ptr
    %hostname = llvm.ptrtoint %hp : !llvm.ptr to i64
    %authority_start = arith.addi %line, %seven : i64
    %nine = llvm.mlir.constant(9 : i64) : i64
    %host_local = llvm.call @search_folded_equal(%authority_start, %hostname, %nine) : (i64,i64,i64) -> i1
    %local = arith.andi %host_sep, %host_local : i1
    cf.cond_br %local, ^out(%host_end : i64), ^bad
  ^bad:
    %invalid = llvm.mlir.constant(-1 : i64) : i64
    cf.br ^out(%invalid : i64)
  ^out(%offset: i64):
    llvm.return %offset : i64
  }

  // Normalize one length-delimited clipboard row to a local C-string path.
  llvm.func internal @oil_clip_payload_path(%line: i64, %len: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %limit = llvm.mlir.constant(4096 : i64) : i64
    %offset = llvm.call @oil_clip_file_uri_path(%line, %len) : (i64,i64) -> i64
    %invalid = arith.cmpi slt, %offset, %zero : i64
    cf.cond_br %invalid, ^out(%zero : i64), ^classify
  ^classify:
    %bp = llvm.mlir.addressof @g_uri_path : !llvm.ptr
    %uri = arith.cmpi ne, %offset, %zero : i64
    cf.cond_br %uri, ^encoded, ^raw
  ^raw:
    %raw_fits = arith.cmpi ult, %len, %limit : i64
    cf.cond_br %raw_fits, ^raw_check, ^out(%zero : i64)
  ^raw_check:
    %nul = llvm.call @scan_byte_to(%line, %zero, %len, %zero) : (i64,i64,i64,i64) -> i64
    %complete = arith.cmpi eq, %nul, %len : i64
    cf.cond_br %complete, ^raw_copy, ^out(%zero : i64)
  ^raw_copy:
    %raw_dst = llvm.load %bp : !llvm.ptr -> i64
    %copied = llvm.call @copy_bytes(%raw_dst, %line, %len) : (i64,i64,i64) -> i64
    %terminated = llvm.call @store_byte(%raw_dst, %len, %zero) : (i64,i64,i64) -> i64
    cf.br ^out(%raw_dst : i64)
  ^encoded:
    %src = arith.addi %line, %offset : i64
    %bytes = arith.subi %len, %offset : i64
    // A valid path can take up to three URI bytes per decoded byte.
    %max_encoded = llvm.mlir.constant(12285 : i64) : i64
    %possible = arith.cmpi ule, %bytes, %max_encoded : i64
    cf.cond_br %possible, ^check_delimiters, ^out(%zero : i64)
  ^check_delimiters:
    %hash = llvm.mlir.constant(35 : i64) : i64
    %question = llvm.mlir.constant(63 : i64) : i64
    %fragment = llvm.call @scan_byte_to(%src, %zero, %bytes, %hash) : (i64,i64,i64,i64) -> i64
    %query = llvm.call @scan_byte_to(%src, %zero, %fragment, %question) : (i64,i64,i64,i64) -> i64
    %entire_path = arith.cmpi eq, %query, %bytes : i64
    cf.cond_br %entire_path, ^scratch, ^out(%zero : i64)
  ^scratch:
    %bc = llvm.mlir.addressof @g_uri_path_cap : !llvm.ptr
    %need = arith.addi %bytes, %one : i64
    %reserved = llvm.call @ensure_mapping(%bp, %bc, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %failed = arith.cmpi slt, %reserved, %zero : i64
    cf.cond_br %failed, ^out(%zero : i64), ^decode
  ^decode:
    %uri_dst = llvm.load %bp : !llvm.ptr -> i64
    %decoded = llvm.call @uri_decode(%src, %bytes, %uri_dst) : (i64,i64,i64) -> i64
    %decoded_fits = arith.cmpi ult, %decoded, %limit : i64
    %path = arith.select %decoded_fits, %uri_dst, %zero : i64
    cf.br ^out(%path : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func @oil_clipboard_paste() -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %cwd = llvm.call @oil_clip_local_cwd() : () -> i64
    %local = arith.cmpi ne, %cwd, %zero : i64
    cf.cond_br %local, ^transport, ^unavail
  ^transport:
    %osc52_cap = llvm.mlir.constant(128 : i64) : i64
    %has52 = llvm.call @term_cap(%osc52_cap) : (i64) -> i64
    %enabled = arith.cmpi ne, %has52, %zero : i64
    cf.cond_br %enabled, ^osc52query, ^helper
  ^osc52query:
    %qp = llvm.mlir.addressof @query_osc52 : !llvm.ptr
    %query_len = llvm.mlir.constant(10 : i64) : i64
    %qa = llvm.call @append_global(%qp, %query_len) : (!llvm.ptr,i64) -> i64
    %qf = llvm.call @flush_output() : () -> i64
    %reply_data = llvm.call @term_collect_osc52_reply() : () -> !llvm.struct<(i64,i64)>
    %reply_len = llvm.extractvalue %reply_data[1] : !llvm.struct<(i64,i64)>
    %hasreply = arith.cmpi sgt, %reply_len, %zero : i64
    cf.cond_br %hasreply, ^osc52data, ^helper
  ^osc52data:
    %reply = llvm.extractvalue %reply_data[0] : !llvm.struct<(i64,i64)>
    cf.br ^parse(%reply, %reply_len : i64, i64)
  ^helper:
    %prep = llvm.call @oil_clip_prepare(%one) : (i64) -> i64
    %ready = arith.cmpi ne, %prep, %zero : i64
    cf.cond_br %ready, ^run, ^unavail
  ^run:
    %rbp = llvm.mlir.addressof @g_oil_clipboard : !llvm.ptr
    %rbuf = llvm.load %rbp : !llvm.ptr -> i64
    %bc = llvm.mlir.addressof @g_oil_clipboard_cap : !llvm.ptr
    %cap = llvm.load %bc : !llvm.ptr -> i64
    %rlp = llvm.mlir.addressof @g_clip_out_len : !llvm.ptr
    %merge_stderr = llvm.mlir.constant(false) : i1
    %rc = llvm.call @proc_run_filter(%zero, %zero, %rbuf, %cap, %rlp, %merge_stderr) : (i64,i64,i64,i64,!llvm.ptr,i1) -> i64
    %size = llvm.load %rlp : !llvm.ptr -> i64
    %ok = arith.cmpi eq, %rc, %zero : i64
    cf.cond_br %ok, ^parse(%rbuf, %size : i64, i64), ^unavail
  ^parse(%buf: i64, %len: i64):
    %countp = llvm.mlir.addressof @g_ext_count : !llvm.ptr
    %prior_count = llvm.load %countp : !llvm.ptr -> i64
    %first_end = llvm.call @line_end_at(%buf, %len, %zero) : (i64,i64,i64) -> i64
    %has_delimiter = arith.cmpi ult, %first_end, %len : i64
    cf.cond_br %has_delimiter, ^header, ^paths(%zero, %zero : i64, i64)
  ^header:
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %header_len = llvm.call @oil_clip_line_length(%buf, %zero, %first_end, %len) : (i64,i64,i64,i64) -> i64
    %after_header = arith.addi %first_end, %one : i64
    %cut_len = arith.cmpi eq, %header_len, %three : i64
    cf.cond_br %cut_len, ^check_cut, ^check_copy_len
  ^check_cut:
    %cutp = llvm.mlir.addressof @s_uri_cutline : !llvm.ptr
    %cuti = llvm.ptrtoint %cutp : !llvm.ptr to i64
    %cut_match = llvm.call @str_eq_n(%buf, %cuti, %three) : (i64,i64,i64) -> i64
    %is_cut = arith.cmpi ne, %cut_match, %zero : i64
    cf.cond_br %is_cut, ^paths(%after_header, %one : i64, i64), ^paths(%zero, %zero : i64, i64)
  ^check_copy_len:
    %copy_len = arith.cmpi eq, %header_len, %four : i64
    cf.cond_br %copy_len, ^check_copy, ^paths(%zero, %zero : i64, i64)
  ^check_copy:
    %copyp = llvm.mlir.addressof @s_uri_copyline : !llvm.ptr
    %copyi = llvm.ptrtoint %copyp : !llvm.ptr to i64
    %copy_match = llvm.call @str_eq_n(%buf, %copyi, %four) : (i64,i64,i64) -> i64
    %is_copy = arith.cmpi ne, %copy_match, %zero : i64
    %start = arith.select %is_copy, %after_header, %zero : i64
    cf.br ^paths(%start, %zero : i64, i64)
  ^paths(%start_pos: i64, %cut: i64):
    cf.br ^lines(%start_pos : i64)
  ^lines(%pos: i64):
    %done = arith.cmpi uge, %pos, %len : i64
    cf.cond_br %done, ^finish, ^line
  ^line:
    %end = llvm.call @line_end_at(%buf, %len, %pos) : (i64,i64,i64) -> i64
    %line_len = llvm.call @oil_clip_line_length(%buf, %pos, %end, %len) : (i64,i64,i64,i64) -> i64
    %line_src = arith.addi %buf, %pos : i64
    %first = llvm.call @load_byte(%line_src, %zero) : (i64,i64) -> i64
    %hash = llvm.mlir.constant(35 : i64) : i64
    %empty = arith.cmpi eq, %line_len, %zero : i64
    %comment = arith.cmpi eq, %first, %hash : i64
    %skip = arith.ori %empty, %comment : i1
    cf.cond_br %skip, ^next, ^path
  ^path:
    %source = llvm.call @oil_clip_payload_path(%line_src, %line_len) : (i64,i64) -> i64
    %valid = arith.cmpi ne, %source, %zero : i64
    cf.cond_br %valid, ^stage, ^rollback
  ^stage:
    %added = llvm.call @oil_ext_add(%source, %cut) : (i64,i64) -> i64
    %add_failed = arith.cmpi slt, %added, %zero : i64
    cf.cond_br %add_failed, ^rollback, ^next
  ^next:
    %next_pos = arith.addi %end, %one : i64
    cf.br ^lines(%next_pos : i64)
  ^finish:
    %count = llvm.load %countp : !llvm.ptr -> i64
    %has_rows = arith.cmpi ugt, %count, %prior_count : i64
    cf.cond_br %has_rows, ^append_start, ^unavail
  ^append_start:
    %appended = llvm.call @oil_append_ext_rows(%prior_count, %count) : (i64,i64) -> i64
    %append_failed = arith.cmpi slt, %appended, %zero : i64
    cf.cond_br %append_failed, ^rollback, ^staged
  ^staged:
    %message = llvm.mlir.addressof @m_oil_copy_staged : !llvm.ptr
    %message_len = llvm.mlir.constant(40 : i64) : i64
    %status = llvm.call @set_status_global(%message, %message_len) : (!llvm.ptr,i64) -> i64
    llvm.return %zero : i64
  ^rollback:
    llvm.store %prior_count, %countp : i64, !llvm.ptr
    cf.br ^unavail
  ^unavail:
    %err = llvm.call @oil_clip_unavailable() : () -> i64
    llvm.return %err : i64
  }

