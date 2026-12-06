# POTADOS assembler

`potados-asm` is a dependency-free, importable Python assembler for the
POTADOS Chilled CPU. Addresses are **16-bit word addresses**, matching the CPU
program counter and the ROM's `$readmemh` layout.

The assembler targets the revised ISA with reversed immediates and directional
shifts. Reassemble existing `.hex`, `.bin`, and `.schem` images for this RTL.

## Installation and CLI

```sh
python -m pip install -e ./asm
potados-asm program.asm -o rom.hex
potados-asm program.asm -o listing.hex --format annotated-hex
potados-asm program.asm -o program.bin --format binary
python -m potados_asm program.asm --format bytecode
```

`-` can be used as the source path to read assembly from standard input. If
`-o` is omitted, output is written to standard output.

The CPU Cocotb programs in [`../tb/programs/`](../tb/programs/) are assembly
sources. Their test runners assemble them in Python and preload the resulting
words directly into the simulator's ROM memory before reset; no temporary
`rom.hex` is needed. The CLI output remains useful for FPGA builds and manual
simulations that use the ROM file-loading path.

Output formats:

- `hex`: 16-bit `$readmemh` words, with `@ADDR` records for sparse sections;
- `annotated-hex` or `hex-comments`: the same format with address/source
  comments suitable for debugging;
- `bytecode`: textual big-endian byte pairs such as `0xB0 0x40`;
- `binary`: raw big-endian bytes, including zero-filled gaps between sections.
- `schematic`: gzip-compressed Minecraft ROM schematic (requires the optional
  `schematic` dependencies).

## Minecraft schematic export and Redstonefun upload

Install the optional dependencies, then export or upload directly from assembly:

```sh
python -m pip install -e './asm[schematic]'
potados-asm program.asm --format schematic -o program.schem
potados-asm program.asm --upload --nick YourNick
# Or run from the repository with uv:
uv run --project asm --extra schematic potados-asm program.asm --upload --nick YourNick
```

For the repository workflow, copy `.env.example` to `.env` in the repository
root and fill in your credentials:

```dotenv
REDSTONEFUN_NICK=YourNick
REDSTONEFUN_PASSWORD='YourPassword'
```

Then run `just asm-upload program.asm`. `just` automatically loads `.env`,
which is ignored by Git. Existing environment variables take precedence over
the file. A nickname argument, `just asm-upload program.asm AnotherNick`,
overrides the configured login.

The direct `potados-asm` CLI reads `REDSTONEFUN_NICK` and
`REDSTONEFUN_PASSWORD` from the environment; `.env` loading is provided by
`just`. It also accepts `--nick` and `--pass PASSWORD`. If no password is
provided, interactive uploads prompt for one. For piped input, provide the
password via the environment or `--pass`:

```sh
cat program.asm | potados-asm - --upload --nick YourNick
```

`--upload` generates a schematic, saves it to `cache/<random-name>.schem`,
logs in at `https://redstonefun.pl/login`, uploads through the frontend's
`https://redstonefun.pl/upload` form using the same session cookies, and prints
`/schem load YourNick@<random-name>.schem`. Use `-o program.schem` to choose
the saved and uploaded filename, and `--copy` to copy the load command to the
clipboard (requires a working system clipboard). Upload failures return a
nonzero exit status and leave the generated schematic available locally.
The uploader reads the frontend's file field and hidden form fields, and
confirms the new schematic appears in your profile. A `302` redirect alone
is not treated as a successful upload. Cookies are kept in memory only.

The bundled `POTADOS_ROM_CLEAR_CONSOLE.schem` provides a 1,024-word ROM. Each word
stores 16 bits, most significant bit first: bits advance along negative Z by
2 blocks (starting at local Z=30),
words along negative X by 3 blocks (starting at local X=93), and banks of 32
words along Y by 6 blocks. Zero is
`minecraft:redstone_block`; one is `minecraft:netherite_block`, following the
original POTADOS exporter. Gaps and unused words are zero-filled. Programs
using word addresses above `0x03FF` are rejected. Metadata, offsets, and blocks
outside the ROM cells are preserved. `--template path.schem` selects another
Sponge v2 or v3 template with the same ROM layout.

