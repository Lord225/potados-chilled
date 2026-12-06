#include "sort32.h"

int values[SORT_COUNT];
volatile unsigned seed = 0xC0DE;

__attribute__((noinline)) void sort_values(int *first, int *end) {
    // Move the largest word to the front so insertion stops there.
    for (int *current = end - 1; current != first; --current) {
        if (*current > current[-1]) {
            int saved = *current;
            *current = current[-1];
            current[-1] = saved;
        }
    }

    for (int *next = first + 2; next != end; ++next) {
        int key = *next;
        int *hole = next;
        while (hole[-1] < key) {
            *hole = hole[-1];
            --hole;
        }
        *hole = key;
    }
}

int main(void) {
    fill_random(values, seed);
    sort_values(values, values + SORT_COUNT);
    return 0;
}
