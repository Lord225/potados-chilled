#include "potados.h"

volatile potados_u32 input = 0x12345678UL;
volatile potados_u16 divisor = 257;
volatile potados_u64 wide_input = 0x1020304050607080ULL;

potados_u16 main(void) {
    potados_u32 value = input;
    potados_u64 wide_value = wide_input;
    potados_u32 quotient = value / divisor;
    potados_u32 remainder = value % divisor;
    potados_u64 high_bits = wide_value >> 44;

    // Return the low 16 bits of the combined results.
    return (potados_u16)(quotient ^ remainder ^ high_bits);
}
