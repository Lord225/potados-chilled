; Dense ALU check 57: identical instructions at PCs 513-535.
; Working registers are initialized by this burst; no earlier test is needed.
; Expected: R2=60A2, R3=5D4B, R4=R5=63F5, R6=54BA, R7=57.
; Every instruction below lists its expected destination, in hexadecimal.
.org 0
JMP start
.org 513
start:
LLI R7, 57
LUI R5, 0x64
ADDI R5, -11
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
JE R4, R5, passed      
HALT ERROR             
passed:
HALT PASS
