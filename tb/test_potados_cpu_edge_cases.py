from __future__ import annotations

import os
import shutil
from pathlib import Path
from typing import Any

import cocotb
import pytest
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer
from cocotb_tools.runner import get_runner
from potados_asm import assemble, assemble_file

from emulator.pipeline import dump_pipeline, dump_registers, ram, register

PROJECT_ROOT = Path(__file__).resolve().parents[1]
RTL_DIR = PROJECT_ROOT / "rtl"
PROGRAM_DIR = PROJECT_ROOT / "tb" / "programs"
SIM_BUILD = PROJECT_ROOT / "build" / "sim" / "potados_cpu_edge_cases"

Dut = Any
Runner = Any


def _load_program(dut: Dut, program: str) -> None:
    result = assemble_file(PROGRAM_DIR / program)
    memory = dut.program_memory_inst.rom_inst.memory
    for address, word in result.words.items():
        memory[address].value = word


async def _reset(dut: Dut, program: str) -> None:
    _load_program(dut, program)
    dut.clk.value = 0
    dut.reset.value = 1
    dut.io_read_data.value = 0
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    await RisingEdge(dut.clk)
    await Timer(1, unit="ns")
    dut.reset.value = 0


async def _run_until_halt(dut: Dut, *, maximum_cycles: int = 96) -> None:
    for _ in range(maximum_cycles):
        await RisingEdge(dut.clk)
        await Timer(1, unit="ns")
        dut._log.info(
            "Cycle %d: HALT=%d, Registers=%s, Ram[16]=%04X\n%s",
            _,
            int(dut.potados_done.value),
            dump_registers(dut),
            ram(dut, 16),
            dump_pipeline(dut),
        )
        if int(dut.potados_done.value):
            return
    raise AssertionError(f"CPU did not reach HALT within {maximum_cycles} cycles")


@cocotb.test()
async def raw_alu_dependency_uses_the_previous_result(dut: Dut) -> None:
    """LLI R2, 3; ADDI R2, 1 must produce R2 == 4 without hand-inserted NOPs."""
    await _reset(dut, "edge_raw_lli_addi.asm")
    await _run_until_halt(dut)
    assert register(int(dut.registers_out.value), 0b010) == 0x0004


@cocotb.test()
async def store_then_load_returns_the_stored_word(dut: Dut) -> None:
    """A synchronous RAM response must be retained until LD writeback."""
    await _reset(dut, "edge_store_load.asm")
    await _run_until_halt(dut)
    assert register(int(dut.registers_out.value), 0b100) == 0x00A5


@cocotb.test()
async def back_to_back_memory_operations_preserve_load_alignment(dut: Dut) -> None:
    """Adjacent RAM requests retain address/data alignment across WB_MEMORY."""
    await _reset(dut, "edge_memory_back_to_back.asm")
    await _run_until_halt(dut)

    registers = int(dut.registers_out.value)
    assert ram(dut, 32) == 0x0011
    assert ram(dut, 95) == 0x00A5
    assert register(registers, 0b101) == 0x0011
    assert register(registers, 0b110) == 0x00A5
    assert register(registers, 0b111) == 0x0011


@cocotb.test()
async def alternating_store_loads_at_one_address_return_each_new_value(
    dut: Dut,
) -> None:
    """Each LD observes the preceding adjacent ST at the same RAM address."""
    await _reset(dut, "edge_memory_alternating_same_address.asm")

    observed_r6: list[int] = []
    previous_r6 = register(int(dut.registers_out.value), 0b110)
    for _ in range(96):
        await RisingEdge(dut.clk)
        await Timer(1, unit="ns")
        current_r6 = register(int(dut.registers_out.value), 0b110)
        if current_r6 != previous_r6:
            observed_r6.append(current_r6)
            previous_r6 = current_r6
        if int(dut.potados_done.value):
            break
    else:
        raise AssertionError("CPU did not reach HALT within 96 cycles")

    registers = int(dut.registers_out.value)
    assert ram(dut, 64) == 0x0056
    assert observed_r6 == [0x0012, 0x0056]
    assert register(registers, 0b111) == 0x0034


