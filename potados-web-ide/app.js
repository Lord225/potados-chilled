import * as monaco from 'monaco-editor/editor/editor.main.js';
import EditorWorker from 'monaco-editor/editor/editor.worker.js?worker';
import { loadWorkspace, openWorkspace, saveWorkspace } from './storage.js';
import { defaultTemplate, templates } from './templates.js';
import { registerCFeatures } from './c-language.js';
import './style.css';
import './pane-resizing.js';
import { createEmulator } from './emulator.js';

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
const defaultOptimization = 'O3';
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
  pane.onDidFocusEditorText(() => {
    editor = pane;
    if (workspace) renderBuildAction(activeProject());
  });
}
const models = new Map();
const viewStates = new Map();
const building = new Map();
let toolchain = {};
let db;
let workspace;
let draggedFile;
const emulatorPath = ':device/Emulator';
const emulatorSessions = new WeakMap();
let visibleEmulator;

function showEmulator(project) {
  const pane = project.active === emulatorPath ? primaryEditor : project.side === emulatorPath ? sideEditor : null;
  let session = emulatorSessions.get(project);
  if (visibleEmulator && (!pane || visibleEmulator !== session)) {
    visibleEmulator.hide();
    visibleEmulator = null;
  }
  for (const editorPane of [primaryEditor, sideEditor]) {
    editorPane.getContainerDomNode().hidden = editorPane === pane;
  }
  if (!pane) return;
  if (!session) {
    session = createEmulator(project);
    emulatorSessions.set(project, session);
  }
  visibleEmulator = session;
  session.root.onfocusin = () => { editor = pane; renderBuildAction(project); };
  session.show(pane.getContainerDomNode().parentElement, project.result);
}

function openEmulator() {
  const project = activeProject();
  const entry = buildEntry(project);
  if (entry && (!currentResult(project) || project.result?.entry !== entry ||
      !Object.keys(project.result?.artifacts ?? {}).some((path) => path.endsWith('.hex')))) {
    buildProject();
  }
  const pane = project.open.includes(emulatorPath) ? primaryEditor :
    project.sideOpen.includes(emulatorPath) ? sideEditor : editor;
  selectFile(emulatorPath, true, pane);
}

function newProject(name, template) {
  const { entry, source, mode = 'schematic', runtime = false, optimization = defaultOptimization } = templates[template];
  return {
    id: crypto.randomUUID(), name, files: { [entry]: source },
    entry, optimization, mode, runtime, fastMath: false, revision: 0,
    open: [entry], active: entry, sideOpen: [], side: null, result: null,
  };
}

function starterProject() {
  const project = newProject(templates[defaultTemplate].label, defaultTemplate);
  project.sideOpen = [emulatorPath];
  project.side = emulatorPath;
  return project;
}

function status(message) {
  el('status').textContent = message;
  el('status').hidden = !message;
}

function persist() {
  return saveWorkspace(db, workspace).catch((error) => status('Autosave failed · ' + error.message));
}

function activeProject() {
  return workspace.projects.find(({ id }) => id === workspace.active);
}

function currentPath(project, pane = editor) {
  return pane === sideEditor ? project.side : project.active;
}

function isSource(path) {
  return path?.endsWith('.c') || path?.endsWith('.asm');
}

function buildEntry(project, pane = editor) {
  const path = currentPath(project, pane);
  if (isSource(path) && Object.hasOwn(project.files, path)) return path;
  if (isSource(project.entry) && Object.hasOwn(project.files, project.entry)) return project.entry;
  return Object.keys(project.files).find(isSource);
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
  if (path === emulatorPath || !entry || (!entry.editable && path.endsWith('.schem'))) return null;
  const key = modelKey(project, path);
  if (models.has(key)) return models.get(key);
  const language = path.endsWith('.asm') ? 'potados-asm' : path.endsWith('.md') ? 'markdown'
    : /\.(c|h)$/.test(path) ? 'cpp' : 'plaintext';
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
  showEmulator(project);
  mountFile(project, primaryEditor, project.active);
  mountFile(project, sideEditor, project.side);
  render();
  return persist();
}