The default clear-console template preserves its paste offset
`[-124, -20, -28]` and WorldEdit origin metadata. This paste offset is separate
from the local ROM cell offset in `rom.json`.

The mapping is stored in [`src/rom.json`](src/rom.json).
Use `--schematic-config my-rom.json` to override any settings. For example:

```json
{
  "words_per_bank": 32,
  "banks": 32,
  "offset": [93, 0, 30],
  "word_stride": [-3, 0, 0],
  "bank_stride": [0, 6, 0],
  "bit_stride": [0, 0, -2],
  "msb_first": true,
  "low_state": "minecraft:redstone_block",
  "high_state": "minecraft:netherite_block"
}
```

Coordinates use `[x, y, z]`; word capacity is `words_per_bank * banks`.
Out-of-bounds and overlapping ROM cells are rejected.

The Python API also exposes `generate_schematic(result, template=None, config=None)` returning
schematic bytes and `upload_schematic(path, nick, password)` returning the load
command. Normal assembly remains dependency-free.

## Source syntax

Mnemonics and registers are case-insensitive. Labels and constants are
case-sensitive. Comments begin with `;` or `#` and are ignored inside quoted
strings.

```asm
.section vectors, 0x0000
    JMP start

.section data, 0x0040
message:
    .string "Hello; POTADOS!"
    .word 0xBEEF, message

.section code, 0x0100
start:
    LLI R2, %lo(message)
    LUI R3, %hi(message)
    ADDI R2, 1
    JNE R2, ZERO, start
    HALT
```

Supported directives:

- `.org ADDRESS` changes the word location counter;
- `.section NAME, ADDRESS` changes the location and defines `NAME`;
- `.equ NAME, EXPRESSION` defines a constant;
- `.word`/`.dw`, `.byte`/`.db`, and `.string` emit word-addressed data;
- `.space COUNT[, VALUE]` emits reserved/fill words.

Expressions support decimal, binary, octal, and hexadecimal integers,
character literals, symbols, parentheses, unary `+`/`-`, addition/subtraction,
and `%hi()`, `%lo()`, `%rel()`.

Labels can be used directly as immediate values, including forward references.
No special prefix is needed:

```asm
LLI R7, small_label       ; one instruction, if the address fits -128..127
LI  R7, branch_57_return  ; full 16-bit address, including addresses above 127
LEA R7, branch_57_return  ; equivalent address-oriented spelling
LI  R6, branch_57_return + 2
```

These expressions use the label's ROM word address as a normal register value;
the assembler does not reverse its bits. Only the second word of a direct
jump uses the ISA's reversed target encoding. A label at address 421 therefore
loads `0x01A5` with `LI`. Using `LLI` for that address reports an out-of-range
error. `%lo(label)` extracts an unsigned byte, which also must fit the signed
`LLI` range; use `LI` when the complete label address is needed.

Canonical memory and in-place immediate forms are:

```asm
ADDI R2, -1
ADDI R2, R2, -1       ; accepted for clarity; both registers must match
LD   R4, [R2 + 3]
ST   R4, [R2 - 1]
LDSP R4, 8
STSP R4, -8
```

`ADDI`, `LDSP`, and `STSP` accept signed 8-bit immediates (`-128..127`).
`LD`/`ST` displacements are signed 6-bit values (`-32..31`). First-word
immediate fields are reversed: immediate bit 0 occupies instruction bit 11,
bit 1 occupies bit 10, and so on. Source A is the low register field `[2:0]`;
source B is `[5:3]`. See the [ISA reference](../potados_spec.md) for bit layouts.

`NOT DST, SRC` reads source B in `[5:3]`; its source A field `[2:0]` is zero.

