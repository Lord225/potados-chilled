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

This fetches the pinned LLVM submodule if needed and builds LLVM and the POTADOS backend.

To try it, run `just llvm-example sample`. The output is `llvm/examples/build/sample.asm`.
