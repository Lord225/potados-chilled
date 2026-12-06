import * as monaco from 'monaco-editor/editor/editor.main.js';
import EditorWorker from 'monaco-editor/editor/editor.worker.js?worker';
import { loadWorkspace, openWorkspace, saveWorkspace } from './storage.js';
import { templates } from './templates.js';
import { registerCFeatures } from './c-language.js';
import './style.css';

self.MonacoEnvironment = { getWorker: () => new EditorWorker() };

monaco.languages.register({ id: 'potados-asm' });
monaco.languages.setMonarchTokensProvider('potados-asm', {
  tokenizer: {
    root: [
      [/;.*$/, 'comment'],
      [/^[\w.$]+:/, 'type'],
      [/\b(?:R[0-7]|SP|ZERO)\b/i, 'variable'],
      [/\b(?:0x[\da-f]+|\d+)\b/i, 'number'],
      [/^\s*\.?[A-Za-z][\w.]*/, 'keyword'],
    ],
  },
});
monaco.editor.defineTheme('gruvbox-dark-hard', {
  base: 'vs-dark',
  inherit: true,
  rules: [
    { token: 'comment', foreground: '928374', fontStyle: 'italic' },
    { token: 'keyword', foreground: 'fb4934' },
    ...['bool', 'char', 'double', 'float', 'int', 'long', 'short', 'signed', 'unsigned', 'void', 'wchar_t']
      .map((type) => ({ token: `keyword.${type}`, foreground: 'fabd2f' })),
    ...['const', 'extern', 'inline', 'register', 'restrict', 'static', 'volatile']
      .map((qualifier) => ({ token: `keyword.${qualifier}`, foreground: 'fe8019' })),
    ...['enum', 'struct', 'typedef', 'union']
      .map((keyword) => ({ token: `keyword.${keyword}`, foreground: '8ec07c' })),
    { token: 'keyword.true', foreground: 'd3869b' },
    { token: 'keyword.false', foreground: 'd3869b' },
    { token: 'keyword.directive', foreground: '8ec07c' },
    { token: 'type', foreground: 'fabd2f' },
    { token: 'number', foreground: 'd3869b' },
    { token: 'string', foreground: 'b8bb26' },
    { token: 'string.escape', foreground: 'fe8019' },
    { token: 'variable', foreground: '83a598' },
    { token: 'operator', foreground: 'fe8019' },
    { token: 'delimiter', foreground: 'a89984' },
  ],
  colors: {
    'editor.background': '#1d2021',
    'editor.foreground': '#ebdbb2',
    'editor.lineHighlightBackground': '#282828',
    'editorLineNumber.foreground': '#928374',
    'editorLineNumber.activeForeground': '#ebdbb2',
    'editorCursor.foreground': '#fabd2f',
    'editor.selectionBackground': '#504945',
    'editor.inactiveSelectionBackground': '#3c3836',
    'editorBracketHighlight.foreground1': '#fabd2f',
    'editorBracketHighlight.foreground2': '#8ec07c',
    'editorBracketHighlight.foreground3': '#83a598',
    'editorBracketHighlight.foreground4': '#d3869b',
    'editorBracketHighlight.foreground5': '#b8bb26',
    'editorBracketHighlight.foreground6': '#fe8019',
    'editorBracketHighlight.unexpectedBracket.foreground': '#fb4934',
    'editorBracketMatch.background': '#3c3836',
    'editorBracketMatch.border': '#665c54',
    'editorIndentGuide.background1': '#3c3836',
    'editorIndentGuide.activeBackground1': '#665c54',
    'editorWidget.background': '#282828',
    'editorWidget.border': '#504945',
    'editorSuggestWidget.selectedBackground': '#3c3836',
    'quickInput.background': '#282828',
    'quickInput.foreground': '#ebdbb2',
    'quickInputList.focusBackground': '#3c3836',
    'quickInputList.focusForeground': '#fbf1c7',
    'input.background': '#32302f',
    'input.foreground': '#ebdbb2',
    'input.border': '#504945',
    'focusBorder': '#fabd2f',
    'textLink.foreground': '#83a598',
  },
});

