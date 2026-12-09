#!/usr/bin/env python3
"""Compile freestanding C or LLVM IR to POTADOS assembly or a flat ROM image."""

from __future__ import annotations

import argparse
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Literal

from potados_asm import AssemblerError, assemble

from ..build_toolchain import configured_llvm_build
from .frontend import DATA_LAYOUT, compile_c

COMPILER = Path(__file__).resolve().parent
ROOT = COMPILER.parent
CompileFormat = Literal["asm", "hex", "annotated-hex", "binary"]
DEFAULT_OPTIMIZATION = "O3"


def tool(name: str, build: Path, override: str | None = None) -> str:
    if override:
        result = shutil.which(override) or (
            override if Path(override).is_file() else None
        )
    else:
        result = (
            str(build / "bin" / name)
            if (build / "bin" / name).is_file()
            else shutil.which(name)
        )
    if not result:
        raise RuntimeError(
            f"cannot find {name}; run llvm/build_toolchain.py llvm or set {name.upper().replace('-', '_')}"
        )
    return str(result)


def tool_env(executable: str) -> dict[str, str] | None:
    # Unpacked Linux LLVM distributions may need their adjacent shared library.
    lib = Path(executable).resolve().parent.parent / "lib"
    if sys.platform.startswith("linux") and any(lib.glob("libLLVM*.so*")):
        inherited = os.environ.get("LD_LIBRARY_PATH")
        search_path = str(lib) + (os.pathsep + inherited if inherited else "")
        return {**os.environ, "LD_LIBRARY_PATH": search_path}
    return None


def run(command: list[str], verbose: bool) -> None:
    if verbose:
        print("+ " + shlex.join(command), file=sys.stderr, flush=True)
    subprocess.run(command, check=True, env=tool_env(command[0]))


def tool_version(executable: str) -> int:
    result = subprocess.run(
        [executable, "--version"],
        capture_output=True,
        text=True,
        check=True,
        timeout=10,
        env=tool_env(executable),
    )
    match = re.search(
        r"(?:clang |LLVM )?version\s+(\d+)(?:\.|\s)", result.stdout + result.stderr
    )
    if not match:
        raise RuntimeError(f"cannot determine LLVM version of {executable}")
    return int(match.group(1))


def compile_native_c(
    source: Path, output: Path, *, clang: str, optimization: str
) -> Path:
    """Use the word-aware C frontend; Clang supplies preprocessing only."""
    return compile_c(
        source, output, clang=clang, env=tool_env(clang), optimization=optimization
    )


def check_entry(ir: Path, flags: list[str]) -> None:
    """Give a useful error before code generation of a non-runnable module."""
    entry = "main"
    startup = True
    for index, flag in enumerate(flags):
        option = flag.lstrip("-")
        if option.startswith("potados-entry="):
            entry = option.split("=", 1)[1]
        elif option == "potados-entry" and index + 1 < len(flags):
            entry = flags[index + 1]
        elif option.startswith("potados-no-startup"):
            startup = option.partition("=")[2].lower() in {"false", "0"}
    if not startup:
        return
    definitions = re.findall(
        r'^\s*define\b[^@\n]*@(?:"([^"]+)"|([-\w.$]+))\s*\(',
        ir.read_text(encoding="utf-8"),
        re.MULTILINE,
    )
    if entry not in {quoted or bare for quoted, bare in definitions}:
        raise RuntimeError(
            f"program has no definition of entry function '{entry}'; "
            "define it, select --llc-flag=-potados-entry=NAME, "
            "or emit library assembly with --llc-flag=-potados-no-startup"
        )


def check_data_layout(text: str) -> None:
    # Inspect only the top-level metadata declaration. LLVM itself supplies
    # the accepted layout below, before optimization, without editing IR text.
    match = re.search(r'^\s*target\s+datalayout\s*=\s*"([^"]*)"', text, re.MULTILINE)
    if match and match[1] and match[1] != DATA_LAYOUT:
        raise RuntimeError(
            "incompatible private LLVM storage layout; regenerate IR with "
            "the POTADOS native-word frontend (expected '" + DATA_LAYOUT + "')"
        )


def check_word_profile(text: str) -> None:
    """Keep LLVM octet storage assumptions out of native word operations."""
    if not re.search(r'!"potados\.word-addressed"\s*,\s*i32\s+1\b', text):
        raise RuntimeError(
            "IR is missing the potados.word-addressed=1 ABI marker; "
            "ordinary host/MSP430 IR is not native-word POTADOS IR"
        )
    for raw_line in text.splitlines():
        line = raw_line.split(";", 1)[0].strip()
        if re.search(
            r"(?:^|=\s*)(?:load|store|getelementptr|ptrtoint|atomicrmw|cmpxchg)\b", line
        ):
            raise RuntimeError(
                "native-word IR must use POTADOS word memory/address operations, "
                "not ordinary LLVM load/store/GEP/ptrtoint operations"
            )
        if re.search(r'@"?llvm\.mem(?:cpy|move|set)\.', line):
            raise RuntimeError(
                "LLVM memory intrinsics count octets; use POTADOS native cell memory operations"
            )
        if re.search(r"\b(?:global|constant|alloca)\b", line) and re.search(
            r"\bi(?:1|8)\b", line
        ):
            raise RuntimeError(
                "native-word IR storage must use cells of at least 16 bits"
            )


