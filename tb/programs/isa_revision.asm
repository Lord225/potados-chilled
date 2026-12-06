; Distinct operands catch swapped physical A/B fields and unary sources.
LI R2, 0xFF80
LI R3, 0x1234
SUB R4, R2, R3
ST R4, [ZERO + 0]
MUL R4, R2, R3
ST R4, [ZERO + 1]
SGE R4, R2, R3
ST R4, [ZERO + 2]
SL R4, R2, R3
ST R4, [ZERO + 3]
SE R4, R2, R3
ST R4, [ZERO + 4]
SNE R4, R2, R3
ST R4, [ZERO + 5]
SAE R4, R2, R3
ST R4, [ZERO + 6]
SB R4, R2, R3
ST R4, [ZERO + 7]
RSH R4, R3, 4
ST R4, [ZERO + 8]
LSH R4, R3, 4
ST R4, [ZERO + 9]
RASH R4, R2, 4
ST R4, [ZERO + 10]
LASH R4, R2, 1
ST R4, [ZERO + 11]
LLI R4, -91
ST R4, [ZERO + 12]
LUI R4, 0xA5
ST R4, [ZERO + 13]
ADDI R4, -128
ADDI R4, 127
ST R4, [ZERO + 14]
NOT R4, R3
ST R4, [ZERO + 15]

; Signed/unsigned comparisons select opposite paths for these operands.
JGE R2, R3, failed
JL R2, R3, signed_less
JMP failed
signed_less:
JE R2, R3, failed
JNE R2, R3, unequal
JMP failed
unequal:
JB R2, R3, failed
JAE R2, R3, above_equal
JMP failed
above_equal:
; Stack-relative signed byte displacement extremes.
LI SP, 160
STSP R3, -128
LDSP R5, -128
STSP R2, 127
LDSP R6, 127
; Link destinations occupy [11:9]; returns use the low source field.
CALL subroutine
LI R7, 0xCAFE
HALT PASS
subroutine:
ADDI R5, 1
RET
failed:
LI R7, 0xDEAD
HALT ERROR
