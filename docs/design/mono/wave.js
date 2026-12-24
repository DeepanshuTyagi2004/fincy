// The month as a wave: one line per payment, in order. Longer line, bigger payment (a compressed scale, so rent does not flatten the rest). Ink at rest; a picked day takes its categories' pigments.
function wave(canvas, onPick) {
  const pen = canvas.getContext('2d'), still = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const PAD = 20, REST = 2.5;
  let mode = 'spent', picked = null, width = 0, height = 0, start = performance.now(), last = start, running = false;
  const lines = [];
  for (const kind of ['spent', 'received']) {
    const top = Math.max(...PAYMENTS.filter(p => p.kind === kind).map(p => p.amount));
    for (let day = 1; day <= TODAY; day++) {
      const rows = PAYMENTS.filter(p => p.kind === kind && p.day === day);
      rows.forEach((p, i) => lines.push({ kind, day, at: day - 1 + (i + .5) / rows.length, size: .05 + .95 * (p.amount / top) ** .45, h: 0, ink: 1, dye: PIGMENT[p.category] }));
    }
  }
  const step = () => (width - PAD * 2) / DAYS;
  const xOf = day => PAD + (day - .5) * step();
  const css = name => getComputedStyle(document.documentElement).getPropertyValue(name).trim();

  function frame(now) {
    const ink = css('--ink'), faint = css('--faint'), mid = height / 2, isWhite = document.documentElement.dataset.theme === 'white';
    const dt = Math.min(200, now - last), ease = ms => still ? 1 : 1 - Math.exp(-dt / ms);
    let moving = false;
    last = now;
    pen.clearRect(0, 0, width, height);
    pen.lineCap = 'round';
    pen.strokeStyle = faint; pen.lineWidth = 1;
    // A quiet pulse of ticks carries the days with nothing in them, and the days to come.
    pen.beginPath();
    for (let i = 0; i < DAYS * 3; i++) {
      const day = Math.floor(i / 3) + 1, x = PAD + (i + .5) * step() / 3;
      if (day <= TODAY && lines.some(l => l.kind === mode && l.day === day)) continue;
      pen.moveTo(x, mid - REST); pen.lineTo(x, mid + REST);
    }
    pen.stroke();
    pen.strokeStyle = ink; pen.lineWidth = 2;
    for (const l of lines) {
      const on = l.kind === mode && now - start > l.at * 26;
      const near = picked === null ? 0 : Math.max(0, 1 - Math.abs(l.day - picked) / 2.5);
      const h = on ? l.size * (picked === null ? 1 : .86 + near * .14) : 0;
      const a = picked === null || l.day === picked ? 1 : .26;
      l.h += (h - l.h) * ease(110); l.ink += (a - l.ink) * ease(65);
      if (Math.abs(h - l.h) > .001 || Math.abs(a - l.ink) > .004 || now - start < 900) moving = true;
      if (l.h < .004) continue;
      const half = l.h * (height / 2 - 3), x = PAD + l.at * step();
      pen.globalAlpha = l.ink;
      pen.strokeStyle = l.day === picked && l.dye ? l.dye[isWhite ? 0 : 1] : ink;
      pen.beginPath(); pen.moveTo(x, mid - half); pen.lineTo(x, mid + half); pen.stroke();
    }
    pen.globalAlpha = 1;
    running = moving;
    if (moving) requestAnimationFrame(frame);
  }
  const wake = () => { if (!running) { running = true; last = performance.now(); requestAnimationFrame(frame); } };
  function fit() {
    const dpr = devicePixelRatio || 1;
    width = canvas.clientWidth; height = canvas.clientHeight;
    canvas.width = width * dpr; canvas.height = height * dpr;
    pen.setTransform(dpr, 0, 0, dpr, 0, 0); wake();
  }
  const dayAt = e => Math.min(TODAY, Math.max(1, Math.ceil((e.offsetX - PAD) / step())));
  let down = false;
  canvas.addEventListener('pointerdown', e => { down = true; canvas.setPointerCapture(e.pointerId); onPick(dayAt(e)); });
  canvas.addEventListener('pointermove', e => { if (down) onPick(dayAt(e)); });
  for (const end of ['pointerup', 'pointercancel']) canvas.addEventListener(end, () => { down = false; });
  canvas.addEventListener('keydown', e => {
    const by = { ArrowLeft: -1, ArrowRight: 1, ArrowDown: -1, ArrowUp: 1 }[e.key];
    if (e.key === 'Escape') onPick(null);
    if (by) { e.preventDefault(); onPick(Math.min(TODAY, Math.max(1, (picked ?? TODAY + 1) + by))); }
  });
  addEventListener('resize', fit); fit();
  return { xOf, wake, set(next) { if (next.mode !== mode) start = performance.now(); mode = next.mode; picked = next.picked; wake(); } };
}
