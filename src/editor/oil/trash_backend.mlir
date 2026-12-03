  llvm.func @getenv(!llvm.ptr) -> !llvm.ptr
  llvm.func @getuid() -> i32
  llvm.func @time(!llvm.ptr) -> i64
  llvm.func @localtime_r(!llvm.ptr, !llvm.ptr) -> !llvm.ptr
  llvm.func @strftime(!llvm.ptr, i64, !llvm.ptr, !llvm.ptr) -> i64
  llvm.func @setmntent(!llvm.ptr, !llvm.ptr) -> !llvm.ptr
  llvm.func @getmntent_r(!llvm.ptr, !llvm.ptr, !llvm.ptr, i32) -> !llvm.ptr
  llvm.func @endmntent(!llvm.ptr) -> i32
  llvm.func @fdopendir(i32) -> !llvm.ptr
  llvm.func @readdir(!llvm.ptr) -> !llvm.ptr
  llvm.func @closedir(!llvm.ptr) -> i32
  llvm.func @pathconf(!llvm.ptr, i32) -> i64

  llvm.mlir.global internal constant @ot_xdg("XDG_DATA_HOME\00") : !llvm.array<14 x i8>
  llvm.mlir.global internal constant @ot_home("HOME\00") : !llvm.array<5 x i8>
  llvm.mlir.global internal constant @ot_default(".local/share\00") : !llvm.array<13 x i8>
  llvm.mlir.global internal constant @ot_home_name("Trash\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @ot_files("files\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @ot_mounts("/proc/self/mounts\00") : !llvm.array<18 x i8>
  llvm.mlir.global internal constant @ot_read_mode("r\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @ot_shared(".Trash\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @ot_uid_fmt("%u\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @ot_private_fmt("%s-%u\00") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @ot_dot(".\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @ot_dotdot("..\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @ot_files_suffix("/files") : !llvm.array<6 x i8>
  llvm.mlir.global internal constant @ot_view_prefix("oil-trash://all/") : !llvm.array<16 x i8>

  // All path construction uses a PATH_MAX buffer paired with this check.
  llvm.func internal @ot_join(%dst: !llvm.ptr, %base: !llvm.ptr, %child: !llvm.ptr) -> i1 {
    %d = llvm.ptrtoint %dst : !llvm.ptr to i64
    %b = llvm.ptrtoint %base : !llvm.ptr to i64
    %c = llvm.ptrtoint %child : !llvm.ptr to i64
    %bl = llvm.call @strlen(%b) : (i64) -> i64
    %cl = llvm.call @strlen(%c) : (i64) -> i64
    %sum = arith.addi %bl, %cl : i64
    %cap = llvm.mlir.constant(4095 : i64) : i64
    %ok = arith.cmpi ult, %sum, %cap : i64
    cf.cond_br %ok, ^join, ^done
  ^join:
    %j = llvm.call @path_join(%d, %b, %c) : (i64,i64,i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %ok : i1
  }

  llvm.func internal @ot_absolute(%p: !llvm.ptr) -> i1 {
    %null = llvm.mlir.zero : !llvm.ptr
    %absent = llvm.icmp "eq" %p, %null : !llvm.ptr
    cf.cond_br %absent, ^no, ^check
  ^check:
    %b = llvm.load %p : !llvm.ptr -> i8
    %slash = llvm.mlir.constant(47 : i8) : i8
    %abs = arith.cmpi eq, %b, %slash : i8
    llvm.return %abs : i1
  ^no:
    %false = llvm.mlir.constant(false) : i1
    llvm.return %false : i1
  }

  llvm.func internal @ot_data_home(%out: !llvm.ptr) -> i1 {
    %xn = llvm.mlir.addressof @ot_xdg : !llvm.ptr
    %xp = llvm.call @getenv(%xn) : (!llvm.ptr) -> !llvm.ptr
    %xa = llvm.call @ot_absolute(%xp) : (!llvm.ptr) -> i1
    cf.cond_br %xa, ^xdg, ^home
  ^xdg:
    %xi = llvm.ptrtoint %xp : !llvm.ptr to i64
    %oi = llvm.ptrtoint %out : !llvm.ptr to i64
    %n = llvm.call @oil_fs_trim_len(%xi) : (i64) -> i64
    %cap = llvm.mlir.constant(4096 : i64) : i64
    %ok = arith.cmpi ult, %n, %cap : i64
    cf.cond_br %ok, ^copy, ^out(%ok : i1)
  ^copy:
    %cp = llvm.call @copy_bytes(%oi, %xi, %n) : (i64,i64,i64) -> i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    %z = llvm.call @store_byte(%oi, %n, %zero) : (i64,i64,i64) -> i64
    cf.br ^out(%ok : i1)
  ^home:
    %hn = llvm.mlir.addressof @ot_home : !llvm.ptr
    %hp = llvm.call @getenv(%hn) : (!llvm.ptr) -> !llvm.ptr
    %ha = llvm.call @ot_absolute(%hp) : (!llvm.ptr) -> i1
    cf.cond_br %ha, ^fallback, ^out(%ha : i1)
  ^fallback:
    %suffix = llvm.mlir.addressof @ot_default : !llvm.ptr
    %j = llvm.call @ot_join(%out, %hp, %suffix) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i1
    cf.br ^out(%j : i1)
  ^out(%r: i1):
    llvm.return %r : i1
  }

  llvm.func internal @ot_stat(%path: !llvm.ptr, %flags: i64, %stat: !llvm.ptr) -> i64 {
    %cwd = llvm.mlir.constant(-100 : i64) : i64
    %mask = llvm.mlir.constant(519 : i64) : i64
    %pi = llvm.ptrtoint %path : !llvm.ptr to i64
    %si = llvm.ptrtoint %stat : !llvm.ptr to i64
    %r = llvm.call @sys_statx(%cwd, %pi, %flags, %mask, %si) : (i64,i64,i64,i64,i64) -> i64
    llvm.return %r : i64
  }

  llvm.func internal @ot_mode(%s: !llvm.ptr) -> i64 {
    %p = llvm.getelementptr %s[28] : (!llvm.ptr) -> !llvm.ptr, i8
    %m = llvm.load %p : !llvm.ptr -> i16
    %v = arith.extui %m : i16 to i64
    llvm.return %v : i64
  }

  llvm.func internal @ot_is_dir(%mode: i64) -> i1 {
    %mask = llvm.mlir.constant(61440 : i64) : i64
    %dir = llvm.mlir.constant(16384 : i64) : i64
    %kind = arith.andi %mode, %mask : i64
    %ok = arith.cmpi eq, %kind, %dir : i64
    llvm.return %ok : i1
  }

  // Never follow a Trash root, files, or info symlink.
  llvm.func internal @ot_dir(%path: !llvm.ptr, %sticky: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %nofollow = llvm.mlir.constant(256 : i64) : i64
    %cap = llvm.mlir.constant(256 : i64) : i64
    %stat = llvm.alloca %cap x i8 {alignment = 8 : i64} : (i64) -> !llvm.ptr
    %r = llvm.call @ot_stat(%path, %nofollow, %stat) : (!llvm.ptr,i64,!llvm.ptr) -> i64
    %bad = arith.cmpi slt, %r, %zero : i64
    cf.cond_br %bad, ^out(%r : i64), ^check
  ^check:
    %mode = llvm.call @ot_mode(%stat) : (!llvm.ptr) -> i64
    %dir = llvm.call @ot_is_dir(%mode) : (i64) -> i1
    %notdir = llvm.mlir.constant(-20 : i64) : i64
    %denied = llvm.mlir.constant(-13 : i64) : i64
    cf.cond_br %dir, ^kind, ^out(%notdir : i64)
  ^kind:
    cf.cond_br %sticky, ^shared, ^private
  ^shared:
    %sticky_bit = llvm.mlir.constant(512 : i64) : i64
    %sm = arith.andi %mode, %sticky_bit : i64
    %yes = arith.cmpi ne, %sm, %zero : i64
    cf.br ^valid(%yes : i1)
  ^private:
    %write_bits = llvm.mlir.constant(18 : i64) : i64
    %wm = arith.andi %mode, %write_bits : i64
    %not_writable = arith.cmpi eq, %wm, %zero : i64
    %up = llvm.getelementptr %stat[20] : (!llvm.ptr) -> !llvm.ptr, i8
    %owner = llvm.load %up : !llvm.ptr -> i32
    %uid = llvm.call @getuid() : () -> i32
    %same = arith.cmpi eq, %owner, %uid : i32
    %ours = arith.andi %same, %not_writable : i1
    cf.br ^valid(%ours : i1)
  ^valid(%yes2: i1):
    %rc = arith.select %yes2, %zero, %denied : i64
    cf.br ^out(%rc : i64)
  ^out(%res: i64):
    llvm.return %res : i64
  }

  llvm.func internal @ot_private_create(%path: !llvm.ptr) -> i64 {
    %cwd = llvm.mlir.constant(-100 : i64) : i64
    %mode = llvm.mlir.constant(448 : i64) : i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    %flags = llvm.mlir.constant(512 : i64) : i64
    %wx = llvm.mlir.constant(3 : i64) : i64
    %exists = llvm.mlir.constant(-17 : i64) : i64
    %nr = llvm.mlir.constant(439 : i64) : i64
    %p = llvm.ptrtoint %path : !llvm.ptr to i64
    %r = llvm.call @sys_mkdirat(%cwd, %p, %mode) : (i64,i64,i64) -> i64
    %created = arith.cmpi eq, %r, %zero : i64
    cf.cond_br %created, ^grant, ^check_existing
  ^grant:
    %c = llvm.call @oil_fs_chmod_nofollow(%cwd, %p, %mode) : (i64,i64,i64) -> i64
    %bad = arith.cmpi slt, %c, %zero : i64
    cf.cond_br %bad, ^out(%c : i64), ^access
  ^check_existing:
    %was_present = arith.cmpi eq, %r, %exists : i64
    cf.cond_br %was_present, ^check, ^out(%r : i64)
  ^check:
    %no = llvm.mlir.constant(false) : i1
    %v = llvm.call @ot_dir(%path, %no) : (!llvm.ptr,i1) -> i64
    %valid = arith.cmpi eq, %v, %zero : i64
    cf.cond_br %valid, ^access, ^out(%v : i64)
  ^access:
    %a = vl.syscall %nr(%cwd, %p, %wx, %flags) : i64
    cf.br ^out(%a : i64)
  ^out(%res: i64):
    llvm.return %res : i64
  }

  // Return whether a resolved candidate is equal to or underneath this prefix.
  llvm.func internal @ot_beneath(%prefix: !llvm.ptr, %candidate: !llvm.ptr, %n: i64) -> i1 {
    %z = llvm.mlir.constant(0 : i32) : i32
    %one = llvm.mlir.constant(1 : i64) : i64
    %r = llvm.call @strncmp(%prefix, %candidate, %n) : (!llvm.ptr,!llvm.ptr,i64) -> i32
    %matched = arith.cmpi eq, %r, %z : i32
    cf.cond_br %matched, ^boundary, ^out(%matched : i1)
  ^boundary:
    %root = arith.cmpi eq, %n, %one : i64
    %p = llvm.getelementptr %candidate[%n] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %c = llvm.load %p : !llvm.ptr -> i8
    %zero = llvm.mlir.constant(0 : i8) : i8
    %slash = llvm.mlir.constant(47 : i8) : i8
    %end = arith.cmpi eq, %c, %zero : i8
    %sep = arith.cmpi eq, %c, %slash : i8
    %b = arith.ori %end, %sep : i1
    %yes = arith.ori %root, %b : i1
    cf.br ^out(%yes : i1)
  ^out(%v: i1):
    llvm.return %v : i1
  }

  // Resolve the nearest existing ancestor while avoiding creation under a source tree.
  llvm.func internal @ot_ancestor(%path: !llvm.ptr, %buf: !llvm.ptr, %stat: !llvm.ptr) -> i64 {
    %zi = llvm.ptrtoint %path : !llvm.ptr to i64
    %bi = llvm.ptrtoint %buf : !llvm.ptr to i64
    %cp = llvm.call @copy_cstr(%zi, %bi) : (i64,i64) -> i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    %absent = llvm.mlir.constant(-2 : i64) : i64
    %slash = llvm.mlir.constant(47 : i32) : i32
    %null = llvm.mlir.zero : !llvm.ptr
    cf.br ^probe
  ^probe:
    %r = llvm.call @ot_stat(%buf, %zero, %stat) : (!llvm.ptr,i64,!llvm.ptr) -> i64
    %missing = arith.cmpi eq, %r, %absent : i64
    cf.cond_br %missing, ^parent, ^out
  ^parent:
    %sep = llvm.call @strrchr(%buf, %slash) : (!llvm.ptr,i32) -> !llvm.ptr
    %none = llvm.icmp "eq" %sep, %null : !llvm.ptr
    cf.cond_br %none, ^out, ^trim
  ^trim:
    %root = llvm.icmp "eq" %sep, %buf : !llvm.ptr
    %delta = arith.extui %root : i1 to i64
    %at = llvm.getelementptr %sep[%delta] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %b = llvm.load %at : !llvm.ptr -> i8
    %n = llvm.mlir.constant(0 : i8) : i8
    %done = arith.cmpi eq, %b, %n : i8
    cf.cond_br %done, ^out, ^cut
  ^cut:
    llvm.store %n, %at : i8, !llvm.ptr
    cf.br ^probe
  ^out:
    llvm.return %r : i64
  }

  llvm.func internal @ot_prepare(%root: !llvm.ptr, %guard: !llvm.ptr, %files: !llvm.ptr, %info: !llvm.ptr) -> i64 {
    %null = llvm.mlir.zero : !llvm.ptr
    %check = llvm.icmp "ne" %guard, %null : !llvm.ptr
    %zero = llvm.mlir.constant(0 : i64) : i64
    %long = llvm.mlir.constant(-36 : i64) : i64
    %invalid = llvm.mlir.constant(-22 : i64) : i64
    cf.cond_br %check, ^ancestor, ^prepare
  ^ancestor:
    %cap = llvm.mlir.constant(4096 : i64) : i64
    %small = llvm.mlir.constant(256 : i64) : i64
    %buf = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %stat = llvm.alloca %small x i8 {alignment = 8 : i64} : (i64) -> !llvm.ptr
    %r = llvm.call @ot_ancestor(%root, %buf, %stat) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %bad = arith.cmpi slt, %r, %zero : i64
    cf.cond_br %bad, ^out(%r : i64), ^resolve
  ^resolve:
    %resolved = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %p = llvm.call @realpath(%buf, %resolved) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %failed = llvm.icmp "eq" %p, %null : !llvm.ptr
    cf.cond_br %failed, ^error, ^contained
  ^error:
    %err = llvm.call @oil_fs_errno() : () -> i64
    cf.br ^out(%err : i64)
  ^contained:
    %gi = llvm.ptrtoint %guard : !llvm.ptr to i64
    %gl = llvm.call @strlen(%gi) : (i64) -> i64
    %inside = llvm.call @ot_beneath(%guard, %resolved, %gl) : (!llvm.ptr,!llvm.ptr,i64) -> i1
    cf.cond_br %inside, ^out(%invalid : i64), ^prepare
  ^prepare:
    %pf = llvm.mlir.addressof @ot_files : !llvm.ptr
    %pi = llvm.mlir.addressof @s_info_name : !llvm.ptr
    %f = llvm.call @ot_join(%files, %root, %pf) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i1
    %i = llvm.call @ot_join(%info, %root, %pi) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i1
    %fits = arith.andi %f, %i : i1
    cf.cond_br %fits, ^create_root, ^out(%long : i64)
  ^create_root:
    %rr = llvm.call @ot_private_create(%root) : (!llvm.ptr) -> i64
    %ok = arith.cmpi eq, %rr, %zero : i64
    cf.cond_br %ok, ^create_files, ^out(%rr : i64)
  ^create_files:
    %fr = llvm.call @ot_private_create(%files) : (!llvm.ptr) -> i64
    %ok2 = arith.cmpi eq, %fr, %zero : i64
    cf.cond_br %ok2, ^create_info, ^out(%fr : i64)
  ^create_info:
    %ir = llvm.call @ot_private_create(%info) : (!llvm.ptr) -> i64
    cf.br ^out(%ir : i64)
  ^out(%res: i64):
    llvm.return %res : i64
  }

  llvm.func internal @ot_open_mounts() -> !llvm.ptr {
    %path = llvm.mlir.addressof @ot_mounts : !llvm.ptr
    %mode = llvm.mlir.addressof @ot_read_mode : !llvm.ptr
    %r = llvm.call @setmntent(%path, %mode) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    llvm.return %r : !llvm.ptr
  }

  llvm.func internal @ot_mount(%probe: !llvm.ptr, %out: !llvm.ptr) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %cap = llvm.mlir.constant(8192 : i64) : i64
    %max = llvm.mlir.constant(4096 : i64) : i64
    %sz32 = llvm.mlir.constant(8192 : i32) : i32
    %entry_size = llvm.mlir.constant(40 : i64) : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %f = llvm.call @ot_open_mounts() : () -> !llvm.ptr
    %bad = llvm.icmp "eq" %f, %null : !llvm.ptr
    cf.cond_br %bad, ^out(%zero : i64), ^init
  ^init:
    %buf = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %entry = llvm.alloca %entry_size x i8 {alignment = 8 : i64} : (i64) -> !llvm.ptr
    %at = llvm.getelementptr %entry[8] : (!llvm.ptr) -> !llvm.ptr, i8
    %oi = llvm.ptrtoint %out : !llvm.ptr to i64
    cf.br ^loop(%zero : i64)
  ^loop(%best: i64):
    %ent = llvm.call @getmntent_r(%f, %entry, %buf, %sz32) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i32) -> !llvm.ptr
    %done = llvm.icmp "eq" %ent, %null : !llvm.ptr
    cf.cond_br %done, ^close, ^check
  ^check:
    %p = llvm.load %at : !llvm.ptr -> !llvm.ptr
    %pi = llvm.ptrtoint %p : !llvm.ptr to i64
    %n = llvm.call @strlen(%pi) : (i64) -> i64
    %longer = arith.cmpi ugt, %n, %best : i64
    %fits = arith.cmpi ult, %n, %max : i64
    %possible = arith.andi %longer, %fits : i1
    cf.cond_br %possible, ^match, ^loop(%best : i64)
  ^match:
    %v = llvm.call @ot_beneath(%p, %probe, %n) : (!llvm.ptr,!llvm.ptr,i64) -> i1
    cf.cond_br %v, ^save, ^loop(%best : i64)
  ^save:
    %cp = llvm.call @copy_cstr(%pi, %oi) : (i64,i64) -> i64
    cf.br ^loop(%n : i64)
  ^close:
    %c = llvm.call @endmntent(%f) : (!llvm.ptr) -> i32
    cf.br ^out(%best : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  llvm.func internal @ot_mount_candidate(%mount: !llvm.ptr, %user: !llvm.ptr, %named: !llvm.ptr, %is_shared: i1, %tmp: !llvm.ptr, %out: !llvm.ptr) -> i1 {
    %name = llvm.mlir.addressof @ot_shared : !llvm.ptr
    cf.cond_br %is_shared, ^shared, ^private
  ^shared:
    %joined = llvm.call @ot_join(%tmp, %mount, %name) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %joined, ^sticky, ^out(%joined : i1)
  ^sticky:
    %yes = llvm.mlir.constant(true) : i1
    %r = llvm.call @ot_dir(%tmp, %yes) : (!llvm.ptr,i1) -> i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    %good = arith.cmpi eq, %r, %zero : i64
    cf.cond_br %good, ^child, ^out(%good : i1)
  ^child:
    %cp = llvm.call @ot_join(%out, %tmp, %user) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i1
    cf.br ^out(%cp : i1)
  ^private:
    %j = llvm.call @ot_join(%out, %mount, %named) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i1
    cf.br ^out(%j : i1)
  ^out(%result: i1):
    llvm.return %result : i1
  }

  llvm.func internal @ot_uid_names(%user: !llvm.ptr, %named: !llvm.ptr) {
    %uid = llvm.call @getuid() : () -> i32
    %cap = llvm.mlir.constant(32 : i64) : i64
    %fmt = llvm.mlir.addressof @ot_uid_fmt : !llvm.ptr
    %f2 = llvm.mlir.addressof @ot_private_fmt : !llvm.ptr
    %sa = llvm.mlir.addressof @ot_shared : !llvm.ptr
    %n = llvm.call @snprintf(%user, %cap, %fmt, %uid) vararg(!llvm.func<i32 (ptr,i64,ptr,...)>) : (!llvm.ptr,i64,!llvm.ptr,i32) -> i32
    %m = llvm.call @snprintf(%named, %cap, %f2, %sa, %uid) vararg(!llvm.func<i32 (ptr,i64,ptr,...)>) : (!llvm.ptr,i64,!llvm.ptr,!llvm.ptr,i32) -> i32
    llvm.return
  }

  llvm.func internal @ot_location(%src: !llvm.ptr, %put: i1, %files: !llvm.ptr, %info: !llvm.ptr, %original: !llvm.ptr) -> i64 {
    %true = llvm.mlir.constant(true) : i1
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %invalid = llvm.mlir.constant(-22 : i64) : i64
    %long = llvm.mlir.constant(-36 : i64) : i64
    %nofollow = llvm.mlir.constant(256 : i64) : i64
    %cap = llvm.mlir.constant(4096 : i64) : i64
    %stsize = llvm.mlir.constant(256 : i64) : i64
    %small = llvm.mlir.constant(32 : i64) : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %absolute = llvm.call @ot_absolute(%src) : (!llvm.ptr) -> i1
    cf.cond_br %absolute, ^stat, ^out(%invalid : i64)
  ^stat:
    %st = llvm.alloca %stsize x i8 {alignment = 8 : i64} : (i64) -> !llvm.ptr
    %r = llvm.call @ot_stat(%src, %nofollow, %st) : (!llvm.ptr,i64,!llvm.ptr) -> i64
    %bad = arith.cmpi slt, %r, %zero : i64
    cf.cond_br %bad, ^out(%r : i64), ^setup
  ^setup:
    %mode = llvm.call @ot_mode(%st) : (!llvm.ptr) -> i64
    %dir = llvm.call @ot_is_dir(%mode) : (i64) -> i1
    %devp = llvm.getelementptr %st[136] : (!llvm.ptr) -> !llvm.ptr, i8
    %device = llvm.load %devp : !llvm.ptr -> i64
    %data = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %tmp = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %probe = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %root = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %mount = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %data_ok = llvm.call @ot_data_home(%data) : (!llvm.ptr) -> i1
    cf.cond_br %data_ok, ^ancestor, ^out(%invalid : i64)
  ^ancestor:
    %ds = llvm.call @ot_ancestor(%data, %tmp, %st) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %found = arith.cmpi eq, %ds, %zero : i64
    %dd = llvm.load %devp : !llvm.ptr -> i64
    %same_dev = arith.cmpi eq, %dd, %device : i64
    %same = arith.andi %found, %same_dev : i1
    %guarded = arith.andi %dir, %put : i1
    %need_mount = arith.xori %same, %true : i1
    %resolve = arith.ori %guarded, %need_mount : i1
    %slash = llvm.mlir.constant(47 : i32) : i32
    %sep = llvm.call @strrchr(%src, %slash) : (!llvm.ptr,i32) -> !llvm.ptr
    %base = llvm.getelementptr %sep[1] : (!llvm.ptr) -> !llvm.ptr, i8
    cf.cond_br %resolve, ^probe_type, ^home(%null : !llvm.ptr)
  ^probe_type:
    cf.cond_br %dir, ^resolve_probe(%src : !llvm.ptr), ^parent
  ^parent:
    %src_i = llvm.ptrtoint %src : !llvm.ptr to i64
    %sep_i = llvm.ptrtoint %sep : !llvm.ptr to i64
    %tmp_i = llvm.ptrtoint %tmp : !llvm.ptr to i64
    %off = arith.subi %sep_i, %src_i : i64
    %is_root = arith.cmpi eq, %off, %zero : i64
    %parent_len = arith.select %is_root, %one, %off : i64
    %copy = llvm.call @copy_bytes(%tmp_i, %src_i, %parent_len) : (i64,i64,i64) -> i64
    %end = llvm.call @store_byte(%tmp_i, %parent_len, %zero) : (i64,i64,i64) -> i64
    cf.br ^resolve_probe(%tmp : !llvm.ptr)
  ^resolve_probe(%path: !llvm.ptr):
    %rp = llvm.call @realpath(%path, %probe) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %bad_rp = llvm.icmp "eq" %rp, %null : !llvm.ptr
    cf.cond_br %bad_rp, ^error, ^probe_ready
  ^error:
    %err = llvm.call @oil_fs_errno() : () -> i64
    cf.br ^out(%err : i64)
  ^probe_ready:
    %guard = arith.select %guarded, %probe, %null : !llvm.ptr
    cf.cond_br %same, ^home(%guard : !llvm.ptr), ^find_mount
  ^find_mount:
    %mlen = llvm.call @ot_mount(%probe, %mount) : (!llvm.ptr,!llvm.ptr) -> i64
    %absent = arith.cmpi eq, %mlen, %zero : i64
    cf.cond_br %absent, ^home(%guard : !llvm.ptr), ^mount_relative
  ^mount_relative:
    %mp = llvm.getelementptr %probe[%mlen] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %mbyte = llvm.load %mp : !llvm.ptr -> i8
    %slash8 = llvm.mlir.constant(47 : i8) : i8
    %sep8 = arith.cmpi eq, %mbyte, %slash8 : i8
    %skip = arith.extui %sep8 : i1 to i64
    %relative = llvm.getelementptr %mp[%skip] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %first = llvm.load %relative : !llvm.ptr -> i8
    %z8 = llvm.mlir.constant(0 : i8) : i8
    %empty = arith.cmpi eq, %first, %z8 : i8
    %is_mountpoint = arith.andi %empty, %guarded : i1
    cf.cond_br %is_mountpoint, ^out(%invalid : i64), ^make_candidates
  ^make_candidates:
    %user = llvm.alloca %small x i8 : (i64) -> !llvm.ptr
    %named = llvm.alloca %small x i8 : (i64) -> !llvm.ptr
    llvm.call @ot_uid_names(%user, %named) : (!llvm.ptr,!llvm.ptr) -> ()
    cf.br ^candidate(%true : i1)
  ^candidate(%shared: i1):
    %exists = llvm.call @ot_mount_candidate(%mount, %user, %named, %shared, %tmp, %root) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %exists, ^prepare, ^next_candidate
  ^prepare:
    %status = llvm.call @ot_prepare(%root, %guard, %files, %info) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %ok = arith.cmpi eq, %status, %zero : i64
    cf.cond_br %ok, ^mount_original, ^next_candidate
  ^next_candidate:
    %false = llvm.mlir.constant(false) : i1
    cf.cond_br %shared, ^candidate(%false : i1), ^home(%guard : !llvm.ptr)
  ^mount_original:
    cf.cond_br %put, ^original_kind, ^out(%zero : i64)
  ^original_kind:
    cf.cond_br %dir, ^copy_original(%relative : !llvm.ptr), ^join_relative
  ^join_relative:
    cf.cond_br %empty, ^copy_original(%base : !llvm.ptr), ^join_relative_path
  ^join_relative_path:
    %joined = llvm.call @ot_join(%original, %relative, %base) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i1
    %rel_rc = arith.select %joined, %zero, %long : i64
    cf.br ^out(%rel_rc : i64)
  ^home(%home_guard: !llvm.ptr):
    %name = llvm.mlir.addressof @ot_home_name : !llvm.ptr
    %hr = llvm.call @ot_join(%root, %data, %name) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %hr, ^home_guard_check, ^out(%long : i64)
  ^home_guard_check:
    %guard_home = llvm.icmp "ne" %home_guard, %null : !llvm.ptr
    cf.cond_br %guard_home, ^home_ancestor, ^home_create
  ^home_ancestor:
    %ha = llvm.call @ot_ancestor(%root, %tmp, %st) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %ha_bad = arith.cmpi slt, %ha, %zero : i64
    cf.cond_br %ha_bad, ^out(%ha : i64), ^home_realpath
  ^home_realpath:
    %resolved = llvm.call @realpath(%tmp, %mount) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %rb = llvm.icmp "eq" %resolved, %null : !llvm.ptr
    cf.cond_br %rb, ^error, ^home_inside
  ^home_inside:
    %hi = llvm.ptrtoint %home_guard : !llvm.ptr to i64
    %hn = llvm.call @strlen(%hi) : (i64) -> i64
    %inside = llvm.call @ot_beneath(%home_guard, %mount, %hn) : (!llvm.ptr,!llvm.ptr,i64) -> i1
    cf.cond_br %inside, ^out(%invalid : i64), ^home_create
  ^home_create:
    %di = llvm.ptrtoint %data : !llvm.ptr to i64
    %private_mode = llvm.mlir.constant(448 : i64) : i64
    %mk = llvm.call @oil_mkdir_p(%di, %private_mode) : (i64,i64) -> i64
    %exists_rc = llvm.mlir.constant(-17 : i64) : i64
    %already = arith.cmpi eq, %mk, %exists_rc : i64
    %made = arith.cmpi eq, %mk, %zero : i64
    %ready = arith.ori %already, %made : i1
    cf.cond_br %ready, ^home_prepare, ^out(%mk : i64)
  ^home_prepare:
    %hp = llvm.call @ot_prepare(%root, %null, %files, %info) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %home_ok = arith.cmpi eq, %hp, %zero : i64
    %save_original = arith.andi %home_ok, %put : i1
    cf.cond_br %save_original, ^copy_original(%src : !llvm.ptr), ^out(%hp : i64)
  ^copy_original(%orig: !llvm.ptr):
    %oi = llvm.ptrtoint %original : !llvm.ptr to i64
    %si = llvm.ptrtoint %orig : !llvm.ptr to i64
    %copied = llvm.call @copy_cstr(%si, %oi) : (i64,i64) -> i64
    cf.br ^out(%zero : i64)
  ^out(%res: i64):
    llvm.return %res : i64
  }

  // Escape a raw pathname for the Path field, retaining slash separators.
  llvm.func internal @ot_percent_encode(%source: !llvm.ptr, %out: !llvm.ptr) {
    %si = llvm.ptrtoint %source : !llvm.ptr to i64
    %oi = llvm.ptrtoint %out : !llvm.ptr to i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %mask = llvm.mlir.constant(15 : i64) : i64
    cf.br ^loop(%zero, %zero : i64, i64)
  ^loop(%i: i64, %j: i64):
    %b = llvm.call @load_byte(%si, %i) : (i64,i64) -> i64
    %end = arith.cmpi eq, %b, %zero : i64
    cf.cond_br %end, ^finish, ^test
  ^test:
    %a = llvm.mlir.constant(97 : i64) : i64
    %A = llvm.mlir.constant(65 : i64) : i64
    %d = llvm.mlir.constant(48 : i64) : i64
    %az = llvm.mlir.constant(25 : i64) : i64
    %digits = llvm.mlir.constant(9 : i64) : i64
    %la = arith.subi %b, %a : i64
    %ua = arith.subi %b, %A : i64
    %da = arith.subi %b, %d : i64
    %lower = arith.cmpi ule, %la, %az : i64
    %upper = arith.cmpi ule, %ua, %az : i64
    %digit = arith.cmpi ule, %da, %digits : i64
    %alpha = arith.ori %lower, %upper : i1
    %alnum = arith.ori %alpha, %digit : i1
    %dot = llvm.mlir.constant(46 : i64) : i64
    %dash = llvm.mlir.constant(45 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %underscore = llvm.mlir.constant(95 : i64) : i64
    %tilde = llvm.mlir.constant(126 : i64) : i64
    %id = arith.cmpi eq, %b, %dot : i64
    %ih = arith.cmpi eq, %b, %dash : i64
    %is = arith.cmpi eq, %b, %slash : i64
    %iu = arith.cmpi eq, %b, %underscore : i64
    %it = arith.cmpi eq, %b, %tilde : i64
    %punct1 = arith.ori %id, %ih : i1
    %punct2 = arith.ori %is, %iu : i1
    %punct3 = arith.ori %punct1, %punct2 : i1
    %punct = arith.ori %punct3, %it : i1
    %safe = arith.ori %punct, %alnum : i1
    %next = arith.addi %i, %one : i64
    %a1 = arith.addi %j, %one : i64
    cf.cond_br %safe, ^copy, ^escape
  ^copy:
    %written = llvm.call @store_byte(%oi, %j, %b) : (i64,i64,i64) -> i64
    cf.br ^loop(%next, %a1 : i64, i64)
  ^escape:
    %pct = llvm.mlir.constant(37 : i64) : i64
    %hi = arith.shrui %b, %four : i64
    %lo = arith.andi %b, %mask : i64
    %h = llvm.call @hex_digit_upper(%hi) : (i64) -> i64
    %l = llvm.call @hex_digit_upper(%lo) : (i64) -> i64
    %a2 = arith.addi %j, %two : i64
    %a3 = arith.addi %j, %three : i64
    %w0 = llvm.call @store_byte(%oi, %j, %pct) : (i64,i64,i64) -> i64
    %w1 = llvm.call @store_byte(%oi, %a1, %h) : (i64,i64,i64) -> i64
    %w2 = llvm.call @store_byte(%oi, %a2, %l) : (i64,i64,i64) -> i64
    cf.br ^loop(%next, %a3 : i64, i64)
  ^finish:
    %term = llvm.call @store_byte(%oi, %j, %zero) : (i64,i64,i64) -> i64
    llvm.return
  }

  llvm.mlir.global internal constant @ot_date_fmt("%Y-%m-%dT%H:%M:%S\00") : !llvm.array<18 x i8>
  llvm.mlir.global internal constant @ot_meta_fmt("[Trash Info]\0APath=%s\0ADeletionDate=%s\0A\00") : !llvm.array<38 x i8>
  llvm.mlir.global internal constant @ot_sequence_fmt(".%u\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @ot_target_fmt("%s/%.*s%s\00") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @ot_meta_name_fmt("%.*s%s.trashinfo\00") : !llvm.array<17 x i8>
  llvm.mlir.global internal constant @ot_info_name_fmt("%s.trashinfo\00") : !llvm.array<13 x i8>
  llvm.mlir.global internal constant @ot_header("[Trash Info]\00") : !llvm.array<13 x i8>
  llvm.mlir.global internal constant @ot_path_key("Path=") : !llvm.array<5 x i8>

  llvm.func internal @ot_component(%p: !llvm.ptr) -> i1 {
    %zero = llvm.mlir.constant(0 : i32) : i32
    %d = llvm.mlir.addressof @ot_dot : !llvm.ptr
    %dd = llvm.mlir.addressof @ot_dotdot : !llvm.ptr
    %r = llvm.call @strcmp(%p, %d) : (!llvm.ptr,!llvm.ptr) -> i32
    %s = llvm.call @strcmp(%p, %dd) : (!llvm.ptr,!llvm.ptr) -> i32
    %dot = arith.cmpi eq, %r, %zero : i32
    %dotdot = arith.cmpi eq, %s, %zero : i32
    %v = llvm.load %p : !llvm.ptr -> i8
    %z = llvm.mlir.constant(0 : i8) : i8
    %empty = arith.cmpi eq, %v, %z : i8
    %slash = llvm.mlir.constant(47 : i32) : i32
    %sep = llvm.call @strrchr(%p, %slash) : (!llvm.ptr,i32) -> !llvm.ptr
    %null = llvm.mlir.zero : !llvm.ptr
    %has_sep = llvm.icmp "ne" %sep, %null : !llvm.ptr
    %special = arith.ori %dot, %dotdot : i1
    %bad_name = arith.ori %special, %empty : i1
    %bad = arith.ori %bad_name, %has_sep : i1
    %true = llvm.mlir.constant(true) : i1
    %ok = arith.xori %bad, %true : i1
    llvm.return %ok : i1
  }

  llvm.func internal @ot_trim_copy(%path: !llvm.ptr, %out: !llvm.ptr) -> i64 {
    %pi = llvm.ptrtoint %path : !llvm.ptr to i64
    %oi = llvm.ptrtoint %out : !llvm.ptr to i64
    %n = llvm.call @oil_fs_trim_len(%pi) : (i64) -> i64
    %cap = llvm.mlir.constant(4096 : i64) : i64
    %long = llvm.mlir.constant(-36 : i64) : i64
    %fits = arith.cmpi ult, %n, %cap : i64
    cf.cond_br %fits, ^copy, ^out(%long : i64)
  ^copy:
    %w = llvm.call @copy_bytes(%oi, %pi, %n) : (i64,i64,i64) -> i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    %end = llvm.call @store_byte(%oi, %n, %zero) : (i64,i64,i64) -> i64
    cf.br ^out(%n : i64)
  ^out(%r: i64):
    llvm.return %r : i64
  }

  llvm.func internal @ot_name_max(%path: !llvm.ptr) -> i64 {
    %e = llvm.call @__errno_location() : () -> !llvm.ptr
    %zero = llvm.mlir.constant(0 : i32) : i32
    llvm.store %zero, %e : i32, !llvm.ptr
    %name_max = llvm.mlir.constant(3 : i32) : i32
    %n = llvm.call @pathconf(%path, %name_max) : (!llvm.ptr,i32) -> i64
    %neg = llvm.mlir.constant(-1 : i64) : i64
    %not_set = arith.cmpi eq, %n, %neg : i64
    %errno = llvm.load %e : !llvm.ptr -> i32
    %no_error = arith.cmpi eq, %errno, %zero : i32
    %unlimited = arith.andi %not_set, %no_error : i1
    %linux_max = llvm.mlir.constant(255 : i64) : i64
    %limit = arith.select %unlimited, %linux_max, %n : i64
    llvm.return %limit : i64
  }

  llvm.func internal @ot_write_meta(%fd: i64, %text: i64, %len: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %intr = llvm.mlir.constant(-4 : i64) : i64
    %io = llvm.mlir.constant(-5 : i64) : i64
    cf.br ^write(%text, %len : i64, i64)
  ^write(%at: i64, %left: i64):
    %w = llvm.call @sys_write(%fd, %at, %left) : (i64,i64,i64) -> i64
    %again = arith.cmpi eq, %w, %intr : i64
    cf.cond_br %again, ^write(%at, %left : i64, i64), ^result
  ^result:
    %bad = arith.cmpi sle, %w, %zero : i64
    %stalled = arith.cmpi eq, %w, %zero : i64
    %status = arith.select %stalled, %io, %w : i64
    cf.cond_br %bad, ^close(%status : i64), ^advance
  ^advance:
    %next = arith.addi %at, %w : i64
    %remaining = arith.subi %left, %w : i64
    %done = arith.cmpi eq, %remaining, %zero : i64
    cf.cond_br %done, ^sync, ^write(%next, %remaining : i64, i64)
  ^sync:
    %nr = llvm.mlir.constant(74 : i64) : i64
    %s = vl.syscall %nr(%fd) : i64
    %retry_sync = arith.cmpi eq, %s, %intr : i64
    cf.cond_br %retry_sync, ^sync, ^close(%s : i64)
  ^close(%prior: i64):
    %c = llvm.call @sys_close(%fd) : (i64) -> i64
    %prior_bad = arith.cmpi slt, %prior, %zero : i64
    %r = arith.select %prior_bad, %prior, %c : i64
    llvm.return %r : i64
  }

  llvm.func internal @ot_metadata(%original: !llvm.ptr, %out: !llvm.ptr, %cap: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    %encoded_cap = llvm.mlir.constant(12286 : i64) : i64
    %size = llvm.mlir.constant(64 : i64) : i64
    %date_size = llvm.mlir.constant(32 : i64) : i64
    %bad = llvm.mlir.constant(-5 : i64) : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %encoded = llvm.alloca %encoded_cap x i8 : (i64) -> !llvm.ptr
    llvm.call @ot_percent_encode(%original, %encoded) : (!llvm.ptr,!llvm.ptr) -> ()
    %now = llvm.call @time(%null) : (!llvm.ptr) -> i64
    %tp = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    llvm.store %now, %tp : i64, !llvm.ptr
    %tm = llvm.alloca %size x i8 {alignment = 8 : i64} : (i64) -> !llvm.ptr
    %t = llvm.call @localtime_r(%tp, %tm) : (!llvm.ptr,!llvm.ptr) -> !llvm.ptr
    %t_bad = llvm.icmp "eq" %t, %null : !llvm.ptr
    cf.cond_br %t_bad, ^out(%bad : i64), ^date
  ^date:
    %date = llvm.alloca %date_size x i8 : (i64) -> !llvm.ptr
    %fmt = llvm.mlir.addressof @ot_date_fmt : !llvm.ptr
    %date_n = llvm.call @strftime(%date, %date_size, %fmt, %tm) : (!llvm.ptr,i64,!llvm.ptr,!llvm.ptr) -> i64
    %empty = arith.cmpi eq, %date_n, %zero : i64
    cf.cond_br %empty, ^out(%bad : i64), ^format
  ^format:
    %mf = llvm.mlir.addressof @ot_meta_fmt : !llvm.ptr
    %n32 = llvm.call @snprintf(%out, %cap, %mf, %encoded, %date) vararg(!llvm.func<i32 (ptr,i64,ptr,...)>) : (!llvm.ptr,i64,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i32
    %n = arith.extsi %n32 : i32 to i64
    %fits = arith.cmpi ult, %n, %cap : i64
    %r = arith.select %fits, %n, %bad : i64
    cf.br ^out(%r : i64)
  ^out(%rc: i64):
    llvm.return %rc : i64
  }

  llvm.func internal @ot_put(%path: !llvm.ptr) -> i64 {
    %cap = llvm.mlir.constant(4096 : i64) : i64
    %small = llvm.mlir.constant(32 : i64) : i64
    %meta_cap = llvm.mlir.constant(12352 : i64) : i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %zero32 = llvm.mlir.constant(0 : i32) : i32
    %one32 = llvm.mlir.constant(1 : i32) : i32
    %z8 = llvm.mlir.constant(0 : i8) : i8
    %true = llvm.mlir.constant(true) : i1
    %invalid = llvm.mlir.constant(-22 : i64) : i64
    %long = llvm.mlir.constant(-36 : i64) : i64
    %collision = llvm.mlir.constant(-17 : i64) : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %cwd = llvm.mlir.constant(-100 : i64) : i64
    %src = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %trim = llvm.call @ot_trim_copy(%path, %src) : (!llvm.ptr,!llvm.ptr) -> i64
    %bad_trim = arith.cmpi slt, %trim, %zero : i64
    cf.cond_br %bad_trim, ^out(%trim : i64), ^basename
  ^basename:
    %slash = llvm.mlir.constant(47 : i32) : i32
    %sep = llvm.call @strrchr(%src, %slash) : (!llvm.ptr,i32) -> !llvm.ptr
    %none = llvm.icmp "eq" %sep, %null : !llvm.ptr
    cf.cond_br %none, ^out(%invalid : i64), ^name
  ^name:
    %base = llvm.getelementptr %sep[1] : (!llvm.ptr) -> !llvm.ptr, i8
    %valid = llvm.call @ot_component(%base) : (!llvm.ptr) -> i1
    cf.cond_br %valid, ^prepare, ^out(%invalid : i64)
  ^prepare:
    %files = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %info = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %orig = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %loc = llvm.call @ot_location(%src, %true, %files, %info, %orig) : (!llvm.ptr,i1,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %location_bad = arith.cmpi slt, %loc, %zero : i64
    cf.cond_br %location_bad, ^out(%loc : i64), ^limits
  ^limits:
    %fm = llvm.call @ot_name_max(%files) : (!llvm.ptr) -> i64
    %im = llvm.call @ot_name_max(%info) : (!llvm.ptr) -> i64
    %suffix_len = llvm.mlir.constant(10 : i64) : i64
    %info_limit = arith.subi %im, %suffix_len : i64
    %limit = arith.minsi %fm, %info_limit : i64
    %valid_limit = arith.cmpi sgt, %limit, %zero : i64
    cf.cond_br %valid_limit, ^metadata, ^out(%long : i64)
  ^metadata:
    %meta = llvm.alloca %meta_cap x i8 : (i64) -> !llvm.ptr
    %meta_i = llvm.ptrtoint %meta : !llvm.ptr to i64
    %meta_n = llvm.call @ot_metadata(%orig, %meta, %meta_cap) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %meta_bad = arith.cmpi slt, %meta_n, %zero : i64
    cf.cond_br %meta_bad, ^out(%meta_n : i64), ^init
  ^init:
    %info_i = llvm.ptrtoint %info : !llvm.ptr to i64
    %dirflags = llvm.mlir.constant(2818048 : i64) : i64
    %info_fd = llvm.call @sys_openat(%cwd, %info_i, %dirflags, %zero) : (i64,i64,i64,i64) -> i64
    %info_bad = arith.cmpi slt, %info_fd, %zero : i64
    cf.cond_br %info_bad, ^out(%info_fd : i64), ^start
  ^start:
    %target = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %info_name = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %tail = llvm.alloca %small x i8 : (i64) -> !llvm.ptr
    %installed = llvm.alloca %one x i1 : (i64) -> !llvm.ptr
    %base_i = llvm.ptrtoint %base : !llvm.ptr to i64
    %base_n = llvm.call @strlen(%base_i) : (i64) -> i64
    %target_i = llvm.ptrtoint %target : !llvm.ptr to i64
    %info_name_i = llvm.ptrtoint %info_name : !llvm.ptr to i64
    %src_i = llvm.ptrtoint %src : !llvm.ptr to i64
    %tf = llvm.mlir.addressof @ot_target_fmt : !llvm.ptr
    %mf = llvm.mlir.addressof @ot_meta_name_fmt : !llvm.ptr
    %sf = llvm.mlir.addressof @ot_sequence_fmt : !llvm.ptr
    %max_tries = llvm.mlir.constant(1000000 : i32) : i32
    llvm.store %z8, %tail : i8, !llvm.ptr
    cf.br ^candidate(%zero32, %zero : i32, i64)
  ^candidate(%seq: i32, %tail_n: i64):
    %space = arith.subi %limit, %tail_n : i64
    %no_space = arith.cmpi sle, %space, %zero : i64
    cf.cond_br %no_space, ^close(%long : i64), ^format
  ^format:
    %p = arith.minui %base_n, %space : i64
    %prec = arith.trunci %p : i64 to i32
    %t32 = llvm.call @snprintf(%target, %cap, %tf, %files, %prec, %base, %tail) vararg(!llvm.func<i32 (ptr,i64,ptr,...)>) : (!llvm.ptr,i64,!llvm.ptr,!llvm.ptr,i32,!llvm.ptr,!llvm.ptr) -> i32
    %m32 = llvm.call @snprintf(%info_name, %cap, %mf, %prec, %base, %tail) vararg(!llvm.func<i32 (ptr,i64,ptr,...)>) : (!llvm.ptr,i64,!llvm.ptr,i32,!llvm.ptr,!llvm.ptr) -> i32
    %tn = arith.extsi %t32 : i32 to i64
    %mn = arith.extsi %m32 : i32 to i64
    %tfits = arith.cmpi ult, %tn, %cap : i64
    %mfits = arith.cmpi ult, %mn, %cap : i64
    %fits = arith.andi %tfits, %mfits : i1
    cf.cond_br %fits, ^create, ^close(%long : i64)
  ^create:
    %flags = llvm.mlir.constant(655553 : i64) : i64
    %mode = llvm.mlir.constant(384 : i64) : i64
    %fd = llvm.call @sys_openat(%info_fd, %info_name_i, %flags, %mode) : (i64,i64,i64,i64) -> i64
    %exists = arith.cmpi eq, %fd, %collision : i64
    cf.cond_br %exists, ^retry, ^check_fd
  ^check_fd:
    %fd_bad = arith.cmpi slt, %fd, %zero : i64
    cf.cond_br %fd_bad, ^close(%fd : i64), ^write
  ^write:
    %written = llvm.call @ot_write_meta(%fd, %meta_i, %meta_n) : (i64,i64,i64) -> i64
    %ok = arith.cmpi eq, %written, %zero : i64
    cf.cond_br %ok, ^move, ^discard(%written : i64)
  ^move:
    %moved = llvm.call @oil_fs_move(%src_i, %target_i, %installed) : (i64,i64,!llvm.ptr) -> i64
    %published = llvm.load %installed : !llvm.ptr -> i1
    cf.cond_br %published, ^close(%moved : i64), ^discard(%moved : i64)
  ^discard(%result: i64):
    %rm = llvm.call @sys_unlinkat(%info_fd, %info_name_i, %zero) : (i64,i64,i64) -> i64
    %retryable = arith.cmpi eq, %result, %collision : i64
    %removed = arith.cmpi eq, %rm, %zero : i64
    %try_again = arith.andi %retryable, %removed : i1
    %discard_status = arith.select %removed, %result, %rm : i64
    cf.cond_br %try_again, ^retry, ^close(%discard_status : i64)
  ^retry:
    %next = arith.addi %seq, %one32 : i32
    %over = arith.cmpi eq, %next, %max_tries : i32
    cf.cond_br %over, ^close(%collision : i64), ^suffix
  ^suffix:
    %n32 = llvm.call @snprintf(%tail, %small, %sf, %next) vararg(!llvm.func<i32 (ptr,i64,ptr,...)>) : (!llvm.ptr,i64,!llvm.ptr,i32) -> i32
    %n = arith.extsi %n32 : i32 to i64
    cf.br ^candidate(%next, %n : i32, i64)
  ^close(%prior: i64):
    %c = llvm.call @sys_close(%info_fd) : (i64) -> i64
    %prior_bad = arith.cmpi slt, %prior, %zero : i64
    %rc = arith.select %prior_bad, %prior, %c : i64
    cf.br ^out(%rc : i64)
  ^out(%r: i64):
    llvm.return %r : i64
  }

  // Decode Path= in place. Reject NUL and parent traversal in relative entries.
  llvm.func internal @ot_percent_decode(%input: i64, %len: i64, %out: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %three = llvm.mlir.constant(3 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %pct = llvm.mlir.constant(37 : i64) : i64
    %cr = llvm.mlir.constant(13 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %max = llvm.mlir.constant(4095 : i64) : i64
    %invalid = llvm.mlir.constant(-22 : i64) : i64
    cf.br ^trim(%len : i64)
  ^trim(%n: i64):
    %empty = arith.cmpi eq, %n, %zero : i64
    cf.cond_br %empty, ^out(%invalid : i64), ^tail
  ^tail:
    %prev = arith.subi %n, %one : i64
    %b = llvm.call @load_byte(%input, %prev) : (i64,i64) -> i64
    %is_cr = arith.cmpi eq, %b, %cr : i64
    %is_lf = arith.cmpi eq, %b, %lf : i64
    %eol = arith.ori %is_cr, %is_lf : i1
    cf.cond_br %eol, ^trim(%prev : i64), ^loop(%zero, %zero : i64, i64)
  ^loop(%i: i64, %j: i64):
    %done = arith.cmpi eq, %i, %n : i64
    cf.cond_br %done, ^finish, ^check_length
  ^check_length:
    %full = arith.cmpi eq, %j, %max : i64
    cf.cond_br %full, ^out(%invalid : i64), ^peek
  ^peek:
    %cur = llvm.call @load_byte(%input, %i) : (i64,i64) -> i64
    %special = arith.cmpi eq, %cur, %pct : i64
    %next = arith.addi %i, %one : i64
    cf.cond_br %special, ^escape, ^emit(%cur, %next : i64, i64)
  ^escape:
    %lo_at = arith.addi %i, %two : i64
    %short = arith.cmpi uge, %lo_at, %n : i64
    cf.cond_br %short, ^out(%invalid : i64), ^hex
  ^hex:
    %h = llvm.call @load_byte(%input, %next) : (i64,i64) -> i64
    %l = llvm.call @load_byte(%input, %lo_at) : (i64,i64) -> i64
    %hv = llvm.call @hex_value(%h) : (i64) -> i64
    %lv = llvm.call @hex_value(%l) : (i64) -> i64
    %hv_bad = arith.cmpi slt, %hv, %zero : i64
    %lv_bad = arith.cmpi slt, %lv, %zero : i64
    %bad_hex = arith.ori %hv_bad, %lv_bad : i1
    %hs = arith.shli %hv, %four : i64
    %decoded = arith.ori %hs, %lv : i64
    %skip = arith.addi %i, %three : i64
    cf.cond_br %bad_hex, ^out(%invalid : i64), ^emit(%decoded, %skip : i64, i64)
  ^emit(%value: i64, %resume: i64):
    %nul = arith.cmpi eq, %value, %zero : i64
    cf.cond_br %nul, ^out(%invalid : i64), ^write
  ^write:
    %w = llvm.call @store_byte(%out, %j, %value) : (i64,i64,i64) -> i64
    %nj = arith.addi %j, %one : i64
    cf.br ^loop(%resume, %nj : i64, i64)
  ^finish:
    %w2 = llvm.call @store_byte(%out, %j, %zero) : (i64,i64,i64) -> i64
    cf.br ^out(%j : i64)
  ^out(%ret: i64):
    llvm.return %ret : i64
  }

  llvm.func internal @ot_relative_safe(%p: !llvm.ptr) -> i1 {
    %i = llvm.ptrtoint %p : !llvm.ptr to i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %dot = llvm.mlir.constant(46 : i64) : i64
    cf.br ^scan(%zero, %zero : i64, i64)
  ^scan(%start: i64, %at: i64):
    %b = llvm.call @load_byte(%i, %at) : (i64,i64) -> i64
    %end = arith.cmpi eq, %b, %zero : i64
    %sep = arith.cmpi eq, %b, %slash : i64
    %stop = arith.ori %end, %sep : i1
    %next = arith.addi %at, %one : i64
    cf.cond_br %stop, ^boundary, ^scan(%start, %next : i64, i64)
  ^boundary:
    %len = arith.subi %at, %start : i64
    %pair = arith.cmpi eq, %len, %two : i64
    cf.cond_br %pair, ^dots, ^advance
  ^dots:
    %second = arith.addi %start, %one : i64
    %a = llvm.call @load_byte(%i, %start) : (i64,i64) -> i64
    %c = llvm.call @load_byte(%i, %second) : (i64,i64) -> i64
    %ad = arith.cmpi eq, %a, %dot : i64
    %cd = arith.cmpi eq, %c, %dot : i64
    %parent = arith.andi %ad, %cd : i1
    cf.cond_br %parent, ^bad, ^advance
  ^advance:
    cf.cond_br %end, ^ok, ^scan(%next, %next : i64, i64)
  ^bad:
    %no = llvm.mlir.constant(false) : i1
    llvm.return %no : i1
  ^ok:
    %yes = llvm.mlir.constant(true) : i1
    llvm.return %yes : i1
  }

  llvm.func internal @ot_source(%info_fd: i64, %name: !llvm.ptr, %top: !llvm.ptr, %out: !llvm.ptr) -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %cap = llvm.mlir.constant(4096 : i64) : i64
    %max_name = llvm.mlir.constant(266 : i64) : i64
    %zero32 = llvm.mlir.constant(0 : i32) : i32
    %lf32 = llvm.mlir.constant(10 : i32) : i32
    %false = llvm.mlir.constant(false) : i1
    %null = llvm.mlir.zero : !llvm.ptr
    %has_dir = arith.cmpi sge, %info_fd, %zero : i64
    cf.cond_br %has_dir, ^name, ^out(%false : i1)
  ^name:
    %path = llvm.alloca %max_name x i8 : (i64) -> !llvm.ptr
    %fmt = llvm.mlir.addressof @ot_info_name_fmt : !llvm.ptr
    %n = llvm.call @snprintf(%path, %max_name, %fmt, %name) vararg(!llvm.func<i32 (ptr,i64,ptr,...)>) : (!llvm.ptr,i64,!llvm.ptr,!llvm.ptr) -> i32
    %nn = arith.extsi %n : i32 to i64
    %fits = arith.cmpi ult, %nn, %max_name : i64
    cf.cond_br %fits, ^open, ^out(%false : i1)
  ^open:
    %pi = llvm.ptrtoint %path : !llvm.ptr to i64
    %flags = llvm.mlir.constant(657408 : i64) : i64
    %fd = llvm.call @sys_openat(%info_fd, %pi, %flags, %zero) : (i64,i64,i64,i64) -> i64
    %bad = arith.cmpi slt, %fd, %zero : i64
    cf.cond_br %bad, ^out(%false : i1), ^stat
  ^stat:
    %stsize = llvm.mlir.constant(256 : i64) : i64
    %st = llvm.alloca %stsize x i8 {alignment = 8 : i64} : (i64) -> !llvm.ptr
    %si = llvm.ptrtoint %st : !llvm.ptr to i64
    %empty = llvm.getelementptr %path[%nn] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %ei = llvm.ptrtoint %empty : !llvm.ptr to i64
    %ep = llvm.mlir.constant(4096 : i64) : i64
    %sr = llvm.call @sys_statx(%fd, %ei, %ep, %one, %si) : (i64,i64,i64,i64,i64) -> i64
    %sr_good = arith.cmpi eq, %sr, %zero : i64
    cf.cond_br %sr_good, ^type, ^close_fd
  ^type:
    %mode = llvm.call @ot_mode(%st) : (!llvm.ptr) -> i64
    %mask = llvm.mlir.constant(61440 : i64) : i64
    %reg = llvm.mlir.constant(32768 : i64) : i64
    %kind = arith.andi %mode, %mask : i64
    %regular = arith.cmpi eq, %kind, %reg : i64
    cf.cond_br %regular, ^stream, ^close_fd
  ^stream:
    %fd32 = arith.trunci %fd : i64 to i32
    %rmode = llvm.mlir.addressof @ot_read_mode : !llvm.ptr
    %file = llvm.call @fdopen(%fd32, %rmode) : (i32,!llvm.ptr) -> !llvm.ptr
    %bad_f = llvm.icmp "eq" %file, %null : !llvm.ptr
    cf.cond_br %bad_f, ^close_fd, ^read_header
  ^close_fd:
    %close = llvm.call @sys_close(%fd) : (i64) -> i64
    cf.br ^out(%false : i1)
  ^read_header:
    %line = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    %space = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    llvm.store %null, %line : !llvm.ptr, !llvm.ptr
    llvm.store %zero, %space : i64, !llvm.ptr
    %h = llvm.call @getdelim(%line, %space, %lf32, %file) : (!llvm.ptr,!llvm.ptr,i32,!llvm.ptr) -> i64
    %min_h = llvm.mlir.constant(12 : i64) : i64
    %short = arith.cmpi slt, %h, %min_h : i64
    cf.cond_br %short, ^close_stream(%false : i1), ^header
  ^header:
    %hp = llvm.load %line : !llvm.ptr -> !llvm.ptr
    %expect = llvm.mlir.addressof @ot_header : !llvm.ptr
    %hc = llvm.call @strncmp(%hp, %expect, %min_h) : (!llvm.ptr,!llvm.ptr,i64) -> i32
    %eq = arith.cmpi eq, %hc, %zero32 : i32
    %hi = llvm.ptrtoint %hp : !llvm.ptr to i64
    %end_h = llvm.call @load_byte(%hi, %min_h) : (i64,i64) -> i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %cr = llvm.mlir.constant(13 : i64) : i64
    %e1 = arith.cmpi eq, %end_h, %lf : i64
    %len1 = llvm.mlir.constant(13 : i64) : i64
    %len2 = llvm.mlir.constant(14 : i64) : i64
    %n1 = arith.cmpi eq, %h, %len1 : i64
    %n2 = arith.cmpi eq, %h, %len2 : i64
    %header_lf = arith.andi %e1, %n1 : i1
    %e2 = arith.cmpi eq, %end_h, %cr : i64
    %maybe_crlf = arith.andi %e2, %n2 : i1
    %terminal = arith.ori %header_lf, %maybe_crlf : i1
    %header_ok = arith.andi %eq, %terminal : i1
    cf.cond_br %header_ok, ^read_line, ^close_stream(%false : i1)
  ^read_line:
    %nr = llvm.call @getdelim(%line, %space, %lf32, %file) : (!llvm.ptr,!llvm.ptr,i32,!llvm.ptr) -> i64
    %end = arith.cmpi slt, %nr, %zero : i64
    cf.cond_br %end, ^close_stream(%false : i1), ^key
  ^key:
    %lp = llvm.load %line : !llvm.ptr -> !llvm.ptr
    %key = llvm.mlir.addressof @ot_path_key : !llvm.ptr
    %size = llvm.mlir.constant(5 : i64) : i64
    %kr = llvm.call @strncmp(%lp, %key, %size) : (!llvm.ptr,!llvm.ptr,i64) -> i32
    %match = arith.cmpi eq, %kr, %zero32 : i32
    cf.cond_br %match, ^decode, ^read_line
  ^decode:
    %buf = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %bi = llvm.ptrtoint %buf : !llvm.ptr to i64
    %value = llvm.getelementptr %lp[5] : (!llvm.ptr) -> !llvm.ptr, i8
    %vi = llvm.ptrtoint %value : !llvm.ptr to i64
    %vl = arith.subi %nr, %size : i64
    %dl = llvm.call @ot_percent_decode(%vi, %vl, %bi) : (i64,i64,i64) -> i64
    %bad_decode = arith.cmpi slt, %dl, %zero : i64
    cf.cond_br %bad_decode, ^close_stream(%false : i1), ^kind
  ^kind:
    %absolute = llvm.call @ot_absolute(%buf) : (!llvm.ptr) -> i1
    cf.cond_br %absolute, ^copy, ^relative
  ^copy:
    %oi = llvm.ptrtoint %out : !llvm.ptr to i64
    %copied = llvm.call @copy_cstr(%bi, %oi) : (i64,i64) -> i64
    cf.br ^close_stream(%absolute : i1)
  ^relative:
    %safe = llvm.call @ot_relative_safe(%buf) : (!llvm.ptr) -> i1
    cf.cond_br %safe, ^join, ^close_stream(%false : i1)
  ^join:
    %joined = llvm.call @ot_join(%out, %top, %buf) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i1
    cf.br ^close_stream(%joined : i1)
  ^close_stream(%ok: i1):
    %p = llvm.load %line : !llvm.ptr -> !llvm.ptr
    llvm.call @free(%p) : (!llvm.ptr) -> ()
    %fc = llvm.call @fclose(%file) : (!llvm.ptr) -> i32
    cf.br ^out(%ok : i1)
  ^out(%result: i1):
    llvm.return %result : i1
  }

  llvm.mlir.global internal constant @ot_row_fmt("%c\09%lu\09\00") : !llvm.array<8 x i8>

  // Nodes are sorted by root path. This makes the input order of equal display
  // names deterministic, with no global state or on-disk alias manifest.
  llvm.func internal @ot_add_root(%head: !llvm.ptr, %root: !llvm.ptr, %top: !llvm.ptr) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %zero32 = llvm.mlir.constant(0 : i32) : i32
    %one = llvm.mlir.constant(1 : i64) : i64
    %head_size = llvm.mlir.constant(24 : i64) : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %false = llvm.mlir.constant(false) : i1
    %valid = llvm.call @ot_dir(%root, %false) : (!llvm.ptr,i1) -> i64
    %bad = arith.cmpi slt, %valid, %zero : i64
    cf.cond_br %bad, ^out(%zero : i64), ^find(%head : !llvm.ptr)
  ^find(%link: !llvm.ptr):
    %node = llvm.load %link : !llvm.ptr -> !llvm.ptr
    %end = llvm.icmp "eq" %node, %null : !llvm.ptr
    cf.cond_br %end, ^alloc, ^compare
  ^compare:
    %rp = llvm.getelementptr %node[8] : (!llvm.ptr) -> !llvm.ptr, i8
    %path = llvm.load %rp : !llvm.ptr -> !llvm.ptr
    %cmp = llvm.call @strcmp(%root, %path) : (!llvm.ptr,!llvm.ptr) -> i32
    %same = arith.cmpi eq, %cmp, %zero32 : i32
    cf.cond_br %same, ^out(%zero : i64), ^order
  ^order:
    %before = arith.cmpi slt, %cmp, %zero32 : i32
    cf.cond_br %before, ^alloc, ^find(%node : !llvm.ptr)
  ^alloc:
    %ri = llvm.ptrtoint %root : !llvm.ptr to i64
    %ti = llvm.ptrtoint %top : !llvm.ptr to i64
    %rn = llvm.call @strlen(%ri) : (i64) -> i64
    %tn = llvm.call @strlen(%ti) : (i64) -> i64
    %rbytes = arith.addi %rn, %one : i64
    %tbytes = arith.addi %tn, %one : i64
    %t_at = arith.addi %head_size, %rbytes : i64
    %bytes = arith.addi %t_at, %tbytes : i64
    %n = llvm.call @malloc(%bytes) : (i64) -> !llvm.ptr
    %nomem = llvm.icmp "eq" %n, %null : !llvm.ptr
    %no_memory = llvm.mlir.constant(-12 : i64) : i64
    cf.cond_br %nomem, ^out(%no_memory : i64), ^save
  ^save:
    %rslot = llvm.getelementptr %n[8] : (!llvm.ptr) -> !llvm.ptr, i8
    %tslot = llvm.getelementptr %n[16] : (!llvm.ptr) -> !llvm.ptr, i8
    %rdata = llvm.getelementptr %n[24] : (!llvm.ptr) -> !llvm.ptr, i8
    %tdata = llvm.getelementptr %n[%t_at] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %rdi = llvm.ptrtoint %rdata : !llvm.ptr to i64
    %tdi = llvm.ptrtoint %tdata : !llvm.ptr to i64
    %rwrite = llvm.call @copy_bytes(%rdi, %ri, %rbytes) : (i64,i64,i64) -> i64
    %twrite = llvm.call @copy_bytes(%tdi, %ti, %tbytes) : (i64,i64,i64) -> i64
    llvm.store %node, %n : !llvm.ptr, !llvm.ptr
    llvm.store %rdata, %rslot : !llvm.ptr, !llvm.ptr
    llvm.store %tdata, %tslot : !llvm.ptr, !llvm.ptr
    llvm.store %n, %link : !llvm.ptr, !llvm.ptr
    cf.br ^out(%zero : i64)
  ^out(%rc: i64):
    llvm.return %rc : i64
  }

  llvm.func internal @ot_collect_roots(%head: !llvm.ptr) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %cap = llvm.mlir.constant(4096 : i64) : i64
    %line_cap = llvm.mlir.constant(8192 : i64) : i64
    %sz32 = llvm.mlir.constant(8192 : i32) : i32
    %entry_size = llvm.mlir.constant(40 : i64) : i64
    %small = llvm.mlir.constant(32 : i64) : i64
    %false = llvm.mlir.constant(false) : i1
    %true = llvm.mlir.constant(true) : i1
    %null = llvm.mlir.zero : !llvm.ptr
    %data = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %root = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %has_data = llvm.call @ot_data_home(%data) : (!llvm.ptr) -> i1
    cf.cond_br %has_data, ^home, ^mounts
  ^home:
    %name = llvm.mlir.addressof @ot_home_name : !llvm.ptr
    %fits = llvm.call @ot_join(%root, %data, %name) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %fits, ^save_home, ^mounts
  ^save_home:
    %rh = llvm.call @ot_add_root(%head, %root, %data) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %bad = arith.cmpi slt, %rh, %zero : i64
    cf.cond_br %bad, ^out(%rh : i64), ^mounts
  ^mounts:
    %f = llvm.call @ot_open_mounts() : () -> !llvm.ptr
    %absent = llvm.icmp "eq" %f, %null : !llvm.ptr
    cf.cond_br %absent, ^mount_err, ^init
  ^mount_err:
    %err = llvm.call @oil_fs_errno() : () -> i64
    cf.br ^out(%err : i64)
  ^init:
    %buf = llvm.alloca %line_cap x i8 : (i64) -> !llvm.ptr
    %entry = llvm.alloca %entry_size x i8 {alignment = 8 : i64} : (i64) -> !llvm.ptr
    %at = llvm.getelementptr %entry[8] : (!llvm.ptr) -> !llvm.ptr, i8
    %user = llvm.alloca %small x i8 : (i64) -> !llvm.ptr
    %named = llvm.alloca %small x i8 : (i64) -> !llvm.ptr
    llvm.call @ot_uid_names(%user, %named) : (!llvm.ptr,!llvm.ptr) -> ()
    cf.br ^loop
  ^loop:
    %ent = llvm.call @getmntent_r(%f, %entry, %buf, %sz32) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i32) -> !llvm.ptr
    %done = llvm.icmp "eq" %ent, %null : !llvm.ptr
    cf.cond_br %done, ^close(%zero : i64), ^mount
  ^mount:
    %mp = llvm.load %at : !llvm.ptr -> !llvm.ptr
    cf.br ^candidate(%true : i1)
  ^candidate(%shared: i1):
    %valid = llvm.call @ot_mount_candidate(%mp, %user, %named, %shared, %data, %root) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i1,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %valid, ^add, ^next
  ^add:
    %r = llvm.call @ot_add_root(%head, %root, %mp) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %failed = arith.cmpi slt, %r, %zero : i64
    cf.cond_br %failed, ^close(%r : i64), ^next
  ^next:
    cf.cond_br %shared, ^candidate(%false : i1), ^loop
  ^close(%status: i64):
    %c = llvm.call @endmntent(%f) : (!llvm.ptr) -> i32
    cf.br ^out(%status : i64)
  ^out(%rc: i64):
    llvm.return %rc : i64
  }

  llvm.func internal @ot_open_subdir(%path: !llvm.ptr, %path_only: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %cwd = llvm.mlir.constant(-100 : i64) : i64
    %no = llvm.mlir.constant(false) : i1
    %st = llvm.call @ot_dir(%path, %no) : (!llvm.ptr,i1) -> i64
    %valid = arith.cmpi eq, %st, %zero : i64
    cf.cond_br %valid, ^open, ^out(%st : i64)
  ^open:
    %normal = llvm.mlir.constant(720896 : i64) : i64
    %path_flags = llvm.mlir.constant(2818048 : i64) : i64
    %flags = arith.select %path_only, %path_flags, %normal : i64
    %pi = llvm.ptrtoint %path : !llvm.ptr to i64
    %r = llvm.call @sys_openat(%cwd, %pi, %flags, %zero) : (i64,i64,i64,i64) -> i64
    cf.br ^out(%r : i64)
  ^out(%rc: i64):
    llvm.return %rc : i64
  }

  // Append one hex field and its separator after reserving the entire field.
  llvm.func internal @ot_field(%out: i64, %cap: i64, %pos: i64, %value: !llvm.ptr, %separator: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %four = llvm.mlir.constant(4 : i64) : i64
    %mask = llvm.mlir.constant(15 : i64) : i64
    %long = llvm.mlir.constant(-28 : i64) : i64
    %vi = llvm.ptrtoint %value : !llvm.ptr to i64
    %n = llvm.call @strlen(%vi) : (i64) -> i64
    %hex = arith.muli %n, %two : i64
    %sep = arith.addi %pos, %hex : i64
    %end = arith.addi %sep, %one : i64
    %fits = arith.cmpi ule, %end, %cap : i64
    cf.cond_br %fits, ^loop(%zero, %pos : i64, i64), ^out(%long : i64)
  ^loop(%i: i64, %j: i64):
    %done = arith.cmpi eq, %i, %n : i64
    cf.cond_br %done, ^finish, ^byte
  ^byte:
    %v = llvm.call @load_byte(%vi, %i) : (i64,i64) -> i64
    %hi = arith.shrui %v, %four : i64
    %lo = arith.andi %v, %mask : i64
    %h = llvm.call @hex_digit_upper(%hi) : (i64) -> i64
    %l = llvm.call @hex_digit_upper(%lo) : (i64) -> i64
    %s = arith.addi %j, %one : i64
    %w0 = llvm.call @store_byte(%out, %j, %h) : (i64,i64,i64) -> i64
    %w1 = llvm.call @store_byte(%out, %s, %l) : (i64,i64,i64) -> i64
    %next = arith.addi %i, %one : i64
    %nj = arith.addi %j, %two : i64
    cf.br ^loop(%next, %nj : i64, i64)
  ^finish:
    %w2 = llvm.call @store_byte(%out, %sep, %separator) : (i64,i64,i64) -> i64
    cf.br ^out(%end : i64)
  ^out(%rc: i64):
    llvm.return %rc : i64
  }

  llvm.func internal @ot_row(%out: i64, %cap: i64, %pos: i64, %mark: i1, %mode: i64, %size: i64, %name: !llvm.ptr, %full: !llvm.ptr, %origin: !llvm.ptr) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %tab = llvm.mlir.constant(9 : i64) : i64
    %lf = llvm.mlir.constant(10 : i64) : i64
    %ls = llvm.mlir.constant(40960 : i64) : i64
    %mask = llvm.mlir.constant(61440 : i64) : i64
    %k = arith.andi %mode, %mask : i64
    %is_l = arith.cmpi eq, %k, %ls : i64
    %is_d = llvm.call @ot_is_dir(%mode) : (i64) -> i1
    %d = llvm.mlir.constant(100 : i32) : i32
    %l = llvm.mlir.constant(108 : i32) : i32
    %f = llvm.mlir.constant(102 : i32) : i32
    %lf_kind = arith.select %is_l, %l, %f : i32
    %kind = arith.select %is_d, %d, %lf_kind : i32
    %delta = arith.extui %mark : i1 to i64
    %at = arith.addi %pos, %delta : i64
    %fits = arith.cmpi ult, %at, %cap : i64
    %full_error = llvm.mlir.constant(-28 : i64) : i64
    cf.cond_br %fits, ^maybe_mark, ^out(%full_error : i64)
  ^maybe_mark:
    cf.cond_br %mark, ^mark, ^header
  ^mark:
    %marker = llvm.mlir.constant(62 : i64) : i64
    %w = llvm.call @store_byte(%out, %pos, %marker) : (i64,i64,i64) -> i64
    cf.br ^header
  ^header:
    %ptr_i = arith.addi %out, %at : i64
    %p = llvm.inttoptr %ptr_i : i64 to !llvm.ptr
    %space = arith.subi %cap, %at : i64
    %fmt = llvm.mlir.addressof @ot_row_fmt : !llvm.ptr
    %n = llvm.call @snprintf(%p, %space, %fmt, %kind, %size) vararg(!llvm.func<i32 (ptr,i64,ptr,...)>) : (!llvm.ptr,i64,!llvm.ptr,i32,i64) -> i32
    %nn = arith.extsi %n : i32 to i64
    %ok = arith.cmpi ult, %nn, %space : i64
    cf.cond_br %ok, ^row_name, ^out(%full_error : i64)
  ^row_name:
    %head = arith.addi %at, %nn : i64
    %ne = llvm.call @ot_field(%out, %cap, %head, %name, %tab) : (i64,i64,i64,!llvm.ptr,i64) -> i64
    %nbad = arith.cmpi slt, %ne, %zero : i64
    cf.cond_br %nbad, ^out(%ne : i64), ^alias
  ^alias:
    %ae = llvm.call @ot_field(%out, %cap, %ne, %full, %tab) : (i64,i64,i64,!llvm.ptr,i64) -> i64
    %abad = arith.cmpi slt, %ae, %zero : i64
    cf.cond_br %abad, ^out(%ae : i64), ^source
  ^source:
    %se = llvm.call @ot_field(%out, %cap, %ae, %origin, %lf) : (i64,i64,i64,!llvm.ptr,i64) -> i64
    cf.br ^out(%se : i64)
  ^out(%rc: i64):
    llvm.return %rc : i64
  }

  llvm.func internal @ot_emit_root(%root: !llvm.ptr, %top: !llvm.ptr, %selected: !llvm.ptr, %out: i64, %cap: i64, %start: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %zero32 = llvm.mlir.constant(0 : i32) : i32
    %no = llvm.mlir.constant(false) : i1
    %yes = llvm.mlir.constant(true) : i1
    %null = llvm.mlir.zero : !llvm.ptr
    %path_cap = llvm.mlir.constant(4096 : i64) : i64
    %stat_cap = llvm.mlir.constant(256 : i64) : i64
    %files = llvm.alloca %path_cap x i8 : (i64) -> !llvm.ptr
    %info = llvm.alloca %path_cap x i8 : (i64) -> !llvm.ptr
    %fp = llvm.mlir.addressof @ot_files : !llvm.ptr
    %ip = llvm.mlir.addressof @s_info_name : !llvm.ptr
    %fj = llvm.call @ot_join(%files, %root, %fp) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i1
    %ij = llvm.call @ot_join(%info, %root, %ip) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i1
    %fit = arith.andi %fj, %ij : i1
    cf.cond_br %fit, ^open, ^out(%start : i64)
  ^open:
    %fd = llvm.call @ot_open_subdir(%files, %no) : (!llvm.ptr,i1) -> i64
    %fd_ok = arith.cmpi sge, %fd, %zero : i64
    cf.cond_br %fd_ok, ^stream, ^open_failed
  ^open_failed:
    %enoent = llvm.mlir.constant(-2 : i64) : i64
    %enotdir = llvm.mlir.constant(-20 : i64) : i64
    %eloop = llvm.mlir.constant(-40 : i64) : i64
    %missing = arith.cmpi eq, %fd, %enoent : i64
    %notdir = arith.cmpi eq, %fd, %enotdir : i64
    %link = arith.cmpi eq, %fd, %eloop : i64
    %skip1 = arith.ori %missing, %notdir : i1
    %skip = arith.ori %skip1, %link : i1
    %open_rc = arith.select %skip, %start, %fd : i64
    cf.br ^out(%open_rc : i64)
  ^stream:
    %fd32 = arith.trunci %fd : i64 to i32
    %dir = llvm.call @fdopendir(%fd32) : (i32) -> !llvm.ptr
    %failed = llvm.icmp "eq" %dir, %null : !llvm.ptr
    cf.cond_br %failed, ^close_fd, ^init
  ^close_fd:
    %error = llvm.call @oil_fs_errno() : () -> i64
    %c = llvm.call @sys_close(%fd) : (i64) -> i64
    cf.br ^out(%error : i64)
  ^init:
    %info_fd = llvm.call @ot_open_subdir(%info, %yes) : (!llvm.ptr,i1) -> i64
    %full = llvm.alloca %path_cap x i8 : (i64) -> !llvm.ptr
    %origin = llvm.alloca %path_cap x i8 : (i64) -> !llvm.ptr
    %st = llvm.alloca %stat_cap x i8 {alignment = 8 : i64} : (i64) -> !llvm.ptr
    %si = llvm.ptrtoint %st : !llvm.ptr to i64
    %errno_p = llvm.call @__errno_location() : () -> !llvm.ptr
    %nofollow = llvm.mlir.constant(256 : i64) : i64
    %stat_mask = llvm.mlir.constant(513 : i64) : i64
    %has_selected = llvm.icmp "ne" %selected, %null : !llvm.ptr
    cf.br ^loop(%start : i64)
  ^loop(%pos: i64):
    llvm.store %zero32, %errno_p : i32, !llvm.ptr
    %ent = llvm.call @readdir(%dir) : (!llvm.ptr) -> !llvm.ptr
    %done = llvm.icmp "eq" %ent, %null : !llvm.ptr
    cf.cond_br %done, ^loop_end, ^name
  ^loop_end:
    %e = llvm.call @oil_fs_errno() : () -> i64
    %ended = arith.cmpi eq, %e, %zero : i64
    %finished = arith.select %ended, %pos, %e : i64
    cf.br ^close(%finished : i64)
  ^name:
    %np = llvm.getelementptr %ent[19] : (!llvm.ptr) -> !llvm.ptr, i8
    %component = llvm.call @ot_component(%np) : (!llvm.ptr) -> i1
    cf.cond_br %component, ^stat, ^loop(%pos : i64)
  ^stat:
    %ni = llvm.ptrtoint %np : !llvm.ptr to i64
    %r = llvm.call @sys_statx(%fd, %ni, %nofollow, %stat_mask, %si) : (i64,i64,i64,i64,i64) -> i64
    %stat_ok = arith.cmpi eq, %r, %zero : i64
    cf.cond_br %stat_ok, ^paths, ^stat_failed
  ^stat_failed:
    %missing_rc = llvm.mlir.constant(-2 : i64) : i64
    %gone = arith.cmpi eq, %r, %missing_rc : i64
    cf.cond_br %gone, ^loop(%pos : i64), ^close(%r : i64)
  ^paths:
    %fit_full = llvm.call @ot_join(%full, %files, %np) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %fit_full, ^entry, ^loop(%pos : i64)
  ^entry:
    %mode = llvm.call @ot_mode(%st) : (!llvm.ptr) -> i64
    %sp = llvm.getelementptr %st[40] : (!llvm.ptr) -> !llvm.ptr, i8
    %size = llvm.load %sp : !llvm.ptr -> i64
    %read_source = llvm.call @ot_source(%info_fd, %np, %top, %origin) : (i64,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %read_source, ^check_selected, ^no_source
  ^no_source:
    %z = llvm.mlir.constant(0 : i8) : i8
    llvm.store %z, %origin : i8, !llvm.ptr
    cf.br ^check_selected
  ^check_selected:
    cf.cond_br %has_selected, ^compare, ^emit(%no : i1)
  ^compare:
    %cmp = llvm.call @strcmp(%full, %selected) : (!llvm.ptr,!llvm.ptr) -> i32
    %mark = arith.cmpi eq, %cmp, %zero32 : i32
    cf.br ^emit(%mark : i1)
  ^emit(%marked: i1):
    %np2 = llvm.call @ot_row(%out, %cap, %pos, %marked, %mode, %size, %np, %full, %origin) : (i64,i64,i64,i1,i64,i64,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %row_bad = arith.cmpi slt, %np2, %zero : i64
    cf.cond_br %row_bad, ^close(%np2 : i64), ^loop(%np2 : i64)
  ^close(%result: i64):
    %dc = llvm.call @closedir(%dir) : (!llvm.ptr) -> i32
    %has_info = arith.cmpi sge, %info_fd, %zero : i64
    cf.cond_br %has_info, ^close_info, ^close_status(%zero : i64)
  ^close_info:
    %ic = llvm.call @sys_close(%info_fd) : (i64) -> i64
    cf.br ^close_status(%ic : i64)
  ^close_status(%info_status: i64):
    %dir_status = arith.extsi %dc : i32 to i64
    %dir_bad = arith.cmpi slt, %dir_status, %zero : i64
    %close_status = arith.select %dir_bad, %dir_status, %info_status : i64
    %prior_bad = arith.cmpi slt, %result, %zero : i64
    %close_bad = arith.cmpi slt, %close_status, %zero : i64
    %success_status = arith.select %close_bad, %close_status, %result : i64
    %final = arith.select %prior_bad, %result, %success_status : i64
    cf.br ^out(%final : i64)
  ^out(%value: i64):
    llvm.return %value : i64
  }

  llvm.func internal @ot_list(%selected: !llvm.ptr, %out: i64, %cap: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %zero = llvm.mlir.constant(0 : i64) : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %head = llvm.alloca %one x !llvm.ptr : (i64) -> !llvm.ptr
    llvm.store %null, %head : !llvm.ptr, !llvm.ptr
    %r = llvm.call @ot_collect_roots(%head) : (!llvm.ptr) -> i64
    %first = llvm.load %head : !llvm.ptr -> !llvm.ptr
    cf.br ^loop(%first, %r : !llvm.ptr, i64)
  ^loop(%node: !llvm.ptr, %pos: i64):
    %done = llvm.icmp "eq" %node, %null : !llvm.ptr
    cf.cond_br %done, ^out, ^entry
  ^entry:
    %next = llvm.load %node : !llvm.ptr -> !llvm.ptr
    %failed = arith.cmpi slt, %pos, %zero : i64
    cf.cond_br %failed, ^free(%pos : i64), ^emit
  ^emit:
    %rp = llvm.getelementptr %node[8] : (!llvm.ptr) -> !llvm.ptr, i8
    %tp = llvm.getelementptr %node[16] : (!llvm.ptr) -> !llvm.ptr, i8
    %root = llvm.load %rp : !llvm.ptr -> !llvm.ptr
    %top = llvm.load %tp : !llvm.ptr -> !llvm.ptr
    %end = llvm.call @ot_emit_root(%root, %top, %selected, %out, %cap, %pos) : (!llvm.ptr,!llvm.ptr,!llvm.ptr,i64,i64,i64) -> i64
    cf.br ^free(%end : i64)
  ^free(%status: i64):
    llvm.call @free(%node) : (!llvm.ptr) -> ()
    cf.br ^loop(%next, %status : !llvm.ptr, i64)
  ^out:
    llvm.return %pos : i64
  }

  // An aggregate identity consists of the complete root and payload basename.
  // Validate the relevant private directories before applying an edit.
  llvm.func @oil_trash_local_action(%src: !llvm.ptr, %dst: !llvm.ptr, %delete: i1) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %cwd = llvm.mlir.constant(-100 : i64) : i64
    %missing = llvm.mlir.constant(-2 : i64) : i64
    %long = llvm.mlir.constant(-36 : i64) : i64
    %invalid = llvm.mlir.constant(-22 : i64) : i64
    %cap = llvm.mlir.constant(4096 : i64) : i64
    %max_name = llvm.mlir.constant(266 : i64) : i64
    %six = llvm.mlir.constant(6 : i64) : i64
    %sixteen = llvm.mlir.constant(16 : i64) : i64
    %slash = llvm.mlir.constant(47 : i32) : i32
    %z32 = llvm.mlir.constant(0 : i32) : i32
    %no = llvm.mlir.constant(false) : i1
    %yes = llvm.mlir.constant(true) : i1
    %null = llvm.mlir.zero : !llvm.ptr
    %abs = llvm.call @ot_absolute(%src) : (!llvm.ptr) -> i1
    cf.cond_br %abs, ^parse, ^out(%invalid : i64)
  ^parse:
    %sep = llvm.call @strrchr(%src, %slash) : (!llvm.ptr,i32) -> !llvm.ptr
    %si = llvm.ptrtoint %src : !llvm.ptr to i64
    %sepi = llvm.ptrtoint %sep : !llvm.ptr to i64
    %off = arith.subi %sepi, %si : i64
    %root_n = arith.subi %off, %six : i64
    %has_root = arith.cmpi ugt, %off, %six : i64
    %fit = arith.cmpi ult, %off, %cap : i64
    %plausible = arith.andi %has_root, %fit : i1
    cf.cond_br %plausible, ^components, ^out(%invalid : i64)
  ^components:
    %suffix = llvm.mlir.addressof @ot_files_suffix : !llvm.ptr
    %start = llvm.getelementptr %src[%root_n] : (!llvm.ptr,i64) -> !llvm.ptr, i8
    %sc = llvm.call @strncmp(%start, %suffix, %six) : (!llvm.ptr,!llvm.ptr,i64) -> i32
    %same = arith.cmpi eq, %sc, %z32 : i32
    %name = llvm.getelementptr %sep[1] : (!llvm.ptr) -> !llvm.ptr, i8
    %component = llvm.call @ot_component(%name) : (!llvm.ptr) -> i1
    %valid = arith.andi %same, %component : i1
    cf.cond_br %valid, ^paths, ^out(%invalid : i64)
  ^paths:
    %root = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %files = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %info = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %ri = llvm.ptrtoint %root : !llvm.ptr to i64
    %fi = llvm.ptrtoint %files : !llvm.ptr to i64
    %r_cp = llvm.call @copy_bytes(%ri, %si, %root_n) : (i64,i64,i64) -> i64
    %r_end = llvm.call @store_byte(%ri, %root_n, %zero) : (i64,i64,i64) -> i64
    %f_cp = llvm.call @copy_bytes(%fi, %si, %off) : (i64,i64,i64) -> i64
    %f_end = llvm.call @store_byte(%fi, %off, %zero) : (i64,i64,i64) -> i64
    %is_root = llvm.call @ot_dir(%root, %no) : (!llvm.ptr,i1) -> i64
    %root_ok = arith.cmpi eq, %is_root, %zero : i64
    cf.cond_br %root_ok, ^check_files, ^out(%is_root : i64)
  ^check_files:
    %is_files = llvm.call @ot_dir(%files, %no) : (!llvm.ptr,i1) -> i64
    %files_ok = arith.cmpi eq, %is_files, %zero : i64
    cf.cond_br %files_ok, ^check_operation, ^out(%is_files : i64)
  ^check_operation:
    %dst_i = llvm.ptrtoint %dst : !llvm.ptr to i64
    %prefix = llvm.mlir.addressof @ot_view_prefix : !llvm.ptr
    cf.cond_br %delete, ^prepare_info(%no : i1), ^destination
  ^destination:
    %none = llvm.icmp "eq" %dst, %null : !llvm.ptr
    cf.cond_br %none, ^out(%invalid : i64), ^destination_kind
  ^destination_kind:
    %cr = llvm.call @strncmp(%dst, %prefix, %sixteen) : (!llvm.ptr,!llvm.ptr,i64) -> i32
    %in_view = arith.cmpi eq, %cr, %z32 : i32
    cf.br ^prepare_info(%in_view : i1)
  ^prepare_info(%rename_in_view: i1):
    %info_part = llvm.mlir.addressof @s_info_name : !llvm.ptr
    %ij = llvm.call @ot_join(%info, %root, %info_part) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i1
    cf.cond_br %ij, ^open_info, ^out(%long : i64)
  ^open_info:
    %fd = llvm.call @ot_open_subdir(%info, %yes) : (!llvm.ptr,i1) -> i64
    %opened = arith.cmpi sge, %fd, %zero : i64
    %absent = arith.cmpi eq, %fd, %missing : i64
    %allow_missing = arith.xori %rename_in_view, %yes : i1
    %allow = arith.andi %allow_missing, %absent : i1
    %info_ok = arith.ori %allow, %opened : i1
    cf.cond_br %info_ok, ^info_name, ^out(%fd : i64)
  ^info_name:
    %info_file = llvm.alloca %max_name x i8 : (i64) -> !llvm.ptr
    %info_i = llvm.ptrtoint %info_file : !llvm.ptr to i64
    %fmt = llvm.mlir.addressof @ot_info_name_fmt : !llvm.ptr
    %m = llvm.call @snprintf(%info_file, %max_name, %fmt, %name) vararg(!llvm.func<i32 (ptr,i64,ptr,...)>) : (!llvm.ptr,i64,!llvm.ptr,!llvm.ptr) -> i32
    %ml = arith.extsi %m : i32 to i64
    %fits = arith.cmpi ult, %ml, %max_name : i64
    cf.cond_br %fits, ^act, ^close(%long : i64)
  ^act:
    cf.cond_br %delete, ^remove, ^move_kind
  ^remove:
    %removed = llvm.call @oil_remove_tree(%si) : (i64) -> i64
    cf.br ^check_remove_info(%removed : i64)
  ^move_kind:
    cf.cond_br %rename_in_view, ^rename_prepare, ^move
  ^move:
    %published = llvm.alloca %one x i1 : (i64) -> !llvm.ptr
    %moved = llvm.call @oil_fs_move(%si, %dst_i, %published) : (i64,i64,!llvm.ptr) -> i64
    cf.br ^check_remove_info(%moved : i64)
  ^check_remove_info(%prior: i64):
    %ok = arith.cmpi eq, %prior, %zero : i64
    %remove_info = arith.andi %ok, %opened : i1
    cf.cond_br %remove_info, ^remove_info, ^close(%prior : i64)
  ^remove_info:
    %unlink = llvm.call @sys_unlinkat(%fd, %info_i, %zero) : (i64,i64,i64) -> i64
    %gone = arith.cmpi eq, %unlink, %missing : i64
    %delete_result = arith.select %gone, %zero, %unlink : i64
    cf.br ^close(%delete_result : i64)
  ^rename_prepare:
    %part = llvm.getelementptr %dst[16] : (!llvm.ptr) -> !llvm.ptr, i8
    %new_name = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %trimmed = llvm.call @ot_trim_copy(%part, %new_name) : (!llvm.ptr,!llvm.ptr) -> i64
    %trim_bad = arith.cmpi slt, %trimmed, %zero : i64
    cf.cond_br %trim_bad, ^close(%trimmed : i64), ^new_component
  ^new_component:
    %name_ok = llvm.call @ot_component(%new_name) : (!llvm.ptr) -> i1
    cf.cond_br %name_ok, ^new_paths, ^close(%invalid : i64)
  ^new_paths:
    %dest = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %new_meta = llvm.alloca %max_name x i8 : (i64) -> !llvm.ptr
    %dj = llvm.call @ot_join(%dest, %files, %new_name) : (!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i1
    %nf = llvm.call @snprintf(%new_meta, %max_name, %fmt, %new_name) vararg(!llvm.func<i32 (ptr,i64,ptr,...)>) : (!llvm.ptr,i64,!llvm.ptr,!llvm.ptr) -> i32
    %nfl = arith.extsi %nf : i32 to i64
    %meta_fits = arith.cmpi ult, %nfl, %max_name : i64
    %new_fit = arith.andi %meta_fits, %dj : i1
    cf.cond_br %new_fit, ^rename, ^close(%long : i64)
  ^rename:
    %dest_i = llvm.ptrtoint %dest : !llvm.ptr to i64
    %new_meta_i = llvm.ptrtoint %new_meta : !llvm.ptr to i64
    %rr = llvm.call @sys_renameat2(%cwd, %si, %cwd, %dest_i, %one) : (i64,i64,i64,i64,i64) -> i64
    %did_rename = arith.cmpi eq, %rr, %zero : i64
    cf.cond_br %did_rename, ^rename_info, ^close(%rr : i64)
  ^rename_info:
    %ir = llvm.call @sys_renameat2(%fd, %info_i, %fd, %new_meta_i, %one) : (i64,i64,i64,i64,i64) -> i64
    %meta_ok = arith.cmpi eq, %ir, %zero : i64
    cf.cond_br %meta_ok, ^close(%zero : i64), ^rollback
  ^rollback:
    %back = llvm.call @sys_renameat2(%cwd, %dest_i, %cwd, %si, %one) : (i64,i64,i64,i64,i64) -> i64
    %rolled_back = arith.cmpi eq, %back, %zero : i64
    %error = arith.select %rolled_back, %ir, %back : i64
    cf.br ^close(%error : i64)
  ^close(%prior_result: i64):
    cf.cond_br %opened, ^close_fd, ^out(%prior_result : i64)
  ^close_fd:
    %c = llvm.call @sys_close(%fd) : (i64) -> i64
    %prior_bad = arith.cmpi slt, %prior_result, %zero : i64
    %final = arith.select %prior_bad, %prior_result, %c : i64
    cf.br ^out(%final : i64)
  ^out(%rc: i64):
    llvm.return %rc : i64
  }

  llvm.func internal @ot_path(%path: !llvm.ptr, %out: i64, %cap: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %path_cap = llvm.mlir.constant(4096 : i64) : i64
    %long = llvm.mlir.constant(-36 : i64) : i64
    %no = llvm.mlir.constant(false) : i1
    %null = llvm.mlir.zero : !llvm.ptr
    %src = llvm.alloca %path_cap x i8 : (i64) -> !llvm.ptr
    %n = llvm.call @ot_trim_copy(%path, %src) : (!llvm.ptr,!llvm.ptr) -> i64
    %bad = arith.cmpi slt, %n, %zero : i64
    cf.cond_br %bad, ^out(%n : i64), ^locate
  ^locate:
    %files = llvm.alloca %path_cap x i8 : (i64) -> !llvm.ptr
    %info = llvm.alloca %path_cap x i8 : (i64) -> !llvm.ptr
    %r = llvm.call @ot_location(%src, %no, %files, %info, %null) : (!llvm.ptr,i1,!llvm.ptr,!llvm.ptr,!llvm.ptr) -> i64
    %failed = arith.cmpi slt, %r, %zero : i64
    cf.cond_br %failed, ^out(%r : i64), ^measure
  ^measure:
    %fi = llvm.ptrtoint %files : !llvm.ptr to i64
    %len = llvm.call @strlen(%fi) : (i64) -> i64
    %end = arith.addi %len, %one : i64
    %fits_out = arith.cmpi ult, %end, %cap : i64
    %fits_path = arith.cmpi ult, %end, %path_cap : i64
    %fits = arith.andi %fits_out, %fits_path : i1
    cf.cond_br %fits, ^copy, ^out(%long : i64)
  ^copy:
    %slash = llvm.mlir.constant(47 : i64) : i64
    %cp = llvm.call @copy_bytes(%out, %fi, %len) : (i64,i64,i64) -> i64
    %add = llvm.call @store_byte(%out, %len, %slash) : (i64,i64,i64) -> i64
    %nul = llvm.call @store_byte(%out, %end, %zero) : (i64,i64,i64) -> i64
    cf.br ^out(%end : i64)
  ^out(%res: i64):
    llvm.return %res : i64
  }

  llvm.func @oil_trash_capture(%op: i64, %url: i64, %arg: i64, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    llvm.store %zero, %lenp : i64, !llvm.ptr
    %verb = llvm.inttoptr %op : i64 to !llvm.ptr
    %path = llvm.inttoptr %url : i64 to !llvm.ptr
    %list_op = llvm.mlir.addressof @s_op_trash_list : !llvm.ptr
    %list = llvm.icmp "eq" %verb, %list_op : !llvm.ptr
    cf.cond_br %list, ^list, ^check_scheme
  ^list:
    %lr = llvm.call @ot_list(%path, %out, %cap) : (!llvm.ptr,i64,i64) -> i64
    cf.br ^finish(%lr : i64)
  ^check_scheme:
    %scheme = llvm.call @remote_is(%url) : (i64) -> i64
    %remote = arith.cmpi ne, %scheme, %zero : i64
    cf.cond_br %remote, ^remote, ^check_path
  ^remote:
    %rr = llvm.call @oil_trash_remote_capture(%op, %url, %arg, %out, %cap, %lenp) : (i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    llvm.return %rr : i64
  ^check_path:
    %path_op = llvm.mlir.addressof @s_op_trash_path : !llvm.ptr
    %is_path = llvm.icmp "eq" %verb, %path_op : !llvm.ptr
    cf.cond_br %is_path, ^path, ^check_put
  ^path:
    %pr = llvm.call @ot_path(%path, %out, %cap) : (!llvm.ptr,i64,i64) -> i64
    cf.br ^finish(%pr : i64)
  ^check_put:
    %put_op = llvm.mlir.addressof @s_op_trash_put : !llvm.ptr
    %put = llvm.icmp "eq" %verb, %put_op : !llvm.ptr
    cf.cond_br %put, ^put, ^invalid
  ^put:
    %r = llvm.call @ot_put(%path) : (!llvm.ptr) -> i64
    cf.br ^finish(%r : i64)
  ^invalid:
    %bad = llvm.mlir.constant(-22 : i64) : i64
    llvm.return %bad : i64
  ^finish(%result: i64):
    %failed = arith.cmpi slt, %result, %zero : i64
    cf.cond_br %failed, ^error, ^save
  ^error:
    llvm.return %result : i64
  ^save:
    llvm.store %result, %lenp : i64, !llvm.ptr
    llvm.return %zero : i64
  }
