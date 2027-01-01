// Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
// SPDX-License-Identifier: MIT

// Reading is a projection of the live buffer. Never parse note content as HTML.
function renderNote(d) {
  const lines = d.edit.value.split(/\r\n|[\r\n]/);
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
        check.disabled = true;
        check.checked = task[1] !== ' ';
        check.setAttribute('aria-label', check.checked ? 'Completed' : 'Open');
        li.className = 'note-task';
        li.append(check);
        inline(li, task[2]);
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
