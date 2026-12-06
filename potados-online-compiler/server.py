"""Serve the local Potados workspace and compile snapshots in temporary directories."""

import argparse
import functools
import json
import logging
import os
import re
import signal
import socket
import subprocess
import sys
import tempfile
import time
from collections import deque
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from threading import BoundedSemaphore, Lock, Timer
from uuid import uuid4

from .history import History

ROOT = Path(__file__).resolve().parents[1]
INCLUDE = ROOT / "llvm/compiler/include"
MAX_REQUEST = 512 * 1024
JOBS = BoundedSemaphore(2)
PART = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_.-]*")
ASSET = re.compile(r"/assets/[A-Za-z0-9_.-]+")
LOG = logging.getLogger("potados")


def log(event, **fields):
    LOG.info(json.dumps({"event": event, **fields}, ensure_ascii=True))


REJECTION_TIMES = {}
REJECTION_LOCK = Lock()


def log_rejection(reason, status):
    now = time.monotonic()
    with REJECTION_LOCK:
        previous, suppressed = REJECTION_TIMES.get(reason, (now - 10, 0))
        if now - previous >= 10:
            log("build_rejected", reason=reason, status=status, suppressed=suppressed)
            REJECTION_TIMES[reason] = (now, 0)
        else:
            REJECTION_TIMES[reason] = (previous, suppressed + 1)


class RateLimit:
    def __init__(self):
        self.recent = deque()
        self.lock = Lock()

    def allow(self, peer):
        now = time.monotonic()
        with self.lock:
            while self.recent and now - self.recent[0][0] >= 60:
                self.recent.popleft()
            if (
                len(self.recent) >= 30
                or sum(address == peer for _, address in self.recent) >= 10
            ):
                return False
            self.recent.append((now, peer))
            return True


RATE = RateLimit()


def unique_object(items):
    result = {}
    for key, value in items:
        if key in result:
            raise ValueError("Duplicate JSON field.")
        result[key] = value
    return result


def validate(request):
    if not isinstance(request, dict):
        raise ValueError("Expected a build request object.")
    fields = {"files", "entry", "mode", "optimization", "runtime", "revision"}
    if request.keys() - fields:
        raise ValueError("Unknown build request field.")
    revision = request.get("revision")
    if revision is not None and (
        type(revision) is not int or not 0 <= revision <= 2**53 - 1
    ):
        raise ValueError("Invalid project revision.")
    files = request.get("files")
    entry = request.get("entry")
    optimization = request.get("optimization")
    mode = request.get("mode")
    runtime = request.get("runtime", False)
    if not isinstance(runtime, bool):
        raise ValueError("Runtime must be a boolean.")
    if optimization not in ("O0", "O1", "O2", "O3", "Os", "Oz"):
        raise ValueError("Choose a supported optimization level.")
    if mode not in ("asm", "schematic"):
        raise ValueError("Choose a supported output mode.")
    if not isinstance(files, dict) or not 1 <= len(files) <= 64:
        raise ValueError("A build needs between 1 and 64 project files.")
    if not isinstance(entry, str) or entry not in files or not entry.endswith(".c"):
        raise ValueError("Select a C entry file from the project.")
    for name, source in files.items():
        parts = name.split("/")
        if (
            len(name) > 160
            or parts[0].lower() in {"build", "toolchain"}
            or any(not PART.fullmatch(part) for part in parts)
            or not name.endswith((".c", ".h"))
            or not isinstance(source, str)
        ):
            raise ValueError(f"Invalid source or header path: {name}")
        if "\x00" in source:
            raise ValueError("Source files must be UTF-8 text.")
        source.encode("utf-8")
        if name != entry and name.endswith(".c"):
            raise ValueError("A project supports one C entry file and local headers.")
        if any("/".join(parts[:index]) in files for index in range(1, len(parts))):
            raise ValueError(f"File and directory paths overlap: {name}")
    return files, entry, optimization, mode, runtime


