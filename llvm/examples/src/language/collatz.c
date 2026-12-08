#include <stdint.h>
#define PORT(n) (*(volatile uint16_t *)(n))

void int_to_string(int n, char out[7]) {
    char *p = out;

    if (n < 0)
        *p++ = '-';
    else
        n = -n;

    char *first = p;
    do {
        *p++ = '0' - (n % 10);
        n /= 10;
    } while (n != 0);
    *p = '\0';

    for (--p; first < p; ++first, --p) {
        char tmp = *first;
        *first = *p;
        *p = tmp;
    }
}

// Plot 16 bits per term, most significant bit on the left. Fill each
// column from top to bottom; start a fresh page after 128 terms.
static void plot(uint16_t step, uint16_t value) {
    if ((step & 127) == 0) PORT(0x0E) = 2;

    uint16_t mask = 0;
    for (int bit = 0; bit < 16; ++bit) {
        mask = (mask << 1) | (value & 1);
        value >>= 1;
    }
    uint16_t bank = 0x11 + ((step >> 5) & 3);
    PORT(0x0D) = step & 31;
    PORT(bank) = mask;
    PORT(0x0E) = 1;  // Draw the selected pixels.
    PORT(bank) = 0;
    PORT(0x0E) = 4;  // Show this term.
}

static void show_steps(uint16_t steps) {
    volatile uint16_t *ascii = (volatile uint16_t *)0x20;
    char label[32] = "Steps:          ";
    int_to_string(steps, label + 7);
    for (int i = 0; i < 32; ++i) {
        ascii[i] = label[i];
    }
}

int main(void) {
    uint16_t value = 57048;
    for (uint16_t step = 0; step < 198; ++step) {
        plot(step, value);
        if (value == 1) {
            show_steps(step);
            return step;
        }
        value = (value & 1) ? 3 * value + 1 : value >> 1;
    }
    return -1;
}
