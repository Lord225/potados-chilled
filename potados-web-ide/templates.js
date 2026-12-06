import bubbleSort from '../asm/examples/bubble_sort.asm?raw';
import collatz from '../asm/examples/collatz.asm?raw';
import collatzC from '../llvm/examples/src/language/collatz.c?raw';
import average from '../llvm/examples/src/language/average.c?raw';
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
  average: {
    label: 'Average (FPU)',
    entry: 'average.c',
    source: average,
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
