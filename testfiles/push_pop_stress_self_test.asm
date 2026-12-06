; MC CPU, 512 RAM words at 0800..09FF. This test overwrites all of them.
; Every failed comparison has a local HALT. R7 counts down rounds in the
; first phase. During the full-stack sweeps R7 holds the data pattern mask.
LUI SP, 0x08
LUI R2, 0x08
LI R3, 0x08FF
LI R4, 0xCAFE
LLI R7, 16

; Build a pointer chain: [08FE] -> 0801, then [0800] -> 08FF.
LI R6, 0x0801
ST R6, [R3 - 1]
switch_stack:
PUSH R3
POP SP              ; SP = 08FF
PUSH SP             ; [08FF] = 08FF
PUSH R4             ; [0900] = this round's payload
POP R5              ; recover the payload
POP R6              ; recover the saved SP value
POP SP              ; SP = [08FE] = 0801
POP SP              ; SP = [0800] = 08FF
JE SP, R3, check_payload
HALT ERROR          ; SP should be 08FF after consecutive POP SP
check_payload:
JE R5, R4, check_saved_sp
HALT ERROR          ; R5 should equal this round's payload in R4
check_saved_sp:
JE R6, R3, switch_back
HALT ERROR          ; R6 should contain the old SP, 08FF
switch_back:
PUSH R2
POP SP              ; SP = 0800
PUSH R5             ; first ordinary PUSH after POP SP
POP R6
JE SP, R2, check_returned_payload
HALT ERROR          ; SP should be back at 0800
check_returned_payload:
JE R6, R4, next_round
HALT ERROR          ; R6 should equal this round's payload in R4
next_round:
ADDI R4, 1
ADDI R7, -1
JNE R7, ZERO, switch_stack

; Fill all 512 cells before popping any. Each word equals its CPU address
; XOR R7. The second sweep inverts every data bit at every address.
LUI R3, 0x0A        ; one past RAM, used only as a comparison value
LI R7, 0x55AA
sweep:
OR R2, SP, SP       ; software address counter starts at the checked base
fill:
XOR R4, R2, R7
PUSH R4
ADDI R2, 1
JNE R2, R3, fill
JE SP, R3, drain
HALT ERROR          ; full stack should have SP = 0A00
drain:
ADDI R2, -1
XOR R4, R2, R7
POP R5
JE R5, R4, check_pop_address
HALT ERROR          ; R2 = address, R4 = expected word, R5 = popped word
check_pop_address:
JE SP, R2, next_word
HALT ERROR          ; R2 = expected SP after this pop
next_word:
LUI R6, 0x08
JNE R2, R6, drain
LI R6, 0xAA55
JE R7, R6, pass
OR R7, R6, R6
JMP sweep
pass:
LLI R7, 0
HALT PASS