function selectFile(path, focus = true, pane = editor) {
  const project = activeProject();
  const group = pane === sideEditor ? sideGroup : primaryGroup;
  project[group.active] = path;
  if (path && !project[group.open].includes(path)) project[group.open].push(path);
  if (focus && path) editor = pane;
  showProject(project);
  if (focus && path) {
    if (path === emulatorPath) visibleEmulator.root.focus();
    else pane.focus();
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
  delete editorGroups.dataset.fileDrag;
  delete editorGroups.dataset.dropSide;
}

function makeFileDraggable(element, project, path, group = null) {
  element.draggable = true;
  element.ondragstart = (event) => {
    draggedFile = { project, path, group };
    editorGroups.dataset.fileDrag = '';
    event.dataTransfer.effectAllowed = group ? 'move' : 'copy';
    event.dataTransfer.setData('application/x-potados-file', path);
  };
  element.ondragend = clearFileDrag;
}

function fileDropGroup(event) {
  if (!draggedFile || draggedFile.project !== activeProject() || !event.dataTransfer.types.includes('application/x-potados-file')) return null;
  const divider = el('editor-divider');
  const split = divider.getClientRects().length > 0;
  const bounds = (split ? divider : editorGroups).getBoundingClientRect();
  return event.clientX >= bounds.left + bounds.width / 2 ? sideGroup : primaryGroup;
}

function previewFileDrop(event) {
  const group = fileDropGroup(event);
  if (!group) return;
  event.preventDefault();
  event.stopPropagation();
  event.dataTransfer.dropEffect = draggedFile.group ? 'move' : 'copy';
  editorGroups.dataset.dropSide = group === sideGroup ? 'right' : 'left';
}
editorGroups.addEventListener('dragenter', previewFileDrop, true);
editorGroups.addEventListener('dragover', previewFileDrop, true);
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
  if (!path) return null;
  if (path === emulatorPath) return { editable: false };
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
  const schematic = path.endsWith('.schem');
  const bytes = schematic ? Uint8Array.from(atob(data), (character) => character.charCodeAt(0)) : data;
  const link = document.createElement('a');
  link.href = URL.createObjectURL(new Blob([bytes], { type: schematic ? 'application/octet-stream' : 'text/plain' }));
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

function renderTree(project, draft = el('file-form')) {
  const tree = el('tree');
  if (draft?.dataset.project !== project.id) draft = null;
  const focusedDraft = draft?.contains(document.activeElement);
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
    if (draft && !key && !draft.dataset.from) children.append(draft);
    for (const path of node.files) {
      if (draft?.dataset.from === path) {
        children.append(draft);
        continue;
      }
      if (Object.hasOwn(artifacts, path) && path.endsWith('.schem')) {
        const control = row(children, path, () => download(path, artifacts[path]), '↓').querySelector('button');
        control.disabled = !currentResult(project);
        control.title = 'Download schematic';
        control.setAttribute('aria-label', 'Download schematic ' + path.split('/').at(-1));
        continue;
      }
      const icon = path.endsWith('.c') ? 'C' : path.endsWith('.h') ? 'H' : path.endsWith('.asm') ? '≡' : '▤';
      const item = row(children, path, () => selectFile(path), icon, [project.active, project.side].includes(path));
      makeFileDraggable(item.querySelector('.filename'), project, path);
      if (Object.hasOwn(artifacts, path) && path.endsWith('.hex')) {
        const save = button('↓', () => download(path, artifacts[path]));
        save.disabled = !currentResult(project);
        save.title = 'Download ROM hex';
        save.setAttribute('aria-label', 'Download ROM hex');
        item.append(save);
      }
      if (!Object.hasOwn(project.files, path)) continue;
      const controls = document.createElement('div');
      controls.className = 'file-controls';
      const rename = button('✎', () => openFileInput(path));
      rename.setAttribute('aria-label', 'Rename ' + path);
      controls.append(rename);
      const remove = button('×', () => deleteFile(project, path));
      remove.setAttribute('aria-label', 'Delete ' + path);
      controls.append(remove);
      item.append(controls);
    }
    group.append(toggle, children);
    parent.append(group);
  }

  folder(tree, project.name, '', root);
  if (focusedDraft) el('file-name').focus({ preventScroll: true });
}

function renderBuildAction(project) {
  const entry = building.get(project.id) ?? buildEntry(project);
  const action = entry?.endsWith('.asm') ? 'Assemble' : 'Build';
  el('build-label').textContent = action;
  el('build').disabled = building.has(project.id) || !entry;
  el('build').title = entry ? action + ' ' + entry : 'Open a C or assembly file to build.';
}

