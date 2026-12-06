; Integer ALU self-test. Uses only LLI/LUI, integer ALU, conditional jumps, HALT.
; Every mismatch falls through to a local HALT ERROR beside its check.
; Success skips that halt and eventually reaches HALT PASS.
; On failure R7 identifies the numbered check; R4=result and R5=expected
; for result checks. Branch checks use R2/R3. R7=0 means all checks passed.
; Destination comes first. No RAM, stack, calls, FPU, or LI pseudo-instructions.

; 1: Check both outcomes of JE/JNE before relying on them.
start:
LLI R7, 1
LLI R2, 1
LLI R3, 2
JNE R2, R3, check_01_ok
check_01_error:
HALT ERROR
check_01_ok:
JE R2, R2, check_01_ok_2
check_01_error_2:
HALT ERROR
check_01_ok_2:
JE R2, R2, equal_ok
HALT ERROR
equal_ok:
JNE R2, R3, unequal_ok
HALT ERROR
unequal_ok:

; 2: LLI -1 sign-extends to FFFF, replacing the old upper byte
LLI R7, 2
LUI R4, 0xAA
LLI R4, -1
LUI R5, 0xFF
LUI R6, 1
ADDI R6, -1
OR R5, R5, R6
JE R4, R5, check_02_ok
check_02_error:
HALT ERROR
check_02_ok:

; 3: LUI clears the old lower byte
LLI R7, 3
LUI R4, 1
ADDI R4, -1
LUI R4, 0x81
LUI R5, 0x81
JE R4, R5, check_03_ok
check_03_error:
HALT ERROR
check_03_ok:

; 4: ADD: 7 + 9 = 16
LLI R7, 4
LLI R2, 7
LLI R3, 9
ADD R4, R2, R3
check_add_expected:
LLI R5, 16
JE R4, R5, check_04_ok
check_04_error:
HALT ERROR
check_04_ok:

; 5: ADD carries into the upper byte
LLI R7, 5
LUI R2, 1
ADDI R2, -1
LLI R3, 1
ADD R4, R2, R3
LUI R5, 1
JE R4, R5, check_05_ok
check_05_error:
HALT ERROR
check_05_ok:

; 6: ADD wraps at 16 bits
LLI R7, 6
LUI R2, 0xFF
LUI R3, 1
ADDI R3, -1
OR R2, R2, R3
LLI R3, 1
ADD R4, R2, R3
LLI R5, 0
JE R4, R5, check_06_ok
check_06_error:
HALT ERROR
check_06_ok:

; 7: SUB: 9 - 7 = 2 (operand order)
LLI R7, 7
LLI R2, 9
LLI R3, 7
SUB R4, R2, R3
LLI R5, 2
JE R4, R5, check_07_ok
check_07_error:
HALT ERROR
check_07_ok:

; 8: SUB borrows into the lower byte
LLI R7, 8
LUI R2, 1
LLI R3, 1
SUB R4, R2, R3
LUI R5, 1
ADDI R5, -1
JE R4, R5, check_08_ok
check_08_error:
HALT ERROR
check_08_ok:

; 9: AND: lower-byte masks
LLI R7, 9
LUI R2, 1
ADDI R2, -86
LLI R3, 0x0F
AND R4, R2, R3
LLI R5, 0xA
JE R4, R5, check_09_ok
check_09_error:
HALT ERROR
check_09_ok:

; 10: AND: upper-byte masks
LLI R7, 10
LUI R2, 0xAA
LUI R3, 0x0F
AND R4, R2, R3
LUI R5, 0xA
JE R4, R5, check_10_ok
check_10_error:
HALT ERROR
check_10_ok:

; 11: OR: lower-byte masks
LLI R7, 11
LUI R2, 1
ADDI R2, -86
LLI R3, 0x0F
OR R4, R2, R3
LUI R5, 1
ADDI R5, -81
JE R4, R5, check_11_ok
check_11_error:
HALT ERROR
check_11_ok:

; 12: OR: upper-byte masks
LLI R7, 12
LUI R2, 0xAA
LUI R3, 0x0F
OR R4, R2, R3
LUI R5, 0xAF
JE R4, R5, check_12_ok
check_12_error:
HALT ERROR
check_12_ok:

; 13: XOR: lower-byte masks
LLI R7, 13
LUI R2, 1
ADDI R2, -86
LLI R3, 0x0F
XOR R4, R2, R3
LUI R5, 1
ADDI R5, -91
JE R4, R5, check_13_ok
check_13_error:
HALT ERROR
check_13_ok:

; 14: XOR: upper-byte masks
LLI R7, 14
LUI R2, 0xAA
LUI R3, 0x0F
XOR R4, R2, R3
LUI R5, 0xA5
JE R4, R5, check_14_ok
check_14_error:
HALT ERROR
check_14_ok:

