#ifndef VIMLITE_OPS_TD
#define VIMLITE_OPS_TD

include "mlir/IR/OpBase.td"

def Vimlite_Dialect : Dialect {
  let name = "vl";
  let cppNamespace = "::vimlite";
  let summary = "Native syscall boundary for the vimlite text editor";
}

class Vimlite_Op<string mnemonic, list<Trait> traits = []>
    : Op<Vimlite_Dialect, mnemonic, traits>;

def Vimlite_SyscallOp : Vimlite_Op<"syscall"> {
  let summary = "Issue a raw x86-64 Linux system call";

  let arguments = (ins I64:$number, Variadic<I64>:$args);
  let results = (outs I64:$result);

  let assemblyFormat = "$number `(` $args `)` attr-dict `:` type($result)";

  let hasVerifier = 1;
}

#endif // VIMLITE_OPS_TD
