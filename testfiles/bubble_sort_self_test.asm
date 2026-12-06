; Unsigned 16-bit bubble-sort self-test: sorts 16 words in place at 0800..080F.
; Initial data includes duplicates, zero, alternating bits, and high-bit values.
; Expected unsigned order:
; 0000 0001 0002 0003 0003 0007 002A 00FF
; 0100 5555 7FFF 8000 8001 AAAA FFFE FFFF
; Sorting does not use stack/calls or delay NOPs; the last unsorted address
; shrinks after each pass, and a pass without swaps exits early.
; At ERROR: R7=one-based element number, R2=address, R4=actual, R5=expected.
; PASS sets R7=0. The test overwrites only RAM 0800..080F.

LUI R2, 0x08
; Array[0]=0007
LLI R4, 7
ST R4, [R2 + 0]
; Array[1]=0003
LLI R4, 3
ST R4, [R2 + 1]
; Array[2]=FFFF
LLI R4, -1
ST R4, [R2 + 2]
; Array[3]=0001
LLI R4, 1
ST R4, [R2 + 3]
; Array[4]=8000
LUI R4, 0x80
ST R4, [R2 + 4]
; Array[5]=002A
LLI R4, 42
ST R4, [R2 + 5]
; Array[6]=0003
LLI R4, 3
ST R4, [R2 + 6]
; Array[7]=7FFF
LUI R4, 0x80
ADDI R4, -1
ST R4, [R2 + 7]
; Array[8]=0000
LLI R4, 0
ST R4, [R2 + 8]
; Array[9]=00FF
LUI R4, 0x01
ADDI R4, -1
ST R4, [R2 + 9]
; Array[10]=0100
LUI R4, 0x01
ST R4, [R2 + 10]
; Array[11]=0002
LLI R4, 2
ST R4, [R2 + 11]
; Array[12]=AAAA
LUI R4, 0xAB
ADDI R4, -86
ST R4, [R2 + 12]
; Array[13]=5555
LUI R4, 0x55
ADDI R4, 85
ST R4, [R2 + 13]
; Array[14]=8001
LUI R4, 0x80
ADDI R4, 1
ST R4, [R2 + 14]
; Array[15]=FFFE
LLI R4, -2
ST R4, [R2 + 15]

; Bubble sort: R6=base, R3=last unsorted address, R2=current pair address.
bubble_sort:
LUI R6, 0x08
ADD R3, R6, ZERO
ADDI R3, 15
JE R3, R6, bubble_verify
bubble_outer:
LLI R7, 0
ADD R2, R6, ZERO
bubble_inner:
LD R4, [R2 + 0]
LD R5, [R2 + 1]
JAE R5, R4, bubble_no_swap
ST R5, [R2 + 0]
ST R4, [R2 + 1]
LLI R7, 1
bubble_no_swap:
ADDI R2, 1
JNE R2, R3, bubble_inner
JE R7, ZERO, bubble_verify
ADDI R3, -1
JNE R3, R6, bubble_outer

; Verify against an independently specified sorted list.
bubble_verify:
LUI R2, 0x08
LLI R7, 1 ; Array[0] must equal 0000
LLI R5, 0
bubble_check_01:
LD R4, [R2 + 0]
JE R4, R5, bubble_ok_01
bubble_error_01:
HALT ERROR
bubble_ok_01:
ADDI R2, 1
LLI R7, 2 ; Array[1] must equal 0001
LLI R5, 1
bubble_check_02:
LD R4, [R2 + 0]
JE R4, R5, bubble_ok_02
bubble_error_02:
HALT ERROR
bubble_ok_02:
ADDI R2, 1
LLI R7, 3 ; Array[2] must equal 0002
LLI R5, 2
bubble_check_03:
LD R4, [R2 + 0]
JE R4, R5, bubble_ok_03
bubble_error_03:
HALT ERROR
bubble_ok_03:
ADDI R2, 1
LLI R7, 4 ; Array[3] must equal 0003
LLI R5, 3
bubble_check_04:
LD R4, [R2 + 0]
JE R4, R5, bubble_ok_04
bubble_error_04:
HALT ERROR
bubble_ok_04:
ADDI R2, 1
LLI R7, 5 ; Array[4] must equal 0003
LLI R5, 3
bubble_check_05:
LD R4, [R2 + 0]
JE R4, R5, bubble_ok_05
bubble_error_05:
HALT ERROR
bubble_ok_05:
ADDI R2, 1
LLI R7, 6 ; Array[5] must equal 0007
LLI R5, 7
bubble_check_06:
LD R4, [R2 + 0]
JE R4, R5, bubble_ok_06
bubble_error_06:
HALT ERROR
bubble_ok_06:
ADDI R2, 1
LLI R7, 7 ; Array[6] must equal 002A
LLI R5, 42
bubble_check_07:
LD R4, [R2 + 0]
JE R4, R5, bubble_ok_07
bubble_error_07:
HALT ERROR
bubble_ok_07:
ADDI R2, 1
LLI R7, 8 ; Array[7] must equal 00FF
LUI R5, 0x01
ADDI R5, -1
bubble_check_08:
LD R4, [R2 + 0]
JE R4, R5, bubble_ok_08
bubble_error_08:
HALT ERROR
bubble_ok_08:
ADDI R2, 1
LLI R7, 9 ; Array[8] must equal 0100
LUI R5, 0x01
bubble_check_09:
LD R4, [R2 + 0]
JE R4, R5, bubble_ok_09
bubble_error_09:
HALT ERROR
bubble_ok_09:
ADDI R2, 1
LLI R7, 10 ; Array[9] must equal 5555
LUI R5, 0x55
ADDI R5, 85
bubble_check_10:
LD R4, [R2 + 0]
JE R4, R5, bubble_ok_10
bubble_error_10:
HALT ERROR
bubble_ok_10:
ADDI R2, 1
LLI R7, 11 ; Array[10] must equal 7FFF
LUI R5, 0x80
ADDI R5, -1
bubble_check_11:
LD R4, [R2 + 0]
JE R4, R5, bubble_ok_11
bubble_error_11:
HALT ERROR
bubble_ok_11:
ADDI R2, 1
LLI R7, 12 ; Array[11] must equal 8000
LUI R5, 0x80
bubble_check_12:
LD R4, [R2 + 0]
JE R4, R5, bubble_ok_12
bubble_error_12:
HALT ERROR
bubble_ok_12:
ADDI R2, 1
LLI R7, 13 ; Array[12] must equal 8001
LUI R5, 0x80
ADDI R5, 1
bubble_check_13:
LD R4, [R2 + 0]
JE R4, R5, bubble_ok_13
bubble_error_13:
HALT ERROR
bubble_ok_13:
ADDI R2, 1
LLI R7, 14 ; Array[13] must equal AAAA
LUI R5, 0xAB
ADDI R5, -86
bubble_check_14:
LD R4, [R2 + 0]
JE R4, R5, bubble_ok_14
bubble_error_14:
HALT ERROR
bubble_ok_14:
ADDI R2, 1
LLI R7, 15 ; Array[14] must equal FFFE
LLI R5, -2
bubble_check_15:
LD R4, [R2 + 0]
JE R4, R5, bubble_ok_15
bubble_error_15:
HALT ERROR
bubble_ok_15:
ADDI R2, 1
LLI R7, 16 ; Array[15] must equal FFFF
LLI R5, -1
bubble_check_16:
LD R4, [R2 + 0]
JE R4, R5, bubble_ok_16
bubble_error_16:
HALT ERROR
bubble_ok_16:
LLI R7, 0
bubble_pass:
HALT PASS
