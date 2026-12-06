#include "hybrid_sort.h"

#define SORT_COUNT 256

int values[SORT_COUNT];

__attribute__((noinline)) void sort_values(void) {
    const int insertion_cutoff = 16;
    int scratch[SORT_COUNT / 2];
    sort_descending(values, SORT_COUNT, insertion_cutoff, scratch);
}

int main(void) {
    // Ascending input exercises the sort's reversal fast path.
    for (int i = 0; i < SORT_COUNT; ++i) {
        values[i] = i + 1;
    }
    sort_values();
    return 0;
}
