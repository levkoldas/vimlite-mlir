  llvm.func @mkdtemp(!llvm.ptr) -> !llvm.ptr
  llvm.func @realpath(!llvm.ptr, !llvm.ptr) -> !llvm.ptr
  llvm.func @strncmp(!llvm.ptr, !llvm.ptr, i64) -> i32
  llvm.func @__errno_location() -> !llvm.ptr

  llvm.mlir.global internal constant @oil_fs_stage_fmt("%.*s.oil-copy-XXXXXX\00") : !llvm.array<21 x i8>
  llvm.mlir.global internal constant @oil_fs_payload("payload\00") : !llvm.array<8 x i8>

  llvm.func @oil_fs_errno() -> i64 {
    %p = llvm.call @__errno_location() : () -> !llvm.ptr
    %n = llvm.load %p : !llvm.ptr -> i32
    %v = arith.extsi %n : i32 to i64
    %z = llvm.mlir.constant(0 : i64) : i64
    %r = arith.subi %z, %v : i64
    llvm.return %r : i64
  }

  llvm.func @oil_fs_fchmod(%fd: i64, %mode: i64) -> i64 {
    %nr = llvm.mlir.constant(91 : i64) : i64
    %r = vl.syscall %nr(%fd, %mode) : i64
    llvm.return %r : i64
  }

  llvm.func @oil_fs_chmod_nofollow(%fd: i64, %path: i64, %mode: i64) -> i64 {
    %nr = llvm.mlir.constant(452 : i64) : i64
    %nofollow = llvm.mlir.constant(256 : i64) : i64
    %r = vl.syscall %nr(%fd, %path, %mode, %nofollow) : i64
    llvm.return %r : i64
  }

  // Return the path length without trailing separators, but retain the root slash.
  llvm.func @oil_fs_trim_len(%p: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %len = llvm.call @strlen(%p) : (i64) -> i64
    cf.br ^check(%len : i64)
  ^check(%n: i64):
    %root = arith.cmpi ule, %n, %one : i64
    cf.cond_br %root, ^out, ^peek
  ^peek:
    %prev = arith.subi %n, %one : i64
    %b = llvm.call @load_byte(%p, %prev) : (i64,i64) -> i64
    %is_slash = arith.cmpi eq, %b, %slash : i64
    cf.cond_br %is_slash, ^check(%prev : i64), ^out
  ^out:
    llvm.return %n : i64
  }

  llvm.func @oil_fs_private_remove(%path: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %policy = llvm.mlir.constant(2 : i64) : i64
    %cwd = llvm.mlir.constant(-100 : i64) : i64
    %r = llvm.call @oil_walk_tree(%cwd, %path, %cwd, %zero, %zero, %zero, %zero, %policy) : (i64,i64,i64,i64,i64,i64,i64,i64) -> i64
    llvm.return %r : i64
  }

  // The temporary name is on the destination filesystem, never an exposed partial copy.
  llvm.func @oil_fs_stage(%dst: !llvm.ptr, %stage: !llvm.ptr, %cap: i64) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %slash = llvm.mlir.constant(47 : i32) : i32
    %null = llvm.mlir.zero : !llvm.ptr
    %sep = llvm.call @strrchr(%dst, %slash) : (!llvm.ptr,i32) -> !llvm.ptr
    %relative = llvm.icmp "eq" %sep, %null : !llvm.ptr
    %si = llvm.ptrtoint %sep : !llvm.ptr to i64
    %di = llvm.ptrtoint %dst : !llvm.ptr to i64
    %off = arith.subi %si, %di : i64
    %prefix = arith.addi %off, %one : i64
    %len = arith.select %relative, %zero, %prefix : i64
    %prec = arith.trunci %len : i64 to i32
    %fmt = llvm.mlir.addressof @oil_fs_stage_fmt : !llvm.ptr
    %n = llvm.call @snprintf(%stage, %cap, %fmt, %prec, %dst) vararg(!llvm.func<i32 (ptr,i64,ptr,...)>) : (!llvm.ptr,i64,!llvm.ptr,i32,!llvm.ptr) -> i32
    %nn = arith.extsi %n : i32 to i64
    %bad = arith.cmpi uge, %nn, %cap : i64
    cf.cond_br %bad, ^toolong, ^create
  ^toolong:
    %long = llvm.mlir.constant(-36 : i64) : i64
    llvm.return %long : i64
  ^create:
    %ret = llvm.call @mkdtemp(%stage) : (!llvm.ptr) -> !llvm.ptr
    %failed = llvm.icmp "eq" %ret, %null : !llvm.ptr
    cf.cond_br %failed, ^error, ^ready
  ^error:
    %err = llvm.call @oil_fs_errno() : () -> i64
    llvm.return %err : i64
  ^ready:
    %cwd = llvm.mlir.constant(-100 : i64) : i64
    %mode = llvm.mlir.constant(448 : i64) : i64
    %si2 = llvm.ptrtoint %stage : !llvm.ptr to i64
    %mode_rc = llvm.call @oil_fs_chmod_nofollow(%cwd, %si2, %mode) : (i64,i64,i64) -> i64
    %bad_mode = arith.cmpi slt, %mode_rc, %zero : i64
    cf.cond_br %bad_mode, ^discard, ^out
  ^discard:
    %rmdir = llvm.mlir.constant(512 : i64) : i64
    %removed = llvm.call @sys_unlinkat(%cwd, %si2, %rmdir) : (i64,i64,i64) -> i64
    cf.br ^out
  ^out:
    llvm.return %mode_rc : i64
  }

  llvm.func @oil_fs_copy(%source: i64, %destination: i64) -> i64 {
    %one = llvm.mlir.constant(1 : i64) : i64
    %installed = llvm.alloca %one x i1 : (i64) -> !llvm.ptr
    %r = llvm.call @oil_fs_copy_staged(%source, %destination, %installed) : (i64,i64,!llvm.ptr) -> i64
    llvm.return %r : i64
  }

  llvm.func internal @oil_fs_copy_staged(%source: i64, %destination: i64, %installed: !llvm.ptr) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %size = llvm.mlir.constant(4096 : i64) : i64
    %cwd = llvm.mlir.constant(-100 : i64) : i64
    %nofollow = llvm.mlir.constant(256 : i64) : i64
    %missing = llvm.mlir.constant(-2 : i64) : i64
    %invalid = llvm.mlir.constant(-22 : i64) : i64
    %no = llvm.mlir.constant(false) : i1
    %yes = llvm.mlir.constant(true) : i1
    llvm.store %no, %installed : i1, !llvm.ptr
    %long = llvm.mlir.constant(-36 : i64) : i64
    %name_len = llvm.call @oil_fs_trim_len(%destination) : (i64) -> i64
    %bad_name = arith.cmpi eq, %name_len, %zero : i64
    %too_long = arith.cmpi uge, %name_len, %size : i64
    cf.cond_br %too_long, ^out(%long : i64), ^name
  ^name:
    cf.cond_br %bad_name, ^out(%invalid : i64), ^source_name
  ^source_name:
    %src_len = llvm.call @oil_fs_trim_len(%source) : (i64) -> i64
    %src_too_long = arith.cmpi uge, %src_len, %size : i64
    cf.cond_br %src_too_long, ^out(%long : i64), ^source_end
  ^source_end:
    %end_byte = llvm.call @load_byte(%source, %src_len) : (i64,i64) -> i64
    %src_raw = arith.cmpi eq, %end_byte, %zero : i64
    cf.cond_br %src_raw, ^source_stat(%source : i64), ^trim_source
  ^trim_source:
    %sbuf = llvm.alloca %size x i8 : (i64) -> !llvm.ptr
    %sbuf_i = llvm.ptrtoint %sbuf : !llvm.ptr to i64
    %copy_src = llvm.call @memcpy(%sbuf_i, %source, %src_len) : (i64,i64,i64) -> i64
    %src_nul = llvm.call @store_byte(%sbuf_i, %src_len, %zero) : (i64,i64,i64) -> i64
    cf.br ^source_stat(%sbuf_i : i64)
  ^source_stat(%src: i64):
    %statp = llvm.mlir.addressof @g_oil_statx : !llvm.ptr
    %st = llvm.load %statp : !llvm.ptr -> i64
    %r = llvm.call @sys_statx(%cwd, %src, %nofollow, %one, %st) : (i64,i64,i64,i64,i64) -> i64
    %bad = arith.cmpi slt, %r, %zero : i64
    cf.cond_br %bad, ^out(%r : i64), ^classify
  ^classify:
    %mode_off = llvm.mlir.constant(28 : i64) : i64
    %at = arith.addi %st, %mode_off : i64
    %mode = llvm.call @ld16(%at) : (i64) -> i64
    %mask = llvm.mlir.constant(61440 : i64) : i64
    %dir = llvm.mlir.constant(16384 : i64) : i64
    %type = arith.andi %mode, %mask : i64
    %directory = arith.cmpi eq, %type, %dir : i64
    %source_valid = arith.ori %src_raw, %directory : i1
    cf.cond_br %source_valid, ^destination_end, ^out(%invalid : i64)
  ^destination_end:
    %next_byte = llvm.call @load_byte(%destination, %name_len) : (i64,i64) -> i64
    %raw = arith.cmpi eq, %next_byte, %zero : i64
    cf.cond_br %raw, ^check_dest(%destination : i64), ^trim_check
  ^trim_check:
    cf.cond_br %directory, ^trim, ^out(%invalid : i64)
  ^trim:
    %tmp = llvm.alloca %size x i8 : (i64) -> !llvm.ptr
    %ti = llvm.ptrtoint %tmp : !llvm.ptr to i64
    %cp = llvm.call @memcpy(%ti, %destination, %name_len) : (i64,i64,i64) -> i64
    %nul = llvm.call @store_byte(%ti, %name_len, %zero) : (i64,i64,i64) -> i64
    cf.br ^check_dest(%ti : i64)
  ^check_dest(%dst: i64):
    %ds = llvm.call @sys_statx(%cwd, %dst, %nofollow, %one, %st) : (i64,i64,i64,i64,i64) -> i64
    %absent = arith.cmpi eq, %ds, %missing : i64
    %exists = llvm.mlir.constant(-17 : i64) : i64
    %status = arith.select %absent, %zero, %ds : i64
    %present = arith.cmpi eq, %status, %zero : i64
    %other = arith.select %present, %exists, %ds : i64
    cf.cond_br %absent, ^stage, ^out(%other : i64)
  ^stage:
    %tmp2 = llvm.alloca %size x i8 : (i64) -> !llvm.ptr
    %di = llvm.inttoptr %dst : i64 to !llvm.ptr
    %s = llvm.call @oil_fs_stage(%di, %tmp2, %size) : (!llvm.ptr,!llvm.ptr,i64) -> i64
    %stage_bad = arith.cmpi slt, %s, %zero : i64
    cf.cond_br %stage_bad, ^out(%s : i64), ^stage_ready
  ^stage_ready:
    %stage_i = llvm.ptrtoint %tmp2 : !llvm.ptr to i64
    %rmdir = llvm.mlir.constant(512 : i64) : i64
    // O_PATH | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC
    %stage_flags = llvm.mlir.constant(2818048 : i64) : i64
    %stage_fd = llvm.call @sys_openat(%cwd, %stage_i, %stage_flags, %zero) : (i64,i64,i64,i64) -> i64
    %open_bad = arith.cmpi slt, %stage_fd, %zero : i64
    cf.cond_br %open_bad, ^drop_stage(%stage_fd : i64), ^copy
  ^copy:
    // The wrapper stays private even after the payload gets its final mode.
    %pn = llvm.mlir.addressof @oil_fs_payload : !llvm.ptr
    %payload = llvm.ptrtoint %pn : !llvm.ptr to i64
    %copied = llvm.call @oil_walk_tree(%cwd, %src, %stage_fd, %payload, %zero, %zero, %zero, %zero) : (i64,i64,i64,i64,i64,i64,i64,i64) -> i64
    %failed = arith.cmpi slt, %copied, %zero : i64
    cf.cond_br %failed, ^discard_payload(%copied : i64), ^check_mode
  ^check_mode:
    %deferred = arith.cmpi sgt, %copied, %zero : i64
    %no_fd = llvm.mlir.constant(-1 : i64) : i64
    cf.cond_br %deferred, ^open_payload, ^publish(%no_fd : i64)
  ^open_payload:
    // O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC
    %payload_flags = llvm.mlir.constant(720896 : i64) : i64
    %fd = llvm.call @sys_openat(%stage_fd, %payload, %payload_flags, %zero) : (i64,i64,i64,i64) -> i64
    %fd_bad = arith.cmpi slt, %fd, %zero : i64
    cf.cond_br %fd_bad, ^discard_payload(%fd : i64), ^publish(%fd : i64)
  ^publish(%payload_fd: i64):
    %m = llvm.call @sys_renameat2(%stage_fd, %payload, %cwd, %dst, %one) : (i64,i64,i64,i64,i64) -> i64
    %success = arith.cmpi eq, %m, %zero : i64
    cf.cond_br %success, ^published, ^publish_failed
  ^publish_failed:
    cf.cond_br %deferred, ^close_payload(%m : i64), ^discard_payload(%m : i64)
  ^published:
    llvm.store %yes, %installed : i1, !llvm.ptr
    cf.cond_br %deferred, ^set_mode, ^close_stage(%zero : i64)
  ^set_mode:
    %mode_to_apply = arith.subi %copied, %one : i64
    %applied = llvm.call @oil_fs_fchmod(%payload_fd, %mode_to_apply) : (i64,i64) -> i64
    cf.br ^close_payload(%applied : i64)
  ^close_payload(%payload_result: i64):
    %payload_close = llvm.call @sys_close(%payload_fd) : (i64) -> i64
    %payload_status = arith.minsi %payload_result, %payload_close : i64
    cf.cond_br %success, ^close_stage(%payload_status : i64), ^discard_payload(%payload_status : i64)
  ^discard_payload(%prior: i64):
    %private = llvm.mlir.constant(2 : i64) : i64
    %drop = llvm.call @oil_walk_tree(%stage_fd, %payload, %cwd, %zero, %zero, %zero, %zero, %private) : (i64,i64,i64,i64,i64,i64,i64,i64) -> i64
    cf.br ^close_stage(%prior : i64)
  ^close_stage(%result: i64):
    %c = llvm.call @sys_close(%stage_fd) : (i64) -> i64
    %had_error = arith.cmpi slt, %result, %zero : i64
    %closed = arith.select %had_error, %result, %c : i64
    cf.br ^drop_stage(%closed : i64)
  ^drop_stage(%status_before_drop: i64):
    %removed = llvm.call @sys_unlinkat(%cwd, %stage_i, %rmdir) : (i64,i64,i64) -> i64
    %prior_failed = arith.cmpi slt, %status_before_drop, %zero : i64
    %rc = arith.select %prior_failed, %status_before_drop, %removed : i64
    cf.br ^out(%rc : i64)
  ^out(%status_out: i64):
    llvm.return %status_out : i64
  }

  // Publication and source removal are separate: a failed removal may leave a
  // partial source, so callers must retain the complete destination on failure.
  llvm.func @oil_fs_move(%src: i64, %dst: i64, %installed: !llvm.ptr) -> i64 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %cwd = llvm.mlir.constant(-100 : i64) : i64
    %exdev = llvm.mlir.constant(-18 : i64) : i64
    %no = llvm.mlir.constant(false) : i1
    %yes = llvm.mlir.constant(true) : i1
    llvm.store %no, %installed : i1, !llvm.ptr
    %r = llvm.call @sys_renameat2(%cwd, %src, %cwd, %dst, %one) : (i64,i64,i64,i64,i64) -> i64
    %ok = arith.cmpi eq, %r, %zero : i64
    cf.cond_br %ok, ^renamed, ^fallback
  ^renamed:
    llvm.store %yes, %installed : i1, !llvm.ptr
    llvm.return %zero : i64
  ^fallback:
    %cross = arith.cmpi eq, %r, %exdev : i64
    cf.cond_br %cross, ^copy, ^out(%r : i64)
  ^copy:
    %c = llvm.call @oil_fs_copy_staged(%src, %dst, %installed) : (i64,i64,!llvm.ptr) -> i64
    %copied = arith.cmpi eq, %c, %zero : i64
    cf.cond_br %copied, ^remove, ^out(%c : i64)
  ^remove:
    %d = llvm.call @oil_remove_tree(%src) : (i64) -> i64
    cf.br ^out(%d : i64)
  ^out(%rc: i64):
    llvm.return %rc : i64
  }

