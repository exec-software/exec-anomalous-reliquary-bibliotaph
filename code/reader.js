// Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
// SPDX-License-Identifier: MIT

// WebKit shares native undo history between fields. Only direct undo/redo
// from the reader while its own task changes are at the top of that history.
// Keep counts, never copies of the user's notes or a second edit history.
let lastTaskEdits = null;
document.addEventListener('input', event => {
  if (!event.target.closest('.task-write, input[type="checkbox"]')) lastTaskEdits = null;
}, true);

// The hidden source must participate in layout for WebKit to apply native
// commands. Keep it out of the reading layout and restore both selections.
function editNoteTask(d, focus, command, offset, mark) {
  const {edit, source, reader} = d;
  if (edit.readOnly || edit.disabled) return false;
  const before = edit.value;
  const range = [edit.selectionStart, edit.selectionEnd, edit.selectionDirection];
  const selection = window.getSelection();
  const selected = !selection.isCollapsed && reader.contains(selection.anchorNode) &&
    reader.contains(selection.focusNode) &&
    [selection.anchorNode, selection.anchorOffset, selection.focusNode, selection.focusOffset];
  const top = reader.scrollTop, left = reader.scrollLeft, hidden = source.hidden;
  const editTop = edit.scrollTop, editLeft = edit.scrollLeft;
  let notified = false;
  const received = () => { notified = true };
  source.classList.add('task-write');
  source.hidden = false;
  try {
    edit.focus({preventScroll:true});
    if (document.activeElement !== edit) return false;
    if (command === 'insertText') edit.setSelectionRange(offset, offset + 1);
    edit.addEventListener('input', received);
    document.execCommand(command, false, mark);
    if (edit.value === before) return false;
    if (!notified) edit.dispatchEvent(new Event('input', {bubbles:true}));
    return true;
  } finally {
    edit.removeEventListener('input', received);
    edit.setSelectionRange(...range);
    edit.scrollTop = editTop;
    edit.scrollLeft = editLeft;
    source.hidden = hidden;
    source.classList.remove('task-write');
    focus.focus({preventScroll:true});
    if (selected) selection.setBaseAndExtent(...selected);
    reader.scrollTop = top;
    reader.scrollLeft = left;
  }
}

