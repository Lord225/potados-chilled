#include "potados.h"

volatile potados_u16 left = 0x1234;
volatile potados_u16 right = 0x0103;

potados_u16 main(void) {
    potados_u16 left_value = left;
    potados_u16 right_value = right;

    // C multiplication uses the full 16-bit operands.
    potados_u16 product = left_value * right_value;
    potados_u16 shifted_left = left_value << 3;
    potados_u16 shifted_right = right_value >> 1;
    return product + shifted_left - shifted_right;
}
