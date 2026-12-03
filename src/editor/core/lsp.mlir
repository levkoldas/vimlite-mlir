  llvm.func @u64str(%val: i64, %dst: i64) -> i64 {
  %k1 = llvm.mlir.constant(0 : i64) : i64
  %k2 = llvm.mlir.constant(10 : i64) : i64
  cf.br ^digits(%val, %k1 : i64, i64)
^digits(%v: i64, %n: i64):
  %t3 = arith.remui %v, %k2 : i64
  %k4 = llvm.mlir.constant(48 : i64) : i64
  %t5 = arith.addi %t3, %k4 : i64
  %t6 = llvm.call @store_byte(%dst, %n, %t5) : (i64, i64, i64) -> i64
  %t7 = arith.divui %v, %k2 : i64
  %t8 = arith.cmpi ne, %t7, %k1 : i64
  %k9 = llvm.mlir.constant(1 : i64) : i64
  %t10 = arith.addi %n, %k9 : i64
  cf.cond_br %t8, ^digits(%t7, %t10 : i64, i64), ^reverse(%n : i64)
^reverse(%last: i64):
  cf.br ^swap(%k1, %last : i64, i64)
^swap(%i: i64, %j: i64):
  %t11 = arith.cmpi uge, %i, %j : i64
  cf.cond_br %t11, ^out, ^body
^body:
  %t12 = llvm.call @load_byte(%dst, %i) : (i64, i64) -> i64
  %t13 = llvm.call @load_byte(%dst, %j) : (i64, i64) -> i64
  %t14 = llvm.call @store_byte(%dst, %i, %t13) : (i64, i64, i64) -> i64
  %t15 = llvm.call @store_byte(%dst, %j, %t12) : (i64, i64, i64) -> i64
  %k16 = llvm.mlir.constant(1 : i64) : i64
  %t17 = arith.addi %i, %k16 : i64
  %k18 = llvm.mlir.constant(1 : i64) : i64
  %t19 = arith.subi %j, %k18 : i64
  cf.br ^swap(%t17, %t19 : i64, i64)
^out:
  %k20 = llvm.mlir.constant(1 : i64) : i64
  %t21 = arith.addi %last, %k20 : i64
  llvm.return %t21 : i64
  }

  // The main thread owns the reusable outbound queue.
  llvm.mlir.global internal @g_lsp_pending_buf(0 : i64) : i64
  llvm.mlir.global internal @g_lsp_pending_cap(0 : i64) : i64
  llvm.mlir.global internal @g_lsp_pending_pos(0 : i64) : i64
  llvm.mlir.global internal @g_lsp_pending_len(0 : i64) : i64
  llvm.mlir.global internal @g_lsp_ready(false) : i1

  llvm.func internal @lsp_close_input() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %closed = llvm.mlir.constant(-1 : i64) : i64
    %fdp = llvm.mlir.addressof @g_lsp_in : !llvm.ptr
    %posp = llvm.mlir.addressof @g_lsp_pending_pos : !llvm.ptr
    %lenp = llvm.mlir.addressof @g_lsp_pending_len : !llvm.ptr
    %sbp = llvm.mlir.addressof @g_lsp_synced_buf : !llvm.ptr
    %svp = llvm.mlir.addressof @g_lsp_synced_ver : !llvm.ptr
    %fd = llvm.load %fdp : !llvm.ptr -> i64
    llvm.store %closed, %fdp : i64, !llvm.ptr
    llvm.store %z, %posp : i64, !llvm.ptr
    llvm.store %z, %lenp : i64, !llvm.ptr
    llvm.store %closed, %sbp : i64, !llvm.ptr
    llvm.store %closed, %svp : i64, !llvm.ptr
    %input_len = llvm.mlir.addressof @g_lsp_buf_len : !llvm.ptr
    llvm.store %z, %input_len : i64, !llvm.ptr
    llvm.call @rpc_reset() : () -> ()
    %ready = llvm.mlir.addressof @g_lsp_ready : !llvm.ptr
    %not_ready = arith.constant false
    llvm.store %not_ready, %ready : i1, !llvm.ptr
    %outp = llvm.mlir.addressof @g_rpc_out : !llvm.ptr
    %out = llvm.load %outp : !llvm.ptr -> i64
    llvm.store %closed, %outp : i64, !llvm.ptr
    %output_open = arith.cmpi sge, %out, %z : i64
    cf.cond_br %output_open, ^close_output, ^input
  ^close_output:
    %close_out = llvm.call @sys_close(%out) : (i64) -> i64
    cf.br ^input
  ^input:
    %open = arith.cmpi sge, %fd, %z : i64
    cf.cond_br %open, ^close, ^out(%z : i64)
  ^close:
    %rc = llvm.call @sys_close(%fd) : (i64) -> i64
    cf.br ^out(%rc : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }

  // Advance the stream without waiting for the server. Return 0 when drained,
  // 1 when more bytes are queued, or a negative result on transport failure.
  llvm.func @lsp_flush_pending() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %posp = llvm.mlir.addressof @g_lsp_pending_pos : !llvm.ptr
    %lenp = llvm.mlir.addressof @g_lsp_pending_len : !llvm.ptr
    %len = llvm.load %lenp : !llvm.ptr -> i64
    %empty = arith.cmpi eq, %len, %z : i64
    cf.cond_br %empty, ^out(%z : i64), ^send
  ^send:
    %fdp = llvm.mlir.addressof @g_lsp_in : !llvm.ptr
    %bufp = llvm.mlir.addressof @g_lsp_pending_buf : !llvm.ptr
    %fd = llvm.load %fdp : !llvm.ptr -> i64
    %buf = llvm.load %bufp : !llvm.ptr -> i64
    %pos = llvm.load %posp : !llvm.ptr -> i64
    %addr = arith.addi %buf, %pos : i64
    %remain = arith.subi %len, %pos : i64
    %sendto = llvm.mlir.constant(44 : i64) : i64
    %nosignal = llvm.mlir.constant(16384 : i64) : i64
    %n = vl.syscall %sendto(%fd, %addr, %remain, %nosignal, %z, %z) : i64
    %progress = arith.cmpi sgt, %n, %z : i64
    cf.cond_br %progress, ^advance, ^check
  ^advance:
    %next = arith.addi %pos, %n : i64
    %done = arith.cmpi eq, %next, %len : i64
    cf.cond_br %done, ^clear, ^save
  ^save:
    llvm.store %next, %posp : i64, !llvm.ptr
    cf.br ^out(%one : i64)
  ^clear:
    llvm.store %z, %posp : i64, !llvm.ptr
    llvm.store %z, %lenp : i64, !llvm.ptr
    cf.br ^out(%z : i64)
  ^check:
    %eagain = llvm.mlir.constant(-11 : i64) : i64
    %eintr = llvm.mlir.constant(-4 : i64) : i64
    %full = arith.cmpi eq, %n, %eagain : i64
    %interrupted = arith.cmpi eq, %n, %eintr : i64
    %retry = arith.ori %full, %interrupted : i1
    cf.cond_br %retry, ^out(%one : i64), ^failed
  ^failed:
    // Never append another frame to a stream that failed mid-write.
    %close = llvm.call @lsp_close_input() : () -> i64
    %eio = llvm.mlir.constant(-5 : i64) : i64
    %no_progress = arith.cmpi eq, %n, %z : i64
    %error = arith.select %no_progress, %eio, %n : i64
    cf.br ^out(%error : i64)
  ^out(%result: i64):
    llvm.return %result : i64
  }
  // Encode the local path separately from the URI scheme.
  llvm.func internal @lsp_write_file_uri(%dst: i64, %path: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %prefix_len = llvm.mlir.constant(7 : i64) : i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %path_cap = llvm.mlir.constant(4096 : i64) : i64
    %pre = llvm.mlir.addressof @s_uri_pre : !llvm.ptr
    %prei = llvm.ptrtoint %pre : !llvm.ptr to i64
    %c0 = llvm.call @copy_cstr(%prei, %dst) : (i64, i64) -> i64
    %first = llvm.call @load_byte(%path, %z) : (i64, i64) -> i64
    %absolute = arith.cmpi eq, %first, %slash : i64
    cf.cond_br %absolute, ^encode(%prefix_len : i64), ^relative
  ^relative:
    %cwd_ptr = llvm.alloca %path_cap x i8 : (i64) -> !llvm.ptr
    %cwd = llvm.ptrtoint %cwd_ptr : !llvm.ptr to i64
    %n = llvm.call @sys_getcwd(%cwd, %path_cap) : (i64, i64) -> i64
    %ok = arith.cmpi sgt, %n, %one : i64
    cf.cond_br %ok, ^encode_cwd, ^out(%n : i64)
  ^encode_cwd:
    %pos = llvm.call @uri_encode(%cwd, %dst, %prefix_len) : (i64, i64, i64) -> i64
    %last_index = arith.subi %pos, %one : i64
    %last = llvm.call @load_byte(%dst, %last_index) : (i64, i64) -> i64
    %root = arith.cmpi eq, %last, %slash : i64
    cf.cond_br %root, ^encode(%pos : i64), ^separator
  ^separator:
    %put = llvm.call @store_byte(%dst, %pos, %slash) : (i64, i64, i64) -> i64
    %next = arith.addi %pos, %one : i64
    cf.br ^encode(%next : i64)
  ^encode(%offset: i64):
    %len = llvm.call @uri_encode(%path, %dst, %offset) : (i64, i64, i64) -> i64
    %term = llvm.call @store_byte(%dst, %len, %z) : (i64, i64, i64) -> i64
    cf.br ^out(%len : i64)
  ^out(%r: i64):
    llvm.return %r : i64
  }

  llvm.mlir.global internal constant @s_lsp_unnamed(".vimlite-unnamed-") : !llvm.array<17 x i8>
  llvm.mlir.global internal constant @s_lsp_unnamed_ext(".c\00") : !llvm.array<3 x i8>

  llvm.func internal @lsp_write_unnamed(%dst: i64, %number: i64) -> i64 {
    %prefix = llvm.mlir.addressof @s_lsp_unnamed : !llvm.ptr
    %src = llvm.ptrtoint %prefix : !llvm.ptr to i64
    %n = llvm.mlir.constant(17 : i64) : i64
    %copied = llvm.call @memcpy(%dst, %src, %n) : (i64, i64, i64) -> i64
    %digits = arith.addi %dst, %n : i64
    %size = llvm.call @u64str(%number, %digits) : (i64, i64) -> i64
    %end = arith.addi %digits, %size : i64
    %suffix = llvm.mlir.addressof @s_lsp_unnamed_ext : !llvm.ptr
    %suffix_addr = llvm.ptrtoint %suffix : !llvm.ptr to i64
    %term = llvm.call @copy_cstr(%suffix_addr, %end) : (i64, i64) -> i64
    %full = arith.addi %n, %size : i64
    %ext = llvm.mlir.constant(2 : i64) : i64
    %len = arith.addi %full, %ext : i64
    llvm.return %len : i64
  }
  llvm.func internal @lsp_is_local_document() -> i1 {
    %zero = llvm.mlir.constant(0 : i64) : i64
    %oilp = llvm.mlir.addressof @g_oil_active : !llvm.ptr
    %remotep = llvm.mlir.addressof @g_remote_file_active : !llvm.ptr
    %oil = llvm.load %oilp : !llvm.ptr -> i64
    %remote = llvm.load %remotep : !llvm.ptr -> i64
    %other = arith.ori %oil, %remote : i64
    %local = arith.cmpi eq, %other, %zero : i64
    llvm.return %local : i1
  }

  llvm.mlir.global internal constant @s_lsp_local_only("LSP: requires a local document") : !llvm.array<30 x i8>
  llvm.func @lsp_num(%p: i64) -> i64 {
  %k1 = llvm.mlir.constant(0 : i64) : i64
  cf.br ^loop(%p, %k1 : i64, i64)
^loop(%q: i64, %acc: i64):
  %k2 = llvm.mlir.constant(0 : i64) : i64
  %t3 = llvm.call @load_byte(%q, %k2) : (i64, i64) -> i64
  %k4 = llvm.mlir.constant(48 : i64) : i64
  %k5 = llvm.mlir.constant(57 : i64) : i64
  %t6 = arith.cmpi uge, %t3, %k4 : i64
  %t7 = arith.cmpi ule, %t3, %k5 : i64
  %t8 = arith.andi %t6, %t7 : i1
  cf.cond_br %t8, ^body(%q, %acc, %t3 : i64, i64, i64), ^out(%acc : i64)
^body(%q2: i64, %a2: i64, %bv: i64):
  %t9 = arith.subi %bv, %k4 : i64
  %k10 = llvm.mlir.constant(10 : i64) : i64
  %t11 = arith.muli %a2, %k10 : i64
  %t12 = arith.addi %t11, %t9 : i64
  %k13 = llvm.mlir.constant(1 : i64) : i64
  %t14 = arith.addi %q2, %k13 : i64
  cf.br ^loop(%t14, %t12 : i64, i64)
^out(%r: i64):
  llvm.return %r : i64
  }

  llvm.func @lsp_find(%hay: i64, %hlen: i64, %needle: i64, %nlen: i64) -> i64 {
  %k1 = llvm.mlir.constant(0 : i64) : i64
  cf.br ^loop(%k1 : i64)
^loop(%i: i64):
  %remain = arith.subi %hlen, %i : i64
  %short = arith.cmpi ult, %remain, %nlen : i64
  cf.cond_br %short, ^miss, ^try(%i : i64)
^try(%i2: i64):
  %t3 = arith.addi %hay, %i2 : i64
  %t4 = llvm.call @str_eq_n(%t3, %needle, %nlen) : (i64, i64, i64) -> i64
  %k5 = llvm.mlir.constant(0 : i64) : i64
  %t6 = arith.cmpi ne, %t4, %k5 : i64
  cf.cond_br %t6, ^found(%i2 : i64), ^next(%i2 : i64)
^next(%i3: i64):
  %k7 = llvm.mlir.constant(1 : i64) : i64
  %t8 = arith.addi %i3, %k7 : i64
  cf.br ^loop(%t8 : i64)
^found(%pos: i64):
  llvm.return %pos : i64
^miss:
  %k9 = llvm.mlir.constant(-1 : i64) : i64
  llvm.return %k9 : i64
  }
  llvm.func internal @lsp_path_in_cwd(%path: i64, %len: i64) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    %cap = llvm.mlir.constant(4096 : i64) : i64
    %area = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %cwd = llvm.ptrtoint %area : !llvm.ptr to i64
    %n = llvm.call @sys_getcwd(%cwd, %cap) : (i64, i64) -> i64
    %cwd_ok = arith.cmpi sgt, %n, %one : i64
    cf.cond_br %cwd_ok, ^length, ^out(%z : i64)
  ^length:
    %cwd_len = arith.subi %n, %one : i64
    %root = arith.cmpi eq, %cwd_len, %one : i64
    %offset = arith.select %root, %one, %n : i64
    %has_name = arith.cmpi ugt, %len, %offset : i64
    cf.cond_br %has_name, ^match, ^out(%z : i64)
  ^match:
    %sep = llvm.call @load_byte(%path, %cwd_len) : (i64, i64) -> i64
    %slash = llvm.mlir.constant(47 : i64) : i64
    %is_slash = arith.cmpi eq, %sep, %slash : i64
    %boundary = arith.ori %root, %is_slash : i1
    %prefix = llvm.call @str_eq_n(%path, %cwd, %cwd_len) : (i64, i64, i64) -> i64
    %same_prefix = arith.cmpi ne, %prefix, %z : i64
    %child = arith.andi %boundary, %same_prefix : i1
    %relative = arith.addi %path, %offset : i64
    %result = arith.select %child, %relative, %z : i64
    cf.br ^out(%result : i64)
  ^out(%relative_path: i64):
    llvm.return %relative_path : i64
  }

  llvm.func internal @lsp_find_unnamed(%path: i64, %len: i64) -> i64 {
    %none = llvm.mlir.constant(-1 : i64) : i64
    %z = llvm.mlir.constant(0 : i64) : i64
    // Synthetic names are meaningful only for documents in this directory.
    %name = llvm.call @lsp_path_in_cwd(%path, %len) : (i64, i64) -> i64
    %in_cwd = arith.cmpi ne, %name, %z : i64
    cf.cond_br %in_cwd, ^name_length, ^out(%none : i64)
  ^name_length:
    %offset = arith.subi %name, %path : i64
    %namelen = arith.subi %len, %offset : i64
    %prefix_len = llvm.mlir.constant(17 : i64) : i64
    %has_number = arith.cmpi ugt, %namelen, %prefix_len : i64
    cf.cond_br %has_number, ^prefix, ^out(%none : i64)
  ^prefix:
    %prefix = llvm.mlir.addressof @s_lsp_unnamed : !llvm.ptr
    %prefix_addr = llvm.ptrtoint %prefix : !llvm.ptr to i64
    %matches = llvm.call @str_eq_n(%name, %prefix_addr, %prefix_len) : (i64, i64, i64) -> i64
    %synthetic = arith.cmpi ne, %matches, %z : i64
    cf.cond_br %synthetic, ^number, ^out(%none : i64)
  ^number:
    %digits = arith.addi %name, %prefix_len : i64
    %nr = llvm.call @lsp_num(%digits) : (i64) -> i64
    %slot = llvm.call @buf_find_by_nr(%nr) : (i64) -> i64
    %known = arith.cmpi sge, %slot, %z : i64
    cf.cond_br %known, ^check_slot, ^out(%none : i64)
  ^check_slot:
    %c32 = llvm.mlir.constant(32 : i64) : i64
    %c360 = llvm.mlir.constant(360 : i64) : i64
    %named = llvm.call @buf_get(%slot, %c32) : (i64, i64) -> i64
    %oil = llvm.call @buf_get(%slot, %c360) : (i64, i64) -> i64
    %other = arith.ori %named, %oil : i64
    %unnamed = arith.cmpi eq, %other, %z : i64
    cf.cond_br %unnamed, ^verify_path, ^out(%none : i64)
  ^verify_path:
    %cap = llvm.mlir.constant(40 : i64) : i64
    %area = llvm.alloca %cap x i8 : (i64) -> !llvm.ptr
    %expected = llvm.ptrtoint %area : !llvm.ptr to i64
    %expected_len = llvm.call @lsp_write_unnamed(%expected, %nr) : (i64, i64) -> i64
    %eq = llvm.call @cstr_eq(%name, %expected) : (i64, i64) -> i64
    %same = arith.cmpi ne, %eq, %z : i64
    %result = arith.select %same, %slot, %none : i64
    cf.br ^out(%result : i64)
  ^out(%result_slot: i64):
    llvm.return %result_slot : i64
  }

  llvm.mlir.global internal @g_lsp_status_bufnr(0 : i64) : i64

  llvm.func internal @lsp_expire_status() -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %ownerp = llvm.mlir.addressof @g_lsp_status_bufnr : !llvm.ptr
    %owner = llvm.load %ownerp : !llvm.ptr -> i64
    %is_diag = arith.cmpi ne, %owner, %z : i64
    cf.cond_br %is_diag, ^check, ^out
  ^check:
    %cbp = llvm.mlir.addressof @g_cur_buf : !llvm.ptr
    %current = llvm.load %cbp : !llvm.ptr -> i64
    %c16 = llvm.mlir.constant(16 : i64) : i64
    %nr = llvm.call @buf_get(%current, %c16) : (i64, i64) -> i64
    %changed = arith.cmpi ne, %owner, %nr : i64
    cf.cond_br %changed, ^expire, ^out
  ^expire:
    %clear = llvm.call @set_status_len(%z) : (i64) -> i64
    %one = llvm.mlir.constant(1 : i64) : i64
    llvm.return %one : i64
  ^out:
    llvm.return %z : i64
  }
  // Report whether the frame has changed. The input loop owns painting so
  // resize, background notifications, and queued input share a redraw.
  llvm.func @bg_consume(%idle: i1) -> i64 {
    %z = llvm.mlir.constant(0 : i64) : i64
    %two = llvm.mlir.constant(2 : i64) : i64
    %none = llvm.mlir.constant(-1 : i64) : i64
    %expire = llvm.call @lsp_expire_status() : () -> i64
    // Read first so an error already queued by a closing server is not lost
    // when flushing the pending document encounters its closed socket.
    %received = llvm.call @lsp_poll(%none) : (i64) -> i64
    %deadlinep = llvm.mlir.addressof @g_rpc_init_deadline : !llvm.ptr
    %deadline = llvm.load %deadlinep : !llvm.ptr -> i64
    %readyp = llvm.mlir.addressof @g_lsp_ready : !llvm.ptr
    %ready = llvm.load %readyp : !llvm.ptr -> i1
    %pending = arith.cmpi sgt, %deadline, %z : i64
    %no_ready = arith.constant true
    %waiting = arith.xori %ready, %no_ready : i1
    %initializing = arith.andi %pending, %waiting : i1
    cf.cond_br %initializing, ^check_init_time, ^flush
  ^check_init_time:
    %now = llvm.call @monotonic_millis() : () -> i64
    %elapsed = arith.cmpi sge, %now, %deadline : i64
    cf.cond_br %elapsed, ^init_timeout, ^flush
  ^init_timeout:
    %no = arith.constant false
    %stop = llvm.call @rpc_reap(%no) : (i1) -> i64
    %timeout = llvm.mlir.addressof @s_lsp_timeout : !llvm.ptr
    %timeout_len = arith.constant 22 : i64
    %status = llvm.call @set_status_global(%timeout, %timeout_len) : (!llvm.ptr, i64) -> i64
    cf.br ^dirty
  ^flush:
    %sent = llvm.call @lsp_flush_pending() : () -> i64
    %send_failed = arith.cmpi slt, %sent, %z : i64
    cf.cond_br %send_failed, ^background_failure, ^check_drained
  ^check_drained:
    %drained = arith.cmpi eq, %sent, %z : i64
    %can_stage = arith.andi %idle, %drained : i1
    cf.cond_br %can_stage, ^check_document, ^check_redraw
  ^check_document:
    %fdp = llvm.mlir.addressof @g_lsp_in : !llvm.ptr
    %fd = llvm.load %fdp : !llvm.ptr -> i64
    %open = arith.cmpi sge, %fd, %z : i64
    %local_document = llvm.call @lsp_is_local_document() : () -> i1
    %should_stage = arith.andi %open, %local_document : i1
    cf.cond_br %should_stage, ^stage_document, ^check_redraw
  ^stage_document:
    // Serialize only after terminal input has paused, not once per key.
    %sync = llvm.call @lsp_sync_active_doc() : () -> i64
    %sync_error = arith.cmpi slt, %sync, %z : i64
    cf.cond_br %sync_error, ^background_failure, ^check_staged
  ^background_failure:
    %skip = arith.constant false
    %closed = llvm.call @rpc_reap(%skip) : (i1) -> i64
    %fatal = arith.constant 8 : i64
    %reported = arith.andi %received, %fatal : i64
    %has_status = arith.cmpi eq, %reported, %fatal : i64
    cf.cond_br %has_status, ^dirty, ^transport_status
  ^transport_status:
    %err = llvm.mlir.addressof @s_lsp_unavailable : !llvm.ptr
    %startup_err = llvm.mlir.addressof @s_rpc_start_disconnected : !llvm.ptr
    %err_len = llvm.mlir.constant(26 : i64) : i64
    %startup_len = llvm.mlir.constant(47 : i64) : i64
    %msg = arith.select %initializing, %startup_err, %err : !llvm.ptr
    %len = arith.select %initializing, %startup_len, %err_len : i64
    %shown = llvm.call @set_status_global(%msg, %len) : (!llvm.ptr, i64) -> i64
    cf.br ^dirty
  ^check_staged:
    %staged = arith.cmpi sgt, %sync, %z : i64
    cf.cond_br %staged, ^send_document, ^check_redraw
  ^send_document:
    %sent_doc = llvm.call @lsp_flush_pending() : () -> i64
    %doc_failed = arith.cmpi slt, %sent_doc, %z : i64
    cf.cond_br %doc_failed, ^background_failure, ^check_redraw
  ^check_redraw:
    %redraw = arith.andi %received, %two : i64
    %changed = arith.cmpi eq, %redraw, %two : i64
    %connected = arith.cmpi sge, %received, %z : i64
    %should_draw = arith.andi %changed, %connected : i1
    cf.cond_br %should_draw, ^check_notify, ^unchanged
  ^check_notify:
    %four = llvm.mlir.constant(4 : i64) : i64
    %notice = arith.andi %received, %four : i64
    %should_notify = arith.cmpi ne, %notice, %z : i64
    cf.cond_br %should_notify, ^notify, ^dirty
  ^notify:
    %nt = llvm.call @term_notify_status() : () -> i64
    cf.br ^dirty
  ^dirty:
    %one = llvm.mlir.constant(1 : i64) : i64
    llvm.return %one : i64
  ^unchanged:
    llvm.return %expire : i64
  }
  llvm.mlir.global internal constant @s_lsp_no_definition("LSP: no definition found") : !llvm.array<24 x i8>
  llvm.mlir.global internal constant @s_lsp_unavailable("LSP: transport unavailable") : !llvm.array<26 x i8>
  llvm.mlir.global internal constant @s_lsp_timeout("LSP: request timed out") : !llvm.array<22 x i8>
  llvm.mlir.global internal constant @s_lsp_position_error("LSP: cannot index positions") : !llvm.array<27 x i8>
  llvm.func @lsp_skip_sp(%p: i64, %end: i64) -> i64 {
    %sp = llvm.mlir.constant(32 : i64) : i64
    %tab = llvm.mlir.constant(9 : i64) : i64
    %z = llvm.mlir.constant(0 : i64) : i64
    %one = llvm.mlir.constant(1 : i64) : i64
    cf.br ^loop(%p : i64)
  ^loop(%q: i64):
    %done = arith.cmpi uge, %q, %end : i64
    cf.cond_br %done, ^out(%q : i64), ^body(%q : i64)
  ^body(%q2: i64):
    %b = llvm.call @load_byte(%q2, %z) : (i64,i64) -> i64
    %space = arith.cmpi eq, %b, %sp : i64
    %horizontal_tab = arith.cmpi eq, %b, %tab : i64
    %is = arith.ori %space, %horizontal_tab : i1
    cf.cond_br %is, ^next(%q2 : i64), ^out(%q2 : i64)
  ^next(%q3: i64):
    %q4 = arith.addi %q3, %one : i64
    cf.br ^loop(%q4 : i64)
  ^out(%r: i64):
    llvm.return %r : i64
  }
  llvm.func @lsp_request(%kindptr: i64) -> i64 {
  %k1 = llvm.mlir.constant(0 : i64) : i64
  %k63 = llvm.mlir.constant(1 : i64) : i64
  %two = llvm.mlir.constant(2 : i64) : i64
  %gp21 = llvm.mlir.addressof @g_lsp_req_id : !llvm.ptr
  %t22 = llvm.load %gp21 : !llvm.ptr -> i64
  %launch = llvm.call @lsp_launch() : () -> i64
  %unsupported = llvm.mlir.constant(-95 : i64) : i64
  %not_local = arith.cmpi eq, %launch, %unsupported : i64
  cf.cond_br %not_local, ^local_only, ^check_launch
^check_launch:
  %launch_error = arith.cmpi slt, %launch, %k1 : i64
  cf.cond_br %launch_error, ^unavailable, ^start_clock
^start_clock:
  %started = llvm.call @monotonic_millis() : () -> i64
  %bad_start = arith.cmpi slt, %started, %k1 : i64
  %budget = llvm.mlir.constant(4000 : i64) : i64
  %deadline = arith.addi %started, %budget : i64
  cf.cond_br %bad_start, ^unavailable, ^progress(%k1 : i64)
^progress(%phase: i64):
  %request_pending = arith.cmpi eq, %phase, %two : i64
  %no_request = arith.constant -1 : i64
  %expected = arith.select %request_pending, %t22, %no_request : i64
  %pl = llvm.call @lsp_poll(%expected) : (i64) -> i64
  %disconnected = arith.cmpi slt, %pl, %k1 : i64
  cf.cond_br %disconnected, ^unavailable, ^reply
^reply:
  %finished_mask = llvm.mlir.constant(9 : i64) : i64
  %finished = arith.andi %pl, %finished_mask : i64
  %responded = arith.cmpi ne, %finished, %k1 : i64
  cf.cond_br %responded, ^cleanup, ^send_pending
^send_pending:
  %sent = llvm.call @lsp_flush_pending() : () -> i64
  %send_error = arith.cmpi slt, %sent, %k1 : i64
  cf.cond_br %send_error, ^unavailable, ^check_pending
^check_pending:
  %drained = arith.cmpi eq, %sent, %k1 : i64
  %readyp = llvm.mlir.addressof @g_lsp_ready : !llvm.ptr
  %ready = llvm.load %readyp : !llvm.ptr -> i1
  %can_send = arith.andi %ready, %drained : i1
  cf.cond_br %can_send, ^dispatch, ^wait
^dispatch:
  %needs_sync = arith.cmpi eq, %phase, %k1 : i64
  cf.cond_br %needs_sync, ^sync, ^check_request
^sync:
  %syncdoc = llvm.call @lsp_sync_active_doc() : () -> i64
  %sync_error = arith.cmpi slt, %syncdoc, %k1 : i64
  cf.cond_br %sync_error, ^unavailable, ^progress(%k63 : i64)
^check_request:
  %needs_request = arith.cmpi eq, %phase, %k63 : i64
  cf.cond_br %needs_request, ^request, ^wait
^request:
  %gp36 = llvm.mlir.addressof @g_cursor : !llvm.ptr
  %t37 = llvm.load %gp36 : !llvm.ptr -> i64
  %widthp = llvm.mlir.addressof @g_rpc_position_width : !llvm.ptr
  %width = llvm.load %widthp : !llvm.ptr -> i8
  %position = llvm.call @pt_lsp_position(%t37, %width) : (i64,i8) -> !llvm.struct<(i64,i64)>
  %t38 = llvm.extractvalue %position[0] : !llvm.struct<(i64,i64)>
  %t50 = llvm.extractvalue %position[1] : !llvm.struct<(i64,i64)>
  %no_position = arith.cmpi slt, %t38, %k1 : i64
  cf.cond_br %no_position, ^position_error, ^request_frame
^request_frame:
  %req_kind = llvm.inttoptr %kindptr : i64 to !llvm.ptr
  %def_kind = llvm.mlir.addressof @s_def_kind : !llvm.ptr
  %hover_kind = llvm.mlir.addressof @s_hover_kind : !llvm.ptr
  %is_def = llvm.call @rpc_equal(%req_kind, %def_kind) : (!llvm.ptr, !llvm.ptr) -> i1
  %is_hover = llvm.call @rpc_equal(%req_kind, %hover_kind) : (!llvm.ptr, !llvm.ptr) -> i1
  %other_kind = arith.select %is_hover, %k63, %two : i64
  %kind = arith.select %is_def, %k1, %other_kind : i64
  %kindp = llvm.mlir.addressof @g_rpc_request_kind : !llvm.ptr
  llvm.store %kind, %kindp : i64, !llvm.ptr
  %def_method = llvm.mlir.addressof @s_rpc_method_definition : !llvm.ptr
  %hover_method = llvm.mlir.addressof @s_rpc_method_hover : !llvm.ptr
  %comp_method = llvm.mlir.addressof @s_rpc_method_completion : !llvm.ptr
  %other_method = arith.select %is_hover, %hover_method, %comp_method : !llvm.ptr
  %method = arith.select %is_def, %def_method, %other_method : !llvm.ptr
  %result_bit = arith.shli %k63, %kind : i64
  %providersp = llvm.mlir.addressof @g_rpc_providers : !llvm.ptr
  %providers = llvm.load %providersp : !llvm.ptr -> i64
  %available = arith.andi %providers, %result_bit : i64
  %supports = arith.cmpi ne, %available, %k1 : i64
  cf.cond_br %supports, ^stage_request, ^unsupported_provider
^unsupported_provider:
  %def_missing = llvm.mlir.addressof @s_rpc_no_definition_provider : !llvm.ptr
  %hover_missing = llvm.mlir.addressof @s_rpc_no_hover_provider : !llvm.ptr
  %comp_missing = llvm.mlir.addressof @s_rpc_no_completion_provider : !llvm.ptr
  %other_missing = arith.select %is_hover, %hover_missing, %comp_missing : !llvm.ptr
  %missing = arith.select %is_def, %def_missing, %other_missing : !llvm.ptr
  %null = llvm.mlir.zero : !llvm.ptr
  llvm.call @rpc_error(%null, %missing) : (!llvm.ptr, !llvm.ptr) -> ()
  cf.br ^cleanup
^stage_request:
  %uri_slot = llvm.mlir.addressof @g_rpc_uri : !llvm.ptr
  %uri_value = llvm.load %uri_slot : !llvm.ptr -> !llvm.ptr
  %uri_ref = llvm.call @json_object_get(%uri_value) : (!llvm.ptr) -> !llvm.ptr
  %params = llvm.call @json_object_new_object() : () -> !llvm.ptr
  %document = llvm.call @json_object_new_object() : () -> !llvm.ptr
  %pos_value = llvm.call @rpc_position(%t38, %t50) : (i64, i64) -> !llvm.ptr
    %document_uri_ref_key = llvm.mlir.addressof @s_rpc_uri : !llvm.ptr
    %document_uri_ref_result = llvm.call @rpc_add_member(%document, %document_uri_ref_key, %uri_ref) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %params_document_key = llvm.mlir.addressof @s_rpc_text_document : !llvm.ptr
    %params_document_result = llvm.call @rpc_add_member(%params, %params_document_key, %document) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
    %params_pos_value_key = llvm.mlir.addressof @s_rpc_position : !llvm.ptr
    %params_pos_value_result = llvm.call @rpc_add_member(%params, %params_pos_value_key, %pos_value) : (!llvm.ptr, !llvm.ptr, !llvm.ptr) -> i32
  %request = llvm.call @rpc_message(%method, %params, %t22) : (!llvm.ptr, !llvm.ptr, i64) -> !llvm.ptr
  %staged = llvm.call @rpc_stage(%request) : (!llvm.ptr) -> i64
  %queued = arith.cmpi sge, %staged, %k1 : i64
  %next_id = arith.addi %t22, %k63 : i64
  llvm.store %next_id, %gp21 : i64, !llvm.ptr
  cf.cond_br %queued, ^progress(%two : i64), ^unavailable
^wait:
  %event_ready = llvm.call @rpc_wait(%deadline) : (i64) -> i64
  %timed_out = arith.cmpi eq, %event_ready, %k1 : i64
  cf.cond_br %timed_out, ^timeout, ^check_ready
^check_ready:
  %event = arith.cmpi sgt, %event_ready, %k1 : i64
  cf.cond_br %event, ^progress(%phase : i64), ^unavailable
^timeout:
  %no = arith.constant false
  %stopped = llvm.call @rpc_reap(%no) : (i1) -> i64
  %timeout_msg = llvm.mlir.addressof @s_lsp_timeout : !llvm.ptr
  %timeout_len = llvm.mlir.constant(22 : i64) : i64
  %timeout_status = llvm.call @set_status_global(%timeout_msg, %timeout_len) : (!llvm.ptr, i64) -> i64
  cf.br ^cleanup
^local_only:
  %local_msg = llvm.mlir.addressof @s_lsp_local_only : !llvm.ptr
  %local_len = llvm.mlir.constant(30 : i64) : i64
  %local_status = llvm.call @set_status_global(%local_msg, %local_len) : (!llvm.ptr,i64) -> i64
  cf.br ^cleanup
^position_error:
  %position_message = llvm.mlir.addressof @s_lsp_position_error : !llvm.ptr
  %position_len = llvm.mlir.constant(27 : i64) : i64
  %position_status = llvm.call @set_status_global(%position_message, %position_len) : (!llvm.ptr,i64) -> i64
  cf.br ^cleanup
^unavailable:
  %no_grace = arith.constant false
  %stop = llvm.call @rpc_reap(%no_grace) : (i1) -> i64
  %unavailable_msg = llvm.mlir.addressof @s_lsp_unavailable : !llvm.ptr
  %unavailable_len = llvm.mlir.constant(26 : i64) : i64
  %unavailable_status = llvm.call @set_status_global(%unavailable_msg, %unavailable_len) : (!llvm.ptr, i64) -> i64
  cf.br ^cleanup
^cleanup:
  %rf = llvm.call @render() : () -> i64
  cf.br ^out
^out:
  llvm.return %k1 : i64
  }

