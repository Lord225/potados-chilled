; RAM LD/ST self-test: floors variant.
; Transposed groups: 0800,0810,...,08F0; 0801,0811,...,08F1; etc.
; After all 16 cells in the lower half, repeat at 0900..09FF.
; CPU addresses 0800..09FF map to physical RAM offsets 000..1FF.
; Offset bits [3:0]=cell, [7:4]=floor, [8]=lower/upper half.
; Each half has 16 floors with 16 cells each (indices 0..15).
; Each group writes 16 words BEFORE loading/checking those same 16 words.
; Stored value = CPU address - 07FF = physical offset + 1 (0001..0200).
; No prior RAM contents needed; overwrites all 512 words. No delay NOPs.
; No stack, calls, or LI pseudo-instructions.
;
; First mismatch stops at a local HALT ERROR beside its LD/JE.
; R2 = exact failing CPU address; subtract 0800 for physical RAM offset.
; R4 = loaded value; R5 = expected value; R6 = this group's first address.
; R7 = phase: 1 stores, 2 loads/checks, 0 PASS. R3 = 07FF constant.
; The error label suffix 00..15 identifies the position within the group.
; Example: R2=093A -> offset 13A -> upper half, floor 3, cell A.
;
; This checks each group immediately; aliasing BETWEEN groups may escape it.

LUI R3, 0x08
ADDI R3, -1
ram_floors_start:
LUI R6, 0x08

ram_floors_group:
OR R2, R6, R6
SUB R5, R2, R3
LLI R7, 1
ram_floors_store_00:
ST R5, [R2 + 0]
ADDI R5, 16
ADDI R2, 16
ram_floors_store_01:
ST R5, [R2 + 0]
ADDI R5, 16
ADDI R2, 16
ram_floors_store_02:
ST R5, [R2 + 0]
ADDI R5, 16
ADDI R2, 16
ram_floors_store_03:
ST R5, [R2 + 0]
ADDI R5, 16
ADDI R2, 16
ram_floors_store_04:
ST R5, [R2 + 0]
ADDI R5, 16
ADDI R2, 16
ram_floors_store_05:
ST R5, [R2 + 0]
ADDI R5, 16
ADDI R2, 16
ram_floors_store_06:
ST R5, [R2 + 0]
ADDI R5, 16
ADDI R2, 16
ram_floors_store_07:
ST R5, [R2 + 0]
ADDI R5, 16
ADDI R2, 16
ram_floors_store_08:
ST R5, [R2 + 0]
ADDI R5, 16
ADDI R2, 16
ram_floors_store_09:
ST R5, [R2 + 0]
ADDI R5, 16
ADDI R2, 16
ram_floors_store_10:
ST R5, [R2 + 0]
ADDI R5, 16
ADDI R2, 16
ram_floors_store_11:
ST R5, [R2 + 0]
ADDI R5, 16
ADDI R2, 16
ram_floors_store_12:
ST R5, [R2 + 0]
ADDI R5, 16
ADDI R2, 16
ram_floors_store_13:
ST R5, [R2 + 0]
ADDI R5, 16
ADDI R2, 16
ram_floors_store_14:
ST R5, [R2 + 0]
ADDI R5, 16
ADDI R2, 16
ram_floors_store_15:
ST R5, [R2 + 0]
ADDI R5, 16

; Rewind address and expected value before the first load.
OR R2, R6, R6
SUB R5, R2, R3
LLI R7, 2
ram_floors_check_00:
LD R4, [R2 + 0]
JE R4, R5, ram_floors_ok_00
ram_floors_error_00:
HALT ERROR
ram_floors_ok_00:
ADDI R2, 16
ADDI R5, 16
ram_floors_check_01:
LD R4, [R2 + 0]
JE R4, R5, ram_floors_ok_01
ram_floors_error_01:
HALT ERROR
ram_floors_ok_01:
ADDI R2, 16
ADDI R5, 16
ram_floors_check_02:
LD R4, [R2 + 0]
JE R4, R5, ram_floors_ok_02
ram_floors_error_02:
HALT ERROR
ram_floors_ok_02:
ADDI R2, 16
ADDI R5, 16
ram_floors_check_03:
LD R4, [R2 + 0]
JE R4, R5, ram_floors_ok_03
ram_floors_error_03:
HALT ERROR
ram_floors_ok_03:
ADDI R2, 16
ADDI R5, 16
ram_floors_check_04:
LD R4, [R2 + 0]
JE R4, R5, ram_floors_ok_04
ram_floors_error_04:
HALT ERROR
ram_floors_ok_04:
ADDI R2, 16
ADDI R5, 16
ram_floors_check_05:
LD R4, [R2 + 0]
JE R4, R5, ram_floors_ok_05
ram_floors_error_05:
HALT ERROR
ram_floors_ok_05:
ADDI R2, 16
ADDI R5, 16
ram_floors_check_06:
LD R4, [R2 + 0]
JE R4, R5, ram_floors_ok_06
ram_floors_error_06:
HALT ERROR
ram_floors_ok_06:
ADDI R2, 16
ADDI R5, 16
ram_floors_check_07:
LD R4, [R2 + 0]
JE R4, R5, ram_floors_ok_07
ram_floors_error_07:
HALT ERROR
ram_floors_ok_07:
ADDI R2, 16
ADDI R5, 16
ram_floors_check_08:
LD R4, [R2 + 0]
JE R4, R5, ram_floors_ok_08
ram_floors_error_08:
HALT ERROR
ram_floors_ok_08:
ADDI R2, 16
ADDI R5, 16
ram_floors_check_09:
LD R4, [R2 + 0]
JE R4, R5, ram_floors_ok_09
ram_floors_error_09:
HALT ERROR
ram_floors_ok_09:
ADDI R2, 16
ADDI R5, 16
ram_floors_check_10:
LD R4, [R2 + 0]
JE R4, R5, ram_floors_ok_10
ram_floors_error_10:
HALT ERROR
ram_floors_ok_10:
ADDI R2, 16
ADDI R5, 16
ram_floors_check_11:
LD R4, [R2 + 0]
JE R4, R5, ram_floors_ok_11
ram_floors_error_11:
HALT ERROR
ram_floors_ok_11:
ADDI R2, 16
ADDI R5, 16
ram_floors_check_12:
LD R4, [R2 + 0]
JE R4, R5, ram_floors_ok_12
ram_floors_error_12:
HALT ERROR
ram_floors_ok_12:
ADDI R2, 16
ADDI R5, 16
ram_floors_check_13:
LD R4, [R2 + 0]
JE R4, R5, ram_floors_ok_13
ram_floors_error_13:
HALT ERROR
ram_floors_ok_13:
ADDI R2, 16
ADDI R5, 16
ram_floors_check_14:
LD R4, [R2 + 0]
JE R4, R5, ram_floors_ok_14
ram_floors_error_14:
HALT ERROR
ram_floors_ok_14:
ADDI R2, 16
ADDI R5, 16
ram_floors_check_15:
LD R4, [R2 + 0]
JE R4, R5, ram_floors_ok_15
ram_floors_error_15:
HALT ERROR
ram_floors_ok_15:

; Next cell across the same 16 floors.
ADDI R6, 1
; Bit 4 becomes set after cell 15: skip to the next half.
LLI R4, 16
AND R4, R6, R4
JE R4, R0, ram_floors_advance_done
ADDI R6, 120
ADDI R6, 120
ram_floors_advance_done:
LUI R4, 0x0A
JNE R6, R4, ram_floors_group

LLI R7, 0
ram_floors_pass:
HALT PASS
