FROM rust:1-bookworm AS emulator
WORKDIR /app/emulator
RUN rustup target add wasm32-unknown-unknown
COPY potados-web-ide/emulator/Cargo.* ./
COPY potados-web-ide/emulator/src/ src/
RUN cargo build --locked --target wasm32-unknown-unknown --release

FROM node:22-bookworm-slim AS frontend
WORKDIR /app/potados-web-ide
COPY potados-web-ide/package.json potados-web-ide/package-lock.json ./
RUN npm ci
COPY potados-web-ide/*.js potados-web-ide/index.html potados-web-ide/*.css ./
COPY potados-web-ide/assets/ ./assets/
COPY potados-web-ide/public/ ./public/
COPY asm/examples/bubble_sort.asm asm/examples/collatz.asm /app/asm/examples/
COPY llvm/examples/src/hardware/paint.c llvm/examples/src/hardware/hello_world.c llvm/examples/src/hardware/cube.c llvm/examples/src/hardware/shaded_cube.c llvm/examples/src/hardware/doom_nano.c /app/llvm/examples/src/hardware/
COPY llvm/examples/src/language/collatz.c llvm/examples/src/language/newton_sqrt.c /app/llvm/examples/src/language/
COPY llvm/examples/src/sorting/bubble_sort.c llvm/examples/src/sorting/hybrid_sort.c /app/llvm/examples/src/sorting/
COPY --from=emulator /app/emulator/target/wasm32-unknown-unknown/release/potados_web_emulator.wasm ./emulator/target/wasm32-unknown-unknown/release/potados_web_emulator.wasm
RUN npm run build:frontend

FROM ubuntu:24.04 AS toolchain
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl cmake g++ make \
    && curl -fsSLo /usr/share/keyrings/llvm.asc https://apt.llvm.org/llvm-snapshot.gpg.key \
    && printf '%s\n' 'deb [signed-by=/usr/share/keyrings/llvm.asc] https://apt.llvm.org/noble/ llvm-toolchain-noble-23 main' > /etc/apt/sources.list.d/llvm.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends clang-23 llvm-23-dev \
    && rm -rf /var/lib/apt/lists/*
COPY llvm/potados-backend/ /src/
RUN cmake -S /src -B /build -DCMAKE_BUILD_TYPE=Release -DLLVM_DIR=/usr/lib/llvm-23/lib/cmake/llvm \
    && cmake --build /build --parallel 2 \
    && mkdir -p /toolchain/bin /toolchain/lib \
    && install /build/Potados.so /toolchain/ \
    && for tool in clang opt llc llvm-link; do install "/usr/lib/llvm-23/bin/$tool" /toolchain/bin/; done \
    && for library in libLLVM.so.23.1 libclang-cpp.so.23.1; do \
         install -m 644 "/usr/lib/$(g++ -dumpmachine)/$library" /toolchain/lib/; \
       done

FROM ubuntu:24.04 AS python-deps
COPY --from=ghcr.io/astral-sh/uv:0.12.7 /uv /usr/local/bin/uv
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /app
ENV UV_PYTHON_INSTALL_DIR=/opt/uv-python
COPY pyproject.toml uv.lock README.md ./
COPY asm/pyproject.toml asm/README.md asm/
COPY asm/src/ asm/src/
RUN uv sync --frozen --no-dev --no-editable --no-install-package pytest \
    --no-install-package cocotb --no-install-package potados-emulator

FROM ubuntu:24.04
RUN apt-get update \
    && apt-get install -y --no-install-recommends bubblewrap ca-certificates libedit2 libffi8 libseccomp2 libstdc++6 libxml2 libz3-4 libzstd1 zlib1g \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /app
ENV LLVM_BUILD=/opt/potados-llvm \
    LD_LIBRARY_PATH=/opt/potados-llvm/lib \
    POTADOS_MODULE=/opt/potados-llvm/Potados.so \
    PYTHONDONTWRITEBYTECODE=1 \
    POTADOS_SANDBOX=bwrap \
    POTADOS_HISTORY=/var/lib/potados/history
COPY --from=toolchain /toolchain/ /opt/potados-llvm/
COPY --from=python-deps /opt/uv-python/ /opt/uv-python/
COPY --from=python-deps /app/.venv/ /app/.venv/
COPY potados_spec.md ./
COPY asm/src/rom.json asm/src/
COPY llvm/build_toolchain.py llvm/
COPY llvm/compiler/ llvm/compiler/
COPY potados-web-ide/*.py potados-web-ide/
COPY --from=frontend /app/potados-web-ide/build/ potados-web-ide/build/
RUN /opt/potados-llvm/bin/opt --version \
    && /opt/potados-llvm/bin/clang --version \
    && install -d -m 0700 -o 65534 -g 65534 /var/lib/potados/history
VOLUME ["/var/lib/potados/history"]
USER 65534:65534
EXPOSE 4175
CMD ["/app/.venv/bin/python", "-m", "potados-web-ide.server", "--container"]
