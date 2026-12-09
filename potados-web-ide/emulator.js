import wasmUrl from './emulator/target/wasm32-unknown-unknown/release/potados_web_emulator.wasm?url';
import { paintDisplays } from './emulator-display.js';
import { traceRows, hex, haltNames } from './emulator-trace.js';
import './emulator.css';

const directions = ['Up', 'Down', 'Left', 'Right'];
const asciiKeys = { Enter: 13, Backspace: 8, Tab: 9, Escape: 27, Delete: 127 };
function decodeHex(text) {
  const words = new Uint16Array(65536);
  let address = 0;
  let populated = false;
  const lines = text.split(/\r?\n/);
  for (const [index, raw] of lines.entries()) {
    const line = raw.split('//', 1)[0].trim();
    if (!line) continue;
    for (const token of line.split(/\s+/)) {
      if (/^@[0-9a-f]{1,4}$/i.test(token)) {
        address = parseInt(token.slice(1), 16);
      } else if (/^[0-9a-f]{1,4}$/i.test(token) && address < words.length) {
        words[address++] = parseInt(token, 16);
        populated = true;
      } else {
        throw new Error('Invalid ROM hex or address on line ' + (index + 1));
      }
    }
  }
  if (!populated) throw new Error('The hex file contains no ROM words.');
  return words;
}

let compiled;
async function instantiate() {
  compiled ??= WebAssembly.compileStreaming(fetch(wasmUrl)).catch((error) => {
    compiled = null;
    throw error;
  });
  return (await WebAssembly.instantiate(await compiled)).exports;
}

