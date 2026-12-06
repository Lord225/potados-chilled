import json
from io import BytesIO
from pathlib import Path

import pytest
from potados_asm import SchematicError, assemble, generate_schematic
from potados_asm.schematic import _decode_varints, _encode_varints

nbt = pytest.importorskip("nbt.nbt")


def test_rom_bits_sparse_addresses_and_template_preservation():
    result = assemble(".word 0x8001\n.org 31\n.word 0xFFFF, 0x4000\n.org 1023\n.word 1")
    root = nbt.NBTFile(fileobj=BytesIO(generate_schematic(result)))
    schem = root["Schematic"]
    template = nbt.NBTFile(str(Path(__file__).parents[1] / "src/POTADOS_ROM_CLEAR_CONSOLE.schem"), "rb")["Schematic"]
    palette = {tag.name: tag.value for tag in schem["Blocks"]["Palette"].tags}
    width, length = schem["Width"].value, schem["Length"].value
    blocks = _decode_varints(schem["Blocks"]["Data"].value, width * length * schem["Height"].value)
    original = list(template["Blocks"]["Data"].value)
    for address in range(1024):
        reconstructed = 0
        for bit in range(16):
            index = 93 - 3 * (address % 32) + (30 - 2 * bit) * width + 6 * (address // 32) * width * length
            reconstructed = (reconstructed << 1) | (blocks[index] == palette["minecraft:netherite_block"])
            original[index] = blocks[index]
        assert reconstructed == result.words.get(address, 0)
    assert blocks == original  # Every non-ROM block is preserved.
    assert schem["Metadata"].pretty_tree() == template["Metadata"].pretty_tree()
    assert list(schem["Offset"].value) == list(template["Offset"].value)


def test_rom_capacity():
    with pytest.raises(SchematicError, match="1024-word"):
        generate_schematic(assemble(".org 1024\nHALT"))


def test_multibyte_palette_indices_and_truncated_data():
    values = [0, 127, 128, 255, 16384]
    assert _decode_varints(_encode_varints(values), len(values)) == values
    with pytest.raises(SchematicError):
        _decode_varints(bytearray([128]), 1)
    with pytest.raises(SchematicError):
        _decode_varints(bytearray([0]), 2)


def test_sponge_v2_export(tmp_path):
    root = nbt.NBTFile(str(Path(__file__).parents[1] / "src/POTADOS_ROM_CLEAR_CONSOLE.schem"), "rb")
    schem = root["Schematic"]
    blocks = schem["Blocks"]
    palette, data = blocks["Palette"], blocks["Data"]
    del schem["Blocks"]
    data.name = "BlockData"
    schem.tags.extend([palette, data, nbt.TAG_Int(name="PaletteMax", value=2)])
    schem["Version"].value = 2
    path = tmp_path / "v2.schem"
    root.write_file(str(path))
    exported = nbt.NBTFile(fileobj=BytesIO(generate_schematic(assemble("HALT"), path)))["Schematic"]
    assert exported["Version"].value == 2
    assert exported["PaletteMax"].value == 3
    assert exported["Palette"]["minecraft:netherite_block"].value == 2


def test_config_changes_bit_order_and_states(tmp_path):
    path = tmp_path / "rom.json"
    path.write_text(json.dumps({"msb_first": False, "high_state": "minecraft:air"}))
    schem = nbt.NBTFile(fileobj=BytesIO(generate_schematic(assemble(".word 1"), config=path)))["Schematic"]
    assert schem["Blocks"]["Data"].value[93 + 30 * 94] == schem["Blocks"]["Palette"]["minecraft:air"].value
    assert schem["Blocks"]["Data"].value[93 + 28 * 94] == schem["Blocks"]["Palette"]["minecraft:redstone_block"].value


@pytest.mark.parametrize("settings", [
    {"bit_stride": [0, 0, 0]},
    {"offset": [-1, 0, 0]},
    {"word_stride": [4, 0, 0]},
    {"banks": 0},
    {"msb_first": "yes"},
    {"unknown": 1},
])
def test_invalid_config(tmp_path, settings):
    path = tmp_path / "rom.json"
    path.write_text(json.dumps(settings))
    with pytest.raises(SchematicError):
        generate_schematic(assemble("HALT"), config=path)
