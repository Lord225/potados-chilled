// Each octal digit is one three-pixel scanline, most significant bit on the left.
const rows = [
  '00000 22202 55000 57575 36736 51245 25253 22000 12221 42224 05250 02720 00024 00700 00002 11244',
  '75557 26227 71247 71217 55711 74617 74657 71222 75757 75717 02020 02024 12421 07070 42124 71202',
  '25743 25755 65656 34443 65556 74647 74644 34553 55755 72227 11152 55655 44447 57755 57775 25552',
  '65644 25573 65655 34216 72222 55557 55552 55775 55255 55222 71247 32223 44211 62226 25000 00007',
  '42000 03175 44656 00343 11353 02563 12322 03513 44655 20222 10152 44565 62223 00775 00655 00252',
  '06564 03531 00644 00326 02723 00553 00552 00577 00525 00513 00727 32623 22222 62326 03560',
].join(' ').split(' ');

function paint(canvas, width, height, pixel) {
  const ctx = canvas.getContext('2d');
  ctx.fillStyle = '#141a16';
  ctx.fillRect(0, 0, width, height);
  ctx.fillStyle = '#c9db8c';
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      if (pixel(x, y)) ctx.fillRect(x, y, 1, 1);
    }
  }
}

export function paintDisplays(screen, strip, cpu) {
  const pixels = new Uint8Array(cpu.memory.buffer, cpu.screen(), 256);
  paint(screen, 64, 32, (x, y) => pixels[8 * y + (x >> 3)] & (1 << (x & 7)));
  const chars = new Uint8Array(cpu.memory.buffer, cpu.ascii(), 32);
  paint(strip, 128, 5, (x, y) => {
    const glyph = rows[chars[x >> 2] - 32];
    return glyph && (x % 4 < 3) && (Number(glyph[y]) & (4 >> (x % 4)));
  });
  strip.setAttribute('aria-label', 'ASCII display: ' + String.fromCharCode(...chars).replace(/[^ -~]/g, ' '));
}