const el = (id) => document.getElementById(id);
const editorOptions = {
  automaticLayout: true,
  fontFamily: 'ui-monospace, Consolas, monospace',
  fontSize: 14,
  lineHeight: 22,
  minimap: { enabled: false },
  padding: { top: 10 },
  readOnly: true,
  theme: 'gruvbox-dark-hard',
};
const primaryEditor = monaco.editor.create(el('editor'), editorOptions);
const sideEditor = monaco.editor.create(el('side-editor'), editorOptions);
const primaryGroup = { pane: primaryEditor, tabs: 'tabs', open: 'open', active: 'active' };
const sideGroup = { pane: sideEditor, tabs: 'side-tabs', open: 'sideOpen', active: 'side' };
const editorGroups = el('editor-groups');
let editor = primaryEditor;
for (const pane of [primaryEditor, sideEditor]) {
  pane.onDidFocusEditorText(() => { editor = pane; });
}
const models = new Map();
const viewStates = new Map();
const building = new Set();
let toolchain = {};
let db;
let workspace;
let renameFrom;
let draggedFile;

function newProject(name, template) {
  return {
    id: crypto.randomUUID(), name, files: { 'main.c': templates[template] },
    entry: 'main.c', optimization: 'Oz', mode: 'schematic', runtime: false, revision: 0,
    open: ['main.c'], active: 'main.c', sideOpen: [], side: null, result: null,
  };
}

function status(message) {
  el('status').textContent = message;
  el('status').hidden = !message;
}

function persist() {
  saveWorkspace(db, workspace).catch((error) => status('Autosave failed · ' + error.message));
}

function activeProject() {
  return workspace.projects.find(({ id }) => id === workspace.active);
}

function button(label, action, className = '') {
  const item = document.createElement('button');
  item.textContent = label;
  item.className = className;
  item.onclick = action;
  return item;
}

function currentResult(project) {
  return project.result?.revision === project.revision;
}

function getModel(project, path) {
  const entry = contentFor(project, path);
  if (!entry || path.endsWith('.schem')) return null;
  const key = modelKey(project, path);
  if (models.has(key)) return models.get(key);
  const language = path.endsWith('.asm') ? 'potados-asm' : path.endsWith('.md') ? 'markdown' : 'cpp';
  const model = monaco.editor.createModel(entry.text, language, monaco.Uri.file('/' + key));
  models.set(key, model);
  if (entry.editable) {
    model.onDidChangeContent(() => {
      project.files[path] = model.getValue();
      invalidate(project);
    });
  }
  return model;
}

function mountFile(project, pane, path) {
  const model = getModel(project, path);
  const previous = pane.getModel();
  if (previous === model) return;
  const states = viewStates.get(pane) ?? new Map();
  viewStates.set(pane, states);
  if (previous) states.set(previous, pane.saveViewState());
  pane.setModel(model);
  pane.updateOptions({ readOnly: !contentFor(project, path)?.editable });
  const view = states.get(model);
  if (view) pane.restoreViewState(view);
}

function showProject(project) {
  el('side-group').hidden = !project.side;
  if (!project.side && editor === sideEditor) editor = primaryEditor;
  mountFile(project, primaryEditor, project.active);
  mountFile(project, sideEditor, project.side);
  render();
  persist();
}

function selectFile(path, focus = true, pane = editor) {
  const project = activeProject();
  const group = pane === sideEditor ? sideGroup : primaryGroup;
  project[group.active] = path;
  if (path && !project[group.open].includes(path)) project[group.open].push(path);
  showProject(project);
  if (focus && path) {
    editor = pane;
    pane.focus();
  }
}

function closeTab(project, group, path) {
  const files = project[group.open];
  const index = files.indexOf(path);
  if (index < 0) return;
  files.splice(index, 1);
  if (project[group.active] === path) project[group.active] = files[index] ?? files.at(-1) ?? null;
}

function clearFileDrag() {
  draggedFile = null;
  delete editorGroups.dataset.dropSide;
}

function makeFileDraggable(element, project, path, group = null) {
  element.draggable = true;
  element.ondragstart = (event) => {
    draggedFile = { project, path, group };
    event.dataTransfer.effectAllowed = group ? 'move' : 'copy';
    event.dataTransfer.setData('application/x-potados-file', path);
  };
  element.ondragend = clearFileDrag;
}

