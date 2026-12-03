// End-to-end test of the `vl` dialect: two raw syscalls (write + exit),
// lowered by vlc to llvm.inline_asm and linked into a freestanding ELF.
llvm.mlir.global internal constant @message("mlir native\n") : !llvm.array<12 x i8>

llvm.func @_start() {
  %c0 = llvm.mlir.constant(0 : i64) : i64
  %one = llvm.mlir.constant(1 : i64) : i64
  %len = llvm.mlir.constant(12 : i64) : i64
  %exitnr = llvm.mlir.constant(60 : i64) : i64
  %msgp = llvm.mlir.addressof @message : !llvm.ptr
  %msg = llvm.ptrtoint %msgp : !llvm.ptr to i64

  %w = vl.syscall %one(%one, %msg, %len) : i64
  %e = vl.syscall %exitnr(%c0) : i64

  llvm.unreachable
}
