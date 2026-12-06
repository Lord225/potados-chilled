from __future__ import annotations

import argparse
import os
import secrets
import sys
from getpass import getpass
from pathlib import Path

from .assembler import (
    AssemblerError,
    OutputFormat,
    assemble,
    assemble_file,
    write_output,
)
from .schematic import SchematicError, generate_schematic
from .upload import UploadError, copy_command, upload_schematic

FORMAT_CHOICES = ("hex", "annotated-hex", "hex-comments", "bytecode", "binary", "schematic")


def _parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Assemble POTADOS source code")
    parser.add_argument("source", help="assembly input file, or '-' for standard input")
    parser.add_argument("-o", "--output", help="output path; defaults to standard output")
    parser.add_argument("-f", "--format", choices=FORMAT_CHOICES, default="hex", help="output format (default: hex)")
    parser.add_argument("--template", type=Path, help="ROM schematic template (defaults to bundled POTADOS16 ROM)")
    parser.add_argument("--schematic-config", type=Path, help="JSON overrides for the ROM layout and block states")
    parser.add_argument("--upload", action="store_true", help="generate and upload a schematic to Redstonefun")
    parser.add_argument("--nick", help="Redstonefun login (or REDSTONEFUN_NICK)")
    parser.add_argument("--pass", dest="password", help="Redstonefun password (or REDSTONEFUN_PASSWORD; prompts if omitted)")
    parser.add_argument("-c", "--copy", action="store_true", help="copy the uploaded schematic's load command")
    return parser


def run(argv: list[str] | None = None) -> int:
    parser = _parser()
    args = parser.parse_args(argv)
    if args.copy and not args.upload:
        parser.error("--copy requires --upload")
    if (args.template or args.schematic_config) and not (args.upload or args.format == "schematic"):
        parser.error("--template and --schematic-config require --format schematic or --upload")
    nick = args.nick or os.environ.get("REDSTONEFUN_NICK")
    if args.upload and not nick:
        parser.error("--upload requires --nick or REDSTONEFUN_NICK")
    try:
        if args.source == "-":
            result = assemble(sys.stdin.read(), filename="<stdin>")
        else:
            result = assemble_file(Path(args.source))
        if args.upload or args.format == "schematic":
            schematic = generate_schematic(result, args.template, args.schematic_config)
            if args.upload:
                assert isinstance(nick, str) and nick
                if args.output:
                    output = Path(args.output)
                else:
                    if "/" in nick or "\\" in nick:
                        raise UploadError("Redstonefun nickname must not contain path separators")
                    output = Path("cache", "potados", f"{nick}@{secrets.token_hex(5)}.schem")
                if output.suffix.lower() != ".schem":
                    raise SchematicError("Upload output path must end in .schem")
                password = args.password or os.environ.get("REDSTONEFUN_PASSWORD")
                if not password:
                    if not sys.stdin.isatty():
                        raise UploadError("Provide --pass or REDSTONEFUN_PASSWORD when using non-interactive input")
                    password = getpass("Redstonefun password: ")
                output.parent.mkdir(parents=True, exist_ok=True)
                output.write_bytes(schematic)
                print(f"Schematic saved to {output}")
                command = upload_schematic(output, nick, password)
                print("Schematic has been uploaded!")
                print(command)
                if args.copy:
                    copy_command(command)
                    print("Command copied to clipboard")
            elif args.output:
                Path(args.output).write_bytes(schematic)
            else:
                sys.stdout.buffer.write(schematic)
            return 0
        output_format: OutputFormat = "annotated-hex" if args.format == "hex-comments" else args.format
        if args.output:
            write_output(result, Path(args.output), output_format)
        else:
            rendered = result.render(output_format)
            if isinstance(rendered, bytes):
                sys.stdout.buffer.write(rendered)
            else:
                sys.stdout.write(rendered)
        return 0
    except (AssemblerError, SchematicError, UploadError) as error:
        print(error, file=sys.stderr)
        return 1
    except OSError as error:
        print(f"I/O error: {error}", file=sys.stderr)
        return 1


def main() -> None:
    raise SystemExit(run())
