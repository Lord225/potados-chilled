// Run from the repository root after building the emulator and the example.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const wasm = new URL('../emulator/target/wasm32-unknown-unknown/release/potados_web_emulator.wasm', import.meta.url);
const { instance } = await WebAssembly.instantiate(readFileSync(wasm));
const cpu = instance.exports;
const rom = readFileSync(process.argv[2], 'utf8').trim().split(/\s+/).map(word => parseInt(word, 16));
cpu.reset();
new Uint16Array(cpu.memory.buffer, cpu.rom(), rom.length).set(rom);
const screen = new BigUint64Array(cpu.memory.buffer, cpu.screen(), 32);

function hold(bits) {
  cpu.mouse(bits);
  for (let i = 0; i < 500000; i++) cpu.step();
  assert.equal(cpu.halted(), -1);
}

function tap(bits, count = 1) {
  for (let i = 0; i < count; i++) {
    hold(bits);
    hold(0);
  }
}

const forward = 1, fire = 2, left = 4, right = 8;
hold(0);
const start = screen.slice();
assert.equal(start[0], 0x7777007777777777n); // Four sentries and full shield.
tap(fire);
assert.equal(screen[0] >> 48n, 0x7770n);
tap(right, 8);
tap(fire);
tap(forward, 8);
tap(left, 8);
tap(fire);
tap(forward, 8);
tap(right, 8);
tap(forward, 2);
tap(left, 8);
tap(forward, 6);
tap(right, 8);
tap(fire);
assert.equal(screen[16], 0xc0c00000n); // Check mark.
tap(fire);
assert.deepEqual(screen, start);

for (let i = 0; i < 10; i++) {
  tap(right);
  tap(left);
}
assert.equal(screen[16], 0x3c0000000n); // X.
tap(fire);
assert.deepEqual(screen, start);
