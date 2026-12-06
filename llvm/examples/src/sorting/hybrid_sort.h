#ifndef POTADOS_EXAMPLES_HYBRID_SORT_H
#define POTADOS_EXAMPLES_HYBRID_SORT_H

// Sort small ranges in descending order.
static void insertion_sort(int *array, int count) {
    int *end = array + count;
    for (int *next = array + 1; next < end; ++next) {
        int key = *next;
        int *hole = next;
        while (hole > array && hole[-1] < key) {
            *hole = hole[-1];
            --hole;
        }
        *hole = key;
    }
}

// Copy the left half so the two sorted halves can be merged back into array.
static void merge_halves(int *array, int middle, int count, int *scratch) {
    for (int i = 0; i < middle; ++i) {
        scratch[i] = array[i];
    }

    int *left = scratch;
    int *left_end = scratch + middle;
    int *right = array + middle;
    int *right_end = array + count;
    int *output = array;

    while (left != left_end && right != right_end) {
        if (*left >= *right) {
            *output = *left;
            ++left;
        } else {
            *output = *right;
            ++right;
        }
        ++output;
    }

    // Any remaining words in the right half are already in place.
    while (left != left_end) {
        *output++ = *left++;
    }
}

static void hybrid_sort(int *array, int count, int cutoff, int *scratch) {
    if (count <= cutoff) {
        insertion_sort(array, count);
        return;
    }

    int middle = count / 2;
    hybrid_sort(array, middle, cutoff, scratch);
    hybrid_sort(array + middle, count - middle, cutoff, scratch);
    // Skip the merge when the two halves are already in descending order.
    if (array[middle - 1] < array[middle]) {
        merge_halves(array, middle, count, scratch);
    }
}

static int is_ascending(const int *array, int count) {
    int previous = array[0];
    for (int i = 1; i < count; ++i) {
        int current = array[i];
        if (previous > current) {
            return 0;
        }
        previous = current;
    }
    return 1;
}

static void sort_descending(int *values, int count, int cutoff, int *scratch) {
    if (count < 2) {
        return;
    }
    // An ascending array can be sorted in one pass by reversing it.
    if (is_ascending(values, count)) {
        int *left = values;
        int *right = values + count - 1;
        while (left < right) {
            int saved = *left;
            *left = *right;
            *right = saved;
            ++left;
            --right;
        }
        return;
    }

    hybrid_sort(values, count, cutoff, scratch);
}

#endif
