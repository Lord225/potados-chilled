#include "potados.h"

int main(void) {
    // The Tang board maps its LED registers starting at 0x8000.
    const potados_u16 led_base = 0x8000;
    volatile int *leds = (volatile int *)led_base;

    leds[0] = 42;
    leds[1] = 99;
    return leds[0];
}
