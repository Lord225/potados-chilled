#include "potados.h"

volatile potados_u16 dividend = 65535;
volatile potados_u16 divisor = 257;
volatile potados_i16 signed_dividend = -12345;
volatile potados_i16 signed_divisor = 37;

potados_u16 main(void) {
    potados_u16 unsigned_dividend = dividend;
    potados_u16 unsigned_divisor = divisor;
    potados_i16 signed_dividend_value = signed_dividend;
    potados_i16 signed_divisor_value = signed_divisor;

    potados_u16 quotient = unsigned_dividend / unsigned_divisor;
    potados_u16 remainder = unsigned_dividend % unsigned_divisor;
    potados_i16 signed_quotient = signed_dividend_value / signed_divisor_value;
    potados_i16 signed_remainder = signed_dividend_value % signed_divisor_value;
    return (potados_u16)(quotient + remainder + signed_quotient + signed_remainder);
}
