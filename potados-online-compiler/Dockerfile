FROM node:22-bookworm-slim AS frontend
WORKDIR /app
COPY potados-online-compiler/package.json potados-online-compiler/package-lock.json ./
RUN npm ci
COPY potados-online-compiler/*.js potados-online-compiler/index.html potados-online-compiler/style.css ./
COPY potados-online-compiler/assets/ ./assets/
RUN npm run build

FROM ubuntu:24.04
COPY --from=ghcr.io/astral-sh/uv:0.12.7 /uv /usr/local/bin/uv
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates clang libseccomp2 libedit2 libxml2 libz3-4 \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /app
ENV UV_PYTHON_INSTALL_DIR=/opt/uv-python \
    LLVM_BUILD=/opt/potados-llvm \
    LD_LIBRARY_PATH=/opt/potados-llvm/lib \
    POTADOS_MODULE=/opt/potados-llvm/Potados.so \
    PYTHONDONTWRITEBYTECODE=1 \
    POTADOS_HISTORY=/var/lib/potados/history
COPY build/potados-online-toolchain/ /opt/potados-llvm/
COPY pyproject.toml uv.lock README.md potados_spec.md ./
COPY asm/ asm/
COPY potados-emulator/ potados-emulator/
RUN uv sync --frozen --no-dev \
    && /opt/potados-llvm/bin/opt --version
COPY llvm/build_toolchain.py llvm/
COPY llvm/compiler/ llvm/compiler/
COPY potados-online-compiler/*.py potados-online-compiler/
COPY --from=frontend /app/build/ potados-online-compiler/build/
RUN install -d -m 0700 -o 65534 -g 65534 /var/lib/potados/history
VOLUME ["/var/lib/potados/history"]
USER 65534:65534
EXPOSE 4175
CMD ["/app/.venv/bin/python", "-m", "potados-online-compiler.server", "--container"]
