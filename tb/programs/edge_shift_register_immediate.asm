; Native shifts consume source B as data, including forwarded load results.
LI R2, 0x8001
LLI R3, 2
RASH R2, R2, 1      ; arithmetic right by 1 => C000
ST R2, [ZERO + 16]
LI R3, -2
LLI R4, 3
LSH R4, R4, 1      ; left by 1 => 0006
ST R4, [ZERO + 17]
RSH R4, R4, 0      ; amount 0 => 0006
ST R4, [ZERO + 18]
LD R5, [ZERO + 17]
LSH R5, R5, 1      ; load-to-value dependency => 000C
ST R5, [ZERO + 19]
LLI R6, 2
ST R6, [ZERO + 20]
LD R6, [ZERO + 20]
RSH R5, R5, 1      ; right by 1 => 0006
ST R5, [ZERO + 21]
RSH R5, R5, 15
RSH R5, R5, 1      ; every bit shifted out => 0000
ST R5, [ZERO + 22]
LI R5, 0x8000
LLI R6, 31
RASH R5, R5, 15    ; sign fill => FFFF
ST R5, [ZERO + 23]
NOT R6, R4          ; unary source B => FFF9
ST R6, [ZERO + 24]
HALT
