# POTADOS Chilled instruction set

Most instructions take one 16-bit word. Conditional jumps, JMP and JAL take
a second word with a bit-reversed absolute address. JALR takes a second word
too. The assembler emits `0000` for it, and the CPU skips it. JMPR takes one
word.

## Opcodes

```text
NOP  0000 000 000 000 000
ADD  0000 DST 001 SRC_B SRC_A
SUB  0000 DST 010 SRC_B SRC_A
AND  0000 DST 011 SRC_B SRC_A
OR   0000 DST 100 SRC_B SRC_A
XOR  0000 DST 101 SRC_B SRC_A
NOT  0000 DST 110 SRC_B 000
MUL  0000 DST 111 SRC_B SRC_A

SGE  0001 DST 011 SRC_B SRC_A
SL   0001 DST 010 SRC_B SRC_A
SE   0001 DST 101 SRC_B SRC_A
SNE  0001 DST 100 SRC_B SRC_A
SAE  0001 DST 110 SRC_B SRC_A
SB   0001 DST 111 SRC_B SRC_A

RSH  0010 IIII 01 SRC_B DST
LSH  0010 IIII 10 SRC_B DST
RASH 0011 IIII 01 SRC_B DST
LASH 0011 IIII 10 SRC_B DST

ADDI 0100 IIIIIIII 0 SDP
LLI  0101 IIIIIIII 0 DST
LUI  0101 IIIIIIII 1 DST

LD   0110 IIIIII PTR DST
ST   0111 IIIIII PTR SRC_A
LDSP 1000 IIIIIIII 0 DST
STSP 1001 IIIIIIII 0 SRC_A

JGE  1010 000 011 SRC_B SRC_A IMM16
JL   1010 000 010 SRC_B SRC_A IMM16
JE   1010 000 101 SRC_B SRC_A IMM16
JNE  1010 000 100 SRC_B SRC_A IMM16
JAE  1010 000 110 SRC_B SRC_A IMM16
JB   1010 000 111 SRC_B SRC_A IMM16

JMP  1011 000 001 000 000 IMM16
JAL  1011 DST 010 000 000 IMM16
PUSH 1100 000 001 000 SRC_A
POP  1100 DST 010 000 000
JMPR 1101 000 001 000 SRC_A
JALR 1101 DST 010 000 SRC_A DUMMY16

FADD 1110 DST 001 SRC_B SRC_A
FSUB 1110 DST 010 SRC_B SRC_A
FMUL 1110 DST 011 SRC_B SRC_A
FDIV 1110 DST 100 SRC_B SRC_A
ITOF 1110 DST 101 000 SRC_A
FTOI 1110 DST 110 000 SRC_A
FTOU 1110 DST 111 000 SRC_A

HALT 1111 IIIIIIIIIIII
```

## Registers and operands

ZERO is register 0, SP is 1, and R2 through R7 are 2 through 7. Assembly
mnemonics and register names are case-insensitive.

`OP DST, A, B` puts A in bits [2:0] and B in [5:3]. SUB computes A − B.
The same source layout applies to comparisons, branches, and binary FPU
instructions. NOT complements B and leaves the A field zero. FPU
conversions use A. Regular destinations, including JAL, POP, and JALR, go
in [11:9]. Immediate loads, ADDI, memory operations, and shifts use [2:0].

- MUL takes the unsigned low eight bits of each operand and returns the
  full 16-bit product.
- SGE/SL and JGE/JL compare signed values. SAE/SB and JAE/JB compare unsigned
  values. SE/JE test equality and SNE/JNE test inequality. Set instructions
  write 0 or 1.
- PUSH writes at SP and then increments it. POP decrements SP and reads
  there. `POP SP` installs the popped value in SP.
- JAL and JALR save PC+2. JALR reads the target register before writing the
  destination, even when both use the same register.
- The assembler and decoder know the FPU opcodes. The CPU currently returns
  zero for them.

## Immediates

In the first word, immediates start at bit 11 with the least significant
bit first.

| Immediate | Instruction bits | Range or use |
| --- | --- | --- |
| IMM4 | [11:8] | Shift count 0..15 |
| IMM6 | [11:6] | LD/ST displacement −32..31 |
| IMM8 | [11:4] | LLI, ADDI and LDSP/STSP use −128..127. LUI uses an upper-byte pattern. |
| IMM16 | Second word, [15:0] | Absolute jump address, bit-reversed |

Bit 3 is zero for ADDI, LDSP, and STSP. It selects LLI (0) or LUI (1).
LLI sign-extends its byte. `LLI -1` loads FFFF and `LLI -128` loads FF80.
LUI clears the bottom byte. ADDI adds a signed byte to the same register.
Memory displacements count words.

`JMP 0x1234` emits `B040 2C48`. The J and CALL aliases use the same address
encoding. Register targets, label values, and `.word` data keep their usual
bit order.

## Shifts

`RSH DST, SRC, N` shifts right with zero fill. RASH fills with the sign bit.
LSH and LASH shift left and keep the low 16 bits. A count of zero copies SRC.
The previous value in DST is irrelevant.

Bits [7:6] are `01` for right or `10` for left. The reversed count is in
[11:8], SRC in [5:3] and DST in [2:0]. `RSH R4, R3, 5` encodes as `2A5C`.

`SH` and `ASH` also accept a signed count from −15 through 15. Negative
counts shift right. Zero and positive counts shift left.

## HALT messages

`HALT` can carry a 12-bit number, such as `HALT 0xABC`. The low three bits
hold the named message. Every code halts the CPU.

| Name | Code | Word |
| --- | --- | --- |
| NONE | 0 | F000 |
| SHUT | 1 | F001 |
| PASS | 2 | F002 |
| WAIT | 3 | F003 |
| ERROR | 4 | F004 |
| BREAK (or BRAKE) | 5 | F005 |
| ASSERT | 6 | F006 |

Plain `HALT` uses NONE. The other names also work by themselves, for example
`PASS` or `BREAK`.

## Memory

The Minecraft RAM window is `0x0800..0x09FF` (512 words). Address `0x0800`
selects RAM word zero. SP starts there and points to the next free word.
Program ROM has its own address space and starts at PC zero.
