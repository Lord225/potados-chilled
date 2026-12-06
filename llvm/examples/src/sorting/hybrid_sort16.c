#include "hybrid_sort.h"

#define SORT_COUNT 16

int values[SORT_COUNT];
volatile unsigned seed = 0xC0DE;

__attribute__((noinline)) void sort_values(void) {
    const int insertion_cutoff = 8;
    int scratch[SORT_COUNT / 2];
    sort_descending(values, SORT_COUNT, insertion_cutoff, scratch);
}

int main(void) {
    unsigned state = seed;
    // Xorshift needs a nonzero starting state.
    if (state == 0) {
        state = 1;
    }
    for (int i = 0; i < SORT_COUNT; ++i) {
        state ^= state << 7;
        state ^= state >> 9;
        state ^= state << 8;
        values[i] = (int)state;
    }

    sort_values();
    return 0;
}
