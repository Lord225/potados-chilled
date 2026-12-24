; Check four consecutive pushes, then wait before inspecting SP and RAM.
; On failure R7 identifies the check, R4 is actual, and R6 is expected.
LUI SP, 0x08
LUI R2, 0x08
LLI R3, 42
LLI R7, 1
PUSH R3
PUSH R3
PUSH R3
PUSH R3
NOP
NOP
NOP
OR R4, SP, ZERO
LI R6, 0x0804
JE R4, R6, check_memory
HALT ERROR

check_memory:
LLI R7, 2
LLI R6, 42
LD R4, [R2]
JNE R4, R6, error
LD R4, [R2 + 1]
JNE R4, R6, error
LD R4, [R2 + 2]
JNE R4, R6, error
LD R4, [R2 + 3]
JNE R4, R6, error
LLI R7, 0
HALT PASS

error:
HALT ERROR
