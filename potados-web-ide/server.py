"""Serve the local Potados workspace and compile snapshots in temporary directories."""

import argparse
import functools
import json
import logging
import os
import re
import signal
import socket
import stat
import subprocess
import sys
import tempfile
import time
from collections import deque
from html.parser import HTMLParser
from http.client import HTTPConnection, HTTPException, HTTPSConnection
from http.cookies import CookieError, SimpleCookie
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from threading import BoundedSemaphore, Lock, Timer
from typing import cast
from urllib.parse import urlsplit
from uuid import uuid4

from .history import History
from .sandbox import wrap_build

ROOT = Path(__file__).resolve().parents[1]
INCLUDE = ROOT / "llvm/compiler/include"
MAX_REQUEST = 512 * 1024
JOBS = BoundedSemaphore(2)
EDITOR_AUTH_CHECKS = BoundedSemaphore(4)
PART = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_.-]*")
ASSET = re.compile(r"/assets/[A-Za-z0-9_.-]+")
LOG = logging.getLogger("potados")
PUBLIC_ORIGIN = "https://redstonefun.pl"
PUBLIC_HOST = "redstonefun.pl"
LOGIN_REDIRECT = PUBLIC_ORIGIN + "/login?next=/potados/"
REQUIRE_AUTH = os.environ.get("REQUIRE_AUTH", "false").strip().lower()
LOGIN_CHECK = urlsplit(
    os.environ.get("POTADOS_REDSTONEFUN_LOGIN_URL", PUBLIC_ORIGIN + "/login")
)


def redstonefun_cookies(headers: list[str]) -> str:
    raw = "; ".join(headers)
    if len(raw) > 8192:
        return ""
    cookies = SimpleCookie()
    try:
        cookies.load(raw)
    except CookieError:
        return ""
    return "; ".join(
        cookies[name].OutputString()
        for name in ("session", "remember_token")
        if name in cookies and cookies[name].value
    )


def is_signed_in(cookies: str) -> bool:
    connection_type = (
        HTTPSConnection if LOGIN_CHECK.scheme == "https" else HTTPConnection
    )
    connection = connection_type(LOGIN_CHECK.netloc, timeout=2)
    try:
        connection.request("GET", "/login", headers={"Cookie": cookies})
        with connection.getresponse() as response:
            if response.status == 200:
                return False
            if response.status in (302, 303) and response.getheader("Location") in {
                "/profil",
                PUBLIC_ORIGIN + "/profil",
            }:
                return True
            raise OSError("Unexpected response from the RedstoneFUN sign-in check.")
    finally:
        connection.close()


class AccountLink(HTMLParser):
    """Read the account label rendered by RedstoneFUN's navigation."""

    def __init__(self):
        super().__init__()
        self.in_nav = False
        self.in_account = False
        self.in_label = False
        self.labels = []

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if tag == "nav":
            self.in_nav = "navbar-custom" in (attrs.get("class") or "").split()
        elif tag == "a" and self.in_nav:
            classes = (attrs.get("class") or "").split()
            self.in_account = attrs.get("href") == "/profil" and "lh-1" in classes
            if self.in_account:
                self.labels.append([])
        elif tag == "span" and self.in_account:
            self.in_label = True

    def handle_data(self, data):
        if self.in_label:
            self.labels[-1].append(data)

    def handle_endtag(self, tag):
        if tag in {"span", "a", "nav"}:
            self.in_label = False
        if tag in {"a", "nav"}:
            self.in_account = False
        if tag == "nav":
            self.in_nav = False

    def nickname(self):
        if len(self.labels) == 1:
            label = "".join(self.labels[0]).strip()
            if 0 < len(label) <= 64 and label.isprintable():
                return label
        return None


