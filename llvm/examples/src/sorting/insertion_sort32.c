#include "sort32.h"

int values[SORT_COUNT];
volatile unsigned seed = 0xC0DE;

__attribute__((noinline)) void sort_values(int *first, int *end) {
    /* Bubble the largest word to the front to bound the insertion loop. */
    for (int *p = end - 1; p != first; --p) {
        if (*p > p[-1]) {
            int tmp = *p;
            *p = p[-1];
            p[-1] = tmp;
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