// Reading is a projection of the live buffer. Never parse note content as HTML.
function renderNote(d) {
  // Textarea offsets count UTF-16 units and the browser normalizes CRLF to LF.
  let rendered = d.edit.value;
  const lines = rendered.split('\n');
  const starts = [0], tasks = [];
  for (const line of lines) starts.push(starts[starts.length - 1] + line.length + 1);

  d.reader.onkeydown = event => {
    if (!(event.ctrlKey || event.metaKey) || event.altKey) return;
    const key = event.key.toLowerCase();
    if (key !== 'z' && key !== 'y') return;
    event.preventDefault();
    const command = key === 'y' || event.shiftKey ? 'redo' : 'undo';
    if (!lastTaskEdits || lastTaskEdits !== d.taskEdits || !lastTaskEdits[command]) return;
    if (editNoteTask(d, event.target, command)) {
      lastTaskEdits[command]--;
      lastTaskEdits[command === 'undo' ? 'redo' : 'undo']++;
      rendered = d.edit.value;
      for (const {check, offset} of tasks) check.checked = rendered[offset] !== ' ';
    }
  };
  const page = document.createDocumentFragment();
  const block = (tag, index, parent = page) => {
    const element = document.createElement(tag);
    element.dataset.line = String(index + 1);
    parent.append(element);
    return element;
  };

  // Match complete spans only, from left to right. Code and link labels are
  // opaque. A strong span may contain inline code or links.
  function inline(parent, text) {
    const tokens = /\\([\\`*\[\]])|`([^`\n]+)`|\[\[([^\[\]|\n]+)(?:\|([^\[\]\n]*))?\]\]|\*\*([^*\n]+)\*\*/g;
    let cursor = 0;
    for (const match of text.matchAll(tokens)) {
      if (match.index > cursor) parent.append(text.slice(cursor, match.index));
      const [raw, escaped, code, destination, alias, strong] = match;
      if (escaped !== undefined) {
        parent.append(escaped);
      } else if (code !== undefined) {
        const span = document.createElement('code');
        span.textContent = code;
        parent.append(span);
      } else if (destination?.trim()) {
        const target = destination.trim();
        const link = document.createElement('a');
        link.href = '#';
        link.title = target;
        link.textContent = alias?.trim() || target;
        link.onclick = event => {
          event.preventDefault();
          follow(d, target);
        };
        parent.append(link);
      } else if (strong?.trim()) {
        const span = document.createElement('strong');
        inline(span, strong);
        parent.append(span);
      } else {
        parent.append(raw);
      }
      cursor = match.index + raw.length;
    }
    if (cursor < text.length) parent.append(text.slice(cursor));
  }

  const fence = /^ {0,3}(`{3,}|~{3,})(.*)$/;
  const indent = /^(?: {4}|\t)/;
  const heading = /^ {0,3}(#{1,6})[ \t]+(.+?)(?:[ \t]+#+)?[ \t]*$/;
  const item = /^ {0,3}(?:[-+*]|(\d{1,9})[.)])[ \t]+(.+)$/;
  const quote = /^ {0,3}>[ \t]?(.*)$/;
  const rule = /^ {0,3}(?:-{3,}|\*{3,}|_{3,})[ \t]*$/;
  let paragraph, list;

  function codeBlock(index, text) {
    const code = document.createElement('code');
    code.textContent = text;
    block('pre', index).append(code);
  }

  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    const marker = line.match(fence);
    const title = line.match(heading);
    const bullet = line.match(item);
    const quoted = line.match(quote);
    if (!bullet) list = null;
    if (!line.trim() || marker || title || bullet || quoted || indent.test(line) || rule.test(line)) {
      paragraph = null;
    }
    if (!line.trim()) continue;

    if (marker) {
      const end = marker[1];
      let close = i + 1;
      for (; close < lines.length; close++) {
        const candidate = lines[close].match(fence);
        if (candidate && candidate[1].startsWith(end) && !candidate[2].trim()) break;
      }
      // Preserve an unmatched opener, including its language tag, as text.
      const start = close === lines.length ? i : i + 1;
      codeBlock(i, lines.slice(start, close).join('\n'));
      i = close;
    } else if (indent.test(line)) {
      const start = i;
      let next = i + 1;
      while (next < lines.length && (indent.test(lines[next]) || !lines[next].trim())) next++;
      while (next > start + 1 && !lines[next - 1].trim()) next--;
      codeBlock(start, lines.slice(start, next).map(s => s.replace(indent, '')).join('\n'));
      i = next - 1;
    } else if (title) {
      inline(block('h' + title[1].length, i), title[2].trim());
    } else if (rule.test(line)) {
      block('hr', i);
    } else if (bullet) {
      const tag = bullet[1] ? 'ol' : 'ul';
      if (list?.localName !== tag) {
        list = block(tag, i);
        if (tag === 'ol') list.start = Number(bullet[1]);
      }
      const li = block('li', i, list);
      const task = bullet[2].match(/^\[([ xX])\](?:[ \t]+|$)(.*)$/);
      if (task) {
        const check = document.createElement('input');
        check.type = 'checkbox';
        check.disabled = d.edit.readOnly;
        check.checked = task[1] !== ' ';
        // Replace only the character inside the brackets. Keep list markers,
        // whitespace, numbering, linked labels and uppercase completion marks.
        const offset = starts[i] + line.length - bullet[2].length + 1;
        const completed = task[1] === 'X' ? 'X' : 'x';
        tasks.push({check, offset});
        check.ondblclick = event => event.stopPropagation();
        check.onchange = () => {
          if (d.edit.value !== rendered) { renderNote(d); return }
          const mark = check.checked ? completed : ' ';
          if (editNoteTask(d, check, 'insertText', offset, mark)) {
            const undo = lastTaskEdits && lastTaskEdits === d.taskEdits ? lastTaskEdits.undo : 0;
            d.taskEdits = lastTaskEdits = {undo:undo + 1, redo:0};
            rendered = d.edit.value;
          }
          check.checked = rendered[offset] !== ' ';
        };
        li.className = 'note-task';
        li.append(check);
        inline(li, task[2]);
        check.setAttribute('aria-label', li.textContent.trim() || 'Task on line ' + (i + 1));
      } else {
        inline(li, bullet[2]);
      }
    } else if (quoted) {
      const group = block('blockquote', i);
      inline(group, quoted[1]);
      while (i + 1 < lines.length && quote.test(lines[i + 1])) {
        group.append(document.createElement('br'));
        inline(block('span', ++i, group), lines[i].replace(quote, '$1'));
      }
    } else if (paragraph) {
      paragraph.append(/ {2}$/.test(lines[i - 1]) ? document.createElement('br') : ' ');
      inline(block('span', i, paragraph), line.trim());
    } else {
      paragraph = block('p', i);
      inline(paragraph, line.trim());
    }
  }
  d.reader.classList.add('note-reader');
  d.reader.replaceChildren(page);
}
