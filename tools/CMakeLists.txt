add_executable(vlc vlc.cpp)
target_link_options(vlc PRIVATE -fuse-ld=lld)

target_link_libraries(vlc PRIVATE
  VimliteDialect
  MLIRIR
  MLIRParser
  MLIRPass
  MLIRTransforms
  MLIRAnalysis
  MLIRSCFDialect
  MLIRFuncDialect
  MLIRArithDialect
  MLIRControlFlowDialect
  MLIRLLVMDialect
  MLIRTargetLLVMIRExport
  MLIRBuiltinToLLVMIRTranslation
  MLIRLLVMToLLVMIRTranslation
  MLIRSCFToControlFlow
  MLIRControlFlowToLLVM
  MLIRArithToLLVM
  MLIRFuncToLLVM
  MLIRReconcileUnrealizedCasts
  LLVM
)

# The LLVM shared library lives next to the MLIR installation.
set_target_properties(vlc PROPERTIES
  BUILD_WITH_INSTALL_RPATH FALSE
  INSTALL_RPATH "${LLVM_LIBRARY_DIRS};${MLIR_LIBRARY_DIRS}")
