#include "Potados.h"
#include "PotadosTargetMachine.h"
#include "llvm/ADT/DenseMap.h"
#include "llvm/ADT/STLExtras.h"
#include "llvm/CodeGen/AsmPrinter.h"
#include "llvm/CodeGen/MachineFunction.h"
#include "llvm/IR/Constants.h"
#include "llvm/IR/DataLayout.h"
#include "llvm/IR/GlobalAlias.h"
#include "llvm/IR/Module.h"
#include "llvm/IR/Operator.h"
#include "llvm/MC/MCContext.h"
#include "llvm/MC/MCStreamer.h"
#include "llvm/MC/MCSymbol.h"
#include "llvm/MC/TargetRegistry.h"
#include "llvm/Support/CommandLine.h"
#include "llvm/Support/ErrorHandling.h"
#include "llvm/Target/TargetLoweringObjectFile.h"
#include <algorithm>
using namespace llvm;
#define DEBUG_TYPE "potados-asm-printer"
static cl::opt<unsigned> InitialSP(
    "potados-initial-sp", cl::init(0x0800),
    cl::desc("Initial native word address of the architectural stack"));
static cl::opt<unsigned> RamEnd(
    "potados-ram-end", cl::init(0x0a00),
    cl::desc("Exclusive upper RAM word address for global data"));
static cl::opt<std::string> Entry("potados-entry", cl::init("main"),
                                  cl::desc("Startup entry function"));
static cl::opt<bool>
    NoStartup("potados-no-startup", cl::init(false),
              cl::desc("Emit a library assembly module without reset startup"));
