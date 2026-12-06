"""Export the 1024-word Minecraft ROM without changing its surrounding blocks."""

from __future__ import annotations

import json
from importlib.resources import files
from io import BytesIO
from pathlib import Path

from .assembler import AssemblyResult


class SchematicError(Exception):
    """A template or program cannot be exported as a ROM schematic."""


def _load_config(path: str | Path | None) -> dict:
    config = json.loads(files("potados_asm").joinpath("rom.json").read_text(encoding="utf-8"))
    if path is not None:
        try:
            overrides = json.loads(Path(path).read_text(encoding="utf-8"))
        except ValueError as error:
            raise SchematicError(f"Invalid ROM config JSON: {error}") from error
        if not isinstance(overrides, dict) or overrides.keys() - config.keys():
            raise SchematicError("ROM config must be an object containing known layout settings")
        config.update(overrides)
    for name in ("words_per_bank", "banks"):
        if type(config[name]) is not int or config[name] <= 0:
            raise SchematicError(f"ROM config {name} must be a positive integer")
    for name in ("offset", "word_stride", "bank_stride", "bit_stride"):
        value = config[name]
        if not isinstance(value, list) or len(value) != 3 or any(type(n) is not int for n in value):
            raise SchematicError(f"ROM config {name} must contain three integer coordinates")
    if type(config["msb_first"]) is not bool:
        raise SchematicError("ROM config msb_first must be a boolean")
    for name in ("low_state", "high_state"):
        if not isinstance(config[name], str) or not config[name]:
            raise SchematicError(f"ROM config {name} must be a block state string")
    if config["low_state"] == config["high_state"]:
        raise SchematicError("ROM config high_state and low_state must differ")
    return config


def _decode_varints(data: bytes | bytearray, count: int) -> list[int]:
    values: list[int] = []
    value = shift = 0
    for byte in data:
        value |= (byte & 0x7F) << shift
        if byte & 0x80:
            shift += 7
            if shift >= 35:
                raise SchematicError("Invalid schematic block palette index")
        else:
            values.append(value)
            value = shift = 0
    if shift or len(values) != count:
        raise SchematicError("Schematic block data does not match its dimensions")
    return values


def _encode_varints(values: list[int]) -> bytearray:
    data = bytearray()
    for value in values:
        while value >= 128:
            data.append((value & 0x7F) | 0x80)
            value >>= 7
        data.append(value)
    return data


def generate_schematic(
    result: AssemblyResult,
    template: str | Path | None = None,
    config: str | Path | None = None,
) -> bytes:
    """Return gzip NBT using MSB-first bits, X word rows, and Y banks.

    Default coordinates are (93 - 3 * (address % 32), 6 * (address // 32), 30 - 2 * bit).
    Gaps and unused words are zero-filled. Sponge v2 and v3 are supported.
    """
    settings = _load_config(config)
    capacity = settings["words_per_bank"] * settings["banks"]
    if result.words and max(result.words) >= capacity:
        raise SchematicError(f"Program exceeds the ROM's {capacity}-word capacity")
    try:
        from nbt import nbt
    except ImportError as error:
        raise SchematicError("Schematic support requires: pip install 'potados-asm[schematic]'") from error

    if template is None:
        raw = files("potados_asm").joinpath("POTADOS_ROM_CLEAR_CONSOLE.schem").read_bytes()
    else:
        raw = Path(template).read_bytes()

    try:
        root = nbt.NBTFile(fileobj=BytesIO(raw))
        schem = root["Schematic"] if "Schematic" in root else root
        version = schem["Version"].value
        if version == 3:
            container, data_key = schem["Blocks"], "Data"
        elif version == 2:
            container, data_key = schem, "BlockData"
        else:
            raise SchematicError(f"Unsupported schematic version: {version}")
        width, height, length = (schem[key].value for key in ("Width", "Height", "Length"))
        low_state, high_state = settings["low_state"], settings["high_state"]
        palette = container["Palette"]
        states = {tag.name: tag.value for tag in palette.tags}
        for state in (low_state, high_state):
            if state not in states:
                states[state] = max(states.values(), default=-1) + 1
                palette.tags.append(nbt.TAG_Int(name=state, value=states[state]))
        if version == 2:
            schem["PaletteMax"].value = max(states.values()) + 1
        blocks = _decode_varints(container[data_key].value, width * height * length)
        visited: set[int] = set()
        for address in range(capacity):
            word = result.words.get(address, 0)
            bank, row = divmod(address, settings["words_per_bank"])
            for bit in range(16):
                x, y, z = (
                    settings["offset"][axis]
                    + row * settings["word_stride"][axis]
                    + bank * settings["bank_stride"][axis]
                    + bit * settings["bit_stride"][axis]
                    for axis in range(3)
                )
                if not (0 <= x < width and 0 <= y < height and 0 <= z < length):
                    raise SchematicError(f"ROM cell ({x}, {y}, {z}) is outside the template dimensions")
                index = x + z * width + y * width * length
                if index in visited:
                    raise SchematicError("ROM config maps multiple bits to the same block")
                visited.add(index)
                shift = 15 - bit if settings["msb_first"] else bit
                blocks[index] = states[high_state if word & (1 << shift) else low_state]
        container[data_key].value = _encode_varints(blocks)
        output = BytesIO()
        root.write_file(fileobj=output)
        return output.getvalue()
    except (KeyError, ValueError, TypeError, EOFError, IndexError, nbt.MalformedFileError) as error:
        raise SchematicError(f"Invalid schematic template: {error}") from error
