# POTADOS Chilled

A 16-bit CPU for Minecraft redstone. The same SystemVerilog runs on a Tang Nano
and in the RTL simulator. [Instruction set](potados_spec.md)

Install uv and just, then run `uv sync` from the repo root. Put OSS CAD Suite
on your PATH for simulation and FPGA builds.

## Run something

```sh
just assemble
just llvm-run build/rom.hex
just test
```

`just build` makes the Tang Nano 9K bitstream. Use `just program` to load it
or `just flash` to write it to flash. [RTL debugger](potados-emulator/README.md)

## Minecraft ROMs

```sh
just schematic demo.asm demo.schem
just llvm-build-backend
just c-compile llvm/examples/src/language/sample.c build/sample.asm
just schematic build/sample.asm build/sample.schem
```

Copy `.env.example` to `.env` and fill in your RedstoneFUN login to use
`just asm-upload demo.asm` or `just c-upload path/to/program.c`.
[Assembler and ROM layout](asm/README.md) · [C toolchain](llvm/README.md)

## Browser IDE

```sh
docker compose up --build -d
```

Open [the IDE](http://127.0.0.1:4175/). [Docker and host setup](potados-online-compiler/README.md)

Run `just --list` for the other commands. [VS Code syntax extension](editors/vscode-potados/README.md)
