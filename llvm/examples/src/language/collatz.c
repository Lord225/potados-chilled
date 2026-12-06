#include <stdint.h>

enum { START = 57048u, TERM_COUNT = 198 };

// 57048 takes 197 steps to reach 1, all within unsigned 16-bit range.
volatile uint16_t sequence[TERM_COUNT];

int main(void) {
    uint16_t n = START;

    for (int step = 0; step < TERM_COUNT; ++step) {
        sequence[step] = n;
        if (n == 1) {
            return step;
        }
        n = n % 2u == 0 ? n / 2u : 3u * n + 1u;
    }

    return -1; // The sequence did not reach 1 within the buffer.
}
