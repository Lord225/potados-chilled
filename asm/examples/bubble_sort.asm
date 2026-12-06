; Sort 16 ASCII characters in place, one per RAM word at 0800..080F.
; The input counts down from '@' (0x40) to '1' (0x31).
; After sorting, 0800 holds '1' and 080F holds '@'.
.equ FIRST_CHAR, '1'
.equ LAST_CHAR, '@'

LUI R6, 0x08
ADD R2, R6, ZERO
LLI R4, LAST_CHAR
LLI R3, FIRST_CHAR
fill:
ST R4, [R2 + 0]
JE R4, R3, bubble_sort
ADDI R4, -1
ADDI R2, 1
JMP fill

; R3 marks the last unsorted word. Each pass moves the largest code there.
bubble_sort:
ADD R3, R2, ZERO
JE R3, R6, done
outer:
ADD R2, R6, ZERO
LLI R7, 0
inner:
LD R4, [R2 + 0]
LD R5, [R2 + 1]
JAE R5, R4, next_pair
ST R5, [R2 + 0]
ST R4, [R2 + 1]
LLI R7, 1
next_pair:
ADDI R2, 1
JNE R2, R3, inner
JE R7, ZERO, done
ADDI R3, -1
JNE R3, R6, outer

done:
HALT BREAK
