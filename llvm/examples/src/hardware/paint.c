// Focus the screen and hold an arrow key to draw. The cursor wraps at the edges.
#include <stdint.h>

#define PORT(n) (*(volatile uint16_t *)(n))
#define PAD PORT(0x05)
#define SCREEN_X PORT(0x0C)
#define SCREEN_Y PORT(0x0D)
#define COMMAND PORT(0x0E)

enum { UP = 1, DOWN = 2, LEFT = 4, RIGHT = 8 };
enum { DRAW = 1, FLUSH = 4 };

int main(void) {
    unsigned x = 32, y = 16;
    for (;;) {
        SCREEN_X = 63 - x;  // Screen columns count from the right.
        SCREEN_Y = y;
        COMMAND = DRAW;
        COMMAND = FLUSH;

        unsigned keys;
        do {
            keys = PAD;
        } while (!keys);

        if (keys & UP)    y = (y - 1) % 32;
        if (keys & DOWN)  y = (y + 1) % 32;
        if (keys & LEFT)  x = (x - 1) % 64;
        if (keys & RIGHT) x = (x + 1) % 64;
    }
}
