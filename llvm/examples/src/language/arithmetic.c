#include <stdint.h>

volatile uint16_t left = 0x1234;
volatile uint16_t right = 0x0103;

uint16_t main(void) {
    uint16_t left_value = left;
    uint16_t right_value = right;

    // C multiplication uses the full 16-bit operands.
    uint16_t product = left_value * right_value;
    uint16_t shifted_left = left_value << 3;
    uint16_t shifted_right = right_value >> 1;
    return product + shifted_left - shifted_right;
}
