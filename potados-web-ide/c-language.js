import LanguageWorker from './c-language.worker.js?worker';

export function registerCFeatures(monaco, getFiles, getModel) {
  const worker = new LanguageWorker();
  const pending = new Map();
  let nextId = 0;
  let unavailable = false;
  worker.onmessage = ({ data }) => {
    pending.get(data.id)?.(data.matches);
    pending.delete(data.id);
  };
  worker.onerror = () => {
    unavailable = true;
    for (const resolve of pending.values()) resolve([]);
    pending.clear();
  };

  function lookup(model, word, exact, token) {
    if (unavailable || token.isCancellationRequested) return Promise.resolve([]);
    const id = ++nextId;
    return new Promise((resolve) => {
      const canceled = token.onCancellationRequested(() => {
        pending.delete(id);
        resolve([]);
      });
      pending.set(id, (matches) => {
        canceled.dispose();
        resolve(matches);
      });
      worker.postMessage({ id, files: getFiles(model), word, exact });
    });
  }

  monaco.languages.registerCompletionItemProvider('cpp', {
    async provideCompletionItems(model, position, _, token) {
      const word = model.getWordUntilPosition(position);
      const symbols = await lookup(model, word.word, false, token);
      const range = new monaco.Range(position.lineNumber, word.startColumn, position.lineNumber, word.endColumn);
      const seen = new Set();
      const suggestions = [];
      for (const item of symbols) {
        if (seen.has(item.name)) continue;
        seen.add(item.name);
        suggestions.push({
          label: item.name, insertText: item.name, detail: item.signature, range,
          kind: monaco.languages.CompletionItemKind.Reference,
        });
      }
      return { suggestions };
    },
  });
  monaco.languages.registerHoverProvider('cpp', {
    async provideHover(model, position, token) {
      const word = model.getWordAtPosition(position);
      if (!word) return null;
      const [symbol] = await lookup(model, word.word, true, token);
      if (!symbol) return null;
      const signature = symbol.signature.replaceAll('`', '');
      return { contents: [{ value: '```c\n' + signature + '\n```' }, { value: '`' + symbol.path + '`' }] };
    },
  });
  monaco.languages.registerDefinitionProvider('cpp', {
    async provideDefinition(model, position, token) {
      const word = model.getWordAtPosition(position);
      if (!word) return [];
      const matches = await lookup(model, word.word, true, token);
      return matches.flatMap((symbol) => {
        const target = getModel(symbol.path);
        if (!target) return [];
        return [{
          uri: target.uri,
          range: new monaco.Range(symbol.line, symbol.column, symbol.line, symbol.column + symbol.name.length),
        }];
      });
    },
  });
}
