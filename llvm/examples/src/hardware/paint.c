#include <stdint.h>
#define PORT(n) (*(volatile uint16_t *)(n))

int main(void) {
    uint16_t x = 32, y = 16;

    for (;;) {
        PORT(0x0C) = x;
        PORT(0x0D) = y;
        PORT(0x0E) = 1;  // Draw the pixel without erasing the trail.
        PORT(0x0E) = 4;  // Flush to the visible screen.

        uint16_t pad;
        do { pad = PORT(0x05); } while (!pad);
        if (pad & 1) y = (y - 1) & 31;  // Up
        if (pad & 2) y = (y + 1) & 31;  // Down
        if (pad & 4) x = (x - 1) & 63;  // Left
        if (pad & 8) x = (x + 1) & 63;  // Right
    }
}