function renderOutput(project) {
  const result = project.result;
  const stale = result && !currentResult(project);
  const output = el('diagnostics');
  output.replaceChildren();
  const pending = building.get(project.id);
  renderBuildAction(project);
  el('rom').textContent = result?.rom
    ? result.rom.words + ' / ' + result.rom.capacity.toLocaleString('en-US') + ' ROM words'
    : '';
  if (stale) el('rom').textContent += ' · Out of date';
  if (pending) {
    output.textContent = (pending.endsWith('.asm') ? 'Assembling ' : 'Building ') + pending + '…';
  } else if (!result) {
    output.textContent = 'Build a .c file or assemble an .asm file to generate output.';
  } else {
    const heading = result.entry?.endsWith('.asm')
      ? { ok: 'Assembly complete.', partial: 'ROM hex generated. Schematic export failed.', error: 'Assembly failed.' }
      : { ok: 'Build complete.', partial: 'Assembly generated. Schematic export failed.', error: 'Build failed.' };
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
    if (result.loginRequired) {
      const login = document.createElement('a');
      login.href = 'https://redstonefun.pl/login?next=/potados/';
      login.textContent = 'Sign in to RedstoneFUN';
      output.append(login, '\n');
    }
    if (result.buildId) {
      const buildId = document.createElement('div');
      buildId.className = 'build-id';
      buildId.textContent = 'Build ID ' + result.buildId;
      output.append(buildId);
    }
  }
}

function openFileInput(from) {
  const project = activeProject();
  function reveal(path) {
    const parts = path.split('/');
    for (let index = 0; index < parts.length; index++) {
      project.folders[parts.slice(0, index).join('/')] = true;
    }
  }

  const form = document.createElement('form');
  form.id = 'file-form';
  form.className = 'file-row';
  form.dataset.project = project.id;
  if (from) form.dataset.from = from;

  const icon = document.createElement('span');
  icon.className = 'file-icon';
  icon.setAttribute('aria-hidden', 'true');
  icon.textContent = '▤';
  const field = document.createElement('input');
  field.id = 'file-name';
  field.setAttribute('aria-label', from ? 'Rename ' + from : 'New file path');
  field.required = true;
  field.maxLength = 160;
  field.spellcheck = false;
  field.value = from ?? '';
  field.oninput = () => field.setCustomValidity('');
  field.onkeydown = (event) => {
    if (event.key !== 'Escape') return;
    event.preventDefault();
    form.remove();
    renderTree(project);
    el('new-file').focus();
  };
  form.onsubmit = (event) => {
    event.preventDefault();
    const path = field.value.trim();
    const parts = path.split('/');
    const valid = path.length <= 160 &&
      !['build', 'toolchain'].includes(parts[0].toLowerCase()) && parts.every((part) => /^[\w][\w.-]*$/.test(part));
    const collision = Object.keys(project.files).some((file) => file !== from &&
      (file === path || file.startsWith(path + '/') || path.startsWith(file + '/')));
    if (!valid || collision) {
      field.setCustomValidity('Choose a unique project-relative path.');
      field.reportValidity();
      return;
    }

    form.remove();
    if (path === from) {
      renderTree(project);
      editor.focus();
      return;
    }
    project.files[path] = from ? project.files[from] : '';
    if (from) {
      delete project.files[from];
      disposeModel(project, from);
      project.open = project.open.map((item) => item === from ? path : item);
      project.sideOpen = project.sideOpen.map((item) => item === from ? path : item);
      if (project.entry === from) project.entry = isSource(path) ? path : null;
      if (project.active === from) project.active = path;
      if (project.side === from) project.side = path;
    }
    reveal(path);
    invalidate(project);
    selectFile(path);
  };
  form.append(icon, field);
  reveal(from ?? '');
  renderTree(project, form);
  field.focus();
  if (from) {
    const start = from.lastIndexOf('/') + 1;
    const dot = from.lastIndexOf('.');
    field.setSelectionRange(start, dot > start ? dot : from.length);
  }
}

function deleteFile(project, path) {
  if (!confirm('Delete ' + path + '?')) return;
  delete project.files[path];
  if (project.entry === path) project.entry = null;
  disposeModel(project, path);
  closeTab(project, primaryGroup, path);
  closeTab(project, sideGroup, path);
  invalidate(project);
  showProject(project);
}

