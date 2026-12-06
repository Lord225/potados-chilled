#include "hybrid_sort.h"
#include "sort32.h"

// Allow the tests to select a different cutoff or random input.
#ifndef INSERTION_CUTOFF
#define INSERTION_CUTOFF 16
#endif
_Static_assert(INSERTION_CUTOFF >= 1, "insertion cutoff must be positive");

#ifndef RANDOM_INPUT
#define RANDOM_INPUT 0
#endif

int values[SORT_COUNT];
volatile unsigned seed = 0xC0DE;

__attribute__((noinline)) void sort_values(void) {
    int scratch[SORT_COUNT / 2];
    sort_descending(values, SORT_COUNT, INSERTION_CUTOFF, scratch);
}

int main(void) {
    if (RANDOM_INPUT) {
        fill_random(values, seed);
    } else {
        for (int i = 0; i < SORT_COUNT; ++i) {
            values[i] = i + 1;
        }
    }

    sort_values();
    return 0;
}