function fileDropGroup(event) {
  if (!draggedFile || draggedFile.project !== activeProject() || !event.dataTransfer.types.includes('application/x-potados-file')) return null;
  const bounds = editorGroups.getBoundingClientRect();
  return event.clientX >= bounds.left + bounds.width / 2 ? sideGroup : primaryGroup;
}

editorGroups.addEventListener('dragover', (event) => {
  const group = fileDropGroup(event);
  if (!group) return;
  event.preventDefault();
  event.stopPropagation();
  event.dataTransfer.dropEffect = draggedFile.group ? 'move' : 'copy';
  editorGroups.dataset.dropSide = group === sideGroup ? 'right' : 'left';
}, true);
editorGroups.addEventListener('dragleave', (event) => {
  if (!editorGroups.contains(event.relatedTarget)) delete editorGroups.dataset.dropSide;
});
editorGroups.addEventListener('drop', (event) => {
  const group = fileDropGroup(event);
  if (!group) return;
  event.preventDefault();
  event.stopPropagation();
  const { project, path, group: origin } = draggedFile;
  clearFileDrag();
  if (!contentFor(project, path)) return;
  if (origin && origin !== group) closeTab(project, origin, path);
  selectFile(path, true, group.pane);
}, true);

function contentFor(project, path) {
  if (Object.hasOwn(project.files, path)) return { text: project.files[path], editable: true };
  const assets = project.result?.artifacts ?? {};
  if (Object.hasOwn(assets, path)) return { text: assets[path], editable: false };
  if (path?.startsWith('Toolchain/') && Object.hasOwn(toolchain, path.slice(10))) {
    return { text: toolchain[path.slice(10)], editable: false };
  }
  return null;
}

function restoreGroupTabs(project) {
  project.sideOpen ??= project.side ? [project.side] : [];
  for (const group of [primaryGroup, sideGroup]) {
    const files = project[group.open].filter((path) => contentFor(project, path));
    let active = project[group.active];
    if (active && !contentFor(project, active)) {
      active = files.at(-1) ?? (group === primaryGroup ? project.entry : null);
    }
    if (active && !files.includes(active)) files.push(active);
    project[group.open] = files;
    project[group.active] = active;
  }
}

function modelKey(project, path) {
  return path.startsWith('Toolchain/') ? path : project.id + '/' + path;
}

function disposeModel(project, path) {
  const key = modelKey(project, path);
  const model = models.get(key);
  if (!model) return;
  for (const pane of [primaryEditor, sideEditor]) {
    if (pane.getModel() === model) pane.setModel(null);
    viewStates.get(pane)?.delete(model);
  }
  models.delete(key);
  model.dispose();
}

function invalidate(project) {
  project.revision++;
  persist();
  if (project === activeProject()) {
    renderTree(project);
    renderOutput(project);
  }
}

function download(path, data) {
  const bytes = Uint8Array.from(atob(data), (character) => character.charCodeAt(0));
  const link = document.createElement('a');
  link.href = URL.createObjectURL(new Blob([bytes], { type: 'application/octet-stream' }));
  link.download = path.split('/').at(-1);
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 1000);
}

function row(container, path, action, icon, active = false) {
  const item = document.createElement('div');
  item.className = 'file-row' + (active ? ' active' : '');
  const open = button(path.split('/').at(-1), action, 'filename');
  open.title = path;
  const marker = document.createElement('span');
  marker.className = 'file-icon';
  marker.setAttribute('aria-hidden', 'true');
  marker.textContent = icon;
  open.prepend(marker);
  item.append(open);
  container.append(item);
  return item;
}

