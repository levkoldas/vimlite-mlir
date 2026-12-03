// vlc - the vimlite MLIR compiler driver.
//
// Pipeline:
//   src/editor/**/*.mlir (listed in src/modules.txt)
//     -> MLIR passes (canonicalize, CSE, SCF/CF/arith/func -> LLVM)
//     -> vl-lower-syscall  (vl.syscall -> llvm.inline_asm "syscall")
//     -> LLVM IR
//     -> LLVM IR optimization
//     -> native x86-64 object
//
// Emit position-independent code so native objects can be linked as a PIE.

#include "vimlite/Passes.h"
#include "vimlite/VimliteDialect.h"

#include "mlir/Conversion/ArithToLLVM/ArithToLLVM.h"
#include "mlir/Conversion/ControlFlowToLLVM/ControlFlowToLLVM.h"
#include "mlir/Conversion/FuncToLLVM/ConvertFuncToLLVMPass.h"
#include "mlir/Conversion/ReconcileUnrealizedCasts/ReconcileUnrealizedCasts.h"
#include "mlir/Conversion/SCFToControlFlow/SCFToControlFlow.h"
#include "mlir/Dialect/Arith/IR/Arith.h"
#include "mlir/Dialect/ControlFlow/IR/ControlFlow.h"
#include "mlir/Dialect/Func/IR/FuncOps.h"
#include "mlir/Dialect/LLVMIR/LLVMDialect.h"
#include "mlir/Dialect/SCF/IR/SCF.h"
#include "mlir/IR/BuiltinOps.h"
#include "mlir/IR/Diagnostics.h"
#include "mlir/IR/MLIRContext.h"
#include "mlir/IR/Verifier.h"
#include "mlir/Pass/PassManager.h"
#include "mlir/Parser/Parser.h"
#include "mlir/Target/LLVMIR/Dialect/Builtin/BuiltinToLLVMIRTranslation.h"
#include "mlir/Target/LLVMIR/Dialect/LLVMIR/LLVMToLLVMIRTranslation.h"
#include "mlir/Target/LLVMIR/Export.h"
#include "mlir/Transforms/Passes.h"

#include "llvm/ADT/STLExtras.h"
#include "llvm/ADT/SmallVector.h"
#include "llvm/Analysis/CGSCCPassManager.h"
#include "llvm/Passes/StandardInstrumentations.h"
#include "llvm/Analysis/LoopAnalysisManager.h"
#include "llvm/IR/DataLayout.h"
#include "llvm/IR/DiagnosticHandler.h"
#include "llvm/IR/Function.h"
#include "llvm/IR/LegacyPassManager.h"
#include "llvm/IR/LLVMContext.h"
#include "llvm/IR/Module.h"
#include "llvm/MC/MCSubtargetInfo.h"
#include "llvm/MC/TargetRegistry.h"
#include "llvm/Passes/PassBuilder.h"
#include "llvm/Support/CommandLine.h"
#include "llvm/Support/Error.h"
#include "llvm/Support/FileSystem.h"
#include "llvm/Support/MemoryBuffer.h"
#include "llvm/Support/SmallVectorMemoryBuffer.h"
#include "llvm/Support/SourceMgr.h"
#include "llvm/Support/TargetSelect.h"
#include "llvm/Support/raw_ostream.h"
#include "llvm/IR/PassTimingInfo.h"
#include "llvm/Target/TargetMachine.h"
#include "llvm/Target/TargetOptions.h"
#include "llvm/TargetParser/Host.h"
#include "llvm/TargetParser/X86TargetParser.h"

#include <memory>
#include <optional>
#include <string>
#include <system_error>
#include <utility>
#include <unistd.h>

namespace cl = llvm::cl;

static cl::list<std::string> inputFiles(cl::Positional,
                                        cl::desc("<source.mlir>... ('-' for stdin)"),
                                        cl::OneOrMore,
                                        cl::value_desc("source.mlir"));
static cl::opt<std::string> outputFile(
    "o", cl::desc("Output object file ('-' for stdout)"), cl::value_desc("path"));
