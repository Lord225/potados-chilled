// A small C declaration index for local editor features.
const indexed = new Map();
const declaration = /^\s*(?:(?:static|extern|inline|const|volatile|unsigned|signed|struct|enum|union)\s+)*[A-Za-z_]\w*(?:\s*\*\s*|\s+)([A-Za-z_]\w*)\s*(?=\(|=|;|\[)/;
const macro = /^\s*#\s*define\s+([A-Za-z_]\w*)/;
const typedef = /^\s*typedef\s+.+?\b([A-Za-z_]\w*)\s*;/;

function declarations(path, source) {
  const prior = indexed.get(path);
  if (prior?.source === source) return prior.symbols;
  const symbols = [];
  let inComment = false;
  for (const [index, raw] of source.split('\n').entries()) {
    // Preserve columns while excluding comments and string contents.
    const line = raw.replace(/\/\*|\*\/|\/\/.*|"(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*'|[^/"'*]+|./g, (part) => {
      if (part === '/*') inComment = true;
      if (inComment || part.startsWith('//') || part.startsWith('"') || part.startsWith("'")) {
        if (part === '*/') inComment = false;
        return ' '.repeat(part.length);
      }
      return part;
    });
    const match = line.match(macro) ?? line.match(typedef) ?? line.match(declaration);
    if (!match || /^(?:return|goto|case)\s+/.test(line.trimStart())) continue;
    const name = match[1];
    const column = match[0].lastIndexOf(name) + 1;
    symbols.push({ path, name, line: index + 1, column, signature: raw.trim().slice(0, 180) });
  }
  indexed.set(path, { source, symbols });
  return symbols;
}

self.onmessage = ({ data: { id, files, word, exact } }) => {
  for (const path of indexed.keys()) {
    if (!Object.hasOwn(files, path)) indexed.delete(path);
  }
  const matches = [];
  for (const [path, source] of Object.entries(files)) {
    for (const symbol of declarations(path, source)) {
      if (exact ? symbol.name === word : symbol.name.startsWith(word)) matches.push(symbol);
      if (matches.length >= 100) break;
    }
    if (matches.length >= 100) break;
  }
  self.postMessage({ id, matches });
};
