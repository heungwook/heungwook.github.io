// Express 2.4 px as 12/5 so the demo stays exact at whole-pixel boundaries.
const demo = document.getElementById('advance-demo');
const steps = demo.querySelector('input');
const labels = demo.querySelectorAll('span');
const bars = demo.querySelectorAll('.track > div');
const maxPosition = steps.max * 12 / 5;

function compareAdvances() {
  const count = steps.valueAsNumber;
  const separate = count * Math.floor(12 / 5);
  const accumulated = Math.floor(count * 12 / 5);
  demo.querySelector('output').value = count;
  demo.querySelector('strong').textContent = (accumulated - separate) + ' px';
  [separate, accumulated].forEach((position, index) => {
    labels[index].textContent = position + ' px';
    bars[index].style.width = (100 * position / maxPosition) + '%';
  });
}

steps.disabled = false;
steps.addEventListener('input', compareAdvances);
compareAdvances();
