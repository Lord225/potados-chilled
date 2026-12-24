import asciiTest from '../testfiles/ascii_self_test.asm?raw';
import screenTest from '../testfiles/screen_self_test.asm?raw';
import bubbleSort from '../asm/examples/bubble_sort.asm?raw';
import collatz from '../asm/examples/collatz.asm?raw';
import collatzC from '../llvm/examples/src/language/collatz.c?raw';
import newtonSqrt from '../llvm/examples/src/language/newton_sqrt.c?raw';
import bubbleSortC from '../llvm/examples/src/sorting/bubble_sort.c?raw';
import hybridSort from '../llvm/examples/src/sorting/hybrid_sort.c?raw';

import helloWorld from '../llvm/examples/src/hardware/hello_world.c?raw';
import paint from '../llvm/examples/src/hardware/paint.c?raw';
import cube from '../llvm/examples/src/hardware/cube.c?raw';
import cubeInt from '../llvm/examples/src/hardware/cube_int.c?raw';
import shadedCube from '../llvm/examples/src/hardware/shaded_cube.c?raw';
import shadedCubeInt from '../llvm/examples/src/hardware/shaded_cube_int.c?raw';
import doomNano from '../llvm/examples/src/hardware/doom_nano.c?raw';

export const defaultTemplate = 'collatzC';
export const templates = {
  empty: {
    group: 'Getting started',
    label: 'Blank C program',
    entry: 'main.c',
    source: `int main(void) {
    return 0;
}
`,
  },
  helloWorld: {
    group: 'Getting started',
    label: 'Hello World',
    entry: 'hello_world.c',
    source: helloWorld,
  },
  paint: {
    group: 'Getting started',
    label: 'Paint',
    entry: 'paint.c',
    source: paint,
  },
  asciiTest: {
    group: 'Display tests',
    label: 'ASCII display (assembly)',
    entry: 'ascii_self_test.asm',
    source: asciiTest,
  },
  screenTest: {
    group: 'Display tests',
    label: 'Screen mapping (assembly)',
    entry: 'screen_self_test.asm',
    source: screenTest,
  },
  bubbleC: {
    group: 'Algorithms',
    label: 'Bubble sort (C)',
    entry: 'bubble_sort.c',
    source: bubbleSortC,
  },
  bubbleAsm: {
    group: 'Algorithms',
    label: 'Bubble sort (assembly)',
    entry: 'bubble_sort.asm',
    source: bubbleSort,
  },
  hybrid: {
    group: 'Algorithms',
    label: 'Hybrid sort (C)',
    entry: 'hybrid_sort.c',
    source: hybridSort,
  },
  collatzC: {
    group: 'Algorithms',
    label: 'Collatz sequence (C)',
    entry: 'collatz.c',
    source: collatzC,
    runtime: true,
  },
  collatz: {
    group: 'Algorithms',
    label: 'Collatz sequence (assembly)',
    entry: 'collatz.asm',
    source: collatz,
  },
  newtonSqrt: {
    group: 'Algorithms',
    label: 'Newton square root (FPU)',
    entry: 'newton_sqrt.c',
    source: newtonSqrt,
  },
  cubeInt: {
    group: 'Graphics',
    label: 'Wireframe cube (integer)',
    entry: 'cube_int.c',
    source: cubeInt,
  },
  shadedCubeInt: {
    group: 'Graphics',
    label: 'Perspective cube (integer)',
    optimization: 'Oz',
    entry: 'shaded_cube_int.c',
    source: shadedCubeInt,
  },
  cube: {
    group: 'Graphics',
    label: 'Wireframe cube (FPU)',
    entry: 'cube.c',
    source: cube,
  },
  shadedCube: {
    group: 'Graphics',
    label: 'Shaded cube (FPU)',
    entry: 'shaded_cube.c',
    source: shadedCube,
    optimization: 'Oz',
  },
  doomNano: {
    group: 'Graphics',
    label: 'Doom Nano (emulator)',
    mode: 'asm',
    entry: 'doom_nano.c',
    source: doomNano,
    optimization: 'Oz',
    runtime: true,
  },
};
