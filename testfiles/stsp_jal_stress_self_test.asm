; MC ROM has 32 words per bank. Each round tests these JAL sites.
; R2    JAL PC    Predecessor              Target operand
;  1       62    No memory instruction    Last word of bank
;  2       88    STSP                     Inside bank
;  3      158    STSP                     Last word of bank (quicksort)
;  4      190    STSP, then NOP           Last word of bank
;  5      222    ST                       Last word of bank
;  6      254    LDSP                     Last word of bank
;  7      287    No memory instruction    First word of next bank
;  8      319    STSP                     First word of next bank
;
; At a failure or hang, read R2 (case), R3 (rounds remaining) and R7 (link).
; HALT ERROR at 16 means the call used the word after its target operand.
; HALT BREAK at 17 means the link was wrong. R6 contains the expected link.
; HALT ASSERT at a case means the call returned without reaching target.
; The test writes only RAM word 0x0809 and varies the payload in R5.
; Each return word is 0x0800. It clears R4 when executed and decodes as
; target 16 if JAL accidentally reads it as the target operand.

JMP start

.org 7
target:
JNE R7, R6, bad_link
MOV R6, R2                 ; Record that the call reached its target.
JMPR R7

.org 16
wrong_operand: HALT ERROR
bad_link: HALT BREAK

start:
LI SP, 0x080B
LI R5, 0x0803
LLI R3, 32
round:
ST ZERO, [SP - 2]
JMP case_1                  ; Change to another case label to skip earlier cases.

.org 59
case_1:
LLI R2, 1
LI R6, return_1
JAL R7, target
return_1:
.word 0x0800
JE R6, R2, case_2
HALT ASSERT

.org 84
case_2:
LLI R2, 2
LI R6, return_2
STSP R5, -2
JAL R7, target
return_2:
.word 0x0800
JE R6, R2, case_3
HALT ASSERT

.org 154
case_3:
LLI R2, 3
LI R6, return_3
STSP R5, -2
JAL R7, target
return_3:
.word 0x0800
JE R6, R2, case_4
HALT ASSERT

.org 185
case_4:
LLI R2, 4
LI R6, return_4
STSP R5, -2
NOP
JAL R7, target
return_4:
.word 0x0800
JE R6, R2, case_5
HALT ASSERT

.org 218
case_5:
LLI R2, 5
LI R6, return_5
ST R5, [SP - 2]
JAL R7, target
return_5:
.word 0x0800
JE R6, R2, case_6
HALT ASSERT

.org 250
case_6:
LLI R2, 6
LI R6, return_6
LDSP R4, -2
JAL R7, target
return_6:
.word 0x0800
JE R6, R2, case_7
HALT ASSERT

.org 284
case_7:
LLI R2, 7
LI R6, return_7
JAL R7, target
return_7:
.word 0x0800
JE R6, R2, case_8
HALT ASSERT

.org 315
case_8:
LLI R2, 8
LI R6, return_8
STSP R5, -2
JAL R7, target
return_8:
.word 0x0800
JE R6, R2, next_round
HALT ASSERT

next_round:
ADDI R5, 1
ADDI R3, -1
JNE R3, ZERO, round
LLI R2, 0
HALT PASS
