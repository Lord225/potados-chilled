"""Check register forwarding in generated code, including alias and I/O barriers."""

import re

from potados_asm import assemble_file
from potados_emulator import CPU


def test_prefer_registers_to_ram(compile_program, tmp_path):
    asm = compile_program(
        """
        typedef unsigned u16;
        __attribute__((noinline)) u16 forward(u16 *p, u16 v) {
            *p = v;
            return *p + v;
        }
        __attribute__((noinline)) u16 alias(u16 *p, u16 *q, u16 v) {
            *p = v;
            *q = v + 1;
            return *p;
        }
        __attribute__((noinline)) u16 ordered(volatile u16 *p, u16 v) {
            *p = v;
            *p = v;
            return *p + *p;
        }
        __attribute__((noinline)) u16 stack(u16 v) {
            u16 x;
            ordered(&x, 3);
            x = v;
            return x + v;
        }
        int main(void) {
            u16 x = 0;
            u16 a = forward(&x, 11);
            u16 b = alias(&x, &x, 5);
            return a + b + ordered(&x, 3) + stack(5);
        }
    """,
        tmp_path,
        opt="O3",
    )
    text = asm.read_text()

    def body(function):
        return text.split(f"\n{function}:\n", 1)[1].split("\n\n", 1)[0]

    def opcodes(function):
        return re.findall(r"^\s+([A-Z]+)\b", body(function), re.MULTILINE)

    assert "LD" not in opcodes("forward")
    assert opcodes("alias").count("LD") == 1
    assert opcodes("ordered").count("ST") == opcodes("ordered").count("LD") == 2
    assert "STSP" in opcodes("stack")
    assert not re.search(r"STSP R\d, (-?\d+)\n\s+LDSP R\d, \1\b", body("stack"))
    with CPU(assemble_file(asm)) as cpu:
        cpu.run(max_cycles=10_000)
        assert cpu.halt_message_name == "SHUT"
        assert cpu.registers[2] == 44
