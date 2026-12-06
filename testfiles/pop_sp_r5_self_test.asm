; Both trials start with R5=0, SP=0901 and the same two RAM words.
LUI R3, 0x09
LUI R2, 0x08
LI R4, 0xCAFE
ST R2, [R3 - 1]          ; [08FF] = 0800
ST R4, [R3 + 0]          ; [0900] = CAFE

LLI R5, 0
LI SP, 0x0901
POP R5
JE R5, R4, pair_trial
HALT ERROR                ; Isolated POP R5 failed

pair_trial:
LLI R5, 0
LI SP, 0x0901
POP R5
POP SP
JE R5, R4, check_sp
HALT ERROR                ; R5 should still hold CAFE after the adjacent pops

check_sp:
JE SP, R2, load_reference
HALT ERROR                ; SP should hold 0800

load_reference:
LI R6, 0xCAFE
JE R6, R4, final_compare
HALT ERROR                ; R6 should hold CAFE after LI

final_compare:
JE R5, R6, pass
HALT ERROR                ; Original comparison failed after loading R6
pass:
HALT PASS
