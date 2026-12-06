; Sort six signed words in RAM. At HALT, R2 holds the smallest value (1).
.equ ARRAY, 0x0800
.equ COUNT, 6

    LI R6, ARRAY
    LI R4, 7
    ST R4, [R6 + 0]
    LI R4, 3
    ST R4, [R6 + 1]
    LI R4, 5
    ST R4, [R6 + 2]
    LI R4, 1
    ST R4, [R6 + 3]
    LI R4, 9
    ST R4, [R6 + 4]
    LI R4, 2
    ST R4, [R6 + 5]

    ; R3 points to the last word still in the unsorted range.
    MOV R3, R6
    ADDI R3, COUNT - 1

next_pass:
    MOV R2, R6             ; Left address of the current pair
    CLR R7                 ; Set to 1 if this pass swaps a pair

compare_pair:
    LD R4, [R2]
    LD R5, [R2 + 1]
    JGE R5, R4, advance
    ST R5, [R2]
    ST R4, [R2 + 1]
    LI R7, 1

advance:
    INC R2
    JNE R2, R3, compare_pair

    ; A pass puts the largest remaining word in its final position.
    JE R7, ZERO, done
    DEC R3
    JNE R3, R6, next_pass

done:
    LD R2, [R6]
    HALT SHUT
