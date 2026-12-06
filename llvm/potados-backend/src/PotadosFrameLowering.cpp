#include "PotadosFrameLowering.h"
#include "Potados.h"
#include "llvm/CodeGen/MachineFrameInfo.h"
#include "llvm/CodeGen/MachineFunction.h"
#include "llvm/CodeGen/MachineInstrBuilder.h"
#include "llvm/CodeGen/TargetInstrInfo.h"
#include "llvm/CodeGen/TargetSubtargetInfo.h"
#include "llvm/Support/ErrorHandling.h"
using namespace llvm;

// The first word of an upward frame is at the incoming SP. Saving or
// restoring R7 there can perform one word of the frame adjustment itself.
static bool isLinkSlot(const MachineInstr &MI, unsigned Opcode,
                       const MachineFrameInfo &MFI) {
  return MI.getOpcode() == Opcode && MI.getOperand(0).getReg() == Potados::R7 &&
         MFI.getObjectOffset(MI.getOperand(1).getIndex()) == 0 &&
         MI.getOperand(2).getImm() == 0;
}

bool PotadosFrameLowering::hasReservedCallFrame(
    const MachineFunction &MF) const {
  return !MF.getFrameInfo().hasVarSizedObjects();
}
void PotadosFrameLowering::emitPrologue(MachineFunction &MF,
                                        MachineBasicBlock &MBB) const {
  const auto &MFI = MF.getFrameInfo();
  if (MFI.getMaxAlign() > Align(2))
    report_fatal_error(
        "POTADOS does not support stack alignment greater than two bytes");
  if (MFI.hasVarSizedObjects())
    report_fatal_error("POTADOS does not support dynamic alloca");
  int64_t Size = MFI.getStackSize();
  auto I = MBB.SkipPHIsLabelsAndDebug(MBB.begin());
  const auto &TII = *MF.getSubtarget().getInstrInfo();
  if (Size >= 2 && I != MBB.end() && isLinkSlot(*I, Potados::STfi, MFI)) {
    BuildMI(MBB, I, I->getDebugLoc(), TII.get(Potados::PUSH))
        .add(I->getOperand(0)).setMemRefs(I->memoperands())
        .setMIFlag(MachineInstr::FrameSetup);
    I = MBB.erase(I);
    Size -= 2;
  }
  if (Size) {
    BuildMI(MBB, I, DebugLoc(), TII.get(Potados::ADJSP))
        .addImm(Size)
        .setMIFlag(MachineInstr::FrameSetup);
  }
}
void PotadosFrameLowering::emitEpilogue(MachineFunction &MF,
                                        MachineBasicBlock &MBB) const {
  const auto &MFI = MF.getFrameInfo();
  int64_t Size = MFI.getStackSize();
  auto I = MBB.getFirstTerminator();
  const auto &TII = *MF.getSubtarget().getInstrInfo();
  if (Size >= 2 && I != MBB.begin() &&
      isLinkSlot(*std::prev(I), Potados::LDfi, MFI)) {
    auto Load = std::prev(I);
    auto Pop = BuildMI(MBB, I, Load->getDebugLoc(), TII.get(Potados::POP))
                   .add(Load->getOperand(0)).setMemRefs(Load->memoperands())
                   .setMIFlag(MachineInstr::FrameDestroy);
    MBB.erase(Load);
    I = Pop->getIterator();
    Size -= 2;
  }
  if (Size) {
    BuildMI(MBB, I, DebugLoc(), TII.get(Potados::ADJSP))
        .addImm(-Size)
        .setMIFlag(MachineInstr::FrameDestroy);
  }
}
MachineBasicBlock::iterator PotadosFrameLowering::eliminateCallFramePseudoInstr(
    MachineFunction &, MachineBasicBlock &MBB,
    MachineBasicBlock::iterator I) const {
  return MBB.erase(I);
}
