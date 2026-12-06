# POTADOS C toolchain

Clang preprocesses the source. Our frontend turns it into word-addressed LLVM
IR, and the POTADOS backend turns that into assembly. The project assembler
checks the result and can write a ROM image.

## Build and run

Run from the repo root. You need uv, CMake, Make or Ninja, a C++ compiler,
and Clang. Use Verilator to run the output.

```sh
uv sync
just llvm-build-backend
just llvm-example sample
just llvm-run llvm/examples/build/sample.asm
```

The build pulls the pinned LLVM submodule if needed. The LLVM tools go in
`llvm/build/llvm` and the target module in `llvm/build/potados-backend`.
Use `JOBS=8` to change the build parallelism. If you already built the pinned
LLVM 23 tools, set `LLVM_BUILD` to their build directory. The compile driver
can also find that directory from the CMake cache beside the module.

```sh
uv run python -m llvm.compiler.driver program.c -O2 -o program.asm
uv run python -m llvm.compiler.driver program.c -Oz -o program.hex
uv run potados-emulator debug program.asm
```

The driver accepts `.c`, `.ll`, and `.bc`. IR inputs need the
`potados.word-addressed=1` module flag and the target's word-memory operations.
Use `--no-runtime` for self-contained programs. `just c-compile` does that
and defaults to `-Oz`. Use `--verbose` to see the tool commands or
`--llc-flag=FLAG` to pass an option to the backend.

The build script accepts `LLVM_BUILD`, `POTADOS_BUILD`, `JOBS`, `BUILD_TYPE`,
and `LLVM_TARGETS`. The driver also accepts `POTADOS_MODULE`, `CLANG`,
`OPT`, `LLC`, `LLVM_LINK`, and `POTADOS_EXTRA_FLAGS`.

## C on POTADOS

A C byte is a 16-bit RAM cell. `char`, `short`, `int`, and pointers take one
cell. `long` takes two and `long long` takes four. Plain `char` is signed.
`size_t` is unsigned int and `ptrdiff_t` is int. The supplied `stdint.h`
has 16-, 32-, and 64-bit types. Pointer arithmetic and routines such as
`memset` count cells. A struct with three one-cell members takes three cells.

```c
volatile int *io = (volatile int *)0x8000;
io[0] = 42;  /* 0x8000 */
io[1] = 99;  /* 0x8001 */
```

The default RAM window is `0x0800..0x09FF`. The RTL routes data addresses
outside the RAM window to the I/O bus. `potados.h` also provides
`potados_mmio_read` and `potados_mmio_write`. ROM and data RAM have separate
address spaces. Function pointers are ROM word addresses.

| Register | Use |
| --- | --- |
| ZERO | Constant zero |
| SP | Next free stack word |
| R2–R5 | Caller-saved argument and result words, low word first |
| R6 | Reserved for instruction expansion |
| R7 | Link register, reusable after saving the incoming link |

The stack starts at `0x0800` and grows up. Extra arguments go at SP−1, SP−2,
and so on at callee entry. JAL and JALR save PC+2. The assembler supplies
JALR's second word. The backend puts globals at the high end of RAM and
initializes them before calling `main`. Keep the stack below the globals.
Use `--llc-flag=-potados-initial-sp=ADDRESS` and
`--llc-flag=-potados-ram-end=END` for a different RAM window. The end is
exclusive. Startup ends with `HALT SHUT` and leaves the result in R2.

The frontend handles a freestanding subset of C. Variadic calls, by-value
aggregate calls, VLAs, and over-aligned stack objects are unsupported.
The CPU's floating-point operations are not implemented. See the [ISA](../potados_spec.md).

## Where things are

- `compiler/` has the Python driver, the C-to-IR frontend, the target headers,
  and the runtime. The runtime supplies arithmetic, memory and MMIO helpers.
- `potados-backend/` has the LLVM target. The `.td` files describe the
  registers and instructions. `PotadosISelLowering.cpp` handles the call ABI
  and lowering. `PotadosAsmPrinter.cpp` handles expansion and startup.
- `examples/src/` has `language/`, `hardware/`, and `sorting/`. The
  `llvm-example` recipe takes the C filename without its directory or suffix.
- `tests/` has compiler and RTL integration tests. Run `just llvm-test` to
  require the LLVM backend, or `uv run pytest -q llvm/tests` to allow compiler
  tests to skip when the backend is missing.

## Debugging the backend

Keep the `*.frontend.ll`, `*.optimized.ll`, and `*.asm` files from a failing
compile. `opt` loads the target module and promotes eligible native integer
locals before running its normal optimization pipeline. Volatile operations
and escaped addresses stay in memory. The backend handles LLVM's private
octet-based spill/frame bookkeeping separately from C's word addresses.

For a codegen failure, rerun `llc` with the command printed by `--verbose`.
The target is `-march=potados_chilled`. Keep `-verify-machineinstrs` enabled.
Use the [RTL debugger](../potados-emulator/README.md) to check the emitted program.
The hardware MUL uses the low eight bits of each operand, so full-width C
multiplication needs an expansion.
