#define SORT_COUNT 16
#define INSERTION_CUTOFF 8

int values[SORT_COUNT];
volatile unsigned seed = 0xC0DE;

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

int main(void) {
    unsigned state = seed;
    if (state == 0)
        state = 1;
    for (int i = 0; i < SORT_COUNT; ++i) {
        state ^= state << 7;
        state ^= state >> 9;
        state ^= state << 8;
        values[i] = (int)state;
    }
    sort_values();
    return 0;
}