def format_diagnostics(output: str, source: Path, files: dict[str, str]) -> str:
    output = output.replace(f"{source}/", "").replace(f"{INCLUDE}/", "Toolchain/")
    output = output.removeprefix("compilation failed: ")
    match = re.fullmatch(r"([^:\n]+):(\d+):(\d+): before: ([^\n]+)", output)
    if not match:
        return output

    path, line, column, token = match.groups()
    message = f"{path}:{line}:{column}: error: unexpected token {token!r}"
    lines = files.get(path, "").splitlines()
    line_index = int(line) - 1
    if not 0 <= line_index < len(lines):
        return message

    text = lines[line_index]
    prefix = text[: int(column) - 1]
    message += f"\n  {text.expandtabs(4)}\n  {' ' * len(prefix.expandtabs(4))}^"
    fixed_width_type = re.fullmatch(r"\s*(u?int(?:16|32|64)_t)\s+", prefix)
    if fixed_width_type:
        message += f"\n  Include <stdint.h> before using {fixed_width_type[1]}."
    return message


def build(request, validated):
    files, entry, optimization, mode, runtime = validated
    result = {
        "revision": request.get("revision"),
        "artifacts": {},
        "diagnostics": [],
        "status": "error",
    }
    with tempfile.TemporaryDirectory(prefix="potados-build-") as directory:
        workspace = Path(directory)
        source = workspace / "source"
        for name, content in files.items():
            path = source / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content, encoding="utf-8")
        command = [
            sys.executable,
            "-m",
            "potados-online-compiler.worker",
            directory,
            entry,
            optimization,
            mode,
            "1" if runtime else "0",
        ]
        overrides = (
            "LLVM_BUILD",
            "POTADOS_BUILD",
            "POTADOS_MODULE",
            "CLANG",
            "OPT",
            "LLC",
            "LLVM_LINK",
        )
        env = {key: os.environ[key] for key in overrides if key in os.environ}
        env.update(
            PATH="/usr/bin:/bin",
            TMPDIR=directory,
            LC_ALL="C.UTF-8",
            PYTHONDONTWRITEBYTECODE="1",
        )
        with (workspace / "compiler.log").open("w+b") as output:
            with subprocess.Popen(
                command,
                cwd=ROOT,
                env=env,
                stdin=subprocess.DEVNULL,
                stdout=output,
                stderr=subprocess.STDOUT,
                start_new_session=True,
            ) as process:
                try:
                    code = process.wait(timeout=25)
                except subprocess.TimeoutExpired:
                    os.killpg(process.pid, signal.SIGKILL)
                    process.wait()
                    result["diagnostics"].append("Build timed out.")
                    return result

            if not (workspace / "sandbox-ready").is_file():
                output.seek(0)
                LOG.error("Compiler sandbox startup failed: %r", output.read(4096))
                raise RuntimeError("The compiler sandbox could not start.")
            output.seek(0)
            diagnostics = output.read(16000).decode(errors="replace").strip()
        if diagnostics:
            result["diagnostics"].append(format_diagnostics(diagnostics, source, files))
        if code:
            if not diagnostics:
                result["diagnostics"].append(
                    "The compiler stopped or reached a resource limit."
                )
            return result
        return {
            **result,
            **json.loads((workspace / "result.json").read_text(encoding="utf-8")),
        }


class Server(ThreadingHTTPServer):
    request_queue_size = 24
    connections = BoundedSemaphore(24)

    def process_request(self, request, client_address):
        if not self.connections.acquire(blocking=False):
            self.shutdown_request(request)
            return
        try:
            super().process_request(request, client_address)
        except BaseException:
            self.connections.release()
            raise

    def process_request_thread(self, request, client_address):
        try:
            super().process_request_thread(request, client_address)
        finally:
            self.connections.release()


