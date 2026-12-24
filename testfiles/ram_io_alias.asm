; Expect .... on the ASCII display. RAM writes must not change it.
; AB.. suggests low 8-bit decoding. ABCD suggests low 6-bit decoding.
; Overwrites RAM words 0820, 0921, 0862 and 08A3.
LLI R2, 0x20
LLI R3, '.'
ST R3, [R2]
ST R3, [R2 + 1]
ST R3, [R2 + 2]
ST R3, [R2 + 3]

LI R2, 0x0820
LLI R3, 'A'
ST R3, [R2]
LI R2, 0x0921
LLI R3, 'B'
ST R3, [R2]
LI R2, 0x0862
LLI R3, 'C'
ST R3, [R2]
LI R2, 0x08A3
LLI R3, 'D'
ST R3, [R2]
HALT SHUT
