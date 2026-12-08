#include <stdint.h>

__attribute__((noinline)) static uint16_t fibonacci(uint16_t n) {
    if (n < 2) {
        return n;
    }
    return fibonacci(n - 1) + fibonacci(n - 2);
}

__attribute__((noinline)) static uint16_t factorial(uint16_t n) {
    if (n < 2) {
        return 1;
    }
    return n * factorial(n - 1);
}

volatile uint16_t input = 6;

uint16_t main(void) {
    uint16_t fibonacci_result = fibonacci(input);
    uint16_t factorial_result = factorial(input);
    return fibonacci_result + factorial_result;
}
