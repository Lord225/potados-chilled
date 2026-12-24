; Check one PUSH with delays before checking SP and the stored value.
; On failure R7 identifies the check, R4 is the actual value, and R6 is expected.
LUI SP, 0x08
LUI R2, 0x08
LLI R3, 42
ST ZERO, [R2]
LLI R7, 1
PUSH R3
NOP
NOP
NOP
OR R4, SP, ZERO
LI R6, 0x0801
JE R4, R6, check_memory
HALT ERROR

check_memory:
LLI R7, 2
LD R4, [R2]
LLI R6, 42
JE R4, R6, pass
HALT ERROR

pass:
LLI R7, 0
HALT PASS
