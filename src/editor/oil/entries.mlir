// ---------------------------------------------------------------------------
// Oil: entry storage, directory scanning and listing construction
// ---------------------------------------------------------------------------
  llvm.func @oil_field(%id: i64, %off: i64) -> i64 {
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %op = llvm.mlir.addressof @g_oil_orig : !llvm.ptr
    %base = llvm.load %op : !llvm.ptr -> i64
    %i128 = arith.muli %id, %c128 : i64
    %a0 = arith.addi %base, %i128 : i64
    %a1 = arith.addi %a0, %off : i64
    %v = llvm.call @ld64(%a1) : (i64) -> i64
    llvm.return %v : i64
  }


  llvm.func @oil_name(%id: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %off = llvm.call @oil_field(%id, %c0) : (i64,i64) -> i64
    %np = llvm.mlir.addressof @g_oil_names : !llvm.ptr
    %base = llvm.load %np : !llvm.ptr -> i64
    %p = arith.addi %base, %off : i64
    llvm.return %p : i64
  }

  llvm.func @oil_ensure_entries(%count: i64) -> i64 {
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %need0 = arith.addi %count, %c1 : i64
    %need = arith.muli %need0, %c128 : i64
    %op = llvm.mlir.addressof @g_oil_orig : !llvm.ptr
    %oc = llvm.mlir.addressof @g_oil_orig_cap : !llvm.ptr
    %r = llvm.call @ensure_mapping(%op, %oc, %need) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    llvm.return %r : i64
  }

  llvm.func @oil_append_name(%src: i64, %len: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %lp = llvm.mlir.addressof @g_oil_names_len : !llvm.ptr
    %old = llvm.load %lp : !llvm.ptr -> i64
    %need = arith.addi %old, %len : i64
    %need2 = arith.addi %need, %c1 : i64
    %np = llvm.mlir.addressof @g_oil_names : !llvm.ptr
    %nc = llvm.mlir.addressof @g_oil_names_cap : !llvm.ptr
    %r = llvm.call @ensure_mapping(%np, %nc, %need2) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %bad = arith.cmpi slt, %r, %c0 : i64
    cf.cond_br %bad, ^fail, ^append
  ^fail:
    llvm.return %r : i64
  ^append:
    %base = llvm.load %np : !llvm.ptr -> i64
    %dst = arith.addi %base, %old : i64
    %cp = llvm.call @memcpy(%dst, %src, %len) : (i64,i64,i64) -> i64
    %nulladdr = arith.addi %dst, %len : i64
    %z = llvm.call @store_byte(%nulladdr, %c0, %c0) : (i64,i64,i64) -> i64
    llvm.store %need2, %lp : i64, !llvm.ptr
    llvm.return %old : i64
  }

  llvm.func @oil_add_entry(%name: i64, %namelen: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %length_off = llvm.mlir.constant(120 : i64) : i64
    %c128 = llvm.mlir.constant(128 : i64) : i64
    %cp = llvm.mlir.addressof @g_oil_count : !llvm.ptr
    %count = llvm.load %cp : !llvm.ptr -> i64
    %er = llvm.call @oil_ensure_entries(%count) : (i64) -> i64
    %entries_bad = arith.cmpi slt, %er, %c0 : i64
    cf.cond_br %entries_bad, ^fail(%er : i64), ^append_name
  ^append_name:
    %nameoff = llvm.call @oil_append_name(%name, %namelen) : (i64,i64) -> i64
    %name_bad = arith.cmpi slt, %nameoff, %c0 : i64
    cf.cond_br %name_bad, ^fail(%nameoff : i64), ^publish
  ^publish:
    %op = llvm.mlir.addressof @g_oil_orig : !llvm.ptr
    %base = llvm.load %op : !llvm.ptr -> i64
    %i128 = arith.muli %count, %c128 : i64
    %rec = arith.addi %base, %i128 : i64
    %tp = llvm.mlir.addressof @g_oil_tmp : !llvm.ptr
    %tmp = llvm.load %tp : !llvm.ptr -> i64
    %mv = llvm.call @memcpy(%rec, %tmp, %c128) : (i64,i64,i64) -> i64
    %v = llvm.call @st64(%rec, %nameoff) : (i64,i64) -> i64
    %length_at = arith.addi %rec, %length_off : i64
    %stored_len = llvm.call @st64(%length_at, %namelen) : (i64,i64) -> i64
    %count2 = arith.addi %count, %c1 : i64
    llvm.store %count2, %cp : i64, !llvm.ptr
    llvm.return %count : i64
  ^fail(%err: i64):
    llvm.return %err : i64
  }

  // Only the backing stores are exchanged. Each caller preserves the live
  // counts until either publishing its new listing or returning to the old one.
  llvm.func internal @oil_swap_entry_storage() {
    %records = llvm.mlir.addressof @g_oil_orig : !llvm.ptr
    %records_cap = llvm.mlir.addressof @g_oil_orig_cap : !llvm.ptr
    %names = llvm.mlir.addressof @g_oil_names : !llvm.ptr
    %names_cap = llvm.mlir.addressof @g_oil_names_cap : !llvm.ptr
    %staged_records = llvm.mlir.addressof @g_oil_staged_records : !llvm.ptr
    %staged_records_cap = llvm.mlir.addressof @g_oil_staged_records_cap : !llvm.ptr
    %staged_names = llvm.mlir.addressof @g_oil_staged_names : !llvm.ptr
    %staged_names_cap = llvm.mlir.addressof @g_oil_staged_names_cap : !llvm.ptr
    %a = llvm.call @history_swap_word(%records, %staged_records) : (!llvm.ptr,!llvm.ptr) -> i64
    %b = llvm.call @history_swap_word(%records_cap, %staged_records_cap) : (!llvm.ptr,!llvm.ptr) -> i64
    %c = llvm.call @history_swap_word(%names, %staged_names) : (!llvm.ptr,!llvm.ptr) -> i64
    %d = llvm.call @history_swap_word(%names_cap, %staged_names_cap) : (!llvm.ptr,!llvm.ptr) -> i64
    llvm.return
  }

  llvm.mlir.global internal @g_oil_staged_records(0 : i64) : i64
  llvm.mlir.global internal @g_oil_staged_records_cap(0 : i64) : i64
  llvm.mlir.global internal @g_oil_staged_names(0 : i64) : i64
  llvm.mlir.global internal @g_oil_staged_names_cap(0 : i64) : i64

  llvm.func internal @oil_dirent_is_dir(%fd: i64, %record: i64, %name: i64) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %statx_type = llvm.mlir.constant(1 : i64) : i64
    %type_at = llvm.mlir.constant(18 : i64) : i64
    %dt_dir = llvm.mlir.constant(4 : i64) : i64
    %dt_link = llvm.mlir.constant(10 : i64) : i64
    %type = llvm.call @load_byte(%record, %type_at) : (i64,i64) -> i64
    %dir = arith.cmpi eq, %type, %dt_dir : i64
    %unknown = arith.cmpi eq, %type, %zero : i64
    %link = arith.cmpi eq, %type, %dt_link : i64
    %need_stat = arith.ori %unknown, %link : i1
    cf.cond_br %need_stat, ^stat, ^out(%dir : i1)
  ^stat:
    // Resolve links and unknown types without rebuilding an absolute path.
    %no = arith.constant false
    %sp = llvm.mlir.addressof @g_oil_statx : !llvm.ptr
    %st = llvm.load %sp : !llvm.ptr -> i64
    %rc = llvm.call @sys_statx(%fd, %name, %zero, %statx_type, %st) : (i64,i64,i64,i64,i64) -> i64
    %ok = arith.cmpi eq, %rc, %zero : i64
    cf.cond_br %ok, ^mode, ^out(%no : i1)
  ^mode:
    %mode_at = llvm.mlir.constant(28 : i64) : i64
    %type_mask = llvm.mlir.constant(61440 : i64) : i64
    %dir_type = llvm.mlir.constant(16384 : i64) : i64
    %mp = arith.addi %st, %mode_at : i64
    %mode = llvm.call @ld16(%mp) : (i64) -> i64
    %kind = arith.andi %mode, %type_mask : i64
    %is_dir = arith.cmpi eq, %kind, %dir_type : i64
    cf.br ^out(%is_dir : i1)
  ^out(%result: i1):
    llvm.return %result : i1
  }

  llvm.func @oil_scan_local(%path: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %c2 = llvm.mlir.constant(2 : i64) : i64
    %c8 = llvm.mlir.constant(8 : i64) : i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %c19 = llvm.mlir.constant(19 : i64) : i64
    %c24 = llvm.mlir.constant(24 : i64) : i64
    %c28 = llvm.mlir.constant(28 : i64) : i64
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c46 = llvm.mlir.constant(46 : i64) : i64
    %c40 = llvm.mlir.constant(40 : i64) : i64
    %c48 = llvm.mlir.constant(48 : i64) : i64
    %c56 = llvm.mlir.constant(56 : i64) : i64
    %c64 = llvm.mlir.constant(64 : i64) : i64
    %c72 = llvm.mlir.constant(72 : i64) : i64
    %c80 = llvm.mlir.constant(80 : i64) : i64
    %c88 = llvm.mlir.constant(88 : i64) : i64
    %c96 = llvm.mlir.constant(96 : i64) : i64
    %c104 = llvm.mlir.constant(104 : i64) : i64
    %c112 = llvm.mlir.constant(112 : i64) : i64
    %c120 = llvm.mlir.constant(120 : i64) : i64
    %c16384 = llvm.mlir.constant(16384 : i64) : i64
    %cdir = llvm.mlir.constant(65536 : i64) : i64
    %cclo = llvm.mlir.constant(524288 : i64) : i64
    %cflags = arith.ori %cdir, %cclo : i64
    %enoent = llvm.mlir.constant(-2 : i64) : i64
    %eintr = llvm.mlir.constant(-4 : i64) : i64
    %cm100 = llvm.mlir.constant(-100 : i64) : i64
    %ctype = llvm.mlir.constant(61440 : i64) : i64
    %cdirtype = llvm.mlir.constant(16384 : i64) : i64
    %clinktype = llvm.mlir.constant(40960 : i64) : i64
    %cmask = llvm.mlir.constant(4095 : i64) : i64
    %cnofollow = llvm.mlir.constant(256 : i64) : i64

    %cp = llvm.mlir.addressof @g_oil_count : !llvm.ptr
    %nlp = llvm.mlir.addressof @g_oil_names_len : !llvm.ptr
    llvm.store %c0, %cp : i64, !llvm.ptr
    llvm.store %c0, %nlp : i64, !llvm.ptr

    %fd = llvm.call @sys_openat(%cm100, %path, %cflags, %c0) : (i64,i64,i64,i64) -> i64
    %openbad = arith.cmpi slt, %fd, %c0 : i64
    cf.cond_br %openbad, ^openfail, ^prepare

  ^openfail:
    llvm.return %fd : i64

  ^prepare:
    %dp = llvm.mlir.addressof @g_oil_dirbuf : !llvm.ptr
    %dbuf = llvm.load %dp : !llvm.ptr -> i64
    %hp = llvm.mlir.addressof @g_oil_show_hidden : !llvm.ptr
    %show = llvm.load %hp : !llvm.ptr -> i64
    %showing = arith.cmpi ne, %show, %c0 : i64
    %lp = llvm.mlir.addressof @g_oil_lstat : !llvm.ptr
    %lsb = llvm.load %lp : !llvm.ptr -> i64
    %tp = llvm.mlir.addressof @g_oil_tmp : !llvm.ptr
    %tmp = llvm.load %tp : !llvm.ptr -> i64
    cf.br ^read
  ^read:
    %rr = llvm.call @sys_getdents64(%fd, %dbuf, %c16384) : (i64,i64,i64) -> i64
    %interrupted = arith.cmpi eq, %rr, %eintr : i64
    cf.cond_br %interrupted, ^read, ^read_status
  ^read_status:
    %done = arith.cmpi sle, %rr, %c0 : i64
    cf.cond_br %done, ^read_done, ^batch(%c0 : i64)
  ^read_done:
    %cnt = llvm.load %cp : !llvm.ptr -> i64
    %read_bad = arith.cmpi slt, %rr, %c0 : i64
    %read_result = arith.select %read_bad, %rr, %cnt : i64
    cf.br ^close(%read_result : i64)

  ^batch(%b: i64):
    %past = arith.cmpi uge, %b, %rr : i64
    cf.cond_br %past, ^read, ^dirent

  ^dirent:
    %ro = arith.addi %dbuf, %b : i64
    %rlen0 = arith.addi %ro, %c16 : i64
    %rlen = llvm.call @ld16(%rlen0) : (i64) -> i64
    %nameoff = arith.addi %ro, %c19 : i64
    %first = llvm.call @load_byte(%nameoff, %c0) : (i64,i64) -> i64
    %dotted = arith.cmpi eq, %first, %c46 : i64
    cf.cond_br %dotted, ^hidden, ^stat
  ^hidden:
    cf.cond_br %showing, ^dotcheck, ^next(%b, %rlen : i64,i64)
  ^dotcheck:
    %second = llvm.call @load_byte(%nameoff, %c1) : (i64,i64) -> i64
    %self = arith.cmpi eq, %second, %c0 : i64
    cf.cond_br %self, ^next(%b, %rlen : i64,i64), ^dotdotcheck
  ^dotdotcheck:
    %second_dot = arith.cmpi eq, %second, %c46 : i64
    cf.cond_br %second_dot, ^parent_check, ^stat
  ^parent_check:
    %third = llvm.call @load_byte(%nameoff, %c2) : (i64,i64) -> i64
    %parent = arith.cmpi eq, %third, %c0 : i64
    cf.cond_br %parent, ^next(%b, %rlen : i64,i64), ^stat

  ^stat:
    // Use metadata for the entry itself, as SSH listings do for symlinks.
    %lr = llvm.call @sys_statx(%fd, %nameoff, %cnofollow, %cmask, %lsb) : (i64,i64,i64,i64,i64) -> i64
    %retry = arith.cmpi eq, %lr, %eintr : i64
    cf.cond_br %retry, ^stat, ^stat_result
  ^stat_result:
    %lbad = arith.cmpi slt, %lr, %c0 : i64
    cf.cond_br %lbad, ^stat_failure, ^fill
  ^stat_failure:
    // A concurrent unlink is harmless; permission and I/O errors must
    // abort the scan rather than publish a partial listing as a success.
    %gone = arith.cmpi eq, %lr, %enoent : i64
    cf.cond_br %gone, ^next(%b, %rlen : i64,i64), ^close(%lr : i64)

  ^fill:
    %moff = arith.addi %lsb, %c28 : i64
    %mode = llvm.call @ld16(%moff) : (i64) -> i64
    %typ = arith.andi %mode, %ctype : i64
    %isdir = arith.cmpi eq, %typ, %cdirtype : i64
    %islink = arith.cmpi eq, %typ, %clinktype : i64
    %dirval = arith.select %isdir, %c1, %c0 : i64
    %kind = arith.select %islink, %c2, %dirval : i64
    %soff = arith.addi %lsb, %c40 : i64
    %mts = arith.addi %lsb, %c112 : i64
    %size = llvm.call @ld64(%soff) : (i64) -> i64
    %mtsv = llvm.call @ld64(%mts) : (i64) -> i64
    %mtn = arith.addi %lsb, %c120 : i64
    %mtnv = llvm.call @ld32(%mtn) : (i64) -> i64
    %cts = arith.addi %lsb, %c96 : i64
    %ctsv = llvm.call @ld64(%cts) : (i64) -> i64
    %ctn = arith.addi %lsb, %c104 : i64
    %ctnv = llvm.call @ld32(%ctn) : (i64) -> i64
    %ats = arith.addi %lsb, %c64 : i64
    %atsv = llvm.call @ld64(%ats) : (i64) -> i64
    %atn = arith.addi %lsb, %c72 : i64
    %atnv = llvm.call @ld32(%atn) : (i64) -> i64
    %bts = arith.addi %lsb, %c80 : i64
    %btsv = llvm.call @ld64(%bts) : (i64) -> i64
    %btn = arith.addi %lsb, %c88 : i64
    %btnv = llvm.call @ld32(%btn) : (i64) -> i64
    %maskv = llvm.call @ld32(%lsb) : (i64) -> i64
    %o8 = arith.addi %tmp, %c8 : i64
    %s8 = llvm.call @st64(%o8, %kind) : (i64,i64) -> i64
    %o16 = arith.addi %tmp, %c16 : i64
    %s16 = llvm.call @st64(%o16, %mode) : (i64,i64) -> i64
    %o24 = arith.addi %tmp, %c24 : i64
    %s24 = llvm.call @st64(%o24, %size) : (i64,i64) -> i64
    %o32 = arith.addi %tmp, %c32 : i64
    %s32 = llvm.call @st64(%o32, %mtsv) : (i64,i64) -> i64
    %o40 = arith.addi %tmp, %c40 : i64
    %s40 = llvm.call @st64(%o40, %mtnv) : (i64,i64) -> i64
    %o48 = arith.addi %tmp, %c48 : i64
    %s48 = llvm.call @st64(%o48, %ctsv) : (i64,i64) -> i64
    %o56 = arith.addi %tmp, %c56 : i64
    %s56 = llvm.call @st64(%o56, %ctnv) : (i64,i64) -> i64
    %o64 = arith.addi %tmp, %c64 : i64
    %s64 = llvm.call @st64(%o64, %atsv) : (i64,i64) -> i64
    %o72 = arith.addi %tmp, %c72 : i64
    %s72 = llvm.call @st64(%o72, %atnv) : (i64,i64) -> i64
    %o80 = arith.addi %tmp, %c80 : i64
    %s80 = llvm.call @st64(%o80, %btsv) : (i64,i64) -> i64
    %o88 = arith.addi %tmp, %c88 : i64
    %s88 = llvm.call @st64(%o88, %btnv) : (i64,i64) -> i64
    %o96 = arith.addi %tmp, %c96 : i64
    // Keep the statx validity bits so an absent time is distinct from epoch zero.
    %s96 = llvm.call @st64(%o96, %maskv) : (i64,i64) -> i64
    %ino_addr = arith.addi %lsb, %c32 : i64
    %ino = llvm.call @ld64(%ino_addr) : (i64) -> i64
    %dev_off = llvm.mlir.constant(136 : i64) : i64
    %dev_addr = arith.addi %lsb, %dev_off : i64
    %dev = llvm.call @ld64(%dev_addr) : (i64) -> i64
    %entry_ino = arith.addi %tmp, %c104 : i64
    %entry_dev = arith.addi %tmp, %c112 : i64
    %si = llvm.call @st64(%entry_ino, %ino) : (i64,i64) -> i64
    %sd = llvm.call @st64(%entry_dev, %dev) : (i64,i64) -> i64
    %namelen = llvm.call @strlen(%nameoff) : (i64) -> i64
    %aid = llvm.call @oil_add_entry(%nameoff, %namelen) : (i64,i64) -> i64
    %add_bad = arith.cmpi slt, %aid, %c0 : i64
    cf.cond_br %add_bad, ^close(%aid : i64), ^next(%b, %rlen : i64,i64)

  ^next(%b5: i64, %rlen5: i64):
    %b6 = arith.addi %b5, %rlen5 : i64
    cf.br ^batch(%b6 : i64)

  ^close(%result: i64):
    %cl = llvm.call @sys_close(%fd) : (i64) -> i64
    llvm.return %result : i64
  }