function renderTree(project) {
  const tree = el('tree');
  tree.replaceChildren();
  const files = Object.keys(project.files);
  const artifacts = project.result?.artifacts ?? {};
  const root = { folders: new Map(), files: [] };
  root.folders.set('build', { folders: new Map(), files: [] });
  root.folders.set('toolchain', { folders: new Map(), files: [] });
  const paths = [...files, ...Object.keys(artifacts), ...Object.keys(toolchain).map((name) => 'Toolchain/' + name)];
  for (const path of paths.sort()) {
    let node = root;
    for (const folder of path.replace(/^Toolchain\//, 'toolchain/').split('/').slice(0, -1)) {
      if (!node.folders.has(folder)) node.folders.set(folder, { folders: new Map(), files: [] });
      node = node.folders.get(folder);
    }
    node.files.push(path);
  }
  project.folders ??= { toolchain: false };

  function folder(parent, name, key, node) {
    const group = document.createElement('div');
    group.className = 'tree-folder';
    const children = document.createElement('div');
    children.className = 'tree-children';
    const arrow = document.createElement('span');
    arrow.className = 'folder-chevron';
    arrow.setAttribute('aria-hidden', 'true');
    const toggle = button(name, () => {
      project.folders[key] = children.hidden;
      update();
      persist();
    });
    toggle.prepend(arrow);
    function update() {
      const expanded = project.folders[key] !== false;
      children.hidden = !expanded;
      toggle.setAttribute('aria-expanded', String(expanded));
    }
    update();
    for (const [label, branch] of [...node.folders].sort(([a], [b]) => a.localeCompare(b))) {
      folder(children, label, key ? key + '/' + label : label, branch);
    }
    for (const path of node.files) {
      if (path.endsWith('.schem')) {
        const control = row(children, path, () => download(path, artifacts[path]), '↓').querySelector('button');
        control.disabled = !currentResult(project);
        control.title = 'Download schematic';
        control.setAttribute('aria-label', 'Download schematic ' + path.split('/').at(-1));
        continue;
      }
      const icon = path.endsWith('.c') ? 'C' : path.endsWith('.h') ? 'H' : path.endsWith('.asm') ? '≡' : '▤';
      const item = row(children, path, () => selectFile(path), icon, [project.active, project.side].includes(path));
      makeFileDraggable(item.querySelector('.filename'), project, path);
      if (!Object.hasOwn(project.files, path)) continue;
      const controls = document.createElement('div');
      controls.className = 'file-controls';
      const rename = button('✎', () => openFileDialog(path));
      rename.setAttribute('aria-label', 'Rename ' + path);
      controls.append(rename);
      if (path !== project.entry) {
        const remove = button('×', () => {
          if (!confirm('Delete ' + path + '?')) return;
          delete project.files[path];
          disposeModel(project, path);
          closeTab(project, primaryGroup, path);
          closeTab(project, sideGroup, path);
          invalidate(project);
          showProject(project);
        });
        remove.setAttribute('aria-label', 'Delete ' + path);
        controls.append(remove);
      }
      item.append(controls);
    }
    group.append(toggle, children);
    parent.append(group);
  }

  folder(tree, project.name, '', root);
}

function renderOutput(project) {
  const result = project.result;
  const stale = result && !currentResult(project);
  const output = el('diagnostics');
  output.replaceChildren();
  const pending = building.has(project.id);
  el('build').disabled = pending;
  el('rom').textContent = result?.rom
    ? result.rom.words + ' / ' + result.rom.capacity.toLocaleString('en-US') + ' ROM words'
    : '';
  if (stale) el('rom').textContent += ' · Out of date';
  if (pending) {
    output.textContent = 'Building…';
  } else if (!result) {
    output.textContent = 'Build the project to generate output.';
  } else {
    const heading = { ok: 'Build complete.', partial: 'Assembly generated. Schematic export failed.', error: 'Build failed.' };
    const summary = document.createElement('strong');
    summary.textContent = (stale ? 'Previous build · ' : '') + heading[result.status];
    output.append(summary, '\n');
    for (const diagnostic of result.diagnostics) {
      for (const line of diagnostic.split('\n')) {
        const match = line.match(/^(.+?):(\d+)(?::(\d+))?:/);
        if (!stale && match && contentFor(project, match[1])) {
          output.append(button(line, () => {
            selectFile(match[1]);
            const position = { lineNumber: Number(match[2]), column: Number(match[3] ?? 1) };
            editor.revealPositionInCenter(position);
            editor.setPosition(position);
          }));
        } else {
          output.append(line + '\n');
        }
      }
    }
    if (result.buildId) {
      const buildId = document.createElement('div');
      buildId.className = 'build-id';
      buildId.textContent = 'Build ID ' + result.buildId;
      output.append(buildId);
    }
  }
}

function openFileDialog(from) {
  renameFrom = from;
  el('file-title').textContent = from ? 'Rename file' : 'New header';
  el('file-name').value = from ?? '';
  el('file-name').setCustomValidity('');
  el('file-dialog').showModal();
}

function render() {
  const project = activeProject();
  el('projects').replaceChildren(...workspace.projects.map(({ id, name }) => new Option(name, id)));
  el('projects').value = project.id;
  renderTree(project);

  for (const group of [primaryGroup, sideGroup]) {
    const tabs = el(group.tabs);
    tabs.replaceChildren();
    for (const path of project[group.open]) {
      const tab = document.createElement('div');
      tab.className = 'tab' + (project[group.active] === path ? ' active' : '');
      const name = button(path.split('/').at(-1), () => selectFile(path, true, group.pane));
      name.title = path;
      makeFileDraggable(name, project, path, group);
      const close = button('×', () => {
        closeTab(project, group, path);
        selectFile(project[group.active], true, group.pane);
        if (group === sideGroup && !project.side) primaryEditor.focus();
      }, 'close');
      close.setAttribute('aria-label', 'Close ' + path);
      tab.append(name, close);
      tabs.append(tab);
    }
  }
  renderOutput(project);
}

function settings() {
  if (!workspace || el('settings-dialog').open) return;
  const project = activeProject();
  el('optimization').value = project.optimization;
  el('mode').value = project.mode;
  el('runtime').checked = project.runtime ?? false;
  el('settings-dialog').returnValue = '';
  el('settings-dialog').showModal();
}

async function buildProject() {
  if (!workspace) return;
  const project = activeProject();
  if (building.has(project.id)) return;
  const { files, revision, entry, optimization, mode, runtime } = project;
  building.add(project.id);
  el('output').open = true;
  renderOutput(project);
  let result;
  try {
    const response = await fetch('./api/build', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ files, revision, entry, optimization, mode, runtime }),
    });
    result = await response.json();
    if (!response.ok) {
      result = { revision, status: 'error', diagnostics: [result.error], artifacts: {}, buildId: result.buildId };
    }
  } catch (error) {
    result = { revision, status: 'error', diagnostics: [error.message], artifacts: {} };
  } finally {
    building.delete(project.id);
  }
  for (const path of Object.keys(project.result?.artifacts ?? {})) disposeModel(project, path);
  project.result = result;
  restoreGroupTabs(project);
  if (project === activeProject()) showProject(project);
  else persist();
}

