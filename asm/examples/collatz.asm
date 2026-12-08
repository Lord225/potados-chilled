; Plot each Collatz term as a 16-bit binary row, MSB first. Fill the
; screen top to bottom in four columns, 32 terms per column.
.equ START, 57048
.equ Y, 0x0D
.equ COMMAND, 0x0E
.equ X_MASK1, 0x11
.equ ASCII, 0x20

    CLR R2           ; Number of steps
    LI R3, START     ; Current term

next_term:
    LLI R4, 127
    AND R4, R2, R4
    JNE R4, ZERO, plot
    LLI R4, 2
    ST R4, [ZERO + COMMAND] ; Clear the draw buffer for the next page.

plot:
    MOV R5, R3
    CLR R4
    LLI R6, 16
reverse_bits:
    LSH R4, R4, 1
    LLI R7, 1
    AND R7, R5, R7
    OR R4, R4, R7
    RSH R5, R5, 1
    DEC R6
    JNE R6, ZERO, reverse_bits

    LLI R6, 31
    AND R6, R2, R6
    ST R6, [ZERO + Y]
    RSH R5, R2, 5
    LLI R6, 3
    AND R5, R5, R6
    ADDI R5, X_MASK1
    ST R4, [R5]
    LLI R6, 1
    ST R6, [ZERO + COMMAND] ; Draw.
    ST ZERO, [R5]
    LLI R4, 4
    ST R4, [ZERO + COMMAND] ; Flush.

    JE R3, R6, done
    INC R2
    AND R4, R3, R6
    JE R4, ZERO, even
    ADD R4, R3, R3
    ADD R3, R3, R4
    INC R3
    JMP next_term
even:
    RSH R3, R3, 1
    JMP next_term

done:
    LI R4, ASCII
    LLI R5, 'S'
    ST R5, [R4]
    LLI R5, 't'
    ST R5, [R4 + 1]
    LLI R5, 'e'
    ST R5, [R4 + 2]
    LLI R5, 'p'
    ST R5, [R4 + 3]
    LLI R5, 's'
    ST R5, [R4 + 4]
    LLI R5, ':'
    ST R5, [R4 + 5]
    LLI R5, ' '
    ST R5, [R4 + 6]
    LLI R5, '0'
    ST R5, [R4 + 7]
    LLI R5, 'x'
    ST R5, [R4 + 8]

    ADDI R4, 9
    MOV R5, R2
    LLI R6, 4
hex_digit:
    RSH R7, R5, 12
    ADDI R7, -10
    JL R7, ZERO, decimal_digit
    ADDI R7, 7       ; 'A' follows '9' by seven extra ASCII codes.
decimal_digit:
    ADDI R7, 58      ; Restore the 10 and add ASCII '0'.
    ST R7, [R4]
    INC R4
    LSH R5, R5, 4
    DEC R6
    JNE R6, ZERO, hex_digit
    HALT SHUT