@cocotb.test()
async def push_then_pop_preserves_value_and_stack_pointer(dut: Dut) -> None:
    """PUSH/POP must use the old/decremented SP addresses and restore SP."""
    await _reset(dut, "edge_push_pop.asm")
    await _run_until_halt(dut)
    registers = int(dut.registers_out.value)
    assert register(registers, 0b001) == 0x0020
    assert register(registers, 0b011) == 0x00A5


@cocotb.test()
async def dense_stack_program_is_lifo_and_supports_sp_relative_memory(
    dut: Dut,
) -> None:
    """Adjacent stack operations must preserve order and restore SP exactly."""
    await _reset(dut, "edge_stack_dense_lifo.asm")
    await _run_until_halt(dut, maximum_cycles=192)

    registers = int(dut.registers_out.value)
    assert register(registers, 0b001) == 0x0020
    assert register(registers, 0b100) == 0x0022
    assert register(registers, 0b101) == 0x0011
    assert register(registers, 0b111) == 0x00A5
    assert ram(dut, 0x20) == 0x0011
    assert ram(dut, 0x21) == 0x0022
    assert ram(dut, 0x1F) == 0x00A5


@cocotb.test()
async def recursive_fibonacci_restores_every_stack_frame(dut: Dut) -> None:
    """fib(6) stresses nested calls, return addresses, and dense PUSH/POP hazards."""
    await _reset(dut, "edge_recursive_fibonacci.asm")
    await _run_until_halt(dut, maximum_cycles=1024)

    registers = int(dut.registers_out.value)
    assert register(registers, 0b001) == 0x0040
    assert register(registers, 0b010) == 8


@cocotb.test()
async def unconditional_jump_discards_the_fallthrough_path(dut: Dut) -> None:
    """JMP must execute its target, not an already fetched fallthrough HALT."""
    await _reset(dut, "edge_jump_unconditional.asm")
    await _run_until_halt(dut)
    assert register(int(dut.registers_out.value), 0b010) == 0x002A


@cocotb.test()
async def taken_conditional_jump_discards_the_fallthrough_path(dut: Dut) -> None:
    """JE with equal operands must select its target and flush fallthrough."""
    await _reset(dut, "edge_jump_taken.asm")
    await _run_until_halt(dut)
    assert register(int(dut.registers_out.value), 0b100) == 0x002A


@cocotb.test()
async def not_taken_conditional_jump_keeps_the_fallthrough_path(dut: Dut) -> None:
    """JE with unequal operands must not redirect fetch to its target."""
    await _reset(dut, "edge_jump_not_taken.asm")
    await _run_until_halt(dut)
    assert register(int(dut.registers_out.value), 0b100) == 0x0011


@cocotb.test()
async def halt_is_sticky_until_reset(dut: Dut) -> None:
    """HALT must remain observable and prevent execution from restarting."""
    await _reset(dut, "edge_halt_sticky.asm")
    await _run_until_halt(dut)
    for _ in range(4):
        await RisingEdge(dut.clk)
        await Timer(1, unit="ns")
        assert int(dut.potados_done.value) == 1


@cocotb.test()
async def native_shifts_use_forwarded_data(dut: Dut) -> None:
    await _reset(dut, "edge_shift_register_immediate.asm")
    await _run_until_halt(dut, maximum_cycles=256)
    expected = [0xC000, 6, 6, 12, 2, 6, 0, 0xFFFF, 0xFFF9]
    assert [ram(dut, address) for address in range(16, 25)] == expected


@cocotb.test()
async def immediate_boundaries_survive_the_full_pipeline(dut: Dut) -> None:
    await _reset(dut, "edge_immediate_boundaries.asm")
    await _run_until_halt(dut, maximum_cycles=256)
    registers = int(dut.registers_out.value)
    assert register(registers, 1) == 0x0100
    assert register(registers, 2) == 0x127F
    assert register(registers, 3) == 0x12FF
    assert register(registers, 4) == 0x127F
    assert register(registers, 6) == 0xFFFF
    assert register(registers, 7) == 0xFF80
    assert ram(dut, 0x0080) == 0x12FF
    assert ram(dut, 0x017F) == 0x127F
    assert ram(dut, 0x12DF) == 0xFFFF
    assert ram(dut, 0x129E) == 0xFF80


