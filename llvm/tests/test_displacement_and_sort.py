"""Exercise the new hardware diagnostics using real RTL and independent answers."""
from pathlib import Path

import pytest
from potados_asm import assemble, assemble_file
from potados_emulator import CPU

SOURCES = Path(__file__).resolve().parents[2] / "testfiles"
BASE, END = 0x0800, 0x0A00
SORT_INPUT = [7, 3, 0xFFFF, 1, 0x8000, 42, 3, 0x7FFF,
              0, 255, 256, 2, 0xAAAA, 0x5555, 0x8001, 0xFFFE]


def test_displacement_self_test_all_offsets_and_page_boundaries() -> None:
    path = SOURCES / "displacement_self_test.asm"
    program = assemble_file(path)
    assert len(path.read_text().splitlines()) <= 1000 and max(program.words) < 1024
    writes, reads = [], []

    def observe(event):
        writes.extend((access.address, access.value) for access in event.memory_writes)
        reads.extend(access.address for access in event.memory_reads)

    with CPU(program, ram_low=BASE, ram_high=END - 1) as cpu:
        cpu.run(max_cycles=200_000, trace=observe)
        assert cpu.halt_message == 2 and cpu.registers[7] == 0
        normal = list(range(BASE, END))
        carry = list(range(0x08D0, 0x0910))
        borrow = list(range(0x08E0, 0x0920))
        assert reads == normal + carry + borrow + normal * 3
        reference = [(address, address - BASE + 1) for address in normal]
        inverted = [(address, (address - BASE + 1) ^ 0xFFFF)
                    for address in normal + carry + borrow]
        assert writes == reference + inverted
        assert list(cpu.ram[BASE:END]) == [(index + 1) ^ 0xFFFF for index in range(512)]
        assert not cpu.io_writes


@pytest.mark.parametrize("operation", ["LD", "ST"])
def test_displacement_self_test_detects_independent_address_faults(operation: str) -> None:
    program = assemble_file(SOURCES / "displacement_self_test.asm")
    words = dict(program.words)
    if operation == "LD":
        words[program.symbols["disp_load_n01"]] = assemble("LD R4, [R2 + 0]").words[0]
    else:
        words[program.symbols["disp_store_p01"]] = assemble("ST R5, [R2 + 0]").words[0]
    with CPU(words, ram_low=BASE, ram_high=END - 1) as cpu:
        cpu.run(max_cycles=200_000)
        assert cpu.halt_message == 4
        assert cpu.registers[2] == 0x0820
        if operation == "LD":
            assert cpu.registers[7] == 1
            assert cpu.registers[6] == 0xFFFF  # intended displacement -1
            assert cpu.registers[4:6] == [33, 32]
        else:
            assert cpu.registers[7] == 4
            assert cpu.registers[4:6] == [0xFFDD, 0xFFDE]


def test_bubble_sort_self_test_initializes_sorts_and_verifies() -> None:
    path = SOURCES / "bubble_sort_self_test.asm"
    program = assemble_file(path)
    assert len(path.read_text().splitlines()) <= 1000 and max(program.words) < 1024
    with CPU(program, ram_low=BASE, ram_high=BASE + 15) as cpu:
        cpu.run(max_cycles=50_000)
        assert cpu.halt_message == 2 and cpu.registers[7] == 0
        assert list(cpu.ram[BASE:BASE + 16]) == sorted(SORT_INPUT)
        assert not cpu.io_writes


@pytest.mark.parametrize("values", [
    list(range(16)),
    list(range(15, -1, -1)),
    [7] * 16,
    [0xFFFF, 0] * 8,
], ids=["sorted", "reversed", "equal", "alternating"])
def test_bubble_sort_algorithm_handles_other_arrays(values: list[int]) -> None:
    program = assemble_file(SOURCES / "bubble_sort_self_test.asm")
    # Start at the reusable sort body, with independent data instead of the
    # example initializer. Stop before its example-specific verification.
    with CPU(program, pc=program.symbols["bubble_sort"],
             ram_low=BASE, ram_high=BASE + 15) as cpu:
        for index, value in enumerate(values):
            cpu.write(BASE + index, value)
        cpu.run(max_cycles=50_000, breakpoints={program.symbols["bubble_verify"]})
        assert not cpu.halted and cpu.pc == program.symbols["bubble_verify"]
        assert list(cpu.ram[BASE:BASE + 16]) == sorted(values)
        assert not cpu.io_writes


@pytest.mark.parametrize("index", [0, 7, 15])
def test_bubble_sort_self_test_reports_first_wrong_element(index: int) -> None:
    program = assemble_file(SOURCES / "bubble_sort_self_test.asm")
    expected = sorted(SORT_INPUT)
    with CPU(program, ram_low=BASE, ram_high=BASE + 15) as cpu:
        cpu.run(max_cycles=50_000, breakpoints={program.symbols["bubble_verify"]})
        cpu.write(BASE + index, expected[index] ^ 1)
        if index < 15:
            cpu.write(BASE + index + 1, expected[index + 1] ^ 1)
        cpu.run(max_cycles=50_000)
        assert cpu.halt_message == 4
        assert cpu.registers[7] == index + 1
        assert cpu.registers[2] == BASE + index
        assert cpu.registers[4:6] == [expected[index] ^ 1, expected[index]]
