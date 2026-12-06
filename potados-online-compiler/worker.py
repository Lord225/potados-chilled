"""Build one source snapshot inside the compiler sandbox."""

import base64
import json
import os
import sys
from pathlib import Path

from potados_asm.assembler import assemble_file
from potados_asm.schematic import SchematicError, generate_schematic

from llvm.compiler import driver

from .sandbox import isolate

ROOT = Path(__file__).resolve().parents[1]


def main():
    directory, entry, optimization, mode, runtime = sys.argv[1:]
    work = Path(directory)
    source = work / "source" / entry
    assembly = work / (source.stem + ".asm")
    backend = ROOT / "llvm/build/potados-backend"
    module = Path(
        os.environ.get(
            "POTADOS_MODULE",
            Path(os.environ.get("POTADOS_BUILD", backend)) / "Potados.so",
        )
    ).resolve()
    llvm = Path(
        os.environ.get("LLVM_BUILD", driver.configured_llvm_build(module.parent))
    ).resolve()

    # Resolve trusted tool paths before restricting filesystem access.
    tools = {}
    for name in ("clang", "opt", "llc", "llvm-link"):
        if name == "llvm-link" and runtime == "0":
            continue
        key = name.upper().replace("-", "_")
        tools[key] = Path(driver.tool(name, llvm, os.environ.get(key))).absolute()
        os.environ[key] = str(tools[key])
    library_roots = [
        llvm / "lib",
        *(path.resolve().parent.parent / "lib" for path in tools.values()),
    ]
    rom = ROOT / "asm/src/rom.json"
    capacity = json.loads(rom.read_text())
    isolate(
        work,
        [
            ROOT / "llvm/compiler",
            Path(sys.base_prefix) / "lib",
            Path(sys.prefix),
            ROOT / "asm/src",
            module,
            rom,
            Path("/etc/ld.so.cache"),
            *library_roots,
            *(
                path.resolve()
                for lib in library_roots
                for path in lib.glob("libLLVM*.so*")
                if path.is_file()
            ),
        ],
        [
            *tools.values(),
            Path("/usr/lib"),
            Path("/usr/lib64"),
            Path("/lib"),
            Path("/lib64"),
            *library_roots,
        ],
    )
    # The parent rejects failed sandbox startup. This file contains only output
    # from a run whose restrictions were successfully installed.
    (work / "sandbox-ready").touch()
    command = [
        str(source),
        "-" + optimization,
        "-o",
        str(assembly),
        "--module",
        str(module),
        "--llvm-build",
        str(llvm),
    ]
    if runtime == "0":
        command.append("--no-runtime")
    status = driver.main(command)
    if status:
        return status
    assembled = assemble_file(assembly)
    result = {
        "status": "ok",
        "artifacts": {"build/" + assembly.name: assembly.read_text(encoding="utf-8")},
        "rom": {
            "words": max(assembled.words, default=-1) + 1,
            "capacity": capacity["words_per_bank"] * capacity["banks"],
        },
    }
    if mode == "schematic":
        try:
            encoded = base64.b64encode(
                generate_schematic(assembled, config=rom)
            ).decode("ascii")
            result["artifacts"]["build/" + assembly.with_suffix(".schem").name] = (
                encoded
            )
        except SchematicError as error:
            print(error, file=sys.stderr)
            result["status"] = "partial"
    (work / "result.json").write_text(json.dumps(result), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
