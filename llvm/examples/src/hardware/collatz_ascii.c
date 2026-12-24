#include <stdint.h>

#define ASCII ((volatile uint16_t *)0x20)

static void show(uint16_t value) {
    char digits[5];
    uint16_t count = 0;

    do {
        digits[count++] = '0' + value % 10;
        value /= 10;
    } while (value != 0);

    for (uint16_t i = 0; i < 5; ++i)
        ASCII[i] = i < count ? digits[count - i - 1] : ' ';
}

int main(void) {
    uint16_t value = 57048;

    for (;;) {
        show(value);
        if (value == 1)
            break;
        value = (value & 1) ? 3 * value + 1 : value / 2;
    }
    return 0;
}
