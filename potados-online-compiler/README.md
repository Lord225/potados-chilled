# potaDOS clang

## Run from the repository

Use Node.js 22.12 or newer, uv, Clang, and the repository's LLVM 23 toolchain and Potados backend. If the toolchain is missing, see the [compiler setup](../llvm/README.md).

Run these commands from the repository root.

```sh
uv sync
npm --prefix potados-online-compiler ci
npm --prefix potados-online-compiler run build
uv run python -m potados-online-compiler.server
```

Open [127.0.0.1:4175](http://127.0.0.1:4175/). The server binds to loopback by default. Add `--port 4176` to choose another port. The compiler requires Linux x86-64 or arm64 with Landlock and `libseccomp.so.2`. Builds fail closed if the worker cannot apply its restrictions.

The workspace opens with Bubble Sort. Use **New project** to create another example. Projects, open files, build settings, and outputs are saved in the current browser profile. Use **Build** or F1 → **Potados: Build Project**. The build folder shows read-only assembly and a schematic download. Ctrl-click an include or browse the project’s **toolchain** folder. **Split editor** opens another pane and prefers the current assembly artifact. Click a pane to choose where Explorer opens the next file. The lightweight C service indexes project declarations and bundled headers for Ctrl+Space completion, hover, and F12 navigation. It uses declaration patterns, and the compiler supplies diagnostics.

The default uses `-Oz` and omits the standard runtime to fit the 1,024-word schematic. Enable **Link standard runtime** in **Build settings** for routines such as `memcpy` or the MMIO helpers. The full runtime takes most of the bundled ROM, so larger builds can still inspect their assembly when schematic export reports overflow.

## Package the local Docker image

Use a Linux LLVM build and Potados module compatible with Ubuntu 24.04 and the image architecture. The packaging command uses the same `LLVM_BUILD`, `POTADOS_BUILD`, and `POTADOS_MODULE` overrides as the compiler.

```sh
uv run python -m potados-online-compiler.package_toolchain
docker build -f potados-online-compiler/Dockerfile -t potados-online-compiler:local .
docker run --init --rm --name potados-clang-local \
  --read-only --tmpfs /tmp:rw,noexec,nosuid,nodev,size=128m,mode=1777 \
  --cap-drop=ALL --security-opt=no-new-privileges \
  --memory=1536m --cpus=2 --pids-limit=64 \
  --log-driver=local --log-opt max-size=5m --log-opt max-file=3 \
  --mount source=potados-clang-history,target=/var/lib/potados/history \
  -p 127.0.0.1:4175:4175 potados-online-compiler:local
```

The image bundles the frontend, compiler, headers, assembler, and schematic template. The host and Docker launch commands both use port 4175 by default, so stop the host server before starting the container on that port.

## Build data and logs

Each accepted build saves a private ZIP containing the submitted C source, headers, and build settings. ZIPs contain a `source/` directory and `build.json`. Compiler errors still produce a snapshot. Generated artifacts are returned to the browser. The history is private to the server and has no HTTP route.

The host server writes to `history/` at the repository root. Set `--history PATH` or `POTADOS_HISTORY` to choose another private directory. The Docker command uses the `potados-clang-history` named volume so snapshots survive container replacement. History is pruned at startup and when saving a build. Pruning keeps at most 200 archives or 64 MiB and removes archives older than seven days.

Logs go to standard error and are available through `docker logs potados-clang-local` in Docker. Startup, accepted builds, results, server errors, and sampled rejections use structured event records. Match an output panel's build ID to its log entries and ZIP filename. Application build events omit submitted source text and compiler diagnostics.

## Local security boundary

The build API accepts up to 512 KiB per snapshot and 64 files. It permits two concurrent builds, up to 10 build requests per peer per minute, and up to 30 across the server per minute. Excess requests receive 429 or 503, and a connection cap and request deadline bound slow clients. The worker restricts filesystem access with Landlock, blocks socket creation with seccomp, and applies time, memory, and file-size limits. Docker adds a bounded temporary filesystem, PID and resource limits, and rotating logs. [Linux Landlock documentation](https://docs.kernel.org/userspace-api/landlock.html)

Use the documented loopback binding. Public service operation requires a separate deployment with authentication and ingress limits. The [implementation plan](../docs/potados-web-ide.md) describes the RedstoneFUN integration.
