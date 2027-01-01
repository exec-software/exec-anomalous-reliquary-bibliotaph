// Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
// SPDX-License-Identifier: MIT

const {showFinder, finderEvent} = (() => {
  const dialog = $('finder'), heading = node('div', 'finder-heading');
  const title = node('h3'), status = node('span', 'finder-status');
  status.setAttribute('role', 'status');
  const close = node('button', 'close');
  close.append(glyph('close'));
  close.setAttribute('aria-label', 'Close finder');
  heading.append(title, status, close);
  const input = node('input', 'finder-input');
  input.autocomplete = 'off';
  input.spellcheck = false;
  input.setAttribute('role', 'combobox');
  input.setAttribute('aria-controls', 'finder-results');
  input.setAttribute('aria-expanded', 'true');
  const list = node('div', 'finder-results');
  list.id = 'finder-results';
  list.setAttribute('role', 'listbox');
  const hint = node('div', 'finder-hint', '↑ ↓   Navigate      Enter   Open      Esc   Close');
  dialog.append(heading, input, list, hint);

  // Fold only ASCII letters, as the Ny scanner does. This also preserves all
  // UTF-16 offsets needed by the textarea selection API.
  const fold = text => text.replace(/[A-Z]+/g, letters => letters.toLowerCase());
  const key = item => item.dir + '/' + item.name;
  let counter = 0;
  const serial = () => 'finder-' + (++counter);
  const choices = new Map();
  let mode, origin, timer, request, enter, partial, empty;
  let matches = [], selected = 0, pages = new Map();

  function stop() {
    clearTimeout(timer);
    if (request) send('stop-search');
    timer = request = null;
    enter = false;
  }
  function dismiss() {
    stop();
    dialog.close();
  }
  close.onclick = dismiss;
  dialog.oncancel = event => { event.preventDefault(); dismiss() };
  dialog.onclose = () => { if (!dialog.open) stop() };

  function visit(d, hit) {
    if (hit.mode === 'pages') return activate(d);
    if (hit.mode === 'backlinks') return jump(d, hit.line);
    setReading(d, false);
    jump(d, hit.line);
    const edit = d.edit, start = edit.selectionStart;
    const line = edit.value.slice(start).split('\n', 1)[0];
    const at = fold(line).indexOf(fold(hit.term));
    if (at < 0) return notice('The page changed. Search again for the current text.', true);
    edit.setSelectionRange(start + at, start + at + hit.term.length);
    edit.scrollLeft = Math.max(0, (at - 5) * parseFloat(getComputedStyle(edit).fontSize) * .602);
  }

  function choose() {
    const hit = matches[selected];
    if (!hit) { enter = !!request; return }
    dismiss();
    if (hit.doc) return visit(hit.doc, hit);
    const id = serial();
    choices.set(id, hit);
    send('choice', current, hit.item.id, id);
  }

  function select(index) {
    list.children[selected]?.setAttribute('aria-selected', 'false');
    selected = index;
    const row = list.children[index];
    if (!matches[index]) return;
    row.setAttribute('aria-selected', 'true');
    (input.hidden ? list : input).setAttribute('aria-activedescendant', row.id);
    row.scrollIntoView({block:'nearest'});
  }

  function showStatus() {
    const count = matches.length;
    status.textContent = (request ? 'Searching…' : count + (count === 1 ? ' result' : ' results'))
      + (partial ? ' · Partial' : '');
    if (!count) list.replaceChildren(node('p', '', request ? 'Searching notebook…' : empty));
    if (enter && count) choose();
    if (!request) enter = false;
  }

  function append(item, doc, line, preview) {
    if (matches.length >= 80) { partial = true; return }
    const index = matches.length;
    const term = input.value;
    matches.push({item, doc, mode, term, line});
    if (!index) list.replaceChildren();
    const row = node('div', 'finder-hit');
    row.id = 'finder-hit-' + index;
    row.setAttribute('role', 'option');
    row.setAttribute('aria-selected', String(!index));
    const name = node('strong', '', (doc && dirty(doc) ? '• ' : '') + item.name);
    const parent = item.section || (item.dir && item.dir !== shelf.dir ? item.dir.split('/').pop() : '');
    const detail = [parent, doc ? 'Open' : '', line ? 'Line ' + line : item.mode].filter(Boolean);
    row.title = doc?.path || key(item);
    row.append(name, node('small', '', detail.join(' · ')));
    if (preview) {
      const excerpt = node('span', 'finder-preview');
      const at = mode === 'search' ? fold(preview).indexOf(fold(term)) : -1;
      if (at < 0) excerpt.textContent = preview;
      else excerpt.append(preview.slice(0, at), node('mark', '', preview.slice(at, at + term.length)),
        preview.slice(at + term.length));
      row.append(excerpt);
    }
    row.onclick = () => { select(index); choose() };
    list.append(row);
    if (!index) select(0);
  }

  function openPages() {
    const term = fold(input.value);
    const entries = [], paths = new Set();
    const listed = new Map(shelf.items.map(item => [key(item), item]));
    function include(item, doc) {
      const name = fold(item.name);
      if (!name.includes(term) && !fold((item.section || '') + '/' + item.name).includes(term)) return;
      const score = name === term ? 0 : name.startsWith(term) ? 1 : 2;
      entries.push({item, doc, score});
    }
    for (const d of docs.values()) {
      if (d.path) paths.add(key(d));
      include(listed.get(key(d)) || d, d);
    }
    for (const item of shelf.items) if (!paths.has(key(item))) include(item, null);
    entries.sort((a,b) => a.score - b.score);
    for (const {item, doc} of entries) append(item, doc);
  }

  function liveHits() {
    const term = fold(input.value);
    for (const d of docs.values()) {
      if (d.mode === 'Hivemind') continue;
      let count = 0;
      if (mode === 'backlinks') {
        if (d === origin || d.mode !== 'Markdown' || d.dir !== origin.dir) continue;
        if (d.partial) partial = true;
        const seen = new Set();
        for (const [label, line, to] of d.rows) {
          if (!to || seen.has(line) || noteKey(to.split('#')[0].trim()) !== noteKey(origin.name)) continue;
          if (++count > 3) { partial = true; break }
          seen.add(line);
          append(d, d, line, label);
        }
      } else {
        const lines = d.edit.value.split('\n');
        for (let i = 0; i < lines.length; i++) {
          const text = lines[i], at = fold(text).indexOf(term);
          if (at < 0) continue;
          if (++count > 3) { partial = true; break }
          const left = Math.max(0, at - 42), right = at + term.length + 70;
          append(d, d, i + 1, (left ? '…' : '') + text.slice(left, right) + (right < text.length ? '…' : ''));
        }
      }
      if (matches.length >= 80) { partial = true; break }
    }
  }

  function begin() {
    clearTimeout(timer);
    timer = null;
    const term = input.value;
    if (mode === 'pages') openPages();
    else if (mode === 'search' && !term) empty = 'Search open files and the current notebook.';
    else if (mode === 'search' && encoder.encode(term).length > 128) empty = 'Search for up to 128 UTF-8 bytes.';
    else if (mode === 'backlinks' && (!origin?.path || origin.mode !== 'Markdown')) {
      empty = 'Choose a saved Markdown page to see its backlinks.';
    } else {
      liveHits();
      if (matches.length < 80 && shelf.items.length) {
        request = serial();
        send(mode, origin, term, request);
      }
    }
    showStatus();
  }

  function refresh(debounce = false) {
    stop();
    selected = 0;
    matches = [];
    partial = !!shelf.partial;
    empty = mode === 'backlinks' ? 'No backlinks found.' : 'No results found.';
    list.replaceChildren();
    list.scrollTop = 0;
    input.removeAttribute('aria-activedescendant');
    list.removeAttribute('aria-activedescendant');
    if (debounce && mode === 'search' && input.value) {
      status.textContent = 'Searching…';
      timer = setTimeout(begin, 120);
    } else begin();
  }

  input.oninput = () => refresh(true);
  dialog.onkeydown = event => {
    if (event.isComposing) return;
    const key = event.key;
    if (!['ArrowDown','ArrowUp','Enter','Escape'].includes(key)) return;
    event.stopPropagation();
    event.preventDefault();
    if (key === 'Escape') return dismiss();
    if (timer) begin();
    if (key === 'Enter') return choose();
    if (matches.length) select((selected + (key === 'ArrowDown' ? 1 : -1) + matches.length) % matches.length);
  };

  function showFinder(kind) {
    if (dialog.open) return;
    mode = kind;
    origin = current;
    pages = new Map(shelf.items.map(item => [item.id, item]));
    title.textContent = mode === 'pages' ? 'Open a page' :
      mode === 'backlinks' ? 'Links to ' + (origin?.name || 'this page') : 'Find in notebook';
    dialog.setAttribute('aria-label', title.textContent);
    list.setAttribute('aria-label', title.textContent);
    input.hidden = mode === 'backlinks';
    list.tabIndex = input.hidden ? 0 : -1;
    input.placeholder = mode === 'pages' ? 'Type a filename' : 'Search for text';
    input.setAttribute('aria-label', input.placeholder);
    input.value = '';
    dialog.showModal();
    refresh();
    (input.hidden ? list : input).focus();
  }

  function finderEvent(m) {
    if (m.type === 'selected') {
      const hit = choices.get(m.request);
      if (!hit) return false;
      choices.delete(m.request);
      receive(m.result);
      const d = docs.get(m.result.id);
      if (d && m.result.type !== 'error' && key(d) === key(hit.item)) visit(d, hit);
      return true;
    }
    if (!dialog.open) return false;
    if (m.type === 'library') {
      pages = new Map(shelf.items.map(item => [item.id, item]));
      refresh();
    } else if (m.type === 'index' && mode === 'backlinks') {
      refresh();
    } else if (m.type === 'results' && request && request === m.request) {
      for (const hit of m.items) {
        const item = pages.get(hit.id);
        if (item) append(item, null, hit.line, hit.preview);
        else partial = true;
      }
      if (m.partial) partial = true;
      if (m.done) request = null;
      else if (matches.length >= 80) { send('stop-search'); request = null; partial = true }
      showStatus();
    }
    return true;
  }

  return {showFinder, finderEvent};
})();
