// libc declarations shared by the editor's native library and filesystem code.
  llvm.func @strcmp(!llvm.ptr, !llvm.ptr) -> i32
  llvm.func @strrchr(!llvm.ptr, i32) -> !llvm.ptr
  llvm.func @snprintf(!llvm.ptr, i64, !llvm.ptr, ...) -> i32

// ---------------------------------------------------------------------------
// Raw Linux x86-64 syscalls
//
// rax = number/result, rdi/rsi/rdx/r10/r8/r9 = arguments, rcx/r11 clobbered.
// ---------------------------------------------------------------------------
  llvm.func @sys_read(%fd: i64, %buf: i64, %len: i64) -> i64 {
    %nr = llvm.mlir.constant(0 : i64) : i64
    %r = vl.syscall %nr(%fd, %buf, %len) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_write(%fd: i64, %buf: i64, %len: i64) -> i64 {
    %nr = llvm.mlir.constant(1 : i64) : i64
    %r = vl.syscall %nr(%fd, %buf, %len) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_open(%path: i64, %flags: i64, %mode: i64) -> i64 {
    %nr = llvm.mlir.constant(2 : i64) : i64
    %r = vl.syscall %nr(%path, %flags, %mode) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_close(%fd: i64) -> i64 {
    %nr = llvm.mlir.constant(3 : i64) : i64
    %r = vl.syscall %nr(%fd) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_stat(%path: i64, %buf: i64) -> i64 {
    %nr = llvm.mlir.constant(4 : i64) : i64
    %r = vl.syscall %nr(%path, %buf) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_fstat(%fd: i64, %buf: i64) -> i64 {
    %nr = llvm.mlir.constant(5 : i64) : i64
    %r = vl.syscall %nr(%fd, %buf) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_ioctl(%fd: i64, %req: i64, %arg: i64) -> i64 {
    %nr = llvm.mlir.constant(16 : i64) : i64
    %r = vl.syscall %nr(%fd, %req, %arg) : i64
    llvm.return %r : i64
  }


  llvm.func @sys_rt_sigprocmask(%how: i64, %set: i64, %old: i64, %sigsetsize: i64) -> i64 {
    %nr = llvm.mlir.constant(14 : i64) : i64
    %r = vl.syscall %nr(%how, %set, %old, %sigsetsize) : i64
    llvm.return %r : i64
  }


  llvm.func @sys_rt_sigtimedwait(%set: i64, %info: i64, %timeout: i64, %sigsetsize: i64) -> i64 {
    %nr = llvm.mlir.constant(128 : i64) : i64
    %r = vl.syscall %nr(%set, %info, %timeout, %sigsetsize) : i64
    llvm.return %r : i64
  }
  llvm.func @sys_mmap(%size: i64) -> i64 {
    %nr = llvm.mlir.constant(9 : i64) : i64
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %prot = llvm.mlir.constant(3 : i64) : i64
    %flags = llvm.mlir.constant(34 : i64) : i64
    %m1 = llvm.mlir.constant(-1 : i64) : i64
    %r = vl.syscall %nr(%c0, %size, %prot, %flags, %m1, %c0) : i64
    llvm.return %r : i64
  }


  llvm.func @sys_mremap(%old: i64, %old_size: i64, %new_size: i64) -> i64 {
    %nr = llvm.mlir.constant(25 : i64) : i64
    %flags = llvm.mlir.constant(1 : i64) : i64
    %r = vl.syscall %nr(%old, %old_size, %new_size, %flags) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_exit(%code: i64) -> i64 {
    %nr = llvm.mlir.constant(231 : i64) : i64
    %r = vl.syscall %nr(%code) : i64
    llvm.return %r : i64
  }
  llvm.func @sys_kill(%pid: i64, %sig: i64) -> i64 {
    %nr = llvm.mlir.constant(62 : i64) : i64
    %r = vl.syscall %nr(%pid, %sig) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_openat(%dirfd: i64, %path: i64, %flags: i64, %mode: i64) -> i64 {
    %nr = llvm.mlir.constant(257 : i64) : i64
    %r = vl.syscall %nr(%dirfd, %path, %flags, %mode) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_getdents64(%fd: i64, %buf: i64, %len: i64) -> i64 {
    %nr = llvm.mlir.constant(217 : i64) : i64
    %r = vl.syscall %nr(%fd, %buf, %len) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_statx(%dirfd: i64, %path: i64, %flags: i64, %mask: i64, %buf: i64) -> i64 {
    %nr = llvm.mlir.constant(332 : i64) : i64
    %r = vl.syscall %nr(%dirfd, %path, %flags, %mask, %buf) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_readlinkat(%dirfd: i64, %path: i64, %buf: i64, %size: i64) -> i64 {
    %nr = llvm.mlir.constant(267 : i64) : i64
    %r = vl.syscall %nr(%dirfd, %path, %buf, %size) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_mkdirat(%dirfd: i64, %path: i64, %mode: i64) -> i64 {
    %nr = llvm.mlir.constant(258 : i64) : i64
    %r = vl.syscall %nr(%dirfd, %path, %mode) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_unlinkat(%dirfd: i64, %path: i64, %flags: i64) -> i64 {
    %nr = llvm.mlir.constant(263 : i64) : i64
    %r = vl.syscall %nr(%dirfd, %path, %flags) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_renameat2(%oldfd: i64, %oldpath: i64, %newfd: i64, %newpath: i64, %flags: i64) -> i64 {
    %nr = llvm.mlir.constant(316 : i64) : i64
    %r = vl.syscall %nr(%oldfd, %oldpath, %newfd, %newpath, %flags) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_fchmodat(%dirfd: i64, %path: i64, %mode: i64, %flags: i64) -> i64 {
    %nr = llvm.mlir.constant(268 : i64) : i64
    %r = vl.syscall %nr(%dirfd, %path, %mode, %flags) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_symlinkat(%target: i64, %dirfd: i64, %path: i64) -> i64 {
    %nr = llvm.mlir.constant(266 : i64) : i64
    %r = vl.syscall %nr(%target, %dirfd, %path) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_chdir(%path: i64) -> i64 {
    %nr = llvm.mlir.constant(80 : i64) : i64
    %r = vl.syscall %nr(%path) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_getcwd(%buf: i64, %size: i64) -> i64 {
    %nr = llvm.mlir.constant(79 : i64) : i64
    %r = vl.syscall %nr(%buf, %size) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_fork() -> i64 {
    %nr = llvm.mlir.constant(57 : i64) : i64
    %r = vl.syscall %nr() : i64
    llvm.return %r : i64
  }

  llvm.func @sys_execve(%path: i64, %argv: i64, %envp: i64) -> i64 {
    %nr = llvm.mlir.constant(59 : i64) : i64
    %r = vl.syscall %nr(%path, %argv, %envp) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_pipe2(%fds: i64, %flags: i64) -> i64 {
    %nr = llvm.mlir.constant(293 : i64) : i64
    %r = vl.syscall %nr(%fds, %flags) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_dup2(%old: i64, %new: i64) -> i64 {
    %nr = llvm.mlir.constant(33 : i64) : i64
    %r = vl.syscall %nr(%old, %new) : i64
    llvm.return %r : i64
  }

  llvm.func @sys_wait4(%pid: i64, %status: i64, %options: i64, %rusage: i64) -> i64 {
    %nr = llvm.mlir.constant(61 : i64) : i64
    %r = vl.syscall %nr(%pid, %status, %options, %rusage) : i64
    llvm.return %r : i64
  }

// ---------------------------------------------------------------------------
// Memory primitives.
//
// Private definitions must not interpose on the linked libraries' libc calls.
// ---------------------------------------------------------------------------
  llvm.func @memcmp(!llvm.ptr, !llvm.ptr, i64) -> i32

  llvm.func internal @memcpy(%dst: i64, %src: i64, %n: i64) -> i64 {
    llvm.inline_asm has_side_effects asm_dialect = att "cld\n\tmovq $2, %rcx\n\tmovq $1, %rsi\n\tmovq $0, %rdi\n\trep movsb", "r,r,r,~{rdi},~{rsi},~{rcx},~{flags},~{memory}" %dst, %src, %n : (i64,i64,i64) -> ()
    llvm.return %dst : i64
  }

  llvm.func internal @memset(%dst: i64, %value: i64, %n: i64) -> i64 {
    llvm.inline_asm has_side_effects asm_dialect = att "cld\n\tmovq $1, %rcx\n\tmovq $2, %rdi\n\tmovq $0, %rax\n\trep stosb", "r,r,r,~{rax},~{rcx},~{rdi},~{flags},~{memory}" %value, %n, %dst : (i64,i64,i64) -> ()
    llvm.return %dst : i64
  }

  llvm.func internal @memmove(%dst: i64, %src: i64, %n: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %c1 = llvm.mlir.constant(1 : i64) : i64
    %iszero = arith.cmpi eq, %n, %c0 : i64
    cf.cond_br %iszero, ^done, ^check
  ^check:
    %backward = arith.cmpi ult, %dst, %src : i64
    cf.cond_br %backward, ^forward, ^reverse
  ^forward:
    %fd = llvm.call @memcpy(%dst, %src, %n) : (i64,i64,i64) -> i64
    cf.br ^done
  ^reverse:
    %last = arith.subi %n, %c1 : i64
    %dend = arith.addi %dst, %last : i64
    %send = arith.addi %src, %last : i64
    llvm.inline_asm has_side_effects asm_dialect = att "std\n\tmovq $2, %rcx\n\tmovq $0, %rsi\n\tmovq $1, %rdi\n\trep movsb\n\tcld", "r,r,r,~{rdi},~{rsi},~{rcx},~{flags},~{memory}" %send, %dend, %n : (i64,i64,i64) -> ()
    cf.br ^done
  ^done:
    llvm.return %dst : i64
  }

// Write [addr, addr+len), retrying partial writes.  Returns the number of
// bytes actually written, or 0 for an invalid descriptor or a failed write.
  llvm.func @write_retry(%fd: i64, %addr: i64, %len: i64) -> i64 {
    %c0 = llvm.mlir.constant(0 : i64) : i64
    %valid = arith.cmpi sge, %fd, %c0 : i64
    cf.cond_br %valid, ^loop(%addr, %len, %c0 : i64, i64, i64), ^out(%c0 : i64)
  ^loop(%a: i64, %n: i64, %written: i64):
    %done = arith.cmpi ule, %n, %c0 : i64
    cf.cond_br %done, ^out(%written : i64), ^write
  ^write:
    %r = llvm.call @sys_write(%fd, %a, %n) : (i64,i64,i64) -> i64
    %bad = arith.cmpi sle, %r, %c0 : i64
    cf.cond_br %bad, ^out(%written : i64), ^advance
  ^advance:
    %a2 = arith.addi %a, %r : i64
    %n2 = arith.subi %n, %r : i64
    %w2 = arith.addi %written, %r : i64
    cf.br ^loop(%a2, %n2, %w2 : i64, i64, i64)
  ^out(%w: i64):
    llvm.return %w : i64
  }

