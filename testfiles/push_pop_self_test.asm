; PUSH/POP self-test for the MC CPU. Start at CPU RAM base 0800.
; Every failed comparison falls through to its own HALT ERROR.
; R7 = phase, R6 = expected, actual = left register of the preceding JE.
; HALT PASS leaves SP=0800 and R7=0. All numbers in comments are hex except PCs.

LUI SP, 0x08
LUI R2, 0x08
LLI R7, 1
LI R6, 0x0800
JE SP, R6, initial_sp_ok
initial_sp_error:
HALT ERROR       ; PC 7 (decimal)
initial_sp_ok:
; 1. Poison four words first so stale RAM cannot satisfy the store checks.
LI R3, 0x3333
ST R3, [R2 + 0]
ST R3, [R2 + 1]
ST R3, [R2 + 2]
ST R3, [R2 + 3]
LI R3, 0x55AA
LI R4, 0x8001
LLI R5, -1
push_four:
PUSH R3
PUSH R4
PUSH R5
PUSH ZERO
LI R6, 0x0804
JE SP, R6, four_pushes_sp_ok
four_pushes_sp_error:
HALT ERROR       ; PC 27 (decimal)
four_pushes_sp_ok:
LD R4, [R2 + 0]
LI R6, 0x55AA
JE R4, R6, ram_0800_ok
ram_0800_error:
HALT ERROR       ; PC 33 (decimal)
ram_0800_ok:
LD R4, [R2 + 1]
LI R6, 0x8001
JE R4, R6, ram_0801_ok
ram_0801_error:
HALT ERROR       ; PC 39 (decimal)
ram_0801_ok:
LD R4, [R2 + 2]
LI R6, 0xFFFF
JE R4, R6, ram_0802_ok
ram_0802_error:
HALT ERROR       ; PC 45 (decimal)
ram_0802_ok:
LD R4, [R2 + 3]
LI R6, 0x0000
JE R4, R6, ram_0803_ok
ram_0803_error:
HALT ERROR       ; PC 50 (decimal)
ram_0803_ok:
; 2. Four consecutive pops. Preset all destinations to different values
; from the ones each should receive. R2 is free to use as the fourth destination.
LLI R7, 2
LLI R3, -1
LLI R4, 0
LLI R5, 0
pop_four:
POP R3
POP R4
POP R5
POP R2
LI R6, 0x0000
JE R3, R6, four_pops_r3_ok
four_pops_r3_error:
HALT ERROR       ; PC 62 (decimal)
four_pops_r3_ok:
LI R6, 0xFFFF
JE R4, R6, four_pops_r4_ok
four_pops_r4_error:
HALT ERROR       ; PC 67 (decimal)
four_pops_r4_ok:
LI R6, 0x8001
JE R5, R6, four_pops_r5_ok
four_pops_r5_error:
HALT ERROR       ; PC 72 (decimal)
four_pops_r5_ok:
LI R6, 0x55AA
JE R2, R6, four_pops_r2_ok
four_pops_r2_error:
HALT ERROR       ; PC 77 (decimal)
four_pops_r2_ok:
LI R6, 0x0800
JE SP, R6, four_pops_sp_ok
four_pops_sp_error:
HALT ERROR       ; PC 82 (decimal)
four_pops_sp_ok:
; 3. Reuse a popped slot, then push a value obtained by the preceding POP.
LLI R7, 3
LLI R3, 17
LLI R4, 34
LLI R5, 51
mixed:
PUSH R3
PUSH R4
POP R2
PUSH R5
POP R4
POP R3
PUSH R3
POP R5
LI R6, 0x0022
JE R2, R6, mixed_r2_ok
mixed_r2_error:
HALT ERROR       ; PC 98 (decimal)
mixed_r2_ok:
LI R6, 0x0033
JE R4, R6, mixed_r4_ok
mixed_r4_error:
HALT ERROR       ; PC 102 (decimal)
mixed_r4_ok:
LI R6, 0x0011
JE R5, R6, mixed_r5_ok
mixed_r5_error:
HALT ERROR       ; PC 106 (decimal)
mixed_r5_ok:
LI R6, 0x0800
JE SP, R6, mixed_sp_ok
mixed_sp_error:
HALT ERROR       ; PC 111 (decimal)
mixed_sp_ok:
; 4. PUSH SP stores its old value. POP ZERO discards the word but consumes it.
LLI R7, 4
PUSH R4
PUSH SP
POP R3
POP ZERO
LI R6, 0x0801
JE R3, R6, push_sp_value_ok
push_sp_value_error:
HALT ERROR       ; PC 121 (decimal)
push_sp_value_ok:
LI R6, 0x0800
JE SP, R6, discard_sp_ok
discard_sp_error:
HALT ERROR       ; PC 126 (decimal)
discard_sp_ok:
; 5. POP SP installs the popped address. Immediately use the new stack
; across 08FF/0900, then pop the saved base into SP to restore it.
LLI R7, 5
LUI R2, 0x08
LI R3, 0x08FF
LI R4, 0xCAFE
ST ZERO, [R3 + 0]
ST ZERO, [R3 + 1]
PUSH R3
POP SP
PUSH R2
PUSH R4
LI R6, 0x0901
JE SP, R6, relocated_sp_ok
relocated_sp_error:
HALT ERROR       ; PC 143 (decimal)
relocated_sp_ok:
LD R5, [R3 + 0]
LI R6, 0x0800
JE R5, R6, relocated_08ff_ok
relocated_08ff_error:
HALT ERROR       ; PC 149 (decimal)
relocated_08ff_ok:
LD R5, [R3 + 1]
LI R6, 0xCAFE
JE R5, R6, relocated_0900_ok
relocated_0900_error:
HALT ERROR       ; PC 155 (decimal)
relocated_0900_ok:
POP R5
POP SP
LI R6, 0xCAFE
JE R5, R6, relocated_pop_ok
relocated_pop_error:
HALT ERROR       ; PC 162 (decimal)
relocated_pop_ok:
LI R6, 0x0800
JE SP, R6, restored_sp_ok
restored_sp_error:
HALT ERROR       ; PC 167 (decimal)
restored_sp_ok:
LLI R7, 0
pass:
HALT PASS
