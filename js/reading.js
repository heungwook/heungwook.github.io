// On phones the sidebar comes after all the code, far below the first section.
const contents = document.querySelector('aside .toc');
const prose = document.querySelector('article .prose');
const source = document.querySelector('aside .source');
if (contents && prose && source) {
  const compact = matchMedia('(max-width: 920px)');
  function placeContents() {
    const next = compact.matches ? prose : source;
    next.before(contents);
  }
  compact.addEventListener('change', placeContents);
  placeContents();
}

// blog.js builds the code bars in a deferred script. Only change presentation,
// so copying a wrapped sample still preserves its original line breaks.
document.addEventListener('DOMContentLoaded', () => {
  for (const pre of document.querySelectorAll('.prose .code-bar + pre')) {
    const bar = pre.previousElementSibling;
    const wrap = document.createElement('button');
    wrap.className = 'wrap-lines';
    wrap.textContent = document.documentElement.lang === 'ko' ? '줄 바꿈' : 'Wrap lines';
    wrap.setAttribute('aria-pressed', 'false');
    wrap.addEventListener('click', () => {
      wrap.setAttribute('aria-pressed', pre.classList.toggle('wrapped'));
    });
    bar.insertBefore(wrap, bar.querySelector('button'));
  }
});
