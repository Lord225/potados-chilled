export const templates = {
  hybrid: `#include <stdint.h>

enum { COUNT = 16, INSERTION_CUTOFF = 5 };

// Sort a small range by inserting each value into the sorted prefix.
static void insertion_sort(int16_t *values, int first, int last) {
    for (int i = first + 1; i <= last; ++i) {
        int16_t value = values[i];
        int j = i;
        while (j > first && values[j - 1] > value) {
            values[j] = values[j - 1];
            --j;
        }
        values[j] = value;
    }
}

static int partition(int16_t *values, int first, int last) {
    int16_t pivot = values[last];
    int middle = first;
    for (int i = first; i < last; ++i) {
        if (values[i] < pivot) {
            int16_t saved = values[middle];
            values[middle] = values[i];
            values[i] = saved;
            ++middle;
        }
    }
    values[last] = values[middle];
    values[middle] = pivot;
    return middle;
}

static void hybrid_sort(int16_t *values, int first, int last) {
    if (last - first + 1 <= INSERTION_CUTOFF) {
        insertion_sort(values, first, last);
        return;
    }
    int middle = partition(values, first, last);
    hybrid_sort(values, first, middle - 1);
    hybrid_sort(values, middle + 1, last);
}

// Return zero on success or the position of the first wrong element (1–16).
static int assert_sorted(const int16_t *values) {
    const int16_t expected[COUNT] = {-9, -4, -4, -1, 0, 1, 2, 3,
                                      3,  5,  6,  7, 8, 11, 12, 16};
    for (int i = 0; i < COUNT; ++i) {
        if (values[i] != expected[i]) return i + 1;
    }
    return 0;
}

int main(void) {
    int16_t values[COUNT] = {7, -4, 3, 16, 0, 12, -9, 3,
                             2, 11, -1, 6, 5, -4, 8, 1};
    hybrid_sort(values, 0, COUNT - 1);
    return assert_sorted(values);
}
`,
  empty: `int main(void) {
    return 0;
}
`,
};
