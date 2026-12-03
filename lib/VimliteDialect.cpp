#include "vimlite/VimliteDialect.h"
#include "vimlite/VimliteOps.h"

#include "mlir/IR/DialectImplementation.h"
#include "mlir/IR/OpImplementation.h"
#include "mlir/Interfaces/FunctionInterfaces.h"

#include "vimlite/VimliteDialect.cpp.inc"

namespace vimlite {

void VimliteDialect::initialize() {
  addOperations<
#define GET_OP_LIST
#include "vimlite/VimliteOps.cpp.inc"
      >();
}

} // namespace vimlite

#define GET_OP_CLASSES
#include "vimlite/VimliteOps.cpp.inc"

namespace vimlite {

mlir::LogicalResult SyscallOp::verify() {
  if (getArgs().size() > 6)
    return emitOpError("supports at most 6 syscall arguments, got ")
           << getArgs().size();
  auto *scope = (*this)->getParentWithTrait<mlir::OpTrait::IsIsolatedFromAbove>();
  if (!llvm::isa_and_present<mlir::FunctionOpInterface>(scope))
    return emitOpError("must be in a function body");
  return mlir::success();
}

} // namespace vimlite
