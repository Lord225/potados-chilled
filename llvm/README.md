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
uv run python -m llvm.compiler.driver program.c -o program.asm
just llvm-run program.asm
```

The compiler defaults to `-O3` for speed. With `-Oz`, it assembles both the size-oriented and `-O3` candidates and keeps the smaller ROM. Runtime linking includes the helpers referenced by the generated code and their dependencies. Pass another level, such as `-O2`, to override it. Use `-o program.hex` for a ROM image or `uv run potados-emulator debug program.asm` to step through the assembly.

Try `just llvm-example newton_sqrt` to see Newton's method in binary16. With the driver, pass `--fast-math` to allow changes to rounding, signed zero, NaN and infinity behavior. The bundled RTL decodes the FPU instructions and returns zero for their results.

On POTADOS, a C byte is one 16-bit RAM cell. Pointer arithmetic moves in cells, so adding 1 to an `int *` advances one RAM address.

Optimized builds can embed reads from a `static const` table as instruction immediates when LLVM can determine the index. For small fixed-length loops like the Hello World bitmap traversal, this can save data RAM and startup ticks at the cost of a larger ROM. A table that still needs a runtime address is initialized in RAM.

## Doom Nano

In the web IDE, choose **Project → New project → Doom Nano**, open the emulator
and select **Unlimited**. Tap left/right to turn, up to walk and down to fire.
Release between taps. The upper left shows shield strength and the upper right
shows remaining sentries. Down restarts after a check mark (win) or X (loss).

To build and play through both endings in the IDE emulator from the repository root, run

```sh
npm --prefix potados-web-ide run build:wasm
uv run python -m llvm.compiler.driver llvm/examples/src/hardware/doom_nano.c -Oz -o build/doom_nano.hex
node potados-web-ide/tests/doom-nano.mjs build/doom_nano.hex
```

This turn-based C example uses an original map and artwork. It draws on
[daveruiz’s doom-nano](https://github.com/daveruiz/doom-nano/tree/234640478b38f16558b34b543ef6ff14b72e3fb2)
and [Lode Vandevenne’s raycasting tutorial](https://lodev.org/cgtutor/raycasting.html).
The [POTADOS license](../LICENSE.txt) applies to the new implementation.
The referenced Arduino revision has no project-wide license file.
