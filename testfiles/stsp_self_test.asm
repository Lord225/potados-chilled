; STSP and LDSP hardware self-test. A unique HALT ERROR identifies each failed check.
; STSP uses ordinary LD for readback. LDSP uses words seeded by ordinary ST.
; At ERROR: R7 = case (1..16), R2 = target CPU address, R4/R5 = actual/expected data,
; SP/R6 = actual/expected stack pointer. At PASS: R7 = 0.

; Decimal halt PCs. Each pair is data error / SP error.
; Offset     STSP       LDSP
;   +0       16/19      189/192
;   +1       32/35      202/205
;   -1       48/51      215/218
; +127       64/67      228/231
; -128       80/83      241/244
;  +85       96/99      254/257
;  -86       112/115    267/270
;  +32       132/135    284/287

; STSP phase

; Case 1: SP 0900, offset +0, physical cell 100.
LI SP, 0x0900
LI R6, 0x0900
LLI R7, 1
LI R2, 0x0900
LI R5, 0x55AA
ST ZERO, [R2 + 0]
LI R3, 0x55AA
stsp_01:
STSP R3, 0
LD R4, [R2 + 0]
JE R4, R5, stsp_01_data_ok
stsp_01_data_error:
HALT ERROR
stsp_01_data_ok:
JE SP, R6, stsp_01_sp_ok
stsp_01_sp_error:
HALT ERROR
stsp_01_sp_ok:

; Case 2: SP 0900, offset +1, physical cell 101.
LLI R7, 2
LI R2, 0x0901
LI R5, 0x8001
ST ZERO, [R2 + 0]
LI R3, 0x8001
stsp_02:
STSP R3, 1
LD R4, [R2 + 0]
JE R4, R5, stsp_02_data_ok
stsp_02_data_error:
HALT ERROR
stsp_02_data_ok:
JE SP, R6, stsp_02_sp_ok
stsp_02_sp_error:
HALT ERROR
stsp_02_sp_ok:

; Case 3: SP 0900, offset -1, physical cell 0FF.
LLI R7, 3
LI R2, 0x08FF
LI R5, 0x7FFE
ST ZERO, [R2 + 0]
LI R3, 0x7FFE
stsp_03:
STSP R3, -1
LD R4, [R2 + 0]
JE R4, R5, stsp_03_data_ok
stsp_03_data_error:
HALT ERROR
stsp_03_data_ok:
JE SP, R6, stsp_03_sp_ok
stsp_03_sp_error:
HALT ERROR
stsp_03_sp_ok:

; Case 4: SP 0900, offset +127, physical cell 17F.
LLI R7, 4
LI R2, 0x097F
LI R5, 0x1234
ST ZERO, [R2 + 0]
LI R3, 0x1234
stsp_04:
STSP R3, 127
LD R4, [R2 + 0]
JE R4, R5, stsp_04_data_ok
stsp_04_data_error:
HALT ERROR
stsp_04_data_ok:
JE SP, R6, stsp_04_sp_ok
stsp_04_sp_error:
HALT ERROR
stsp_04_sp_ok:

; Case 5: SP 0900, offset -128, physical cell 080.
LLI R7, 5
LI R2, 0x0880
LI R5, 0xFEDC
ST ZERO, [R2 + 0]
LI R3, 0xFEDC
stsp_05:
STSP R3, -128
LD R4, [R2 + 0]
JE R4, R5, stsp_05_data_ok
stsp_05_data_error:
HALT ERROR
stsp_05_data_ok:
JE SP, R6, stsp_05_sp_ok
stsp_05_sp_error:
HALT ERROR
stsp_05_sp_ok:

; Case 6: SP 0900, offset +85, physical cell 155.
LLI R7, 6
LI R2, 0x0955
LI R5, 0xA55A
ST ZERO, [R2 + 0]
LI R3, 0xA55A
stsp_06:
STSP R3, 85
LD R4, [R2 + 0]
JE R4, R5, stsp_06_data_ok
stsp_06_data_error:
HALT ERROR
stsp_06_data_ok:
JE SP, R6, stsp_06_sp_ok
stsp_06_sp_error:
HALT ERROR
stsp_06_sp_ok:

; Case 7: SP 0900, offset -86, physical cell 0AA.
LLI R7, 7
LI R2, 0x08AA
LI R5, 0x0F0F
ST ZERO, [R2 + 0]
LI R3, 0x0F0F
stsp_07:
STSP R3, -86
LD R4, [R2 + 0]
JE R4, R5, stsp_07_data_ok
stsp_07_data_error:
HALT ERROR
stsp_07_data_ok:
JE SP, R6, stsp_07_sp_ok
stsp_07_sp_error:
HALT ERROR
stsp_07_sp_ok:

; Case 8: SP 08F0, offset +32, physical cell 110.
LI SP, 0x08F0
LI R6, 0x08F0
LLI R7, 8
LI R2, 0x0910
LI R5, 0xC003
ST ZERO, [R2 + 0]
LI R3, 0xC003
stsp_08:
STSP R3, 32
LD R4, [R2 + 0]
JE R4, R5, stsp_08_data_ok
stsp_08_data_error:
HALT ERROR
stsp_08_data_ok:
JE SP, R6, stsp_08_sp_ok
stsp_08_sp_error:
HALT ERROR
stsp_08_sp_ok:

