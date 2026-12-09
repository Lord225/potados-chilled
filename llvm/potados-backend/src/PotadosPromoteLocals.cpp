// Expose private native-word locals to LLVM's ordinary SSA optimizations.
// Outside this pass, native addresses count cells and cannot be treated as
// LLVM pointers. Only replace calls when *every* use of the address is known.
#include "llvm/ADT/DenseMap.h"
#include "llvm/IR/Dominators.h"
#include "llvm/IR/IRBuilder.h"
#include "llvm/Passes/PassBuilder.h"
#include "llvm/Plugins/PassPlugin.h"
#include "llvm/Transforms/Scalar/DivRemPairs.h"
#include "llvm/Transforms/Scalar/SCCP.h"
#include "llvm/Transforms/Scalar/SimplifyCFG.h"
#include "llvm/Transforms/Utils/PromoteMemToReg.h"

using namespace llvm;

void registerPotadosConstantPasses(PassBuilder &PB);
void registerPotadosFastMathPasses(PassBuilder &PB);

namespace {
bool calls(const CallInst *Call, StringRef Name) {
  return Call && Call->getCalledFunction() &&
         Call->getCalledFunction()->isDeclaration() &&
         Call->getCalledFunction()->getName() == Name;
}

unsigned localWords(Type *Ty) {
  if (auto *Array = dyn_cast<ArrayType>(Ty)) {
    unsigned ElementWords = localWords(Array->getElementType());
    if (ElementWords && Array->getNumElements() <= 65536 / ElementWords)
      return Array->getNumElements() * ElementWords;
    return 0;
  }
  if (Ty->isIntegerTy(16) || Ty->isIntegerTy(32) || Ty->isIntegerTy(64))
    return Ty->getIntegerBitWidth() / 16;
  return 0;
}

bool exposeLocal(AllocaInst &Slot, SmallVectorImpl<AllocaInst *> &Slots) {
  unsigned Words = localWords(Slot.getAllocatedType());
  if (!Words || !Slot.isStaticAlloca() || Slot.isArrayAllocation())
    return false;

  SmallVector<std::pair<Instruction *, unsigned>> Addresses;
  SmallVector<std::pair<CallInst *, unsigned>> Accesses;
  for (User *U : Slot.users()) {
    auto *Address = dyn_cast<CallInst>(U);
    if (!calls(Address, "__potados_address") || Address->arg_size() != 1 ||
        Address->getArgOperand(0) != &Slot ||
        !Address->getType()->isIntegerTy(16) || Address->hasOperandBundles())
      return false;
    Addresses.emplace_back(Address, 0);
  }
  for (size_t I = 0; I < Addresses.size(); ++I) {
    auto [Address, Word] = Addresses[I];
    for (Use &U : Address->uses()) {
      if (auto *Add = dyn_cast<BinaryOperator>(U.getUser());
          Add && Add->getOpcode() == Instruction::Add) {
        auto *Offset = dyn_cast<ConstantInt>(Add->getOperand(1 - U.getOperandNo()));
        if (!Offset || Offset->getZExtValue() >= Words - Word)
          return false;
        Addresses.emplace_back(Add, Word + Offset->getZExtValue());
        continue;
      }

      auto *Access = dyn_cast<CallInst>(U.getUser());
      // An address stored as the value, even to its own slot, escapes.
      if (!Access || Access->hasOperandBundles() || !Access->isArgOperand(&U) ||
          Access->getArgOperandNo(&U) != 0)
        return false;
      bool Load = calls(Access, "__potados_load_word") &&
                  Access->arg_size() == 1 && Access->getType()->isIntegerTy(16);
      bool Store = calls(Access, "__potados_store_word") &&
                   Access->arg_size() == 2 && Access->getType()->isVoidTy() &&
                   Access->getArgOperand(1)->getType()->isIntegerTy(16);
      if (!Load && !Store)
        return false;
      Accesses.emplace_back(Access, Word);
    }
  }

  IRBuilder<> Entry(&Slot);
  bool Scalar = Slot.getAllocatedType()->isIntegerTy(16);
  SmallDenseMap<unsigned, AllocaInst *, 4> Cells;
  for (auto [Access, Word] : Accesses) {
    auto [It, Inserted] = Cells.try_emplace(Word, nullptr);
    if (Inserted) {
      It->second = Scalar ? &Slot : Entry.CreateAlloca(
          Entry.getInt16Ty(), nullptr, Slot.getName() + ".word" + Twine(Word));
      Slots.push_back(It->second);
    }
    IRBuilder<> B(Access);
    if (Access->getType()->isVoidTy())
      B.CreateStore(Access->getArgOperand(1), It->second);
    else
      Access->replaceAllUsesWith(B.CreateLoad(B.getInt16Ty(), It->second));
    Access->eraseFromParent();
  }
  for (auto [Address, Word] : llvm::reverse(Addresses))
    Address->eraseFromParent();
  if (!Scalar || Cells.empty())
    Slot.eraseFromParent();
  return true;
}

struct PromoteLocals : PassInfoMixin<PromoteLocals> {
  PreservedAnalyses run(Function &F, FunctionAnalysisManager &AM) {
    if (!F.getParent()->getModuleFlag("potados.word-addressed"))
      return PreservedAnalyses::all();
    SmallVector<AllocaInst *> Slots;
    SmallVector<AllocaInst *> Candidates;
    for (Instruction &I : F.getEntryBlock())
      if (auto *Slot = dyn_cast<AllocaInst>(&I))
        Candidates.push_back(Slot);
    bool Changed = false;
    for (AllocaInst *Slot : Candidates)
      Changed |= exposeLocal(*Slot, Slots);
    if (!Slots.empty())
      PromoteMemToReg(Slots, AM.getResult<DominatorTreeAnalysis>(F));
    return Changed ? PreservedAnalyses::none() : PreservedAnalyses::all();
  }
};

struct PairWordDivisions : PassInfoMixin<PairWordDivisions> {
  PreservedAnalyses run(Function &F, FunctionAnalysisManager &AM) {
    if (!F.getParent()->getModuleFlag("potados.word-addressed"))
      return PreservedAnalyses::all();
    return DivRemPairsPass().run(F, AM);
  }
};
} // namespace

