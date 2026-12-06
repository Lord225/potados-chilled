; LD/ST signed-displacement self-test within RAM 0800..09FF.
; Exercises every offset -32..31, all eight 64-word RAM windows, and
; bases 08F0/0900 to check carry/borrow across the 08FF/0900 boundary.
; LD tests read data written with offset 0. ST tests are checked with offset 0,
; so the same wrong displacement in LD and ST cannot hide the error.
; Overwrites all 512 RAM words. No stack or delay NOPs; calls use link R3.
; HALT ERROR stops at the first mismatch: R4=actual, R5=expected.
; R7=phase: 1 normal LD, 2 carry LD, 3 borrow LD,
;           4 normal ST, 5 carry ST, 6 borrow ST. PASS sets R7=0.
; LD failure: R2=base and R6=signed displacement (FFE0..FFFF means -32..-1).
; ST failure: R2=failing absolute address; verification uses displacement 0.

; Seed a trusted reference using only zero-displacement stores.
LUI R2, 0x08
LUI R3, 0x0A
LLI R5, 1
disp_seed:
ST R5, [R2 + 0]
ADDI R2, 1
ADDI R5, 1
JNE R2, R3, disp_seed

; All LD offsets, across all eight normal windows.
LLI R7, 1
LUI R2, 0x08
ADDI R2, 32
LLI R5, 1
disp_load_windows:
JAL R3, disp_load_offsets
ADDI R2, 64
LUI R6, 0x0A
ADDI R6, 32
JNE R2, R6, disp_load_windows

; Positive offsets 16..31 cross from 08FF to 0900.
LLI R7, 2
LUI R2, 0x09
ADDI R2, -16
LUI R5, 1
ADDI R5, -47
JAL R3, disp_load_offsets

; Negative offsets cross from 0900 down into 08xx.
LLI R7, 3
LUI R2, 0x09
LUI R5, 1
ADDI R5, -31
JAL R3, disp_load_offsets

; Write inverted reference values with each signed ST offset.
LLI R7, 4
LUI R2, 0x08
ADDI R2, 32
LLI R5, -2
disp_store_windows:
JAL R3, disp_store_offsets
ADDI R2, 64
LUI R6, 0x0A
ADDI R6, 32
JNE R2, R6, disp_store_windows
JAL R3, disp_verify_stores

; Independently check stores with carry across the page boundary.
LLI R7, 5
LUI R2, 0x09
ADDI R2, -16
LUI R5, 0xFF
ADDI R5, 46
JAL R3, disp_store_offsets
JAL R3, disp_verify_stores

; Independently check stores with borrow across the page boundary.
LLI R7, 6
LUI R2, 0x09
LUI R5, 0xFF
ADDI R5, 30
JAL R3, disp_store_offsets
JAL R3, disp_verify_stores

LLI R7, 0
disp_pass:
HALT PASS