function setupToolbarMenus() {
  const menus = document.querySelectorAll('.toolbar-menu');
  for (const menu of menus) {
    const summary = menu.querySelector('summary');
    menu.addEventListener('click', (event) => {
      if (!event.target.closest('button')) return;
      menu.open = false;
      summary.focus();
    }, true);
    menu.addEventListener('keydown', (event) => {
      if (event.key !== 'Escape' || !menu.open) return;
      event.preventDefault();
      menu.open = false;
      summary.focus();
    });
  }
  document.addEventListener('click', (event) => {
    for (const menu of menus) {
      if (menu.open && !menu.contains(event.target)) menu.open = false;
    }
  }, true);

  const fileMenu = el('file-menu');
  fileMenu.querySelector('summary').onclick = () => {
    if (fileMenu.open || !workspace) return;
    const project = activeProject();
    const path = currentPath(project);
    const editable = Object.hasOwn(project.files, path);
    el('menu-rename-file').disabled = !editable;
    el('menu-delete-file').disabled = !editable;
  };
  el('menu-new-file').onclick = () => openFileInput(null);
  el('menu-rename-file').onclick = () => openFileInput(currentPath(activeProject()));
  el('menu-delete-file').onclick = () => deleteFile(activeProject(), currentPath(activeProject()));
}

function render() {
  const project = activeProject();
  el('optimization').value = project.optimization ?? defaultOptimization;
  el('mode').value = project.mode;
  el('runtime').checked = project.runtime ?? false;
  el('fast-math').checked = project.fastMath ?? false;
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

function manageProjects(initialProject = activeProject()) {
  const dialog = el('manage-projects-dialog');
  const picker = el('managed-project');
  const name = el('managed-project-name');
  const form = el('manage-projects-form');
  const selectedProject = () => workspace.projects.find(({ id }) => id === picker.value);

  picker.onchange = () => {
    name.value = selectedProject().name;
    name.setCustomValidity('');
  };
  name.oninput = () => name.setCustomValidity('');
  el('cancel-manage-projects').onclick = () => dialog.close();
  form.onsubmit = async (event) => {
    event.preventDefault();
    const newName = name.value.trim();
    if (!newName) {
      name.setCustomValidity('Enter a project name.');
      name.reportValidity();
      return;
    }
    form.inert = true;
    selectedProject().name = newName;
    render();
    await persist();
    form.inert = false;
    dialog.close();
  };
  el('delete-project').onclick = async () => {
    const project = selectedProject();
    const isLastProject = workspace.projects.length === 1;
    const replacement = isLastProject ? `\nA fresh ${templates[defaultTemplate].label} project will open.` : '';
    if (!confirm(`Delete “${project.name}” and its local files?${replacement}`)) return;

    form.inert = true;
    const index = workspace.projects.indexOf(project);
    workspace.projects.splice(index, 1);
    const prefix = project.id + '/';
    for (const key of models.keys()) {
      if (key.startsWith(prefix)) disposeModel(project, key.slice(prefix.length));
    }

    if (workspace.active === project.id) {
      if (isLastProject) workspace.projects.push(starterProject());
      const next = workspace.projects[index] ?? workspace.projects.at(-1);
      workspace.active = next.id;
      editor = primaryEditor;
      await showProject(next);
    } else {
      render();
      await persist();
    }
    form.inert = false;
    dialog.close();
  };
  picker.replaceChildren(...workspace.projects.map(({ id, name }) => new Option(name, id)));
  picker.value = initialProject.id;
  picker.onchange();
  dialog.showModal();
}

function openProjectPicker(projectToFocus) {
  const dialog = el('open-project-dialog');
  const list = el('project-list');
  let manageToFocus;
  list.replaceChildren(...workspace.projects.map((project) => {
    const row = document.createElement('li');
    const choice = button(project.name, () => {
      dialog.close();
      if (workspace.active === project.id) return;
      workspace.active = project.id;
      editor = primaryEditor;
      showProject(project);
    });
    if (workspace.active === project.id) choice.setAttribute('aria-current', 'true');
    const manage = button('Manage', () => {
      dialog.close();
      el('manage-projects-dialog').addEventListener('close', () => openProjectPicker(project), { once: true });
      manageProjects(project);
    });
    manage.setAttribute('aria-label', `Manage ${project.name}`);
    if (project === projectToFocus) manageToFocus = manage;
    row.append(choice, manage);
    return row;
  }));
  dialog.showModal();
  (manageToFocus ?? list.querySelector('[aria-current="true"]'))?.focus();
}

async function buildProject(pane = editor) {
  if (!workspace) return;
  const project = activeProject();
  if (building.has(project.id)) return;
  const entry = buildEntry(project, pane);
  if (!entry) return;
  const { revision, optimization, mode, runtime, fastMath } = project;
  const files = entry.endsWith('.asm') ? { [entry]: project.files[entry] } : project.files;
  project.entry = entry;
  building.set(project.id, entry);
  el('output').open = true;
  renderOutput(project);
  let result;
  try {
    const response = await fetch('./api/build', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ files, revision, entry, optimization, mode, runtime, fast_math: fastMath }),
      signal: AbortSignal.timeout(35_000),
    });
    if (!response.ok) {
      const error = await response.json().catch(() => ({}));
      result = {
        revision,
        status: 'error',
        diagnostics: [error.error ?? `The build server returned HTTP ${response.status}.`],
        artifacts: {},
        buildId: error.buildId,
        loginRequired: response.status === 401,
      };
    } else {
      result = await response.json();
    }
  } catch (error) {
    const message = error.name === 'TimeoutError'
      ? 'The build server took too long to respond.'
      : 'The build server is unavailable. Try again shortly.';
    result = { revision, status: 'error', diagnostics: [message], artifacts: {} };
  } finally {
    building.delete(project.id);
  }
  if (!workspace.projects.includes(project)) return;
  for (const path of Object.keys(project.result?.artifacts ?? {})) disposeModel(project, path);
  project.result = { ...result, entry };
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
      const entryRelative = project.entry?.endsWith('.c') ? resolveFrom(project.entry) : null;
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
    label: 'Potados: Build or Assemble',
    keybindings: [monaco.KeyMod.CtrlCmd | monaco.KeyCode.Enter],
    run: () => buildProject(pane),
  });
  pane.addAction({
    id: 'potados.assemble',
    label: 'Potados: Assemble This File',
    precondition: 'editorLangId == potados-asm && !editorReadonly',
    run: () => buildProject(pane),
  });
  pane.addAction({
    id: 'potados.settings',
    label: 'Potados: Focus Build Settings',
    run: () => el('optimization').focus(),
  });
}

