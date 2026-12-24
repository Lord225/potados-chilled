#include <stdint.h>

int main(void) {
    // Keep each swap visible in RAM when compiling with optimizations.
    volatile int16_t values[] = {7, 3, 5, 1, 9, 2};
    const int count = sizeof(values) / sizeof(values[0]);

    // Each pass moves the largest unsorted value to the end of the range.
    for (int end = count - 1; end > 0; --end) {
        for (int i = 0; i < end; ++i) {
            if (values[i] > values[i + 1]) {
                int16_t left = values[i];
                values[i] = values[i + 1];
                values[i + 1] = left;
            }
        }
    }

    return values[0]; // 1
}
