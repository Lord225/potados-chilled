// At equal instruction count prefer a register move to a RAM transaction.
// Run after register allocation so reusing a value cannot cause another spill.
#include "Potados.h"
#include "PotadosInstrInfo.h"
#include "llvm/ADT/STLExtras.h"
#include "llvm/CodeGen/LivePhysRegs.h"
#include "llvm/CodeGen/MachineFunctionPass.h"
#include "llvm/CodeGen/MachineInstrBuilder.h"
#include "llvm/CodeGen/MachineMemOperand.h"
#include "llvm/CodeGen/MachineRegisterInfo.h"

using namespace llvm;

namespace {
struct CachedWord {
  Register Base;
  uint16_t Offset; // Addresses wrap modulo 65536 native cells.
  Register Value;
};

bool reuseInBlock(MachineBasicBlock &MBB, const TargetInstrInfo &TII,
                  const TargetRegisterInfo &TRI) {
  SmallVector<CachedWord, 8> Words;
  bool Changed = false;
  for (MachineInstr &MI : make_early_inc_range(MBB)) {
    if (MI.isDebugInstr())
      continue;
    if (MI.isCall() || MI.isInlineAsm() || MI.isTerminator() ||
        MI.isBundled() || MI.hasUnmodeledSideEffects() ||
        MI.getFlag(MachineInstr::FrameSetup) ||
        MI.getFlag(MachineInstr::FrameDestroy)) {
      Words.clear();
      continue;
    }

    Register Base, Value;
    uint16_t Offset = 0;
    switch (MI.getOpcode()) {
    case Potados::LD16:
    case Potados::ST16:
      Base = MI.getOperand(1).getReg();
      Offset = MI.getOperand(2).getImm();
      break;
    case Potados::LDsp:
    case Potados::STsp:
      Base = Potados::SP;
      Offset = MI.getOperand(1).getImm() / 2; // Frame offsets are LLVM octets.
      break;
    }

    if (MI.mayLoadOrStore() &&
        (!Base || MI.memoperands_empty() ||
         llvm::any_of(MI.memoperands(), [](const MachineMemOperand *M) {
           return M->isVolatile() || M->isAtomic();
         }))) {
      Words.clear();
      continue;
    }

    if (Base) {
      Value = MI.getOperand(0).getReg();
      const bool Store = MI.mayStore();
      auto Match = llvm::find_if(Words, [&](const CachedWord &W) {
        return W.Base == Base && W.Offset == Offset &&
               (!Store || W.Value == Value);
      });
      if (Match != Words.end()) {
        if (Match->Value == Value) {
          MI.eraseFromParent();
          Changed = true;
          continue;
        }
        // Equivalent load: write the destination from the known register.
        BuildMI(MBB, MI, MI.getDebugLoc(), TII.get(Potados::MOV), Value)
            .addReg(Match->Value);
        llvm::erase_if(Words, [&](const CachedWord &W) {
          return W.Value == Value || W.Base == Value;
        });
        MI.eraseFromParent();
        Changed = true;
        continue;
      }
      if (Store) {
        // Distinct word offsets from the same base cannot alias. A different
        // base might. Keep at most one remembered address per value register.
        llvm::erase_if(Words, [&](const CachedWord &W) {
          return W.Base != Base || W.Offset == Offset || W.Value == Value;
        });
      }
    }

    llvm::erase_if(Words, [&](const CachedWord &W) {
      return MI.modifiesRegister(W.Base, &TRI) ||
             MI.modifiesRegister(W.Value, &TRI);
    });
    // If a load overwrites its own address register, the old address is gone.
    if (Base && !MI.modifiesRegister(Base, &TRI) &&
        (Potados::GPRRegClass.contains(Value) ||
         (MI.mayStore() && Value == Potados::ZERO)))
      Words.push_back({Base, Offset, Value});
  }
  if (Changed && MBB.getParent()->getRegInfo().tracksLiveness())
    recomputeLivenessFlags(MBB);
  return Changed;
}

class PotadosReuseMemoryValues final : public MachineFunctionPass {
public:
  static char ID;
  PotadosReuseMemoryValues() : MachineFunctionPass(ID) {}
  StringRef getPassName() const override {
    return "POTADOS reuse of RAM values in registers";
  }
  bool runOnMachineFunction(MachineFunction &MF) override {
    if (skipFunction(MF.getFunction()))
      return false;
    bool Changed = false;
    for (MachineBasicBlock &MBB : MF)
      Changed |= reuseInBlock(MBB, *MF.getSubtarget().getInstrInfo(),
                              *MF.getSubtarget().getRegisterInfo());
    return Changed;
  }
};
char PotadosReuseMemoryValues::ID = 0;
} // namespace

FunctionPass *llvm::createPotadosReuseMemoryValuesPass() {
  return new PotadosReuseMemoryValues();
}
