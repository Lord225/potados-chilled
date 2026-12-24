// Doom Nano for POTADOS. Select Unlimited in the emulator and focus the pad.
// Tap left/right to turn, up to walk and down to shoot. Release between turns.
// Destroy all four sentries before they drain your shield. Down restarts after a win or loss.
// Original C implementation inspired by daveruiz's Arduino raycaster
// https://github.com/daveruiz/doom-nano/tree/234640478b38f16558b34b543ef6ff14b72e3fb2
// Raycasting reference https://lodev.org/cgtutor/raycasting.html
/*
THE BEER-WARE LICENSE (Revision 42)

Copyright (c) 2026 Lord225 and redstonefun.pl

As long as you retain this notice you can do whatever you want with this stuff.
If we meet someday and you think it was worth it, you can buy us a beer in return.
*/
#include <stdint.h>
#define PORT(n) (*(volatile uint16_t *)(n))
#define PAD PORT(0x05)
#define SCREEN_X PORT(0x0c)
#define SCREEN_Y PORT(0x0d)
#define COMMAND PORT(0x0e)
#define TOP_MASK PORT(0x0f)
#define BOTTOM_MASK PORT(0x10)

enum { DRAW = 1, CLEAR = 2, FLUSH = 4 };
enum { WALK = 1, FIRE = 2, TURN_LEFT = 4, TURN_RIGHT = 8 };
enum { WIDTH = 64, CENTER = 32, FOCAL_LENGTH = 48 };
enum { TILE = 16, DIRECTION_SCALE = 64, SENTRY_COUNT = 4 };

// One bit per tile, west at bit zero. The solid border terminates every ray.
static const unsigned walls[10] = {
    0x3ff, 0x201, 0x231, 0x201, 0x24d,
    0x241, 0x209, 0x239, 0x201, 0x3ff
};

// One full turn is 32 steps. A unit direction has length DIRECTION_SCALE.
static const int sine[32] = {
     0,  12,  24,  36,  45,  53,  59,  63,  64,  63,  59,  53,  45,  36,  24,  12,
     0, -12, -24, -36, -45, -53, -59, -63, -64, -63, -59, -53, -45, -36, -24, -12
};

static const int sentry_x[SENTRY_COUNT] = {104, 24, 136, 88};
static const int sentry_y[SENTRY_COUNT] = {24, 104, 120, 88};
static const unsigned sprite[8] = {0x18, 0x3c, 0x7e, 0xdb, 0xdb, 0x7e, 0x24, 0x42};

// Two 16-bit row masks per column. Bit zero is the top of each half.
static unsigned upper[WIDTH], lower[WIDTH], depth[WIDTH];

static int solid(unsigned x, unsigned y) {
    return walls[y / TILE] & (1u << (x / TILE));
}

// Project half a tile above and below the horizon. Dither distant walls
// more sparsely and outline the top and bottom edges.
static void shade_wall(int col, unsigned distance, int crossed_y) {
    depth[col] = distance;
    unsigned half_height = distance <= 24 ? 16 : (FOCAL_LENGTH * TILE / 2u) / distance;
    unsigned pattern = (col & 1) ? 0xaaaa : 0x5555;
    if (distance > 72) pattern &= (col & 1) ? 0x8888 : 0x2222;
    else if (!crossed_y) pattern |= (col & 1) ? 0x5555 : 0;
    unsigned edge = 1u << (half_height - 1);
    lower[col] = (pattern & (edge - 1)) | edge;
    edge = 0x8000u >> (half_height - 1);
    upper[col] = (pattern & (0u - edge)) | edge;
}

// Position and depth are in sixteenths of a tile. Compare grid crossing
// times by cross multiplication so even axis-aligned rays need no infinity.
static void cast_ray(int col, unsigned x, unsigned y, int dx, int dy) {
    int tile_x = x / TILE;
    int tile_y = y / TILE;
    int step_x = dx < 0 ? -1 : 1;
    int step_y = dy < 0 ? -1 : 1;
    int next_x = dx < 0 ? x % TILE : TILE - x % TILE;
    int next_y = dy < 0 ? y % TILE : TILE - y % TILE;
    int abs_dx = dx < 0 ? -dx : dx;
    int abs_dy = dy < 0 ? -dy : dy;

    int error = next_x * abs_dy - next_y * abs_dx;
    int crossed_y;
    do {
        crossed_y = dx == 0 || (dy != 0 && error >= 0);
        if (crossed_y) {
            tile_y += step_y;
            next_y += TILE;
            error -= abs_dx * TILE;
        } else {
            tile_x += step_x;
            next_x += TILE;
            error += abs_dy * TILE;
        }
    } while (!(walls[tile_y] & (1u << tile_x)));

    // The loop advanced the selected crossing one tile past the hit.
    unsigned distance = crossed_y
        ? (next_y - TILE) * DIRECTION_SCALE / abs_dy
        : (next_x - TILE) * DIRECTION_SCALE / abs_dx;
    shade_wall(col, distance, crossed_y);
}

