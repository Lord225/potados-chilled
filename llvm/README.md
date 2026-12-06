# POTADOS C toolchain

A small C compiler for the [POTADOS CPU](../potados_spec.md). It takes freestanding C and emits assembly or a ROM image.

## How it works

Clang preprocesses C. The Python frontend in `compiler/` emits LLVM IR for a machine with 16-bit addressable words. LLVM's `opt` optimizes it, then `llc` uses `potados-backend/` to emit assembly. The project assembler turns that into ROM words.

## Build from source

You need Git, uv, just, Clang, CMake, Make, and a C/C++ compiler.

From the repo root, run

```sh
uv sync
just llvm-build
```

This fetches the pinned LLVM submodule if needed and builds LLVM and the POTADOS backend. Use `JOBS=8 just llvm-build` for a parallel build with eight jobs.

## Try it

Install Verilator to run programs or tests. From the repo root, run

```sh
just llvm-example sample
just llvm-run llvm/examples/build/sample.asm
just llvm-test
```

For your own C file, give it a `main` and compile it with

```sh
uv run python -m llvm.compiler.driver program.c -O2 -o program.asm
just llvm-run program.asm
```

Use `-o program.hex` for a ROM image, `-Oz` to optimize for size, or `uv run potados-emulator debug program.asm` to step through the assembly.

On POTADOS, a C byte is one 16-bit RAM cell. Pointer arithmetic moves in cells, so adding 1 to an `int *` advances one RAM address.