; 15: NOT zero = FFFF
LLI R7, 15
NOT R4, ZERO
LUI R5, 0xFF
LUI R6, 1
ADDI R6, -1
OR R5, R5, R6
JE R4, R5, check_15_ok
check_15_error:
HALT ERROR
check_15_ok:

; 16: NOT FFFF = zero
LLI R7, 16
LUI R2, 0xFF
LUI R3, 1
ADDI R3, -1
OR R2, R2, R3
NOT R4, R2
LLI R5, 0
JE R4, R5, check_16_ok
check_16_error:
HALT ERROR
check_16_ok:

; 17: MUL: 7 * 9 = 63
LLI R7, 17
LLI R2, 7
LLI R3, 9
MUL R4, R2, R3
LLI R5, 63
JE R4, R5, check_17_ok
check_17_error:
HALT ERROR
check_17_ok:

; 18: MUL: FF * FF = FE01
LLI R7, 18
LUI R2, 1
ADDI R2, -1
LUI R3, 1
ADDI R3, -1
MUL R4, R2, R3
LUI R5, 0xFE
LLI R6, 1
OR R5, R5, R6
JE R4, R5, check_18_ok
check_18_error:
HALT ERROR
check_18_ok:

; 19: MUL ignores input upper bytes: FF80 * FE02 -> 0100
LLI R7, 19
LUI R2, 0xFF
LUI R6, 1
ADDI R6, -128
OR R2, R2, R6
LUI R3, 0xFE
LLI R6, 2
OR R3, R3, R6
MUL R4, R2, R3
LUI R5, 1
JE R4, R5, check_19_ok
check_19_error:
HALT ERROR
check_19_ok:

; 20: ADDI: 1 + (-1) = zero
LLI R7, 20
LLI R4, 1
ADDI R4, -1
LLI R5, 0
JE R4, R5, check_20_ok
check_20_error:
HALT ERROR
check_20_ok:

; 21: ADDI sign extension: 0100 - 128 = 0080
LLI R7, 21
LUI R4, 1
ADDI R4, -128
LUI R5, 1
ADDI R5, -128
JE R4, R5, check_21_ok
check_21_error:
HALT ERROR
check_21_ok:

; 22: ADDI positive limit: 1 + 127 = 128
LLI R7, 22
LLI R4, 1
ADDI R4, 127
LUI R5, 1
ADDI R5, -128
JE R4, R5, check_22_ok
check_22_error:
HALT ERROR
check_22_ok:

; 23: RSH zero-fills: 8000 >> 1 = 4000
LLI R7, 23
LUI R2, 0x80
RSH R4, R2, 1
LUI R5, 0x40
JE R4, R5, check_23_ok
check_23_error:
HALT ERROR
check_23_ok:

; 24: RASH sign-fills: 8000 >> 1 = C000
LLI R7, 24
LUI R2, 0x80
RASH R4, R2, 1
LUI R5, 0xC0
JE R4, R5, check_24_ok
check_24_error:
HALT ERROR
check_24_ok:

; 25: LSH: 4000 << 1 = 8000
LLI R7, 25
LUI R2, 0x40
LSH R4, R2, 1
LUI R5, 0x80
JE R4, R5, check_25_ok
check_25_error:
HALT ERROR
check_25_ok:

; 26: LASH truncates: 8000 << 1 = zero
LLI R7, 26
LUI R2, 0x80
LASH R4, R2, 1
LLI R5, 0
JE R4, R5, check_26_ok
check_26_error:
HALT ERROR
check_26_ok:

; 27: RSH maximum magnitude: 8000 >> 15 = 1
LLI R7, 27
LUI R2, 0x80
RSH R4, R2, 15
LLI R5, 1
JE R4, R5, check_27_ok
check_27_error:
HALT ERROR
check_27_ok:

; 28: LSH maximum magnitude: 1 << 15 = 8000
LLI R7, 28
LLI R2, 1
LSH R4, R2, 15
LUI R5, 0x80
JE R4, R5, check_28_ok
check_28_error:
HALT ERROR
check_28_ok:

; 29: RSH by zero copies the source
LLI R7, 29
LUI R2, 0xA5
RSH R4, R2, 0
LUI R5, 0xA5
JE R4, R5, check_29_ok
check_29_error:
HALT ERROR
check_29_ok:

; 30: LASH by zero copies the source
LLI R7, 30
LUI R2, 0xA5
LASH R4, R2, 0
LUI R5, 0xA5
JE R4, R5, check_30_ok
check_30_error:
HALT ERROR
check_30_ok:

; 31: SGE: 8000 compared with 1
LLI R7, 31
LUI R2, 0x80
LLI R3, 1
SGE R4, R2, R3
LLI R5, 0
JE R4, R5, check_31_ok
check_31_error:
HALT ERROR
check_31_ok:

; 32: SGE: 1 compared with 8000
LLI R7, 32
LUI R2, 0x80
LLI R3, 1
SGE R4, R3, R2
LLI R5, 1
JE R4, R5, check_32_ok
check_32_error:
HALT ERROR
check_32_ok:

; 33: SL: 8000 compared with 1
LLI R7, 33
LUI R2, 0x80
LLI R3, 1
SL R4, R2, R3
LLI R5, 1
JE R4, R5, check_33_ok
check_33_error:
HALT ERROR
check_33_ok:

; 34: SL: 1 compared with 8000
LLI R7, 34
LUI R2, 0x80
LLI R3, 1
SL R4, R3, R2
LLI R5, 0
JE R4, R5, check_34_ok
check_34_error:
HALT ERROR
check_34_ok:

; 35: SAE: 8000 compared with 1
LLI R7, 35
LUI R2, 0x80
LLI R3, 1
SAE R4, R2, R3
LLI R5, 1
JE R4, R5, check_35_ok
check_35_error:
HALT ERROR
check_35_ok:

; 36: SAE: 1 compared with 8000
LLI R7, 36
LUI R2, 0x80
LLI R3, 1
SAE R4, R3, R2
LLI R5, 0
JE R4, R5, check_36_ok
check_36_error:
HALT ERROR
check_36_ok:

; 37: SB: 8000 compared with 1
LLI R7, 37
LUI R2, 0x80
LLI R3, 1
SB R4, R2, R3
LLI R5, 0
JE R4, R5, check_37_ok
check_37_error:
HALT ERROR
check_37_ok:

; 38: SB: 1 compared with 8000
LLI R7, 38
LUI R2, 0x80
LLI R3, 1
SB R4, R3, R2
LLI R5, 1
JE R4, R5, check_38_ok
check_38_error:
HALT ERROR
check_38_ok:

; 39: SE: unequal inputs
LLI R7, 39
LLI R2, 1
LLI R3, 2
SE R4, R2, R3
LLI R5, 0
JE R4, R5, check_39_ok
check_39_error:
HALT ERROR
check_39_ok:

; 40: SE: equal inputs
LLI R7, 40
LLI R2, 1
SE R4, R2, R2
LLI R5, 1
JE R4, R5, check_40_ok
check_40_error:
HALT ERROR
check_40_ok:

; 41: SNE: unequal inputs
LLI R7, 41
LLI R2, 1
LLI R3, 2
SNE R4, R2, R3
LLI R5, 1
JE R4, R5, check_41_ok
check_41_error:
HALT ERROR
check_41_ok:

; 42: SNE: equal inputs
LLI R7, 42
LLI R2, 1
SNE R4, R2, R2
LLI R5, 0
JE R4, R5, check_42_ok
check_42_error:
HALT ERROR
check_42_ok:

; 43: JGE taken and not taken; signed/unsigned boundary.
LLI R7, 43
LUI R2, 0x80
LLI R3, 1
JGE R3, R2, branch_43_ok
HALT ERROR
branch_43_ok:
JL R2, R3, check_43_ok
check_43_error:
HALT ERROR
check_43_ok:

; 44: JL taken and not taken; signed/unsigned boundary.
LLI R7, 44
LUI R2, 0x80
LLI R3, 1
JL R2, R3, branch_44_ok
HALT ERROR
branch_44_ok:
JGE R3, R2, check_44_ok
check_44_error:
HALT ERROR
check_44_ok:

; 45: JAE taken and not taken; signed/unsigned boundary.
LLI R7, 45
LUI R2, 0x80
LLI R3, 1
JAE R2, R3, branch_45_ok
HALT ERROR
branch_45_ok:
JB R3, R2, check_45_ok
check_45_error:
HALT ERROR
check_45_ok:

; 46: JB taken and not taken; signed/unsigned boundary.
LLI R7, 46
LUI R2, 0x80
LLI R3, 1
JB R3, R2, branch_46_ok
HALT ERROR
branch_46_ok:
JAE R2, R3, check_46_ok
check_46_error:
HALT ERROR
check_46_ok:

; 47: LLI minimum -128 sign-extends to FF80
LLI R7, 47
LLI R4, -128
LUI R5, 0xFF
LUI R6, 1
ADDI R6, -128
OR R5, R5, R6
JE R4, R5, check_47_ok
check_47_error:
HALT ERROR
check_47_ok:

; 48: LLI positive maximum clears the old upper byte
LLI R7, 48
LUI R4, 0xFF
LLI R4, 127
LUI R5, 0
LLI R5, 127
JE R4, R5, check_48_ok
check_48_error:
HALT ERROR
check_48_ok:

passed:
LLI R7, 0
HALT PASS
