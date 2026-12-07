# potaDOS clang

A browser IDE for POTADOS. Build a `.c` file to get assembly and ROM hex,
or assemble an `.asm` file straight to ROM hex. Either can export a Minecraft
schematic.

## Run it

From the repo root.

```sh
docker compose up --build -d
```

Open [the editor](http://127.0.0.1:4175/). On a local-only deployment, set
`REQUIRE_AUTH=false` to skip RedstoneFUN sign-in.

Docker builds use Bubblewrap to give each job a private mount, user, PID, and
network namespace. The sandbox mounts the job directory and read-only
toolchain files. The Docker host must support unprivileged user namespaces.
Compose loads a derivative of the Moby seccomp profile with the syscall
permissions Bubblewrap needs for namespace setup. [Upstream profile](https://github.com/moby/profiles/blob/a0fa70805f742f7da15b367770d802ea2a86c68b/seccomp/default.json) · [Profile license](docker-seccomp.LICENSE)

## Build logs

`docker compose logs -f potados-web-ide` shows the build ID, RedstoneFUN
nickname when available, source entry, action, and outcome. For local guest
builds, `nickname` is null and `signed_in` is false. If the nickname lookup
is unavailable for a signed-in build, `nickname` is null and `signed_in` is true.

## Without Docker

Whyyyyy... Do not run it without docker...
