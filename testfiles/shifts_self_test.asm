; Logical shift self-test: RSH and LSH only; no arithmetic shifts.
; 60 checks, ordered from zero/one-bit inputs to mixed patterns and in-place use.
; Every shift magnitude 0..15 is tested in both directions.
; On failure: R7=check number, R2=input, R4=actual, R5=expected.
; Each check has a local HALT ERROR. Success: HALT PASS with R7=0.
; Non-overlapping destinations are preloaded with FFFF to catch missing writes.
; Constants use legal signed LLI operands, LUI, and ADDI; no LI pseudo-op.

; ---- 1. Zero, no-op, and one-bit shifts ----

; 1: RSH 0x0000, 0 -> 0x0000
LLI R7, 1
LLI R2, 0
LLI R4, -1
RSH R4, R2, 0
shift_01_expected:
LLI R5, 0
JE R4, R5, shift_01_ok
shift_01_error: HALT ERROR
shift_01_ok:

; 2: LSH 0x0000, 0 -> 0x0000
LLI R7, 2
LLI R2, 0
LLI R4, -1
LSH R4, R2, 0
LLI R5, 0
JE R4, R5, shift_02_ok
shift_02_error: HALT ERROR
shift_02_ok:

; 3: RSH 0x0001, 0 -> 0x0001
LLI R7, 3
LLI R2, 1
LLI R4, -1
RSH R4, R2, 0
LLI R5, 1
JE R4, R5, shift_03_ok
shift_03_error: HALT ERROR
shift_03_ok:

; 4: LSH 0x0001, 0 -> 0x0001
LLI R7, 4
LLI R2, 1
LLI R4, -1
LSH R4, R2, 0
LLI R5, 1
JE R4, R5, shift_04_ok
shift_04_error: HALT ERROR
shift_04_ok:

; 5: RSH 0x0000, 1 -> 0x0000
LLI R7, 5
LLI R2, 0
LLI R4, -1
RSH R4, R2, 1
LLI R5, 0
JE R4, R5, shift_05_ok
shift_05_error: HALT ERROR
shift_05_ok:

; 6: LSH 0x0000, 1 -> 0x0000
LLI R7, 6
LLI R2, 0
LLI R4, -1
LSH R4, R2, 1
LLI R5, 0
JE R4, R5, shift_06_ok
shift_06_error: HALT ERROR
shift_06_ok:

; 7: RSH 0x0002, 1 -> 0x0001
LLI R7, 7
LLI R2, 2
LLI R4, -1
RSH R4, R2, 1
LLI R5, 1
JE R4, R5, shift_07_ok
shift_07_error: HALT ERROR
shift_07_ok:

; 8: LSH 0x0001, 1 -> 0x0002
LLI R7, 8
LLI R2, 1
LLI R4, -1
LSH R4, R2, 1
LLI R5, 2
JE R4, R5, shift_08_ok
shift_08_error: HALT ERROR
shift_08_ok:

; ---- 2. Single-bit inputs: exercise every immediate magnitude ----

; 9: RSH 0x8000, 1 -> 0x4000
LLI R7, 9
LUI R2, 0x80
LLI R4, -1
RSH R4, R2, 1
LUI R5, 0x40
JE R4, R5, shift_09_ok
shift_09_error: HALT ERROR
shift_09_ok:

; 10: LSH 0x0001, 2 -> 0x0004
LLI R7, 10
LLI R2, 1
LLI R4, -1
LSH R4, R2, 2
LLI R5, 4
JE R4, R5, shift_10_ok
shift_10_error: HALT ERROR
shift_10_ok:

; 11: RSH 0x8000, 2 -> 0x2000
LLI R7, 11
LUI R2, 0x80
LLI R4, -1
RSH R4, R2, 2
LUI R5, 0x20
JE R4, R5, shift_11_ok
shift_11_error: HALT ERROR
shift_11_ok:

; 12: LSH 0x0001, 3 -> 0x0008
LLI R7, 12
LLI R2, 1
LLI R4, -1
LSH R4, R2, 3
LLI R5, 8
JE R4, R5, shift_12_ok
shift_12_error: HALT ERROR
shift_12_ok:

; 13: RSH 0x8000, 3 -> 0x1000
LLI R7, 13
LUI R2, 0x80
LLI R4, -1
RSH R4, R2, 3
LUI R5, 0x10
JE R4, R5, shift_13_ok
shift_13_error: HALT ERROR
shift_13_ok:

; 14: LSH 0x0001, 4 -> 0x0010
LLI R7, 14
LLI R2, 1
LLI R4, -1
LSH R4, R2, 4
LLI R5, 16
JE R4, R5, shift_14_ok
shift_14_error: HALT ERROR
shift_14_ok:

; 15: RSH 0x8000, 4 -> 0x0800
LLI R7, 15
LUI R2, 0x80
LLI R4, -1
RSH R4, R2, 4
LUI R5, 0x08
JE R4, R5, shift_15_ok
shift_15_error: HALT ERROR
shift_15_ok:

; 16: LSH 0x0001, 5 -> 0x0020
LLI R7, 16
LLI R2, 1
LLI R4, -1
LSH R4, R2, 5
LLI R5, 32
JE R4, R5, shift_16_ok
shift_16_error: HALT ERROR
shift_16_ok:

; 17: RSH 0x8000, 5 -> 0x0400
LLI R7, 17
LUI R2, 0x80
LLI R4, -1
RSH R4, R2, 5
LUI R5, 0x04
JE R4, R5, shift_17_ok
shift_17_error: HALT ERROR
shift_17_ok:

; 18: LSH 0x0001, 6 -> 0x0040
LLI R7, 18
LLI R2, 1
LLI R4, -1
LSH R4, R2, 6
LLI R5, 64
JE R4, R5, shift_18_ok
shift_18_error: HALT ERROR
shift_18_ok:

; 19: RSH 0x8000, 6 -> 0x0200
LLI R7, 19
LUI R2, 0x80
LLI R4, -1
RSH R4, R2, 6
LUI R5, 0x02
JE R4, R5, shift_19_ok
shift_19_error: HALT ERROR
shift_19_ok:

; 20: LSH 0x0001, 7 -> 0x0080
LLI R7, 20
LLI R2, 1
LLI R4, -1
LSH R4, R2, 7
LUI R5, 0x01
ADDI R5, -128
JE R4, R5, shift_20_ok
shift_20_error: HALT ERROR
shift_20_ok:

; 21: RSH 0x8000, 7 -> 0x0100
LLI R7, 21
LUI R2, 0x80
LLI R4, -1
RSH R4, R2, 7
LUI R5, 0x01
JE R4, R5, shift_21_ok
shift_21_error: HALT ERROR
shift_21_ok:

; 22: LSH 0x0001, 8 -> 0x0100
LLI R7, 22
LLI R2, 1
LLI R4, -1
LSH R4, R2, 8
LUI R5, 0x01
JE R4, R5, shift_22_ok
shift_22_error: HALT ERROR
shift_22_ok:

; 23: RSH 0x8000, 8 -> 0x0080
LLI R7, 23
LUI R2, 0x80
LLI R4, -1
RSH R4, R2, 8
LUI R5, 0x01
ADDI R5, -128
JE R4, R5, shift_23_ok
shift_23_error: HALT ERROR
shift_23_ok:

; 24: LSH 0x0001, 9 -> 0x0200
LLI R7, 24
LLI R2, 1
LLI R4, -1
LSH R4, R2, 9
LUI R5, 0x02
JE R4, R5, shift_24_ok
shift_24_error: HALT ERROR
shift_24_ok:

; 25: RSH 0x8000, 9 -> 0x0040
LLI R7, 25
LUI R2, 0x80
LLI R4, -1
RSH R4, R2, 9
LLI R5, 64
JE R4, R5, shift_25_ok
shift_25_error: HALT ERROR
shift_25_ok:

; 26: LSH 0x0001, 10 -> 0x0400
LLI R7, 26
LLI R2, 1
LLI R4, -1
LSH R4, R2, 10
LUI R5, 0x04
JE R4, R5, shift_26_ok
shift_26_error: HALT ERROR
shift_26_ok:

; 27: RSH 0x8000, 10 -> 0x0020
LLI R7, 27
LUI R2, 0x80
LLI R4, -1
RSH R4, R2, 10
LLI R5, 32
JE R4, R5, shift_27_ok
shift_27_error: HALT ERROR
shift_27_ok:

; 28: LSH 0x0001, 11 -> 0x0800
LLI R7, 28
LLI R2, 1
LLI R4, -1
LSH R4, R2, 11
LUI R5, 0x08
JE R4, R5, shift_28_ok
shift_28_error: HALT ERROR
shift_28_ok:

; 29: RSH 0x8000, 11 -> 0x0010
LLI R7, 29
LUI R2, 0x80
LLI R4, -1
RSH R4, R2, 11
LLI R5, 16
JE R4, R5, shift_29_ok
shift_29_error: HALT ERROR
shift_29_ok:

; 30: LSH 0x0001, 12 -> 0x1000
LLI R7, 30
LLI R2, 1
LLI R4, -1
LSH R4, R2, 12
LUI R5, 0x10
JE R4, R5, shift_30_ok
shift_30_error: HALT ERROR
shift_30_ok:

; 31: RSH 0x8000, 12 -> 0x0008
LLI R7, 31
LUI R2, 0x80
LLI R4, -1
RSH R4, R2, 12
LLI R5, 8
JE R4, R5, shift_31_ok
shift_31_error: HALT ERROR
shift_31_ok:

