#include "potados.h"

// Keep the input in RAM so the example demonstrates multiplication at runtime.
volatile potados_u16 input = 7;

potados_u16 main(void) {
    return input * 6;
}
