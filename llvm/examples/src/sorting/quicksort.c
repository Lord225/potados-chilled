int values[] = {1, 2, 3, 4};
const int sorted[] = {4, 3, 2, 1};

// Partition around the final value, putting the larger values first.
static int partition(int *array, int low, int high) {
    int pivot = array[high];
    int next = low;
    for (int current = low; current < high; ++current) {
        if (array[current] >= pivot) {
            int temporary = array[next];
            array[next] = array[current];
            array[current] = temporary;
            ++next;
        }
    }
    int temporary = array[next];
    array[next] = array[high];
    array[high] = temporary;
    return next;
}

static void quicksort(int *array, int low, int high) {
    if (low < high) {
        int pivot = partition(array, low, high);
        quicksort(array, low, pivot - 1);
        quicksort(array, pivot + 1, high);
    }
}

int main(void) {
    const int count = sizeof(values) / sizeof(values[0]);
    quicksort(values, 0, count - 1);
    for (int i = 0; i < count; ++i) {
        if (values[i] != sorted[i]) {
            return 1;
        }
    }
    return 0;
}
