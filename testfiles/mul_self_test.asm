; Unsigned 8x8 -> 16-bit MUL self-test, 100 checks, simplest to most complex.
; Stops at the FIRST mismatch with a local HALT ERROR. Success: HALT PASS, R7=0.
; At ERROR: R7=check number; R2/R3=input registers; R4=actual; R5=expected.
; Only low bytes of R2/R3 are multiplied. Byte inputs 80..FF use signed LLI,
; so their upper bytes are FF; those upper bytes must not affect MUL.
; Covers all 64 single-bit A/B combinations, zero/identity, carry chains,
; mixed patterns, disabled partial-product layers, ignored upper bytes and
; source/destination aliasing. JE immediately follows MUL; no delay NOPs.
; Expected values are loaded before inputs, so normal MUL directly follows R3's load.

LLI R7, 1 ; Zero: 0000 * 0000 = 0000
LLI R5, 0
LLI R2, 0
LLI R3, 0
MUL R4, R2, R3
JE R4, R5, mul_001_ok
mul_001_error:
HALT ERROR
mul_001_ok:
LLI R7, 2 ; Zero: 0000 * 0001 = 0000
LLI R5, 0
LLI R2, 0
LLI R3, 1
MUL R4, R2, R3
JE R4, R5, mul_002_ok
mul_002_error:
HALT ERROR
mul_002_ok:
LLI R7, 3 ; Zero: 0001 * 0000 = 0000
LLI R5, 0
LLI R2, 1
LLI R3, 0
MUL R4, R2, R3
JE R4, R5, mul_003_ok
mul_003_error:
HALT ERROR
mul_003_ok:
LLI R7, 4 ; Zero: 00FF * 0000 = 0000
LLI R5, 0
LLI R2, -1
LLI R3, 0
MUL R4, R2, R3
JE R4, R5, mul_004_ok
mul_004_error:
HALT ERROR
mul_004_ok:
LLI R7, 5 ; Zero: 0000 * 00FF = 0000
LLI R5, 0
LLI R2, 0
LLI R3, -1
MUL R4, R2, R3
JE R4, R5, mul_005_ok
mul_005_error:
HALT ERROR
mul_005_ok:
LLI R7, 6 ; Identity: 0001 * 0001 = 0001
LLI R5, 1
LLI R2, 1
LLI R3, 1
MUL R4, R2, R3
JE R4, R5, mul_006_ok
mul_006_error:
HALT ERROR
mul_006_ok:
LLI R7, 7 ; Identity: 0002 * 0001 = 0002
LLI R5, 2
LLI R2, 2
LLI R3, 1
MUL R4, R2, R3
JE R4, R5, mul_007_ok
mul_007_error:
HALT ERROR
mul_007_ok:
LLI R7, 8 ; Identity: 0003 * 0001 = 0003
LLI R5, 3
LLI R2, 3
LLI R3, 1
MUL R4, R2, R3
JE R4, R5, mul_008_ok
mul_008_error:
HALT ERROR
mul_008_ok:
LLI R7, 9 ; Identity: 007F * 0001 = 007F
LLI R5, 127
LLI R2, 127
LLI R3, 1
MUL R4, R2, R3
JE R4, R5, mul_009_ok
mul_009_error:
HALT ERROR
mul_009_ok:
LLI R7, 10 ; Identity: 0080 * 0001 = 0080
LUI R5, 0x01
ADDI R5, -128
LLI R2, -128
LLI R3, 1
MUL R4, R2, R3
JE R4, R5, mul_010_ok
mul_010_error:
HALT ERROR
mul_010_ok:
LLI R7, 11 ; Identity: 00AA * 0001 = 00AA
LUI R5, 0x01
ADDI R5, -86
LLI R2, -86
LLI R3, 1
MUL R4, R2, R3
JE R4, R5, mul_011_ok
mul_011_error:
HALT ERROR
mul_011_ok:
LLI R7, 12 ; Identity: 00FF * 0001 = 00FF
LUI R5, 0x01
ADDI R5, -1
LLI R2, -1
LLI R3, 1
MUL R4, R2, R3
JE R4, R5, mul_012_ok
mul_012_error:
HALT ERROR
mul_012_ok:
LLI R7, 13 ; Identity, operands reversed: 0001 * 00FF = 00FF
LUI R5, 0x01
ADDI R5, -1
LLI R2, 1
LLI R3, -1
MUL R4, R2, R3
JE R4, R5, mul_013_ok
mul_013_error:
HALT ERROR
mul_013_ok:
LLI R7, 14 ; Single partial product: A bit 0, B bit 1: 0001 * 0002 = 0002
LLI R5, 2
LLI R2, 1
LLI R3, 2
MUL R4, R2, R3
JE R4, R5, mul_014_ok
mul_014_error:
HALT ERROR
mul_014_ok:
LLI R7, 15 ; Single partial product: A bit 0, B bit 2: 0001 * 0004 = 0004
LLI R5, 4
LLI R2, 1
LLI R3, 4
MUL R4, R2, R3
JE R4, R5, mul_015_ok
mul_015_error:
HALT ERROR
mul_015_ok:
LLI R7, 16 ; Single partial product: A bit 0, B bit 3: 0001 * 0008 = 0008
LLI R5, 8
LLI R2, 1
LLI R3, 8
MUL R4, R2, R3
JE R4, R5, mul_016_ok
mul_016_error:
HALT ERROR
mul_016_ok:
LLI R7, 17 ; Single partial product: A bit 0, B bit 4: 0001 * 0010 = 0010
LLI R5, 16
LLI R2, 1
LLI R3, 16
MUL R4, R2, R3
JE R4, R5, mul_017_ok
mul_017_error:
HALT ERROR
mul_017_ok:
LLI R7, 18 ; Single partial product: A bit 0, B bit 5: 0001 * 0020 = 0020
LLI R5, 32
LLI R2, 1
LLI R3, 32
MUL R4, R2, R3
JE R4, R5, mul_018_ok
mul_018_error:
HALT ERROR
mul_018_ok:
LLI R7, 19 ; Single partial product: A bit 0, B bit 6: 0001 * 0040 = 0040
LLI R5, 64
LLI R2, 1
LLI R3, 64
MUL R4, R2, R3
JE R4, R5, mul_019_ok
mul_019_error:
HALT ERROR
mul_019_ok:
LLI R7, 20 ; Single partial product: A bit 0, B bit 7: 0001 * 0080 = 0080
LUI R5, 0x01
ADDI R5, -128
LLI R2, 1
LLI R3, -128
MUL R4, R2, R3
JE R4, R5, mul_020_ok
mul_020_error:
HALT ERROR
mul_020_ok:
LLI R7, 21 ; Single partial product: A bit 1, B bit 1: 0002 * 0002 = 0004
LLI R5, 4
LLI R2, 2
LLI R3, 2
MUL R4, R2, R3
JE R4, R5, mul_021_ok
mul_021_error:
HALT ERROR
mul_021_ok:
LLI R7, 22 ; Single partial product: A bit 1, B bit 2: 0002 * 0004 = 0008
LLI R5, 8
LLI R2, 2
LLI R3, 4
MUL R4, R2, R3
JE R4, R5, mul_022_ok
mul_022_error:
HALT ERROR
mul_022_ok:
LLI R7, 23 ; Single partial product: A bit 1, B bit 3: 0002 * 0008 = 0010
LLI R5, 16
LLI R2, 2
LLI R3, 8
MUL R4, R2, R3
JE R4, R5, mul_023_ok
mul_023_error:
HALT ERROR
mul_023_ok:
LLI R7, 24 ; Single partial product: A bit 1, B bit 4: 0002 * 0010 = 0020
LLI R5, 32
LLI R2, 2
LLI R3, 16
MUL R4, R2, R3
JE R4, R5, mul_024_ok
mul_024_error:
HALT ERROR
mul_024_ok:
LLI R7, 25 ; Single partial product: A bit 1, B bit 5: 0002 * 0020 = 0040
LLI R5, 64
LLI R2, 2
LLI R3, 32
MUL R4, R2, R3
JE R4, R5, mul_025_ok
mul_025_error:
HALT ERROR
mul_025_ok:
LLI R7, 26 ; Single partial product: A bit 1, B bit 6: 0002 * 0040 = 0080
LUI R5, 0x01
ADDI R5, -128
LLI R2, 2
LLI R3, 64
MUL R4, R2, R3
JE R4, R5, mul_026_ok
mul_026_error:
HALT ERROR
mul_026_ok:
LLI R7, 27 ; Single partial product: A bit 1, B bit 7: 0002 * 0080 = 0100
LUI R5, 0x01
LLI R2, 2
LLI R3, -128
MUL R4, R2, R3
JE R4, R5, mul_027_ok
mul_027_error:
HALT ERROR
mul_027_ok:
LLI R7, 28 ; Single partial product: A bit 2, B bit 0: 0004 * 0001 = 0004
LLI R5, 4
LLI R2, 4
LLI R3, 1
MUL R4, R2, R3
JE R4, R5, mul_028_ok
mul_028_error:
HALT ERROR
mul_028_ok:
LLI R7, 29 ; Single partial product: A bit 2, B bit 1: 0004 * 0002 = 0008
LLI R5, 8
LLI R2, 4
LLI R3, 2
MUL R4, R2, R3
JE R4, R5, mul_029_ok
mul_029_error:
HALT ERROR
mul_029_ok:
LLI R7, 30 ; Single partial product: A bit 2, B bit 2: 0004 * 0004 = 0010
LLI R5, 16
LLI R2, 4
LLI R3, 4
MUL R4, R2, R3
JE R4, R5, mul_030_ok
mul_030_error:
HALT ERROR
mul_030_ok:
LLI R7, 31 ; Single partial product: A bit 2, B bit 3: 0004 * 0008 = 0020
LLI R5, 32
LLI R2, 4
LLI R3, 8
MUL R4, R2, R3
JE R4, R5, mul_031_ok
mul_031_error:
HALT ERROR
mul_031_ok:
LLI R7, 32 ; Single partial product: A bit 2, B bit 4: 0004 * 0010 = 0040
LLI R5, 64
LLI R2, 4
LLI R3, 16
MUL R4, R2, R3
JE R4, R5, mul_032_ok
mul_032_error:
HALT ERROR
mul_032_ok:
LLI R7, 33 ; Single partial product: A bit 2, B bit 5: 0004 * 0020 = 0080
LUI R5, 0x01
ADDI R5, -128
LLI R2, 4
LLI R3, 32
MUL R4, R2, R3
JE R4, R5, mul_033_ok
mul_033_error:
HALT ERROR
mul_033_ok:
LLI R7, 34 ; Single partial product: A bit 2, B bit 6: 0004 * 0040 = 0100
LUI R5, 0x01
LLI R2, 4
LLI R3, 64
MUL R4, R2, R3
JE R4, R5, mul_034_ok
mul_034_error:
HALT ERROR
mul_034_ok:
LLI R7, 35 ; Single partial product: A bit 2, B bit 7: 0004 * 0080 = 0200
LUI R5, 0x02
LLI R2, 4
LLI R3, -128
MUL R4, R2, R3
JE R4, R5, mul_035_ok
mul_035_error:
HALT ERROR
mul_035_ok:
LLI R7, 36 ; Single partial product: A bit 3, B bit 0: 0008 * 0001 = 0008
LLI R5, 8
LLI R2, 8
LLI R3, 1
MUL R4, R2, R3
JE R4, R5, mul_036_ok
mul_036_error:
HALT ERROR
mul_036_ok:
LLI R7, 37 ; Single partial product: A bit 3, B bit 1: 0008 * 0002 = 0010
LLI R5, 16
LLI R2, 8
LLI R3, 2
MUL R4, R2, R3
JE R4, R5, mul_037_ok
mul_037_error:
HALT ERROR
mul_037_ok:
LLI R7, 38 ; Single partial product: A bit 3, B bit 2: 0008 * 0004 = 0020
LLI R5, 32
LLI R2, 8
LLI R3, 4
MUL R4, R2, R3
JE R4, R5, mul_038_ok
mul_038_error:
HALT ERROR
mul_038_ok:
LLI R7, 39 ; Single partial product: A bit 3, B bit 3: 0008 * 0008 = 0040
LLI R5, 64
LLI R2, 8
LLI R3, 8
MUL R4, R2, R3
JE R4, R5, mul_039_ok
mul_039_error:
HALT ERROR
mul_039_ok:
LLI R7, 40 ; Single partial product: A bit 3, B bit 4: 0008 * 0010 = 0080
LUI R5, 0x01
ADDI R5, -128
LLI R2, 8
LLI R3, 16
MUL R4, R2, R3
JE R4, R5, mul_040_ok
mul_040_error:
HALT ERROR
mul_040_ok:
LLI R7, 41 ; Single partial product: A bit 3, B bit 5: 0008 * 0020 = 0100
LUI R5, 0x01
LLI R2, 8
LLI R3, 32
MUL R4, R2, R3
JE R4, R5, mul_041_ok
mul_041_error:
HALT ERROR
mul_041_ok:
LLI R7, 42 ; Single partial product: A bit 3, B bit 6: 0008 * 0040 = 0200
LUI R5, 0x02
LLI R2, 8
LLI R3, 64
MUL R4, R2, R3
JE R4, R5, mul_042_ok
mul_042_error:
HALT ERROR
mul_042_ok:
LLI R7, 43 ; Single partial product: A bit 3, B bit 7: 0008 * 0080 = 0400
LUI R5, 0x04
LLI R2, 8
LLI R3, -128
MUL R4, R2, R3
JE R4, R5, mul_043_ok
mul_043_error:
HALT ERROR
mul_043_ok:
LLI R7, 44 ; Single partial product: A bit 4, B bit 0: 0010 * 0001 = 0010
LLI R5, 16
LLI R2, 16
LLI R3, 1
MUL R4, R2, R3
JE R4, R5, mul_044_ok
mul_044_error:
HALT ERROR
mul_044_ok:
LLI R7, 45 ; Single partial product: A bit 4, B bit 1: 0010 * 0002 = 0020
LLI R5, 32
LLI R2, 16
LLI R3, 2
MUL R4, R2, R3
JE R4, R5, mul_045_ok
mul_045_error:
HALT ERROR
mul_045_ok:
LLI R7, 46 ; Single partial product: A bit 4, B bit 2: 0010 * 0004 = 0040
LLI R5, 64
LLI R2, 16
LLI R3, 4
MUL R4, R2, R3
JE R4, R5, mul_046_ok
mul_046_error:
HALT ERROR
mul_046_ok:
LLI R7, 47 ; Single partial product: A bit 4, B bit 3: 0010 * 0008 = 0080
LUI R5, 0x01
ADDI R5, -128
LLI R2, 16
LLI R3, 8
MUL R4, R2, R3
JE R4, R5, mul_047_ok
mul_047_error:
HALT ERROR
mul_047_ok:
LLI R7, 48 ; Single partial product: A bit 4, B bit 4: 0010 * 0010 = 0100
LUI R5, 0x01
LLI R2, 16
LLI R3, 16
MUL R4, R2, R3
JE R4, R5, mul_048_ok
mul_048_error:
HALT ERROR
mul_048_ok:
LLI R7, 49 ; Single partial product: A bit 4, B bit 5: 0010 * 0020 = 0200
LUI R5, 0x02
LLI R2, 16
LLI R3, 32
MUL R4, R2, R3
JE R4, R5, mul_049_ok
mul_049_error:
HALT ERROR
mul_049_ok:
LLI R7, 50 ; Single partial product: A bit 4, B bit 6: 0010 * 0040 = 0400
LUI R5, 0x04
LLI R2, 16
LLI R3, 64
MUL R4, R2, R3
JE R4, R5, mul_050_ok
mul_050_error:
HALT ERROR
mul_050_ok:
LLI R7, 51 ; Single partial product: A bit 4, B bit 7: 0010 * 0080 = 0800
LUI R5, 0x08
LLI R2, 16
LLI R3, -128
MUL R4, R2, R3
JE R4, R5, mul_051_ok
mul_051_error:
HALT ERROR
mul_051_ok:
LLI R7, 52 ; Single partial product: A bit 5, B bit 0: 0020 * 0001 = 0020
LLI R5, 32
LLI R2, 32
LLI R3, 1
MUL R4, R2, R3
JE R4, R5, mul_052_ok
mul_052_error:
HALT ERROR
mul_052_ok:
LLI R7, 53 ; Single partial product: A bit 5, B bit 1: 0020 * 0002 = 0040
LLI R5, 64
LLI R2, 32
LLI R3, 2
MUL R4, R2, R3
JE R4, R5, mul_053_ok
mul_053_error:
HALT ERROR
mul_053_ok:
LLI R7, 54 ; Single partial product: A bit 5, B bit 2: 0020 * 0004 = 0080
LUI R5, 0x01
ADDI R5, -128
LLI R2, 32
LLI R3, 4
MUL R4, R2, R3
JE R4, R5, mul_054_ok
mul_054_error:
HALT ERROR
mul_054_ok:
LLI R7, 55 ; Single partial product: A bit 5, B bit 3: 0020 * 0008 = 0100
LUI R5, 0x01
LLI R2, 32
LLI R3, 8
MUL R4, R2, R3
JE R4, R5, mul_055_ok
mul_055_error:
HALT ERROR
mul_055_ok:
LLI R7, 56 ; Single partial product: A bit 5, B bit 4: 0020 * 0010 = 0200
LUI R5, 0x02
LLI R2, 32
LLI R3, 16
MUL R4, R2, R3
JE R4, R5, mul_056_ok
mul_056_error:
HALT ERROR
mul_056_ok:
LLI R7, 57 ; Single partial product: A bit 5, B bit 5: 0020 * 0020 = 0400
LUI R5, 0x04
LLI R2, 32
LLI R3, 32
MUL R4, R2, R3
JE R4, R5, mul_057_ok
mul_057_error:
HALT ERROR
mul_057_ok:
LLI R7, 58 ; Single partial product: A bit 5, B bit 6: 0020 * 0040 = 0800
LUI R5, 0x08
LLI R2, 32
LLI R3, 64
MUL R4, R2, R3
JE R4, R5, mul_058_ok
mul_058_error:
HALT ERROR
mul_058_ok:
LLI R7, 59 ; Single partial product: A bit 5, B bit 7: 0020 * 0080 = 1000
LUI R5, 0x10
LLI R2, 32
LLI R3, -128
MUL R4, R2, R3
JE R4, R5, mul_059_ok
mul_059_error:
HALT ERROR
mul_059_ok:
LLI R7, 60 ; Single partial product: A bit 6, B bit 0: 0040 * 0001 = 0040
LLI R5, 64
LLI R2, 64
LLI R3, 1
MUL R4, R2, R3
JE R4, R5, mul_060_ok
mul_060_error:
HALT ERROR
mul_060_ok:
LLI R7, 61 ; Single partial product: A bit 6, B bit 1: 0040 * 0002 = 0080
LUI R5, 0x01
ADDI R5, -128
LLI R2, 64
LLI R3, 2
MUL R4, R2, R3
JE R4, R5, mul_061_ok
mul_061_error:
HALT ERROR
mul_061_ok:
LLI R7, 62 ; Single partial product: A bit 6, B bit 2: 0040 * 0004 = 0100
LUI R5, 0x01
LLI R2, 64
LLI R3, 4
MUL R4, R2, R3
JE R4, R5, mul_062_ok
mul_062_error:
HALT ERROR
mul_062_ok:
LLI R7, 63 ; Single partial product: A bit 6, B bit 3: 0040 * 0008 = 0200
LUI R5, 0x02
LLI R2, 64
LLI R3, 8
MUL R4, R2, R3
JE R4, R5, mul_063_ok
mul_063_error:
HALT ERROR
mul_063_ok:
LLI R7, 64 ; Single partial product: A bit 6, B bit 4: 0040 * 0010 = 0400
LUI R5, 0x04
LLI R2, 64
LLI R3, 16
MUL R4, R2, R3
JE R4, R5, mul_064_ok
mul_064_error:
HALT ERROR
mul_064_ok:
LLI R7, 65 ; Single partial product: A bit 6, B bit 5: 0040 * 0020 = 0800
LUI R5, 0x08
LLI R2, 64
LLI R3, 32
MUL R4, R2, R3
JE R4, R5, mul_065_ok
mul_065_error:
HALT ERROR
mul_065_ok:
LLI R7, 66 ; Single partial product: A bit 6, B bit 6: 0040 * 0040 = 1000
LUI R5, 0x10
LLI R2, 64
LLI R3, 64
MUL R4, R2, R3
JE R4, R5, mul_066_ok
mul_066_error:
HALT ERROR
mul_066_ok:
LLI R7, 67 ; Single partial product: A bit 6, B bit 7: 0040 * 0080 = 2000
LUI R5, 0x20
LLI R2, 64
LLI R3, -128
MUL R4, R2, R3
JE R4, R5, mul_067_ok
mul_067_error:
HALT ERROR
mul_067_ok:
LLI R7, 68 ; Single partial product: A bit 7, B bit 1: 0080 * 0002 = 0100
LUI R5, 0x01
LLI R2, -128
LLI R3, 2
MUL R4, R2, R3
JE R4, R5, mul_068_ok
mul_068_error:
HALT ERROR
mul_068_ok:
LLI R7, 69 ; Single partial product: A bit 7, B bit 2: 0080 * 0004 = 0200
LUI R5, 0x02
LLI R2, -128
LLI R3, 4
MUL R4, R2, R3
JE R4, R5, mul_069_ok
mul_069_error:
HALT ERROR
mul_069_ok:
LLI R7, 70 ; Single partial product: A bit 7, B bit 3: 0080 * 0008 = 0400
LUI R5, 0x04
LLI R2, -128
LLI R3, 8
MUL R4, R2, R3
JE R4, R5, mul_070_ok
mul_070_error:
HALT ERROR
mul_070_ok:
LLI R7, 71 ; Single partial product: A bit 7, B bit 4: 0080 * 0010 = 0800
LUI R5, 0x08
LLI R2, -128
LLI R3, 16
MUL R4, R2, R3
JE R4, R5, mul_071_ok
mul_071_error:
HALT ERROR
mul_071_ok:
LLI R7, 72 ; Single partial product: A bit 7, B bit 5: 0080 * 0020 = 1000
LUI R5, 0x10
LLI R2, -128
LLI R3, 32
MUL R4, R2, R3
JE R4, R5, mul_072_ok
mul_072_error:
HALT ERROR
mul_072_ok:
LLI R7, 73 ; Single partial product: A bit 7, B bit 6: 0080 * 0040 = 2000
LUI R5, 0x20
LLI R2, -128
LLI R3, 64
MUL R4, R2, R3
JE R4, R5, mul_073_ok
mul_073_error:
HALT ERROR
mul_073_ok:
LLI R7, 74 ; Single partial product: A bit 7, B bit 7: 0080 * 0080 = 4000
LUI R5, 0x40
LLI R2, -128
LLI R3, -128
MUL R4, R2, R3
JE R4, R5, mul_074_ok
mul_074_error:
HALT ERROR
mul_074_ok:
LLI R7, 75 ; Carry chains: consecutive set bits: 0003 * 0003 = 0009
LLI R5, 9
LLI R2, 3
LLI R3, 3
MUL R4, R2, R3
JE R4, R5, mul_075_ok
mul_075_error:
HALT ERROR
mul_075_ok:
LLI R7, 76 ; Carry chains: consecutive set bits: 0007 * 0007 = 0031
LLI R5, 49
LLI R2, 7
LLI R3, 7
MUL R4, R2, R3
JE R4, R5, mul_076_ok
mul_076_error:
HALT ERROR
mul_076_ok:
LLI R7, 77 ; Carry chains: consecutive set bits: 000F * 000F = 00E1
LUI R5, 0x01
ADDI R5, -31
LLI R2, 15
LLI R3, 15
MUL R4, R2, R3
JE R4, R5, mul_077_ok
mul_077_error:
HALT ERROR
mul_077_ok:
LLI R7, 78 ; Carry chains: consecutive set bits: 001F * 001F = 03C1
LUI R5, 0x04
ADDI R5, -63
LLI R2, 31
LLI R3, 31
MUL R4, R2, R3
JE R4, R5, mul_078_ok
mul_078_error:
HALT ERROR
mul_078_ok:
LLI R7, 79 ; Carry chains: consecutive set bits: 003F * 003F = 0F81
LUI R5, 0x10
ADDI R5, -127
LLI R2, 63
LLI R3, 63
MUL R4, R2, R3
JE R4, R5, mul_079_ok
mul_079_error:
HALT ERROR
mul_079_ok:
LLI R7, 80 ; Carry chains: consecutive set bits: 007F * 007F = 3F01
LUI R5, 0x3F
ADDI R5, 1
LLI R2, 127
LLI R3, 127
MUL R4, R2, R3
JE R4, R5, mul_080_ok
mul_080_error:
HALT ERROR
mul_080_ok:
LLI R7, 81 ; Carry chains: consecutive set bits: 00FF * 00FF = FE01
LUI R5, 0xFE
ADDI R5, 1
LLI R2, -1
LLI R3, -1
MUL R4, R2, R3
JE R4, R5, mul_081_ok
mul_081_error:
HALT ERROR
mul_081_ok:
LLI R7, 82 ; Mixed bits / disabled partial-product layers: 00FE * 00FD = FB06
LUI R5, 0xFB
ADDI R5, 6
LLI R2, -2
LLI R3, -3
MUL R4, R2, R3
JE R4, R5, mul_082_ok
mul_082_error:
HALT ERROR
mul_082_ok:
LLI R7, 83 ; Mixed bits / disabled partial-product layers: 00FD * 00FE = FB06
LUI R5, 0xFB
ADDI R5, 6
LLI R2, -3
LLI R3, -2
MUL R4, R2, R3
JE R4, R5, mul_083_ok
mul_083_error:
HALT ERROR
mul_083_ok:
LLI R7, 84 ; Mixed bits / disabled partial-product layers: 00FF * 00FE = FD02
LUI R5, 0xFD
ADDI R5, 2
LLI R2, -1
LLI R3, -2
MUL R4, R2, R3
JE R4, R5, mul_084_ok
mul_084_error:
HALT ERROR
mul_084_ok:
LLI R7, 85 ; Mixed bits / disabled partial-product layers: 00FE * 00FF = FD02
LUI R5, 0xFD
ADDI R5, 2
LLI R2, -2
LLI R3, -1
MUL R4, R2, R3
JE R4, R5, mul_085_ok
mul_085_error:
HALT ERROR
mul_085_ok:
LLI R7, 86 ; Mixed bits / disabled partial-product layers: 00AA * 0055 = 3872
LUI R5, 0x38
ADDI R5, 114
LLI R2, -86
LLI R3, 85
MUL R4, R2, R3
JE R4, R5, mul_086_ok
mul_086_error:
HALT ERROR
mul_086_ok:
LLI R7, 87 ; Mixed bits / disabled partial-product layers: 0055 * 00AA = 3872
LUI R5, 0x38
ADDI R5, 114
LLI R2, 85
LLI R3, -86
MUL R4, R2, R3
JE R4, R5, mul_087_ok
mul_087_error:
HALT ERROR
mul_087_ok:
LLI R7, 88 ; Mixed bits / disabled partial-product layers: 00AA * 00AA = 70E4
LUI R5, 0x71
ADDI R5, -28
LLI R2, -86
LLI R3, -86
MUL R4, R2, R3
JE R4, R5, mul_088_ok
mul_088_error:
HALT ERROR
mul_088_ok:
LLI R7, 89 ; Mixed bits / disabled partial-product layers: 0055 * 0055 = 1C39
LUI R5, 0x1C
ADDI R5, 57
LLI R2, 85
LLI R3, 85
MUL R4, R2, R3
JE R4, R5, mul_089_ok
mul_089_error:
HALT ERROR
mul_089_ok:
LLI R7, 90 ; Mixed bits / disabled partial-product layers: 0081 * 0081 = 4101
LUI R5, 0x41
ADDI R5, 1
LLI R2, -127
LLI R3, -127
MUL R4, R2, R3
JE R4, R5, mul_090_ok
mul_090_error:
HALT ERROR
mul_090_ok:
LLI R7, 91 ; Mixed bits / disabled partial-product layers: 0080 * 00FF = 7F80
LUI R5, 0x80
ADDI R5, -128
LLI R2, -128
LLI R3, -1
MUL R4, R2, R3
JE R4, R5, mul_091_ok
mul_091_error:
HALT ERROR
mul_091_ok:
LLI R7, 92 ; Mixed bits / disabled partial-product layers: 00FF * 0080 = 7F80
LUI R5, 0x80
ADDI R5, -128
LLI R2, -1
LLI R3, -128
MUL R4, R2, R3
JE R4, R5, mul_092_ok
mul_092_error:
HALT ERROR
mul_092_ok:
LLI R7, 93 ; Mixed bits / disabled partial-product layers: 00F0 * 000F = 0E10
LUI R5, 0x0E
ADDI R5, 16
LLI R2, -16
LLI R3, 15
MUL R4, R2, R3
JE R4, R5, mul_093_ok
mul_093_error:
HALT ERROR
mul_093_ok:
LLI R7, 94 ; Mixed bits / disabled partial-product layers: 000F * 00F0 = 0E10
LUI R5, 0x0E
ADDI R5, 16
LLI R2, 15
LLI R3, -16
MUL R4, R2, R3
JE R4, R5, mul_094_ok
mul_094_error:
HALT ERROR
mul_094_ok:
LLI R7, 95 ; Upper bytes must be ignored: 0002 * 0003 = 0006
LLI R5, 6
LUI R2, 0xFF
ADDI R2, 2
LUI R3, 0x12
ADDI R3, 3
MUL R4, R2, R3
JE R4, R5, mul_095_ok
mul_095_error:
HALT ERROR
mul_095_ok:
LLI R7, 96 ; Upper bytes must be ignored: 00FE * 00FD = FB06
LUI R5, 0xFB
ADDI R5, 6
LUI R2, 0xAC
ADDI R2, -2
LUI R3, 0x13
ADDI R3, -3
MUL R4, R2, R3
JE R4, R5, mul_096_ok
mul_096_error:
HALT ERROR
mul_096_ok:
LLI R7, 97 ; Upper bytes must be ignored: 0000 * 00FF = 0000
LLI R5, 0
LUI R2, 0xFF
LLI R3, -1
MUL R4, R2, R3
JE R4, R5, mul_097_ok
mul_097_error:
HALT ERROR
mul_097_ok:
LLI R7, 98 ; Upper bytes must be ignored: 00FF * 0001 = 00FF
LUI R5, 0x01
ADDI R5, -1
LLI R2, -1
LUI R3, 0xAB
ADDI R3, 1
MUL R4, R2, R3
JE R4, R5, mul_098_ok
mul_098_error:
HALT ERROR
mul_098_ok:
LLI R7, 99 ; Destination aliases source A: 00FE * 00FD = FB06
LUI R5, 0xFB
ADDI R5, 6
LLI R2, -2
LLI R3, -3
ADD R4, R2, ZERO
MUL R4, R4, R3
JE R4, R5, mul_099_ok
mul_099_error:
HALT ERROR
mul_099_ok:
LLI R7, 100 ; Destination aliases source B: 00FE * 00FD = FB06
LUI R5, 0xFB
ADDI R5, 6
LLI R2, -2
LLI R3, -3
ADD R4, R3, ZERO
MUL R4, R2, R4
JE R4, R5, mul_100_ok
mul_100_error:
HALT ERROR
mul_100_ok:
LLI R7, 0
mul_pass:
HALT PASS
