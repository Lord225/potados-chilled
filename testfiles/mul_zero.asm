; MUL self-test check 4: FF * 00 = 0000.
; Same instructions at PCs 24-31; error halt remains at PC 31.
; Expected: R2=FFFF, R3=0000, R4=R5=0000, R7=4.
.org 0
LLI R2, 1             ; register values left by the preceding check
LLI R3, 0
LLI R4, 0
JMP setup
.org 24
setup:
LLI R7, 4
LLI R5, 0
LLI R2, -1
LLI R3, 0
MUL R4, R2, R3        ; PC 28: FF * 00 = 0000
JE R4, R5, passed     ; PC 29-30
HALT ERROR            ; PC 31
passed:
HALT PASS             ; PC 32
