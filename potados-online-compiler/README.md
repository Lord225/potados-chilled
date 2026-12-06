# potaDOS clang

A browser IDE for POTADOS. Build a `.c` file to get assembly and ROM hex,
or assemble an `.asm` file straight to ROM hex. Either can export a Minecraft
schematic.

## Run it

From the repo root.

```sh
REQUIRE_AUTH=false docker compose up --build -d
```

Open [the editor](http://127.0.0.1:4175/). Compose requires sign-in by default.
See [RedstoneFUN deployment](deploy-nginx.md) for the public IDE.

## Without Docker

Whyyyyy... Do not run it without docker...
