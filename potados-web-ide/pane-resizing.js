function bindDivider({ divider, container, pane, property, limits }) {
  const horizontal = divider.getAttribute('aria-orientation') === 'horizontal';
  const coordinate = horizontal ? 'clientY' : 'clientX';
  const size = horizontal ? 'offsetHeight' : 'offsetWidth';
  const direction = horizontal ? -1 : 1;
  let preferredSize;
  let drag;

  function update() {
    if (!divider.getClientRects().length) return;
    const available = container[size] - divider[size];
    const [min, max] = limits(Math.max(0, available));
    if (preferredSize !== undefined) {
      const value = Math.round(Math.max(min, Math.min(preferredSize, max))) + 'px';
      if (container.style.getPropertyValue(property) !== value) {
        container.style.setProperty(property, value);
      }
    }
    divider.setAttribute('aria-valuemin', Math.round(min));
    divider.setAttribute('aria-valuemax', Math.round(max));
    divider.setAttribute('aria-valuenow', pane[size]);
    divider.setAttribute('aria-valuetext', pane[size] + ' pixels');
  }

  divider.addEventListener('pointerdown', (event) => {
    if (event.button !== 0 || drag) return;
    event.preventDefault();
    divider.focus({ preventScroll: true });
    divider.setPointerCapture(event.pointerId);
    divider.dataset.resizing = '';
    drag = { id: event.pointerId, start: event[coordinate], size: pane[size] };
  });
  divider.addEventListener('pointermove', (event) => {
    if (drag?.id !== event.pointerId) return;
    preferredSize = drag.size + (event[coordinate] - drag.start) * direction;
    update();
  });
  divider.addEventListener('lostpointercapture', (event) => {
    if (drag?.id !== event.pointerId) return;
    drag = undefined;
    delete divider.dataset.resizing;
  });
  divider.addEventListener('keydown', (event) => {
    const previousKey = horizontal ? 'ArrowUp' : 'ArrowLeft';
    const nextKey = horizontal ? 'ArrowDown' : 'ArrowRight';
    const step = event.shiftKey ? 40 : 10;
    switch (event.key) {
      case previousKey: preferredSize = pane[size] - step * direction; break;
      case nextKey: preferredSize = pane[size] + step * direction; break;
      case 'Home': preferredSize = 0; break;
      case 'End': preferredSize = container[size]; break;
      default: return;
    }
    event.preventDefault();
    update();
  });

  const observer = new ResizeObserver(update);
  observer.observe(container);
  observer.observe(divider);
  observer.observe(pane);
  update();
}

const byId = (id) => document.getElementById(id);

bindDivider({
  divider: byId('explorer-divider'),
  container: document.querySelector('main'),
  pane: byId('explorer'),
  property: '--explorer-width',
  limits: (width) => [Math.min(96, width / 3), Math.max(width / 2, width - 180)],
});

bindDivider({
  divider: byId('editor-divider'),
  container: byId('editor-groups'),
  pane: byId('primary-group'),
  property: '--primary-editor-width',
  limits: (width) => {
    const min = Math.min(100, width / 3);
    return [min, width - min];
  },
});

const outputHeading = byId('output').querySelector('summary');
bindDivider({
  divider: byId('output-divider'),
  container: byId('workspace'),
  pane: byId('diagnostics'),
  property: '--diagnostics-height',
  limits: (height) => {
    const max = Math.max(12, Math.min(height * 0.75, height - outputHeading.offsetHeight - 80));
    return [Math.min(48, max), max];
  },
});
