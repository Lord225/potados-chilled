#include "llvm/IR/IRBuilder.h"
#include "llvm/IR/InstIterator.h"
#include "llvm/Passes/PassBuilder.h"

using namespace llvm;

namespace {
struct FpuOperation {
  StringLiteral Name;
  Instruction::BinaryOps Opcode;
};

constexpr FpuOperation Operations[] = {
    {"__potados_fadd", Instruction::FAdd},
    {"__potados_fsub", Instruction::FSub},
    {"__potados_fmul", Instruction::FMul},
    {"__potados_fdiv", Instruction::FDiv},
};

// Expose arithmetic to LLVM while keeping the word ABI for loads, stores,
// parameters and return values.
struct ExposeFpu : PassInfoMixin<ExposeFpu> {
  PreservedAnalyses run(Function &F, FunctionAnalysisManager &) {
    bool Changed = false;
    for (Instruction &I : make_early_inc_range(instructions(F))) {
      auto *Call = dyn_cast<CallInst>(&I);
      Function *Callee = Call ? Call->getCalledFunction() : nullptr;
      if (!Callee || !Callee->isDeclaration() || Call->arg_size() != 2 ||
          Call->hasOperandBundles() || !I.getType()->isIntegerTy(16) ||
          !Call->getArgOperand(0)->getType()->isIntegerTy(16) ||
          !Call->getArgOperand(1)->getType()->isIntegerTy(16))
        continue;
      for (const auto &Op : Operations) {
        if (Callee->getName() != Op.Name)
          continue;
        IRBuilder<> B(Call);
        FastMathFlags Flags;
        Flags.setFast();
        B.setFastMathFlags(Flags);
        Value *L = B.CreateBitCast(Call->getArgOperand(0), B.getHalfTy());
        Value *R = B.CreateBitCast(Call->getArgOperand(1), B.getHalfTy());
        Call->replaceAllUsesWith(
            B.CreateBitCast(B.CreateBinOp(Op.Opcode, L, R), B.getInt16Ty()));
        Call->eraseFromParent();
        Changed = true;
        break;
      }
    }
    return Changed ? PreservedAnalyses::none() : PreservedAnalyses::all();
  }
};

struct LowerFpu : PassInfoMixin<LowerFpu> {
  static bool lowerFunction(Function &F) {
    bool Changed = false;
    for (Instruction &I : make_early_inc_range(instructions(F))) {
      if (!I.getType()->isHalfTy())
        continue;
      IRBuilder<> B(&I);
      Type *Word = B.getInt16Ty();
      Value *Bits = nullptr;
      if (I.getOpcode() == Instruction::FNeg) {
        Bits = B.CreateXor(B.CreateBitCast(I.getOperand(0), Word), 0x8000);
      } else {
        for (const auto &Op : Operations) {
          if (I.getOpcode() != Op.Opcode)
            continue;
          auto Callee = F.getParent()->getOrInsertFunction(
              Op.Name, FunctionType::get(Word, {Word, Word}, false));
          Value *L = B.CreateBitCast(I.getOperand(0), Word);
          Value *R = B.CreateBitCast(I.getOperand(1), Word);
          auto *Call = B.CreateCall(Callee, {L, R});
          Call->setDoesNotAccessMemory();
          Call->setDoesNotThrow();
          Bits = Call;
          break;
        }
      }
      if (Bits) {
        I.replaceAllUsesWith(B.CreateBitCast(Bits, I.getType()));
        I.eraseFromParent();
        Changed = true;
      }
    }
    return Changed;
  }

  PreservedAnalyses run(Module &M, ModuleAnalysisManager &) {
    bool Changed = false;
    for (Function &F : M)
      Changed |= lowerFunction(F);
    return Changed ? PreservedAnalyses::none() : PreservedAnalyses::all();
  }
};
} // namespace

void registerPotadosFastMathPasses(PassBuilder &PB) {
  PB.registerPipelineParsingCallback(
      [](StringRef Name, FunctionPassManager &FPM,
         ArrayRef<PassBuilder::PipelineElement>) {
        if (Name == "potados-expose-fpu") {
          FPM.addPass(ExposeFpu());
          return true;
        }
        return false;
      });
  PB.registerPipelineParsingCallback(
      [](StringRef Name, ModulePassManager &MPM,
         ArrayRef<PassBuilder::PipelineElement>) {
        if (Name != "potados-lower-fpu")
          return false;
        MPM.addPass(LowerFpu());
        return true;
      });
}
