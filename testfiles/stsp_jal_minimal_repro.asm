; Run JAL at PC 158 first by itself, then immediately after STSP at PC 157.
; R2 = 0 on the control call and 1 on the call preceded by STSP.
LI SP, 0x080B
LI R5, 0x0803
LLI R2, 0
JMP call

.org 7
target:
LI R6, 160
JNE R7, R6, bad_link
JNE R2, ZERO, passed
LLI R2, 1
JMP probe

.org 16
wrong_operand: HALT ERROR    ; JAL used word 160 as its target operand.
bad_link: HALT BREAK         ; JAL reached word 7 with the wrong return address.
passed: HALT PASS

.org 157
probe: STSP R5, -2
call: JAL R7, target
.word 0x0800                 ; Bit reversal gives 16 if JAL uses this word.
HALT ASSERT                  ; Execution fell through the call.