@cocotb.test()
async def halt_message_is_latched_sticky_and_resettable(dut: Dut) -> None:
    dut.clk.value = 0
    dut.io_read_data.value = 0
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    rom = dut.program_memory_inst.rom_inst.memory
    for message in (1, 2, 3, 4, 5, 6, 0):
        dut.reset.value = 1
        await RisingEdge(dut.clk)
        await Timer(1, unit="ns")
        assert int(dut.halt_message.value) == 0
        assert not int(dut.potados_done.value)
        # Independent literal encodings: LLI R2,42; HALT MSG; HALT ERROR.
        rom[0].value = 0x5542
        rom[1].value = 0xF000 | message
        rom[2].value = 0xF004
        dut.reset.value = 0
        await _run_until_halt(dut)
        assert register(int(dut.registers_out.value), 2) == 42
        assert int(dut.halt_message.value) == message
        for _ in range(4):
            await RisingEdge(dut.clk)
            await Timer(1, unit="ns")
            assert int(dut.potados_done.value)
            assert int(dut.halt_message.value) == message


@cocotb.test()
async def skipped_halt_does_not_publish_its_message(dut: Dut) -> None:
    dut.clk.value = 0
    dut.reset.value = 1
    dut.io_read_data.value = 0
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    # JMP target; HALT ERROR; target: HALT PASS.
    rom = dut.program_memory_inst.rom_inst.memory
    for address, word in enumerate((0xB040, 0xC000, 0xF004, 0xF002)):
        rom[address].value = word
    await RisingEdge(dut.clk)
    await Timer(1, unit="ns")
    dut.reset.value = 0
    for _ in range(32):
        await RisingEdge(dut.clk)
        await Timer(1, unit="ns")
        assert int(dut.halt_message.value) != 4
        if int(dut.potados_done.value):
            break
    else:
        raise AssertionError("CPU did not reach the target HALT PASS")
    assert int(dut.halt_message.value) == 2

def _runner() -> Runner:
    runner = get_runner(os.getenv("SIM", "verilator"))
    shutil.rmtree(SIM_BUILD, ignore_errors=True)
    runner.build(
        sources=[RTL_DIR / "potados.sv"],
        includes=[RTL_DIR],
        hdl_toplevel="potados",
        build_dir=SIM_BUILD,
        parameters={"LOAD_ROM_FILE": 0, "RAM_LOW_ADDRESS": 0, "RAM_HIGH_ADDRESS": 0x7FFF},
        build_args=["-Wno-WIDTHTRUNC"],
        always=True,
        waves=os.getenv("WAVES", "0") in {"1", "true", "yes"},
    )
    return runner


@cocotb.test()
async def revised_isa_runs_through_the_full_pipeline(dut: Dut) -> None:
    await _reset(dut, "isa_revision.asm")
    await _run_until_halt(dut, maximum_cycles=512)
    expected = [
        0xED4C, 0x1A00, 0, 1, 0, 1, 1, 0,
        0x0123, 0x2340, 0xFFF8, 0xFF00, 0xFFA5, 0xA500, 0xA4FF, 0xEDCB,
    ]
    for address, value in enumerate(expected):
        assert ram(dut, address) == value, f"RAM[{address}]"
    registers = int(dut.registers_out.value)
    assert register(registers, 1) == 160
    assert register(registers, 5) == 0x1235
    assert register(registers, 6) == 0xFF80
    assert register(registers, 7) == 0xCAFE


