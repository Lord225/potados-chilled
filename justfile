set shell := ["zsh", "-cu"]
set dotenv-load := true
set positional-arguments

default: build

assemble:
    mkdir -p build
    uv run potados-asm demo.asm -o build/rom.hex

# Compile an assembly source, save a schematic, and upload it to Redstonefun.
asm-upload source nick="" config="asm/src/rom.json" output="":
    uv run potados-asm {{quote(source)}} --upload --nick {{quote(nick)}} --schematic-config {{quote(config)}} {{if output == "" { "" } else { "-o " + quote(output) } }}

# Compile and upload C. After the source, pass [nick [config]] and compiler flags.
c-upload source *args:
    #!/usr/bin/env bash
    set -eu
    source=$1
    shift
    nick=""
    config="asm/src/rom.json"
    if [[ $# -gt 0 && $1 != -* ]]; then nick=$1; shift; fi
    if [[ $# -gt 0 && $1 != -* ]]; then config=$1; shift; fi
    name={{quote(file_stem(source))}}
    mkdir -p build/c-upload
    work=$(mktemp -d "build/c-upload/$name.XXXXXXXXXX")
    just c-compile "$source" "$work/$name.asm" "$@" --format asm
    just asm-upload "$work/$name.asm" "$nick" "$config" "$work/${work##*.}.schem"

# Generate a schematic locally without uploading it.
schematic source output config="asm/src/rom.json":
    uv run potados-asm {{quote(source)}} --format schematic -o {{quote(output)}} --schematic-config {{quote(config)}}

test-asm:
    uv run pytest -q asm/tests

build: assemble
    # Defer ROM initialization until the board parameters are applied.
    # The current OSS CAD Suite apycula packer cannot encode a DSP attribute
    # emitted for inferred MULT18X18 cells.  Keep MUL functional in LUT/ALU
    # fabric until that toolchain issue is fixed.
    yosys -p "read_verilog -sv -defer rtl/top.sv; synth_gowin -top top -json build/top.json -family gw1n -nodsp"
    nextpnr-himbaechel --json build/top.json --write build/top_pnr.json --device GW1NR-LV9QN88PC6/I5 --vopt family=GW1N-9C --vopt cst=constraints/tangnano9k.cst --freq 27
    gowin_pack -d GW1N-9C -o build/top.fs build/top_pnr.json

test:
    uv run pytest -q

program: build
    openFPGALoader -b tangnano9k build/top.fs

flash: build
    openFPGALoader -b tangnano9k -f build/top.fs

clean:
    rm -rf build

# Build LLVM and the out-of-tree POTADOS target.
llvm-build:
    uv run python llvm/build_toolchain.py all

# Build the POTADOS backend against LLVM 23.
llvm-build-backend:
    uv run python llvm/build_toolchain.py backend

# Compile a self-contained C file to MC assembly. Use -O3 to optimize for speed.
c-compile source output *flags:
    #!/usr/bin/env bash
    set -eu
    source=$1
    output=$2
    shift 2
    default_opt=("${C_OPT:--Oz}")
    for flag in "$@"; do
        case "$flag" in -O[0123sz]) default_opt=(); break ;; esac
    done
    exec env -u POTADOS_MODULE uv run python -m llvm.compiler.driver "$source" --no-runtime "${default_opt[@]}" "$@" -o "$output"

# Build the backend and generate the quicksort ROM locally.
llvm-quicksort-schematic: llvm-build-backend
    just c-compile llvm/examples/src/sorting/quicksort.c llvm/examples/build/quicksort-mc/quicksort.asm
    just schematic llvm/examples/build/quicksort-mc/quicksort.asm llvm/examples/build/quicksort-mc/quicksort.schem

# Compile a maintained C example.
llvm-example name="sample" opt="-O2":
    #!/usr/bin/env bash
    set -eu
    shopt -s nullglob
    sources=(llvm/examples/src/*/{{quote(name)}}.c)
    if [[ ${#sources[@]} != 1 ]]; then
        printf 'Expected one source for example %s\n' {{quote(name)}} >&2
        exit 1
    fi
    uv run python -m llvm.compiler.driver "${sources[0]}" -o {{quote("llvm/examples/build/" + name + ".asm")}} {{quote(opt)}}

# Execute a generated image on the CPU RTL using cocotb and Verilator.
llvm-run program cycles="1000000":
    uv run potados-emulator run {{quote(program)}} --max-cycles {{quote(cycles)}}

# Require a built compiler and run the RTL simulator and compiler integration checks.
llvm-test:
    POTADOS_REQUIRE_BACKEND=1 uv run pytest -q llvm/tests
