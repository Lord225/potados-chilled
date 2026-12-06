"""Stage the current Linux LLVM build and Potados module for Docker."""

import os
import shutil
from pathlib import Path

from llvm.build_toolchain import configured_llvm_build

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/potados-online-toolchain"


def main():
    backend = ROOT / "llvm/build/potados-backend"
    module = Path(
        os.environ.get(
            "POTADOS_MODULE",
            Path(os.environ.get("POTADOS_BUILD", backend)) / "Potados.so",
        )
    )
    llvm = Path(os.environ.get("LLVM_BUILD", configured_llvm_build(module.parent)))
    tools = [llvm / "bin" / name for name in ("opt", "llc", "llvm-link")]
    for path in [*tools, module]:
        if not path.is_file():
            raise SystemExit(f"Missing {path}. Build the Potados toolchain first.")
    (OUT / "bin").mkdir(parents=True, exist_ok=True)
    (OUT / "lib").mkdir(exist_ok=True)
    for path in tools:
        shutil.copy2(path, OUT / "bin" / path.name)
    shutil.copy2(module, OUT / "Potados.so")
    lib = llvm / "lib"
    for path in [*lib.glob("libLLVM*.so"), *lib.glob("libLLVM*.so.*")]:
        if not path.is_file():
            continue
        target = path.resolve()
        dest = OUT / "lib" / target.name
        if not dest.is_file() or dest.stat().st_mtime_ns != target.stat().st_mtime_ns:
            shutil.copy2(target, dest)
        if path.name != target.name:
            alias = OUT / "lib" / path.name
            alias.unlink(missing_ok=True)
            alias.symlink_to(target.name)
    print(f"Staged Linux LLVM tools and plugin in {OUT}")


if __name__ == "__main__":
    main()
