// Native transport shared by the SSH and S3 backends. No child speaks an Oil protocol.
  llvm.func @malloc(i64) -> !llvm.ptr
  llvm.func @free(!llvm.ptr)
  llvm.func @asprintf(!llvm.ptr, !llvm.ptr, ...) -> i32
  llvm.func @strchr(!llvm.ptr, i32) -> !llvm.ptr
  llvm.func @strstr(!llvm.ptr, !llvm.ptr) -> !llvm.ptr
  llvm.func @strspn(!llvm.ptr, !llvm.ptr) -> i64
  llvm.func @strcspn(!llvm.ptr, !llvm.ptr) -> i64
  llvm.func @strdup(!llvm.ptr) -> !llvm.ptr
  llvm.func @strndup(!llvm.ptr, i64) -> !llvm.ptr
  llvm.func @getdelim(!llvm.ptr, !llvm.ptr, i32, !llvm.ptr) -> i64
  llvm.func @fdopen(i32, !llvm.ptr) -> !llvm.ptr
  llvm.func @fclose(!llvm.ptr) -> i32
  llvm.func @ferror(!llvm.ptr) -> i32
  llvm.func @feof(!llvm.ptr) -> i32
  llvm.func @execvp(!llvm.ptr, !llvm.ptr) -> i32
  llvm.func @setenv(!llvm.ptr, !llvm.ptr, i32) -> i32
  llvm.func @timegm(!llvm.ptr) -> i64
  llvm.func @gmtime_r(!llvm.ptr, !llvm.ptr) -> !llvm.ptr
  llvm.func @strptime(!llvm.ptr, !llvm.ptr, !llvm.ptr) -> !llvm.ptr
  llvm.func @memfd_create(!llvm.ptr, i32) -> i32
  llvm.func @mkstemp(!llvm.ptr) -> i32
  llvm.func @lstat(!llvm.ptr, !llvm.ptr) -> i32
  llvm.func @stat(!llvm.ptr, !llvm.ptr) -> i32
  llvm.func @symlink(!llvm.ptr, !llvm.ptr) -> i32

  llvm.mlir.global internal constant @s_ot_lc("LC_ALL\00") : !llvm.array<7 x i8>
  llvm.mlir.global internal constant @s_ot_cutf("C.UTF-8\00") : !llvm.array<8 x i8>
  llvm.mlir.global internal constant @s_ot_tz("TZ\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_ot_utc("UTC\00") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_ot_pager("AWS_PAGER\00") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @s_ot_devnull("/dev/null\00") : !llvm.array<10 x i8>
  llvm.mlir.global internal constant @s_ot_read("r\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @s_ot_empty("\00") : !llvm.array<1 x i8>
  llvm.mlir.global internal constant @s_ot_slash("/\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @s_ot_quote("'\\''") : !llvm.array<4 x i8>
  llvm.mlir.global internal constant @s_ot_dot(".\00") : !llvm.array<2 x i8>
  llvm.mlir.global internal constant @s_ot_dotdot("..\00") : !llvm.array<3 x i8>
  llvm.mlir.global internal constant @s_ot_record("%c\09%.*s\09%.*s\09\00") : !llvm.array<14 x i8>

  llvm.func internal @oil_op(%op: i64, %token: !llvm.ptr) -> i1 {
    %id = llvm.ptrtoint %token : !llvm.ptr to i64
    %match = arith.cmpi eq, %op, %id : i64
    llvm.return %match : i1
  }

  llvm.func internal @oil_has_slash(%p: !llvm.ptr) -> i1 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %slash = arith.constant 47 : i64
    %s = llvm.ptrtoint %p : !llvm.ptr to i64
    %n = llvm.call @strlen(%s) : (i64) -> i64
    %empty = arith.cmpi eq, %n, %z : i64
    cf.cond_br %empty, ^no, ^last
  ^last:
    %i = arith.subi %n, %one : i64
    %b = llvm.call @load_byte(%s, %i) : (i64,i64) -> i64
    %yes = arith.cmpi eq, %b, %slash : i64
    llvm.return %yes : i1
  ^no:
    %false = arith.constant false
    llvm.return %false : i1
  }

  llvm.func internal @oil_basename_valid(%p: !llvm.ptr) -> i1 {
    %null = llvm.mlir.zero : !llvm.ptr
    %z = arith.constant 0 : i32
    %byte_zero = arith.constant 0 : i8
    %slash = arith.constant 47 : i32
    %dot = llvm.mlir.addressof @s_ot_dot : !llvm.ptr
    %dotdot = llvm.mlir.addressof @s_ot_dotdot : !llvm.ptr
    %first = llvm.load %p : !llvm.ptr -> i8
    %empty = arith.cmpi eq, %first, %byte_zero : i8
    %a = llvm.call @strcmp(%p, %dot) : (!llvm.ptr,!llvm.ptr) -> i32
    %b = llvm.call @strcmp(%p, %dotdot) : (!llvm.ptr,!llvm.ptr) -> i32
    %c = llvm.call @strchr(%p, %slash) : (!llvm.ptr,i32) -> !llvm.ptr
    %ad = arith.cmpi eq, %a, %z : i32
    %bd = arith.cmpi eq, %b, %z : i32
    %cd = llvm.icmp "ne" %c, %null : !llvm.ptr
    %dots = arith.ori %ad, %bd : i1
    %separator = arith.ori %cd, %empty : i1
    %bad = arith.ori %dots, %separator : i1
    %true = arith.constant true
    %ok = arith.xori %bad, %true : i1
    llvm.return %ok : i1
  }

  llvm.func @oil_shell_quote(%path: !llvm.ptr) -> !llvm.ptr {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %three = arith.constant 3 : i64
    %four = arith.constant 4 : i64
    %quote = arith.constant 39 : i64
    %s = llvm.ptrtoint %path : !llvm.ptr to i64
    %len = llvm.call @strlen(%s) : (i64) -> i64
    %wide = arith.muli %len, %four : i64
    %cap = arith.addi %wide, %three : i64
    %p = llvm.call @malloc(%cap) : (i64) -> !llvm.ptr
    %out = llvm.ptrtoint %p : !llvm.ptr to i64
    %bad = arith.cmpi eq, %out, %z : i64
    cf.cond_br %bad, ^done, ^begin
  ^begin:
    %escape_p = llvm.mlir.addressof @s_ot_quote : !llvm.ptr
    %escape = llvm.ptrtoint %escape_p : !llvm.ptr to i64
    %open = llvm.call @store_byte(%out, %z, %quote) : (i64,i64,i64) -> i64
    cf.br ^loop(%z, %one : i64,i64)
  ^loop(%i: i64, %j: i64):
    %b = llvm.call @load_byte(%s, %i) : (i64,i64) -> i64
    %dst = arith.addi %out, %j : i64
    %end = arith.cmpi eq, %i, %len : i64
    cf.cond_br %end, ^finish, ^check
  ^check:
    %next = arith.addi %i, %one : i64
    %esc = arith.cmpi eq, %b, %quote : i64
    cf.cond_br %esc, ^escape, ^literal
  ^escape:
    %cp = llvm.call @copy_bytes(%dst, %escape, %four) : (i64,i64,i64) -> i64
    %e = arith.addi %j, %four : i64
    cf.br ^loop(%next, %e : i64,i64)
  ^literal:
    %wr = llvm.call @store_byte(%dst, %z, %b) : (i64,i64,i64) -> i64
    %l = arith.addi %j, %one : i64
    cf.br ^loop(%next, %l : i64,i64)
  ^finish:
    %close = llvm.call @store_byte(%dst, %z, %quote) : (i64,i64,i64) -> i64
    %term = llvm.call @store_byte(%dst, %one, %z) : (i64,i64,i64) -> i64
    cf.br ^done
  ^done:
    llvm.return %p : !llvm.ptr
  }

  // A negative descriptor is /dev/null. All transport-owned descriptors are
  // opened CLOEXEC so the child's unused pipe ends cannot keep it alive.
  llvm.func internal @oil_spawn(%argv: !llvm.ptr, %in: i64, %out: i64, %merge: i1, %s3: i1) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %exit_code = arith.constant 127 : i64
    %z32 = arith.constant 0 : i32
    %replace = arith.constant 1 : i32
    %pid = llvm.call @sys_fork() : () -> i64
    %child = arith.cmpi eq, %pid, %z : i64
    cf.cond_br %child, ^setup, ^parent
  ^setup:
    %signals = llvm.call @term_child_signals() : () -> i64
    %signals_bad = arith.cmpi slt, %signals, %z : i64
    cf.cond_br %signals_bad, ^die, ^in_check
  ^in_check:
    %nullp = llvm.mlir.addressof @s_ot_devnull : !llvm.ptr
    %null = llvm.ptrtoint %nullp : !llvm.ptr to i64
    %in_null = arith.cmpi slt, %in, %z : i64
    cf.cond_br %in_null, ^open_in, ^stdin(%in : i64)
  ^open_in:
    %ni = llvm.call @sys_open(%null, %z, %z) : (i64,i64,i64) -> i64
    cf.br ^stdin(%ni : i64)
  ^stdin(%ifd: i64):
    %id = llvm.call @sys_dup2(%ifd, %z) : (i64,i64) -> i64
    %ibad = arith.cmpi slt, %id, %z : i64
    cf.cond_br %ibad, ^die, ^out_check
  ^out_check:
    %ic = llvm.call @sys_close(%ifd) : (i64) -> i64
    %out_null = arith.cmpi slt, %out, %z : i64
    cf.cond_br %out_null, ^open_out, ^stdout(%out : i64)
  ^open_out:
    %no = llvm.call @sys_open(%null, %one, %z) : (i64,i64,i64) -> i64
    cf.br ^stdout(%no : i64)
  ^stdout(%ofd: i64):
    %od = llvm.call @sys_dup2(%ofd, %one) : (i64,i64) -> i64
    %obad = arith.cmpi slt, %od, %z : i64
    cf.cond_br %obad, ^die, ^err_check
  ^err_check:
    cf.cond_br %merge, ^stderr(%ofd : i64), ^open_err
  ^open_err:
    %ne = llvm.call @sys_open(%null, %one, %z) : (i64,i64,i64) -> i64
    cf.br ^stderr(%ne : i64)
  ^stderr(%efd: i64):
    %ed = llvm.call @sys_dup2(%efd, %two) : (i64,i64) -> i64
    %ebad = arith.cmpi slt, %ed, %z : i64
    cf.cond_br %ebad, ^die, ^env
  ^env:
    %ec = llvm.call @sys_close(%efd) : (i64) -> i64
    cf.cond_br %merge, ^locale, ^close_out
  ^close_out:
    %oc = llvm.call @sys_close(%ofd) : (i64) -> i64
    cf.br ^locale
  ^locale:
    %lc = llvm.mlir.addressof @s_ot_lc : !llvm.ptr
    %cutf = llvm.mlir.addressof @s_ot_cutf : !llvm.ptr
    %tz = llvm.mlir.addressof @s_ot_tz : !llvm.ptr
    %utc = llvm.mlir.addressof @s_ot_utc : !llvm.ptr
    %lcrc = llvm.call @setenv(%lc, %cutf, %replace) : (!llvm.ptr,!llvm.ptr,i32) -> i32
    %tzrc = llvm.call @setenv(%tz, %utc, %replace) : (!llvm.ptr,!llvm.ptr,i32) -> i32
    %envrc = arith.ori %lcrc, %tzrc : i32
    %envbad = arith.cmpi ne, %envrc, %z32 : i32
    cf.cond_br %envbad, ^die, ^pager_check
  ^pager_check:
    cf.cond_br %s3, ^pager, ^exec
  ^pager:
    %ap = llvm.mlir.addressof @s_ot_pager : !llvm.ptr
    %empty = llvm.mlir.addressof @s_ot_empty : !llvm.ptr
    %prc = llvm.call @setenv(%ap, %empty, %replace) : (!llvm.ptr,!llvm.ptr,i32) -> i32
    %pbad = arith.cmpi ne, %prc, %z32 : i32
    cf.cond_br %pbad, ^die, ^exec
  ^exec:
    %exe = llvm.load %argv : !llvm.ptr -> !llvm.ptr
    %ex = llvm.call @execvp(%exe, %argv) : (!llvm.ptr,!llvm.ptr) -> i32
    cf.br ^die
  ^die:
    %d = llvm.call @sys_exit(%exit_code) : (i64) -> i64
    llvm.unreachable
  ^parent:
    llvm.return %pid : i64
  }

  // Child nonzero -> 1, system/wait error -> -1. Capture adapters use the
  // distinction to avoid treating local I/O failures as remote fallbacks.
  llvm.func internal @oil_wait(%pid: i64) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %m1 = arith.constant -1 : i64
    %eintr = arith.constant -4 : i64
    %slot = llvm.alloca %one x i32 : (i64) -> !llvm.ptr
    %s = llvm.ptrtoint %slot : !llvm.ptr to i64
    cf.br ^wait
  ^wait:
    %w = llvm.call @sys_wait4(%pid, %s, %z, %z) : (i64,i64,i64,i64) -> i64
    %again = arith.cmpi eq, %w, %eintr : i64
    cf.cond_br %again, ^wait, ^check
  ^check:
    %good = arith.cmpi eq, %w, %pid : i64
    cf.cond_br %good, ^status, ^fail
  ^status:
    %st = llvm.call @ld32(%s) : (i64) -> i64
    %ok = arith.cmpi eq, %st, %z : i64
    %rc = arith.select %ok, %z, %one : i64
    llvm.return %rc : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_capture(%argv: !llvm.ptr, %in: i64, %n: i64, %out: i64, %cap: i64, %lenp: !llvm.ptr, %merge: i1, %s3: i1) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %four = arith.constant 4 : i64
    %eight = arith.constant 8 : i64
    %clo = arith.constant 524288 : i64
    %socket_clo = arith.constant 524289 : i64
    %socketpair = arith.constant 53 : i64
    %m1 = arith.constant -1 : i64
    %fatal = arith.constant -3 : i64
    %sigkill = arith.constant 9 : i64
    %fds = llvm.alloca %two x i64 : (i64) -> !llvm.ptr
    %s = llvm.ptrtoint %fds : !llvm.ptr to i64
    %p = arith.addi %s, %eight : i64
    llvm.store %z, %lenp : i64, !llvm.ptr
    %sa = vl.syscall %socketpair(%one, %socket_clo, %z, %s) : i64
    %sbad = arith.cmpi slt, %sa, %z : i64
    cf.cond_br %sbad, ^fail, ^pipe
  ^pipe:
    %i0 = llvm.call @ld32(%s) : (i64) -> i64
    %i1p = arith.addi %s, %four : i64
    %i1 = llvm.call @ld32(%i1p) : (i64) -> i64
    %pa = llvm.call @sys_pipe2(%p, %clo) : (i64,i64) -> i64
    %pbad = arith.cmpi slt, %pa, %z : i64
    cf.cond_br %pbad, ^close_in, ^fork
  ^fork:
    %o0 = llvm.call @ld32(%p) : (i64) -> i64
    %o1p = arith.addi %p, %four : i64
    %o1 = llvm.call @ld32(%o1p) : (i64) -> i64
    %pid = llvm.call @oil_spawn(%argv, %i0, %o1, %merge, %s3) : (!llvm.ptr,i64,i64,i1,i1) -> i64
    %ca = llvm.call @sys_close(%i0) : (i64) -> i64
    %cb = llvm.call @sys_close(%o1) : (i64) -> i64
    %began = arith.cmpi sgt, %pid, %z : i64
    cf.cond_br %began, ^pump, ^close_parent
  ^pump:
    %io = llvm.call @proc_pump_filter(%i1, %o0, %in, %n, %out, %cap, %lenp) : (i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %died = arith.cmpi eq, %io, %fatal : i64
    cf.cond_br %died, ^kill, ^wait
  ^kill:
    %k = llvm.call @sys_kill(%pid, %sigkill) : (i64,i64) -> i64
    %w = llvm.call @oil_wait(%pid) : (i64) -> i64
    cf.br ^fail
  ^wait:
    %status = llvm.call @oil_wait(%pid) : (i64) -> i64
    %ok = arith.cmpi eq, %status, %z : i64
    %truncated = arith.constant -2 : i64
    %overflow = arith.cmpi eq, %io, %truncated : i64
    %discard = arith.cmpi eq, %cap, %z : i64
    %intentional = arith.andi %discard, %overflow : i1
    %captured = arith.select %intentional, %z, %io : i64
    %rc = arith.select %ok, %captured, %status : i64
    llvm.return %rc : i64
  ^close_parent:
    %cp1 = llvm.call @sys_close(%i1) : (i64) -> i64
    %cp2 = llvm.call @sys_close(%o0) : (i64) -> i64
    cf.br ^fail
  ^close_in:
    %ci1 = llvm.call @sys_close(%i0) : (i64) -> i64
    %ci2 = llvm.call @sys_close(%i1) : (i64) -> i64
    cf.br ^fail
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_stream_open(%argv: !llvm.ptr, %input_fd: i64, %s3: i1, %pidp: !llvm.ptr) -> !llvm.ptr {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %four = arith.constant 4 : i64
    %clo = arith.constant 524288 : i64
    %null = llvm.mlir.zero : !llvm.ptr
    %false = arith.constant false
    %fds = llvm.alloca %one x i64 : (i64) -> !llvm.ptr
    %s = llvm.ptrtoint %fds : !llvm.ptr to i64
    %pa = llvm.call @sys_pipe2(%s, %clo) : (i64,i64) -> i64
    %pbad = arith.cmpi slt, %pa, %z : i64
    cf.cond_br %pbad, ^fail, ^fork
  ^fork:
    %r = llvm.call @ld32(%s) : (i64) -> i64
    %wp = arith.addi %s, %four : i64
    %w = llvm.call @ld32(%wp) : (i64) -> i64
    %pid = llvm.call @oil_spawn(%argv, %input_fd, %w, %false, %s3) : (!llvm.ptr,i64,i64,i1,i1) -> i64
    %cw = llvm.call @sys_close(%w) : (i64) -> i64
    %began = arith.cmpi sgt, %pid, %z : i64
    cf.cond_br %began, ^file, ^close
  ^file:
    %mode = llvm.mlir.addressof @s_ot_read : !llvm.ptr
    %r32 = arith.trunci %r : i64 to i32
    %fp = llvm.call @fdopen(%r32, %mode) : (i32,!llvm.ptr) -> !llvm.ptr
    %bad = llvm.icmp "eq" %fp, %null : !llvm.ptr
    cf.cond_br %bad, ^abort, ^done
  ^done:
    llvm.store %pid, %pidp : i64, !llvm.ptr
    llvm.return %fp : !llvm.ptr
  ^abort:
    %sigkill = arith.constant 9 : i64
    %k = llvm.call @sys_kill(%pid, %sigkill) : (i64,i64) -> i64
    %a = llvm.call @oil_wait(%pid) : (i64) -> i64
    cf.br ^close
  ^close:
    %cr = llvm.call @sys_close(%r) : (i64) -> i64
    cf.br ^fail
  ^fail:
    llvm.return %null : !llvm.ptr
  }

  llvm.func internal @oil_stream_close(%fp: !llvm.ptr, %pid: i64, %valid: i1) -> i64 {
    %z = arith.constant 0 : i32
    %m1 = arith.constant -1 : i64
    cf.cond_br %valid, ^close, ^abort
  ^abort:
    %sigkill = arith.constant 9 : i64
    %k = llvm.call @sys_kill(%pid, %sigkill) : (i64,i64) -> i64
    cf.br ^close
  ^close:
    %err = llvm.call @ferror(%fp) : (!llvm.ptr) -> i32
    %done = llvm.call @feof(%fp) : (!llvm.ptr) -> i32
    %closed = llvm.call @fclose(%fp) : (!llvm.ptr) -> i32
    %rc = llvm.call @oil_wait(%pid) : (i64) -> i64
    %io = arith.ori %err, %closed : i32
    %ok = arith.cmpi eq, %io, %z : i32
    %eof = arith.cmpi ne, %done, %z : i32
    %complete = arith.andi %valid, %eof : i1
    %good = arith.andi %ok, %complete : i1
    %result = arith.select %good, %rc, %m1 : i64
    llvm.return %result : i64
  }

  // Append a validated row to the editor's internal listing representation.
  llvm.func internal @oil_transport_record(%out: i64, %cap: i64, %used: i64, %type: i32, %size: !llvm.ptr, %sz: i32, %time: !llvm.ptr, %ts: i32, %name: !llvm.ptr, %n: i64) -> i64 {
    %z = arith.constant 0 : i64
    %one = arith.constant 1 : i64
    %two = arith.constant 2 : i64
    %four = arith.constant 4 : i64
    %mask = arith.constant 15 : i64
    %nl = arith.constant 10 : i64
    %m1 = arith.constant -1 : i64
    %sz64 = arith.extui %sz : i32 to i64
    %ts64 = arith.extui %ts : i32 to i64
    %numbers = arith.addi %sz64, %ts64 : i64
    %head = arith.addi %numbers, %four : i64
    %hexlen = arith.muli %n, %two : i64
    %body = arith.addi %head, %hexlen : i64
    %need = arith.addi %body, %one : i64
    %room = arith.subi %cap, %used : i64
    %full = arith.cmpi ugt, %need, %room : i64
    cf.cond_br %full, ^overflow, ^write
  ^write:
    %fmt = llvm.mlir.addressof @s_ot_record : !llvm.ptr
    %at = arith.addi %out, %used : i64
    %p = llvm.inttoptr %at : i64 to !llvm.ptr
    %count = llvm.call @snprintf(%p, %room, %fmt, %type, %sz, %size, %ts, %time) vararg(!llvm.func<i32 (!llvm.ptr, i64, !llvm.ptr, ...)>) : (!llvm.ptr,i64,!llvm.ptr,i32,i32,!llvm.ptr,i32,!llvm.ptr) -> i32
    %written = arith.extsi %count : i32 to i64
    %bad = arith.cmpi ne, %written, %head : i64
    cf.cond_br %bad, ^fail, ^init
  ^init:
    %src = llvm.ptrtoint %name : !llvm.ptr to i64
    %start = arith.addi %at, %head : i64
    cf.br ^hex(%z, %start : i64,i64)
  ^hex(%i: i64, %d: i64):
    %done = arith.cmpi eq, %i, %n : i64
    cf.cond_br %done, ^finish, ^byte
  ^byte:
    %b = llvm.call @load_byte(%src, %i) : (i64,i64) -> i64
    %hi = arith.shrui %b, %four : i64
    %lo = arith.andi %b, %mask : i64
    %h = llvm.call @hex_digit_upper(%hi) : (i64) -> i64
    %l = llvm.call @hex_digit_upper(%lo) : (i64) -> i64
    %w0 = llvm.call @store_byte(%d, %z, %h) : (i64,i64,i64) -> i64
    %w1 = llvm.call @store_byte(%d, %one, %l) : (i64,i64,i64) -> i64
    %i2 = arith.addi %i, %one : i64
    %d2 = arith.addi %d, %two : i64
    cf.br ^hex(%i2, %d2 : i64,i64)
  ^finish:
    %end = llvm.call @store_byte(%d, %z, %nl) : (i64,i64,i64) -> i64
    %result = arith.addi %used, %need : i64
    llvm.return %result : i64
  ^overflow:
    %m2 = arith.constant -2 : i64
    llvm.return %m2 : i64
  ^fail:
    llvm.return %m1 : i64
  }

  llvm.func internal @oil_transport_dispatch(%op: i64, %url: i64, %arg: i64, %input: i64, %n: i64, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %ssh = arith.constant 10 : i64
    %s3 = arith.constant 9 : i64
    %fail = arith.constant -1 : i64
    llvm.store %z, %lenp : i64, !llvm.ptr
    %kind = llvm.call @remote_is(%url) : (i64) -> i64
    %a = arith.cmpi eq, %kind, %ssh : i64
    cf.cond_br %a, ^run_ssh, ^check_s3
  ^run_ssh:
    %ar = llvm.call @oil_ssh_run(%op, %url, %arg, %input, %n, %out, %cap, %lenp) : (i64,i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    llvm.return %ar : i64
  ^check_s3:
    %b = arith.cmpi eq, %kind, %s3 : i64
    cf.cond_br %b, ^run_s3, ^bad
  ^run_s3:
    %br = llvm.call @oil_s3_run(%op, %url, %arg, %input, %n, %out, %cap, %lenp) : (i64,i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    llvm.return %br : i64
  ^bad:
    llvm.return %fail : i64
  }

  llvm.func @oil_transport(%op: i64, %url: i64, %arg: i64, %input: i64, %n: i64, %out: i64, %cap: i64, %lenp: !llvm.ptr) -> i64 {
    %z = arith.constant 0 : i64
    %m1 = arith.constant -1 : i64
    %r = llvm.call @oil_transport_dispatch(%op, %url, %arg, %input, %n, %out, %cap, %lenp) : (i64,i64,i64,i64,i64,i64,i64,!llvm.ptr) -> i64
    %failed = arith.cmpi sgt, %r, %z : i64
    %result = arith.select %failed, %m1, %r : i64
    llvm.return %result : i64
  }

  // Local downloads write into a caller-owned staging file/tree; callers publish
  // it atomically only on success. Uploads must not replace a remote object.
  llvm.func @oil_transport_transfer(%url: i64, %local: i64, %upload: i1, %directory: i1) -> i64 {
    %ssh = arith.constant 10 : i64
    %s3 = arith.constant 9 : i64
    %z = arith.constant 0 : i64
    %fail = arith.constant -1 : i64
    %kind = llvm.call @remote_is(%url) : (i64) -> i64
    %a = arith.cmpi eq, %kind, %ssh : i64
    cf.cond_br %a, ^run_ssh, ^check_s3
  ^run_ssh:
    %ar = llvm.call @oil_ssh_transfer(%url, %local, %upload, %directory) : (i64,i64,i1,i1) -> i64
    cf.br ^result(%ar : i64)
  ^check_s3:
    %b = arith.cmpi eq, %kind, %s3 : i64
    cf.cond_br %b, ^run_s3, ^result(%fail : i64)
  ^run_s3:
    %br = llvm.call @oil_s3_transfer_local(%url, %local, %upload, %directory) : (i64,i64,i1,i1) -> i64
    cf.br ^result(%br : i64)
  ^result(%r: i64):
    %ok = arith.cmpi eq, %r, %z : i64
    %value = arith.select %ok, %z, %fail : i64
    llvm.return %value : i64
  }