; Subroutine: R2=base, R5=expected value at base-32. Check every offset.
disp_load_offsets:
LLI R6, -32
disp_load_n32:
LD R4, [R2 - 32]
JE R4, R5, disp_ok_n32
disp_error_n32:
HALT ERROR
disp_ok_n32:
ADDI R5, 1
LLI R6, -31
disp_load_n31:
LD R4, [R2 - 31]
JE R4, R5, disp_ok_n31
disp_error_n31:
HALT ERROR
disp_ok_n31:
ADDI R5, 1
LLI R6, -30
disp_load_n30:
LD R4, [R2 - 30]
JE R4, R5, disp_ok_n30
disp_error_n30:
HALT ERROR
disp_ok_n30:
ADDI R5, 1
LLI R6, -29
disp_load_n29:
LD R4, [R2 - 29]
JE R4, R5, disp_ok_n29
disp_error_n29:
HALT ERROR
disp_ok_n29:
ADDI R5, 1
LLI R6, -28
disp_load_n28:
LD R4, [R2 - 28]
JE R4, R5, disp_ok_n28
disp_error_n28:
HALT ERROR
disp_ok_n28:
ADDI R5, 1
LLI R6, -27
disp_load_n27:
LD R4, [R2 - 27]
JE R4, R5, disp_ok_n27
disp_error_n27:
HALT ERROR
disp_ok_n27:
ADDI R5, 1
LLI R6, -26
disp_load_n26:
LD R4, [R2 - 26]
JE R4, R5, disp_ok_n26
disp_error_n26:
HALT ERROR
disp_ok_n26:
ADDI R5, 1
LLI R6, -25
disp_load_n25:
LD R4, [R2 - 25]
JE R4, R5, disp_ok_n25
disp_error_n25:
HALT ERROR
disp_ok_n25:
ADDI R5, 1
LLI R6, -24
disp_load_n24:
LD R4, [R2 - 24]
JE R4, R5, disp_ok_n24
disp_error_n24:
HALT ERROR
disp_ok_n24:
ADDI R5, 1
LLI R6, -23
disp_load_n23:
LD R4, [R2 - 23]
JE R4, R5, disp_ok_n23
disp_error_n23:
HALT ERROR
disp_ok_n23:
ADDI R5, 1
LLI R6, -22
disp_load_n22:
LD R4, [R2 - 22]
JE R4, R5, disp_ok_n22
disp_error_n22:
HALT ERROR
disp_ok_n22:
ADDI R5, 1
LLI R6, -21
disp_load_n21:
LD R4, [R2 - 21]
JE R4, R5, disp_ok_n21
disp_error_n21:
HALT ERROR
disp_ok_n21:
ADDI R5, 1
LLI R6, -20
disp_load_n20:
LD R4, [R2 - 20]
JE R4, R5, disp_ok_n20
disp_error_n20:
HALT ERROR
disp_ok_n20:
ADDI R5, 1
LLI R6, -19
disp_load_n19:
LD R4, [R2 - 19]
JE R4, R5, disp_ok_n19
disp_error_n19:
HALT ERROR
disp_ok_n19:
ADDI R5, 1
LLI R6, -18
disp_load_n18:
LD R4, [R2 - 18]
JE R4, R5, disp_ok_n18
disp_error_n18:
HALT ERROR
disp_ok_n18:
ADDI R5, 1
LLI R6, -17
disp_load_n17:
LD R4, [R2 - 17]
JE R4, R5, disp_ok_n17
disp_error_n17:
HALT ERROR
disp_ok_n17:
ADDI R5, 1
LLI R6, -16
disp_load_n16:
LD R4, [R2 - 16]
JE R4, R5, disp_ok_n16
disp_error_n16:
HALT ERROR
disp_ok_n16:
ADDI R5, 1
LLI R6, -15
disp_load_n15:
LD R4, [R2 - 15]
JE R4, R5, disp_ok_n15
disp_error_n15:
HALT ERROR
disp_ok_n15:
ADDI R5, 1
LLI R6, -14
disp_load_n14:
LD R4, [R2 - 14]
JE R4, R5, disp_ok_n14
disp_error_n14:
HALT ERROR
disp_ok_n14:
ADDI R5, 1
LLI R6, -13
disp_load_n13:
LD R4, [R2 - 13]
JE R4, R5, disp_ok_n13
disp_error_n13:
HALT ERROR
disp_ok_n13:
ADDI R5, 1
LLI R6, -12
disp_load_n12:
LD R4, [R2 - 12]
JE R4, R5, disp_ok_n12
disp_error_n12:
HALT ERROR
disp_ok_n12:
ADDI R5, 1
LLI R6, -11
disp_load_n11:
LD R4, [R2 - 11]
JE R4, R5, disp_ok_n11
disp_error_n11:
HALT ERROR
disp_ok_n11:
ADDI R5, 1
LLI R6, -10
disp_load_n10:
LD R4, [R2 - 10]
JE R4, R5, disp_ok_n10
disp_error_n10:
HALT ERROR
disp_ok_n10:
ADDI R5, 1
LLI R6, -9
disp_load_n09:
LD R4, [R2 - 9]
JE R4, R5, disp_ok_n09
disp_error_n09:
HALT ERROR
disp_ok_n09:
ADDI R5, 1
LLI R6, -8
disp_load_n08:
LD R4, [R2 - 8]
JE R4, R5, disp_ok_n08
disp_error_n08:
HALT ERROR
disp_ok_n08:
ADDI R5, 1
LLI R6, -7
disp_load_n07:
LD R4, [R2 - 7]
JE R4, R5, disp_ok_n07
disp_error_n07:
HALT ERROR
disp_ok_n07:
ADDI R5, 1
LLI R6, -6
disp_load_n06:
LD R4, [R2 - 6]
JE R4, R5, disp_ok_n06
disp_error_n06:
HALT ERROR
disp_ok_n06:
ADDI R5, 1
LLI R6, -5
disp_load_n05:
LD R4, [R2 - 5]
JE R4, R5, disp_ok_n05
disp_error_n05:
HALT ERROR
disp_ok_n05:
ADDI R5, 1
LLI R6, -4
disp_load_n04:
LD R4, [R2 - 4]
JE R4, R5, disp_ok_n04
disp_error_n04:
HALT ERROR
disp_ok_n04:
ADDI R5, 1
LLI R6, -3
disp_load_n03:
LD R4, [R2 - 3]
JE R4, R5, disp_ok_n03
disp_error_n03:
HALT ERROR
disp_ok_n03:
ADDI R5, 1
LLI R6, -2
disp_load_n02:
LD R4, [R2 - 2]
JE R4, R5, disp_ok_n02
disp_error_n02:
HALT ERROR
disp_ok_n02:
ADDI R5, 1
LLI R6, -1
disp_load_n01:
LD R4, [R2 - 1]
JE R4, R5, disp_ok_n01
disp_error_n01:
HALT ERROR
disp_ok_n01:
ADDI R5, 1
LLI R6, 0
disp_load_p00:
LD R4, [R2 + 0]
JE R4, R5, disp_ok_p00
disp_error_p00:
HALT ERROR
disp_ok_p00:
ADDI R5, 1
LLI R6, 1
disp_load_p01:
LD R4, [R2 + 1]
JE R4, R5, disp_ok_p01
disp_error_p01:
HALT ERROR
disp_ok_p01:
ADDI R5, 1
LLI R6, 2
disp_load_p02:
LD R4, [R2 + 2]
JE R4, R5, disp_ok_p02
disp_error_p02:
HALT ERROR
disp_ok_p02:
ADDI R5, 1
LLI R6, 3
disp_load_p03:
LD R4, [R2 + 3]
JE R4, R5, disp_ok_p03
disp_error_p03:
HALT ERROR
disp_ok_p03:
ADDI R5, 1
LLI R6, 4
disp_load_p04:
LD R4, [R2 + 4]
JE R4, R5, disp_ok_p04
disp_error_p04:
HALT ERROR
disp_ok_p04:
ADDI R5, 1
LLI R6, 5
disp_load_p05:
LD R4, [R2 + 5]
JE R4, R5, disp_ok_p05
disp_error_p05:
HALT ERROR
disp_ok_p05:
ADDI R5, 1
LLI R6, 6
disp_load_p06:
LD R4, [R2 + 6]
JE R4, R5, disp_ok_p06
disp_error_p06:
HALT ERROR
disp_ok_p06:
ADDI R5, 1
LLI R6, 7
disp_load_p07:
LD R4, [R2 + 7]
JE R4, R5, disp_ok_p07
disp_error_p07:
HALT ERROR
disp_ok_p07:
ADDI R5, 1
LLI R6, 8
disp_load_p08:
LD R4, [R2 + 8]
JE R4, R5, disp_ok_p08
disp_error_p08:
HALT ERROR
disp_ok_p08:
ADDI R5, 1
LLI R6, 9
disp_load_p09:
LD R4, [R2 + 9]
JE R4, R5, disp_ok_p09
disp_error_p09:
HALT ERROR
disp_ok_p09:
ADDI R5, 1
LLI R6, 10
disp_load_p10:
LD R4, [R2 + 10]
JE R4, R5, disp_ok_p10
disp_error_p10:
HALT ERROR
disp_ok_p10:
ADDI R5, 1
LLI R6, 11
disp_load_p11:
LD R4, [R2 + 11]
JE R4, R5, disp_ok_p11
disp_error_p11:
HALT ERROR
disp_ok_p11:
ADDI R5, 1
LLI R6, 12
disp_load_p12:
LD R4, [R2 + 12]
JE R4, R5, disp_ok_p12
disp_error_p12:
HALT ERROR
disp_ok_p12:
ADDI R5, 1
LLI R6, 13
disp_load_p13:
LD R4, [R2 + 13]
JE R4, R5, disp_ok_p13
disp_error_p13:
HALT ERROR
disp_ok_p13:
ADDI R5, 1
LLI R6, 14
disp_load_p14:
LD R4, [R2 + 14]
JE R4, R5, disp_ok_p14
disp_error_p14:
HALT ERROR
disp_ok_p14:
ADDI R5, 1
LLI R6, 15
disp_load_p15:
LD R4, [R2 + 15]
JE R4, R5, disp_ok_p15
disp_error_p15:
HALT ERROR
disp_ok_p15:
ADDI R5, 1
LLI R6, 16
disp_load_p16:
LD R4, [R2 + 16]
JE R4, R5, disp_ok_p16
disp_error_p16:
HALT ERROR
disp_ok_p16:
ADDI R5, 1
LLI R6, 17
disp_load_p17:
LD R4, [R2 + 17]
JE R4, R5, disp_ok_p17
disp_error_p17:
HALT ERROR
disp_ok_p17:
ADDI R5, 1
LLI R6, 18
disp_load_p18:
LD R4, [R2 + 18]
JE R4, R5, disp_ok_p18
disp_error_p18:
HALT ERROR
disp_ok_p18:
ADDI R5, 1
LLI R6, 19
disp_load_p19:
LD R4, [R2 + 19]
JE R4, R5, disp_ok_p19
disp_error_p19:
HALT ERROR
disp_ok_p19:
ADDI R5, 1
LLI R6, 20
disp_load_p20:
LD R4, [R2 + 20]
JE R4, R5, disp_ok_p20
disp_error_p20:
HALT ERROR
disp_ok_p20:
ADDI R5, 1
LLI R6, 21
disp_load_p21:
LD R4, [R2 + 21]
JE R4, R5, disp_ok_p21
disp_error_p21:
HALT ERROR
disp_ok_p21:
ADDI R5, 1
LLI R6, 22
disp_load_p22:
LD R4, [R2 + 22]
JE R4, R5, disp_ok_p22
disp_error_p22:
HALT ERROR
disp_ok_p22:
ADDI R5, 1
LLI R6, 23
disp_load_p23:
LD R4, [R2 + 23]
JE R4, R5, disp_ok_p23
disp_error_p23:
HALT ERROR
disp_ok_p23:
ADDI R5, 1
LLI R6, 24
disp_load_p24:
LD R4, [R2 + 24]
JE R4, R5, disp_ok_p24
disp_error_p24:
HALT ERROR
disp_ok_p24:
ADDI R5, 1
LLI R6, 25
disp_load_p25:
LD R4, [R2 + 25]
JE R4, R5, disp_ok_p25
disp_error_p25:
HALT ERROR
disp_ok_p25:
ADDI R5, 1
LLI R6, 26
disp_load_p26:
LD R4, [R2 + 26]
JE R4, R5, disp_ok_p26
disp_error_p26:
HALT ERROR
disp_ok_p26:
ADDI R5, 1
LLI R6, 27
disp_load_p27:
LD R4, [R2 + 27]
JE R4, R5, disp_ok_p27
disp_error_p27:
HALT ERROR
disp_ok_p27:
ADDI R5, 1
LLI R6, 28
disp_load_p28:
LD R4, [R2 + 28]
JE R4, R5, disp_ok_p28
disp_error_p28:
HALT ERROR
disp_ok_p28:
ADDI R5, 1
LLI R6, 29
disp_load_p29:
LD R4, [R2 + 29]
JE R4, R5, disp_ok_p29
disp_error_p29:
HALT ERROR
disp_ok_p29:
ADDI R5, 1
LLI R6, 30
disp_load_p30:
LD R4, [R2 + 30]
JE R4, R5, disp_ok_p30
disp_error_p30:
HALT ERROR
disp_ok_p30:
ADDI R5, 1
LLI R6, 31
disp_load_p31:
LD R4, [R2 + 31]
JE R4, R5, disp_ok_p31
disp_error_p31:
HALT ERROR
disp_ok_p31:
ADDI R5, 1
JMPR R3

