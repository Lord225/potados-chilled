#include "potados.h"

unsigned char values[] = {9, 2, 7, 4, 1, 8};

struct Record {
    unsigned char tag;
    potados_u16 value;
    unsigned char flags;
};

struct Record records[] = {
    {7, 0x1234, 3},
    {2, 0x00FF, 1},
};

potados_u16 main(void) {
    const potados_u16 count = sizeof(values) / sizeof(values[0]);
    for (potados_u16 end = count; end > 1; --end) {
        for (potados_u16 i = 1; i < end; ++i) {
            if (values[i - 1] > values[i]) {
                unsigned char left = values[i - 1];
                values[i - 1] = values[i];
                values[i] = left;
            }
        }
    }

    potados_u16 sum = 0;
    for (potados_u16 i = 0; i < count; ++i) {
        sum += values[i];
    }

    // Include all three fields to demonstrate struct loads.
    return sum + records[0].tag + records[0].value + records[0].flags;
}
