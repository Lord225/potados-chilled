; Run the Collatz sequence from 57048 to 1.
; R2 counts the steps (197 at HALT). R3 holds the current term.
; R5 holds 1 for the termination and parity checks. R6 is scratch.
.equ START, 57048

    CLR R2
    LI R3, START
    LI R5, 1

next_term:
    JE R3, R5, done
    INC R2

    AND R6, R3, R5 ; The low bit is zero for even values.
    JE R6, ZERO, even

    ; Odd: n = 3n + 1.
    ADD R6, R3, R3
    ADD R3, R6, R3
    INC R3
    JMP next_term

even:
    ; Even: n = n / 2.
    RSH R3, R3, 1
    JMP next_term

done:
    HALT SHUT