; Subroutine: write 64 inverted indices through offsets -32..31.
disp_store_offsets:
disp_store_n32:
ST R5, [R2 - 32]
ADDI R5, -1
disp_store_n31:
ST R5, [R2 - 31]
ADDI R5, -1
disp_store_n30:
ST R5, [R2 - 30]
ADDI R5, -1
disp_store_n29:
ST R5, [R2 - 29]
ADDI R5, -1
disp_store_n28:
ST R5, [R2 - 28]
ADDI R5, -1
disp_store_n27:
ST R5, [R2 - 27]
ADDI R5, -1
disp_store_n26:
ST R5, [R2 - 26]
ADDI R5, -1
disp_store_n25:
ST R5, [R2 - 25]
ADDI R5, -1
disp_store_n24:
ST R5, [R2 - 24]
ADDI R5, -1
disp_store_n23:
ST R5, [R2 - 23]
ADDI R5, -1
disp_store_n22:
ST R5, [R2 - 22]
ADDI R5, -1
disp_store_n21:
ST R5, [R2 - 21]
ADDI R5, -1
disp_store_n20:
ST R5, [R2 - 20]
ADDI R5, -1
disp_store_n19:
ST R5, [R2 - 19]
ADDI R5, -1
disp_store_n18:
ST R5, [R2 - 18]
ADDI R5, -1
disp_store_n17:
ST R5, [R2 - 17]
ADDI R5, -1
disp_store_n16:
ST R5, [R2 - 16]
ADDI R5, -1
disp_store_n15:
ST R5, [R2 - 15]
ADDI R5, -1
disp_store_n14:
ST R5, [R2 - 14]
ADDI R5, -1
disp_store_n13:
ST R5, [R2 - 13]
ADDI R5, -1
disp_store_n12:
ST R5, [R2 - 12]
ADDI R5, -1
disp_store_n11:
ST R5, [R2 - 11]
ADDI R5, -1
disp_store_n10:
ST R5, [R2 - 10]
ADDI R5, -1
disp_store_n09:
ST R5, [R2 - 9]
ADDI R5, -1
disp_store_n08:
ST R5, [R2 - 8]
ADDI R5, -1
disp_store_n07:
ST R5, [R2 - 7]
ADDI R5, -1
disp_store_n06:
ST R5, [R2 - 6]
ADDI R5, -1
disp_store_n05:
ST R5, [R2 - 5]
ADDI R5, -1
disp_store_n04:
ST R5, [R2 - 4]
ADDI R5, -1
disp_store_n03:
ST R5, [R2 - 3]
ADDI R5, -1
disp_store_n02:
ST R5, [R2 - 2]
ADDI R5, -1
disp_store_n01:
ST R5, [R2 - 1]
ADDI R5, -1
disp_store_p00:
ST R5, [R2 + 0]
ADDI R5, -1
disp_store_p01:
ST R5, [R2 + 1]
ADDI R5, -1
disp_store_p02:
ST R5, [R2 + 2]
ADDI R5, -1
disp_store_p03:
ST R5, [R2 + 3]
ADDI R5, -1
disp_store_p04:
ST R5, [R2 + 4]
ADDI R5, -1
disp_store_p05:
ST R5, [R2 + 5]
ADDI R5, -1
disp_store_p06:
ST R5, [R2 + 6]
ADDI R5, -1
disp_store_p07:
ST R5, [R2 + 7]
ADDI R5, -1
disp_store_p08:
ST R5, [R2 + 8]
ADDI R5, -1
disp_store_p09:
ST R5, [R2 + 9]
ADDI R5, -1
disp_store_p10:
ST R5, [R2 + 10]
ADDI R5, -1
disp_store_p11:
ST R5, [R2 + 11]
ADDI R5, -1
disp_store_p12:
ST R5, [R2 + 12]
ADDI R5, -1
disp_store_p13:
ST R5, [R2 + 13]
ADDI R5, -1
disp_store_p14:
ST R5, [R2 + 14]
ADDI R5, -1
disp_store_p15:
ST R5, [R2 + 15]
ADDI R5, -1
disp_store_p16:
ST R5, [R2 + 16]
ADDI R5, -1
disp_store_p17:
ST R5, [R2 + 17]
ADDI R5, -1
disp_store_p18:
ST R5, [R2 + 18]
ADDI R5, -1
disp_store_p19:
ST R5, [R2 + 19]
ADDI R5, -1
disp_store_p20:
ST R5, [R2 + 20]
ADDI R5, -1
disp_store_p21:
ST R5, [R2 + 21]
ADDI R5, -1
disp_store_p22:
ST R5, [R2 + 22]
ADDI R5, -1
disp_store_p23:
ST R5, [R2 + 23]
ADDI R5, -1
disp_store_p24:
ST R5, [R2 + 24]
ADDI R5, -1
disp_store_p25:
ST R5, [R2 + 25]
ADDI R5, -1
disp_store_p26:
ST R5, [R2 + 26]
ADDI R5, -1
disp_store_p27:
ST R5, [R2 + 27]
ADDI R5, -1
disp_store_p28:
ST R5, [R2 + 28]
ADDI R5, -1
disp_store_p29:
ST R5, [R2 + 29]
ADDI R5, -1
disp_store_p30:
ST R5, [R2 + 30]
ADDI R5, -1
disp_store_p31:
ST R5, [R2 + 31]
ADDI R5, -1
JMPR R3

; Check every address, including neighbors of the two boundary windows.
disp_verify_stores:
LUI R2, 0x08
LUI R6, 0x0A
LLI R5, -2
disp_verify_store_word:
LD R4, [R2 + 0]
JE R4, R5, disp_store_match
disp_store_error:
HALT ERROR
disp_store_match:
ADDI R2, 1
ADDI R5, -1
JNE R2, R6, disp_verify_store_word
JMPR R3
