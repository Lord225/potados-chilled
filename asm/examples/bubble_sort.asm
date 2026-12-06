; Sort 16 ASCII characters in place, one per RAM word at 0800..080F.
; The input counts down from '@' (0x40) to '1' (0x31).
; After sorting, 0800 holds '1' and 080F holds '@'.
.equ RAM_BASE, 0x0800
.equ FIRST_CHAR, '1'
.equ LAST_CHAR, '@'

    LUI R6, %hi(RAM_BASE)
    MOV R2, R6
    LLI R4, LAST_CHAR
    LLI R3, FIRST_CHAR

fill:
    ST R4, [R2]
    JE R4, R3, bubble_sort
    DEC R4
    INC R2
    JMP fill

; R3 marks the last unsorted word. Each pass moves the largest code there.
bubble_sort:
    MOV R3, R2
    JE R3, R6, done

outer:
    MOV R2, R6
    CLR R7 ; Swapped any pair during this pass?

inner:
    LD R4, [R2]
    LD R5, [R2 + 1]
    JAE R5, R4, next_pair
    ST R5, [R2]
    ST R4, [R2 + 1]
    LLI R7, 1

next_pair:
    INC R2
    JNE R2, R3, inner
    JE R7, ZERO, done
    DEC R3
    JNE R3, R6, outer

done:
    HALT BREAK
