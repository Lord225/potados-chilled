volatile float radicand = 10.0f;
volatile float square_root;

// Approximate the square root of a positive finite input.
static float newton_sqrt(float value) {
    const int iterations = 6;
    float estimate = value;

    for (int step = 0; step < iterations; ++step) {
        // A better estimate lies halfway between estimate and value / estimate.
        float quotient = value / estimate;
        estimate = (estimate + quotient) / 2.0f;
    }

    return estimate;
}

int main(void) {
    square_root = newton_sqrt(radicand);

    // On an FPU, sqrt(10) rounds to about 3.1621 in binary16.
    // The bundled RTL currently writes zero for FPU instructions.
    return 0;
}
