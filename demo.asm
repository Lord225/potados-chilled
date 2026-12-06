; Fill six RAM words, then show each step of bubble sort on the LED output.
; The demo starts over after a pause.
.equ STACK_BASE, 0x0800
.equ ARRAY_BASE, 0x09FA
.equ LED_BASE, 0x8000
.equ DELAY_TICKS, 0xFFFF
.equ DELAY_REPEATS, 0x20

start:
    LI SP, STACK_BASE
    LI R2, ARRAY_BASE
    LI R4, LED_BASE

    LI R3, 255
    ST R3, [R2]
    LI R3, 128
    ST R3, [R2 + 1]
    LLI R3, 32
    ST R3, [R2 + 2]
    LLI R3, 10
    ST R3, [R2 + 3]
    LLI R3, 1
    ST R3, [R2 + 4]
    LLI R3, 0
    ST R3, [R2 + 5]

    CALL show_array
    CALL super_delay
    CALL bubble_sort
    CALL super_delay
    CALL super_delay
    CALL super_delay
    CALL super_delay
    JMP start

    HALT

; Copy the six words at R2 to the LED registers.
show_array:
    PUSH R4
    LI R4, LED_BASE

    LD R3, [R2]
    ST R3, [R4]
    LD R3, [R2 + 1]
    ST R3, [R4 + 1]
    LD R3, [R2 + 2]
    ST R3, [R4 + 2]
    LD R3, [R2 + 3]
    ST R3, [R4 + 3]
    LD R3, [R2 + 4]
    ST R3, [R4 + 4]
    LD R3, [R2 + 5]
    ST R3, [R4 + 5]
    POP R4
    RET

bubble_sort:
    PUSH R4
    PUSH R5
    PUSH R6
    PUSH R7

    LI R4, 5             ; Five adjacent pairs in a six-word array.

outer_pass:
    MOV R5, R2           ; Start each pass at the array base.
    MOV R6, R4           ; Compare one fewer pair after each pass.

inner_pass:
    LD R3, [R5]           ; Left value.
    LD R7, [R5 + 1]       ; Right value.

    JAE R7, R3, no_swap   ; The pair is already in order.

    ST R7, [R5]
    ST R3, [R5 + 1]

no_swap:
    CALL show_array
    CALL super_delay

    INC R5
    DEC R6
    JNE R6, ZERO, inner_pass

    DEC R4
    JNE R4, ZERO, outer_pass

    POP R7
    POP R6
    POP R5
    POP R4
    RET
delay:
    PUSH R4
    LI R4, DELAY_TICKS

delay_loop:
    DEC R4
    JNE R4, ZERO, delay_loop
    POP R4
    RET

super_delay:
    PUSH R4
    PUSH R7

    LLI R4, DELAY_REPEATS

super_delay_loop:
    CALL delay
    DEC R4
    JNE R4, ZERO, super_delay_loop

    POP R7
    POP R4
    RET

prank:
    LUI SP, 21
    LLI SP, 37
    RET
