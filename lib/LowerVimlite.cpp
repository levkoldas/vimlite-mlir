#include "vimlite/Passes.h"
#include "vimlite/VimliteOps.h"

#include "mlir/Dialect/LLVMIR/LLVMDialect.h"
#include "mlir/IR/Builders.h"
#include "mlir/IR/BuiltinOps.h"
#include "mlir/Pass/Pass.h"

#include "llvm/ADT/ArrayRef.h"
#include "llvm/ADT/SmallString.h"

namespace {

/// Rewrite the editor's abstract syscall operation into the concrete x86-64
/// `syscall` instruction.  The Linux ABI uses rax for the number/result, and
/// rdi, rsi, rdx, r10, r8, r9 for arguments; rcx and r11 are clobbered.
struct LowerVimlitePass
    : public mlir::PassWrapper<LowerVimlitePass,
                               mlir::OperationPass<mlir::ModuleOp>> {
  MLIR_DEFINE_EXPLICIT_INTERNAL_INLINE_TYPE_ID(LowerVimlitePass)

  llvm::StringRef getArgument() const final { return "vl-lower-syscall"; }
  llvm::StringRef getDescription() const final {
    return "Lower vl.syscall to x86-64 inline assembly";
  }

  void getDependentDialects(mlir::DialectRegistry &registry) const override {
    registry.insert<mlir::LLVM::LLVMDialect>();
  }

  void runOnOperation() override {
    mlir::OpBuilder builder(&getContext());
    auto dialect = mlir::LLVM::AsmDialectAttr::get(
        &getContext(), mlir::LLVM::AsmDialect::AD_Intel);
    getOperation().walk([&](vimlite::SyscallOp op) {
      builder.setInsertionPoint(op);
      mlir::Location loc = op.getLoc();

      // Tie the syscall number to the rax output. Only constrain registers
      // actually used by this syscall; unset arguments are not passed.
      static constexpr llvm::StringLiteral argConstraints[] = {
          ",{rdi}", ",{rsi}", ",{rdx}", ",{r10}", ",{r8}", ",{r9}"};
      llvm::SmallString<80> constraints("={rax},0");
      for (llvm::StringRef reg : llvm::ArrayRef(argConstraints).take_front(
               op.getArgs().size()))
        constraints += reg;
      constraints += ",~{rcx},~{r11},~{flags},~{memory}";

      auto asmOp = mlir::LLVM::InlineAsmOp::create(
          builder, loc, op.getResult().getType(), op->getOperands(),
          /*asm_string=*/"syscall", constraints,
          /*has_side_effects=*/true, /*is_align_stack=*/false,
          mlir::LLVM::tailcallkind::TailCallKind::None,
          dialect, mlir::ArrayAttr());

      op.getResult().replaceAllUsesWith(asmOp.getResult(0));
      op.erase();
    });
  }
};

} // namespace

std::unique_ptr<mlir::Pass> vimlite::createLowerVimlitePass() {
  return std::make_unique<LowerVimlitePass>();
}