async function initialize() {
  db = await openWorkspace();
  workspace = await loadWorkspace(db);
  if (!workspace?.projects.length) {
    const project = starterProject();
    workspace = { active: project.id, projects: [project] };
  }
  if (!workspace.hybridSortRenamed) {
    for (const project of workspace.projects) {
      if (project.name === 'Hybrid Sort') project.name = templates.hybrid.label;
    }
    workspace.hybridSortRenamed = true;
  }
  try {
    const response = await fetch('./api/toolchain', { signal: AbortSignal.timeout(3_000) });
    if (!response.ok) throw new Error('Toolchain files unavailable');
    toolchain = await response.json();
  } catch {
    status('Toolchain files unavailable.');
  }

  el('open-emulator').onclick = openEmulator;
  el('open-project').onclick = () => openProjectPicker();
  el('manage-projects').onclick = () => manageProjects();
  const projectName = el('project-name');
  const template = el('template');
  const groups = new Map();
  for (const [id, { group, label }] of Object.entries(templates)) {
    if (!groups.has(group)) {
      const section = document.createElement('optgroup');
      section.label = group;
      groups.set(group, section);
    }
    groups.get(group).append(new Option(label, id));
  }
  template.replaceChildren(...groups.values());
  let customName = false;
  projectName.oninput = () => { customName = Boolean(projectName.value.trim()); };
  function suggestName() {
    if (!customName) projectName.value = templates[template.value].label;
  }
  template.onchange = suggestName;
  el('new-project').onclick = () => {
    el('project-form').reset();
    template.value = defaultTemplate;
    customName = false;
    suggestName();
    el('project-dialog').returnValue = '';
    el('project-dialog').showModal();
  };
  el('project-dialog').onclose = () => {
    if (el('project-dialog').returnValue !== 'create') return;
    const project = newProject(projectName.value.trim() || templates[template.value].label, template.value);
    workspace.projects.push(project);
    workspace.active = project.id;
    editor = primaryEditor;
    showProject(project);
  };
  el('new-file').onclick = () => openFileInput(null);
  const updateBuildSettings = () => {
    const project = activeProject();
    project.optimization = el('optimization').value;
    project.mode = el('mode').value;
    project.runtime = el('runtime').checked;
    project.fastMath = el('fast-math').checked;
    invalidate(project);
  };
  for (const id of ['optimization', 'mode', 'runtime', 'fast-math']) el(id).onchange = updateBuildSettings;
  el('build').onclick = () => buildProject();
  setupToolbarMenus();
  workspace.projects.forEach(restoreGroupTabs);
  showProject(activeProject());
}

initialize().catch((error) => status('Could not open browser storage · ' + error.message));