static cl::opt<bool> emitLLVM("emit-llvm",
                              cl::desc("Print optimized LLVM IR to stdout"));
static cl::opt<bool> printMLIR("print-mlir",
                               cl::desc("Print MLIR after the pass pipeline"));
static cl::opt<int> optLevel("O", cl::desc("LLVM IR optimization level (0-3)"),
                             cl::Prefix, cl::init(2));
static cl::opt<bool> verifyOnly("verify",
                                cl::desc("Only parse and verify the input"));
static cl::opt<bool> nativeCPU("native",
                               cl::desc("Use host CPU and features for codegen"),
                               cl::init(true));
static cl::opt<std::string> targetCPU(
    "cpu", cl::desc("Use the specified CPU instead of host autodetection"),
    cl::init(""));
static cl::opt<std::string> targetFeatures(
    "features",
    cl::desc("Override autodetected features (empty uses CPU defaults)"));
static cl::opt<int> codegenOpt("cg-opt", cl::desc("Codegen opt level (0-3)"),
                              cl::init(3));
static cl::opt<bool> noVerify("no-verify",
                              cl::desc("Skip per-pass MLIR verification"));
static cl::opt<bool> symbolDCE("symbol-dce",
                              cl::desc("Run MLIR symbol DCE after lowering"));
static cl::opt<int> licmCap(
    "licm-cap", cl::desc("Override LICM MemorySSA access cap (-1 for default)"),
    cl::init(-1));
static cl::opt<bool> cgProfile(
    "cg-profile", cl::desc("Emit call graph profile data for the linker"),
    cl::init(true));

[[noreturn]] static void reportError(llvm::Twine message) {
  auto &out = llvm::errs();
  out << "vlc: " << message << "\n";
  // A failed diagnostic (for example, closed stderr) must not replace the
  // original failure when LLVM destroys its standard error stream.
  out.clear_error();
  std::exit(1);
}

static void reportIfError(llvm::Error error) {
  if (error)
    reportError(llvm::toString(std::move(error)));
}

static void printMLIRDiagnostic(const mlir::Diagnostic &diagnostic) {
  auto &out = llvm::errs();
  const mlir::Location location = diagnostic.getLocation();
  auto file = location->findInstanceOf<mlir::FileLineColRange>();
  if (file && file.getStartLine()) {
    llvm::StringRef name = file.getFilename().getValue();
    // A raw location fits the compiler diagnostic convention only if the
    // filename can appear on one line without terminal control characters.
    if (!name.empty() && !llvm::any_of(name, [](unsigned char ch) {
          return ch < 0x20 || ch == 0x7f;
        })) {
      out << name << ':' << file.getStartLine() << ':';
      if (file.getStartColumn())
        out << file.getStartColumn() << ':';
      out << ' ';
    } else {
      out << location << ": ";
    }
  } else if (!llvm::isa<mlir::UnknownLoc>(location)) {
    out << location << ": ";
  }

  switch (diagnostic.getSeverity()) {
  case mlir::DiagnosticSeverity::Error:
    out << "error: ";
    break;
  case mlir::DiagnosticSeverity::Warning:
    out << "warning: ";
    break;
  case mlir::DiagnosticSeverity::Remark:
    out << "remark: ";
    break;
  case mlir::DiagnosticSeverity::Note:
    out << "note: ";
    break;
  }
  diagnostic.print(out);
  out << '\n';
}

static llvm::Error makeWriteError(std::error_code error,
                                  const llvm::Twine &destination) {
  if (error)
    return llvm::createStringError(
        error, "cannot write " + destination + ": " + error.message());
  return llvm::Error::success();
}

static llvm::Error takeWriteError(llvm::raw_fd_ostream &stream,
                                  const llvm::Twine &destination) {
  const std::error_code error = stream.error();
  stream.clear_error();
  return makeWriteError(error, destination);
}

static void validateTargetCPU(llvm::StringRef cpu, const llvm::Twine &origin) {
  if (!cpu.empty() && cpu != "generic" &&
      llvm::X86::parseArchX86(cpu, /*Only64Bit=*/true) == llvm::X86::CK_None)
    reportError(origin + ": unknown x86-64 CPU '" + cpu + "'");
}

