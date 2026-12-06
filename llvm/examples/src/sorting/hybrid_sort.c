#include <stdint.h>

static void insertion_sort(int16_t *values, int count) {
    for (int i = 1; i < count; ++i) {
        int16_t key = values[i];
        int hole = i;

        while (hole > 0 && values[hole - 1] > key) {
            values[hole] = values[hole - 1];
            --hole;
        }
        values[hole] = key;
    }
}

// Move values smaller than the pivot to the left, then place the pivot.
static int partition(int16_t *values, int count) {
    int last = count - 1;
    int16_t pivot = values[last];
    int split = 0;

    for (int i = 0; i < last; ++i) {
        if (values[i] < pivot) {
            int16_t displaced = values[split];
            values[split] = values[i];
            values[i] = displaced;
            ++split;
        }
    }
    values[last] = values[split];
    values[split] = pivot;
    return split;
}

// Quicksort for larger ranges, insertion sort for small ones.
static void hybrid_sort(int16_t *values, int count) {
    const int insertion_cutoff = 5;
    if (count <= insertion_cutoff) {
        insertion_sort(values, count);
        return;
    }

    int pivot_index = partition(values, count);
    int right_start = pivot_index + 1;
    hybrid_sort(values, pivot_index);
    hybrid_sort(values + right_start, count - right_start);
}

int main(void) {
    int16_t values[] = {
        7, -4,  3, 16, 0, 12, -9, 3,
        2, 11, -1,  6, 5, -4,  8, 1,
    };
    const int16_t expected[] = {
        -9, -4, -4, -1, 0, 1, 2, 3,
         3,  5,  6,  7, 8, 11, 12, 16,
    };
    const int count = sizeof(values) / sizeof(values[0]);
    _Static_assert(sizeof(values) == sizeof(expected), "expected result must match input length");

    hybrid_sort(values, count);

    // Return the 1-based position of the first mismatch, or zero on success.
    for (int i = 0; i < count; ++i) {
        if (values[i] != expected[i]) {
            return i + 1;
        }
    }
    return 0;
}
