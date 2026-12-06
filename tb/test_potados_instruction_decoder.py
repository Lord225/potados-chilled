from __future__ import annotations

import os
from pathlib import Path

import cocotb
import pytest
from cocotb.triggers import Timer
from cocotb_tools.runner import get_runner

PROJECT_ROOT = Path(__file__).resolve().parents[1]
RTL_DIR = PROJECT_ROOT / "rtl"
SIM_BUILD = PROJECT_ROOT / "build" / "sim" / "potados_instruction_decoder"


async def _expect(dut, word, *, dst, immediate=0, high=0, valid=0, long=0):
    dut.instruction_low.value = word
    dut.instruction_high.value = high
    dut.high_valid.value = valid
    await Timer(1, unit="ns")
    decoded = int(dut.decoded_instruction.value)
    assert (decoded >> 30) & 15 == word >> 12
    assert (decoded >> 27) & 7 == dst
    assert (decoded >> 24) & 7 == (word >> 6) & 7
    assert (decoded >> 21) & 7 == word & 7       # source A is the low field
    assert (decoded >> 18) & 7 == (word >> 3) & 7
    assert (decoded >> 2) & 0xFFFF == immediate
    assert (decoded >> 1) & 1 == (long and not valid)
    assert decoded & 1 == long


@cocotb.test()
async def flat_fixed_instruction_decoding(dut):
    # Literal ISA words, independent of the assembler.
    for word, dst in [
        (0x0000, 0),                              # NOP
        (0b0000_101_001_101_100, 5),              # ADD R5, R4, R5
        (0b0000_100_110_011_000, 4),              # NOT R4, R3 (source B)
        (0b0001_110_011_010_111, 6),              # SGE R6, R7, R2
        (0b1100_110_010_000_000, 6),              # POP R6
        (0b1110_011_001_001_010, 3),              # FADD R3, R2, SP
    ]:
        await _expect(dut, word, dst=dst)
    for message in range(8):
        await _expect(dut, 0xF000 | message, dst=0, immediate=0xF000 | message)


@cocotb.test()
async def flat_immediate_edge_case_decoding(dut):
    # Reversed IMM8: 1, -1, +127, -128. Bit 3 is reserved or selects LUI.
    for opcode in (4, 8, 9):
        for field, value in [(0x800, 1), (0xFF0, 0xFFFF), (0xFE0, 127), (0x010, 0xFF80)]:
            await _expect(dut, opcode << 12 | field | 2, dst=2, immediate=value)
    for selector in (0, 8):
        for field, value in [(0x800, 1), (0x010, 128), (0xFF0, 255), (0xA50, 0xA5)]:
            expected = value if selector or value < 128 else value | 0xFF00
            await _expect(dut, 0x5000 | field | selector | 2, dst=2, immediate=expected)
    # Reversed IMM6: +1, -1, +31, -32.
    for opcode in (6, 7):
        for field, value in [(0x800, 1), (0xFC0, 0xFFFF), (0xF80, 31), (0x040, 0xFFE0)]:
            await _expect(dut, opcode << 12 | field | 0x1A, dst=2, immediate=value)
    # Four-bit shift magnitude plus direction. Exercise every immediate bit.
    for opcode in (2, 3):
        for field, amount in [(0x000, 0), (0x800, 1), (0x400, 2), (0x200, 4), (0x100, 8), (0xF00, 15)]:
            await _expect(dut, opcode << 12 | field | 0x40 | 0x1A, dst=2, immediate=(-amount) & 0xFFFF)
            await _expect(dut, opcode << 12 | field | 0x80 | 0x1A, dst=2, immediate=amount)


@cocotb.test()
async def flat_long_instruction_decoding(dut):
    # JALR needs its dummy word, but never interprets its value as a target.
    for valid in (0, 1):
        for dummy in (0x0000, 0xF004, 0xFFFF):
            await _expect(dut, 0xDE81, dst=7, high=dummy, valid=valid, long=1)
    # JMPR remains one word even when a following word is available.
    await _expect(dut, 0xD041, dst=0, high=0xFFFF, valid=1)
    for instruction in (0xA0C0, 0xB040):
        for bit in range(16):
            await _expect(dut, instruction, dst=0,
                          immediate=1 << (15 - bit), high=1 << bit, valid=1, long=1)
    for valid in (0, 1):
        # JGE R4, SP, 0xBEEF
        await _expect(dut, 0b1010_000_011_001_100, dst=0,
                      immediate=0xBEEF, high=0xF77D, valid=valid, long=1)
    # JAL R5, 0x1234: destination in bits [11:9].
    await _expect(dut, 0b1011_101_010_000_000, dst=5,
                  immediate=0x1234, high=0x2C48, valid=1, long=1)


@pytest.fixture(scope="module")
def instruction_decoder_runner():
    runner = get_runner(os.getenv("SIM", "verilator"))
    runner.build(
        sources=[RTL_DIR / "potados_instruction_decoder.sv"],
        includes=[RTL_DIR], hdl_toplevel="potados_instruction_decoder",
        build_dir=SIM_BUILD, always=True,
    )
    return runner


@pytest.mark.parametrize("testcase", [
    "flat_fixed_instruction_decoding", "flat_immediate_edge_case_decoding", "flat_long_instruction_decoding",
])
def test_instruction_decoder(instruction_decoder_runner, testcase):
    instruction_decoder_runner.test(
        hdl_toplevel="potados_instruction_decoder", test_module=__name__,
        build_dir=SIM_BUILD, test_filter=testcase,
    )
