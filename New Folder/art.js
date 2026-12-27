const canvas = document.createElement('canvas');
const ctx = canvas.getContext('2d');

document.body.style.margin = '0';
document.body.style.overflow = 'hidden';
canvas.style.display = 'block';
canvas.style.touchAction = 'none';
document.body.appendChild(canvas);

function resize() {
  const old = canvas.width ? ctx.getImageData(0, 0, canvas.width, canvas.height) : null;
  canvas.width = window.innerWidth;
  canvas.height = window.innerHeight;
  ctx.fillStyle = '#fff';
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  if (old) ctx.putImageData(old, 0, 0);
  ctx.lineWidth = 4;
  ctx.lineCap = 'round';
  ctx.strokeStyle = '#000';
}

let last = null;

function draw(e) {
  ctx.beginPath();
  ctx.moveTo(last.x, last.y);
  ctx.lineTo(e.clientX, e.clientY);
  ctx.stroke();
  last = { x: e.clientX, y: e.clientY };
}

canvas.addEventListener('pointerdown', e => {
  canvas.setPointerCapture(e.pointerId);
  last = { x: e.clientX, y: e.clientY };
  draw(e);
});
canvas.addEventListener('pointermove', e => { if (last) draw(e); });
canvas.addEventListener('pointerup', () => { last = null; });
canvas.addEventListener('pointercancel', () => { last = null; });
window.addEventListener('resize', resize);
resize();