extern "C" LLVM_EXTERNAL_VISIBILITY PassPluginLibraryInfo llvmGetPassPluginInfo() {
  return {LLVM_PLUGIN_API_VERSION, "Potados", LLVM_VERSION_STRING,
          [](PassBuilder &PB) {
            registerPotadosFastMathPasses(PB);
            PB.registerPipelineStartEPCallback(
                [](ModulePassManager &MPM, OptimizationLevel Level) {
                  if (Level == OptimizationLevel::O0)
                    return;
                  FunctionPassManager FPM;
                  FPM.addPass(PromoteLocals());
                  // Pair division and remainder while both still use the same
                  // SSA operands, before range simplification changes signs.
                  FPM.addPass(PairWordDivisions());
                  MPM.addPass(createModuleToFunctionPassAdaptor(std::move(FPM)));
                });
            PB.registerOptimizerLastEPCallback(
                [](ModulePassManager &MPM, OptimizationLevel Level,
                   ThinOrFullLTOPhase) {
                  if (Level == OptimizationLevel::O0)
                    return;
                  // Unrolling can turn every access to a local array into a
                  // constant offset. Promote those cells and fold the result.
                  FunctionPassManager FPM;
                  FPM.addPass(PromoteLocals());
                  FPM.addPass(SCCPPass());
                  FPM.addPass(SimplifyCFGPass());
                  MPM.addPass(createModuleToFunctionPassAdaptor(std::move(FPM)));
                });
            registerPotadosConstantPasses(PB);
          }};
}
