import './reading.js';

const ko = document.documentElement.lang === 'ko';

// Both diagrams are replays of a fictional edit. Nothing leaves the page.
function replay(selector, draw) {
  const controls = document.querySelector(selector + ' fieldset');
  if (!controls) return;
  const update = () => draw(controls.querySelector('input:checked').value);
  controls.addEventListener('change', update);
  controls.disabled = false;
  update();
}

replay('#edit-demo', phase => {
  const applied = phase === 'edit' || phase === 'save';
  const x = applied ? 21 : 18;
  // Ruler origin is 20 SVG units from the left, with 8 units per mm.
  document.querySelector('#invoice-title').setAttribute('transform', 'translate(' + (20 + x * 8) + ' 0)');
  document.querySelector('#ruler-x').textContent = x + ' mm';
  document.querySelector('#working-x').textContent = x + ' mm';
  document.querySelector('#copy-x').textContent = phase === 'save' ? x + ' mm' : '—';
  const trace = {
    open: 'c0 · state.dirty = false',
    trial: 'dry_run = true · state.dirty = false',
    edit: 'c1 · state.dirty = true',
    save: 'c1 · state.dirty = false'
  };
  document.querySelector('#edit-trace').textContent = trace[phase];
});

replay('#turn-demo', scenario => {
  const complete = scenario !== 'drop';
  const approved = scenario === 'yes';
  document.querySelector('#end-reason').textContent = complete
    ? 'stopReason = toolUse' : (ko ? '아직 수신하지 않음' : 'Not received yet');
  document.querySelector('#edit-result').textContent = approved
    ? (ko ? '1회 · 18 mm → 21 mm' : '1 edit · 18 mm → 21 mm')
    : (ko ? '0회 · 18 mm' : '0 edits · 18 mm');
  document.querySelector('#result-trace').textContent = complete
    ? 'move-title · isError = ' + !approved
    : (ko ? '같은 턴의 결과 조회 중' : 'Checking the original turn');
});
