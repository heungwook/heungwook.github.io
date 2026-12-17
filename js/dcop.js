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

// Illustrations use the same synthetic examples as the accompanying text.
const crop = document.querySelector('#crop-demo');
if (crop) {
  const left = crop.querySelector('input');
  left.disabled = false;
  function drawCrop() {
    const x = left.valueAsNumber;
    const inputX = (550 - x) / 2;
    // The camera and input panes use 0.2 and 0.8 SVG units per pixel.
    const right = 5 + (x + 400) * 0.2;
    crop.querySelector('#crop-window').setAttribute('x', 5 + x * 0.2);
    const [shade, lines] = crop.querySelectorAll('#window-guide path');
    shade.setAttribute('d', `M${right} 61L332 37V197L${right} 141Z`);
    lines.setAttribute('d', `M${right} 61L332 37M${right} 141L332 197`);
    crop.querySelector('#crop-dot').setAttribute('transform', `translate(${332 + inputX * 0.8} 133)`);
    crop.querySelector('#crop-position').textContent = `(${inputX}, 120)`;
    crop.querySelector('output').value = `${x} px`;
    crop.querySelector('#crop-equation').textContent = `${x} + ${inputX} × 2 = 550`;
  }
  left.addEventListener('input', drawCrop);
  drawCrop();
}

const sheet = document.querySelector('#sheet-demo');
if (sheet) {
  const choices = sheet.querySelector('fieldset');
  const grid = sheet.querySelector('.contact-sheet');
  const [capacity, total, last] = sheet.querySelectorAll('dd');
  choices.disabled = false;
  function packSheet() {
    const letters = 33;
    const side = Number(choices.querySelector(':checked').value);
    const cells = side ** 2;
    grid.style.setProperty('--side', side);
    Array.from(grid.children).forEach((cell, index) => { cell.hidden = index >= cells; });
    capacity.textContent = cells;
    total.textContent = Math.ceil(letters / cells);
    last.textContent = letters % cells || cells;
  }
  choices.addEventListener('change', packSheet);
  packSheet();
}

const overlap = document.querySelector('#overlap-demo');
if (overlap) {
  const shift = overlap.querySelector('input');
  shift.disabled = false;
  function drawBoxes() {
    const dx = shift.valueAsNumber;
    const intersection = (60 - dx) * 60;
    const union = 2 * 60 ** 2 - intersection;
    const iou = intersection / union;
    const rounded = iou.toFixed(2);
    overlap.querySelector('#shifted-box').setAttribute('x', 120 + dx * 2);
    overlap.querySelector('output').value = `${dx} px`;
    overlap.querySelector('#overlap-ratio').textContent =
      `${intersection} ÷ ${union} ${Number(rounded) === iou ? '=' : '≈'} ${rounded}`;
  }
  shift.addEventListener('input', drawBoxes);
  drawBoxes();
}