static void validateTargetFeatures(
    llvm::StringRef features, const llvm::Twine &origin,
    const llvm::MCSubtargetInfo &subtarget) {
  if (features.empty())
    return;
  if (!llvm::Target::isValidFeatureListFormat(features))
    reportError(origin + " expects a comma-separated list of +feature or -feature");

  const auto supported = subtarget.getAllProcessorFeatures();
  while (!features.empty()) {
    auto [flag, remaining] = features.split(',');
    features = remaining;
    llvm::StringRef name = flag.drop_front();
    auto feature = llvm::lower_bound(supported, name);
    if (feature == supported.end() || name != feature->key())
      reportError(origin + ": unknown x86-64 feature '" + name + "'");
    if (name == "16bit-mode" || name == "32bit-mode" ||
        name == "64bit-mode" || name == "x32" || name == "64bit")
      reportError(origin + ": feature '" + name +
                  "' cannot override the Linux x86-64 ABI");
  }
}

namespace {

namespace fs = llvm::sys::fs;

struct NativeCompilation {
  std::optional<llvm::LLVMContext> llvmContext;
  std::unique_ptr<llvm::TargetMachine> targetMachine;
  std::unique_ptr<llvm::Module> llvmModule;
  llvm::SmallVector<std::pair<fs::UniqueID, llvm::StringRef>, 8> inputIdentities;
  std::optional<fs::UniqueID> irOutputIdentity;

  std::shared_ptr<llvm::SourceMgr> readSource(llvm::StringRef path);
  llvm::Error checkInputAlias(const fs::file_status &status,
                              const llvm::Twine &destination) const;
  llvm::Error checkIROutputAlias(const fs::file_status &status) const;

