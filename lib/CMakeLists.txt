add_mlir_dialect_library(VimliteDialect
  VimliteDialect.cpp
  LowerVimlite.cpp

  ADDITIONAL_HEADER_DIRS
  ${PROJECT_SOURCE_DIR}/include/vimlite

  DEPENDS
  VimliteOpsIncGen

  LINK_LIBS PUBLIC
  MLIRIR
  MLIRFunctionInterfaces
  MLIRSupport
  MLIRPass
  MLIRLLVMDialect
  MLIRTransforms
)
