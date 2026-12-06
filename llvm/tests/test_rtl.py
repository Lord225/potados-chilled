"""Compiler output executes in the cocotb/Verilator wrapper of potados.sv.

Expected values are independent Python calculations. The trace assertions inspect
real fetch, execute, writeback, and memory signals rather than another CPU model.
"""
from __future__ import annotations

from collections.abc import Callable
from pathlib import Path

import pytest
from potados_asm import assemble_file
from potados_emulator import CPU

RTL_PROGRAMS = (
    ("multiply_and_shift", """
        typedef unsigned short u16;
        volatile u16 a=0xFEDC, b=0xBEEF, shift=5;
        int main(void) { return (u16)(a*b) ^ (u16)(a << shift) ^ (b >> shift); }
    """, ((0xFEDC * 0xBEEF) ^ (0xFEDC << 5) ^ (0xBEEF >> 5)) & 0xFFFF),
    ("characters_and_calls", """
        typedef unsigned short u16;
        volatile unsigned char values[]={0x81,0x12,0xFF,0x7F};
        __attribute__((noinline)) u16 sum(u16 n) {
            if (!n) return 0;
            return values[n-1] + sum(n-1);
        }
        int main(void) { values[1] ^= 0xF0; return sum(4); }
    """, 0x81 + (0x12 ^ 0xF0) + 0xFF + 0x7F),
    ("stack_arguments", """
        typedef unsigned short u16;
        volatile u16 n=3;
        __attribute__((noinline)) u16 many(u16 a,u16 b,u16 c,u16 d,u16 e,u16 f) {
            volatile u16 local[150]; local[0]=a+b; local[149]=e+f;
            return local[0]+local[149]+c+d;
        }
        int main(void) { return many(n,5,7,11,13,17); }
    """, 56),
)


@pytest.mark.parametrize(("name", "source", "expected"), RTL_PROGRAMS,
                         ids=[item[0] for item in RTL_PROGRAMS])
def test_compiled_program_on_rtl(
    compile_program: Callable[..., Path], tmp_path: Path,
    name: str, source: str, expected: int,
) -> None:
    output = compile_program(source, tmp_path, opt="O2", name=name)
    program = assemble_file(output)
    records = []
    with CPU(program) as cpu:
        cpu.run(max_cycles=200_000, trace=records.append)
        assert cpu.halted
        assert cpu.registers[2] == expected
        assert cpu.registers[1] == 0x0800
        assert cpu.cycles > 0 and records
        assert any(event.fetch_accepted for event in records)
        assert any(event.execute_valid for event in records)
        assert any(event.register_writes for event in records)
        writes = [write for event in records for write in event.memory_writes if not write.io]
        assert writes, "Startup and stack stores must be visible on the real RAM interface"
        if name == "multiply_and_shift":
            assert any(event.fetch_accepted and (event.fetch_low & 0xF1C0) == 0x01C0
                       for event in records), "Expanded multiplication should execute native MUL"
        elif name == "characters_and_calls":
            word_address = program.symbols["values"]
            assert list(cpu.ram[word_address:word_address + 4]) == [0x81, 0xE2, 0xFF, 0x7F]
            assert any(write.address == word_address + 1 and write.value == 0xE2 for write in writes)
            assert any(0x0800 <= write.address < word_address for write in writes), "Recursive calls must save real stack state"
        else:
            stack_addresses = {write.address for write in writes if 0x0800 <= write.address < program.symbols["n"]}
            assert len(stack_addresses) >= 4, "Outgoing arguments, locals, and links must reach physical RAM"


