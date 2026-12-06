# POTADOS emulator

This runs `rtl/potados.sv` through cocotb and Verilator. Install Verilator,
run `uv sync` from the repo root, then give it assembly, hex, or a binary ROM.

```sh
uv run potados-emulator run program.asm
uv run potados-emulator debug program.asm
uv run potados-emulator run program.asm --trace trace.jsonl --waves run.vcd
```

The first run builds the simulator. It caches the build under
`build/sim/potados_emulator/`. Set `POTADOS_SIM_BUILD` to use another cache.
Set `POTADOS_RTL_ROOT` to point at another directory containing `potados.sv`.

Execution limits and debugger steps count clocks. `--max-cycles` sets the
limit. A timeout is a host error. All hardware HALT messages end the run
normally, including `HALT ERROR`. Check R2 for a C return value.
`--dump-state` and `--dump-ram` write JSON, including on timeout.
Use `--trace -` for JSONL on stdout.

## Debugger

| Command | What it does |
| --- | --- |
| `break main`, `delete main` | Add or remove a fetch breakpoint |
| `continue`, `cycle 5` | Run to a stop or advance five clocks |
| `registers`, `set R2 42` | Read registers or change one |
| `memory 0x0800 8`, `write 0x0800 42` | Read or change RAM words |
| `disassemble main 12`, `io` | Inspect ROM or the simulated I/O map |
| `dump state.json`, `quit` | Save the paused state or exit |

A breakpoint stops before the selected fetch is accepted. Older instructions
can still be in the pipeline and write registers or memory on later clocks.
Assembly labels work for breakpoints and `--entry`.

RAM defaults to `0x0800..0x09FF`. Use `--ram-low` and `--ram-high` to change
it. Addresses count 16-bit cells. `--input 0x8006=1` seeds a value in the
simulated peripheral register map.

```python
from potados_asm import assemble
from potados_emulator import CPU

with CPU(assemble("LLI R2, 42\nHALT")) as cpu:
    cpu.run(max_cycles=1000)
    print(cpu.registers[2], cpu.cycles)
```

`registers`, `ram`, and `io` are snapshots. Use `set_register`, `write`,
and `set_io` to change the running simulator.
