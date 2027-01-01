// Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
// SPDX-License-Identifier: MIT

// One registry for this session. The host sends complete scans, including
// error rows for malformed files. A missing id means the file was removed.
const updatePlugins = (() => {
  const dialog = $('pluginDialog');
  const heading = node('div', 'plugin-heading');
  const status = node('span', 'plugin-status');
  const close = node('button', 'close');
  close.append(glyph('close'));
  close.setAttribute('aria-label', 'Close plugins');
  close.onclick = () => dialog.close();
  const reload = node('button', 'plugin-reload', 'Reload');
  reload.prepend(glyph('rescan'));
  reload.onclick = () => send('reload');
  heading.append(node('h3', '', 'Plugins'), status, reload, close);

  const filter = node('input', 'plugin-filter');
  filter.placeholder = 'Find a command';
  filter.setAttribute('aria-label', 'Find a plugin command');
  filter.autocomplete = 'off';
  filter.spellcheck = false;
  const feedback = node('div', 'plugin-feedback');
  feedback.setAttribute('role', 'status');
  const list = node('ul', 'plugin-list');
  const folder = node('div', 'plugin-folder');
  dialog.append(heading, filter, feedback, list, folder);

  const actions = new Set(['wrap', 'lines', 'insert', 'uppercase', 'lowercase']);
  let commands = new Map(), generation = 0, scanError = '', previous = '';
  let target = null;

  function blocked() {
    if (!target || target !== current) return 'Open an editable page to run a command.';
    if (target.edit.readOnly) return 'This page is read only.';
    if (target.reading) return 'Switch to Markdown source with Ctrl+E to run a command.';
    if (target.folded) return 'Unroll the page to run a command.';
    return '';
  }

  function available(command) {
    if (!command?.enabled || !command.action || blocked()) return false;
    return !command.action.endsWith('case') || target.edit.selectionStart !== target.edit.selectionEnd;
  }

  function preview(command) {
    if (!command.action) return '';
    if (command.action === 'uppercase') return 'Selected text → SELECTED TEXT';
    if (command.action === 'lowercase') return 'Selected text → selected text';
    const example = command.action === 'lines' ? 'each line' : 'selection';
    return (command.before + example + command.after).replaceAll('\n', '↵');
  }

  function message(text) {
    feedback.textContent = text;
    feedback.hidden = !text;
  }

  function run(command) {
    if (!dialog.open || commands.get(command.id) !== command || !available(command)) return;
    const {edit, eol} = target;
    const start = edit.selectionStart, end = edit.selectionEnd;
    const original = edit.value, selected = original.slice(start, end);
    const {before, after, action} = command;
    const limit = 131072;
    const overflow = () => message('This command would exceed the 128 KiB file limit.');
    let replacement;
    if (action === 'lines' && selected) {
      // A selection ending at column one excludes that final, untouched line.
      const tail = selected.endsWith('\n') ? '\n' : '';
      const lines = selected.slice(0, selected.length - tail.length).split('\n');
      if (lines.length * (before.length + after.length) + original.length > limit) return overflow();
      replacement = lines.map(line => before + line + after).join('\n') + tail;
    } else if (action === 'uppercase') replacement = selected.toUpperCase();
    else if (action === 'lowercase') replacement = selected.toLowerCase();
    else replacement = before + selected + after;

    const next = original.slice(0, start) + replacement + original.slice(end);
    if (encoder.encode(eol === 'CRLF' ? next.replaceAll('\n', '\r\n') : next).length > limit) return overflow();
    if (next === original) return message('The selected text already matches this command.');

    dialog.close();
    edit.focus({preventScroll:true});
    if (document.activeElement !== edit) return notice('Focus the editor and try again.', true);
    edit.setSelectionRange(start, end);
    // WebKit emits input for each line in one native undo operation.
    // Repaint and reindex only once, after the full command has landed.
    const defer = event => event.stopImmediatePropagation();
    edit.addEventListener('input', defer, true);
    try {
      document.execCommand('insertText', false, replacement);
    } finally {
      edit.removeEventListener('input', defer, true);
    }
    if (edit.value === original) return notice('The editor could not apply this command.', true);
    edit.dispatchEvent(new Event('input', {bubbles:true}));
    if (selected) edit.setSelectionRange(start, start + replacement.length);
    else edit.setSelectionRange(start + before.length, start + before.length);
  }

  function draw() {
    const term = filter.value.trim().toLowerCase();
    const active = document.activeElement;
    const rowId = active.closest('li')?.dataset.pluginId;
    const fragment = document.createDocumentFragment();
    let count = 0, visible = 0, restore;
    for (const command of commands.values()) {
      if (command.enabled && command.action) count++;
      if (![command.title, command.id, command.action].join(' ').toLowerCase().includes(term)) continue;
      visible++;
      const row = node('li');
      row.dataset.pluginId = command.id;
      const toggle = node('input', 'plugin-toggle');
      toggle.type = 'checkbox';
      toggle.checked = command.enabled && !!command.action;
      toggle.disabled = !command.action;
      toggle.setAttribute('aria-label', 'Enable ' + command.title);
      toggle.title = 'Enable for this session';
      toggle.onchange = () => { command.enabled = toggle.checked; draw() };
      const description = node('div', 'plugin-description');
      const name = node('strong', '', command.title);
      name.title = command.id;
      description.append(name);
      if (command.action) {
        const sample = node('code', '', preview(command));
        sample.title = sample.textContent;
        description.append(sample);
      }
      if (command.error) {
        const warning = command.action ? 'Using the last working version. ' : '';
        description.append(node('small', 'plugin-warning', warning + command.error));
      }
      const button = node('button', 'plugin-run', 'Run');
      button.disabled = !available(command);
      button.setAttribute('aria-label', 'Run ' + command.title);
      if (!blocked() && command.enabled && button.disabled) button.title = 'Select text in the editor first';
      button.onclick = () => run(command);
      row.append(toggle, description, button);
      fragment.append(row);
      if (rowId === command.id) restore = active.type === 'checkbox' ? toggle : button;
    }
    if (!visible) fragment.append(node('li', 'plugin-empty', term ? 'No matching commands' : 'No plugins loaded'));
    const top = list.scrollTop;
    list.replaceChildren(fragment);
    list.scrollTop = term && active === filter ? 0 : top;
    if (rowId) (restore && !restore.disabled ? restore : filter).focus({preventScroll:true});
    status.textContent = count + ' enabled · Generation ' + generation;
    status.title = 'Registry generation ' + generation;
    message([scanError, blocked()].filter(Boolean).join(' '));
  }

  $('plugins').onclick = () => {
    if (dialog.open) return;
    target = current;
    filter.value = '';
    draw();
    dialog.showModal();
    filter.focus();
    list.scrollTop = 0;
  };
  dialog.onclose = () => { if (!dialog.open) target = null };
  filter.oninput = draw;
  dialog.onkeydown = event => {
    if (event.isComposing) return;
    const buttons = [...list.querySelectorAll('.plugin-run:enabled')];
    if (event.key === 'Enter' && event.target === filter) {
      event.preventDefault();
      buttons[0]?.click();
    } else if (buttons.length && ['ArrowDown', 'ArrowUp'].includes(event.key)) {
      event.preventDefault();
      const step = event.key === 'ArrowDown' ? 1 : -1;
      const at = buttons.indexOf(event.target);
      buttons[at < 0 ? (step === 1 ? 0 : buttons.length - 1) : (at + step + buttons.length) % buttons.length].focus();
    }
  };

  return function updatePlugins(message) {
    const snapshot = JSON.stringify(message);
    if (snapshot === previous) return;
    previous = snapshot;
    scanError = message.error || '';
    folder.textContent = message.path || '';
    folder.title = folder.textContent;
    if (!scanError) {
      const next = new Map();
      for (const item of message.items) {
        const old = commands.get(item.id);
        const error = item.error || (!actions.has(item.action) ? 'Unsupported action.' : '');
        if (error) {
          next.set(item.id, {...(old || {id:item.id, title:item.id, enabled:false}), error});
        } else {
          next.set(item.id, {id:item.id, title:item.title, action:item.action,
            before:(item.before || '').replace(/\r\n?/g, '\n'), after:(item.after || '').replace(/\r\n?/g, '\n'),
            enabled:old?.action ? old.enabled : true});
        }
      }
      commands = next;
      generation++;
    }
    if (dialog.open) draw();
  };
})();