async def _run_alu_self_test(dut: Dut, *, inject_failure: bool) -> None:
    path = PROJECT_ROOT / "testfiles" / "alu_self_test.asm"
    program = assemble_file(path)
    assert len(path.read_text().splitlines()) <= 1000
    assert max(program.words) < 1024
    await _reset(dut, str(path))
    if inject_failure:
        # Corrupt check 4's expected ADD result, without changing the program.
        address = program.symbols["check_add_expected"]
        dut.program_memory_inst.rom_inst.memory[address].value = assemble("LLI R5, 17").words[0]

    halt_word = None
    halt_pc = None
    for _ in range(4096):
        await RisingEdge(dut.clk)
        await Timer(1, unit="ns")
        if int(dut.halt.value):
            halt_pc = (int(dut.execute_stage.value) >> 106) & 0xFFFF
            halt_word = program.words[halt_pc]
        if int(dut.potados_done.value):
            break
    else:
        raise AssertionError("ALU self-test did not halt within 4096 cycles")

    registers = int(dut.registers_out.value)
    assert halt_pc is not None
    if inject_failure:
        assert halt_word == 0xF004, "Must execute HALT ERROR on the first bad result"
        assert halt_pc == program.symbols["check_04_error"], "Must halt beside the failing ADD check"
        assert register(registers, 7) == 4
        assert register(registers, 4) == 16
        assert register(registers, 5) == 17
    else:
        assert halt_word == 0xF002, f"ALU self-test failed at check {register(registers, 7)}"
        assert register(registers, 7) == 0


@cocotb.test()
async def alu_self_test_passes(dut: Dut) -> None:
    await _run_alu_self_test(dut, inject_failure=False)


@cocotb.test()
async def alu_self_test_stops_at_first_mismatch(dut: Dut) -> None:
    await _run_alu_self_test(dut, inject_failure=True)


async def _run_shift_self_test(dut: Dut, *, inject_failure: bool) -> None:
    path = PROJECT_ROOT / "testfiles" / "shifts_self_test.asm"
    program = assemble_file(path)
    assert len(path.read_text().splitlines()) <= 1000
    assert max(program.words) < 512
    amounts = {"RSH": set(), "LSH": set()}
    for entry in program.listing:
        mnemonic = entry.source.split()[0]
        if mnemonic in amounts:
            amounts[mnemonic].add(int(entry.source.rsplit(",", 1)[1]))
        assert mnemonic not in {"RASH", "LASH", "ASH"}
    assert amounts == {"RSH": set(range(16)), "LSH": set(range(16))}

    await _reset(dut, str(path))
    if inject_failure:
        address = program.symbols["shift_01_expected"]
        dut.program_memory_inst.rom_inst.memory[address].value = assemble("LLI R5, 1").words[0]

    halt_word = halt_pc = None
    for _ in range(8192):
        await RisingEdge(dut.clk)
        await Timer(1, unit="ns")
        if int(dut.halt.value):
            halt_pc = (int(dut.execute_stage.value) >> 106) & 0xFFFF
            halt_word = program.words[halt_pc]
        if int(dut.potados_done.value):
            break
    else:
        raise AssertionError("Logical shift self-test did not halt within 8192 cycles")

    registers = int(dut.registers_out.value)
    assert halt_pc is not None
    if inject_failure:
        assert halt_word == 0xF004
        assert halt_pc == program.symbols["shift_01_error"]
        assert register(registers, 7) == 1
        assert register(registers, 4) == 0
        assert register(registers, 5) == 1
    else:
        assert halt_word == 0xF002, f"Logical shift self-test failed at check {register(registers, 7)}"
        assert register(registers, 7) == 0


@cocotb.test()
async def logical_shift_self_test_passes(dut: Dut) -> None:
    await _run_shift_self_test(dut, inject_failure=False)


@cocotb.test()
async def logical_shift_self_test_stops_at_first_mismatch(dut: Dut) -> None:
    await _run_shift_self_test(dut, inject_failure=True)