  int lowerMLIR();
  int optimizeAndEmit();
};

std::shared_ptr<llvm::SourceMgr>
NativeCompilation::readSource(llvm::StringRef path) {
  const bool fromStdin = path == "-";
  int fd = STDIN_FILENO;
  if (!fromStdin)
    if (std::error_code error = fs::openFileForRead(path, fd))
      reportError("cannot read '" + path + "': " + error.message());

  fs::file_status status;
  if (std::error_code error = fs::status(fd, status))
    reportError("cannot read '" + path + "': " + error.message());
  const bool isRegular = fs::is_regular_file(status);
  if (isRegular)
    inputIdentities.emplace_back(status.getUniqueID(), path);

  auto buffer = [&]() -> llvm::ErrorOr<std::unique_ptr<llvm::MemoryBuffer>> {
    if (!fromStdin && ((isRegular && status.getSize() != 0) ||
                       status.type() == fs::file_type::block_file))
      return llvm::MemoryBuffer::getOpenFile(fd, path, status.getSize());

    // Some regular files (e.g. procfs entries) report zero size despite
    // containing data. Read from this descriptor rather than reopening it.
    llvm::SmallVector<char, 0> contents;
    if (llvm::Error error = fs::readNativeFileToEOF(fd, contents))
      return llvm::errorToErrorCode(std::move(error));
    return std::make_unique<llvm::SmallVectorMemoryBuffer>(
        std::move(contents), fromStdin ? llvm::StringRef("<stdin>") : path);
  }();
  const std::error_code closeError =
      fromStdin ? std::error_code{} : fs::closeFile(fd);
  if (std::error_code error = buffer.getError())
    reportError("cannot read '" + path + "': " + error.message());
  if (closeError)
    reportError("cannot close '" + path + "': " + closeError.message());
  auto source = std::make_shared<llvm::SourceMgr>();
  source->AddNewSourceBuffer(std::move(*buffer), llvm::SMLoc());
  return source;
}

llvm::Error NativeCompilation::checkInputAlias(
    const fs::file_status &status, const llvm::Twine &destination) const {
  if (fs::is_regular_file(status)) {
    const auto outputID = status.getUniqueID();
    for (const auto &[id, path] : inputIdentities)
      if (id == outputID)
        return llvm::createStringError(
            "output " + destination + " is the same file as input '" + path +
            "'");
  }
  return llvm::Error::success();
}

llvm::Error
NativeCompilation::checkIROutputAlias(const fs::file_status &status) const {
  if (irOutputIdentity && *irOutputIdentity == status.getUniqueID())
    return llvm::createStringError(
        "cannot write IR and the object to the same destination: '" +
        llvm::Twine(outputFile.getValue()) + "'");
  return llvm::Error::success();
}

int NativeCompilation::lowerMLIR() {
  mlir::DialectRegistry registry;
  registry.insert<mlir::arith::ArithDialect, mlir::cf::ControlFlowDialect,
                  mlir::func::FuncDialect, mlir::scf::SCFDialect,
                  mlir::LLVM::LLVMDialect, vimlite::VimliteDialect>();
  mlir::registerBuiltinDialectTranslation(registry);
  mlir::registerLLVMDialectTranslation(registry);

  mlir::MLIRContext context(registry);
  // Format locations without reopening files named by IR location attributes.
  mlir::ScopedDiagnosticHandler diagnostics(&context, [](mlir::Diagnostic &diag) {
    printMLIRDiagnostic(diag);
    for (const mlir::Diagnostic &note : diag.getNotes())
      printMLIRDiagnostic(note);
  });

  // A single source can be a complete module. Multiple sources are fragments
  // parsed separately so diagnostics retain the originating file.
  mlir::ParserConfig parserConfig(&context, /*verifyAfterParse=*/false);
  mlir::OwningOpRef<mlir::ModuleOp> module;
  if (inputFiles.size() == 1) {
    const std::string &path = inputFiles.front();
    module = mlir::parseSourceFile<mlir::ModuleOp>(readSource(path), parserConfig);
    if (!module)
      reportError("failed to parse '" + path + "'");
  } else {
    module = mlir::ModuleOp::create(mlir::UnknownLoc::get(&context));
    for (const std::string &path : inputFiles) {
      if (mlir::failed(
              mlir::parseSourceFile(readSource(path), module->getBody(),
                                    parserConfig)))
        reportError("failed to parse '" + path + "'");
    }
  }

  // Bytecode may use LLVM discardable attributes without any LLVM operations
  // to load the dialect and enable its attribute verifier.
  context.loadDialect<mlir::LLVM::LLVMDialect>();
  if (mlir::failed(mlir::verify(*module)))
    reportError("module verification failed");

  const llvm::StringRef tripleName =
      mlir::LLVM::LLVMDialect::getTargetTripleAttrName();
  auto checkedModules = module->walk<mlir::WalkOrder::PreOrder>(
      [&](mlir::ModuleOp op) {
        if (auto attr = op->getAttr(tripleName);
            attr && !llvm::isa<mlir::StringAttr>(attr)) {
          op.emitOpError("expected 'llvm.target_triple' to be a string");
          return mlir::WalkResult::interrupt();
        }
        // LLVM export only emits symbols from the outermost module.
        if (!verifyOnly && op != *module) {
          op.emitOpError("nested modules cannot be emitted as a native object");
          return mlir::WalkResult::interrupt();
        }
        return mlir::WalkResult::advance();
      });
  if (checkedModules.wasInterrupted())
    return 1;
  if (verifyOnly)
    return 0;

  if (outputFile == "-" || printMLIR || emitLLVM) {
    fs::file_status stdoutStatus;
    if (std::error_code error = fs::status(STDOUT_FILENO, stdoutStatus))
      reportError("cannot inspect stdout: " + error.message());
    reportIfError(checkInputAlias(stdoutStatus, "stdout"));
    if (outputFile != "-") {
      // Catch aliases before printing IR and recheck the opened output later.
      irOutputIdentity = stdoutStatus.getUniqueID();
      const auto &path = outputFile.getValue();
      fs::file_status outputStatus;
      if (std::error_code error = fs::status(path, outputStatus)) {
        // A missing destination will be created only after code generation.
        if (error != std::errc::no_such_file_or_directory)
          reportError("cannot inspect output '" + llvm::Twine(path) +
                      "': " + error.message());
      } else {
        reportIfError(checkIROutputAlias(outputStatus));
      }
    }
  }

  auto sourceTriple = (*module)->getAttrOfType<mlir::StringAttr>(tripleName);
  llvm::Triple triple(sourceTriple && !sourceTriple.getValue().empty()
                          ? sourceTriple.getValue()
                          : llvm::sys::getDefaultTargetTriple());
  if (!triple.isX86_64() || !triple.isOSLinux() || !triple.isOSBinFormatELF() ||
      triple.isX32() || triple.isLFI())
    reportError("expected a Linux x86-64 ELF target, got '" + triple.str() + "'");

  llvm::InitializeNativeTarget();
  llvm::InitializeNativeTargetAsmPrinter();
  llvm::InitializeNativeTargetAsmParser();

  std::string targetError;
  const llvm::Target *target = llvm::TargetRegistry::lookupTarget(triple, targetError);
  if (!target)
    reportError("no target for '" + triple.str() + "': " + targetError);

  validateTargetCPU(targetCPU.getValue(), "-cpu");
  const bool useHostCPU = nativeCPU && targetCPU.empty();
  llvm::StringRef cpu = targetCPU.getValue();
  if (cpu.empty())
    cpu = useHostCPU ? llvm::sys::getHostCPUName() : llvm::StringRef("generic");

  std::string hostFeatures;
  llvm::StringRef features = targetFeatures.getValue();
  if (!features.empty()) {
    std::unique_ptr<llvm::MCSubtargetInfo> subtarget(
        target->createMCSubtargetInfo(triple, "generic", ""));
    validateTargetFeatures(features, "-features", *subtarget);
  } else if (useHostCPU && targetFeatures.getNumOccurrences() == 0) {
    llvm::raw_string_ostream stream(hostFeatures);
    for (const auto &feature : llvm::sys::getHostCPUFeatures()) {
      if (!hostFeatures.empty())
        stream << ',';
      stream << (feature.second ? '+' : '-') << feature.first();
    }
    features = hostFeatures;
  }

  auto cgLevel = static_cast<llvm::CodeGenOptLevel>(codegenOpt.getValue());
  targetMachine.reset(target->createTargetMachine(
      triple, cpu, features, llvm::TargetOptions(), llvm::Reloc::PIC_,
      std::nullopt, cgLevel));
  if (!targetMachine)
    reportError("could not create target machine");

  // LLVM export folds constants using the layout it sees at translation time.
  const llvm::StringRef layoutName =
      mlir::LLVM::LLVMDialect::getDataLayoutAttrName();
  if (auto attr = (*module)->getAttrOfType<mlir::StringAttr>(layoutName);
      attr && !attr.getValue().empty() &&
      !targetMachine->isCompatibleDataLayout(llvm::DataLayout(attr.getValue()))) {
    module->emitOpError(
        "LLVM data layout is incompatible with the Linux x86-64 target");
    return 1;
  }
  const llvm::DataLayout layout = targetMachine->createDataLayout();
  (*module)->setAttr(layoutName, mlir::StringAttr::get(
                                     &context, layout.getStringRepresentation()));
  (*module)->setAttr(tripleName, mlir::StringAttr::get(&context, triple.str()));

  mlir::PassManager pm(&context);
  pm.enableVerifier(!noVerify);
  if (llvm::TimePassesIsEnabled)
    pm.enableTiming();
  pm.addPass(mlir::createCanonicalizerPass());
  pm.addPass(mlir::createCSEPass());
  const bool hasFunc = context.getLoadedDialect<mlir::func::FuncDialect>();
  if (hasFunc)
    pm.addNestedPass<mlir::func::FuncOp>(mlir::createCanonicalizerPass());
  if (context.getLoadedDialect<mlir::scf::SCFDialect>())
    pm.addPass(mlir::createSCFToControlFlowPass());
  pm.addPass(mlir::createConvertControlFlowToLLVMPass());
  pm.addPass(mlir::createArithToLLVMConversionPass());
  if (hasFunc)
    pm.addPass(mlir::createConvertFuncToLLVMPass());
  if (context.getLoadedDialect<vimlite::VimliteDialect>())
    pm.addPass(vimlite::createLowerVimlitePass());
  pm.addPass(mlir::createReconcileUnrealizedCastsPass());
  pm.addPass(mlir::createCanonicalizerPass());
  pm.addPass(mlir::createCSEPass());
  if (symbolDCE)
    pm.addPass(mlir::createSymbolDCEPass());

  if (mlir::failed(pm.run(*module)))
    reportError("MLIR lowering pipeline failed");

  if (printMLIR) {
    auto &out = llvm::outs();
    module->print(out);
    out << '\n';
    out.flush();
    reportIfError(takeWriteError(out, "IR to stdout"));
  }

  llvmModule =
      mlir::translateModuleToLLVMIR(*module, llvmContext.emplace(), "vimlite");
  if (!llvmModule)
    reportError("translation to LLVM IR failed");

  // LLVM function attributes override the target machine's defaults. Check
  // exported attributes, including those supplied via MLIR passthrough.
  const auto &subtarget = targetMachine->getMCSubtargetInfo();
  for (llvm::Function &function : *llvmModule) {
    auto cpuAttr = function.getFnAttribute("target-cpu");
    if (cpuAttr.isValid())
      validateTargetCPU(cpuAttr.getValueAsString(),
                        "target-cpu on function '" + function.getName() + "'");
    if (auto attr = function.getFnAttribute("tune-cpu"); attr.isValid()) {
      llvm::StringRef tune = attr.getValueAsString();
      if (!tune.empty() && !subtarget.isCPUStringValid(tune))
        reportError("tune-cpu on function '" + function.getName() +
                    "': unknown x86 tuning CPU '" + tune + "'");
    }
    if (auto attr = function.getFnAttribute("target-features"); attr.isValid())
      validateTargetFeatures(
          attr.getValueAsString(),
          "target-features on function '" + function.getName() + "'",
          subtarget);
    else if (cpuAttr.isValid() && !hostFeatures.empty())
      // CPU overrides use their own default features, not detected host bits.
      function.addFnAttr("target-features", "");
  }
  return 0;
}

int NativeCompilation::optimizeAndEmit() {
  llvm::LLVMContext &context = *llvmContext;

  // Run LLVM's per-module middle-end before native code generation.
  {
    llvm::LoopAnalysisManager loopAM;
    llvm::FunctionAnalysisManager functionAM;
    llvm::CGSCCAnalysisManager cgsccAM;
    llvm::ModuleAnalysisManager moduleAM;
    llvm::PassInstrumentationCallbacks pic;
    llvm::StandardInstrumentations instrumentations(context, false);
    instrumentations.registerCallbacks(pic, &moduleAM);
    llvm::PipelineTuningOptions pto;
    pto.LoopInterleaving = optLevel >= 2;
    pto.LoopVectorization = optLevel >= 2;
    pto.SLPVectorization = optLevel >= 2;
    pto.LoopInterchange = true;
    pto.LoopFusion = true;
    pto.MergeFunctions = true;
    if (licmCap >= 0)
      pto.LicmMssaOptCap = static_cast<unsigned>(licmCap);
    pto.CallGraphProfile = cgProfile;
    llvm::PassBuilder passBuilder(targetMachine.get(), pto, std::nullopt, &pic);

    passBuilder.registerModuleAnalyses(moduleAM);
    passBuilder.registerCGSCCAnalyses(cgsccAM);
    passBuilder.registerFunctionAnalyses(functionAM);
    passBuilder.registerLoopAnalyses(loopAM);
    passBuilder.crossRegisterProxies(loopAM, functionAM, cgsccAM, moduleAM);

    llvm::OptimizationLevel level = llvm::OptimizationLevel::O2;
    switch (optLevel) {
    case 0:
      level = llvm::OptimizationLevel::O0;
      break;
    case 1:
      level = llvm::OptimizationLevel::O1;
      break;
    case 2:
      level = llvm::OptimizationLevel::O2;
      break;
    case 3:
      level = llvm::OptimizationLevel::O3;
      break;
    }

    llvm::ModulePassManager modulePM =
        passBuilder.buildPerModuleDefaultPipeline(level);
    modulePM.run(*llvmModule, moduleAM);
    if (llvm::TimePassesIsEnabled)
      instrumentations.getTimePasses().print();
  }
  if (context.getDiagHandlerPtr()->HasErrors)
    return 1;

  if (emitLLVM) {
    auto &out = llvm::outs();
    llvmModule->print(out, nullptr);
    out.flush();
    reportIfError(takeWriteError(out, "IR to stdout"));
  }

  // Stage the ELF so assembler failures cannot create or truncate the output.
  // This also allows header fixups when the destination is nonseekable or
  // stdout is pre-positioned or opened with O_APPEND.
  llvm::SmallVector<char, 0> buffer;
  {
    llvm::raw_svector_ostream buffered(buffer);
    llvm::legacy::PassManager codegen;
    if (targetMachine->addPassesToEmitFile(codegen, buffered, nullptr,
                                          llvm::CodeGenFileType::ObjectFile))
      reportError("target cannot emit an object file");
    codegen.run(*llvmModule);
  }
  if (context.getDiagHandlerPtr()->HasErrors)
    return 1;

  llvm::StringRef object(buffer.data(), buffer.size());
  if (outputFile == "-") {
    auto &out = llvm::outs();
    out.SetUnbuffered();
    out << object;
    reportIfError(takeWriteError(out, "object to stdout"));
    return 0;
  }

  // Check the file we will actually write, not a path that may have changed
  // since compilation started. Open without O_TRUNC until identity is known.
  const std::string &path = outputFile.getValue();
  int fd;
  reportIfError(makeWriteError(
      fs::openFileForWrite(path, fd, fs::CD_OpenAlways),
      "'" + llvm::Twine(path) + "'"));
  auto writeObject = [&](const llvm::Twine &destination) -> llvm::Error {
    fs::file_status status;
    if (std::error_code error = fs::status(fd, status))
      return makeWriteError(error, destination);
    if (llvm::Error error = checkIROutputAlias(status))
      return error;
    if (llvm::Error error = checkInputAlias(status, destination))
      return error;
    if (fs::is_regular_file(status))
      if (std::error_code error = fs::resize_file(fd, 0))
        return makeWriteError(error, destination);

    llvm::raw_fd_ostream out(fd, /*shouldClose=*/false, /*unbuffered=*/true);
    out << object;
    return takeWriteError(out, destination);
  };
  // Close the output before reporting errors: it can occupy a previously
  // closed stderr descriptor, and LLVM does not own standard descriptors.
  llvm::Error error = writeObject("'" + llvm::Twine(path) + "'");
  const auto closeError = fs::closeFile(fd);
  reportIfError(llvm::joinErrors(
      std::move(error), makeWriteError(closeError, "'" + llvm::Twine(path) + "'")));
  return 0;
}

} // namespace

int main(int argc, char **argv) {
  cl::ParseCommandLineOptions(argc, argv,
                              "vimlite MLIR compiler (MLIR -> native ELF object)\n");
  if (!verifyOnly && outputFile.empty())
    reportError("specify an output object with -o");
  if (optLevel < 0 || optLevel > 3)
    reportError("-O must be between 0 and 3");
  if (codegenOpt < 0 || codegenOpt > 3)
    reportError("-cg-opt must be between 0 and 3");
  if (licmCap < -1)
    reportError("-licm-cap must be -1 or nonnegative");
  if (!verifyOnly && outputFile == "-" && (emitLLVM || printMLIR))
    reportError("cannot print IR and write the object to stdout together");
  if (llvm::count(inputFiles, "-") > 1)
    reportError("standard input ('-') may only be specified once");
  NativeCompilation compilation;
  // Release the MLIR module, interned IR, and passes before LLVM optimization.
  int status = compilation.lowerMLIR();
  if (status == 0 && !verifyOnly)
    status = compilation.optimizeAndEmit();
  // Diagnostics are best effort. A failed stderr write must not make LLVM's
  // stream destructor replace the compiler's exit status.
  llvm::errs().clear_error();
  return status;
}
