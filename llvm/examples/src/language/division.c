#include <stdint.h>

volatile uint16_t dividend = 65535;
volatile uint16_t divisor = 257;
volatile int16_t signed_dividend = -12345;
volatile int16_t signed_divisor = 37;

uint16_t main(void) {
    uint16_t unsigned_dividend = dividend;
    uint16_t unsigned_divisor = divisor;
    int16_t signed_dividend_value = signed_dividend;
    int16_t signed_divisor_value = signed_divisor;

    uint16_t quotient = unsigned_dividend / unsigned_divisor;
    uint16_t remainder = unsigned_dividend % unsigned_divisor;
    int16_t signed_quotient = signed_dividend_value / signed_divisor_value;
    int16_t signed_remainder = signed_dividend_value % signed_divisor_value;
    return (uint16_t)(quotient + remainder + signed_quotient + signed_remainder);
}
