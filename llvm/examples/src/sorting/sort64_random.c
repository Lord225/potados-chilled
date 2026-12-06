#define SORT_COUNT 64
#define INSERTION_CUTOFF 16

static int values[SORT_COUNT] = {
      9865,  23096,  23835,   9203, -15330, -20357,  12477,  25610,
     23354, -24743,  -3136,  -9527, -22506,  -7097,  25508,  19964,
      5797,  17159,  10215,  -9971,   -606, -26444,   6101, -10709,
      2506,  20668, -19013,  26383,   8191,  -4337, -11333,  12860,
      1578,  12323, -27981, -25258,  31565,  32419,   6964,  -2700,
      7251,   -823, -25339, -27254,  -3422,  20723,  20071, -23335,
     -2755,  -7288, -17253, -28061,   4530,   7894, -26132, -19237,
     -4553,  14541,  15458,  26980, -11767,  13538, -31296, -26638,
};

static const int expected[SORT_COUNT] = {
     32419,  31565,  26980,  26383,  25610,  25508,  23835,  23354,
     23096,  20723,  20668,  20071,  19964,  17159,  15458,  14541,
     13538,  12860,  12477,  12323,  10215,   9865,   9203,   8191,
      7894,   7251,   6964,   6101,   5797,   4530,   2506,   1578,
      -606,   -823,  -2700,  -2755,  -3136,  -3422,  -4337,  -4553,
     -7097,  -7288,  -9527,  -9971, -10709, -11333, -11767, -15330,
    -17253, -19013, -19237, -20357, -22506, -23335, -24743, -25258,
    -25339, -26132, -26444, -26638, -27254, -27981, -28061, -31296,
};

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

static void merge(int *array, int middle, int count, int *scratch) {
    for (int i = 0; i < middle; ++i)
        scratch[i] = array[i];

    int *left = scratch;
    int *left_end = scratch + middle;
    int *right = array + middle;
    int *right_end = array + count;
    int *out = array;

    while (left != left_end && right != right_end) {
        if (*left >= *right)
            *out++ = *left++;
        else
            *out++ = *right++;
    }

    while (left != left_end)
        *out++ = *left++;
}

static void hybrid_sort(int *array, int count, int cutoff, int *scratch) {
    if (count <= cutoff) {
        insertion_sort(array, count);
        return;
    }

    int middle = count / 2;
    hybrid_sort(array, middle, cutoff, scratch);
    hybrid_sort(array + middle, count - middle, cutoff, scratch);
    if (array[middle - 1] < array[middle])
        merge(array, middle, count, scratch);
}

static int is_ascending(const int *array, int count) {
    int previous = array[0];
    for (int i = 1; i < count; ++i) {
        int current = array[i];
        if (previous > current)
            return 0;
        previous = current;
    }
    return 1;
}

static void sort_descending(int *values, int count, int cutoff, int *scratch) {
    if (count < 2)
        return;
    if (is_ascending(values, count)) {
        for (int *left = values, *right = values + count - 1; left < right; ++left, --right) {
            int tmp = *left;
            *left = *right;
            *right = tmp;
        }
        return;
    }

    hybrid_sort(values, count, cutoff, scratch);
}

__attribute__((noinline)) void sort_values(void) {
    int scratch[SORT_COUNT / 2];
    sort_descending(values, SORT_COUNT, INSERTION_CUTOFF, scratch);
}

__attribute__((noinline)) int check_sorted(void) {
    for (int i = 0; i < SORT_COUNT; ++i)
        if (values[i] != expected[i])
            return 1;
    return 0;
}

int main(void) {
    sort_values();
    return check_sorted();
}
