// Draw one wireframe cube with integer line drawing and paired row masks.
#include <stdint.h>

#define PORT(n) (*(volatile uint16_t *)(n))
#define SCREEN_X PORT(0x0C)
#define SCREEN_COMMAND PORT(0x0E)
#define Y_MASK_LOW PORT(0x0F)
#define Y_MASK_HIGH PORT(0x10)

enum { DRAW = 1, CLEAR = 2, FLUSH = 4 };

// Measure X from the left and convert it when writing to the screen.
// Each edge of the top face has a matching edge 16 rows below it.
static void draw_edge_pair(int x, int y, int end_x, int end_y) {
    int dx = end_x > x ? end_x - x : x - end_x;
    int dy = end_y > y ? y - end_y : end_y - y;
    int step_x = x < end_x ? 1 : -1;
    int step_y = y < end_y ? 1 : -1;
    int error = dx + dy;

    for (;;) {
        uint16_t row = 1u << y;
        SCREEN_X = 63 - x;
        Y_MASK_LOW = row;
        Y_MASK_HIGH = row;
        SCREEN_COMMAND = DRAW;
        if (x == end_x && y == end_y) break;

        int twice_error = 2 * error;
        if (twice_error >= dy) {
            error += dy;
            x += step_x;
        }
        if (twice_error <= dx) {
            error += dx;
            y += step_y;
        }
    }
}

static void draw_side(int x, int y, int next_x, int next_y) {
    // Join the two faces with a vertical line at this corner.
    SCREEN_X = 63 - x;
    Y_MASK_LOW = 0xFFFFu << y;
    Y_MASK_HIGH = (2u << y) - 1u;
    SCREEN_COMMAND = DRAW;
    draw_edge_pair(x, y, next_x, next_y);
}

int main(void) {
    // Projected corners of the first frame of cube.c, rounded to pixels.
    SCREEN_COMMAND = CLEAR;
    draw_side(37, 14, 45, 5);
    draw_side(45, 5, 27, 2);
    draw_side(27, 2, 19, 11);
    draw_side(19, 11, 37, 14);
    SCREEN_COMMAND = FLUSH;
    return 0;
}
