; Second RAM block, floor 0, cell 1 (physical offset 0x101).
; R2 holds the address. R3 holds the existing RAM value at halt.
LI R2, 0x0020
LI R3, 0xFFFF
ST R3, [R2+0x00]
HALT SHUT
