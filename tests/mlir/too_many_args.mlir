// The verifier must reject more than six syscall arguments.
llvm.func @bad() -> i64 {
  %c0 = llvm.mlir.constant(0 : i64) : i64
  %c1 = llvm.mlir.constant(1 : i64) : i64
  %r = vl.syscall %c0(%c0, %c1, %c0, %c1, %c0, %c1, %c0) : i64
  llvm.return %r : i64
}
