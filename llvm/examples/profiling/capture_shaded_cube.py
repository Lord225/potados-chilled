"""Zarejestruj wykonanie programu do wyświetlenia 32 klatek w natywnej wersji emulatora POTADOS."""

import argparse
import ctypes
import hashlib
import json
import sys
from array import array
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

from potados_asm import assemble_file
from potados_emulator import decode


def capture(assembly, library, output):
    program = assemble_file(assembly)
    cpu = ctypes.CDLL(str(library.resolve()))
    for name in ("rom", "registers"):
        getattr(cpu, name).restype = ctypes.POINTER(ctypes.c_uint16)
    cpu.pc.restype = ctypes.c_uint16
    cpu.jump_state.restype = cpu.step.restype = ctypes.c_uint8
    cpu.screen.restype = ctypes.POINTER(ctypes.c_uint64)
    cpu.reset.restype = None
    cpu.reset()
    rom = cpu.rom()
    for addr, word in program.words.items():
        rom[addr] = word
    regs = cpu.registers()
    listing = {entry.address: entry for entry in program.listing}
    instructions = {}
    memory_ops = {}
    pc = 0
    while pc < len(program.words):
        op = decode(program.words, pc)
        entry = listing[pc]
        instructions[pc] = dict(
            op=op.mnemonic,
            text=str(op),
            source=entry.source.strip(),
            first=not entry.continuation,
            dst=op.dst,
            a=op.src_a,
            b=op.src_b,
            size=op.size,
            immediate=op.immediate,
        )
        if op.mnemonic in ("LD", "ST", "LDSP", "STSP", "PUSH", "POP"):
            base = op.src_b if op.mnemonic in ("LD", "ST") else 1
            offset = {"PUSH": 0, "POP": -1}.get(op.mnemonic, op.immediate)
            memory_ops[pc] = (
                base,
                offset,
                op.mnemonic in ("ST", "STSP", "PUSH"),
                op.src_a if op.mnemonic == "PUSH" else op.dst,
            )
        pc += op.size

    pcs, addresses = array("H"), array("H")
    sp_changes, frames = [], []
    ticks = 0
    while len(frames) < 32:
        if ticks >= 20_000_000 or cpu.halted() >= 0:
            raise RuntimeError(
                "Program zakończył pracę lub przekroczył limit taktów przed wyświetleniem 32 klatek"
            )
        ticks += 1
        if cpu.jump_state():
            cpu.step()
            continue
        pc = cpu.pc()
        if pc not in instructions:
            raise RuntimeError(f"Pod adresem {pc:#06x} nie ma zdekodowanej instrukcji")
        pcs.append(pc)
        sp_before = regs[1]
        flush = False
        if pc in memory_ops:
            base, offset, write, value_reg = memory_ops[pc]
            addr = (regs[base] + offset) & 0xFFFF
            addresses.append(addr)
            flush = write and addr == 14 and bool(regs[value_reg] & 4)
        cpu.step()
        if regs[1] != sp_before:
            sp_changes.append([len(pcs), pc, sp_before, regs[1]])
        if flush:
            frames.append(dict(end=len(pcs), tick=ticks, screen=cpu.screen()[:32]))

    metadata = dict(
        frames=frames,
        sp_changes=sp_changes,
        ticks=ticks,
        instructions=instructions,
        symbols=program.symbols,
        assembly_sha256=hashlib.sha256(assembly.read_bytes()).hexdigest(),
    )
    # Oba strumienie przechowują słowa w porządku little-endian. Adresy dotyczą odwołań do danych.
    with ZipFile(output, "w", ZIP_DEFLATED, compresslevel=9) as archive:
        archive.writestr("profile.json", json.dumps(metadata, separators=(",", ":")))
        archive.write(assembly, "shaded_cube.asm")
        for name, stream in [("pc.u16", pcs), ("data-address.u16", addresses)]:
            if sys.byteorder != "little":
                stream.byteswap()
            archive.writestr(name, stream.tobytes())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name, label in [
        ("assembly", "plik_asm"),
        ("library", "biblioteka"),
        ("output", "archiwum"),
    ]:
        parser.add_argument(name, metavar=label, type=Path)
    args = parser.parse_args()
    capture(args.assembly, args.library, args.output)
