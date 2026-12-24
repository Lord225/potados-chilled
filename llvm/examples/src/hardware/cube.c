// Rotate a wireframe cube using the FPU. Use Unlimited in the emulator.
#include <stdint.h>

#define PORT(n) (*(volatile uint16_t *)(n))
#define SCREEN_X PORT(0x0C)
#define SCREEN_COMMAND PORT(0x0E)
#define Y_MASK_LOW PORT(0x0F)
#define Y_MASK_HIGH PORT(0x10)

enum { DRAW = 1, CLEAR = 2, FLUSH = 4 };

static const float sine_quarter[9] = {
    0.0f,
    0.19509f,
    0.38268f,
    0.55557f,
    0.70711f,
    0.83147f,
    0.92388f,
    0.98079f,
    1.0f,
};

static float sine(unsigned phase) {
    unsigned i = phase & 15;
    float value = sine_quarter[i <= 8 ? i : 16 - i];
    return phase & 16 ? -value : value;
}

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

int main(void) {
    unsigned phase = 2;
    for (;;) {
        SCREEN_COMMAND = CLEAR;
        float corner_x = 14.0f * sine(phase);
        float corner_z = 14.0f * sine(phase + 8);
        int x = (int)(32.5f + corner_x);
        int y = (int)(8.5f + 0.5f * corner_z);
        for (int side = 0; side < 4; ++side) {
            // Select the whole upright from row y through row y + 16.
            SCREEN_X = 63 - x;
            Y_MASK_LOW = 0xFFFFu << y;
            Y_MASK_HIGH = (2u << y) - 1u;
            SCREEN_COMMAND = DRAW;

            // Adjacent corners are a quarter turn apart: (x, z) becomes (z, -x).
            float previous_x = corner_x;
            corner_x = corner_z;
            corner_z = -previous_x;
            int next_x = (int)(32.5f + corner_x);
            int next_y = (int)(8.5f + 0.5f * corner_z);
            draw_edge_pair(x, y, next_x, next_y);
            x = next_x;
            y = next_y;
        }
        SCREEN_COMMAND = FLUSH;
        phase = (phase + 1) & 31;
    }
}
