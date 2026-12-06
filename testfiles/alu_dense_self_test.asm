; Dense integer ALU self-test: 16 bursts, 64 checks; no delay NOPs.
; Each burst has 15-21 consecutive instructions, with no branches/checks inside.
; R2/R3/R4/R6 carry their values between bursts. R5 is expected; R7 is check ID.
; Check order after each burst: R4, R2, R3, R6. The first JE follows ALU directly.
; Failure halts locally: read R7, then the named actual register and R5.
; Each ALU line lists its expected destination value in hexadecimal.
; PASS sets R7=0. No RAM, stack, calls, FPU, or LI pseudo-instructions.
; MUL uses unsigned low-byte inputs. LLI sign-extends; shifts use the local ISA.

LLI R2, 1
LLI R3, 2
LLI R4, 3
LLI R6, 4

; Burst 1: Immediate dependencies and alternating source positions.
; Checkpoint: R2=001F, R3=0015, R4=0024, R6=0007.
; Check 1: R4 must equal 0024.
LLI R7, 1
dense_01_expected:
LLI R5, 36
dense_burst_01_start:
ADD R4, R2, R3         ; R4=0003
ADD R2, R4, R6         ; R2=0007
SUB R3, R2, R4         ; R3=0004
ADD R6, R3, R2         ; R6=000B
SUB R4, R6, R3         ; R4=0007
ADD R3, R4, R2         ; R3=000E
SUB R2, R3, R6         ; R2=0003
ADD R6, R2, R4         ; R6=000A
ADD R4, R6, R3         ; R4=0018
SUB R3, R4, R2         ; R3=0015
ADD R2, R3, R6         ; R2=001F
SUB R6, R2, R4         ; R6=0007
ADD R4, R6, R2         ; R4=0026
ADD R4, R4, R3         ; R4=003B
XOR R4, R4, R2         ; R4=0024
dense_01_probe:
JE R4, R5, dense_01_ok
dense_01_error:
HALT ERROR
dense_01_ok:

; Check 2: R2 must equal 001F.
LLI R7, 2
dense_02_expected:
LLI R5, 31
dense_02_probe:
JE R2, R5, dense_02_ok
dense_02_error:
HALT ERROR
dense_02_ok:

; Check 3: R3 must equal 0015.
LLI R7, 3
dense_03_expected:
LLI R5, 21
dense_03_probe:
JE R3, R5, dense_03_ok
dense_03_error:
HALT ERROR
dense_03_ok:

; Check 4: R6 must equal 0007.
LLI R7, 4
dense_04_expected:
LLI R5, 7
dense_04_probe:
JE R6, R5, dense_04_ok
dense_04_error:
HALT ERROR
dense_04_ok:

; Burst 2: Repeated writes to the same destination; youngest result must win.
; Checkpoint: R2=FF31, R3=FFF1, R4=FFF1, R6=0007.
; Check 5: R4 must equal FFF1.
LLI R7, 5
dense_05_expected:
LLI R5, -15
dense_burst_02_start:
LLI R4, 120            ; R4=0078
ADDI R4, 7             ; R4=007F
ADDI R4, 1             ; R4=0080
ADD R4, R4, R4         ; R4=0100
SUB R4, R4, R2         ; R4=00E1
ADD R4, R3, R4         ; R4=00F6
ADDI R4, -128          ; R4=0076
ADDI R4, 127           ; R4=00F5
SUB R4, R6, R4         ; R4=FF12
ADD R2, R4, R2         ; R2=FF31
ADD R4, R2, R3         ; R4=FF46
SUB R4, R4, R6         ; R4=FF3F
NOT R4, R4             ; R4=00C0
XOR R3, R4, R2         ; R3=FFF1
XOR R4, R4, R2         ; R4=FFF1
dense_05_probe:
JE R4, R5, dense_05_ok
dense_05_error:
HALT ERROR
dense_05_ok:

; Check 6: R2 must equal FF31.
LLI R7, 6
dense_06_expected:
LUI R5, 0xFF
ADDI R5, 49
dense_06_probe:
JE R2, R5, dense_06_ok
dense_06_error:
HALT ERROR
dense_06_ok:

; Check 7: R3 must equal FFF1.
LLI R7, 7
dense_07_expected:
LLI R5, -15
dense_07_probe:
JE R3, R5, dense_07_ok
dense_07_error:
HALT ERROR
dense_07_ok:

; Check 8: R6 must equal 0007.
LLI R7, 8
dense_08_expected:
LLI R5, 7
dense_08_probe:
JE R6, R5, dense_08_ok
dense_08_error:
HALT ERROR
dense_08_ok:

; Burst 3: AND/OR/XOR/NOT forwarding through both inputs.
; Checkpoint: R2=0006, R3=0006, R4=0006, R6=0006.
; Check 9: R4 must equal 0006.
LLI R7, 9
dense_09_expected:
LLI R5, 6
dense_burst_03_start:
NOT R2, R3             ; R2=000E
XOR R4, R2, R6         ; R4=0009
OR R3, R4, R2          ; R3=000F
AND R6, R3, R4         ; R6=0009
NOT R4, R6             ; R4=FFF6
XOR R2, R4, R3         ; R2=FFF9
OR R6, R2, R4          ; R6=FFFF
AND R3, R6, R2         ; R3=FFF9
NOT R2, R2             ; R2=0006
XOR R4, R3, R2         ; R4=FFFF
OR R3, R4, R6          ; R3=FFFF
AND R6, R2, R3         ; R6=0006
NOT R4, R3             ; R4=0000
XOR R3, R6, R4         ; R3=0006
XOR R4, R4, R2         ; R4=0006
dense_09_probe:
JE R4, R5, dense_09_ok
dense_09_error:
HALT ERROR
dense_09_ok:

; Check 10: R2 must equal 0006.
LLI R7, 10
dense_10_expected:
LLI R5, 6
dense_10_probe:
JE R2, R5, dense_10_ok
dense_10_error:
HALT ERROR
dense_10_ok:

; Check 11: R3 must equal 0006.
LLI R7, 11
dense_11_expected:
LLI R5, 6
dense_11_probe:
JE R3, R5, dense_11_ok
dense_11_error:
HALT ERROR
dense_11_ok:

; Check 12: R6 must equal 0006.
LLI R7, 12
dense_12_expected:
LLI R5, 6
dense_12_probe:
JE R6, R5, dense_12_ok
dense_12_error:
HALT ERROR
dense_12_ok:

; Burst 4: Byte carries, signed-byte immediates and 16-bit wraparound.
; Checkpoint: R2=0104, R3=FFFE, R4=0302, R6=0102.
; Check 13: R4 must equal 0302.
LLI R7, 13
dense_13_expected:
LUI R5, 0x03
ADDI R5, 2
dense_burst_04_start:
LUI R2, 1              ; R2=0100
ADDI R2, -1            ; R2=00FF
LLI R3, 1              ; R3=0001
ADD R4, R2, R3         ; R4=0100
NOT R6, R4             ; R6=FEFF
ADD R2, R6, R4         ; R2=FFFF
ADDI R2, 1             ; R2=0000
SUB R3, R2, R3         ; R3=FFFF
ADDI R3, -128          ; R3=FF7F
ADDI R3, 127           ; R3=FFFE
ADD R4, R3, R6         ; R4=FEFD
NOT R6, R4             ; R6=0102
SUB R2, R6, R3         ; R2=0104
ADD R4, R2, R6         ; R4=0206
XOR R4, R4, R2         ; R4=0302
dense_13_probe:
JE R4, R5, dense_13_ok
dense_13_error:
HALT ERROR
dense_13_ok:

; Check 14: R2 must equal 0104.
LLI R7, 14
dense_14_expected:
LUI R5, 0x01
ADDI R5, 4
dense_14_probe:
JE R2, R5, dense_14_ok
dense_14_error:
HALT ERROR
dense_14_ok:

; Check 15: R3 must equal FFFE.
LLI R7, 15
dense_15_expected:
LLI R5, -2
dense_15_probe:
JE R3, R5, dense_15_ok
dense_15_error:
HALT ERROR
dense_15_ok:

; Check 16: R6 must equal 0102.
LLI R7, 16
dense_16_expected:
LUI R5, 0x01
ADDI R5, 2
dense_16_probe:
JE R6, R5, dense_16_ok
dense_16_error:
HALT ERROR
dense_16_ok:

; Burst 5: Interleaved independent chains and consumers one/two/three writes later.
; Checkpoint: R2=0006, R3=FEFA, R4=FDF4, R6=010C.
; Check 17: R4 must equal FDF4.
LLI R7, 17
dense_17_expected:
LUI R5, 0xFE
ADDI R5, -12
dense_burst_05_start:
ADDI R2, 3             ; R2=0107
ADDI R3, -5            ; R3=FFF9
ADDI R6, 7             ; R6=0109
ADD R4, R2, R3         ; R4=0100
SUB R2, R4, R6         ; R2=FFF7
XOR R3, R3, R4         ; R3=FEF9
OR R6, R6, R2          ; R6=FFFF
ADD R4, R6, R3         ; R4=FEF8
ADDI R2, -1            ; R2=FFF6
ADDI R3, 1             ; R3=FEFA
XOR R6, R2, R3         ; R6=010C
SUB R4, R4, R6         ; R4=FDEC
ADD R2, R3, R6         ; R2=0006
ADD R4, R2, R4         ; R4=FDF2
XOR R4, R4, R2         ; R4=FDF4
dense_17_probe:
JE R4, R5, dense_17_ok
dense_17_error:
HALT ERROR
dense_17_ok:

; Check 18: R2 must equal 0006.
LLI R7, 18
dense_18_expected:
LLI R5, 6
dense_18_probe:
JE R2, R5, dense_18_ok
dense_18_error:
HALT ERROR
dense_18_ok:

; Check 19: R3 must equal FEFA.
LLI R7, 19
dense_19_expected:
LUI R5, 0xFF
ADDI R5, -6
dense_19_probe:
JE R3, R5, dense_19_ok
dense_19_error:
HALT ERROR
dense_19_ok:

; Check 20: R6 must equal 010C.
LLI R7, 20
dense_20_expected:
LUI R5, 0x01
ADDI R5, 12
dense_20_probe:
JE R6, R5, dense_20_ok
dense_20_error:
HALT ERROR
dense_20_ok:

; Burst 6: Unsigned low-byte MUL; full-width products consumed immediately.
; Checkpoint: R2=0001, R3=0001, R4=0003, R6=0001.
; Check 21: R4 must equal 0003.
LLI R7, 21
dense_21_expected:
LLI R5, 3
dense_burst_06_start:
LLI R2, -1             ; R2=FFFF
LLI R3, -1             ; R3=FFFF
MUL R4, R2, R3         ; R4=FE01
ADD R6, R4, R3         ; R6=FE00
MUL R2, R6, R4         ; R2=0000
XOR R3, R2, R4         ; R3=FE01
MUL R6, R3, R2         ; R6=0000
ADD R4, R6, R3         ; R4=FE01
MUL R4, R4, R4         ; R4=0001
SUB R2, R4, R6         ; R2=0001
MUL R3, R2, R3         ; R3=0001
OR R6, R3, R4          ; R6=0001
MUL R2, R6, R2         ; R2=0001
ADD R4, R2, R3         ; R4=0002
XOR R4, R4, R2         ; R4=0003
dense_21_probe:
JE R4, R5, dense_21_ok
dense_21_error:
HALT ERROR
dense_21_ok:

; Check 22: R2 must equal 0001.
LLI R7, 22
dense_22_expected:
LLI R5, 1
dense_22_probe:
JE R2, R5, dense_22_ok
dense_22_error:
HALT ERROR
dense_22_ok:

; Check 23: R3 must equal 0001.
LLI R7, 23
dense_23_expected:
LLI R5, 1
dense_23_probe:
JE R3, R5, dense_23_ok
dense_23_error:
HALT ERROR
dense_23_ok:

; Check 24: R6 must equal 0001.
LLI R7, 24
dense_24_expected:
LLI R5, 1
dense_24_probe:
JE R6, R5, dense_24_ok
dense_24_error:
HALT ERROR
dense_24_ok:

; Burst 7: Logical shifts interleaved with arithmetic and bitwise ALU.
; Checkpoint: R2=01A0, R3=0068, R4=9898, R6=98D0.
; Check 25: R4 must equal 9898.
LLI R7, 25
dense_25_expected:
LUI R5, 0x99
ADDI R5, -104
dense_burst_07_start:
LUI R2, 0x81           ; R2=8100
ADDI R2, 3             ; R2=8103
RSH R3, R2, 1          ; R3=4081
LSH R4, R3, 3          ; R4=0408
XOR R6, R4, R2         ; R6=850B
RSH R2, R6, 4          ; R2=0850
ADD R3, R2, R3         ; R3=48D1
LSH R6, R3, 7          ; R6=6880
OR R4, R6, R2          ; R4=68D0
RSH R3, R4, 8          ; R3=0068
LSH R2, R3, 2          ; R2=01A0
SUB R6, R2, R4         ; R6=98D0
RSH R4, R6, 0          ; R4=98D0
ADD R4, R4, R3         ; R4=9938
XOR R4, R4, R2         ; R4=9898
dense_25_probe:
JE R4, R5, dense_25_ok
dense_25_error:
HALT ERROR
dense_25_ok:

; Check 26: R2 must equal 01A0.
LLI R7, 26
dense_26_expected:
LUI R5, 0x02
ADDI R5, -96
dense_26_probe:
JE R2, R5, dense_26_ok
dense_26_error:
HALT ERROR
dense_26_ok:

; Check 27: R3 must equal 0068.
LLI R7, 27
dense_27_expected:
LLI R5, 104
dense_27_probe:
JE R3, R5, dense_27_ok
dense_27_error:
HALT ERROR
dense_27_ok:

; Check 28: R6 must equal 98D0.
LLI R7, 28
dense_28_expected:
LUI R5, 0x99
ADDI R5, -48
dense_28_probe:
JE R6, R5, dense_28_ok
dense_28_error:
HALT ERROR
dense_28_ok:

; Burst 8: SET outputs immediately used as operands; signed overflow boundaries.
; Checkpoint: R2=0001, R3=0001, R4=0001, R6=0001.
; Check 29: R4 must equal 0001.
LLI R7, 29
dense_29_expected:
LLI R5, 1
dense_burst_08_start:
LUI R2, 0x80           ; R2=8000
LLI R3, -1             ; R3=FFFF
SGE R4, R2, R3         ; R4=0000
SL R6, R2, R3          ; R6=0001
ADD R4, R4, R6         ; R4=0001
SAE R3, R2, R3         ; R3=0000
SB R2, R2, R3          ; R2=0000
XOR R6, R2, R3         ; R6=0000
SE R3, R6, R4          ; R3=0000
SNE R2, R3, R4         ; R2=0001
ADD R4, R2, R3         ; R4=0001
SL R6, R3, R2          ; R6=0001
SGE R3, R2, R6         ; R3=0001
SUB R4, R4, R6         ; R4=0000
XOR R4, R4, R2         ; R4=0001
dense_29_probe:
JE R4, R5, dense_29_ok
dense_29_error:
HALT ERROR
dense_29_ok:

; Check 30: R2 must equal 0001.
LLI R7, 30
dense_30_expected:
LLI R5, 1
dense_30_probe:
JE R2, R5, dense_30_ok
dense_30_error:
HALT ERROR
dense_30_ok:

; Check 31: R3 must equal 0001.
LLI R7, 31
dense_31_expected:
LLI R5, 1
dense_31_probe:
JE R3, R5, dense_31_ok
dense_31_error:
HALT ERROR
dense_31_ok:

; Check 32: R6 must equal 0001.
LLI R7, 32
dense_32_expected:
LLI R5, 1
dense_32_probe:
JE R6, R5, dense_32_ok
dense_32_error:
HALT ERROR
dense_32_ok:

; Burst 9: LLI/LUI overwrite old bits while the next instruction consumes them.
; Checkpoint: R2=FF80, R3=007F, R4=7F7F, R6=8000.
; Check 33: R4 must equal 7F7F.
LLI R7, 33
dense_33_expected:
LUI R5, 0x7F
ADDI R5, 127
dense_burst_09_start:
LUI R2, 0xAB           ; R2=AB00
LLI R2, -1             ; R2=FFFF
ADD R3, R2, R4         ; R3=0000
LUI R3, 0x12           ; R3=1200
OR R6, R3, R2          ; R6=FFFF
LLI R6, 7              ; R6=0007
MUL R4, R6, R6         ; R4=0031
LUI R4, 1              ; R4=0100
SUB R2, R4, R6         ; R2=00F9
LLI R2, -128           ; R2=FF80
NOT R3, R2             ; R3=007F
LUI R6, 0x80           ; R6=8000
ADD R4, R6, R3         ; R4=807F
SUB R4, R4, R2         ; R4=80FF
XOR R4, R4, R2         ; R4=7F7F
dense_33_probe:
JE R4, R5, dense_33_ok
dense_33_error:
HALT ERROR
dense_33_ok:

; Check 34: R2 must equal FF80.
LLI R7, 34
dense_34_expected:
LLI R5, -128
dense_34_probe:
JE R2, R5, dense_34_ok
dense_34_error:
HALT ERROR
dense_34_ok:

; Check 35: R3 must equal 007F.
LLI R7, 35
dense_35_expected:
LLI R5, 127
dense_35_probe:
JE R3, R5, dense_35_ok
dense_35_error:
HALT ERROR
dense_35_ok:

; Check 36: R6 must equal 8000.
LLI R7, 36
dense_36_expected:
LUI R5, 0x80
dense_36_probe:
JE R6, R5, dense_36_ok
dense_36_error:
HALT ERROR
dense_36_ok:

; Burst 10: Same register used twice, overwritten, then used as source B.
; Checkpoint: R2=FFFE, R3=01FC, R4=FE00, R6=FF02.
; Check 37: R4 must equal FE00.
LLI R7, 37
dense_37_expected:
LUI R5, 0xFE
dense_burst_10_start:
ADD R2, R3, R3         ; R2=00FE
SUB R3, R6, R2         ; R3=7F02
ADD R2, R3, R2         ; R2=8000
NOT R6, R2             ; R6=7FFF
XOR R4, R6, R6         ; R4=0000
ADD R4, R4, R2         ; R4=8000
OR R2, R3, R4          ; R2=FF02
AND R3, R2, R6         ; R3=7F02
XOR R6, R4, R3         ; R6=FF02
SUB R4, R2, R6         ; R4=0000
NOT R4, R4             ; R4=FFFF
ADD R2, R4, R4         ; R2=FFFE
MUL R3, R2, R6         ; R3=01FC
SUB R4, R3, R2         ; R4=01FE
XOR R4, R4, R2         ; R4=FE00
dense_37_probe:
JE R4, R5, dense_37_ok
dense_37_error:
HALT ERROR
dense_37_ok:

; Check 38: R2 must equal FFFE.
LLI R7, 38
dense_38_expected:
LLI R5, -2
dense_38_probe:
JE R2, R5, dense_38_ok
dense_38_error:
HALT ERROR
dense_38_ok:

; Check 39: R3 must equal 01FC.
LLI R7, 39
dense_39_expected:
LUI R5, 0x02
ADDI R5, -4
dense_39_probe:
JE R3, R5, dense_39_ok
dense_39_error:
HALT ERROR
dense_39_ok:

; Check 40: R6 must equal FF02.
LLI R7, 40
dense_40_expected:
LUI R5, 0xFF
ADDI R5, 2
dense_40_probe:
JE R6, R5, dense_40_ok
dense_40_error:
HALT ERROR
dense_40_ok:

; Burst 11: Arithmetic shifts, zero counts and sign-bit transitions.
; Checkpoint: R2=0000, R3=0000, R4=FFFF, R6=0000.
; Check 41: R4 must equal FFFF.
LLI R7, 41
dense_41_expected:
LLI R5, -1
dense_burst_11_start:
LUI R2, 0x80           ; R2=8000
ADDI R2, 1             ; R2=8001
RASH R3, R2, 1         ; R3=C000
ADD R6, R3, R2         ; R6=4001
LASH R4, R6, 1         ; R4=8002
XOR R2, R4, R3         ; R2=4002
RASH R6, R2, 15        ; R6=0000
LSH R3, R6, 15         ; R3=0000
RSH R4, R3, 15         ; R4=0000
SUB R2, R4, R6         ; R2=0000
RASH R3, R2, 0         ; R3=0000
LASH R6, R3, 0         ; R6=0000
ADD R4, R6, R2         ; R4=0000
NOT R4, R4             ; R4=FFFF
XOR R4, R4, R2         ; R4=FFFF
dense_41_probe:
JE R4, R5, dense_41_ok
dense_41_error:
HALT ERROR
dense_41_ok:

; Check 42: R2 must equal 0000.
LLI R7, 42
dense_42_expected:
LLI R5, 0
dense_42_probe:
JE R2, R5, dense_42_ok
dense_42_error:
HALT ERROR
dense_42_ok:

; Check 43: R3 must equal 0000.
LLI R7, 43
dense_43_expected:
LLI R5, 0
dense_43_probe:
JE R3, R5, dense_43_ok
dense_43_error:
HALT ERROR
dense_43_ok:

; Check 44: R6 must equal 0000.
LLI R7, 44
dense_44_expected:
LLI R5, 0
dense_44_probe:
JE R6, R5, dense_44_ok
dense_44_error:
HALT ERROR
dense_44_ok:

; Burst 12: Writes to ZERO must not forward a value to subsequent consumers.
; Checkpoint: R2=0000, R3=0000, R4=0000, R6=0000.
; Check 45: R4 must equal 0000.
LLI R7, 45
dense_45_expected:
LLI R5, 0
dense_burst_12_start:
ADD ZERO, R2, R3       ; ZERO=0000
ADD R4, ZERO, R6       ; R4=0000
NOT ZERO, R4           ; ZERO=0000
SUB R2, R4, ZERO       ; R2=0000
MUL ZERO, R2, R3       ; ZERO=0000
XOR R3, ZERO, R2       ; R3=0000
ADDI ZERO, 127         ; ZERO=0000
OR R6, R3, ZERO        ; R6=0000
LUI ZERO, 0xFF         ; ZERO=0000
ADD R4, R6, ZERO       ; R4=0000
LLI ZERO, -1           ; ZERO=0000
SUB R2, ZERO, R4       ; R2=0000
AND R3, R2, R6         ; R3=0000
ADD R4, R3, R2         ; R4=0000
XOR R4, R4, R2         ; R4=0000
dense_45_probe:
JE R4, R5, dense_45_ok
dense_45_error:
HALT ERROR
dense_45_ok:

; Check 46: R2 must equal 0000.
LLI R7, 46
dense_46_expected:
LLI R5, 0
dense_46_probe:
JE R2, R5, dense_46_ok
dense_46_error:
HALT ERROR
dense_46_ok:

; Check 47: R3 must equal 0000.
LLI R7, 47
dense_47_expected:
LLI R5, 0
dense_47_probe:
JE R3, R5, dense_47_ok
dense_47_error:
HALT ERROR
dense_47_ok:

; Check 48: R6 must equal 0000.
LLI R7, 48
dense_48_expected:
LLI R5, 0
dense_48_probe:
JE R6, R5, dense_48_ok
dense_48_error:
HALT ERROR
dense_48_ok:

; Burst 13: Compare booleans mixed with negative and unsigned-large operands.
; Checkpoint: R2=0000, R3=0000, R4=FFFF, R6=FFFF.
; Check 49: R4 must equal FFFF.
LLI R7, 49
dense_49_expected:
LLI R5, -1
dense_burst_13_start:
LLI R2, -1             ; R2=FFFF
LUI R3, 0x80           ; R3=8000
SE R4, R2, R3          ; R4=0000
SNE R6, R2, R3         ; R6=0001
ADD R4, R4, R6         ; R4=0001
SGE R6, R2, R3         ; R6=0001
SUB R3, R3, R4         ; R3=7FFF
SL R2, R3, R2          ; R2=0000
SAE R6, R3, R6         ; R6=0001
ADD R4, R2, R6         ; R4=0001
SB R3, R6, R4          ; R3=0000
MUL R2, R4, R3         ; R2=0000
NOT R6, R2             ; R6=FFFF
SUB R4, R6, R3         ; R4=FFFF
XOR R4, R4, R2         ; R4=FFFF
dense_49_probe:
JE R4, R5, dense_49_ok
dense_49_error:
HALT ERROR
dense_49_ok:

; Check 50: R2 must equal 0000.
LLI R7, 50
dense_50_expected:
LLI R5, 0
dense_50_probe:
JE R2, R5, dense_50_ok
dense_50_error:
HALT ERROR
dense_50_ok:

; Check 51: R3 must equal 0000.
LLI R7, 51
dense_51_expected:
LLI R5, 0
dense_51_probe:
JE R3, R5, dense_51_ok
dense_51_error:
HALT ERROR
dense_51_ok:

; Check 52: R6 must equal FFFF.
LLI R7, 52
dense_52_expected:
LLI R5, -1
dense_52_probe:
JE R6, R5, dense_52_ok
dense_52_error:
HALT ERROR
dense_52_ok:

; Burst 14: Longer dependency chain without loads or checks.
; Checkpoint: R2=FFFF, R3=FFFE, R4=0000, R6=FFFF.
; Check 53: R4 must equal 0000.
LLI R7, 53
dense_53_expected:
LLI R5, 0
dense_burst_14_start:
ADD R4, R2, R3         ; R4=0000
XOR R2, R4, R6         ; R2=FFFF
SUB R3, R6, R2         ; R3=0000
OR R6, R3, R4          ; R6=0000
AND R4, R6, R2         ; R4=0000
NOT R2, R4             ; R2=FFFF
ADD R3, R2, R3         ; R3=FFFF
MUL R6, R3, R4         ; R6=0000
LSH R4, R6, 5          ; R4=0000
RSH R2, R4, 3          ; R2=0000
XOR R3, R2, R6         ; R3=0000
ADD R6, R3, R4         ; R6=0000
SUB R4, R6, R2         ; R4=0000
NOT R3, R4             ; R3=FFFF
MUL R2, R3, R6         ; R2=0000
ADD R4, R2, R3         ; R4=FFFF
XOR R6, R4, R2         ; R6=FFFF
ADD R3, R6, R4         ; R3=FFFE
SUB R2, R3, R6         ; R2=FFFF
OR R4, R2, R3          ; R4=FFFF
XOR R4, R4, R2         ; R4=0000
dense_53_probe:
JE R4, R5, dense_53_ok
dense_53_error:
HALT ERROR
dense_53_ok:

; Check 54: R2 must equal FFFF.
LLI R7, 54
dense_54_expected:
LLI R5, -1
dense_54_probe:
JE R2, R5, dense_54_ok
dense_54_error:
HALT ERROR
dense_54_ok:

; Check 55: R3 must equal FFFE.
LLI R7, 55
dense_55_expected:
LLI R5, -2
dense_55_probe:
JE R3, R5, dense_55_ok
dense_55_error:
HALT ERROR
dense_55_ok:

; Check 56: R6 must equal FFFF.
LLI R7, 56
dense_56_expected:
LLI R5, -1
dense_56_probe:
JE R6, R5, dense_56_ok
dense_56_error:
HALT ERROR
dense_56_ok:

; Burst 15: Alternating full-width products and carry/borrow dependencies.
; Checkpoint: R2=60A2, R3=5D4B, R4=63F5, R6=54BA.
; Check 57: R4 must equal 63F5.
LLI R7, 57
dense_57_expected:
LUI R5, 0x64
ADDI R5, -11
dense_burst_15_start:
LLI R2, -2             ; R2=FFFE
LLI R3, -3             ; R3=FFFD
MUL R4, R2, R3         ; R4=FB06
ADD R6, R4, R4         ; R6=F60C
SUB R2, R6, R3         ; R2=F60F
MUL R3, R2, R4         ; R3=005A
NOT R6, R3             ; R6=FFA5
ADD R4, R6, R3         ; R4=FFFF
ADDI R4, 1             ; R4=0000
SUB R2, R4, R2         ; R2=09F1
MUL R6, R2, R3         ; R6=54BA
XOR R3, R6, R2         ; R3=5D4B
ADD R4, R3, R6         ; R4=B205
ADDI R4, -128          ; R4=B185
MUL R2, R4, R6         ; R2=60A2
SUB R4, R2, R3         ; R4=0357
XOR R4, R4, R2         ; R4=63F5
dense_57_probe:
JE R4, R5, dense_57_ok
dense_57_error:
HALT ERROR
dense_57_ok:

; Check 58: R2 must equal 60A2.
LLI R7, 58
dense_58_expected:
LUI R5, 0x61
ADDI R5, -94
dense_58_probe:
JE R2, R5, dense_58_ok
dense_58_error:
HALT ERROR
dense_58_ok:

; Check 59: R3 must equal 5D4B.
LLI R7, 59
dense_59_expected:
LUI R5, 0x5D
ADDI R5, 75
dense_59_probe:
JE R3, R5, dense_59_ok
dense_59_error:
HALT ERROR
dense_59_ok:

; Check 60: R6 must equal 54BA.
LLI R7, 60
dense_60_expected:
LUI R5, 0x55
ADDI R5, -70
dense_60_probe:
JE R6, R5, dense_60_ok
dense_60_error:
HALT ERROR
dense_60_ok:

; Burst 16: Final mixed ALU burst with changing destinations and immediate reuse.
; Checkpoint: R2=66D9, R3=3232, R4=2253, R6=3271.
; Check 61: R4 must equal 2253.
LLI R7, 61
dense_61_expected:
LUI R5, 0x22
ADDI R5, 83
dense_burst_16_start:
XOR R4, R2, R3         ; R4=3DE9
ADDI R4, 127           ; R4=3E68
NOT R2, R4             ; R2=C197
RSH R3, R2, 1          ; R3=60CB
ADD R6, R3, R4         ; R6=9F33
LSH R4, R6, 4          ; R4=F330
SUB R2, R4, R3         ; R2=9265
AND R3, R2, R6         ; R3=9221
OR R6, R3, R4          ; R6=F331
MUL R4, R6, R2         ; R4=1355
NOT R3, R4             ; R3=ECAA
XOR R2, R3, R6         ; R2=1F9B
RSH R6, R2, 7          ; R6=003F
ADD R4, R6, R3         ; R4=ECE9
ADDI R2, -128          ; R2=1F1B
SUB R3, R2, R4         ; R3=3232
ADD R6, R3, R6         ; R6=3271
MUL R2, R6, R4         ; R2=66D9
OR R4, R2, R3          ; R4=76FB
XOR R4, R4, R6         ; R4=448A
XOR R4, R4, R2         ; R4=2253
dense_61_probe:
JE R4, R5, dense_61_ok
dense_61_error:
HALT ERROR
dense_61_ok:

; Check 62: R2 must equal 66D9.
LLI R7, 62
dense_62_expected:
LUI R5, 0x67
ADDI R5, -39
dense_62_probe:
JE R2, R5, dense_62_ok
dense_62_error:
HALT ERROR
dense_62_ok:

; Check 63: R3 must equal 3232.
LLI R7, 63
dense_63_expected:
LUI R5, 0x32
ADDI R5, 50
dense_63_probe:
JE R3, R5, dense_63_ok
dense_63_error:
HALT ERROR
dense_63_ok:

; Check 64: R6 must equal 3271.
LLI R7, 64
dense_64_expected:
LUI R5, 0x32
ADDI R5, 113
dense_64_probe:
JE R6, R5, dense_64_ok
dense_64_error:
HALT ERROR
dense_64_ok:

LLI R7, 0
dense_pass:
HALT PASS