def compile_source(
    source: Path,
    output: Path,
    *,
    optimization: str = DEFAULT_OPTIMIZATION,
    fast_math: bool = False,
    llvm_build: Path | None = None,
    module: Path | None = None,
    clang: str | None = None,
    runtime: bool = True,
    output_format: CompileFormat = "asm",
    verbose: bool = False,
    extra_llc_flags: list[str] | None = None,
) -> Path:
    source = source.resolve()
    output = output.resolve()
    backend_dir = Path(os.environ.get("POTADOS_BUILD", ROOT / "build/potados-backend"))
    module = module or Path(
        os.environ.get(
            "POTADOS_MODULE",
            backend_dir
            / ("Potados.dylib" if sys.platform == "darwin" else "Potados.so"),
        )
    )
    llvm_build = Path(
        llvm_build
        or os.environ.get("LLVM_BUILD")
        or configured_llvm_build(module.resolve().parent)
    ).resolve()
    if not source.is_file():
        raise RuntimeError(f"source does not exist: {source}")
    if not module.is_file():
        raise RuntimeError(
            f"backend module is missing: {module}; run llvm/build_toolchain.py backend"
        )
    if source.suffix.lower() not in {".c", ".ll", ".bc"}:
        raise RuntimeError("input must be freestanding C (.c) or LLVM IR (.ll/.bc)")
    if source == output:
        raise RuntimeError("input and output must be different files")
    frontend = output.with_suffix(
        ".frontend.bc" if source.suffix.lower() == ".bc" else ".frontend.ll"
    )
    optimized = output.with_suffix(".optimized.ll")
    assembly = output if output_format == "asm" else output.with_suffix(".asm")
    if source in {optimized, assembly}:
        raise RuntimeError(
            "an intermediate output would overwrite the input; choose a different output basename"
        )
    opt = tool("opt", llvm_build, os.environ.get("OPT"))
    llc = tool("llc", llvm_build, os.environ.get("LLC"))
    for name, executable in (("opt", opt), ("llc", llc)):
        major = tool_version(executable)
        if major != 23:
            raise RuntimeError(
                f"{name} is LLVM {major}; the POTADOS module requires the pinned LLVM 23 tools"
            )
    is_c_source = source.suffix.lower() == ".c"
    clang = (
        tool("clang", llvm_build, clang or os.environ.get("CLANG"))
        if is_c_source or runtime
        else None
    )
    llvm_link = (
        tool("llvm-link", llvm_build, os.environ.get("LLVM_LINK")) if runtime else None
    )
    flags = extra_llc_flags or []
    output.parent.mkdir(parents=True, exist_ok=True)
    if is_c_source:
        assert clang is not None
        compile_native_c(source, frontend, clang=clang, optimization=optimization)
        ir_source = frontend
    else:
        if source != frontend:
            shutil.copyfile(source, frontend)
        ir_source = frontend
    with tempfile.TemporaryDirectory(prefix="potados-compile-") as temporary:
        work = Path(temporary)
        # Decode bitcode without replacing an explicit layout, so a 64-bit
        # input cannot silently acquire the target's 16-bit pointer model.
        textual_input = ir_source
        if source.suffix.lower() == ".bc":
            textual_input = work / "input.ll"
            run(
                [
                    opt,
                    "-S",
                    "-mtriple=unknown-unknown-none",
                    "-passes=verify",
                    str(ir_source),
                    "-o",
                    str(textual_input),
                ],
                verbose,
            )
        check_data_layout(textual_input.read_text(encoding="utf-8"))
        check_word_profile(textual_input.read_text(encoding="utf-8"))
        runtime_ir = work / "runtime.ll"
        exports: set[str] = set()
        if runtime:
            assert clang is not None
            compile_native_c(
                COMPILER / "runtime/potados-runtime.c",
                runtime_ir,
                clang=clang,
                optimization=optimization,
            )
            # The runtime frontend emits ordinary C identifiers. Only public
            # definitions can satisfy references from the application.
            exports = set(
                re.findall(
                    r'^define (?!internal\b)[^@\n]*@"?(\w+)"?\(',
                    runtime_ir.read_text(encoding="utf-8"),
                    re.MULTILINE,
                )
            )

        opt_flags = [
            opt,
            "-load-pass-plugin=" + str(module.resolve()),
            "-S",
            "-mtriple=unknown-unknown-none",
            "-data-layout=" + DATA_LAYOUT,
        ]
        llc_flags = [
            llc,
            "-load=" + str(module.resolve()),
            "-march=potados_chilled",
            "-mcpu=generic",
            "-filetype=asm",
            "-verify-machineinstrs",
            *flags,
        ]

        def candidate(level: str):
            candidate_ir = work / f"{level}.ll"
            generated = work / f"{level}.asm"
            size_flags = ["-force-attribute=optsize"] if level in {"Os", "Oz"} else []
            if level == "Oz":
                size_flags.append("-force-attribute=minsize")
            pipeline = "forceattrs,default<O2>" if size_flags else f"default<{level}>"
            if fast_math:
                # Optimization can pack half arithmetic into vectors. The FPU
                # lowering pass maps scalar operations to native word calls.
                pipeline = (
                    f"function(potados-expose-fpu),{pipeline},"
                    "function(scalarizer),potados-lower-fpu"
                )
            run(
                [
                    *opt_flags,
                    *size_flags,
                    f"-passes={pipeline}",
                    str(ir_source),
                    "-o",
                    str(candidate_ir),
                ],
                verbose,
            )
            # Retain this intermediate even if entry point validation fails.
            if level == optimization:
                shutil.copyfile(candidate_ir, optimized)
            check_entry(candidate_ir, flags)
            run([*llc_flags, str(candidate_ir), "-o", str(generated)], verbose)
            text = generated.read_text(encoding="utf-8")

            # llc introduces calls such as __udivhi3 after IR optimization.
            # Inspect the actual symbol operands, including address-taken uses.
            if exports:
                code = re.sub(r";[^\n]*", "", text)
                defined = re.findall(
                    r"^([\w.$]+):|^\.equ\s+([\w.$]+),", code, re.MULTILINE
                )
                needed = exports.intersection(re.findall(r"[\w.$]+", code))
                for label, constant in defined:
                    needed.discard(label or constant)
                if needed:
                    assert llvm_link is not None
                    library = work / "selected-runtime.ll"
                    run(
                        [
                            *opt_flags,
                            *size_flags,
                            "-internalize-public-api-list=" + ",".join(sorted(needed)),
                            f"-passes=internalize,globaldce,{pipeline},globaldce",
                            str(runtime_ir),
                            "-o",
                            str(library),
                        ],
                        verbose,
                    )
                    linked = work / f"{level}-linked.ll"
                    run(
                        [
                            llvm_link,
                            "-S",
                            str(candidate_ir),
                            str(library),
                            "-o",
                            str(linked),
                        ],
                        verbose,
                    )
                    candidate_ir = linked
                    run([*llc_flags, str(candidate_ir), "-o", str(generated)], verbose)
                    text = generated.read_text(encoding="utf-8")
            return candidate_ir, text, assemble(text, filename=str(assembly))

        best_ir, text, result = candidate(optimization)
        if optimization == "Oz":
            # On this word ISA, unrolling can eliminate an entire local array.
            # Measure after instruction and pseudo-instruction expansion.
            try:
                speed_ir, speed_text, speed_result = candidate("O3")
            except (AssemblerError, subprocess.CalledProcessError):
                # An optional speed transformation may be unsupported by llc.
                pass
            else:
                if max(speed_result.words, default=-1) < max(result.words, default=-1):
                    best_ir, text, result = speed_ir, speed_text, speed_result
        shutil.copyfile(best_ir, optimized)
        assembly.write_text(text, encoding="utf-8")
        if output_format != "asm":
            rendered = result.render(output_format)
            if isinstance(rendered, bytes):
                output.write_bytes(rendered)
            else:
                output.write_text(rendered, encoding="utf-8")
    return output


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("-o", "--output", type=Path, required=True)
    optimization = parser.add_mutually_exclusive_group()
    for level in ("O0", "O1", "O2", "O3", "Os", "Oz"):
        optimization.add_argument(
            "-" + level, dest="optimization", action="store_const", const=level
        )
    parser.set_defaults(optimization=DEFAULT_OPTIMIZATION)
    parser.add_argument(
        "--fast-math",
        action="store_true",
        help="allow relaxed binary16 arithmetic optimizations",
    )
    parser.add_argument("--format", choices=["asm", "hex", "annotated-hex", "binary"])
    parser.add_argument("--llvm-build", type=Path)
    parser.add_argument("--module", type=Path)
    parser.add_argument("--clang")
    parser.add_argument("--no-runtime", action="store_true")
    parser.add_argument("--llc-flag", action="append", default=[])
    parser.add_argument("--verbose", action="store_true")
    args = parser.parse_args(argv)
    output_format = args.format or (
        "hex"
        if args.output.suffix == ".hex"
        else "binary"
        if args.output.suffix == ".bin"
        else "asm"
    )
    try:
        compile_source(
            args.source,
            args.output,
            optimization=args.optimization,
            fast_math=args.fast_math,
            llvm_build=args.llvm_build,
            module=args.module,
            clang=args.clang,
            runtime=not args.no_runtime,
            output_format=output_format,
            verbose=args.verbose,
            extra_llc_flags=args.llc_flag
            + shlex.split(os.environ.get("POTADOS_EXTRA_FLAGS", "")),
        )
        return 0
    except (
        OSError,
        RuntimeError,
        ValueError,
        AssemblerError,
        subprocess.CalledProcessError,
        subprocess.TimeoutExpired,
    ) as error:
        print(f"compilation failed: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
