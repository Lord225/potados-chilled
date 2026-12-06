; Reproduce the final SP check at PC 143 of push_pop_self_test.
LUI SP, 0x08
LUI R2, 0x08
ST ZERO, [R2 + 0]     ; Clear the word POP SP will read, including on reruns.
LI R3, 0x08FF
LI R4, 0xCAFE

PUSH R3               ; [0800] <- 08FF, SP <- 0801
POP SP                ; SP <- [0800] = 08FF
PUSH R2               ; [08FF] <- 0800, SP <- 0900
PUSH R4               ; [0900] <- CAFE, SP <- 0901

LI R6, 0x0901
JE SP, R6, pass
HALT ERROR
pass:
HALT PASS
