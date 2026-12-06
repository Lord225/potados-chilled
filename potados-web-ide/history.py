"""Private, bounded archives of accepted source snapshots."""

import json
import os
import tempfile
import time
from pathlib import Path
from threading import Lock
from zipfile import ZIP_DEFLATED, ZipFile

MAX_AGE = 7 * 86400
MAX_ARCHIVES = 200
MAX_BYTES = 64 * 1024**2


class History:
    def __init__(self, path):
        self.path = Path(path)
        self.path.mkdir(mode=0o700, parents=True, exist_ok=True)
        if self.path.is_symlink() or self.path.stat().st_mode & 0o077:
            raise OSError("History must be a private directory with mode 0700.")
        self.lock = Lock()
        self.prune()

    def prune(self):
        archives = [
            (path.stat(), path)
            for path in self.path.glob("build-*.zip")
            if path.is_file() and not path.is_symlink()
        ]
        now = time.time()
        total = 0
        for index, (info, path) in enumerate(
            sorted(archives, key=lambda item: item[0].st_mtime_ns, reverse=True)
        ):
            total += info.st_size
            if (
                index >= MAX_ARCHIVES
                or total > MAX_BYTES
                or now - info.st_mtime > MAX_AGE
            ):
                path.unlink()

    def save(self, build_id, request):
        with self.lock:
            with tempfile.NamedTemporaryFile(dir=self.path, suffix=".tmp") as pending:
                with ZipFile(pending, "w", compression=ZIP_DEFLATED) as archive:
                    for path, content in request["files"].items():
                        archive.writestr("source/" + path, content)
                    metadata = {
                        key: value for key, value in request.items() if key != "files"
                    }
                    metadata["buildId"] = build_id
                    archive.writestr("build.json", json.dumps(metadata, indent=2))
                pending.flush()
                os.fsync(pending.fileno())
                # Link the completed archive with its 0600 permissions before
                # the temporary name is automatically removed.
                os.link(pending.name, self.path / f"build-{build_id}.zip")
            self.prune()