def signed_in_nickname(cookies: str) -> str | None:
    connection_type = (
        HTTPSConnection if LOGIN_CHECK.scheme == "https" else HTTPConnection
    )
    connection = connection_type(LOGIN_CHECK.netloc, timeout=2)
    try:
        # This page renders the same navbar without fetching account data.
        connection.request(
            "GET",
            "/regulamin",
            headers={"Cookie": cookies, "Cache-Control": "no-cache"},
        )
        with connection.getresponse() as response:
            vary = response.getheader("Vary", "").lower().split(",")
            if (
                response.status != 200
                or response.headers.get_content_type() != "text/html"
                or "cookie" not in {field.strip() for field in vary}
                or response.getheader("Age", "0") != "0"
            ):
                return None
            parser = AccountLink()
            parser.feed(response.read(65536).decode("utf-8"))
            return parser.nickname()
    except (HTTPException, OSError, UnicodeError, AssertionError):
        return None
    finally:
        connection.close()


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
            if len(self.recent) >= 30 or (
                peer is not None
                and sum(address == peer for _, address in self.recent) >= 10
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
    fields = {"files", "entry", "mode", "optimization", "runtime", "fast_math", "revision"}
    if request.keys() - fields:
        raise ValueError("Unknown build request field.")
    revision = request.get("revision")
    if revision is not None and (
        type(revision) is not int or not 0 <= revision <= 2**53 - 1
    ):
        raise ValueError("Invalid project revision.")
    files = request.get("files")
    entry = request.get("entry")
    mode = request.get("mode")
    runtime = request.get("runtime", False)
    if not isinstance(runtime, bool):
        raise ValueError("Runtime must be a boolean.")
    fast_math = request.get("fast_math", False)
    if not isinstance(fast_math, bool):
        raise ValueError("Fast math must be a boolean.")
    if mode not in ("asm", "schematic"):
        raise ValueError("Choose a supported output mode.")
    if not isinstance(files, dict) or not 1 <= len(files) <= 64:
        raise ValueError("A build needs between 1 and 64 project files.")
    if (
        not isinstance(entry, str)
        or entry not in files
        or not entry.endswith((".c", ".asm"))
    ):
        raise ValueError("Select a C or assembly source file from the project.")
    optimization = request.get("optimization", "O3")
    if optimization not in ("O0", "O1", "O2", "O3", "Os", "Oz"):
        raise ValueError("Choose a supported optimization level.")
    for name, source in files.items():
        parts = name.split("/")
        if (
            len(name) > 160
            or parts[0].lower() in {"build", "toolchain"}
            or any(not PART.fullmatch(part) for part in parts)
            or not isinstance(source, str)
        ):
            raise ValueError(f"Invalid project file path: {name}")
        if "\x00" in source:
            raise ValueError("Source files must be UTF-8 text.")
        source.encode("utf-8")
        if any("/".join(parts[:index]) in files for index in range(1, len(parts))):
            raise ValueError(f"File and directory paths overlap: {name}")
    return files, entry, optimization, mode, runtime, fast_math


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
    files, entry, optimization, mode, runtime, fast_math = validated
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
            "potados-web-ide.worker",
            directory,
            entry,
            optimization,
            mode,
            "1" if runtime else "0",
            "1" if fast_math else "0",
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
        if os.environ.get("POTADOS_SANDBOX") == "bwrap":
            command = wrap_build(ROOT, workspace, command)
            env["POTADOS_SANDBOX"] = "bwrap"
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

            if not (workspace / "sandbox-ready").is_file(follow_symlinks=False):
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
        # A worker can modify the job directory. Read only the bounded regular
        # result file, even if a failed worker left a different entry there.
        fd = os.open(
            workspace / "result.json", os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK
        )
        with os.fdopen(fd, "rb") as output:
            if not stat.S_ISREG(os.fstat(output.fileno()).st_mode):
                raise ValueError("Invalid compiler result file.")
            data = output.read(8 * 1024**2 + 1)
            if len(data) > 8 * 1024**2:
                raise ValueError("Compiler result is too large.")
        return {**result, **json.loads(data)}


class Server(ThreadingHTTPServer):
    history: History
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

    def handle_error(self, request, client_address):
        if not isinstance(sys.exception(), (ConnectionError, TimeoutError)):
            super().handle_error(request, client_address)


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
            "default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; "
            "img-src 'self' data:; font-src 'self'; connect-src 'self'; worker-src 'self' blob:; "
            "base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
        )
        super().end_headers()

    def log_message(self, format, *args):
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

    def request_origin(self):
        hosts = self.headers.get_all("Host") or []
        if len(hosts) == 1:
            if hosts[0] == PUBLIC_HOST:
                return PUBLIC_ORIGIN
            if re.fullmatch(r"(?:127\.0\.0\.1|localhost)(?::[0-9]{1,5})?", hosts[0]):
                return f"http://{hosts[0]}"
        return None

    def static_allowed(self):
        return self.path == "/" or (
            ASSET.fullmatch(self.path)
            and Path(self.translate_path(self.path)).is_file()
        )

    def do_GET(self):
        origin = self.request_origin()
        if not origin:
            self.send_json({"error": "Unrecognized IDE address."}, 403)
        elif self.path == "/healthz" and origin != PUBLIC_ORIGIN:
            self.send_json({"status": "ok"})
        elif self.path == "/":
            if self.allow_editor():
                super().do_GET()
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
        if not self.request_origin():
            self.send_json({"error": "Unrecognized IDE address."}, 403)
        elif self.path == "/":
            if self.allow_editor():
                super().do_HEAD()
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
        expected = self.request_origin()
        origins = self.headers.get_all("Origin") or []
        public_request = expected == PUBLIC_ORIGIN
        needs_login = REQUIRE_AUTH == "true"
        if not expected or (
            (origins or public_request or needs_login) and origins != [expected]
        ):
            self.reject("origin", 403, "Builds must come from the IDE.")
            return
        cookies = (
            redstonefun_cookies(self.headers.get_all("Cookie") or [])
            if public_request or needs_login
            else ""
        )
        if needs_login and not cookies:
            self.require_login()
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
        # Nginx limits public clients individually. Its connection to Docker has a shared IP.
        peer = None if public_request else self.client_address[0]
        if not RATE.allow(peer):
            self.reject("rate", 429, "Build rate limit reached. Try again shortly.")
            return
        if not JOBS.acquire(blocking=False):
            self.reject("busy", 503, "The compiler is busy. Try again shortly.")
            return
        try:
            signed_in = self.check_login(cookies) if cookies else False
            if needs_login and signed_in is not True:
                if signed_in is None:
                    self.reject(
                        "auth_unavailable",
                        503,
                        "RedstoneFUN sign-in is unavailable. Try again shortly.",
                    )
                else:
                    self.require_login()
                return
            self.handle_build(length, signed_in, cookies)
        finally:
            JOBS.release()

    def check_login(self, cookies):
        try:
            return is_signed_in(cookies)
        except (OSError, HTTPException):
            return None

    def allow_editor(self):
        if REQUIRE_AUTH != "true":
            return True
        cookies = redstonefun_cookies(self.headers.get_all("Cookie") or [])
        signed_in = False
        if cookies:
            if not EDITOR_AUTH_CHECKS.acquire(blocking=False):
                self.reject("auth_busy", 503, "RedstoneFUN sign-in check is busy.")
                return False
            try:
                signed_in = self.check_login(cookies)
            finally:
                EDITOR_AUTH_CHECKS.release()
        if signed_in is True:
            return True
        if signed_in is None:
            self.reject(
                "auth_unavailable",
                503,
                "RedstoneFUN sign-in is unavailable. Try again shortly.",
            )
        else:
            self.send_response(302)
            self.send_header("Location", LOGIN_REDIRECT)
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", "0")
            self.end_headers()
        return False

    def require_login(self):
        self.send_json({"error": "Sign in to RedstoneFUN to build."}, 401)

    def handle_build(self, length, signed_in, cookies):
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
                "Invalid build request. Choose a .c or .asm file and use valid project-relative paths.",
            )
            return
        except TimeoutError:
            log_rejection("request_timeout", 408)
            return
        self.deadline.cancel()
        started = time.monotonic()
        build_id = uuid4().hex
        entry = validated[1]
        log_fields = {
            "id": build_id,
            "nickname": signed_in_nickname(cookies) if signed_in is True else None,
            "signed_in": signed_in is True,
            "action": "assemble" if entry.endswith(".asm") else "compile",
            "entry": entry,
        }
        try:
            cast(Server, self.server).history.save(build_id, request)
            log(
                "build_started",
                **log_fields,
                input_bytes=length,
                files=len(validated[0]),
                optimization=validated[2],
                mode=validated[3],
            )
            result = build(request, validated)
        except (OSError, RuntimeError, ValueError):
            log("build_failed", **log_fields, reason="server_error")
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
                **log_fields,
                status=result["status"],
                elapsed_ms=round((time.monotonic() - started) * 1000),
            )
            self.send_json({**result, "buildId": build_id, "signedIn": signed_in})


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
    if REQUIRE_AUTH not in {"true", "false"}:
        parser.error("REQUIRE_AUTH must be true or false.")
    if (
        LOGIN_CHECK.scheme not in {"http", "https"}
        or not LOGIN_CHECK.hostname
        or LOGIN_CHECK.username is not None
        or LOGIN_CHECK.path != "/login"
        or LOGIN_CHECK.query
        or LOGIN_CHECK.fragment
    ):
        parser.error(
            "POTADOS_REDSTONEFUN_LOGIN_URL must point to the RedstoneFUN /login route."
        )
    assets = ROOT / "potados-web-ide/build"
    if not (assets / "index.html").is_file():
        parser.error("Build the frontend with npm --prefix potados-web-ide run build.")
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
