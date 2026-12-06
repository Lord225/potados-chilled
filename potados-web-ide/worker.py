"""Build one source snapshot inside the compiler sandbox."""

import base64
import json
import os
import sys
from functools import partial
from pathlib import Path

from potados_asm.assembler import AssemblerError, assemble_file
from potados_asm.schematic import SchematicError, generate_schematic

from .sandbox import isolate

ROOT = Path(__file__).resolve().parents[1]


def prepare_compiler(source, assembly, optimization, runtime, fast_math):
    from llvm.compiler import driver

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
    readable = [
        ROOT / "llvm/compiler",
        module,
        Path("/etc/ld.so.cache"),
        *library_roots,
        *(
            path.resolve()
            for lib in library_roots
            for path in lib.glob("libLLVM*.so*")
            if path.is_file()
        ),
    ]
    executables = [
        *tools.values(),
        Path("/usr/lib"),
        Path("/usr/lib64"),
        Path("/lib"),
        Path("/lib64"),
        *library_roots,
    ]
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
    if fast_math == "1":
        command.append("--fast-math")
    return partial(driver.main, command), readable, executables


def main():
    directory, entry, optimization, mode, runtime, fast_math = sys.argv[1:]
    work = Path(directory)
    source = work / "source" / entry
    assembly_only = source.suffix == ".asm"
    assembly = source if assembly_only else work / (source.stem + ".asm")
    rom = ROOT / "asm/src/rom.json"
    capacity = json.loads(rom.read_text())
    readable = [
        Path(sys.base_prefix) / "lib",
        Path(sys.prefix),
        ROOT / "asm/src",
        Path("/etc/ld.so.cache"),
        Path("/usr/lib"),
        Path("/usr/lib64"),
        Path("/lib"),
        Path("/lib64"),
    ]
    executables = []
    compile_c = None
    if not assembly_only:
        compile_c, compiler_files, executables = prepare_compiler(
            source, assembly, optimization, runtime, fast_math
        )
        readable.extend(compiler_files)
    isolate(
        work,
        readable,
        executables,
        filesystem_sandboxed=os.environ.get("POTADOS_SANDBOX") == "bwrap",
    )
    (work / "sandbox-ready").touch()

    if compile_c is not None and (status := compile_c()):
        return status
    try:
        assembled = assemble_file(assembly)
    except AssemblerError as error:
        print(error, file=sys.stderr)
        return 1
    artifacts = {"build/" + assembly.with_suffix(".hex").name: assembled.to_hex()}
    if not assembly_only:
        artifacts["build/" + assembly.name] = assembly.read_text(encoding="utf-8")
    result = {
        "status": "ok",
        "artifacts": artifacts,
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
            artifacts["build/" + assembly.with_suffix(".schem").name] = encoded
        except SchematicError as error:
            print(error, file=sys.stderr)
            result["status"] = "partial"
    (work / "result.json").write_text(json.dumps(result), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
