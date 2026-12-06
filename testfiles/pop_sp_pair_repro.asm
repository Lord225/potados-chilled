; Reproduce the final two pops of push_pop_self_test, starting with SP=0901.
LUI R3, 0x09
LUI R2, 0x08
LI R4, 0xCAFE
ST R2, [R3 - 1]   ; CPU 08FF (physical 0FF) holds 0800
ST R4, [R3 + 0]   ; CPU 0900 (physical 100) holds CAFE
LLI R5, 0
LI SP, 0x0901

POP R5            ; Read 0900 -> R5=CAFE, SP=0900
POP SP            ; Read 08FF -> SP=0800
LI R6, 0xCAFE
JE R5, R6, check_sp
HALT ERROR        ; First pop returned the wrong word
check_sp:
LUI R6, 0x08
JE SP, R6, pass
HALT ERROR        ; Inspect SP. The observed failure leaves 08FF.
pass:
HALT PASS
