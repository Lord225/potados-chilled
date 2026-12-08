#include <stdint.h>

volatile uint32_t input = 0x12345678UL;
volatile uint16_t divisor = 257;
volatile uint64_t wide_input = 0x1020304050607080ULL;

uint16_t main(void) {
    uint32_t value = input;
    uint64_t wide_value = wide_input;
    uint32_t quotient = value / divisor;
    uint32_t remainder = value % divisor;
    uint64_t high_bits = wide_value >> 44;

    // Return the low 16 bits of the combined results.
    return (uint16_t)(quotient ^ remainder ^ high_bits);
}
