LUI R3, 0x09
LUI R2, 0x08
LI R4, 0xCAFE
ST R2, [R3 - 1]          ; Physical 0FF = 0800
ST R4, [R3 + 0]          ; Physical 100 = CAFE

LD R6, [R3 - 1]
JE R6, R2, read_target
HALT ERROR                ; Inspect R6 for the word at 08FF
read_target:
LD R7, [R3 + 0]
JE R7, R4, try_pop
HALT ERROR                ; Inspect R7 for the word at 0900

try_pop:
LLI R5, 0
LI SP, 0x0901
POP R5
JE R5, R4, check_sp
HALT ERROR                ; Compare POP result R5 with direct load R7
check_sp:
JE SP, R3, pass
HALT ERROR                ; An ordinary POP should leave SP at 0900
pass:
HALT PASS
