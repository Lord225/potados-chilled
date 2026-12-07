#include <stdint.h>

int main(void) {
    // This input has 198 terms, including the starting value and the final 1.
    // Volatile stores make the full sequence visible in RAM.
    volatile uint16_t sequence[198];
    const uint16_t start = 57048u;
    const int term_count = sizeof(sequence) / sizeof(sequence[0]);
    uint16_t value = start;

    for (int step = 0; step < term_count; ++step) {
        sequence[step] = value;
        if (value == 1u) {
            return step; // This input reaches 1 after 197 steps.
        }

        if (value % 2u == 0u) {
            value = value / 2u;
        } else {
            value = 3u * value + 1u;
        }
    }

    return -1; // The sequence did not reach 1 within the buffer.
}
