export const hex = (n) => n.toString(16).toUpperCase().padStart(4, '0');
export const haltNames = ['NONE', 'SHUT', 'PASS', 'WAIT', 'ERROR', 'BREAK', 'ASSERT', '7'];
const mnemonics = [
  ['NOP','ADD','SUB','AND','OR','XOR','NOT','MUL'], ['','','SL','SGE','SNE','SE','SAE','SB'],
  null, null, 'ADDI', null, 'LD', 'ST', 'LDSP', 'STSP',
  ['','','JL','JGE','JNE','JE','JAE','JB'], ['','JMP','JAL'], ['','PUSH','POP'],
  ['','JMPR','JALR'], ['','FADD','FSUB','FMUL','FDIV','ITOF','FTOI','FTOU'], 'HALT',
];

function mnemonic(word) {
  const op = word >>> 12;
  if (op === 2 || op === 3) return (word & 128 ? 'L' : 'R') + (op === 3 ? 'ASH' : 'SH');
  if (op === 5) return word & 8 ? 'LUI' : 'LLI';
  const names = mnemonics[op];
  return typeof names === 'string' ? names : names[(word >> 6) & 7] || '?';
}

function reversed(word, bits) {
  let value = 0;
  for (let bit = 0; bit < bits; bit++) value |= ((word >> (bits - bit - 1)) & 1) << bit;
  return value;
}

function signed(value, width) {
  const sign = 1 << (width - 1);
  return (value ^ sign) - sign;
}

function operands(rom, pc) {
  const word = rom[pc];
  const op = word >> 12;
  const fn = (word >> 6) & 7;
  const d = 'R' + ((word >> 9) & 7);
  const a = 'R' + (word & 7);
  const b = 'R' + ((word >> 3) & 7);
  const imm = reversed((word >> 4) & 255, 8);
  const disp = signed(imm & 63, 6);
  switch (op) {
    case 0: return !fn ? '' : fn === 6 ? [d, b] : [d, a, b];
    case 1: return [d, a, b];
    case 2: case 3: return [a, b, imm & 15];
    case 4: case 8: case 9: return [a, signed(imm, 8)];
    case 5: return [a, word & 8 ? imm : signed(imm, 8)];
    case 6: case 7: return [a, '[' + b + (disp < 0 ? ' - ' : ' + ') + Math.abs(disp) + ']'];
    case 10: case 11: {
      const target = '0x' + hex(reversed(rom[(pc + 1) & 65535], 16));
      return op === 10 ? [a, b, target] : fn === 2 ? [d, target] : [target];
    }
    case 12: return [fn === 2 ? d : a];
    case 13: return fn === 2 ? [d, a] : [a];
    case 14: return fn >= 5 ? [d, a] : [d, a, b];
    case 15: return [haltNames[word & 7]];
  }
}

function chatLine(message, title, outcome = false) {
  const line = document.createElement('div');
  line.className = 'emu-chat-line';
  line.title = title;
  const prefix = document.createElement('span');
  prefix.className = 'emu-prefix';
  const dos = document.createElement('b');
  dos.textContent = 'DOS';
  prefix.append('[Pota', dos, '] » ');
  const command = document.createElement('span');
  if (outcome) command.className = 'emu-outcome';
  command.textContent = message;
  line.append(prefix, command);
  return line;
}

export function traceRows(rom, pc, branch) {
  const word = rom[pc];
  const title = 'PC 0x' + hex(pc) + ' · 0x' + hex(word);
  // Rust's Tick discriminant describes this clock edge. A continuation word
  // is an address and must never be disassembled as a fresh opcode.
  if (branch === 3) return [chatLine('TAKE', title, true)];
  if (branch === 4) return [chatLine('SKIP', title, true)];
  const args = operands(rom, pc);
  const command = mnemonic(word) + (args.length ? ' ' + args.join(', ') : '');
  const rows = [chatLine(command, title)];
  if (branch === 1) rows.push(chatLine('WILL TAKE', title, true));
  if (branch === 2) rows.push(chatLine('WILL SKIP', title, true));
  return rows;
}