; 32: LSH 0x0001, 13 -> 0x2000
LLI R7, 32
LLI R2, 1
LLI R4, -1
LSH R4, R2, 13
LUI R5, 0x20
JE R4, R5, shift_32_ok
shift_32_error: HALT ERROR
shift_32_ok:

; 33: RSH 0x8000, 13 -> 0x0004
LLI R7, 33
LUI R2, 0x80
LLI R4, -1
RSH R4, R2, 13
LLI R5, 4
JE R4, R5, shift_33_ok
shift_33_error: HALT ERROR
shift_33_ok:

; 34: LSH 0x0001, 14 -> 0x4000
LLI R7, 34
LLI R2, 1
LLI R4, -1
LSH R4, R2, 14
LUI R5, 0x40
JE R4, R5, shift_34_ok
shift_34_error: HALT ERROR
shift_34_ok:

; 35: RSH 0x8000, 14 -> 0x0002
LLI R7, 35
LUI R2, 0x80
LLI R4, -1
RSH R4, R2, 14
LLI R5, 2
JE R4, R5, shift_35_ok
shift_35_error: HALT ERROR
shift_35_ok:

; 36: LSH 0x0001, 15 -> 0x8000
LLI R7, 36
LLI R2, 1
LLI R4, -1
LSH R4, R2, 15
LUI R5, 0x80
JE R4, R5, shift_36_ok
shift_36_error: HALT ERROR
shift_36_ok:

; 37: RSH 0x8000, 15 -> 0x0001
LLI R7, 37
LUI R2, 0x80
LLI R4, -1
RSH R4, R2, 15
LLI R5, 1
JE R4, R5, shift_37_ok
shift_37_error: HALT ERROR
shift_37_ok:

; ---- 3. Upper bits, byte boundaries, truncation, and zero fill ----

; 38: RSH 0x8000, 0 -> 0x8000
LLI R7, 38
LUI R2, 0x80
LLI R4, -1
RSH R4, R2, 0
LUI R5, 0x80
JE R4, R5, shift_38_ok
shift_38_error: HALT ERROR
shift_38_ok:

; 39: LSH 0x8000, 0 -> 0x8000
LLI R7, 39
LUI R2, 0x80
LLI R4, -1
LSH R4, R2, 0
LUI R5, 0x80
JE R4, R5, shift_39_ok
shift_39_error: HALT ERROR
shift_39_ok:

; 40: LSH 0x8000, 1 -> 0x0000
LLI R7, 40
LUI R2, 0x80
LLI R4, -1
LSH R4, R2, 1
LLI R5, 0
JE R4, R5, shift_40_ok
shift_40_error: HALT ERROR
shift_40_ok:

; 41: RSH 0x0100, 1 -> 0x0080
LLI R7, 41
LUI R2, 0x01
LLI R4, -1
RSH R4, R2, 1
LUI R5, 0x01
ADDI R5, -128
JE R4, R5, shift_41_ok
shift_41_error: HALT ERROR
shift_41_ok:

; 42: LSH 0x0080, 1 -> 0x0100
LLI R7, 42
LUI R2, 0x01
ADDI R2, -128
LLI R4, -1
LSH R4, R2, 1
LUI R5, 0x01
JE R4, R5, shift_42_ok
shift_42_error: HALT ERROR
shift_42_ok:

; 43: RSH 0xFFFF, 1 -> 0x7FFF
LLI R7, 43
LLI R2, -1
LLI R4, -1
RSH R4, R2, 1
LUI R5, 0x80
ADDI R5, -1
JE R4, R5, shift_43_ok
shift_43_error: HALT ERROR
shift_43_ok:

; 44: LSH 0xFFFF, 1 -> 0xFFFE
LLI R7, 44
LLI R2, -1
LLI R4, -1
LSH R4, R2, 1
LLI R5, -2
JE R4, R5, shift_44_ok
shift_44_error: HALT ERROR
shift_44_ok:

; ---- 4. Mixed-bit pattern: several bits and shift controls active together ----

; 45: RSH 0xA55A, 3 -> 0x14AB
LLI R7, 45
LUI R2, 0xA5
ADDI R2, 90
LLI R4, -1
RSH R4, R2, 3
LUI R5, 0x15
ADDI R5, -85
JE R4, R5, shift_45_ok
shift_45_error: HALT ERROR
shift_45_ok:

; 46: LSH 0xA55A, 3 -> 0x2AD0
LLI R7, 46
LUI R2, 0xA5
ADDI R2, 90
LLI R4, -1
LSH R4, R2, 3
LUI R5, 0x2B
ADDI R5, -48
JE R4, R5, shift_46_ok
shift_46_error: HALT ERROR
shift_46_ok:

; 47: RSH 0xA55A, 7 -> 0x014A
LLI R7, 47
LUI R2, 0xA5
ADDI R2, 90
LLI R4, -1
RSH R4, R2, 7
LUI R5, 0x01
ADDI R5, 74
JE R4, R5, shift_47_ok
shift_47_error: HALT ERROR
shift_47_ok:

; 48: LSH 0xA55A, 7 -> 0xAD00
LLI R7, 48
LUI R2, 0xA5
ADDI R2, 90
LLI R4, -1
LSH R4, R2, 7
LUI R5, 0xAD
JE R4, R5, shift_48_ok
shift_48_error: HALT ERROR
shift_48_ok:

; 49: RSH 0xA55A, 8 -> 0x00A5
LLI R7, 49
LUI R2, 0xA5
ADDI R2, 90
LLI R4, -1
RSH R4, R2, 8
LUI R5, 0x01
ADDI R5, -91
JE R4, R5, shift_49_ok
shift_49_error: HALT ERROR
shift_49_ok:

; 50: LSH 0xA55A, 8 -> 0x5A00
LLI R7, 50
LUI R2, 0xA5
ADDI R2, 90
LLI R4, -1
LSH R4, R2, 8
LUI R5, 0x5A
JE R4, R5, shift_50_ok
shift_50_error: HALT ERROR
shift_50_ok:

; 51: RSH 0xA55A, 15 -> 0x0001
LLI R7, 51
LUI R2, 0xA5
ADDI R2, 90
LLI R4, -1
RSH R4, R2, 15
LLI R5, 1
JE R4, R5, shift_51_ok
shift_51_error: HALT ERROR
shift_51_ok:

; 52: LSH 0xA55A, 15 -> 0x0000
LLI R7, 52
LUI R2, 0xA5
ADDI R2, 90
LLI R4, -1
LSH R4, R2, 15
LLI R5, 0
JE R4, R5, shift_52_ok
shift_52_error: HALT ERROR
shift_52_ok:

; ---- 5. Both ends set: verify bits leaving either end ----

; 53: RSH 0x8001, 1 -> 0x4000
LLI R7, 53
LUI R2, 0x80
ADDI R2, 1
LLI R4, -1
RSH R4, R2, 1
LUI R5, 0x40
JE R4, R5, shift_53_ok
shift_53_error: HALT ERROR
shift_53_ok:

; 54: LSH 0x8001, 1 -> 0x0002
LLI R7, 54
LUI R2, 0x80
ADDI R2, 1
LLI R4, -1
LSH R4, R2, 1
LLI R5, 2
JE R4, R5, shift_54_ok
shift_54_error: HALT ERROR
shift_54_ok:

; 55: RSH 0x8001, 15 -> 0x0001
LLI R7, 55
LUI R2, 0x80
ADDI R2, 1
LLI R4, -1
RSH R4, R2, 15
LLI R5, 1
JE R4, R5, shift_55_ok
shift_55_error: HALT ERROR
shift_55_ok:

; 56: LSH 0x8001, 15 -> 0x8000
LLI R7, 56
LUI R2, 0x80
ADDI R2, 1
LLI R4, -1
LSH R4, R2, 15
LUI R5, 0x80
JE R4, R5, shift_56_ok
shift_56_error: HALT ERROR
shift_56_ok:

; ---- 6. In-place shifts: source and destination are the same register ----

; 57: RSH 0xA55A, 4 -> 0x0A55 (in-place)
LLI R7, 57
LUI R2, 0xA5
ADDI R2, 90
LUI R4, 0xA5
ADDI R4, 90
RSH R4, R4, 4
LUI R5, 0x0A
ADDI R5, 85
JE R4, R5, shift_57_ok
shift_57_error: HALT ERROR
shift_57_ok:

; 58: LSH 0xA55A, 4 -> 0x55A0 (in-place)
LLI R7, 58
LUI R2, 0xA5
ADDI R2, 90
LUI R4, 0xA5
ADDI R4, 90
LSH R4, R4, 4
LUI R5, 0x56
ADDI R5, -96
JE R4, R5, shift_58_ok
shift_58_error: HALT ERROR
shift_58_ok:

; 59: RSH 0xFFFF, 1 -> 0x7FFF (in-place)
LLI R7, 59
LLI R2, -1
LLI R4, -1
RSH R4, R4, 1
LUI R5, 0x80
ADDI R5, -1
JE R4, R5, shift_59_ok
shift_59_error: HALT ERROR
shift_59_ok:

; 60: LSH 0x8001, 15 -> 0x8000 (in-place)
LLI R7, 60
LUI R2, 0x80
ADDI R2, 1
LUI R4, 0x80
ADDI R4, 1
LSH R4, R4, 15
LUI R5, 0x80
JE R4, R5, shift_60_ok
shift_60_error: HALT ERROR
shift_60_ok:

passed:
LLI R7, 0
HALT PASS
