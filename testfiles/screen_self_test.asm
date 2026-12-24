; Visual check of all six masks and both coordinate ports.
; Look for bars 1, 2, 3 and 4 pixels wide from left to right.
; The top band is three rows high. The middle band is two rows high.
; A dot marks the bottom-left corner and another marks the right edge at Y=8.
.equ X, 0x0C
.equ Y, 0x0D
.equ COMMAND, 0x0E
.equ Y_MASK1, 0x0F
.equ Y_MASK2, 0x10
.equ X_MASK1, 0x11
.equ X_MASK2, 0x12
.equ X_MASK3, 0x13
.equ X_MASK4, 0x14

    LLI R2, 1              ; DRAW
    LLI R3, 2              ; CLEAR
    LLI R4, 4              ; FLUSH
    ST R3, [ZERO + COMMAND]

    ; Each X bank starts at its right edge. Each Y bank starts at the top.
    LLI R5, 15
    ST R5, [ZERO + X_MASK1]
    LLI R5, 7
    ST R5, [ZERO + X_MASK2]
    ST R5, [ZERO + Y_MASK1]
    LLI R5, 3
    ST R5, [ZERO + X_MASK3]
    ST R5, [ZERO + Y_MASK2]
    ST R2, [ZERO + X_MASK4]
    ST R2, [ZERO + COMMAND]

    ; Coordinate writes replace the masks with a single column and row.
    LLI R5, 63
    ST R5, [ZERO + X]
    LLI R5, 31
    ST R5, [ZERO + Y]
    ST R2, [ZERO + COMMAND]

    ST ZERO, [ZERO + X]
    LLI R5, 8
    ST R5, [ZERO + Y]
    ST R2, [ZERO + COMMAND]
    ST R4, [ZERO + COMMAND]
    HALT BREAK
