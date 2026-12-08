// Expose initialized ROM literals hidden behind the native word-address ABI.
#include "llvm/Analysis/ConstantFolding.h"
#include "llvm/Analysis/ScalarEvolutionExpressions.h"
#include "llvm/IR/InstIterator.h"
#include "llvm/Passes/PassBuilder.h"
#include "llvm/Transforms/IPO/GlobalDCE.h"
#include "llvm/Transforms/Scalar/LoopPassManager.h"
#include "llvm/Transforms/Utils/Local.h"

using namespace llvm;

namespace {
bool nativeCall(const CallInst *Call, StringRef Name) {
  return Call && Call->getCalledFunction() &&
         Call->getCalledFunction()->isDeclaration() &&
         Call->getCalledFunction()->getName() == Name && Call->arg_size() == 1 &&
         Call->getType()->isIntegerTy(16) && !Call->hasOperandBundles();
}

// A native address is a 16-bit integer, in words. Only resolve a proven
// __potados_address(global) + constant. Never infer a pointer from an integer.
GlobalVariable *constantWord(const SCEV *Expr, uint16_t &Offset) {
  Offset = 0;
  if (auto *Add = dyn_cast<SCEVAddExpr>(Expr)) {
    if (Add->getNumOperands() != 2)
      return nullptr;
    auto *C = dyn_cast<SCEVConstant>(Add->getOperand(0));
    if (!C)
      return nullptr;
    Offset = C->getAPInt().getZExtValue();
    Expr = Add->getOperand(1);
  }
  auto *Base = dyn_cast<SCEVUnknown>(Expr);
  auto *Call = Base ? dyn_cast<CallInst>(Base->getValue()) : nullptr;
  if (!nativeCall(Call, "__potados_address"))
    return nullptr;
  auto *G = dyn_cast<GlobalVariable>(Call->getArgOperand(0));
  return G && G->isConstant() && G->hasDefinitiveInitializer() ? G : nullptr;
}

// The address operation computes a register value without reading RAM.
// LICM can hoist it out of a loop even when the loop executes zero times.
struct DescribeNativeAddress : PassInfoMixin<DescribeNativeAddress> {
  PreservedAnalyses run(Module &M, ModuleAnalysisManager &) {
    auto *F = M.getFunction("__potados_address");
    if (!M.getModuleFlag("potados.word-addressed") || !F || !F->isDeclaration() ||
        F->arg_size() != 1 || !F->getArg(0)->getType()->isPointerTy() ||
        !F->getReturnType()->isIntegerTy(16))
      return PreservedAnalyses::all();
    F->setDoesNotAccessMemory();
    F->setDoesNotThrow();
    F->addFnAttr(Attribute::WillReturn);
    F->addFnAttr(Attribute::Speculatable);
    return PreservedAnalyses::none();
  }
};

struct FoldConstantWords : PassInfoMixin<FoldConstantWords> {
  PreservedAnalyses run(Function &F, FunctionAnalysisManager &AM) {
    if (!F.getParent()->getModuleFlag("potados.word-addressed"))
      return PreservedAnalyses::all();
    auto &SE = AM.getResult<ScalarEvolutionAnalysis>(F);
    const DataLayout &DL = F.getDataLayout();
    SmallVector<CallInst *> Folded;
    for (Instruction &I : instructions(F)) {
      auto *Load = dyn_cast<CallInst>(&I);
      if (!nativeCall(Load, "__potados_load_word") ||
          !Load->getArgOperand(0)->getType()->isIntegerTy(16))
        continue;
      uint16_t Word;
      auto *G = constantWord(SE.getSCEV(Load->getArgOperand(0)), Word);
      if (!G || Word >= 0x8000 ||
          2u * Word + 2 > DL.getTypeAllocSize(G->getValueType()))
        continue;
      // Relocations are native word addresses too; do not reinterpret a
      // symbolic LLVM pointer initializer as an integer immediate.
      auto *Value = dyn_cast_or_null<ConstantInt>(ConstantFoldLoadFromConst(
          G->getInitializer(), Load->getType(),
          APInt(DL.getIndexSizeInBits(0), 2u * Word), DL));
      if (Value) {
        SE.forgetValue(Load);
        Load->replaceAllUsesWith(Value);
        Folded.push_back(Load);
      }
    }
    for (CallInst *Load : Folded) {
      auto *Addr = dyn_cast<Instruction>(Load->getArgOperand(0));
      Load->eraseFromParent();
      if (Addr)
        RecursivelyDeleteTriviallyDeadInstructions(Addr);
    }
    return Folded.empty() ? PreservedAnalyses::all() : PreservedAnalyses::none();
  }
};

// A small fixed-trip traversal can consume the table directly as immediates.
// Let LLVM clone the loop and simplify induction expressions and control flow.
struct UnrollConstantTable : PassInfoMixin<UnrollConstantTable> {
  PreservedAnalyses run(Loop &L, LoopAnalysisManager &,
                        LoopStandardAnalysisResults &AR, LPMUpdater &) {
    if (!L.getHeader()->getModule()->getModuleFlag("potados.word-addressed") ||
        !L.isInnermost() || hasUnrollTransformation(&L) != TM_Unspecified)
      return PreservedAnalyses::all();
    unsigned Trips = AR.SE.getSmallConstantTripCount(&L);
    if (!Trips || Trips > 64)
      return PreservedAnalyses::all();
    unsigned BodySize = 0;
    for (BasicBlock *BB : L.blocks())
      BodySize += BB->size();
    if (BodySize > 1024 / Trips)
      return PreservedAnalyses::all();
    for (BasicBlock *BB : L.blocks())
      for (Instruction &I : *BB) {
        auto *Load = dyn_cast<CallInst>(&I);
        if (!nativeCall(Load, "__potados_load_word") ||
            !Load->getArgOperand(0)->getType()->isIntegerTy(16))
          continue;
        auto *Index = dyn_cast<SCEVAddRecExpr>(AR.SE.getSCEV(Load->getArgOperand(0)));
        uint16_t Offset;
        if (!Index || Index->getLoop() != &L || !Index->isAffine() ||
            !isa<SCEVConstant>(Index->getStepRecurrence(AR.SE)))
          continue;
        auto *Table = constantWord(Index->getStart(), Offset);
        if (Table && Table->hasLocalLinkage()) {
          addStringMetadataToLoop(&L, "llvm.loop.unroll.full");
          return getLoopPassPreservedAnalyses();
        }
      }
    return PreservedAnalyses::all();
  }
};
} // namespace

void registerPotadosConstantPasses(PassBuilder &PB) {
  PB.registerPipelineStartEPCallback([](ModulePassManager &MPM, OptimizationLevel Level) {
    if (Level != OptimizationLevel::O0)
      MPM.addPass(DescribeNativeAddress());
  });
  PB.registerLateLoopOptimizationsEPCallback(
      [](LoopPassManager &LPM, OptimizationLevel) {
        LPM.addPass(UnrollConstantTable());
      });
  PB.registerPeepholeEPCallback([](FunctionPassManager &FPM, OptimizationLevel) {
    FPM.addPass(FoldConstantWords());
  });
  PB.registerOptimizerLastEPCallback(
      [](ModulePassManager &MPM, OptimizationLevel Level, ThinOrFullLTOPhase) {
        if (Level != OptimizationLevel::O0) {
          MPM.addPass(createModuleToFunctionPassAdaptor(FoldConstantWords()));
          MPM.addPass(GlobalDCEPass());
        }
      });
}
