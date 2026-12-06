# POTADOS Chilled

A 16-bit CPU for Minecraft redstone, with SystemVerilog for the FPGA and
simulator. There’s an assembler, a small C compiler, and a debugger that runs
the RTL. The [instruction set](potados_spec.md) has the encodings.

## Build and test

Install uv and just. Put the OSS CAD Suite tools on your PATH for Verilator and
FPGA builds. Run this from the repo root.

```sh
uv sync
just test
just build
```

VS Code uses the root `.venv`. Ruff handles Python formatting and imports.
Run `uv run ruff check` and `uv run basedpyright` from the root to check them.

`just assemble` makes `build/rom.hex` from `demo.asm`. The FPGA recipe uses the
Tang Nano 9K constraints and writes `build/top.fs`. Use `just program` to load
it or `just flash` to write it to flash.

## Run a program

```sh
just assemble
just llvm-run build/rom.hex
```

For C, install Clang, CMake and a C++ compiler, then build the backend.

```sh
just llvm-build-backend
just llvm-example sample
just llvm-run llvm/examples/build/sample.asm
```

The sample returns 42 in R2. The compiler build and calling convention are
in the [LLVM README](llvm/README.md). Debugger commands are in the
[emulator README](llvm/potados-emulator/README.md).

## Minecraft ROMs

```sh
just schematic demo.asm demo.schem
```

For Redstonefun uploads, copy `.env.example` to `.env` and set
`REDSTONEFUN_NICK` and `REDSTONEFUN_PASSWORD`.

```sh
just asm-upload demo.asm
just c-upload llvm/examples/src/sorting/quicksort.c
```

C uploads are for self-contained programs and default to `-Oz`. Pass
`-O3` after the source to override it. The upload prints the Minecraft
`/schem load` command. C uploads leave the assembly, IR, and schematic in
`build/c-upload/`. See the [assembler README](asm/README.md) for ROM layout
overrides and direct CLI use.
