const themeToggle = document.querySelector('.theme-toggle');
const root = document.documentElement;
themeToggle.hidden = false;
themeToggle.setAttribute('aria-pressed', root.dataset.theme === 'dark');
themeToggle.addEventListener('click', () => {
  const dark = root.dataset.theme !== 'dark';
  root.dataset.theme = dark ? 'dark' : 'light';
  themeToggle.setAttribute('aria-pressed', dark);
  try { localStorage.setItem('theme', root.dataset.theme); } catch {}
});

const menu = document.querySelector('.menu-toggle');
menu.hidden = false;
menu.addEventListener('click', () => {
  menu.setAttribute('aria-expanded', menu.getAttribute('aria-expanded') !== 'true');
});
document.addEventListener('keydown', event => {
  if (event.key === 'Escape' && menu.getAttribute('aria-expanded') === 'true' && !search.open) {
    menu.setAttribute('aria-expanded', 'false');
    menu.focus();
  }
});

// Keep direct links and the article directory usable without the search index.
const search = document.querySelector('#search');
const input = search.querySelector('input');
const statusText = search.querySelector('p');
const results = search.querySelector('ul');
let documents;

function showResults() {
  if (!documents) return;
  const query = input.value.trim().toLowerCase();
  const words = query.split(/\s+/);
  const matches = documents.filter(doc => words.every(word => doc.index.includes(word)));
  if (query) {
    const titleScore = doc => {
      const title = doc.title.toLowerCase();
      if (title.includes(query)) return words.length + 1;
      return words.filter(word => title.includes(word)).length;
    };
    matches.sort((a, b) => titleScore(b) - titleScore(a));
    statusText.textContent = matches.length ? `${matches.length} result${matches.length === 1 ? '' : 's'}` : 'No matches. Try a different keyword.';
  } else {
    statusText.textContent = 'Suggested articles';
  }
  results.replaceChildren();
  const entries = query ? matches : matches.filter(doc => doc.featured);
  for (const entry of entries) {
    const link = document.createElement('a');
    link.href = entry.url;
    link.textContent = entry.title;
    const label = document.createElement('small');
    label.textContent = entry.series;
    link.append(label);
    const item = document.createElement('li');
    item.append(link);
    results.append(item);
  }
  results.scrollTop = 0;
}

async function openSearch(event) {
  if (!search.showModal) return;
  event.preventDefault();
  input.value = '';
  search.showModal();
  if (!documents) {
    statusText.textContent = 'Loading articles…';
    try {
      const response = await fetch(search.dataset.src);
      if (!response.ok) throw new Error(response.status);
      documents = await response.json();
      for (const doc of documents) doc.index = [doc.title, doc.series, doc.text].join(' ').toLowerCase();
    } catch {
      statusText.textContent = 'Search is unavailable. You can still browse all articles.';
      return;
    }
  }
  showResults();
}

document.querySelector('.open-search').addEventListener('click', openSearch);
document.addEventListener('keydown', event => {
  if (search.open || event.altKey || event.isComposing || event.target.matches('input, textarea, [contenteditable]')) return;
  const modifier = event.metaKey || event.ctrlKey;
  if ((!modifier && event.key === '/') || (modifier && event.key === 'k')) openSearch(event);
});
input.addEventListener('input', showResults);
search.querySelector('button').addEventListener('click', () => search.close());
search.addEventListener('click', event => {
  if (event.target === search) search.close();
});
search.addEventListener('keydown', event => {
  if (event.isComposing) return;
  if (event.key === 'Escape') {
    event.preventDefault();
    event.stopPropagation();
    search.close();
    return;
  }
  if (event.target === input && event.key === 'Enter') results.querySelector('a')?.click();
  if (!['ArrowDown', 'ArrowUp'].includes(event.key)) return;
  const items = [input, ...results.querySelectorAll('a')];
  const current = items.indexOf(event.target);
  if (current < 0) return;
  event.preventDefault();
  const offset = event.key === 'ArrowDown' ? 1 : -1;
  items[(current + offset + items.length) % items.length].focus();
});

// Generate links only for headings in the article itself.
const toc = document.querySelector('.toc');
const headings = document.querySelectorAll('.prose :is(h2, h3)[id]');
if (toc && headings.length > 1) {
  toc.hidden = false;
  for (const heading of headings) {
    const link = document.createElement('a');
    link.textContent = heading.textContent;
    link.href = '#' + encodeURIComponent(heading.id);
    toc.querySelector('nav').append(link);
  }
}

// Only put horizontally scrollable samples in the keyboard tab order.
const overflowObserver = new ResizeObserver(entries => {
  for (const {target} of entries) {
    if (target.scrollWidth > target.clientWidth) target.tabIndex = 0;
    else target.removeAttribute('tabindex');
  }
});
for (const block of document.querySelectorAll('.prose pre, .prose table:not(.history)')) {
  overflowObserver.observe(block);
}

const copyLabels = root.lang === 'ko'
  ? { ready: '코드 복사', done: '복사 완료', failed: '복사할 수 없음' }
  : { ready: 'Copy code', done: 'Copied!', failed: 'Copy unavailable' };
for (const pre of document.querySelectorAll('.prose pre')) {
  const code = pre.querySelector('code');
  if (!code) continue;
  const language = pre.closest('[class*="language-"]') || code;
  const name = language.className.match(/language-([^ ]+)/)?.[1];
  const bar = document.createElement('div');
  bar.className = 'code-bar';
  bar.textContent = ({ csharp: 'C#', typescript: 'TypeScript', javascript: 'JavaScript', swift: 'Swift', kotlin: 'Kotlin', java: 'Java', xml: 'XML', python: 'Python', plaintext: 'Code' })[name] || name || 'Code';
  pre.before(bar);
  if (navigator.clipboard) {
    const copy = document.createElement('button');
    copy.textContent = copyLabels.ready;
    copy.setAttribute('aria-live', 'polite');
    copy.addEventListener('click', async () => {
      try {
        await navigator.clipboard.writeText(code.textContent);
        copy.textContent = copyLabels.done;
      } catch {
        copy.textContent = copyLabels.failed;
      }
      setTimeout(() => { copy.textContent = copyLabels.ready; }, 1800);
    });
    bar.append(copy);
  }
}
