; Branch self-test: local HALT ERROR at each failing check; HALT PASS at the end.
; R7 = failing check number (0 on success); R2/R3 = comparison inputs.
; Signed: JGE/JL. Unsigned: JAE/JB. JE/JNE compare all 16 bits.
; Test JMP first, then every condition with equal, ordered and boundary inputs,
; backward branches, register jumps, link addresses, a jump to ROM 0x300,
; and adjacent conditional branches with changing taken/not-taken decisions.
; LI is used only to materialize label addresses; it expands to LUI/ADDI.

; 1: JMP must skip the following HALT.
LLI R7, 1
JMP branch_01_ok
branch_01_error:
HALT ERROR
branch_01_ok:

; 2: JE 0000, 0000 must take the forward branch.
LLI R7, 2
LLI R2, 0
LLI R3, 0
branch_02_probe:
JE R2, R3, branch_02_ok
branch_02_error:
HALT ERROR
branch_02_ok:

; 3: JNE 0000, 0000 must not take the forward branch.
LLI R7, 3
LLI R2, 0
LLI R3, 0
branch_03_probe:
JNE R2, R3, branch_03_error
JMP branch_03_ok
branch_03_error:
HALT ERROR
branch_03_ok:

; 4: JAE 0000, 0000 must take the forward branch.
LLI R7, 4
LLI R2, 0
LLI R3, 0
branch_04_probe:
JAE R2, R3, branch_04_ok
branch_04_error:
HALT ERROR
branch_04_ok:

; 5: JB 0000, 0000 must not take the forward branch.
LLI R7, 5
LLI R2, 0
LLI R3, 0
branch_05_probe:
JB R2, R3, branch_05_error
JMP branch_05_ok
branch_05_error:
HALT ERROR
branch_05_ok:

; 6: JGE 0000, 0000 must take the forward branch.
LLI R7, 6
LLI R2, 0
LLI R3, 0
branch_06_probe:
JGE R2, R3, branch_06_ok
branch_06_error:
HALT ERROR
branch_06_ok:

; 7: JL 0000, 0000 must not take the forward branch.
LLI R7, 7
LLI R2, 0
LLI R3, 0
branch_07_probe:
JL R2, R3, branch_07_error
JMP branch_07_ok
branch_07_error:
HALT ERROR
branch_07_ok:

; 8: JE 0001, 0002 must not take the forward branch.
LLI R7, 8
LLI R2, 1
LLI R3, 2
branch_08_probe:
JE R2, R3, branch_08_error
JMP branch_08_ok
branch_08_error:
HALT ERROR
branch_08_ok:

; 9: JNE 0001, 0002 must take the forward branch.
LLI R7, 9
LLI R2, 1
LLI R3, 2
branch_09_probe:
JNE R2, R3, branch_09_ok
branch_09_error:
HALT ERROR
branch_09_ok:

; 10: JAE 0001, 0002 must not take the forward branch.
LLI R7, 10
LLI R2, 1
LLI R3, 2
branch_10_probe:
JAE R2, R3, branch_10_error
JMP branch_10_ok
branch_10_error:
HALT ERROR
branch_10_ok:

; 11: JB 0001, 0002 must take the forward branch.
LLI R7, 11
LLI R2, 1
LLI R3, 2
branch_11_probe:
JB R2, R3, branch_11_ok
branch_11_error:
HALT ERROR
branch_11_ok:

; 12: JGE 0001, 0002 must not take the forward branch.
LLI R7, 12
LLI R2, 1
LLI R3, 2
branch_12_probe:
JGE R2, R3, branch_12_error
JMP branch_12_ok
branch_12_error:
HALT ERROR
branch_12_ok:

; 13: JL 0001, 0002 must take the forward branch.
LLI R7, 13
LLI R2, 1
LLI R3, 2
branch_13_probe:
JL R2, R3, branch_13_ok
branch_13_error:
HALT ERROR
branch_13_ok:

; 14: JE 0002, 0001 must not take the forward branch.
LLI R7, 14
LLI R2, 2
LLI R3, 1
branch_14_probe:
JE R2, R3, branch_14_error
JMP branch_14_ok
branch_14_error:
HALT ERROR
branch_14_ok:

; 15: JNE 0002, 0001 must take the forward branch.
LLI R7, 15
LLI R2, 2
LLI R3, 1
branch_15_probe:
JNE R2, R3, branch_15_ok
branch_15_error:
HALT ERROR
branch_15_ok:

; 16: JAE 0002, 0001 must take the forward branch.
LLI R7, 16
LLI R2, 2
LLI R3, 1
branch_16_probe:
JAE R2, R3, branch_16_ok
branch_16_error:
HALT ERROR
branch_16_ok:

; 17: JB 0002, 0001 must not take the forward branch.
LLI R7, 17
LLI R2, 2
LLI R3, 1
branch_17_probe:
JB R2, R3, branch_17_error
JMP branch_17_ok
branch_17_error:
HALT ERROR
branch_17_ok:

; 18: JGE 0002, 0001 must take the forward branch.
LLI R7, 18
LLI R2, 2
LLI R3, 1
branch_18_probe:
JGE R2, R3, branch_18_ok
branch_18_error:
HALT ERROR
branch_18_ok:

; 19: JL 0002, 0001 must not take the forward branch.
LLI R7, 19
LLI R2, 2
LLI R3, 1
branch_19_probe:
JL R2, R3, branch_19_error
JMP branch_19_ok
branch_19_error:
HALT ERROR
branch_19_ok:

; 20: JE FFFF, 0001 must not take the forward branch.
LLI R7, 20
LLI R2, -1
LLI R3, 1
branch_20_probe:
JE R2, R3, branch_20_error
JMP branch_20_ok
branch_20_error:
HALT ERROR
branch_20_ok:

; 21: JNE FFFF, 0001 must take the forward branch.
LLI R7, 21
LLI R2, -1
LLI R3, 1
branch_21_probe:
JNE R2, R3, branch_21_ok
branch_21_error:
HALT ERROR
branch_21_ok:

; 22: JAE FFFF, 0001 must take the forward branch.
LLI R7, 22
LLI R2, -1
LLI R3, 1
branch_22_probe:
JAE R2, R3, branch_22_ok
branch_22_error:
HALT ERROR
branch_22_ok:

; 23: JB FFFF, 0001 must not take the forward branch.
LLI R7, 23
LLI R2, -1
LLI R3, 1
branch_23_probe:
JB R2, R3, branch_23_error
JMP branch_23_ok
branch_23_error:
HALT ERROR
branch_23_ok:

; 24: JGE FFFF, 0001 must not take the forward branch.
LLI R7, 24
LLI R2, -1
LLI R3, 1
branch_24_probe:
JGE R2, R3, branch_24_error
JMP branch_24_ok
branch_24_error:
HALT ERROR
branch_24_ok:

; 25: JL FFFF, 0001 must take the forward branch.
LLI R7, 25
LLI R2, -1
LLI R3, 1
branch_25_probe:
JL R2, R3, branch_25_ok
branch_25_error:
HALT ERROR
branch_25_ok:

; 26: JE 8000, 0001 must not take the forward branch.
LLI R7, 26
LUI R2, 0x80
LLI R3, 1
branch_26_probe:
JE R2, R3, branch_26_error
JMP branch_26_ok
branch_26_error:
HALT ERROR
branch_26_ok:

; 27: JNE 8000, 0001 must take the forward branch.
LLI R7, 27
LUI R2, 0x80
LLI R3, 1
branch_27_probe:
JNE R2, R3, branch_27_ok
branch_27_error:
HALT ERROR
branch_27_ok:

; 28: JAE 8000, 0001 must take the forward branch.
LLI R7, 28
LUI R2, 0x80
LLI R3, 1
branch_28_probe:
JAE R2, R3, branch_28_ok
branch_28_error:
HALT ERROR
branch_28_ok:

; 29: JB 8000, 0001 must not take the forward branch.
LLI R7, 29
LUI R2, 0x80
LLI R3, 1
branch_29_probe:
JB R2, R3, branch_29_error
JMP branch_29_ok
branch_29_error:
HALT ERROR
branch_29_ok:

; 30: JGE 8000, 0001 must not take the forward branch.
LLI R7, 30
LUI R2, 0x80
LLI R3, 1
branch_30_probe:
JGE R2, R3, branch_30_error
JMP branch_30_ok
branch_30_error:
HALT ERROR
branch_30_ok:

; 31: JL 8000, 0001 must take the forward branch.
LLI R7, 31
LUI R2, 0x80
LLI R3, 1
branch_31_probe:
JL R2, R3, branch_31_ok
branch_31_error:
HALT ERROR
branch_31_ok:

; 32: JE 7FFF, FFFF must not take the forward branch.
LLI R7, 32
LUI R2, 0x80
ADDI R2, -1
LLI R3, -1
branch_32_probe:
JE R2, R3, branch_32_error
JMP branch_32_ok
branch_32_error:
HALT ERROR
branch_32_ok:

; 33: JNE 7FFF, FFFF must take the forward branch.
LLI R7, 33
LUI R2, 0x80
ADDI R2, -1
LLI R3, -1
branch_33_probe:
JNE R2, R3, branch_33_ok
branch_33_error:
HALT ERROR
branch_33_ok:

; 34: JAE 7FFF, FFFF must not take the forward branch.
LLI R7, 34
LUI R2, 0x80
ADDI R2, -1
LLI R3, -1
branch_34_probe:
JAE R2, R3, branch_34_error
JMP branch_34_ok
branch_34_error:
HALT ERROR
branch_34_ok:

; 35: JB 7FFF, FFFF must take the forward branch.
LLI R7, 35
LUI R2, 0x80
ADDI R2, -1
LLI R3, -1
branch_35_probe:
JB R2, R3, branch_35_ok
branch_35_error:
HALT ERROR
branch_35_ok:

; 36: JGE 7FFF, FFFF must take the forward branch.
LLI R7, 36
LUI R2, 0x80
ADDI R2, -1
LLI R3, -1
branch_36_probe:
JGE R2, R3, branch_36_ok
branch_36_error:
HALT ERROR
branch_36_ok:

; 37: JL 7FFF, FFFF must not take the forward branch.
LLI R7, 37
LUI R2, 0x80
ADDI R2, -1
LLI R3, -1
branch_37_probe:
JL R2, R3, branch_37_error
JMP branch_37_ok
branch_37_error:
HALT ERROR
branch_37_ok:

; 38: JE 8000, 7FFF must not take the forward branch.
LLI R7, 38
LUI R2, 0x80
LUI R3, 0x80
ADDI R3, -1
branch_38_probe:
JE R2, R3, branch_38_error
JMP branch_38_ok
branch_38_error:
HALT ERROR
branch_38_ok:

; 39: JNE 8000, 7FFF must take the forward branch.
LLI R7, 39
LUI R2, 0x80
LUI R3, 0x80
ADDI R3, -1
branch_39_probe:
JNE R2, R3, branch_39_ok
branch_39_error:
HALT ERROR
branch_39_ok:

; 40: JAE 8000, 7FFF must take the forward branch.
LLI R7, 40
LUI R2, 0x80
LUI R3, 0x80
ADDI R3, -1
branch_40_probe:
JAE R2, R3, branch_40_ok
branch_40_error:
HALT ERROR
branch_40_ok:

; 41: JB 8000, 7FFF must not take the forward branch.
LLI R7, 41
LUI R2, 0x80
LUI R3, 0x80
ADDI R3, -1
branch_41_probe:
JB R2, R3, branch_41_error
JMP branch_41_ok
branch_41_error:
HALT ERROR
branch_41_ok:

; 42: JGE 8000, 7FFF must not take the forward branch.
LLI R7, 42
LUI R2, 0x80
LUI R3, 0x80
ADDI R3, -1
branch_42_probe:
JGE R2, R3, branch_42_error
JMP branch_42_ok
branch_42_error:
HALT ERROR
branch_42_ok:

; 43: JL 8000, 7FFF must take the forward branch.
LLI R7, 43
LUI R2, 0x80
LUI R3, 0x80
ADDI R3, -1
branch_43_probe:
JL R2, R3, branch_43_ok
branch_43_error:
HALT ERROR
branch_43_ok:

; 44: JE FFFF, 0000 must not take the forward branch.
LLI R7, 44
LLI R2, -1
LLI R3, 0
branch_44_probe:
JE R2, R3, branch_44_error
JMP branch_44_ok
branch_44_error:
HALT ERROR
branch_44_ok:

; 45: JNE FFFF, 0000 must take the forward branch.
LLI R7, 45
LLI R2, -1
LLI R3, 0
branch_45_probe:
JNE R2, R3, branch_45_ok
branch_45_error:
HALT ERROR
branch_45_ok:

; 46: JAE FFFF, 0000 must take the forward branch.
LLI R7, 46
LLI R2, -1
LLI R3, 0
branch_46_probe:
JAE R2, R3, branch_46_ok
branch_46_error:
HALT ERROR
branch_46_ok:

; 47: JB FFFF, 0000 must not take the forward branch.
LLI R7, 47
LLI R2, -1
LLI R3, 0
branch_47_probe:
JB R2, R3, branch_47_error
JMP branch_47_ok
branch_47_error:
HALT ERROR
branch_47_ok:

; 48: JGE FFFF, 0000 must not take the forward branch.
LLI R7, 48
LLI R2, -1
LLI R3, 0
branch_48_probe:
JGE R2, R3, branch_48_error
JMP branch_48_ok
branch_48_error:
HALT ERROR
branch_48_ok:

; 49: JL FFFF, 0000 must take the forward branch.
LLI R7, 49
LLI R2, -1
LLI R3, 0
branch_49_probe:
JL R2, R3, branch_49_ok
branch_49_error:
HALT ERROR
branch_49_ok:

; 50: JE must take a backward branch (2, 2).
LLI R7, 50
LLI R2, 2
LLI R3, 2
JMP branch_50_probe
branch_50_target:
JMP branch_50_ok
branch_50_probe:
JE R2, R3, branch_50_target
branch_50_error:
HALT ERROR
branch_50_ok:

; 51: JNE must take a backward branch (1, 2).
LLI R7, 51
LLI R2, 1
LLI R3, 2
JMP branch_51_probe
branch_51_target:
JMP branch_51_ok
branch_51_probe:
JNE R2, R3, branch_51_target
branch_51_error:
HALT ERROR
branch_51_ok:

; 52: JAE must take a backward branch (2, 2).
LLI R7, 52
LLI R2, 2
LLI R3, 2
JMP branch_52_probe
branch_52_target:
JMP branch_52_ok
branch_52_probe:
JAE R2, R3, branch_52_target
branch_52_error:
HALT ERROR
branch_52_ok:

; 53: JB must take a backward branch (1, 2).
LLI R7, 53
LLI R2, 1
LLI R3, 2
JMP branch_53_probe
branch_53_target:
JMP branch_53_ok
branch_53_probe:
JB R2, R3, branch_53_target
branch_53_error:
HALT ERROR
branch_53_ok:

; 54: JGE must take a backward branch (2, 2).
LLI R7, 54
LLI R2, 2
LLI R3, 2
JMP branch_54_probe
branch_54_target:
JMP branch_54_ok
branch_54_probe:
JGE R2, R3, branch_54_target
branch_54_error:
HALT ERROR
branch_54_ok:

; 55: JL must take a backward branch (1, 2).
LLI R7, 55
LLI R2, 1
LLI R3, 2
JMP branch_55_probe
branch_55_target:
JMP branch_55_ok
branch_55_probe:
JL R2, R3, branch_55_target
branch_55_error:
HALT ERROR
branch_55_ok:

; 56: JMPR must use the full register target and flush fallthrough.
LLI R7, 56
LI R2, branch_56_ok
JMPR R2
branch_56_error:
HALT ERROR
branch_56_ok:

; 57: JAL must jump and store the address after its TWO words.
LLI R7, 57
LLI R4, -1
JAL R4, branch_57_target
branch_57_return:
branch_57_error:
HALT ERROR
branch_57_target:
LI R5, branch_57_return
JE R4, R5, branch_57_ok
branch_57_link_error:
HALT ERROR
branch_57_ok:

; 58: JALR must jump and store the address after its TWO words (second is dummy).
LLI R7, 58
LI R2, branch_58_target
LLI R4, -1
JALR R4, R2
branch_58_return:
branch_58_error:
HALT ERROR
branch_58_target:
LI R5, branch_58_return
JE R4, R5, branch_58_ok
branch_58_link_error:
HALT ERROR
branch_58_ok:

; 59: JAL followed by JMPR must return exactly to the next instruction.
LLI R7, 59
JAL R4, branch_59_body
branch_59_return:
JMP branch_59_ok
branch_59_error:
HALT ERROR
branch_59_body:
JMPR R4
branch_59_return_error:
HALT ERROR
branch_59_ok:

; 60: Long target uses PC bits 8 and 9; then jump backward to the final checks.
LLI R7, 60
JMP branch_60_high
branch_60_error:
HALT ERROR
branch_60_return:

; 61: Adjacent false then true branches must make independent decisions.
LLI R7, 61
LLI R2, 1
LLI R3, 2
JE R2, R3, branch_61_error
JNE R2, R3, branch_61_ok
branch_61_error:
HALT ERROR
branch_61_ok:

; 62: A taken branch must not make the next false branch take as well.
LLI R7, 62
JNE R2, R3, branch_62_target
branch_62_error:
HALT ERROR
branch_62_target:
JE R2, R3, branch_62_error_2
JNE R2, R3, branch_62_ok
branch_62_error_2:
HALT ERROR
branch_62_ok:
LLI R7, 0
branches_pass:
HALT PASS

.org 0x300
branch_60_high:
JMP branch_60_return
branch_60_high_error:
HALT ERROR
