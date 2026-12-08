#include <stdint.h>

// Keep the input in RAM so the example demonstrates multiplication at runtime.
volatile uint16_t input = 7;

uint16_t main(void) {
    return input * 6;
}
