LI SP, 0x080B
LI R5, 0x0803
JMP probe

.org 7
target: HALT PASS
.org 16
HALT ERROR                ; JAL used the word at PC 160

.org 157
probe: STSP R5, -2        ; [0809] <- 0803
JAL R7, target            ; PC 158: BE80, PC 159: E000 -> 7
.word 0x0800              ; PC 160: if taken as the target, decodes to 16
HALT ERROR                ; PC 161: fell through the call
