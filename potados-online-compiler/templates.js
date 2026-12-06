export const templates = {
  bubble: `#include <potados.h>

// Sort six 16-bit integers and return the smallest value (expected: 1).
int main(void) {
    potados_i16 values[] = {7, 3, 5, 1, 9, 2};

    for (int end = 5; end > 0; --end) {
        for (int i = 0; i < end; ++i) {
            if (values[i] > values[i + 1]) {
                potados_i16 temporary = values[i];
                values[i] = values[i + 1];
                values[i + 1] = temporary;
            }
        }
    }

    return values[0];
}
`,
  empty: `int main(void) {
    return 0;
}
`,
};
