// Build with -Oz. Set frame_limit to 0 for continuous rotation or 1 for a still.
#include <stdint.h>

#define PORT(n) (*(volatile uint16_t *)(n))
#define SCREEN_X PORT(0x0C)
#define Y_MASK_LOW PORT(0x0F)
#define Y_MASK_HIGH PORT(0x10)
#define SCREEN_COMMAND PORT(0x0E)

enum { DRAW = 1, CLEAR = 2, FLUSH = 4 };

volatile unsigned frame_limit = 1;

typedef struct { int x, y, z; } Vertex;
typedef struct { int x, y; } Point;

static const Vertex corners[8] = {
    {-1, -1, -1}, {1, -1, -1}, {-1, 1, -1}, {1, 1, -1},
    {-1, -1, 1}, {1, -1, 1}, {-1, 1, 1}, {1, 1, 1}
};

// Each face lists its four corners clockwise as seen from outside.
enum { FRONT, BACK, RIGHT, LEFT, TOP, BOTTOM };
static const unsigned faces[6][4] = {
    {4, 5, 7, 6}, {1, 0, 2, 3}, {1, 3, 7, 5}, {0, 4, 6, 2}, {0, 1, 5, 4}, {2, 6, 7, 3}
};

// One unit is 64. Cosine is a quarter turn ahead of sine.
static const int sine[32] = {
    0, 12, 24, 36, 45, 53, 59, 63, 64, 63, 59, 53, 45, 36, 24, 12,
    0, -12, -24, -36, -45, -53, -59, -63, -64, -63, -59, -53, -45, -36, -24, -12
};
static Point screen[8];
static int upper[32], lower[32];
// low_bits[n] selects the first n rows in a 16-row bank.
static unsigned low_bits[17];

// Round 32 * coordinate / distance using five binary division steps.
// The cube is always less than half the camera distance from the axis.
static int perspective(int coordinate, int distance) {
    int remainder = coordinate < 0 ? -coordinate : coordinate;
    int quotient = 0;
    for (int i = 0; i < 5; ++i) {
        remainder += remainder;
        quotient += quotient;
        if (remainder >= distance) {
            remainder -= distance;
            ++quotient;
        }
    }
    if (remainder + remainder >= distance) ++quotient;
    return coordinate < 0 ? -quotient : quotient;
}

static void project(int cs, int sn) {
    for (int i = 0; i < 8; ++i) {
        const Vertex *v = &corners[i];
        int x = cs * v->x + sn * v->z;
        int z = cs * v->z - sn * v->x;
        // Tilt the camera down 30 degrees. Approximate cos(30) by 7/8.
        int y = 56 * v->y + (z >> 1);
        int distance = 256 - ((7 * z) >> 3) + 32 * v->y;
        screen[i].x = 16 + perspective(x, distance);
        screen[i].y = 15 + perspective(y, distance);
    }
}

// Sample each edge at column centers. Adjacent faces share the same boundary.
static void edge(const Point *a, const Point *b, int *out) {
    int dx = b->x - a->x, dy = b->y - a->y;
    int step = dy < 0 ? -1 : 1;
    if (dy < 0) dy = -dy;
    int y = a->y, error = dx + dy;
    for (int x = a->x; x < b->x; ++x) {
        while (error >= 2 * dx) {
            error -= 2 * dx;
            y += step;
        }
        out[x] = y;
        error += 2 * dy;
    }
}

static void draw_face(const unsigned *face, int light) {
    const Point *a = &screen[face[3]];
    int left = a->x, right = a->x;
    for (int i = 0; i < 4; ++i) {
        const Point *b = &screen[face[i]];
        if (a->x < b->x) edge(a, b, upper);
        if (a->x > b->x) edge(b, a, lower);
        if (b->x < left) left = b->x;
        if (b->x > right) right = b->x;
        a = b;
    }
    for (int x = left; x < right; ++x) {
        int start = upper[x], end = lower[x];
        // Clip the span to each 16-row mask. Bit zero is the upper row.
        unsigned top = low_bits[end < 16 ? end : 16] ^ low_bits[start < 16 ? start : 16];
        unsigned bottom = low_bits[end > 16 ? end - 16 : 0] ^ low_bits[start > 16 ? start - 16 : 0];
        unsigned shade = (x & 1) ? 0xAAAA : 0x5555;
        if (light > 96) shade = 0xFFFF;
        else if (light > 48 && (x & 1)) shade = 0xFFFF;
        else if (light < 0 && (x & 1)) shade = 0;
        SCREEN_X = 47 - x;  // Center the 32 columns and count from the right.
        Y_MASK_LOW = top & shade;
        Y_MASK_HIGH = bottom & shade;
        SCREEN_COMMAND = DRAW;
    }
}

int main(void) {
    low_bits[0] = 0;
    for (int i = 1; i <= 16; ++i) low_bits[i] = (low_bits[i - 1] << 1) | 1;
    unsigned phase = 3, frames = 0;
    for (;;) {
        int sn = sine[phase], cs = sine[(phase + 8) & 31];
        project(cs, sn);
        SCREEN_COMMAND = CLEAR;
        // A face is visible when its outward normal points toward the camera.
        // 256 * (7/8) * normal_z / 64 must exceed the half-width of 64.
        if (cs > 18) draw_face(faces[FRONT], cs - sn);
        if (cs < -18) draw_face(faces[BACK], sn - cs);
        if (sn < -18) draw_face(faces[RIGHT], -cs - sn);
        if (sn > 18) draw_face(faces[LEFT], cs + sn);
        draw_face(faces[TOP], 128);
        SCREEN_COMMAND = FLUSH;
        ++frames;
        if (frame_limit && frames == frame_limit) return 0;
        phase = (phase + 1) & 31;
    }
}
