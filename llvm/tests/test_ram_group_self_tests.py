"""Check hardware diagnostic ordering and first-error reports on real RTL."""
from pathlib import Path

import pytest
from potados_asm import assemble, assemble_file
from potados_emulator import CPU

SOURCES = Path(__file__).resolve().parents[2] / "testfiles"
BASE, END = 0x0800, 0x0A00


def groups(variant: str) -> list[list[int]]:
    if variant == "blocks":
        return [list(range(start, start + 16)) for start in range(BASE, END, 16)]
    return [[half + floor * 16 + cell for floor in range(16)]
            for half in (BASE, BASE + 256) for cell in range(16)]


@pytest.mark.parametrize("variant", ["blocks", "floors"])
def test_ram_groups_write_then_check_every_word(variant: str) -> None:
    program = assemble_file(SOURCES / f"ram_{variant}_self_test.asm")
    assert max(program.words) < 1024
    accesses = []

    def observe(event):
        accesses.extend(("ST", access.address, access.value) for access in event.memory_writes)
        accesses.extend(("LD", access.address, access.value) for access in event.memory_reads)

    with CPU(program, ram_low=BASE, ram_high=END - 1) as cpu:
        cpu.run(max_cycles=50_000, trace=observe)
        assert cpu.halt_message == 2 and cpu.registers[7] == 0
        expected = [(operation, address, address - BASE + 1)
                    for group in groups(variant) for operation in ("ST", "LD")
                    for address in group]
        assert accesses == expected
        assert list(cpu.ram[BASE:END]) == list(range(1, 513))
        assert not cpu.io_writes


@pytest.mark.parametrize("variant", ["blocks", "floors"])
@pytest.mark.parametrize("half", [0, 1], ids=["lower", "upper"])
@pytest.mark.parametrize("index", [0, 7, 15], ids=["first", "middle", "last"])
@pytest.mark.parametrize("fault", ["store", "load"])
def test_ram_groups_stop_at_first_mismatch(variant: str, half: int, index: int, fault: str) -> None:
    program = assemble_file(SOURCES / f"ram_{variant}_self_test.asm")
    words = dict(program.words)
    # Start in either physical half, testing its first group. Corrupt this
    # position AND the next one so the report must identify the first error.
    words[program.symbols[f"ram_{variant}_start"]] = assemble(f"LUI R6, {8 + half}").words[0]
    group = groups(variant)[half * 16]
    for slot in range(index, min(index + 2, 16)):
        if fault == "store":
            offset = slot if variant == "blocks" else 0
            instruction = f"ST R0, [R2 + {offset}]"
            label = f"ram_{variant}_store_{slot:02}"
        else:
            instruction = "LD R4, [R2 + 1]"
            label = f"ram_{variant}_check_{slot:02}"
        words[program.symbols[label]] = assemble(instruction).words[0]
    reads, writes = [], []

    def observe(event):
        reads.extend(access.address for access in event.memory_reads)
        writes.extend(access.address for access in event.memory_writes)

    with CPU(words, ram_low=BASE, ram_high=END - 1) as cpu:
        cpu.run(max_cycles=5_000, trace=observe)
        address = group[index]
        assert cpu.halt_message == 4
        assert cpu.registers[2] == address
        assert cpu.registers[5:8] == [address - BASE + 1, group[0], 2]
        actual = 0 if fault == "store" or variant == "floors" or index == 15 else address - BASE + 2
        assert cpu.registers[4] == actual
        assert writes == group
        assert reads == group[:index] + [address + (fault == "load")]
        assert not cpu.io_writes
