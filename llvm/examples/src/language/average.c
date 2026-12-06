// Average two readings using the POTADOS binary16 float instructions.
volatile float first_reading = 18.0f;
volatile float second_reading = 22.0f;
volatile float average_reading;

int main(void) {
    float sum = first_reading + second_reading;
    average_reading = sum / 2.0f;

    // The expected result is 20.0 on hardware with an FPU.
    // The bundled RTL currently writes zero for FPU instructions.
    return 0;
}