@pytest.mark.parametrize("opt", ["O0", "O1", "O2", "O3", "Os"])
def test_native_c_pointer_mmio_addresses_reach_the_real_bus(
    compile_program: Callable[..., Path], tmp_path: Path, opt: str,
) -> None:
    source = """
        _Static_assert(sizeof(char) == 1, "native C byte");
        _Static_assert(sizeof(int) == 1, "16-bit int");
        _Static_assert(sizeof(void *) == 1, "16-bit pointer");
        _Static_assert(__CHAR_BIT__ == 16, "16-bit char");
        int main(void) {
            volatile int *io = (volatile int *)0x8000;
            io[0] = 42;
            io[1] = 99;
            return io[0] == 42 && io[1] == 99 && (unsigned short)&io[1] == 0x8001;
        }
    """
    output = compile_program(source, tmp_path, opt=opt, name="direct_pointer_mmio")
    records = []
    with CPU(assemble_file(output)) as cpu:
        cpu.run(max_cycles=200_000, trace=records.append)
        assert cpu.halted and cpu.registers[2] == 1
        assert cpu.registers[1] == 0x0800
        assert cpu.io_writes == [(0x8000, 42), (0x8001, 99)]
        reads = {(read.address, read.value) for event in records
                 for read in event.memory_reads if read.io}
        assert {(0x8000, 42), (0x8001, 99)} <= reads


@pytest.mark.parametrize("opt", ["O0", "O2", "Oz"])
def test_native_pointer_parity_is_not_inferred_from_llvm_storage_alignment(
    compile_program: Callable[..., Path], tmp_path: Path, opt: str,
) -> None:
    source = """
        volatile unsigned int head = 42;
        volatile unsigned int tail = 99;
        int main(void) { return (unsigned int)&tail & 1; }
    """
    output = compile_program(source, tmp_path, opt=opt, name="native_pointer_parity")
    program = assemble_file(output)
    assert program.symbols["tail"] == program.symbols["head"] + 1
    assert program.symbols["tail"] & 1, "The regression requires an odd native address"
    with CPU(program) as cpu:
        cpu.run(max_cycles=1000)
        assert cpu.registers[2] == program.symbols["tail"] & 1
        assert cpu.ram[program.symbols["head"]] == 42
        assert cpu.ram[program.symbols["tail"]] == 99


def test_quicksort_stack_traffic(compile_program: Callable[..., Path], tmp_path: Path) -> None:
    source = (Path(__file__).resolve().parents[1] / "examples/src/sorting/quicksort.c").read_text()
    output = compile_program(source, tmp_path, opt="Oz", name="quicksort")
    asm = output.read_text()
    assert "PUSH R7" in asm and "POP R7" in asm
    program = assemble_file(output)
    records = []
    with CPU(program) as cpu:
        cpu.run(max_cycles=2000, trace=records.append)
        assert cpu.halted and cpu.registers[2] == 0 and cpu.registers[1] == 0x0800
        start = program.symbols["values"]
        assert list(cpu.ram[start:start + 4]) == [4, 3, 2, 1]
    # Allow allocator changes while catching the old stack-bound loop (416 accesses).
    assert sum(len(r.memory_reads) + len(r.memory_writes) for r in records) < 220


def test_address_taken_and_volatile_locals(compile_program: Callable[..., Path], tmp_path: Path) -> None:
    source = """
        int bump(int *p) { *p += 2; return *p; }
        int main(void) {
            int a = 40;
            volatile int v = 1;
            v = bump(&a);
            return a + v + v;
        }
    """
    program = assemble_file(compile_program(source, tmp_path))
    records = []
    with CPU(program) as cpu:
        cpu.run(max_cycles=1000, trace=records.append)
        assert cpu.halted and cpu.registers[2] == 126 and cpu.registers[1] == 0x0800
    writes = [w for event in records for w in event.memory_writes]
    slot, = {w.address for w in writes if w.value == 1}
    assert [w.value for w in writes if w.address == slot] == [1, 42]
    assert [r.value for e in records for r in e.memory_reads if r.address == slot] == [42, 42]


def test_native_signed_displacements(compile_program: Callable[..., Path], tmp_path: Path) -> None:
    source = """
        int cells[66];
        int edges(volatile int *p) {
            p[-33] = 1; p[-32] = 2; p[31] = 3; p[32] = 4;
            return p[-33] + p[-32] + p[31] + p[32];
        }
        int main(void) { return edges(&cells[33]); }
    """
    output = compile_program(source, tmp_path)
    asm = output.read_text()
    assert " - 32]" in asm and " + 31]" in asm
    program = assemble_file(output)
    with CPU(program) as cpu:
        cpu.run(max_cycles=2000)
        assert cpu.halted and cpu.registers[2] == 10
        base = program.symbols["cells"]
        assert [cpu.ram[base + index] for index in (0, 1, 64, 65)] == [1, 2, 3, 4]


