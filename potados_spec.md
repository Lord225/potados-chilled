# POTADOS Chilled instruction set

POTADOS Chilled is a 16-bit Harvard CPU with 64k program space and 64k adress space.
Designed and built by Lord225, it uses compotents from previus project: PotaDOS, build and designed by Gwiezdny and Lord225.
Special thanks to Gwiezdny for helping with debugging.
Program ROM and data memory each have their own addresses. The program counter (PC) starts at ROM word zero.

[Chilled ISA spreadsheet](https://docs.google.com/spreadsheets/d/1d5wmLZqNlshigEdmU5qGjrjvVv5hAJYeYVR_nKdvDiA/edit?gid=1142964434#gid=1142964434) · [Original POTADOS spreadsheet](https://docs.google.com/spreadsheets/d/1-NnwgUP3HjRLlcRqC_TUBodh4z-YHebsGjMtsGbqros/edit?gid=1708784066#gid=1708784066)

## ISA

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

ADDI 0100 IIIIIIII 0 DST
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

The assembler and decoder accept the FPU opcodes. The current RTL returns
zero for them.

## Instructions

| Example | What it does |
| --- | --- |
| `NOP` | Advances to the next instruction. |
| `ADD R4, R2, R3`, `SUB R4, R2, R3` | Stores R2 plus R3 or R2 minus R3 in R4 |
| `AND`, `OR`, `XOR`, `NOT` | Bitwise operations |
| `MUL R4, R2, R3` | Multiplies two bytes and stores the product in R4 |
| `LLI R2, -1` | Loads a signed immediate. Here R2 becomes `0xFFFF`. |
| `LUI R2, 0x12` | Loads the upper byte and clears the lower byte |
| `LI R2, 0x1234` | Assembler shorthand for loading a full word or label address |
| `ADDI R2, -1` | Adds an immediate to R2 in place |
| `LD R4, [R2 + 3]`, `ST R4, [R2 - 1]` | Loads or stores a word at a register plus an offset |
| `LDSP R4, -1`, `STSP R4, -1` | Loads or stores a word at SP plus an offset |
| `PUSH R2`, `POP R2` | PUSH stores at SP, then increments it. POP decrements SP, then reads there. |
| `HALT SHUT` | Stops the CPU and prints `SHUT` at chat |

`RSH DST, SRC, N` shifts right with zero fill. `RASH` fills with the sign bit.
`LSH` and `LASH` shift left and keep the low 16 bits.

- `MUL` uses the unsigned low eight bits of each source and keeps the full 16-bit product.
- `LLI` and `ADDI` accept immediates from −128 to 127.
- `LD` and `ST` take offsets from −32 to 31. `LDSP` and `STSP` take offsets from −128 to 127.
- `POP SP` installs the popped word as the new SP.
- Shift counts range from 0 to 15. Zero copies the source. The `SH` and `ASH` aliases also accept negative counts for right shifts.
- FPU uses IEE binary16 standard, but operation results may differ from specs.



## Comparisons and jumps

Set instructions write 0 or 1. For example, `SL R4, R2, R3` sets R4 to 1 if
R2 is less than R3 as a signed value. `JL R2, R3, loop` jumps on the same
condition.

| Condition | Set | Jump |
| --- | --- | --- |
| Signed greater than or equal / less than | SGE / SL | JGE / JL |
| Unsigned above or equal / below | SAE / SB | JAE / JB |
| Equal / not equal | SE / SNE | JE / JNE |

- `JMP label` jumps to a label. `JMPR R2` jumps to the address in R2.
- `JAL R7, label` and `JALR R7, R2` save the return address in R7 before jumping.
  Both occupy two words and save PC+2. JALR uses the old target value if its
  target and link registers are the same.
- `JMPR R7` returns from a call that saved its link in R7.

## HALT messages

All HALT codes stop the CPU. The message is available to the board or debugger.

| Name | Code | Word |
| --- | --- | --- |
| NONE | 0 | `F000` |
| SHUT | 1 | `F001` |
| PASS | 2 | `F002` |
| WAIT | 3 | `F003` |
| ERROR | 4 | `F004` |
| BREAK (or BRAKE) | 5 | `F005` |
| ASSERT | 6 | `F006` |

Bare `HALT` uses NONE. `PASS` is shorthand for `HALT PASS`. A numeric operand
can fill all 12 payload bits. The CPU reads the low three as the message.

## Registers

| Number | Name | Use |
| --- | --- | --- |
| 0 | ZERO (R0) | Always reads as zero. Writes have no effect. |
| 1 | SP (R1) | Stack pointer, used for PUSH, POP, LDSP and STSP |
| 2–7 | R2–R7 | General-purpose registers. |

## First program

```asm
    LI   R2, 0x0800
    LLI  R3, 42
    ST   R3, [R2]
    LD   R4, [R2]
    HALT PASS
```

This stores 42 in the first RAM word, loads it into R4, and halts with PASS.
See the [assembler README](asm/README.md) for running examples and exporting ROMs.

## RAM and I/O (Minecraft)

Addresses and displacements count **16-bit words**. The word after
`0x0800` is `0x0801`. The Minecraft target uses this data map.

| Address range | Destination |
| --- | --- |
| `0x0000–0x07FF` | I/O |
| `0x0800–0x0FFF` | RAM, 2048 words |

### I/O




The bundled Minecraft ROM template holds 1024 instruction words.

## RAM and I/O (Tang)

| Address range | Destination |
| --- | --- |
| `0x0800–0x09FF` | RAM, 512 words |
| `0x8000–0x8005` | Six LED registers |
| `0x8006–0x8007` | Button inputs |

`RAM_LOW_ADDRESS` and `RAM_HIGH_ADDRESS` set the inclusive RAM bounds in RTL.
Data accesses outside RAM go to the I/O bus. The board decodes the low four
address bits, so the LED and button registers also respond at other I/O
addresses with the same low bits.

The Tang Nano ROM holds 8,192 instruction words. The standalone RTL core
defaults to 32,768.


## Machine encoding

Most instructions occupy one word. Conditional jumps, JMP, and JAL have a
second word containing the bit-reversed absolute target. JALR has a second
word that the CPU skips. The assembler emits `0000` there.

The opcode table shows bits from 15 down to 0. For a register form such as
`SUB R4, R2, R3`, `DST` is R4, `SRC_A` is R2, and `SRC_B` is R3.
`PTR` is the base register of an LD or ST. Repeated `I` marks an immediate
field.

| Field | Where it goes | Use |
| --- | --- | --- |
| 4-bit immediate | First word [11:8] | Shift count |
| 6-bit immediate | First word [11:6] | Signed LD/ST displacement |
| 8-bit immediate | First word [11:4] | Signed LLI, ADDI, LDSP, or STSP operand, or upper-byte pattern for LUI |
| `IMM16` | Second word [15:0] | Direct jump target |
| `DUMMY16` | Second word | Skipped by JALR |

In first-word immediates, immediate bit 0 goes in instruction bit 11 and
the rest follow toward lower bits. Direct jump targets reverse all 16 bits.
Register targets, `.word` data, and the HALT payload keep ordinary bit order.
