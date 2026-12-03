#ifndef VIMLITE_OPS_H
#define VIMLITE_OPS_H

#include "mlir/IR/BuiltinTypes.h"
#include "mlir/IR/Builders.h"
#include "mlir/IR/OpDefinition.h"
#include "mlir/IR/OpImplementation.h"

#include "vimlite/VimliteDialect.h"

#define GET_OP_CLASSES
#include "vimlite/VimliteOps.h.inc"

#endif // VIMLITE_OPS_H
