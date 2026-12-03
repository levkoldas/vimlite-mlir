#ifndef VIMLITE_PASSES_H
#define VIMLITE_PASSES_H

#include <memory>

namespace mlir {
class Pass;
} // namespace mlir

namespace vimlite {

/// Lower every `vl.syscall` to an `llvm.inline_asm` x86-64 syscall.
std::unique_ptr<mlir::Pass> createLowerVimlitePass();

} // namespace vimlite

#endif // VIMLITE_PASSES_H
