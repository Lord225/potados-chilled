#include "Potados.h"
#include "PotadosTargetMachine.h"
#include "llvm/CodeGen/SelectionDAGISel.h"
#include "llvm/InitializePasses.h"
#include "llvm/Support/KnownBits.h"
using namespace llvm;
#define DEBUG_TYPE "potados-isel"
namespace {
class PotadosISel final : public SelectionDAGISel {
public:
  PotadosISel(PotadosTargetMachine &TM, CodeGenOptLevel OL)
      : SelectionDAGISel(TM, OL) {}
  SDValue materialize(SDValue V, const SDLoc &DL) {
    if (V.getOpcode() == ISD::TargetGlobalAddress ||
        V.getOpcode() == ISD::TargetExternalSymbol)
      return SDValue(CurDAG->getMachineNode(Potados::LIga, DL, MVT::i16, V), 0);
    if (V.getOpcode() == ISD::FrameIndex)
      return SDValue(CurDAG->getMachineNode(
                         Potados::LEAfiPrivate, DL, MVT::i16,
                         CurDAG->getTargetFrameIndex(
                             cast<FrameIndexSDNode>(V)->getIndex(), MVT::i16),
                         CurDAG->getTargetConstant(0, DL, MVT::i16)),
                     0);
    return V;
  }
  SDValue readOperand(SDValue V, const SDLoc &DL) {
    if (isNullConstant(V))
      return CurDAG->getRegister(Potados::ZERO, MVT::i16);
    return materialize(V, DL);
  }
  void foldComparison(SDValue &LHS, SDValue &RHS, SDValue &CC, const SDLoc &DL) {
    auto Pred = cast<ConstantSDNode>(CC)->getZExtValue();
    // The hardware can test the sign directly against ZERO.
    bool Swap = isAllOnesConstant(LHS);
    auto SignedPred = static_cast<ISD::CondCode>(Pred);
    if (Swap)
      SignedPred = ISD::getSetCCSwappedOperands(SignedPred);
    if ((Swap || isAllOnesConstant(RHS)) &&
        (SignedPred == ISD::SETLE || SignedPred == ISD::SETGT)) {
      if (Swap)
        std::swap(LHS, RHS);
      RHS = CurDAG->getConstant(0, DL, MVT::i16);
      CC = CurDAG->getConstant(SignedPred == ISD::SETLE ? ISD::SETLT : ISD::SETGE,
                               DL, MVT::i16);
      return;
    }
    if ((Pred != ISD::SETEQ && Pred != ISD::SETNE) || !isNullConstant(RHS) ||
        LHS.getOpcode() != ISD::AND || !LHS.hasOneUse())
      return;
    auto *Mask = dyn_cast<ConstantSDNode>(LHS.getOperand(1));
    if (Mask && Mask->getAPIntValue().isMask() && LHS.getOperand(1).hasOneUse()) {
      // Discard the upper bits in one shift instead of loading an AND mask.
      unsigned Shift = Mask->getAPIntValue().countl_zero();
      LHS = materialize(LHS.getOperand(0), DL);
      if (Shift)
        LHS = SDValue(CurDAG->getMachineNode(
                          Potados::SHLi, DL, MVT::i16, LHS,
                          CurDAG->getTargetConstant(Shift, DL, MVT::i16)), 0);
      return;
    }
    // A small mask already fits one LI and can be shared or hoisted.
    if (!Mask || isInt<8>(Mask->getSExtValue()) ||
        !Mask->getAPIntValue().isPowerOf2())
      return;
    unsigned Shift = 15 - Mask->getAPIntValue().logBase2();
    LHS = materialize(LHS.getOperand(0), DL);
    if (Shift)
      LHS = SDValue(CurDAG->getMachineNode(
                        Potados::SHLi, DL, MVT::i16, LHS,
                        CurDAG->getTargetConstant(Shift, DL, MVT::i16)), 0);
    CC = CurDAG->getConstant(Pred == ISD::SETEQ ? ISD::SETGE : ISD::SETLT,
                             DL, MVT::i16);
  }
  void Select(SDNode *N) override {
    if (N->isMachineOpcode()) {
      N->setNodeId(-1);
      return;
    }
    SDLoc DL(N);
    // Target symbols are immediate operands for CALLg/LIga, but every other
    // use needs an actual register before the generated matcher runs.
    SmallVector<SDValue, 8> Ops(N->op_begin(), N->op_end());
    auto MaterializeAt = [&](unsigned I) { Ops[I] = materialize(Ops[I], DL); };
    if (N->getOpcode() == ISD::CopyToReg)
      MaterializeAt(2);
    if (N->getOpcode() == ISD::SELECT) {
      SDValue Cond = N->getOperand(0);
      if (Cond.getOpcode() == PotadosISD::SETCC && Cond.hasOneUse()) {
        auto CC = cast<ConstantSDNode>(Cond.getOperand(2))->getZExtValue();
        CurDAG->SelectNodeTo(N, Potados::SELECTCC, MVT::i16,
                             {readOperand(Cond.getOperand(0), DL),
                              readOperand(Cond.getOperand(1), DL),
                              CurDAG->getTargetConstant(CC, DL, MVT::i16),
                              readOperand(Ops[1], DL), materialize(Ops[2], DL)});
        return;
      }
      MaterializeAt(1);
      MaterializeAt(2);
    }
    if (N->getOpcode() == PotadosISD::SETCC) {
      foldComparison(Ops[0], Ops[1], Ops[2], DL);
      Ops[0] = readOperand(Ops[0], DL);
      Ops[1] = readOperand(Ops[1], DL);
    }
    if (N->getOpcode() == PotadosISD::BR_CC) {
      foldComparison(Ops[1], Ops[2], Ops[4], DL);
      Ops[1] = readOperand(Ops[1], DL);
      Ops[2] = readOperand(Ops[2], DL);
    }
    bool Binary = false;
    switch (N->getOpcode()) {
    case ISD::SUB:
      if (isNullConstant(Ops[0])) {
        CurDAG->SelectNodeTo(N, Potados::SUB, MVT::i16, readOperand(Ops[0], DL),
                             materialize(Ops[1], DL));
        return;
      }
      [[fallthrough]];
    case ISD::ADD:
    case ISD::AND:
    case ISD::OR:
    case ISD::XOR:
    case ISD::MUL:
    case ISD::SHL:
    case ISD::SRL:
    case ISD::SRA:
      Binary = true;
      MaterializeAt(0);
      MaterializeAt(1);
      break;
    }
    if (N->getOpcode() == ISD::CopyToReg || N->getOpcode() == ISD::SELECT ||
        N->getOpcode() == PotadosISD::SETCC ||
        N->getOpcode() == PotadosISD::BR_CC || Binary)
      CurDAG->UpdateNodeOperands(N, Ops);
    switch (N->getOpcode()) {
    case PotadosISD::ADDRESS: {
      // Only this operation converts a private backing object into a native C
      // pointer. Other frame-index users belong to LLVM legalization and must
      // retain octet offsets until their private load/store is selected.
      unsigned Op = N->getOperand(0).getOpcode();
      if (Op == ISD::TargetGlobalAddress || Op == ISD::TargetExternalSymbol) {
        CurDAG->SelectNodeTo(N, Potados::LIga, MVT::i16, N->getOperand(0));
        return;
      }
      if (Op == ISD::FrameIndex) {
        SDValue FI = CurDAG->getTargetFrameIndex(
            cast<FrameIndexSDNode>(N->getOperand(0))->getIndex(), MVT::i16);
        CurDAG->SelectNodeTo(N, Potados::LEAfi, MVT::i16, FI,
                             CurDAG->getTargetConstant(0, DL, MVT::i16));
        return;
      }
      SDValue Ptr = materialize(N->getOperand(0), DL);
      CurDAG->SelectNodeTo(N, Potados::MOV, MVT::i16, Ptr);
      return;
    }
    case PotadosISD::LOAD_WORD:
    case PotadosISD::STORE_WORD: {
      auto *Mem = cast<MemSDNode>(N);
      bool Load = N->getOpcode() == PotadosISD::LOAD_WORD;
      SDValue Ptr = N->getOperand(1);
      int64_t Offset = 0;
      if (Ptr.getOpcode() == ISD::ADD) {
        auto *C = dyn_cast<ConstantSDNode>(Ptr.getOperand(1));
        if (C && isInt<6>(C->getSExtValue())) {
          Offset = C->getSExtValue();
          Ptr = Ptr.getOperand(0);
        }
      }
      SmallVector<SDValue, 3> MemOps;
      if (!Load)
        MemOps.push_back(readOperand(N->getOperand(2), DL));
      unsigned Opcode = Load ? Potados::LD16 : Potados::ST16;
      if (Ptr.getOpcode() == PotadosISD::ADDRESS &&
          Ptr.getOperand(0).getOpcode() == ISD::FrameIndex) {
        int FI = cast<FrameIndexSDNode>(Ptr.getOperand(0))->getIndex();
        MemOps.push_back(CurDAG->getTargetFrameIndex(FI, MVT::i16));
        Opcode = Load ? Potados::LDfi : Potados::STfi;
        Offset *= 2; // The frame-index eliminator takes LLVM octets.
      } else if (auto *C = dyn_cast<ConstantSDNode>(Ptr);
                 C && isInt<6>(C->getSExtValue() + Offset)) {
        // Direct I/O ports fit in the instruction's signed displacement.
        Offset += C->getSExtValue();
        MemOps.push_back(CurDAG->getRegister(Potados::ZERO, MVT::i16));
      } else {
        MemOps.push_back(materialize(Ptr, DL));
      }
      MemOps.push_back(CurDAG->getTargetConstant(Offset, DL, MVT::i16));
      MemOps.push_back(N->getOperand(0));
      MachineMemOperand *MMO = Mem->getMemOperand();
      SDNode *Selected =
          CurDAG->SelectNodeTo(N, Opcode,
                               Load ? CurDAG->getVTList(MVT::i16, MVT::Other)
                                    : CurDAG->getVTList(MVT::Other),
                               MemOps);
      CurDAG->setNodeMemRefs(cast<MachineSDNode>(Selected), {MMO});
      return;
    }
    case ISD::MUL: {
      if (CurDAG->computeKnownBits(N->getOperand(0)).getMaxValue().ule(255) &&
          CurDAG->computeKnownBits(N->getOperand(1)).getMaxValue().ule(255)) {
        auto LowByte = [&](SDValue V) {
          // MUL ignores the high byte of each source register.
          if (V.getOpcode() == ISD::AND) {
            auto *Mask = dyn_cast<ConstantSDNode>(V.getOperand(1));
            if (Mask && (Mask->getZExtValue() & 255) == 255)
              V = V.getOperand(0);
          }
          return materialize(V, DL);
        };
        CurDAG->SelectNodeTo(N, Potados::MUL8, MVT::i16, LowByte(N->getOperand(0)),
                             LowByte(N->getOperand(1)));
        return;
      }
      SDValue Value = N->getOperand(0);
      auto *Factor = dyn_cast<ConstantSDNode>(N->getOperand(1));
      if (!Factor) {
        Factor = dyn_cast<ConstantSDNode>(Value);
        Value = N->getOperand(1);
      }
      if (!Factor || Factor->getAPIntValue().popcount() != 2)
        break;

      // Two set bits need at most two shifts and one add. Keep the native
      // 8-by-8 multiply above when both inputs already fit in one byte.
      const APInt &Bits = Factor->getAPIntValue();
      auto Shift = [&](unsigned Amount) {
        if (!Amount)
          return Value;
        return SDValue(CurDAG->getMachineNode(
                           Potados::SHLi, DL, MVT::i16, Value,
                           CurDAG->getTargetConstant(Amount, DL, MVT::i16)),
                       0);
      };
      CurDAG->SelectNodeTo(N, Potados::ADD, MVT::i16,
                          Shift(Bits.countr_zero()), Shift(Bits.logBase2()));
      return;
    }
    case ISD::FrameIndex: {
      SDValue FI = CurDAG->getTargetFrameIndex(
          cast<FrameIndexSDNode>(N)->getIndex(), MVT::i16);
      CurDAG->SelectNodeTo(N, Potados::LEAfiPrivate, MVT::i16, FI,
                           CurDAG->getTargetConstant(0, DL, MVT::i16));
      return;
    }
    case ISD::LOAD: {
      auto *L = cast<LoadSDNode>(N);
      if (L->getMemoryVT() != MVT::i16)
        report_fatal_error("POTADOS native C storage requires 16-bit cells");
      SDValue Ptr = L->getBasePtr();
      if (L->getMemoryVT() == MVT::i16 && Ptr.getOpcode() == ISD::FrameIndex) {
        SDValue FI = CurDAG->getTargetFrameIndex(
            cast<FrameIndexSDNode>(Ptr)->getIndex(), MVT::i16);
        CurDAG->SelectNodeTo(
            N, Potados::LDfi, MVT::i16, MVT::Other,
            {FI, CurDAG->getTargetConstant(0, DL, MVT::i16), L->getChain()});
      } else {
        Ptr = materialize(Ptr, DL);
        CurDAG->SelectNodeTo(N, Potados::LDprivate, MVT::i16, MVT::Other,
                             {Ptr, L->getChain()});
      }
      return;
    }
    case ISD::STORE: {
      auto *S = cast<StoreSDNode>(N);
      if (S->getMemoryVT() != MVT::i16)
        report_fatal_error("POTADOS native C storage requires 16-bit cells");
      SDValue Ptr = S->getBasePtr();
      SDValue Value = materialize(S->getValue(), DL);
      if (S->getMemoryVT() == MVT::i16 && Ptr.getOpcode() == ISD::FrameIndex) {
        SDValue FI = CurDAG->getTargetFrameIndex(
            cast<FrameIndexSDNode>(Ptr)->getIndex(), MVT::i16);
        CurDAG->SelectNodeTo(N, Potados::STfi, MVT::Other,
                             {Value, FI,
                              CurDAG->getTargetConstant(0, DL, MVT::i16),
                              S->getChain()});
      } else {
        Ptr = materialize(Ptr, DL);
        CurDAG->SelectNodeTo(N, Potados::STprivate, MVT::Other, Value, Ptr,
                             S->getChain());
      }
      return;
    }
    case ISD::SHL:
    case ISD::SRL:
    case ISD::SRA:
      if (auto *Amount = dyn_cast<ConstantSDNode>(N->getOperand(1))) {
        unsigned Op = N->getOpcode() == ISD::SHL   ? Potados::SHLi
                      : N->getOpcode() == ISD::SRL ? Potados::SRLi
                                                   : Potados::SRAi;
        CurDAG->SelectNodeTo(
            N, Op, MVT::i16, N->getOperand(0),
            CurDAG->getTargetConstant(Amount->getZExtValue(), DL, MVT::i16));
        return;
      }
      break;
    }
    SelectCode(N);
  }
#include "PotadosGenDAGISel.inc"
};
class PotadosDAGToDAGISelLegacy final : public SelectionDAGISelLegacy {
public:
  static char ID;
  PotadosDAGToDAGISelLegacy(PotadosTargetMachine &TM, CodeGenOptLevel OL)
      : SelectionDAGISelLegacy(ID, std::make_unique<PotadosISel>(TM, OL)) {}
};
} // namespace
char PotadosDAGToDAGISelLegacy::ID;
INITIALIZE_PASS(PotadosDAGToDAGISelLegacy, DEBUG_TYPE,
                "POTADOS DAG instruction selection", false, false)
FunctionPass *llvm::createPotadosISelDag(PotadosTargetMachine &TM,
                                         CodeGenOptLevel OL) {
  return new PotadosDAGToDAGISelLegacy(TM, OL);
}
