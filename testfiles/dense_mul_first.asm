; Stop immediately after the first MUL from dense burst 15.
; Identical instruction words at PCs 513-518; HALT BREAK at PC 519.
; Expected: R2=FFFE, R3=FFFD, R4=FB06. R5 retains the burst's final expected value.
; If R4=FA08, the result equals FE*FC: SRC B bit 0's FE partial product is missing.
.org 0
JMP start
.org 513
start:
LLI R7, 57
LUI R5, 0x64
ADDI R5, -11
LLI R2, -2
LLI R3, -3
MUL R4, R2, R3         ; PC 518: FE * FD = FB06
HALT BREAK             ; PC 519: inspect R2, R3, R4