def test_select_compare_and_zero_store(compile_program: Callable[..., Path], tmp_path: Path) -> None:
    source = """
        volatile int cell = 7;
        int maximum(int a, int b) { return a > b ? a : b; }
        unsigned int smaller(unsigned int a, unsigned int b) { return a < b ? a : b; }
        int main(void) {
            int n = cell;
            cell = 0;
            return maximum(-1, n) + maximum(n, -1) + maximum(n, n)
                   + smaller(0xffffu, n) + smaller(n, 0xffffu) + cell;
        }
    """
    output = compile_program(source, tmp_path)
    asm = output.read_text()
    for symbol in ("maximum", "smaller"):
        body = asm.split(f"\n{symbol}:\n")[1].split("\n\n", 1)[0]
        instructions = [line.split()[0] for line in body.splitlines() if line.startswith("\t")]
        assert any(op in {"JL", "JGE", "JB", "JAE"} for op in instructions)
        assert not {"SL", "SGE", "SB", "SAE"}.intersection(instructions)
    assert "ST ZERO, [" in asm
    with CPU(assemble_file(output)) as cpu:
        cpu.run(max_cycles=2000)
        assert cpu.halted and cpu.registers[2] == 35 and cpu.registers[1] == 0x0800


def test_private_wide_accumulator(compile_program: Callable[..., Path], tmp_path: Path) -> None:
    source = """
        unsigned long step(unsigned long crc, int count) {
            while (count-- > 0) {
                if (crc & 1UL) crc = (crc >> 1) ^ 0xedb88320UL;
                else crc >>= 1;
            }
            return crc;
        }
        volatile unsigned long seed = 0xff001283UL;
        unsigned long result;
        int main(void) { result = step(seed, 8); return 0; }
    """
    output = compile_program(source, tmp_path)
    ir = output.with_suffix(".optimized.ll").read_text()
    step = ir.split("@step(", 1)[1].split("}", 1)[0]
    assert "alloca" not in step and "__potados_load_word" not in step
    expected = 0xff001283
    for _ in range(8):
        expected = (expected >> 1) ^ (0xedb88320 if expected & 1 else 0)
    program = assemble_file(output)
    with CPU(program) as cpu:
        cpu.run(max_cycles=2000)
        base = program.symbols["result"]
        assert cpu.halted and cpu.ram[base] | (cpu.ram[base + 1] << 16) == expected


def test_bit_tests_and_return_link(compile_program: Callable[..., Path], tmp_path: Path) -> None:
    source = """
        volatile unsigned words[] = {0, 1, 0x8000, 0x8080, 0x0101, 0xffff};
        __attribute__((noinline)) int flags(unsigned x) {
            unsigned result = 0;
            if (x & 1) result += 5;
            if (!(x & 0x80)) result += 11;
            if (x & 0x8000) result += 19;
            return result;
        }
        int main(void) {
            unsigned sum = 0;
            for (int i = 0; i < 6; ++i) sum += flags(words[i]);
            return sum;
        }
    """
    output = compile_program(source, tmp_path)
    expected = sum(5 * bool(x & 1) + 11 * (not x & 0x80) + 19 * bool(x & 0x8000)
                   for x in (0, 1, 0x8000, 0x8080, 0x0101, 0xffff))
    with CPU(assemble_file(output)) as cpu:
        cpu.run(max_cycles=2000)
        assert cpu.halted and cpu.registers[1:3] == [0x0800, expected]


def test_native_complement_and_upper_immediate(compile_program: Callable[..., Path], tmp_path: Path) -> None:
    output = compile_program("""
        volatile unsigned int input = 0x8100;
        int main(void) { return ~input; }
    """, tmp_path)
    asm = output.read_text()
    assert "\tNOT " in asm and "\tLUI R5, 129" in asm
    with CPU(assemble_file(output)) as cpu:
        cpu.run(max_cycles=200)
        assert cpu.halted and cpu.registers[1:3] == [0x0800, 0x7eff]
