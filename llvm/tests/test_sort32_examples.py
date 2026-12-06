"""Check the input and every result word of the sort ROMs on RTL."""
import random
from pathlib import Path

import pytest
from potados_asm import assemble_file
from potados_emulator import CPU

SOURCES = Path(__file__).resolve().parents[1] / "examples/src/sorting"


def seeded_words(seed: int, count: int) -> list[int]:
    state = seed or 1
    words = []
    for _ in range(count):
        state ^= (state << 7) & 0xffff
        state ^= state >> 9
        state ^= (state << 8) & 0xffff
        words.append(state)
    return words


@pytest.fixture(autouse=True)
def copy_sort_headers(tmp_path):
    for name in ("hybrid_sort.h", "sort32.h"):
        (tmp_path / name).write_bytes((SOURCES / name).read_bytes())


@pytest.mark.parametrize(("name", "count"), [
    ("hybrid_sort16", 16), ("hybrid_sort32", 32), ("sort64_random", 64),
    ("insertion_sort32", 32),
])
@pytest.mark.parametrize("opt", ["O3", "Oz"])
def test_sort_random_arrays(compile_program, tmp_path, name, count, opt):
    source = (SOURCES / f"{name}.c").read_text()
    if name == "hybrid_sort32":
        source = "#define RANDOM_INPUT 1\n" + source
    output = compile_program(source, tmp_path, name=name, opt=opt)
    program = assemble_file(output)
    base = program.symbols["values"]
    rng = random.Random(0x5132)
    fixtures = [
        [rng.getrandbits(16) for _ in range(count)],
        rng.choices([0x8000, 0xffff, 0, 1, 0x7fff], k=count),
        [0x7fff] * count,
        list(range(count)),
        list(reversed(range(count))),
        [0x8000, 0xffff, 0, 1] + [0x7fff] * (count - 4),
        list(range(count - 1)) + [0],
    ]
    fixed_input = name == "sort64_random"
    seeds = [0xc0de] if fixed_input else [0xc0de, 0x4ab1, 0]
    for seed, data in [(s, None) for s in seeds] + [(0xc0de, x) for x in fixtures]:
        with CPU(program) as cpu:
            if not fixed_input:
                cpu.run(max_cycles=2000, breakpoints={program.symbols["main"]})
                cpu.write(program.symbols["seed"], seed)
            cpu.run(max_cycles=2000, breakpoints={program.symbols["sort_values"]})
            assert cpu.pc == program.symbols["sort_values"]
            initial = list(cpu.ram[base:base + count])
            assert initial == seeded_words(seed, count)
            if data is not None:
                for i, word in enumerate(data):
                    cpu.write(base + i, word)
                initial = data
            expected = sorted(initial, key=lambda x: x if x < 32768 else x - 65536, reverse=True)
            cpu.run(max_cycles=50000)
            assert cpu.halted and cpu.registers[1] == 0x0800
            # The fixed-input ROM must reject a different sequence even if sorted.
            assert cpu.registers[2] == int(fixed_input and data is not None)
            assert list(cpu.ram[base:base + count]) == expected


@pytest.mark.parametrize("cutoff", [1, 7, 32])
def test_hybrid_sort_cutoff(compile_program, tmp_path, cutoff):
    source = (SOURCES / "hybrid_sort32.c").read_text()
    output = compile_program(f"#define RANDOM_INPUT 1\n#define INSERTION_CUTOFF {cutoff}\n{source}", tmp_path, opt="O3")
    program = assemble_file(output)
    base = program.symbols["values"]
    expected = sorted(seeded_words(0xc0de, 32), key=lambda word: word ^ 0x8000, reverse=True)
    with CPU(program) as cpu:
        cpu.run(max_cycles=25000)
        assert cpu.halted and cpu.registers[1:3] == [0x0800, 0]
        assert list(cpu.ram[base:base + 32]) == expected


@pytest.mark.parametrize("count", [32, 256])
def test_reverse_input_fast_path(compile_program, tmp_path, count):
    output = compile_program((SOURCES / f"hybrid_sort{count}.c").read_text(), tmp_path, opt="O3")
    program = assemble_file(output)
    base = program.symbols["values"]
    with CPU(program) as cpu:
        cpu.run(max_cycles=100 * count, breakpoints={program.symbols["sort_values"]})
        assert list(cpu.ram[base:base + count]) == list(range(1, count + 1))
        cpu.run(max_cycles=32 * count)
        assert cpu.halted and cpu.registers[1:3] == [0x0800, 0]
        assert list(cpu.ram[base:base + count]) == list(range(count, 0, -1))
