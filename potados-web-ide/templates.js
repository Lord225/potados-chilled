import bubbleSort from '../asm/examples/bubble_sort.asm?raw';
import collatz from '../asm/examples/collatz.asm?raw';
import collatzC from '../llvm/examples/src/language/collatz.c?raw';
import newtonSqrt from '../llvm/examples/src/language/newton_sqrt.c?raw';
import bubbleSortC from '../llvm/examples/src/sorting/bubble_sort.c?raw';
import hybridSort from '../llvm/examples/src/sorting/hybrid_sort.c?raw';

import helloWorld from '../llvm/examples/src/hardware/hello_world.c?raw';
import paint from '../llvm/examples/src/hardware/paint.c?raw';
import cube from '../llvm/examples/src/hardware/cube.c?raw';
import shadedCube from '../llvm/examples/src/hardware/shaded_cube.c?raw';
import doomNano from '../llvm/examples/src/hardware/doom_nano.c?raw';

export const defaultTemplate = 'collatzC';
export const templates = {
  hybrid: {
    label: 'Hybrid sort',
    entry: 'main.c',
    source: hybridSort,
  },
  helloWorld: {
    label: 'Hello World',
    entry: 'hello_world.c',
    source: helloWorld,
  },
  paint: {
    label: 'Paint',
    entry: 'paint.c',
    source: paint,
  },
  cube: {
    label: 'Wireframe cube',
    entry: 'cube.c',
    source: cube,
  },
  shadedCube: {
    label: '3d cube',
    entry: 'shaded_cube.c',
    source: shadedCube,
    optimization: 'Oz',
  },
  doomNano: {
    label: 'Doom Nano',
    entry: 'doom_nano.c',
    source: doomNano,
    optimization: 'Oz',
    runtime: true,
  },
  bubbleC: {
    label: 'Bubble Sort (C)',
    entry: 'bubble_sort.c',
    source: bubbleSortC,
  },
  bubbleAsm: {
    label: 'Bubble Sort (assembly)',
    entry: 'bubble_sort.asm',
    source: bubbleSort,
  },
  collatzC: {
    label: 'Collatz Sequence (C)',
    entry: 'collatz.c',
    source: collatzC,
    runtime: true,
  },
  collatz: {
    label: 'Collatz Sequence (assembly)',
    entry: 'collatz.asm',
    source: collatz,
  },
  newtonSqrt: {
    label: 'Newton Square Root (FPU)',
    entry: 'newton_sqrt.c',
    source: newtonSqrt,
  },
  empty: {
    label: 'Empty Main (C)',
    entry: 'main.c',
    source: `int main(void) {
    return 0;
}
`,
  },
};