; LDSP phase

LI R2, 0x0900
LI R3, 0x55AA
ST R3, [R2 + 0]
LI R2, 0x0901
LI R3, 0x8001
ST R3, [R2 + 0]
LI R2, 0x08FF
LI R3, 0x7FFE
ST R3, [R2 + 0]
LI R2, 0x097F
LI R3, 0x1234
ST R3, [R2 + 0]
LI R2, 0x0880
LI R3, 0xFEDC
ST R3, [R2 + 0]
LI R2, 0x0955
LI R3, 0xA55A
ST R3, [R2 + 0]
LI R2, 0x08AA
LI R3, 0x0F0F
ST R3, [R2 + 0]
LI R2, 0x0910
LI R3, 0xC003
ST R3, [R2 + 0]

; Case 9: SP 0900, offset +0, physical cell 100.
LI SP, 0x0900
LI R6, 0x0900
LLI R7, 9
LI R2, 0x0900
LI R5, 0x55AA
LLI R4, 0
ldsp_09:
LDSP R4, 0
JE R4, R5, ldsp_09_data_ok
ldsp_09_data_error:
HALT ERROR
ldsp_09_data_ok:
JE SP, R6, ldsp_09_sp_ok
ldsp_09_sp_error:
HALT ERROR
ldsp_09_sp_ok:

; Case 10: SP 0900, offset +1, physical cell 101.
LLI R7, 10
LI R2, 0x0901
LI R5, 0x8001
LLI R4, 0
ldsp_10:
LDSP R4, 1
JE R4, R5, ldsp_10_data_ok
ldsp_10_data_error:
HALT ERROR
ldsp_10_data_ok:
JE SP, R6, ldsp_10_sp_ok
ldsp_10_sp_error:
HALT ERROR
ldsp_10_sp_ok:

; Case 11: SP 0900, offset -1, physical cell 0FF.
LLI R7, 11
LI R2, 0x08FF
LI R5, 0x7FFE
LLI R4, 0
ldsp_11:
LDSP R4, -1
JE R4, R5, ldsp_11_data_ok
ldsp_11_data_error:
HALT ERROR
ldsp_11_data_ok:
JE SP, R6, ldsp_11_sp_ok
ldsp_11_sp_error:
HALT ERROR
ldsp_11_sp_ok:

; Case 12: SP 0900, offset +127, physical cell 17F.
LLI R7, 12
LI R2, 0x097F
LI R5, 0x1234
LLI R4, 0
ldsp_12:
LDSP R4, 127
JE R4, R5, ldsp_12_data_ok
ldsp_12_data_error:
HALT ERROR
ldsp_12_data_ok:
JE SP, R6, ldsp_12_sp_ok
ldsp_12_sp_error:
HALT ERROR
ldsp_12_sp_ok:

; Case 13: SP 0900, offset -128, physical cell 080.
LLI R7, 13
LI R2, 0x0880
LI R5, 0xFEDC
LLI R4, 0
ldsp_13:
LDSP R4, -128
JE R4, R5, ldsp_13_data_ok
ldsp_13_data_error:
HALT ERROR
ldsp_13_data_ok:
JE SP, R6, ldsp_13_sp_ok
ldsp_13_sp_error:
HALT ERROR
ldsp_13_sp_ok:

; Case 14: SP 0900, offset +85, physical cell 155.
LLI R7, 14
LI R2, 0x0955
LI R5, 0xA55A
LLI R4, 0
ldsp_14:
LDSP R4, 85
JE R4, R5, ldsp_14_data_ok
ldsp_14_data_error:
HALT ERROR
ldsp_14_data_ok:
JE SP, R6, ldsp_14_sp_ok
ldsp_14_sp_error:
HALT ERROR
ldsp_14_sp_ok:

; Case 15: SP 0900, offset -86, physical cell 0AA.
LLI R7, 15
LI R2, 0x08AA
LI R5, 0x0F0F
LLI R4, 0
ldsp_15:
LDSP R4, -86
JE R4, R5, ldsp_15_data_ok
ldsp_15_data_error:
HALT ERROR
ldsp_15_data_ok:
JE SP, R6, ldsp_15_sp_ok
ldsp_15_sp_error:
HALT ERROR
ldsp_15_sp_ok:

; Case 16: SP 08F0, offset +32, physical cell 110.
LI SP, 0x08F0
LI R6, 0x08F0
LLI R7, 16
LI R2, 0x0910
LI R5, 0xC003
LLI R4, 0
ldsp_16:
LDSP R4, 32
JE R4, R5, ldsp_16_data_ok
ldsp_16_data_error:
HALT ERROR
ldsp_16_data_ok:
JE SP, R6, ldsp_16_sp_ok
ldsp_16_sp_error:
HALT ERROR
ldsp_16_sp_ok:

LLI R7, 0
pass:
HALT PASS
