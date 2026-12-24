// Start at 57048 to reach 1 in 197 steps without overflowing a 16-bit word.
// Each row shows one number in binary. Read down each column, then move right.
#include <stdint.h>

#define PORT(n) (*(volatile uint16_t *)(n))
#define SCREEN_Y PORT(0x0D)
#define COMMAND PORT(0x0E)
#define X_MASK(group) PORT(0x14 - (group))
#define ASCII(i) PORT(0x20 + (i))

enum { DRAW = 1, CLEAR = 2, FLUSH = 4 };
enum { ROWS = 32, COLUMNS = 4, PAGE_SIZE = ROWS * COLUMNS };

static void plot(uint16_t step, uint16_t value) {
    unsigned position = step % PAGE_SIZE;
    unsigned column = position / ROWS;
    if (position == 0) COMMAND = CLEAR;

    SCREEN_Y = position % ROWS;
    X_MASK(column) = value;
    COMMAND = DRAW;
    X_MASK(column) = 0;  // Release this column before selecting the next one.
    COMMAND = FLUSH;
}

static void show_steps(uint16_t steps) {
    const char label[] = "Steps: ";
    unsigned pos = 0;
    while (label[pos]) {
        ASCII(pos) = label[pos];
        ++pos;
    }

    // Division yields the last digit first. Write the digits in reverse order.
    char digits[5];
    unsigned count = 0;
    do {
        digits[count++] = '0' + steps % 10;
        steps /= 10;
    } while (steps);
    while (count) {
        ASCII(pos) = digits[--count];
        ++pos;
    }
    while (pos < 32) {
        ASCII(pos) = ' ';
        ++pos;
    }
}

int main(void) {
    uint16_t value = 57048;
    uint16_t step = 0;
    for (;;) {
        plot(step, value);
        if (value == 1) break;
        if (value & 1) {
            if (value > 21844) return -1;  // 3 * value + 1 would overflow.
            value = 3 * value + 1;
        } else {
            value /= 2;
        }
        ++step;
    }
    show_steps(step);
    return step;
}