// Project a floating sentry. Replace the wall pixels behind its silhouette.
// Return true only if the sight crosses a visible part of the target.
static int draw_sentry(int center, int distance) {
    int radius = distance <= 24 ? 8 : (4 * FOCAL_LENGTH) / distance;
    int in_sights = 0;
    for (int sprite_x = 0; sprite_x < radius * 2; ++sprite_x) {
        int col = center - radius + sprite_x;
        if (col < 0 || col >= WIDTH || depth[col] <= distance) continue;
        if (col == CENTER) in_sights = 1;
        depth[col] = distance;
        unsigned sprite_column = sprite[sprite_x * 4 / radius];
        unsigned top = 0, bottom = 0;
        for (int offset = 0; offset < radius; ++offset) {
            int source_offset = offset * 4 / radius;
            if (sprite_column & (8 >> source_offset)) top |= 0x8000u >> offset;
            if (sprite_column & (16 << source_offset)) bottom |= 1u << offset;
        }
        upper[col] = (upper[col] & (0x7fffu >> radius)) | top;
        lower[col] = (lower[col] & (0xfffeu << radius)) | bottom;
    }
    return in_sights;
}

// Cast one ray per column, then project sentries onto the same camera plane.
// The depth buffer keeps the nearest visible sentry under the crosshair.
static int render_scene(int x, int y, int dx, int dy, int alive) {
    for (int col = 0; col < WIDTH; ++col) {
        int offset = col - CENTER;
        int ray_x = dx - dy * offset / FOCAL_LENGTH;
        int ray_y = dy + dx * offset / FOCAL_LENGTH;
        cast_ray(col, x, y, ray_x, ray_y);
    }

    int target = 0;
    for (int i = 0; i < SENTRY_COUNT; ++i) {
        int sentry_bit = 1 << i;
        if (!(alive & sentry_bit)) continue;

        int rel_x = sentry_x[i] - x;
        int rel_y = sentry_y[i] - y;
        int forward = (rel_x * dx + rel_y * dy) / DIRECTION_SCALE;
        if (forward <= 0) continue;

        int lateral = (rel_y * dx - rel_x * dy) / DIRECTION_SCALE;
        int center = CENTER + lateral * FOCAL_LENGTH / forward;
        if (draw_sentry(center, forward)) target = sentry_bit;
    }
    return target;
}

// Each indicator spans three columns followed by a one-column gap.
static unsigned status_bar(int col, int shield, int alive) {
    unsigned pixels = upper[col] & 0xfffc;
    if (col % 4 == 3) return pixels;

    int sentry_start = WIDTH - 4 * SENTRY_COUNT;
    if (col < shield * 4) pixels |= 3;
    if (col >= sentry_start && (alive & (1 << ((col - sentry_start) / 4)))) pixels |= 3;
    return pixels;
}

static unsigned weapon(int col, int flash) {
    unsigned pixels = lower[col];
    int offset = col < CENTER ? CENTER - 1 - col : col - CENTER;
    if (offset < 6) pixels = (pixels & 0x01ff) | (offset < 3 ? 0xfe00 : 0xf000);
    if (flash && offset < 4) pixels |= (offset & 1) ? 0x0380 : 0x03e0;
    if (offset == 2 || offset == 3) pixels ^= 1; // Invert the sight over the scene.
    return pixels;
}

static void present(int shield, int alive, int flash) {
    COMMAND = CLEAR;
    for (int col = 0; col < WIDTH; ++col) {
        SCREEN_X = 63 - col;
        TOP_MASK = status_bar(col, shield, alive);
        BOTTOM_MASK = weapon(col, flash);
        COMMAND = DRAW;
    }
    COMMAND = FLUSH;
}

// Double the pixels of a check mark or an X on the final screen.
static void show_result(int won) {
    COMMAND = CLEAR;
    for (int col = 0; col < 12; ++col) {
        int y = won && col < 4 ? col + 5 : 11 - col;
        for (int subpixel = 0; subpixel < 2; ++subpixel) {
            SCREEN_X = 63 - (20 + col * 2 + subpixel);
            SCREEN_Y = 4 + y * 2;
            COMMAND = DRAW;
            SCREEN_Y = 5 + y * 2;
            COMMAND = DRAW;
            if (!won) {
                SCREEN_Y = 4 + col * 2;
                COMMAND = DRAW;
                SCREEN_Y = 5 + col * 2;
                COMMAND = DRAW;
            }
        }
    }
    COMMAND = FLUSH;
}

// Wait for release first so holding a direction takes only one turn.
static int read_press(void) {
    while (PAD) {}
    int key;
    do { key = PAD; } while (!key);
    return key;
}

static void play_round(void) {
    int x = 24, y = 24;
    int angle = 0;
    int shield = 10;
    int alive = (1 << SENTRY_COUNT) - 1;
    int key = 0; // Render the initial view before waiting for input.

    while (alive && shield) {
        if (key & TURN_LEFT) angle = (angle + 31) & 31;
        if (key & TURN_RIGHT) angle = (angle + 1) & 31;
        int dx = sine[(angle + 8) & 31];
        int dy = sine[angle];

        // Round to a half-tile step. Test axes separately to slide along walls.
        if (key & WALK) {
            int next_x = x + ((dx + 4) >> 3);
            int next_y = y + ((dy + 4) >> 3);
            if (!solid(next_x, y)) x = next_x;
            if (!solid(x, next_y)) y = next_y;
        }

        int target = render_scene(x, y, dx, dy, alive);
        int hit = (key & FIRE) && target;
        if (hit) alive &= ~target;
        else if (key && target) --shield;

        present(shield, alive, key & FIRE);
        if (!alive || !shield) break;

        // After the muzzle flash, redraw without the destroyed sentry.
        key = hit ? 0 : read_press();
    }
    show_result(!alive);
}

int main(void) {
    for (;;) {
        play_round();
        while (!(read_press() & FIRE)) {}
    }
}
