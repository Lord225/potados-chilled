#include <stdint.h>

#define PORT(n) (*(volatile uint16_t *)(n))

#define ASCII(i) PORT(0x20 + (i))
#define SCREEN_Y PORT(0x0D)
#define COMMAND PORT(0x0E)
#define X_MASK(bank) PORT(0x11 + (bank))

enum { DRAW = 1, CLEAR = 2, FLUSH = 4 };

// Center a 32-pixel cat on the 64-pixel screen. Each pair holds the
// right and left halves of one row, with the rightmost pixel in bit 0.
static const uint16_t cat[32][2] = {
    {0x0010, 0x0200},
    {0x0028, 0x0500},
    {0x0048, 0x0900},
    {0x0084, 0x0880},
    {0x0104, 0x0880},
    {0x0204, 0x1047},
    {0xC204, 0x1024},
    {0x2404, 0x1014},
    {0x1404, 0x100A},
    {0x0804, 0x101E},
    {0x0004, 0x1010},
    {0x0004, 0x100F},
    {0x0004, 0x1000},
    {0x0004, 0x1000},
    {0x0004, 0x1000},
    {0x3F88, 0x11FC},
    {0x1C90, 0x0938},
    {0x1CBC, 0x3D38},
    {0x1C04, 0x2038},
    {0x1C08, 0x1038},
    {0x8010, 0x0803},
    {0x0290, 0x0940},
    {0x2508, 0x1289},
    {0xC008, 0x1006},
    {0x01F8, 0x1F00},
    {0x0600, 0x01C0},
    {0x0800, 0x0078},
    {0x0400, 0x0010},
    {0x0200, 0x0010},
    {0x0100, 0x0010},
    {0x0100, 0x0010},
    {0x0080, 0x0010},
};

int main(void) {
    const char hello_world[] = "Hello World";

    for (unsigned i = 0; i < sizeof(hello_world); ++i) {
        ASCII(i) = hello_world[i];
    }

    COMMAND = CLEAR;
    X_MASK(0) = 0;
    X_MASK(3) = 0;
    for (unsigned y = 0; y < 32; ++y) {
        SCREEN_Y = y;
        X_MASK(1) = cat[y][0];
        X_MASK(2) = cat[y][1];
        COMMAND = DRAW;
        COMMAND = FLUSH;
    }
    return 0;
}
