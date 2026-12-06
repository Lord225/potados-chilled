# POTADOS Chilled

A 16-bit CPU for Minecraft redstone, with a SystemVerilog implementation for
Tang Nano FPGAs and simulation. Write a program in C or assembly, run it against
the CPU RTL, or turn it into a Minecraft ROM schematic.
[Instruction set](potados_spec.md)

## What's in the repo

| Directory | Contents |
| --- | --- |
| [asm](asm/README.md) | Assembler, ROM schematic exporter, and RedstoneFUN upload |
| [llvm](llvm/README.md) | Freestanding C frontend, LLVM backend, target headers, and C examples |
| [potados-emulator](potados-emulator/README.md) | Verilator-based RTL emulator and debugger |
| [potados-online-compiler](potados-online-compiler/README.md) | potaDOS clang, a browser IDE with local and Docker setup |
| [rtl](rtl) and [constraints](constraints) | SystemVerilog CPU and Tang Nano pin constraints |
| [tb](tb) and [testfiles](testfiles) | cocotb testbenches and assembly stress programs |
| [editors](editors/vscode-potados/README.md) | VS Code extension for POTADOS assembly syntax highlighting |

## Setup

Install `uv` and `just`, then run these commands from the repo root.

```sh
uv sync
just --list
```

## Minecraft ROMs

Generate a schematic from an assembly file.

```sh
just schematic demo.asm demo.schem
```

To build C programs, install Clang, CMake, Make or Ninja, and a C++ compiler.
`just llvm-build` builds the pinned LLVM tools and the POTADOS backend.
If you already have the pinned LLVM build, set `LLVM_BUILD` to its directory
and run `just llvm-build-backend`. [LLVM build guide](llvm/README.md)

```sh
just llvm-build
just c-compile llvm/examples/src/language/sample.c build/sample.asm
just schematic build/sample.asm build/sample.schem
```

`just c-compile` builds self-contained programs and defaults to `-Oz`.
Pass `-O3` after the output path to change the optimization level.
`just llvm-quicksort-schematic` builds the backend and generates a ready-made
quicksort ROM.

For RedstoneFUN uploads, copy `.env.example` to `.env` and set
`REDSTONEFUN_NICK` and `REDSTONEFUN_PASSWORD`. Both recipes print the MROWW
`//load` command. C uploads save their assembly, IR, and schematic under
`build/c-upload/`. [Assembler and ROM layout](asm/README.md)

```sh
just asm-upload demo.asm
just c-upload llvm/examples/src/sorting/quicksort.c
```

## Simulate, test, or build for Tang Nano

Put the OSS CAD Suite tools on your `PATH` for Verilator and FPGA builds.
`just assemble` makes `build/rom.hex` from `demo.asm`. The C example above
returns 42 in R2. [Emulator and debugger](potados-emulator/README.md)

```sh
just assemble
just llvm-run build/rom.hex
just llvm-run build/sample.asm
just test
just build
```

`just build` writes `build/top.fs` for the Tang Nano 9K. Use `just program`
to load it or `just flash` to write it to flash. Use `just test-asm` for
assembler tests and `just llvm-test` for compiler integration tests.

VS Code uses the root `.venv`. Run `uv run ruff check` and
`uv run basedpyright` for code checks.
