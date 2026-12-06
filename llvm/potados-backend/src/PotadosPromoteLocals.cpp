// Expose private native-word locals to LLVM's ordinary SSA optimizations.
// Outside this pass, native addresses count cells and cannot be treated as
// LLVM pointers. Only replace calls when *every* use of the address is known.
#include "llvm/IR/Dominators.h"
#include "llvm/IR/IRBuilder.h"
#include "llvm/Passes/PassBuilder.h"
#include "llvm/Plugins/PassPlugin.h"
#include "llvm/Transforms/Utils/PromoteMemToReg.h"

using namespace llvm;

namespace {
bool calls(const CallInst *Call, StringRef Name) {
  return Call && Call->getCalledFunction() &&
         Call->getCalledFunction()->isDeclaration() &&
         Call->getCalledFunction()->getName() == Name;
}

void exposeLocal(AllocaInst &Slot, SmallVectorImpl<AllocaInst *> &Slots) {
  auto *Ty = dyn_cast<IntegerType>(Slot.getAllocatedType());
  if (!Ty || !Slot.isStaticAlloca() || Slot.isArrayAllocation() ||
      (Ty->getBitWidth() != 16 && Ty->getBitWidth() != 32 &&
       Ty->getBitWidth() != 64))
    return;

  unsigned Words = Ty->getBitWidth() / 16;
  SmallVector<std::pair<Instruction *, unsigned>> Addresses;
  SmallVector<std::pair<CallInst *, unsigned>> Accesses;
  for (User *U : Slot.users()) {
    auto *Address = dyn_cast<CallInst>(U);
    if (!calls(Address, "__potados_address") || Address->arg_size() != 1 ||
        !Address->getType()->isIntegerTy(16))
      return;
    Addresses.emplace_back(Address, 0);
  }
  for (size_t I = 0; I < Addresses.size(); ++I) {
    auto [Address, Word] = Addresses[I];
    for (Use &U : Address->uses()) {
      if (auto *Add = dyn_cast<BinaryOperator>(U.getUser());
          Add && Add->getOpcode() == Instruction::Add) {
        auto *Offset = dyn_cast<ConstantInt>(Add->getOperand(1 - U.getOperandNo()));
        if (!Offset || Offset->getZExtValue() >= Words - Word)
          return;
        Addresses.emplace_back(Add, Word + Offset->getZExtValue());
        continue;
      }

      auto *Access = dyn_cast<CallInst>(U.getUser());
      // An address stored as the value, even to its own slot, escapes.
      if (!Access || !Access->isArgOperand(&U) ||
          Access->getArgOperandNo(&U) != 0)
        return;
      bool Load = calls(Access, "__potados_load_word") &&
                  Access->arg_size() == 1 && Access->getType()->isIntegerTy(16);
      bool Store = calls(Access, "__potados_store_word") &&
                   Access->arg_size() == 2 && Access->getType()->isVoidTy() &&
                   Access->getArgOperand(1)->getType()->isIntegerTy(16);
      if (!Load && !Store)
        return;
      Accesses.emplace_back(Access, Word);
    }
  }

  IRBuilder<> Entry(&Slot);
  SmallVector<AllocaInst *, 4> Cells;
  for (unsigned I = 0; I < Words; ++I)
    Cells.push_back(Words == 1 ? &Slot : Entry.CreateAlloca(
        Entry.getInt16Ty(), nullptr, Slot.getName() + ".word" + Twine(I)));
  for (auto [Access, Word] : Accesses) {
    IRBuilder<> B(Access);
    if (Access->getType()->isVoidTy())
      B.CreateStore(Access->getArgOperand(1), Cells[Word]);
    else
      Access->replaceAllUsesWith(B.CreateLoad(B.getInt16Ty(), Cells[Word]));
    Access->eraseFromParent();
  }
  for (auto [Address, Word] : llvm::reverse(Addresses))
    Address->eraseFromParent();
  if (Words != 1)
    Slot.eraseFromParent();
  Slots.append(Cells.begin(), Cells.end());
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
    for (AllocaInst *Slot : Candidates)
      exposeLocal(*Slot, Slots);
    if (Slots.empty())
      return PreservedAnalyses::all();
    PromoteMemToReg(Slots, AM.getResult<DominatorTreeAnalysis>(F));
    return PreservedAnalyses::none();
  }
};
} // namespace

extern "C" LLVM_EXTERNAL_VISIBILITY PassPluginLibraryInfo llvmGetPassPluginInfo() {
  return {LLVM_PLUGIN_API_VERSION, "Potados", LLVM_VERSION_STRING,
          [](PassBuilder &PB) {
            PB.registerPipelineStartEPCallback(
                [](ModulePassManager &MPM, OptimizationLevel Level) {
                  if (Level != OptimizationLevel::O0)
                    MPM.addPass(createModuleToFunctionPassAdaptor(PromoteLocals()));
                });
          }};
}