namespace {
class PotadosAsmPrinter final : public AsmPrinter {
  DenseMap<const GlobalValue *, uint64_t> Addresses;
  DenseMap<uint64_t, std::string> SymbolBytes;
  uint64_t LocalLabel = 0;
  static std::string name(StringRef N) {
    std::string R;
    for (unsigned char C : N) {
      if (isAlnum(C) || C == '_')
        R += C;
      else {
        R += "_x";
        R += hexdigit(C >> 4);
        R += hexdigit(C & 15);
      }
    }
    return R;
  }
  std::string block(const MachineBasicBlock *B) const {
    return "__potados_bb_" + name(B->getParent()->getName()) + "_" +
           std::to_string(B->getNumber());
  }
  void text(const Twine &S) { OutStreamer->emitRawText(S.str()); }
  void inst(const Twine &S) { text("\t" + S); }
  std::string reg(const MachineOperand &O) const {
    return MF->getSubtarget()
        .getRegisterInfo()
        ->getRegAsmName(O.getReg())
        .str();
  }
  std::string operand(const MachineOperand &O) const {
    if (O.isReg())
      return reg(O);
    if (O.isImm())
      return std::to_string(O.getImm());
    if (O.isMBB())
      return block(O.getMBB());
    if (O.isGlobal())
      return name(O.getGlobal()->getName()) +
             (O.getOffset() ? "+" + std::to_string(O.getOffset()) : "");
    if (O.isSymbol())
      return name(O.getSymbolName());
    report_fatal_error("unsupported POTADOS assembly operand");
  }
  void loadWordConstant(StringRef D, uint16_t Bits) {
    if (Bits && !(Bits & 0xff))
      inst("LUI " + D + ", " + Twine(Bits >> 8));
    else
      inst("LI " + D + ", " + Twine(SignExtend32<16>(Bits)));
  }
  void mov(StringRef D, StringRef S) {
    if (D != S)
      inst("MOV " + D + ", " + S);
  }
  void shift(StringRef D, StringRef Src, int64_t Amount, bool Arithmetic = false) {
    if (Amount < -16 || Amount > 15)
      report_fatal_error("invalid POTADOS immediate shift");
    StringRef Mnemonic = Amount < 0 ? (Arithmetic ? "LASH" : "LSH")
                                   : (Arithmetic ? "RASH" : "RSH");
    unsigned Remaining = Amount < 0 ? -Amount : Amount;
    if (!Remaining)
      mov(D, Src);
    while (Remaining) {
      unsigned Step = std::min(Remaining, 15u);
      inst(Mnemonic + " " + D + ", " + Src + ", " + Twine(Step));
      Src = D;
      Remaining -= Step;
    }
  }
  void adjustSP(int64_t Bytes) {
    if (Bytes & 1)
      report_fatal_error("POTADOS stack adjustment must be even");
    Bytes /= 2;
    if (!Bytes)
      return;
    if (Bytes >= -128 && Bytes <= 127)
      inst("ADDI SP, " + Twine(Bytes));
    else {
      inst("LI R6, " + Twine(Bytes));
      inst("ADD SP, SP, R6");
    }
  }
  void stackAccess(bool Load, StringRef V, int64_t Bytes) {
    if (Bytes & 1)
      report_fatal_error("unaligned POTADOS word stack slot");
    Bytes /= 2;
    if (Bytes >= -128 && Bytes <= 127)
      inst(Twine(Load ? "LDSP " : "STSP ") + V + ", " + Twine(Bytes));
    else {
      inst("LI R6, " + Twine(Bytes));
      inst("ADD R6, SP, R6");
      inst(Twine(Load ? "LD " : "ST ") + V + ", [R6]");
    }
  }
  std::string label(StringRef Purpose) {
    return "__potados_" + Purpose.str() + "_" + name(MF->getName()) + "_" +
           std::to_string(LocalLabel++);
  }
  // Loop rotation can leave an entry test on an already initialized counter.
  // Only trust the nearest physical definition within this straight-line block.
  std::optional<uint16_t> constantBefore(const MachineInstr &Branch,
                                         Register Reg) const {
    if (Reg == Potados::ZERO)
      return 0;
    const auto *TRI = MF->getSubtarget().getRegisterInfo();
    auto It = Branch.getIterator();
    while (It != Branch.getParent()->instr_begin()) {
      const auto &MI = *--It;
      if (MI.isCall() || MI.isInlineAsm() || MI.isTerminator())
        break;
      if (!MI.modifiesRegister(Reg, TRI))
        continue;
      if (MI.getOpcode() == Potados::LI && MI.getOperand(0).getReg() == Reg)
        return static_cast<uint16_t>(MI.getOperand(1).getImm());
      break;
    }
    return std::nullopt;
  }
  // Canonicalize all ten integer predicates to the six hardware predicates.
  std::string compare(unsigned CC, std::string &A, std::string &B,
                      bool Branch) {
    switch (CC) {
    case ISD::SETGT:
      std::swap(A, B);
      CC = ISD::SETLT;
      break;
    case ISD::SETLE:
      std::swap(A, B);
      CC = ISD::SETGE;
      break;
    case ISD::SETUGT:
      std::swap(A, B);
      CC = ISD::SETULT;
      break;
    case ISD::SETULE:
      std::swap(A, B);
      CC = ISD::SETUGE;
      break;
    }
    StringRef S;
    switch (CC) {
    case ISD::SETEQ:
      S = "E";
      break;
    case ISD::SETNE:
      S = "NE";
      break;
    case ISD::SETLT:
      S = "L";
      break;
    case ISD::SETGE:
      S = "GE";
      break;
    case ISD::SETULT:
      S = "B";
      break;
    case ISD::SETUGE:
      S = "AE";
      break;
    default:
      report_fatal_error("unsupported POTADOS integer predicate");
    }
    return (Branch ? "J" : "S") + S.str();
  }
  std::optional<std::string> addressExpression(const Constant *C) const {
    if (const auto *I = dyn_cast<ConstantInt>(C))
      return std::to_string(I->getSExtValue());
    if (const auto *G = dyn_cast<GlobalValue>(C)) {
      auto I = Addresses.find(G);
      return I == Addresses.end() ? name(G->getName())
                                  : std::to_string(I->second);
    }
    if (const auto *E = dyn_cast<ConstantExpr>(C)) {
      if (E->isCast())
        return addressExpression(cast<Constant>(E->getOperand(0)));
      if (E->getOpcode() == Instruction::Add ||
          E->getOpcode() == Instruction::Sub) {
        auto A = addressExpression(cast<Constant>(E->getOperand(0)));
        auto B = addressExpression(cast<Constant>(E->getOperand(1)));
        if (A && B)
          return "(" + *A + (E->getOpcode() == Instruction::Add ? "+" : "-") +
                 *B + ")";
      }
    }
    return std::nullopt;
  }
  bool encode(const Constant *C, const DataLayout &DL,
              MutableArrayRef<uint8_t> Bytes, uint64_t ByteOffset = 0) {
    if (isa<ConstantAggregateZero, ConstantPointerNull, UndefValue,
            PoisonValue>(C))
      return true;
    if (auto *CI = dyn_cast<ConstantInt>(C)) {
      APInt Bits = CI->getValue().zextOrTrunc(Bytes.size() * 8);
      for (unsigned I = 0; I < Bytes.size(); ++I)
        Bytes[I] = Bits.extractBitsAsZExtValue(8, I * 8);
      return true;
    }
    if (auto *GV = dyn_cast<GlobalValue>(C)) {
      if (!Addresses.count(GV)) {
        if (Bytes.size() != 2)
          return false;
        SymbolBytes[ByteOffset] = "%lo(" + name(GV->getName()) + ")";
        SymbolBytes[ByteOffset + 1] = "%hi(" + name(GV->getName()) + ")";
        return true;
      }
      uint64_t V = Addresses[GV];
      for (unsigned I = 0; I < Bytes.size(); ++I)
        Bytes[I] = V >> (I * 8);
      return true;
    }
    if (auto *CE = dyn_cast<ConstantExpr>(C)) {
      if (CE->getOpcode() == Instruction::Add ||
          CE->getOpcode() == Instruction::Sub) {
        auto E = addressExpression(CE);
        if (!E || Bytes.size() != 2)
          return false;
        SymbolBytes[ByteOffset] = "%lo(" + *E + ")";
        SymbolBytes[ByteOffset + 1] = "%hi(" + *E + ")";
        return true;
      }
      if (CE->isCast())
        return encode(cast<Constant>(CE->getOperand(0)), DL, Bytes, ByteOffset);
      if (auto *GEP = dyn_cast<GEPOperator>(CE)) {
        APInt Offset(16, 0);
        if (!GEP->accumulateConstantOffset(DL, Offset) ||
            !encode(cast<Constant>(GEP->getPointerOperand()), DL, Bytes,
                    ByteOffset))
          return false;
        if (Offset.getZExtValue() & 1)
          return false;
        uint16_t V = uint16_t(Bytes[0] | uint16_t(Bytes[1]) << 8) +
                     Offset.getZExtValue() / 2;
        Bytes[0] = V;
        Bytes[1] = V >> 8;
        return true;
      }
      return false;
    }
    if (auto *CS = dyn_cast<ConstantStruct>(C)) {
      const StructLayout *S = DL.getStructLayout(CS->getType());
      for (unsigned I = 0; I < CS->getNumOperands(); ++I) {
        auto *E = cast<Constant>(CS->getOperand(I));
        if (!encode(E, DL,
                    Bytes.slice(S->getElementOffset(I),
                                DL.getTypeAllocSize(E->getType())),
                    ByteOffset + S->getElementOffset(I)))
          return false;
      }
      return true;
    }
    if (auto *AT = dyn_cast<ArrayType>(C->getType())) {
      uint64_t Stride = DL.getTypeAllocSize(AT->getElementType());
      for (unsigned I = 0; I < AT->getNumElements(); ++I) {
        Constant *E = C->getAggregateElement(I);
        if (!E || !encode(E, DL, Bytes.slice(I * Stride, Stride),
                          ByteOffset + I * Stride))
          return false;
      }
      return true;
    }
    return false;
  }

public:
  static char ID;
  PotadosAsmPrinter(TargetMachine &TM, std::unique_ptr<MCStreamer> S)
      : AsmPrinter(TM, std::move(S), ID) {}
  StringRef getPassName() const override {
    return "POTADOS flat assembly printer";
  }
  void emitStartOfAsmFile(Module &M) override {
    const auto *WordABI = mdconst::dyn_extract_or_null<ConstantInt>(
        M.getModuleFlag("potados.word-addressed"));
    if (!WordABI || !WordABI->equalsInt(1))
      report_fatal_error(
          "POTADOS requires native word ABI IR from its C frontend "
          "(module flag potados.word-addressed = 1)");
    if (InitialSP >= RamEnd || RamEnd > 0x8000)
      report_fatal_error("invalid POTADOS stack base or RAM end");
    uint64_t Address = RamEnd;
    for (auto &F : M) {
      if (!F.isDeclaration()) {
        F.addFnAttr(Attribute::NoUnwind);
        F.removeFnAttr(Attribute::UWTable);
      }
    }
    // Pack globals at the high end, preserving their order in ascending RAM.
    for (auto &G : llvm::reverse(M.globals())) {
      if (!G.hasInitializer() || G.getName().starts_with("llvm."))
        continue;
      if (G.isThreadLocal())
        report_fatal_error("POTADOS does not support TLS");
      uint64_t Size = M.getDataLayout().getTypeAllocSize(G.getValueType());
      if (Size & 1)
        report_fatal_error(
            "POTADOS global storage must contain complete 16-bit cells");
      uint64_t Alignment =
          std::max<uint64_t>(1, G.getAlign().valueOrOne().value() / 2);
      if (Size / 2 > Address - InitialSP)
        report_fatal_error("POTADOS globals exceed available RAM");
      Address = alignDown(Address - Size / 2, Alignment);
      if (Address < InitialSP)
        report_fatal_error("POTADOS global alignment exceeds available RAM");
      Addresses[&G] = Address;
      text(".equ " + name(G.getName()) + ", " + Twine(Addresses[&G]));
    }
    if (!NoStartup && M.getFunction(Entry) &&
        !M.getFunction(Entry)->isDeclaration()) {
      text(".org 0");
      text("_start:");
      loadWordConstant("SP", InitialSP);
      if (!Addresses.empty())
        inst("JAL R7, __potados_init");
      inst("JAL R7, " + name(Entry));
      inst("HALT SHUT");
    }
  }
  void emitFunctionHeader() override {
    // The generic function-body emitter uses MF's section again at the end.
    // Establish its bookkeeping without emitting ELF section directives into
    // the project's flat assembly language.
    MF->setSection(
        getObjFileLowering().SectionForGlobal(&MF->getFunction(), TM));
    OutStreamer->switchSectionNoPrint(MF->getSection());
    CurrentFnSym = OutContext.getOrCreateSymbol(name(MF->getName()));
    OutStreamer->emitLabel(CurrentFnSym);
  }
  void emitBasicBlockStart(const MachineBasicBlock &B) override {
    text(block(&B) + ":");
  }
  void emitGlobalVariable(const GlobalVariable *) override {}
  void emitGlobalAlias(const Module &, const GlobalAlias &G) override {
    if (auto *V = G.getAliaseeObject())
      text(".equ " + name(G.getName()) + ", " + name(V->getName()));
    else
      report_fatal_error("unsupported POTADOS alias");
  }
  void emitEndOfAsmFile(Module &M) override {
    if (Addresses.empty() && !NoStartup)
      return;
    text("__potados_init:");
    // Keep short runs straight-line. Clear eight words per loop iteration to
    // amortize the branch cost, then emit ordinary stores for any tail.
    constexpr uint64_t ZeroFillWords = 8;
    constexpr uint64_t MinZeroFillWords = 2 * ZeroFillWords;
    std::optional<uint64_t> StoreBase;
    std::optional<unsigned> LastConstant;
    for (auto &G : M.globals()) {
      auto Global = Addresses.find(&G);
      if (Global == Addresses.end())
        continue;
      uint64_t Base = Global->second;
      auto Size =
          M.getDataLayout().getTypeAllocSize(G.getValueType()).getFixedValue();
      SmallVector<uint8_t, 64> Bytes(alignTo(Size, 2), 0);
      SymbolBytes.clear();
      if (!encode(G.getInitializer(), M.getDataLayout(),
                  MutableArrayRef<uint8_t>(Bytes).take_front(Size)))
        report_fatal_error(Twine("unsupported POTADOS global initializer: ") +
                           G.getName());
      auto HasSymbol = [&](uint64_t I) {
        return SymbolBytes.count(I) || SymbolBytes.count(I + 1);
      };
      for (uint64_t I = 0, ZeroEnd = 0; I < Bytes.size();) {
        unsigned V = Bytes[I] | unsigned(Bytes[I + 1]) << 8;
        bool Symbolic = HasSymbol(I);
        uint64_t Address = Base + I / 2;
        if (!V && !Symbolic && I >= ZeroEnd) {
          ZeroEnd = I + 2;
          while (ZeroEnd < Bytes.size() && !Bytes[ZeroEnd] &&
                 !Bytes[ZeroEnd + 1] && !HasSymbol(ZeroEnd))
            ZeroEnd += 2;
          if (ZeroEnd - I >= 2 * MinZeroFillWords) {
            uint64_t FillEnd = I + alignDown(ZeroEnd - I, 2 * ZeroFillWords);
            uint64_t EndAddress = Base + FillEnd / 2;
            std::string Loop =
                "__potados_init_zero_" + std::to_string(LocalLabel++);
            loadWordConstant("R6", Address);
            loadWordConstant("R4", EndAddress);
            text(Loop + ":");
            for (uint64_t Offset = 0; Offset < ZeroFillWords; ++Offset)
              inst("ST ZERO, [R6 + " + Twine(Offset) + "]");
            inst("ADDI R6, " + Twine(ZeroFillWords));
            inst("JNE R6, R4, " + Loop);
            StoreBase = EndAddress;
            I = FillEnd;
            continue;
          }
        }

        StringRef Src = "R5";
        if (Symbolic) {
          inst("LI R5, " + (SymbolBytes.count(I) ? SymbolBytes[I]
                                                  : std::to_string(Bytes[I])));
          inst("LUI R6, " + (SymbolBytes.count(I + 1)
                                 ? SymbolBytes[I + 1]
                                 : std::to_string(Bytes[I + 1])));
          inst("OR R5, R5, R6");
          StoreBase.reset();
          LastConstant.reset();
        } else if (V) {
          if (LastConstant != V)
            loadWordConstant("R5", V);
          LastConstant = V;
        } else {
          Src = "ZERO";
        }
        if (!StoreBase || Address < *StoreBase || Address - *StoreBase > 31) {
          loadWordConstant("R6", Address);
          StoreBase = Address;
        }
        inst("ST " + Src + ", [R6 + " + Twine(Address - *StoreBase) + "]");
        I += 2;
      }
    }
    inst("JMPR R7");
  }
  bool PrintAsmOperand(const MachineInstr *MI, unsigned OpNo, const char *Extra,
                       raw_ostream &OS) override {
    if (!Extra || !*Extra) {
      OS << operand(MI->getOperand(OpNo));
      return false;
    }
    return true;
  }
  void emitInstruction(const MachineInstr *MI) override {
    unsigned Op = MI->getOpcode();
    if (MI->isMetaInstruction())
      return;
    auto O = [&](unsigned N) { return operand(MI->getOperand(N)); };
    switch (Op) {
    case Potados::ADD:
    case Potados::FADD:
    case Potados::FSUB:
    case Potados::FMUL:
    case Potados::FDIV:
    case Potados::SUB:
    case Potados::AND:
    case Potados::OR:
    case Potados::XOR:
      inst(MF->getSubtarget().getInstrInfo()->getName(Op) + " " + O(0) + ", " +
           O(1) + ", " + O(2));
      return;
    case Potados::NOT:
    case Potados::ITOF:
    case Potados::FTOI:
    case Potados::FTOU:
      inst(MF->getSubtarget().getInstrInfo()->getName(Op) + " " + O(0) + ", " + O(1));
      return;
    case Potados::MOV:
      mov(O(0), O(1));
      return;
    case Potados::ADDI:
      inst("ADDI " + O(0) + ", " + O(2));
      return;
    case Potados::PUSH:
    case Potados::POP:
      inst(Twine(Op == Potados::PUSH ? "PUSH " : "POP ") + O(0));
      return;
    case Potados::LI:
      loadWordConstant(O(0), MI->getOperand(1).getImm());
      return;
    case Potados::LIga:
      inst("LI " + O(0) + ", " + O(1));
      return;
    case Potados::MUL8:
      inst("MUL " + O(0) + ", " + O(1) + ", " + O(2));
      return;
    case Potados::MUL16:
      // The early-clobber destination is available for the second cross product.
      shift("R6", O(1), 8);
      shift(O(0), O(2), 8);
      inst("MUL R6, R6, " + O(2));
      inst("MUL " + O(0) + ", " + O(1) + ", " + O(0));
      inst("ADD R6, R6, " + O(0));
      shift("R6", "R6", -8);
      inst("MUL " + O(0) + ", " + O(1) + ", " + O(2));
      inst("ADD " + O(0) + ", " + O(0) + ", R6");
      return;
    case Potados::SHLi:
    case Potados::SRLi:
    case Potados::SRAi:
      shift(O(0), O(1), MI->getOperand(2).getImm() * (Op == Potados::SHLi ? -1 : 1),
            Op == Potados::SRAi);
      return;
    case Potados::SHLr:
    case Potados::SRLr:
    case Potados::SRAr: {
      // Native hardware shifts use an immediate count and source B as data.
      // R6 is reserved; copy the count before updating an aliased destination.
      std::string Loop = "__potados_shift_" + std::to_string(LocalLabel++);
      std::string Done = Loop + "_done";
      mov("R6", O(2));
      mov(O(0), O(1));
      inst("JE R6, ZERO, " + Done);
      text(Loop + ":");
      inst(Twine(Op == Potados::SHLr ? "LSH " :
                 Op == Potados::SRAr ? "RASH " : "RSH ") +
           O(0) + ", " + O(0) + ", 1");
      inst("ADDI R6, -1");
      inst("JNE R6, ZERO, " + Loop);
      text(Done + ":");
      return;
    }
    case Potados::LD16:
    case Potados::ST16: {
      int64_t Offset = MI->getOperand(2).getImm();
      std::string Disp;
      if (Offset)
        Disp = (Twine(Offset < 0 ? " - " : " + ") +
                Twine(Offset < 0 ? -Offset : Offset)).str();
      inst(Twine(Op == Potados::LD16 ? "LD " : "ST ") + O(0) + ", [" + O(1) +
           Disp + "]");
      return;
    }
    case Potados::LDprivate:
    case Potados::STprivate:
      // LLVM's private legalization tables retain octet-based offsets. Their
      // backing storage is in RAM; only the final bus transaction counts cells.
      shift("R6", O(1), 1);
      inst(Twine(Op == Potados::LDprivate ? "LD " : "ST ") + O(0) + ", [R6]");
      return;
    case Potados::LDsp:
    case Potados::STsp:
      stackAccess(Op == Potados::LDsp, O(0), MI->getOperand(1).getImm());
      return;
    case Potados::LEAsp:
    case Potados::LEAspPrivate:
      if (Op == Potados::LEAspPrivate)
        shift(O(0), "SP", -1);
      else
        mov(O(0), "SP");
      if (MI->getOperand(1).getImm()) {
        if (MI->getOperand(1).getImm() & 1)
          report_fatal_error("unaligned POTADOS backing object");
        int64_t Offset = MI->getOperand(1).getImm() /
                         (Op == Potados::LEAspPrivate ? 1 : 2);
        if (isInt<8>(Offset)) {
          inst("ADDI " + O(0) + ", " + Twine(Offset));
        } else {
          inst("LI R6, " + Twine(Offset));
          inst("ADD " + O(0) + ", " + O(0) + ", R6");
        }
      }
      return;
    case Potados::ADJSP:
      adjustSP(MI->getOperand(0).getImm());
      return;
    case Potados::BR:
      inst("JMP " + O(0));
      return;
    case Potados::BRCC: {
      auto CC = MI->getOperand(3).getImm();
      if (CC == ISD::SETEQ || CC == ISD::SETNE) {
        auto A = constantBefore(*MI, MI->getOperand(0).getReg());
        auto B = constantBefore(*MI, MI->getOperand(1).getReg());
        if (A && B) {
          if ((*A == *B) == (CC == ISD::SETEQ))
            inst("JMP " + O(2));
          return;
        }
      }
      std::string A = O(0), B = O(1),
                  C = compare(CC, A, B, true);
      inst(C + " " + A + ", " + B + ", " + O(2));
      return;
    }
    case Potados::SETCC: {
      std::string A = O(1), B = O(2),
                  C = compare(MI->getOperand(3).getImm(), A, B, false);
      inst(C + " " + O(0) + ", " + A + ", " + B);
      return;
    }
    case Potados::SELECTCC: {
      auto Done = label("select");
      auto CC = static_cast<ISD::CondCode>(MI->getOperand(3).getImm());
      std::string A = O(1), B = O(2);
      auto Branch = compare(ISD::getSetCCInverse(CC, MVT::i16), A, B, true);
      inst(Branch + " " + A + ", " + B + ", " + Done);
      mov(O(0), O(4));
      text(Done + ":");
      return;
    }
    case Potados::SELECT: {
      auto Done = label("select");
      inst("JE " + O(1) + ", ZERO, " + Done);
      mov(O(0), O(2));
      text(Done + ":");
      return;
    }
    case Potados::CALLg:
      inst("JAL R7, " + O(0));
      return;
    case Potados::CALLr:
      inst("JALR R7, " + O(0));
      return;
    case Potados::RET_LINK:
      inst("JMPR R7");
      return;
    default:
      report_fatal_error(Twine("unexpanded POTADOS machine instruction: ") +
                         MF->getSubtarget().getInstrInfo()->getName(Op));
    }
  }
};
} // namespace
char PotadosAsmPrinter::ID;
INITIALIZE_PASS(PotadosAsmPrinter, DEBUG_TYPE, "POTADOS assembly printer",
                false, false)
extern "C" LLVM_EXTERNAL_VISIBILITY void LLVMInitializePotadosAsmPrinter() {
  RegisterAsmPrinter<PotadosAsmPrinter> X(getThePotadosTarget());
}
