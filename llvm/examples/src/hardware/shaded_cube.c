// Rotate a shaded cube using the FPU. Build with -Oz and run at Unlimited.
#include <stdint.h>

#define WIDTH 32
#define HEIGHT 16
#define PORT(n) (*(volatile uint16_t *)(n))
#define SCREEN_Y PORT(0x0D)
#define SCREEN_COMMAND PORT(0x0E)
#define X_MASK(i) PORT(0x14 - (i))  // Groups run left to right.

enum { DRAW = 1, CLEAR = 2, FLUSH = 4 };

// Use one word per sample in RAM.
// The low three bits hold the brightness and the high bits hold depth, with larger values nearer the camera.
static uint16_t (*const pixels)[WIDTH] = (uint16_t (*)[WIDTH])0x0A00;

typedef struct {
    float x;
    float y;
    float z;
} Vertex;

typedef struct {
    int x;
    int y;
    float depth;
} ScreenVertex;

typedef struct {
    unsigned int a;
    unsigned int b;
    unsigned int c;
} Triangle;

static const Vertex vertices[8] = {
    {-5, -5, -5}, {5, -5, -5}, {-5, 5, -5}, {5, 5, -5},
    {-5, -5,  5}, {5, -5,  5}, {-5, 5,  5}, {5, 5,  5},
};

enum { FRONT, BACK, RIGHT, LEFT, TOP, BOTTOM };
// Two triangles per face, in the order of the face enum.
static const Triangle mesh[] = {
    {4, 5, 7}, {4, 7, 6}, {1, 0, 2}, {1, 2, 3},
    {1, 3, 7}, {1, 7, 5}, {0, 4, 6}, {0, 6, 2},
    {0, 1, 5}, {0, 5, 4}, {2, 6, 7}, {2, 7, 3},
};

// Quarter-wave sine table for the 32 rotation steps.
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

static void project(const Vertex *v, ScreenVertex *out, float cs, float sn) {
    // Rotate, tilt the orthographic camera, then round to pixel centers.
    float x = cs * v->x + sn * v->z;
    float z = cs * v->z - sn * v->x;
    out->x = (int)(WIDTH / 2 + 0.5f + x);
    out->y = (int)(HEIGHT / 2 + 0.5f + (0.875f * v->y + 0.5f * z));
    // Bias depth into the positive range and keep four fractional bits when packed.
    out->depth = (32.0f + (0.875f * z - 0.5f * v->y)) * 16.0f;
}

static int min3(int a, int b, int c) {
    int m = a < b ? a : b;
    return m < c ? m : c;
}

static int max3(int a, int b, int c) {
    int m = a > b ? a : b;
    return m > c ? m : c;
}

static int edge(const ScreenVertex *a, const ScreenVertex *b, int x, int y) {
    return (b->x - a->x) * (y - a->y) - (b->y - a->y) * (x - a->x);
}

// Sample centers are integer coordinates. The top-left rule gives a sample
// on a shared edge to exactly one of its two triangles.
static int top_left(const ScreenVertex *a, const ScreenVertex *b) {
    return a->y > b->y || (a->y == b->y && a->x < b->x);
}

// Screen-space edge values fit in a signed word. Packed depths use 13 bits.
static void draw_triangle(const ScreenVertex *a, const ScreenVertex *b, const ScreenVertex *c,
                          uint16_t shade) {
    int area = edge(a, b, c->x, c->y);
    if (area <= 0) return;  // Cull back faces and zero-area triangles.

    int left = min3(a->x, b->x, c->x), right = max3(a->x, b->x, c->x);
    int top = min3(a->y, b->y, c->y), bottom = max3(a->y, b->y, c->y);
    if (left < 0) left = 0;
    if (top < 0) top = 0;
    if (right >= WIDTH) right = WIDTH - 1;
    if (bottom >= HEIGHT) bottom = HEIGHT - 1;

    int min_a = !top_left(b, c), min_b = !top_left(c, a), min_c = !top_left(a, b);
    // Fit a depth plane through the vertices. Each step right or down adds one slope.
    float zb = b->depth - a->depth, zc = c->depth - a->depth;
    float dzdx = (zb * (c->y - a->y) - zc * (b->y - a->y)) / area;
    float dzdy = (zc * (b->x - a->x) - zb * (c->x - a->x)) / area;
    float row_depth = a->depth + dzdx * (left - a->x) + dzdy * (top - a->y);
    for (int y = top; y <= bottom; ++y, row_depth += dzdy) {
        float depth = row_depth;
        for (int x = left; x <= right; ++x, depth += dzdx) {
            int wa = edge(b, c, x, y);
            int wb = edge(c, a, x, y);
            int wc = area - wa - wb;
            if (wa < min_a || wb < min_b || wc < min_c) continue;
            uint16_t sample = ((uint16_t)depth << 3) | shade;
            // Equal quantized depths resolve to the brighter sample in either draw order.
            if (sample > pixels[y][x]) pixels[y][x] = sample;
        }
    }
}

static uint16_t brightness(float intensity) {
    int light = (int)(32.0f * intensity);
    return 1 + (light > -8) + (light > 16) + (light > 48);
}

// At 50% brightness the two lit dots occupy opposite corners.
static const uint16_t top_pair[5] = {0, 2, 2, 3, 3};
static const uint16_t bottom_pair[5] = {0, 0, 1, 1, 3};

static void present(void) {
    SCREEN_COMMAND = CLEAR;
    for (int y = 0; y < HEIGHT; ++y) {
        uint16_t bottom[4];
        for (int group = 0; group < 4; ++group) {
            uint16_t top = 0;
            uint16_t lower = 0;
            for (int i = 0; i < 8; ++i) {
                uint16_t shade = pixels[y][group * 8 + i] & 7u;
                top = (top << 2) | top_pair[shade];
                lower = (lower << 2) | bottom_pair[shade];
            }
            X_MASK(group) = top;
            bottom[group] = lower;
        }
        SCREEN_Y = 2 * y;
        SCREEN_COMMAND = DRAW;
        for (int group = 0; group < 4; ++group) X_MASK(group) = bottom[group];
        SCREEN_Y = 2 * y + 1;
        SCREEN_COMMAND = DRAW;
    }
    SCREEN_COMMAND = FLUSH;
}

int main(void) {
    ScreenVertex screen[8];
    uint16_t shades[6];
    unsigned phase = 2;
    for (;;) {
        for (int y = 0; y < HEIGHT; ++y) {
            for (int x = 0; x < WIDTH; ++x) {
                pixels[y][x] = 0;
            }
        }

        float sn = sine(phase), cs = sine(phase + 8);

        for (unsigned i = 0; i < 8; ++i) {
            project(&vertices[i], &screen[i], cs, sn);
        }
        // Dot each rotated face normal with a light above, left and in front.
        shades[FRONT] = brightness(cs - sn);
        shades[BACK] = brightness(sn - cs);
        shades[RIGHT] = brightness(-cs - sn);
        shades[LEFT] = brightness(cs + sn);
        shades[TOP] = 4;
        shades[BOTTOM] = 1;
        for (unsigned i = 0; i < sizeof(mesh) / sizeof(mesh[0]); ++i) {
            const Triangle *t = &mesh[i];
            draw_triangle(&screen[t->a], &screen[t->b], &screen[t->c], shades[i / 2]);
        }
        present();
        phase = (phase + 1) & 31;
    }
}
