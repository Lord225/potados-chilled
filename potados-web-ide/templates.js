import bubbleSort from '../asm/examples/bubble_sort.asm?raw';
import collatz from '../asm/examples/collatz.asm?raw';
import collatzC from '../llvm/examples/src/language/collatz.c?raw';
import newtonSqrt from '../llvm/examples/src/language/newton_sqrt.c?raw';
import bubbleSortC from '../llvm/examples/src/sorting/bubble_sort.c?raw';
import hybridSort from '../llvm/examples/src/sorting/hybrid_sort.c?raw';

export const templates = {
  hybrid: {
    label: 'Hybrid sort',
    entry: 'main.c',
    source: hybridSort,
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