async def _run_branch_self_test(dut: Dut, *, failure: str) -> None:
    path = PROJECT_ROOT / "testfiles" / "branches_self_test.asm"
    program = assemble_file(path)
    assert len(path.read_text().splitlines()) <= 1000
    assert max(program.words) < 1024
    await _reset(dut, str(path))
    check = {"none": 0, "taken": 2, "not_taken": 3}[failure]
    if check:
        # Invert a required-taken JE or required-not-taken JNE, retaining its
        # operands and original target. Either fault must halt beside its check.
        address = program.symbols[f"branch_{check:02d}_probe"]
        dut.program_memory_inst.rom_inst.memory[address].value = program.words[address] ^ 0x40

    halt_pc = None
    for _ in range(8192):
        await RisingEdge(dut.clk)
        await Timer(1, unit="ns")
        if int(dut.halt.value):
            halt_pc = (int(dut.execute_stage.value) >> 106) & 0xFFFF
        if int(dut.potados_done.value):
            break
    else:
        raise AssertionError("Branch self-test did not halt within 8192 cycles")

    registers = int(dut.registers_out.value)
    assert halt_pc is not None
    if check:
        assert halt_pc == program.symbols[f"branch_{check:02d}_error"]
        assert program.words[halt_pc] == 0xF004
        assert register(registers, 7) == check
    else:
        assert halt_pc == program.symbols["branches_pass"], (
            f"Branch self-test failed at check {register(registers, 7)}, PC {halt_pc}"
        )
        assert program.words[halt_pc] == 0xF002
        assert register(registers, 7) == 0


@cocotb.test()
async def branch_self_test_passes(dut: Dut) -> None:
    await _run_branch_self_test(dut, failure="none")


@cocotb.test()
async def branch_self_test_detects_missed_taken_branch(dut: Dut) -> None:
    await _run_branch_self_test(dut, failure="taken")


@cocotb.test()
async def branch_self_test_detects_wrongly_taken_branch(dut: Dut) -> None:
    await _run_branch_self_test(dut, failure="not_taken")


async def _run_dense_alu_self_test(dut: Dut, *, inject_failure: bool) -> None:
    path = PROJECT_ROOT / "testfiles" / "alu_dense_self_test.asm"
    program = assemble_file(path)
    assert len(path.read_text().splitlines()) <= 1000
    assert max(program.words) < 1024
    assert not any(entry.source.split()[0].upper() == "NOP" for entry in program.listing)
    probes = {program.symbols[f"dense_{check:02d}_probe"] for check in range(1, 65)}
    visited = set()
    await _reset(dut, str(path))
    if inject_failure:
        # First checkpoint expects R4=36. Corrupt only the independent expected
        # constant to 37, leaving the complete dependent ALU burst unchanged.
        address = program.symbols["dense_01_expected"]
        dut.program_memory_inst.rom_inst.memory[address].value = assemble("LLI R5, 37").words[0]

    halt_pc = None
    for _ in range(8192):
        await RisingEdge(dut.clk)
        await Timer(1, unit="ns")
        stage = int(dut.execute_stage.value)
        pc = (stage >> 106) & 0xFFFF
        if (stage >> 122) & 1 and pc in probes:
            visited.add(pc)
        if int(dut.halt.value):
            halt_pc = pc
        if int(dut.potados_done.value):
            break
    else:
        raise AssertionError("Dense ALU self-test did not halt within 8192 cycles")

    registers = int(dut.registers_out.value)
    assert halt_pc is not None
    if inject_failure:
        assert halt_pc == program.symbols["dense_01_error"]
        assert register(registers, 7) == 1
        assert register(registers, 4) == 36
        assert register(registers, 5) == 37
        assert visited == {program.symbols["dense_01_probe"]}
    else:
        assert halt_pc == program.symbols["dense_pass"], (
            f"Dense ALU self-test failed at check {register(registers, 7)}, PC {halt_pc}"
        )
        assert register(registers, 7) == 0
        assert visited == probes, "Every checkpoint must execute before PASS"


@cocotb.test()
async def dense_alu_self_test_passes(dut: Dut) -> None:
    await _run_dense_alu_self_test(dut, inject_failure=False)


@cocotb.test()
async def dense_alu_self_test_stops_at_first_mismatch(dut: Dut) -> None:
    await _run_dense_alu_self_test(dut, inject_failure=True)


