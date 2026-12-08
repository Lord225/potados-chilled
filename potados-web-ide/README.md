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

## Emulator

A fresh workspace opens **Collatz Sequence (C)** with its source and emulator side by side. Click **Build** to plot the sequence starting at 57048 and print the final step count in decimal. Under **Project → New project**, choosing an example fills in its name. You can edit the name before creating the project.

Open a C or assembly file, then choose **Emulator → Open Emulator**. The IDE
builds the selected program if needed and loads its ROM hex in a workspace
tab. Choose **Skip** for ROM schematic export when building large programs.
The emulator accepts sparse images across the full 65,536-word program space.
To select a ROM yourself, enter a project path such as `build/main.hex`
in **ROM path** and press **Load ROM**, or choose **Browse…** for a local
`.hex` file. Hex files contain hexadecimal words and may use `@address`
markers and `//` comments. Loading starts at PC zero. Build artifacts
refresh on rebuild. A manually loaded project or local file stays selected
until you load another image.

The clock defaults to **3.3 Hz** and runs when a ROM loads. **Stop** pauses at
the current tick. **Start** continues at the selected speed. In **ST (STALL)**,
use **STEP** to advance one CPU clock tick. Select
**1 Hz**, **2 Hz**, **3.3 Hz**, **100 Hz**, **1 kHz**, **2 kHz**, or **Unlimited**
to run automatically. **RESUME** releases HALT BREAK (also spelled BRAKE) and keeps the selected
clock setting. **RESET** clears the CPU, RAM, input and displays and returns to
ROM address zero. Switching away from the emulator pauses its execution.

Click the screen and type to put an ASCII code on port 0x04. Port 0x05 reports
held directions from the four buttons or arrow keys. The pixel screen supports
coordinate and mask writes, buffered DRAW and CLEAR, and explicit FLUSH.
The 32-character display at 0x20–0x3F updates on writes. Inspect RAM by typing
a hexadecimal word address from 0800 through 0FFF. The debug history shows
decoded commands and branch outcomes.

Conditional branches, JMP and JAL latch TAKE or SKIP on the first tick.
The second tick consumes the target word, updates the PC and clears the latch.
JMPR and JALR select a register target directly. The emulator uses
IEEE binary16 arithmetic for the FPU. Physical redstone propagation delays
and hardware-specific floating-point quirks are outside this model.
Unimplemented data ports and CONST read as zero and ignore writes.

Docker Compose compiles the Rust core and bundles its Wasm module with the
frontend. To build the frontend locally, install Rust, add the target with
`rustup target add wasm32-unknown-unknown`, then run `npm ci` and
`npm run build` in this directory.

The command trace uses Idrees Hassan’s [Minecraft Font](https://github.com/IdreesInc/Minecraft-Font)
under the [SIL Open Font License](public/assets/Minecraft-Font-LICENSE.txt).
Hover over a trace line to see the instruction address and encoded word.
