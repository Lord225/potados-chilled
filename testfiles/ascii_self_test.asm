; Visual check of all 32 ASCII cells. Read from left to right.
; Expected display: 0123456789ABCDEFGHIJKLMNOPQRSTUV
; BREAK leaves the pattern visible for inspection.
.equ ASCII, 0x20
.equ END, 0x40

    LLI R2, ASCII
    LLI R3, '0'
    LLI R4, '9'
    LLI R5, END

write_digit:
    ST R3, [R2]
    INC R2
    JE R3, R4, letters
    INC R3
    JMP write_digit

letters:
    LLI R3, 'A'
write_letter:
    ST R3, [R2]
    INC R2
    INC R3
    JNE R2, R5, write_letter
    HALT BREAK
