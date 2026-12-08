#include <stdint.h>

volatile uint16_t input = 0x8001;
volatile uint16_t amount = 3;

uint16_t main(void) {
    uint16_t value = input;
    uint16_t shift_count = amount;
    uint16_t left_shift = value << shift_count;
    uint16_t logical_right = value >> shift_count;
    int16_t arithmetic_right = (int16_t)value >> shift_count;

    // Combine all three results into one return value.
    return (uint16_t)(left_shift ^ logical_right ^ arithmetic_right);
}