class Handler(SimpleHTTPRequestHandler):
    timeout = 5
    server_version = "potaDOS-clang"
    sys_version = ""

    def setup(self):
        super().setup()
        self.deadline = Timer(7, self.expire_request)
        self.deadline.daemon = True
        self.deadline.start()

    def expire_request(self):
        try:
            self.connection.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass

    def finish(self):
        self.deadline.cancel()
        super().finish()

    def end_headers(self):
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("Cross-Origin-Resource-Policy", "same-origin")
        self.send_header(
            "Content-Security-Policy",
            "default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; "
            "img-src 'self' data:; font-src 'self'; connect-src 'self'; worker-src 'self' blob:; "
            "base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
        )
        super().end_headers()

    def log_message(self, message, *args):
        # Build events are logged explicitly without echoing user-controlled paths.
        pass

    def send_json(self, payload, status=200):
        body = json.dumps(payload).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        if status in (429, 503):
            self.send_header("Retry-After", str(self.retry_after))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def local_host(self):
        hosts = self.headers.get_all("Host") or []
        return len(hosts) == 1 and re.fullmatch(
            r"(?:127\.0\.0\.1|localhost)(?::[0-9]{1,5})?", hosts[0]
        )

    def static_allowed(self):
        return self.path == "/" or (
            ASSET.fullmatch(self.path)
            and Path(self.translate_path(self.path)).is_file()
        )

    def do_GET(self):
        if not self.local_host():
            self.send_json({"error": "Use the local IDE address."}, 403)
        elif self.path == "/api/toolchain":
            files = sorted(INCLUDE.glob("*.h")) + [ROOT / "potados_spec.md"]
            self.send_json(
                {file.name: file.read_text(encoding="utf-8") for file in files}
            )
        elif self.static_allowed():
            super().do_GET()
        else:
            self.send_json({"error": "Route not found."}, 404)

    def do_HEAD(self):
        if not self.local_host():
            self.send_json({"error": "Use the local IDE address."}, 403)
        elif self.static_allowed():
            super().do_HEAD()
        else:
            self.send_json({"error": "Route not found."}, 404)

    def reject(self, reason, status, message):
        log_rejection(reason, status)
        if status in (429, 503):
            self.retry_after = 60 if status == 429 else 2
        self.send_json({"error": message}, status)

    def do_POST(self):
        if self.path != "/api/build":
            self.send_json({"error": "Route not found."}, 404)
            return
        expected = f"http://{self.headers.get('Host', '')}"
        origins = self.headers.get_all("Origin") or []
        if not self.local_host() or (origins and origins != [expected]):
            self.reject("origin", 403, "Use the local IDE address.")
            return
        if not RATE.allow(self.client_address[0]):
            self.reject("rate", 429, "Build rate limit reached. Try again shortly.")
            return
        if self.headers.get_content_type() != "application/json":
            self.reject("content_type", 415, "Expected application/json.")
            return
        lengths = self.headers.get_all("Content-Length") or []
        if (
            self.headers.get("Transfer-Encoding") is not None
            or len(lengths) != 1
            or not re.fullmatch(r"[0-9]{1,8}", lengths[0])
        ):
            self.reject("framing", 400, "Invalid request length or framing.")
            return
        length = int(lengths[0])
        if not 0 < length <= MAX_REQUEST:
            self.reject("size", 413, "Build request exceeds the 512 KiB limit.")
            return
        try:
            body = self.rfile.read(length)
            if len(body) != length:
                raise ValueError("Incomplete build request.")
            request = json.loads(body.decode("utf-8"), object_pairs_hook=unique_object)
            validated = validate(request)
        except (ValueError, RecursionError):
            self.reject(
                "validation",
                400,
                "Invalid build request. Use one C entry file and valid local headers.",
            )
            return
        except TimeoutError:
            log_rejection("request_timeout", 408)
            return
        self.deadline.cancel()
        if not JOBS.acquire(blocking=False):
            self.reject("busy", 503, "The compiler is busy. Try again shortly.")
            return
        started = time.monotonic()
        build_id = uuid4().hex
        try:
            self.server.history.save(build_id, request)
            log(
                "build_started",
                id=build_id,
                input_bytes=length,
                files=len(validated[0]),
                optimization=validated[2],
                mode=validated[3],
            )
            result = build(request, validated)
        except (OSError, RuntimeError, ValueError):
            log("build_failed", id=build_id, reason="server_error")
            self.send_json(
                {
                    "error": "The server could not complete this build.",
                    "buildId": build_id,
                },
                500,
            )
        else:
            log(
                "build_finished",
                id=build_id,
                status=result["status"],
                elapsed_ms=round((time.monotonic() - started) * 1000),
            )
            self.send_json({**result, "buildId": build_id})
        finally:
            JOBS.release()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=4175)
    parser.add_argument(
        "--history",
        type=Path,
        default=Path(os.environ.get("POTADOS_HISTORY", ROOT / "history")),
    )
    parser.add_argument("--container", action="store_true", help=argparse.SUPPRESS)
    args = parser.parse_args()
    assets = ROOT / "potados-online-compiler/build"
    if not (assets / "index.html").is_file():
        parser.error("Build the frontend with npm --prefix potados-online-compiler run build.")
    handler = functools.partial(Handler, directory=str(assets))
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")
    history = History(args.history)
    with Server(
        ("0.0.0.0" if args.container else "127.0.0.1", args.port), handler
    ) as server:
        server.history = history
        log(
            "server_started",
            url=f"http://127.0.0.1:{server.server_port}",
            history=str(history.path),
        )
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
