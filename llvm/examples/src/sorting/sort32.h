#ifndef POTADOS_EXAMPLES_SORT32_H
#define POTADOS_EXAMPLES_SORT32_H

#define SORT_COUNT 32

// Generate a reproducible array of signed native words with xorshift16.
static void fill_random(int *values, unsigned seed) {
    if (seed == 0) {
        seed = 1;
    }
    for (int i = 0; i < SORT_COUNT; ++i) {
        seed ^= seed << 7;
        seed ^= seed >> 9;
        seed ^= seed << 8;
        values[i] = (int)seed;
    }
}

#endif
