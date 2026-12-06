#include "potados.h"

volatile potados_u16 input = 0x8001;
volatile potados_u16 amount = 3;

potados_u16 main(void) {
    potados_u16 value = input;
    potados_u16 shift_count = amount;
    potados_u16 left_shift = value << shift_count;
    potados_u16 logical_right = value >> shift_count;
    potados_i16 arithmetic_right = (potados_i16)value >> shift_count;

    // Combine all three results into one return value.
    return (potados_u16)(left_shift ^ logical_right ^ arithmetic_right);
}