export function createEmulator(project) {
  const root = document.createElement('section');
  root.className = 'emulator';
  root.tabIndex = -1;
  root.setAttribute('aria-label', 'Emulator');
  root.innerHTML = `
    <form class="emu-rom">
      <label>ROM path <input name="path" placeholder="build/main.hex" autocomplete="off" spellcheck="false"></label>
      <datalist></datalist>
      <button type="submit">Load ROM</button>
      <button type="button" data-action="browse">Browse…</button>
      <input type="file" accept=".hex" hidden>
      <span class="emu-rom-message" role="status"></span>
    </form>
    <div class="emu-controls">
      <label>Clock <select aria-label="CPU clock"></select></label>
      <button data-action="clock-toggle">Stop</button>
      <button data-action="resume">RESUME</button><button data-action="reset">RESET</button><button data-action="step">STEP</button>
      <output></output>
    </div>
    <div class="emu-layout">
      <div class="emu-hardware">
        <div class="emu-bezel" tabindex="0" aria-label="CPU keyboard input">
          <canvas width="64" height="32" aria-label="64 by 32 pixel screen"></canvas>
          <canvas width="128" height="5" aria-label="ASCII display"></canvas>
        </div>
        <div class="emu-pad" aria-label="Mouse directions"></div>
      </div>
      <section class="emu-debug">
        <h3>Registers</h3><pre data-view="registers"></pre>
        <h3>Instruction history</h3><div class="emu-chat" data-view="history"></div>
        <h3>RAM inspector</h3><label>Word address <input aria-label="RAM word address" value="0800" maxlength="6" spellcheck="false"></label>
        <pre data-view="ram"></pre>
      </section>
    </div>`;
  const find = (selector) => root.querySelector(selector);
  const clock = find('select');
  for (const [label, hz] of [
    ['ST (STALL)', 0], ['1 Hz', 1], ['2 Hz', 2], ['3.3 Hz', 3.3], ['100 Hz', 100],
    ['1 kHz', 1000], ['2 kHz', 2000], ['5 kHz', 5000], ['10 kHz', 10000],
    ['100 kHz', 100000], ['Unlimited', Infinity],
  ]) {
    clock.add(new Option(label, hz));
  }
  clock.value = '3.3';
  const action = (name) => find(`[data-action="${name}"]`);
  const status = find('output');
  const address = find('.emu-debug input');
  const form = find('.emu-rom');
  const pathField = form.elements.path;
  const picker = find('input[type="file"]');
  const suggestions = find('datalist');
  suggestions.id = 'rom-paths-' + project.id;
  pathField.setAttribute('list', suggestions.id);
  const message = find('.emu-rom-message');
  let loadId = 0;
  let selectedSource = 'build';
  let localFile;
  let clockStopped = false;

  const [screen, strip] = root.querySelectorAll('canvas');
  let cpu, rom, image, result, error, count = 0, frame = 0, last = 0, credit = 0;
  const history = new Uint16Array(16);
  const branches = new Uint8Array(history.length);
  const presses = new Map();

  function refresh() {
    const ready = Boolean(image && cpu && !error);
    const halt = ready ? cpu.halted() : -1;
    const rate = Number(clock.value);
    const clockState = !rate ? 'Stalled' : clockStopped ? 'Stopped' : 'Running';
    const toggle = action('clock-toggle');
    toggle.textContent = ready && rate && halt < 0 && !clockStopped ? 'Stop' : 'Start';
    toggle.disabled = !ready || !rate || halt >= 0;
    status.textContent = error || (!cpu ? 'Loading emulator…' : !image ? 'Load a hex file or build a program.' :
      (halt >= 0 ? 'HALT ' + haltNames[halt] : clockState) + ' · ' + count.toLocaleString() + (count === 1 ? ' tick' : ' ticks'));
    form.querySelector('[type="submit"]').disabled = !cpu;
    action('browse').disabled = !cpu;
    action('resume').disabled = !ready || halt !== 5;
    action('reset').disabled = !ready;
    action('step').disabled = !ready || rate !== 0 || halt >= 0;
    if (!cpu) return;
    paintDisplays(screen, strip, cpu);
    const regs = new Uint16Array(cpu.memory.buffer, cpu.registers(), 8);
    const state = cpu.jump_state();
    find('[data-view="registers"]').textContent = 'PC   ' + hex(cpu.pc()) +
      '\nTAKE ' + (state & 1) + '    SKIP ' + ((state >> 1) & 1) + '\n' +
      Array.from(regs, (v, i) => (['ZERO','SP'][i] || 'R' + i).padEnd(4) + ' ' + hex(v)).join('\n');
    const trace = document.createDocumentFragment();
    for (let i = Math.max(0, count - history.length); i < count; ++i) {
      const pc = history[i % history.length];
      trace.append(...traceRows(rom, pc, branches[i % history.length]));
    }
    const chat = find('[data-view="history"]');
    chat.replaceChildren(trace);
    chat.scrollTop = chat.scrollHeight;
    const ram = new Uint16Array(cpu.memory.buffer, cpu.ram(), 2048);
    const start = /^(0x)?[0-9a-f]{1,4}$/i.test(address.value) ? parseInt(address.value, 16) : -1;
    const rows = [];
    if (start >= 0x800 && start <= 0xfff) {
      for (let addr = start; addr < Math.min(start + 32, 0x1000); addr += 4) {
        rows.push(hex(addr) + '  ' + Array.from(ram.subarray(addr - 0x800, addr - 0x800 + 4), hex).join(' '));
      }
    }
    find('[data-view="ram"]').textContent = rows.join('\n') || 'Enter 0800–0FFF';
  }

  function tick() {
    history[count % history.length] = cpu.pc();
    branches[count % history.length] = cpu.step();
    count++;
  }

  function schedule() {
    cancelAnimationFrame(frame);
    frame = 0;
    last = performance.now();
    credit = 0;
    if (root.isConnected && cpu && image && !error && !clockStopped && cpu.halted() < 0 && Number(clock.value)) {
      frame = requestAnimationFrame(run);
    }
  }

  function run(now) {
    if (!root.isConnected) return;
    const hz = Number(clock.value);
    credit += Math.min(100, now - last) * hz / 1000;
    last = now;
    const before = count;
    const deadline = performance.now() + 6;
    // Yield every frame even for an infinite program at unlimited speed.
    while ((hz === Infinity || credit >= 1) && cpu.halted() < 0) {
      tick();
      credit--;
      if (count % 128 === 0 && performance.now() >= deadline) break;
    }
    if (count !== before) refresh();
    if (cpu.halted() < 0) frame = requestAnimationFrame(run);
  }

  function clearInput() {
    presses.clear();
    cpu?.mouse(0);
    cpu?.keyboard(0);
  }

  function reset() {
    clearInput();
    cpu.reset();
    count = 0;
    refresh();
    schedule();
  }

  function updateSuggestions() {
    const paths = [...Object.keys(project.files), ...Object.keys(result?.artifacts ?? {})]
      .filter((name) => /\.hex$/i.test(name));
    if (localFile) paths.push('local:' + localFile.name);
    suggestions.replaceChildren(...paths.map((path) => new Option(path, path)));
  }

  function loadImage(path, text, source) {
    const words = decodeHex(text);
    rom.set(words);
    image = path;
    selectedSource = source;
    pathField.value = path;
    message.textContent = '';
    error = '';
    reset();
  }

  function install() {
    if (!cpu || selectedSource !== 'build') return;
    const artifacts = result?.artifacts ?? {};
    const path = Object.hasOwn(artifacts, image) ? image :
      Object.keys(artifacts).find((name) => /\.hex$/i.test(name));
    if (!path) { refresh(); return; }
    try {
      loadImage(path, artifacts[path], 'build');
    } catch (e) { message.textContent = e.message; refresh(); }
  }

  async function loadPath(path, file) {
    const id = ++loadId;
    try {
      if (!/\.hex$/i.test(path)) throw new Error('Choose a .hex file.');
      if (file) {
        const text = await file.text();
        if (id !== loadId) return;
        loadImage(path, text, 'local');
        localFile = file;
        updateSuggestions();
      } else if (Object.hasOwn(project.files, path)) {
        loadImage(path, project.files[path], 'project');
      } else if (Object.hasOwn(result?.artifacts ?? {}, path)) {
        loadImage(path, result.artifacts[path], 'build');
      } else {
        throw new Error('No such project file. Use Browse for a file on your computer.');
      }
      root.focus();
    } catch (e) {
      if (id === loadId) message.textContent = e.message + (image ? ' Current ROM: ' + image : '');
    }
  }

  form.onsubmit = (event) => {
    event.preventDefault();
    const path = pathField.value.trim().replace(/^\.\//, '');
    const file = localFile && path === 'local:' + localFile.name ? localFile : null;
    loadPath(path, file);
  };
  action('browse').onclick = () => picker.click();
  picker.onchange = () => {
    const file = picker.files[0];
    picker.value = '';
    if (file) loadPath('local:' + file.name, file);
  };

  function syncMouse() {
    let mask = 0;
    for (const bit of presses.values()) mask |= bit;
    cpu?.mouse(mask);
  }
  for (const [i, direction] of directions.entries()) {
    const key = document.createElement('button');
    key.textContent = direction;
    key.onpointerdown = (event) => {
      event.preventDefault();
      root.focus();
      key.setPointerCapture(event.pointerId);
      presses.set(event.pointerId, 1 << i);
      syncMouse();
    };
    key.onlostpointercapture = (event) => {
      presses.delete(event.pointerId);
      syncMouse();
    };
    find('.emu-pad').append(key);
  }

  root.onkeydown = (event) => {
    if (event.target.closest('input,select,button') || event.metaKey || event.ctrlKey || event.altKey) return;
    const direction = directions.indexOf(event.key.replace(/^Arrow/, ''));
    if (direction >= 0) {
      presses.set(event.key, 1 << direction);
      syncMouse();
    } else {
      const code = asciiKeys[event.key] ?? (event.key.length === 1 ? event.key.charCodeAt(0) : 0);
      if (!code || code > 127) return;
      cpu?.keyboard(code);
    }
    event.preventDefault();
  };
  root.onkeyup = (event) => {
    if (presses.delete(event.key)) syncMouse();
  };
  root.onfocusout = (event) => {
    if (!root.contains(event.relatedTarget)) clearInput();
  };
  action('clock-toggle').onclick = () => {
    clockStopped = !clockStopped;
    refresh();
    schedule();
    root.focus();
  };
  action('resume').onclick = () => { cpu.resume(); refresh(); schedule(); root.focus(); };
  action('step').onclick = () => { tick(); refresh(); root.focus(); };
  action('reset').onclick = () => { reset(); root.focus(); };
  clock.onchange = () => { refresh(); schedule(); root.focus(); };
  address.oninput = refresh;
  refresh();
  instantiate().then((machine) => {
    cpu = machine;
    const romAddress = cpu.rom(); // First access allocates the machine and may grow memory.
    rom = new Uint16Array(cpu.memory.buffer, romAddress, 65536);
    install();
  }).catch((e) => { error = 'Emulator unavailable · ' + e.message; refresh(); });
  return {
    root,
    show(host, build) {
      const previousBuild = result;
      const moved = root.parentNode !== host;
      if (moved) host.append(root);
      if (moved || result !== build) {
        result = build;
        updateSuggestions();
      }
      if (previousBuild !== build) {
        install();
      }
      if (moved) schedule();
    },
    hide() { cancelAnimationFrame(frame); clearInput(); root.remove(); },
  };
}