`LLI` accepts only `-128..127` and sign-extends its operand: `LLI R2, -1`
loads `0xFFFF`, and `LLI R2, -128` loads `0xFF80`. `LLI R2, 255` is an error.
Use `LI R2, 255` for the positive value `0x00FF`; it expands to
`LUI R2, 1` followed by `ADDI R2, -1`. `LUI` retains byte-pattern operands
and always clears the lower byte.

Shifts use a magnitude from `0..15` and an explicit direction. A shift by zero
copies the source value into the destination:

```asm
RSH  R2, R3, 4   ; R2 = R3 >> 4, zero fill
LSH  R2, R3, 4   ; R2 = R3 << 4
RASH R2, R3, 4   ; R2 = signed(R3) >> 4, sign fill
LASH R2, R3, 4   ; arithmetic left shift
```

`SH`/`ASH` remain aliases using signed amounts from `-15..15` (negative
means right). `MUL` multiplies the unsigned low eight bits of each input.

HALT messages can be written as `HALT SHUT`, `HALT PASS`, `HALT WAIT`,
`HALT ERROR`, `HALT BREAK`, or `HALT ASSERT`, encoding `F001` through `F006`.
`BRAKE` aliases `BREAK`. Bare `HALT`/`HALT NONE` encodes `F000`; a numeric
12-bit extension is also accepted. Named messages can be used alone, such as
`PASS`. The Verilog CPU halts for every message without interpreting it.

Convenience pseudo-instructions keep common code compact. They expand into
ordinary POTADOS ISA instructions, so no RTL support is required:

```asm
LI  R2, 42        ; one word: LLI R2, 42
LI  R3, 0x1234    ; two words: LUI R3, 0x12; ADDI R3, 0x34
LI  R4, 0x12FF    ; two words: LUI R4, 0x13; ADDI R4, -1
LEA R3, table      ; address-oriented spelling of LI
MOV R4, R2        ; ADD R4, R2, ZERO
ADD R4, R2        ; destructive form: ADD R4, R4, R2
LD  R3, R2        ; zero-offset form: LD R3, [R2 + 0]
ST  R3, R2        ; zero-offset form: ST R3, [R2 + 0]
CLR R2            ; LLI R2, 0
INC R2            ; ADDI R2, 1
DEC R2            ; ADDI R2, -1
NEG R4, R2        ; SUB R4, ZERO, R2; ``NEG R2`` is destructive
J loop            ; JMP loop
CALL function     ; JAL R7, function
RET               ; JMPR R7
```

`LI` uses one word for compile-time constants from `-128` through `127`; all
other 16-bit values use the two-word expansion, compensating the upper byte
when the lower byte is negative as a signed ADDI operand. Symbolic `LI` expressions use
the two-word form to keep forward-label addresses stable.

`LD` and `ST` use a bracketed memory operand: `[PTR + IMM]` or
`[PTR - IMM]`. Whitespace inside the brackets is optional.

Direct and conditional jumps emit two words. Labels automatically resolve to
the correct word address.

`JALR DST, SRC` also emits two words: its register-jump encoding followed by
an ignored `0000` dummy word. Both `JAL` and `JALR` save PC+2 (the next
instruction's address) in DST. Do not add padding manually after JALR.
`JMPR` remains one word and saves no return address.

The second word stores the target's 16 bits in reverse order (target bit 0
at word bit 15). For example, `JMP 0x1234` emits `B040 2C48`. This also applies
to `J`, `JAL`, and `CALL`. Label values, `JMPR`/`JALR` register values, and
`.word` data retain ordinary binary order.

```asm
loop:
    ADDI R2, 1
    JNE R2, R3, loop

    JAL R7, function
    HALT

function:
    JMPR R7
```

## Python API

```python
from potados_asm import assemble

result = assemble("LLI R2, 7\nHALT\n", filename="example.asm")
print(result.words)                  # {0: 0x5E02, 1: 0xF000}
print(result.to_hex())
binary = result.to_binary()
symbols = result.symbols
```
