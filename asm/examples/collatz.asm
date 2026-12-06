; Store the sequence from 7 to 1 in RAM, starting at 0x0800.
; At HALT, R2 holds the number of steps (16).
.equ START, 7
.equ SEQUENCE, 0x0800

    CLR R2          ; Step count
    LI R3, START    ; Current value n
    LI R4, SEQUENCE ; Next RAM address
    LI R5, 1

record:
    ST R3, [R4]
    JE R3, R5, done
    INC R4
    INC R2

    AND R6, R3, R5
    JE R6, ZERO, even

    ; Odd: n = 3n + 1.
    ADD R6, R3, R3
    ADD R3, R6, R3
    INC R3
    JMP record

even:
    ; Even: n = n / 2.
    RSH R3, R3, 1
    JMP record

done:
    HALT SHUT