monaco.languages.registerLinkProvider('cpp', {
  provideLinks(model) {
    if (!workspace) return { links: [] };
    const project = activeProject();
    const relative = model.uri.path.slice(1).replace(project.id + '/', '');
    const links = [];
    for (const match of model.getValue().matchAll(/^\s*#\s*include\s*(["<])([^">]+)[">]/gm)) {
      const position = model.getPositionAt(match.index + match[0].lastIndexOf(match[2]));
      const resolveFrom = (path) => {
        const base = monaco.Uri.parse('file:///project/' + path);
        const url = new URL(match[2], base.toString());
        return url.pathname.startsWith('/project/') ? url.pathname.slice(9) : null;
      };
      const entryRelative = resolveFrom(project.entry);
      const builtin = 'Toolchain/' + match[2];
      const candidates = match[1] === '"'
        ? [resolveFrom(relative ?? project.entry), builtin, entryRelative]
        : [builtin, entryRelative];
      const path = candidates.find((candidate) => contentFor(project, candidate));
      if (path) {
        links.push({
          range: new monaco.Range(position.lineNumber, position.column, position.lineNumber, position.column + match[2].length),
          url: 'command:potados.openInclude?' + encodeURIComponent(JSON.stringify([path])),
        });
      }
    }
    return { links };
  },
});
registerCFeatures(monaco, (model) => {
  if (!workspace) return {};
  const project = activeProject();
  const path = model.uri.path.slice(1).replace(project.id + '/', '');
  const files = { [path]: model.getValue(), ...project.files };
  for (const [header, text] of Object.entries(toolchain)) {
    if (header.endsWith('.h')) files['Toolchain/' + header] = text;
  }
  return files;
}, (path) => workspace ? getModel(activeProject(), path) : null);

monaco.editor.registerEditorOpener({
  openCodeEditor(pane, uri, location) {
    if (!workspace) return false;
    const project = activeProject();
    const path = uri.path.slice(1).replace(project.id + '/', '');
    if (!contentFor(project, path)) return false;
    selectFile(path, true, pane === sideEditor ? sideEditor : primaryEditor);
    if (location) {
      const position = {
        lineNumber: location.startLineNumber ?? location.lineNumber,
        column: location.startColumn ?? location.column,
      };
      editor.setPosition(position);
      editor.revealPositionInCenter(position);
    }
    return true;
  },
});

monaco.editor.registerCommand('potados.openInclude', (_, path) => selectFile(path));
primaryEditor.addAction({
  id: 'potados.splitRight',
  label: 'Split Editor Right',
  contextMenuGroupId: 'navigation',
  keybindings: [monaco.KeyMod.CtrlCmd | monaco.KeyCode.Backslash],
  run: () => {
    const path = workspace && activeProject().active;
    if (path) selectFile(path, true, sideEditor);
  },
});
for (const pane of [primaryEditor, sideEditor]) {
  pane.addAction({
    id: 'potados.build',
    label: 'Potados: Build Project',
    keybindings: [monaco.KeyMod.CtrlCmd | monaco.KeyCode.Enter],
    run: buildProject,
  });
  pane.addAction({ id: 'potados.settings', label: 'Potados: Build Settings', run: settings });
}

async function initialize() {
  db = await openWorkspace();
  workspace = await loadWorkspace(db);
  if (!workspace) {
    const project = newProject('Bubble Sort', 'bubble');
    workspace = { active: project.id, projects: [project] };
  }
  try {
    const response = await fetch('./api/toolchain');
    if (!response.ok) throw new Error('Toolchain files unavailable');
    toolchain = await response.json();
  } catch (error) {
    status(error.message);
  }

  el('projects').onchange = (event) => {
    workspace.active = event.target.value;
    editor = primaryEditor;
    showProject(activeProject());
  };
  el('new-project').onclick = () => {
    el('project-form').reset();
    el('project-dialog').returnValue = '';
    el('project-dialog').showModal();
  };
  el('project-dialog').onclose = () => {
    if (el('project-dialog').returnValue !== 'create') return;
    const project = newProject(el('project-name').value.trim(), el('template').value);
    workspace.projects.push(project);
    workspace.active = project.id;
    editor = primaryEditor;
    showProject(project);
  };
  el('new-file').onclick = () => openFileDialog(null);
  el('file-name').oninput = (event) => event.target.setCustomValidity('');
  el('file-form').onsubmit = (event) => {
    if (event.submitter.value !== 'save') return;
    const field = el('file-name');
    const path = field.value.trim();
    const project = activeProject();
    const extension = renameFrom === project.entry ? 'c' : 'h';
    const valid = path.length <= 160 && path.endsWith('.' + extension) &&
      !['build', 'toolchain'].includes(path.split('/')[0].toLowerCase()) && path.split('/').every((part) => /^[\w][\w.-]*$/.test(part));
    const collision = Object.keys(project.files).some((file) => file !== renameFrom &&
      (file === path || file.startsWith(path + '/') || path.startsWith(file + '/')));
    if (!valid || collision) {
      event.preventDefault();
      field.setCustomValidity('Choose a unique project-relative .' + extension + ' path.');
      field.reportValidity();
      return;
    }
    if (path === renameFrom) return;
    project.files[path] = renameFrom ? project.files[renameFrom] : '';
    if (renameFrom) {
      delete project.files[renameFrom];
      disposeModel(project, renameFrom);
      project.open = project.open.map((item) => item === renameFrom ? path : item);
      project.sideOpen = project.sideOpen.map((item) => item === renameFrom ? path : item);
      if (project.entry === renameFrom) project.entry = path;
      if (project.active === renameFrom) project.active = path;
      if (project.side === renameFrom) project.side = path;
    }
    invalidate(project);
    selectFile(path);
  };
  el('settings').onclick = settings;
  el('settings-dialog').onclose = () => {
    if (el('settings-dialog').returnValue !== 'save') return;
    const project = activeProject();
    if (project.optimization === el('optimization').value && project.mode === el('mode').value &&
        Boolean(project.runtime) === el('runtime').checked) return;
    project.optimization = el('optimization').value;
    project.mode = el('mode').value;
    project.runtime = el('runtime').checked;
    invalidate(project);
  };
  el('build').onclick = buildProject;
  workspace.projects.forEach(restoreGroupTabs);
  showProject(activeProject());
}

initialize().catch((error) => status('Could not open browser storage · ' + error.message));