async def _run_mul_self_test(dut: Dut, *, inject_failure: bool) -> None:
    path = PROJECT_ROOT / "testfiles" / "mul_self_test.asm"
    program = assemble_file(path)
    assert len(path.read_text().splitlines()) <= 1000
    assert max(program.words) < 1024
    errors = {check: program.symbols[f"mul_{check:03d}_error"] for check in range(1, 101)}
    # Each local error immediately follows the two-word JE checkpoint.
    probes = {address - 2 for address in errors.values()}
    visited = set()
    await _reset(dut, str(path))
    if inject_failure:
        # Corrupt FE*FD at check 82 into ADD, preserving its input registers
        # and expected product. Earlier checks must pass; later checks must stop.
        address = errors[82] - 3
        dut.program_memory_inst.rom_inst.memory[address].value = assemble("ADD R4, R2, R3").words[0]

    halt_pc = None
    for _ in range(8192):
        await RisingEdge(dut.clk)
        await Timer(1, unit="ns")
        stage = int(dut.execute_stage.value)
        pc = (stage >> 106) & 0xFFFF
        if (stage >> 122) & 1 and pc in probes:
            visited.add(pc)
        if int(dut.halt.value):
            halt_pc = pc
        if int(dut.potados_done.value):
            break
    else:
        raise AssertionError("MUL self-test did not halt within 8192 cycles")

    registers = int(dut.registers_out.value)
    assert halt_pc is not None
    if inject_failure:
        assert halt_pc == errors[82]
        assert program.words[halt_pc] == 0xF004
        assert register(registers, 7) == 82
        assert register(registers, 2) == 0xFFFE
        assert register(registers, 3) == 0xFFFD
        assert register(registers, 4) == 0xFFFB
        assert register(registers, 5) == 0xFB06
        assert visited == {errors[check] - 2 for check in range(1, 83)}
    else:
        assert halt_pc == program.symbols["mul_pass"], (
            f"MUL self-test failed at check {register(registers, 7)}, PC {halt_pc}"
        )
        assert program.words[halt_pc] == 0xF002
        assert register(registers, 7) == 0
        assert visited == probes, "All 100 checkpoints must execute before PASS"


@cocotb.test()
async def mul_self_test_passes(dut: Dut) -> None:
    await _run_mul_self_test(dut, inject_failure=False)


@cocotb.test()
async def mul_self_test_stops_at_first_mismatch(dut: Dut) -> None:
    await _run_mul_self_test(dut, inject_failure=True)


@pytest.fixture(scope="module")
def edge_case_runner() -> Runner:
    return _runner()


def _run_cocotb_test(runner: Runner, testcase: str) -> None:
    try:
        runner.test(
            hdl_toplevel="potados",
            test_module=__name__,
            build_dir=SIM_BUILD,
            test_filter=testcase,
        )
    except SystemExit as exc:
        pytest.fail(
            f"cocotb test {testcase!r} failed with exit code {exc.code}", pytrace=False
        )


def test_raw_alu_dependency_uses_the_previous_result(edge_case_runner: Runner) -> None:
    _run_cocotb_test(edge_case_runner, "raw_alu_dependency_uses_the_previous_result")


def test_store_then_load_returns_the_stored_word(edge_case_runner: Runner) -> None:
    _run_cocotb_test(edge_case_runner, "store_then_load_returns_the_stored_word")


def test_back_to_back_memory_operations_preserve_load_alignment(
    edge_case_runner: Runner,
) -> None:
    _run_cocotb_test(
        edge_case_runner, "back_to_back_memory_operations_preserve_load_alignment"
    )


def test_alternating_store_loads_at_one_address_return_each_new_value(
    edge_case_runner: Runner,
) -> None:
    _run_cocotb_test(
        edge_case_runner,
        "alternating_store_loads_at_one_address_return_each_new_value",
    )


def test_push_then_pop_preserves_value_and_stack_pointer(
    edge_case_runner: Runner,
) -> None:
    _run_cocotb_test(
        edge_case_runner, "push_then_pop_preserves_value_and_stack_pointer"
    )


