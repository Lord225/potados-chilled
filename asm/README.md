# POTADOS assembler

Run from the repo root.

```sh
uv sync
uv run potados-asm demo.asm -o demo.hex
just schematic demo.asm demo.schem
just test-asm
```

Hex is the default. Use `--format annotated-hex` for a listing or
`--format binary` for big-endian words. Use `-` for stdin. With no `-o`,
the output goes to stdout.

## Assembly

```asm
    LI R2, 42
    ST R2, [R3 + 1]
    HALT PASS
```

Registers and mnemonics are case-insensitive. Labels are case-sensitive.
Use `LI` or `LEA` for a full word or label address. `LLI` takes a signed
8-bit immediate. Comments start with `;` or `#`.

Use `.org` or `.section` to set the word address, `.equ` for constants,
and `.word`, `.byte`, `.string`, or `.space` for data. See the
[instruction set](../potados_spec.md) for encodings and operand ranges.

## Minecraft

The bundled template holds 1,024 words. The layout is in [rom.json](src/rom.json).
Use `--schematic-config my-rom.json` for layout overrides or
`--template other.schem` for a different Sponge v2 or v3 template.

For Redstonefun, copy `.env.example` to `.env` and set `REDSTONEFUN_NICK`
and `REDSTONEFUN_PASSWORD`.

```sh
just asm-upload demo.asm
uv run potados-asm demo.asm --upload --copy
```

`just` loads `.env`. For the direct CLI, set the environment variables
in your shell or pass `--nick` and enter the password when prompted.
Uploads default to a local copy in `cache/potados/`. Use `-o` for a custom
local path. The CLI prints the MROWW `//load` command and `--copy` puts it
on the clipboard.

## Python

```python
from potados_asm import assemble

result = assemble("LI R2, 42\nHALT")
print(result.words)
```

Standalone installs use `pip install -e ./asm`. Install `./asm[schematic]`
for Minecraft export and upload.