def test_dense_stack_program_is_lifo_and_supports_sp_relative_memory(
    edge_case_runner: Runner,
) -> None:
    _run_cocotb_test(
        edge_case_runner,
        "dense_stack_program_is_lifo_and_supports_sp_relative_memory",
    )


def test_recursive_fibonacci_restores_every_stack_frame(
    edge_case_runner: Runner,
) -> None:
    _run_cocotb_test(edge_case_runner, "recursive_fibonacci_restores_every_stack_frame")


def test_unconditional_jump_discards_the_fallthrough_path(
    edge_case_runner: Runner,
) -> None:
    _run_cocotb_test(
        edge_case_runner, "unconditional_jump_discards_the_fallthrough_path"
    )


def test_taken_conditional_jump_discards_the_fallthrough_path(
    edge_case_runner: Runner,
) -> None:
    _run_cocotb_test(
        edge_case_runner, "taken_conditional_jump_discards_the_fallthrough_path"
    )


def test_not_taken_conditional_jump_keeps_the_fallthrough_path(
    edge_case_runner: Runner,
) -> None:
    _run_cocotb_test(
        edge_case_runner, "not_taken_conditional_jump_keeps_the_fallthrough_path"
    )


def test_halt_is_sticky_until_reset(edge_case_runner: Runner) -> None:
    _run_cocotb_test(edge_case_runner, "halt_is_sticky_until_reset")


def test_revised_isa_runs_through_the_full_pipeline(edge_case_runner: Runner) -> None:
    _run_cocotb_test(edge_case_runner, "revised_isa_runs_through_the_full_pipeline")


def test_alu_self_test_passes(edge_case_runner: Runner) -> None:
    _run_cocotb_test(edge_case_runner, "alu_self_test_passes")


def test_alu_self_test_stops_at_first_mismatch(edge_case_runner: Runner) -> None:
    _run_cocotb_test(edge_case_runner, "alu_self_test_stops_at_first_mismatch")


def test_logical_shift_self_test_passes(edge_case_runner: Runner) -> None:
    _run_cocotb_test(edge_case_runner, "logical_shift_self_test_passes")


def test_logical_shift_self_test_stops_at_first_mismatch(edge_case_runner: Runner) -> None:
    _run_cocotb_test(edge_case_runner, "logical_shift_self_test_stops_at_first_mismatch")

def test_native_shifts_use_forwarded_data(
    edge_case_runner: Runner,
) -> None:
    _run_cocotb_test(
        edge_case_runner, "native_shifts_use_forwarded_data"
    )


def test_immediate_boundaries_survive_the_full_pipeline(edge_case_runner: Runner) -> None:
    _run_cocotb_test(edge_case_runner, "immediate_boundaries_survive_the_full_pipeline")


def test_halt_message_is_latched_sticky_and_resettable(edge_case_runner: Runner) -> None:
    _run_cocotb_test(edge_case_runner, "halt_message_is_latched_sticky_and_resettable")


def test_skipped_halt_does_not_publish_its_message(edge_case_runner: Runner) -> None:
    _run_cocotb_test(edge_case_runner, "skipped_halt_does_not_publish_its_message")


@pytest.mark.parametrize("testcase", [
    "branch_self_test_passes",
    "branch_self_test_detects_missed_taken_branch",
    "branch_self_test_detects_wrongly_taken_branch",
])
def test_branch_self_test(edge_case_runner: Runner, testcase: str) -> None:
    _run_cocotb_test(edge_case_runner, testcase)


@pytest.mark.parametrize("testcase", [
    "dense_alu_self_test_passes",
    "dense_alu_self_test_stops_at_first_mismatch",
])
def test_dense_alu_self_test(edge_case_runner: Runner, testcase: str) -> None:
    _run_cocotb_test(edge_case_runner, testcase)


@pytest.mark.parametrize("testcase", [
    "mul_self_test_passes",
    "mul_self_test_stops_at_first_mismatch",
])
def test_mul_self_test(edge_case_runner: Runner, testcase: str) -> None:
    _run_cocotb_test(edge_case_runner, testcase)
