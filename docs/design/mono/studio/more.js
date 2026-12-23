// Shared pieces the owner asked for after the first round of picks: calculator pad, line chart, counting number,
// swipe to answer, a payment picker that works like All transactions, and photos. Loaded after kit.js.

/* ---------- calculator. Works on every ui.keypad() that has a ui.amount() beside it ---------- */
const CALC_TOP = 1e7; // One crore: more than any amount Fincy takes by hand.
const calcRound = n => Math.round(n * 100) / 100;
/** Result after each number, left to right like a pocket calculator. */
function calcSteps({ nums, ops }) {
  const out = [parseFloat(nums[0] || 0)];
  ops.forEach((op, i) => { const a = out[i], b = parseFloat(nums[i + 1]); out.push(calcRound(Number.isNaN(b) || (op === '÷' && !b) ? a : op === '+' ? a + b : op === '−' ? a - b : op === '×' ? a * b : a / b)); });
  return out;
}
const calcRupees = text => (text[0] === '−' ? '−₹' + text.slice(1) : '₹' + text);
const calcPlain = n => (n < 0 ? '−' : '') + Math.abs(n).toLocaleString('en-IN', { maximumFractionDigits: 2 });
/** What was typed, with its paise as typed: "12." and "12.50" stay as they are. */
const calcTyped = v => { const [w, f] = (v || '0').split('.'); return Number(w || 0).toLocaleString('en-IN') + (f == null ? '' : '.' + f); };
/** One tap on a pad key. a is the [data-amount] element. Sends "amount" with the paise. */
function calcKey(a, key) {
  const now = a.textContent.replace(/[₹,]/g, '').replace('−', '-');
  if (!a.calc || a.calc.shown !== a.textContent) a.calc = { nums: [now === '0' ? '' : now], ops: [], done: false };
  const was = a.calc, c = { nums: [...was.nums], ops: [...was.ops], done: false }, last = c.nums.length - 1;
  if ('+−×÷'.includes(key)) { if (c.nums[last] === '' && c.ops.length) c.ops[last - 1] = key; else { c.ops.push(key); c.nums.push(''); } }
  else if (key === '=') { if (!c.ops.length) return; c.tape = calcTape(c, true); c.nums = [String(calcSteps(c).at(-1))]; c.ops = []; c.done = true; }
  else if (key === 'x') { if (c.nums[last]) c.nums[last] = c.nums[last].slice(0, -1); else if (c.ops.length) { c.ops.pop(); c.nums.pop(); } }
  else { const v = (was.done || (c.nums[last] === '0' && key !== '.') ? '' : c.nums[last]) + key; if (!/^\d{0,7}(\.\d{0,2})?$/.test(v)) return; c.nums[last] = v; }
  const total = calcSteps(c).at(-1);
  if (Math.abs(total) >= CALC_TOP) return;
  a.textContent = calcRupees(c.ops.length || c.done || total < 0 ? calcPlain(total) : calcTyped(c.nums[0]));
  c.shown = a.textContent; a.calc = c;
  if ((c.ops.length || was.ops.length) && !STILL) a.animate([{ filter: 'blur(7px)', transform: 'scale(.97)', opacity: .5 }, { filter: 'none', transform: 'none', opacity: 1 }], { duration: 260, easing: 'cubic-bezier(.2,.8,.2,1)' });
  calcShow(a);
  a.dispatchEvent(new CustomEvent('amount', { bubbles: true, detail: Math.max(0, Math.round(total * 100)) }));
}
/** The sum so far, with the result of every step: 420 + 180 = 600 × 2 = */
function calcTape(c, closed) {
  if (!c.ops.length) return c.done ? c.tape || '' : '';
  const steps = calcSteps(c); let text = calcTyped(c.nums[0]);
  c.ops.forEach((op, i) => { const n = c.nums[i + 1]; text += ` ${op}${n ? ` ${calcTyped(n)}` : ''}`; if (n && i < c.ops.length - 1) text += ' ='; if (n && i < c.ops.length - 1) text += ` ${calcPlain(steps[i + 1])}`; });
  return closed ? text + ' =' : text;
}
function calcShow(a) {
  const tape = a.parentElement.querySelector('.tape');
  if (tape) { tape.textContent = calcTape(a.calc); const w = app.clientWidth, x = a.parentElement.getBoundingClientRect().left - app.getBoundingClientRect().left, own = Math.min(tape.scrollWidth, w - 40), mid = x + a.offsetWidth / 2 - own / 2; tape.style.left = (x < 40 ? 0 : Math.max(20, Math.min(w - 20 - own, mid)) - x) + 'px'; }
}

/* ---------- line chart you can run a finger along ---------- */
/** A smooth line through [x, y] that never overshoots its points. */
function smoothLine(pts) {
  if (pts.length < 3) return 'M' + pts.map(p => p.map(v => v.toFixed(2)).join(' ')).join('L');
  const d = pts.slice(1).map((p, i) => (p[1] - pts[i][1]) / (p[0] - pts[i][0])), m = pts.map((_, i) => (i === 0 ? d[0] : i === pts.length - 1 ? d.at(-1) : d[i - 1] * d[i] <= 0 ? 0 : 2 * d[i - 1] * d[i] / (d[i - 1] + d[i])));
  return `M${pts[0].map(v => v.toFixed(2)).join(' ')}` + pts.slice(1).map((p, i) => { const q = pts[i], h = (p[0] - q[0]) / 3; return `C${[q[0] + h, q[1] + m[i] * h, p[0] - h, p[1] - m[i + 1] * h, ...p].map(v => v.toFixed(2)).join(' ')}`; }).join('');
}
Object.assign(ui, {
  /** points: [{label, value, note}], one per step. Tap, drag or use the arrow keys: a dotted line stops at each point and a label shows label, value and note.
   *  o: {h, dye, slots: places along the bottom if the points do not fill it, limit: {value, label}, on: index picked at the start (none if left out), ticks: [[index, text]], area: false to leave out the tint}.
   *  Sends a bubbling "point" event with the index. */
  curve(points, o = {}) {
    const n = o.slots || points.length, top = Math.max(...points.map(p => p.value), o.limit?.value || 0) * 1.06 || 1, x = i => (n === 1 ? 50 : i / (n - 1) * 100), y = v => 100 - v / top * 100, line = smoothLine(points.map((p, i) => [x(i), y(p.value)]));
    const data = esc(JSON.stringify(points.map((p, i) => [x(i), y(p.value), p.label, money(p.value), p.note || ''])));
    return `<div class="curve" tabindex="0" role="slider" aria-label="${esc(o.label || 'Chart')}" aria-valuemin="1" aria-valuemax="${points.length}" aria-valuenow="${(o.on ?? points.length - 1) + 1}" data-points="${data}"${o.on != null ? ` data-on="${o.on}"` : ''} style="${o.dye ? dye(o.dye) : ''}--h:${o.h || 180}px">
      <div class="plot"><svg viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true">${o.area === false ? '' : `<path class="ar" d="${line}L${x(points.length - 1).toFixed(2)} 100L0 100Z"/>`}<path class="ln" d="${line}"/></svg>
      ${o.limit ? `<span class="lim" style="top:${y(o.limit.value)}%"><em>${o.limit.label}</em></span>` : ''}<i class="stop" hidden></i><i class="pt" style="left:${x(points.length - 1)}%;top:${y(points.at(-1).value)}%"></i><div class="tip" hidden></div></div>
      ${o.ticks ? `<div class="tk">${o.ticks.map(([i, t]) => `<span style="left:${x(i)}%" class="${i === 0 ? 'a' : i === n - 1 ? 'z' : ''}">${t}</span>`).join('')}</div>` : ''}</div>`;
  },
  /** A number whose digits roll like a car's counter. Change it with setOdo(el, value). */
  odo: (value, cls = 'n44', end = '') => `<span class="odo num ${cls}" role="status" aria-label="${value}${end}" data-odo="${value}">${odoDigits(value)}${end ? `<u>${end}</u>` : ''}</span>`,
});
const odoDigits = v => String(v).split('').map(d => `<span class="od" aria-hidden="true"><span style="--d:${d}">${[0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map(n => `<b>${n}</b>`).join('')}</span></span>`).join('');
function setOdo(el, value) {
  const text = String(value), digits = [...el.querySelectorAll('.od > span')], end = el.querySelector('u')?.textContent || '';
  el.setAttribute('aria-label', text + end); el.dataset.odo = value;
  if (digits.length !== text.length) { digits.forEach(d => d.parentElement.remove()); el.insertAdjacentHTML('afterbegin', odoDigits(value)); return; }
  digits.forEach((d, i) => d.style.setProperty('--d', text[i]));
}
function wireCurve(el) {
  const pts = JSON.parse(el.dataset.points), plot = el.querySelector('.plot'), stop = el.querySelector('.stop'), dot = el.querySelector('.pt'), tip = el.querySelector('.tip');
  let at = null;
  const pick = (i, quiet) => {
    i = Math.max(0, Math.min(pts.length - 1, i)); if (i === at) return; at = i;
    const [x, y, label, value, note] = pts[i];
    stop.hidden = tip.hidden = false; stop.style.left = dot.style.left = x + '%'; dot.style.top = y + '%';
    tip.innerHTML = `<b>${value}</b><span>${label}${note ? ` · ${note}` : ''}</span>`;
    const w = plot.clientWidth, half = tip.offsetWidth / 2; tip.style.left = Math.max(0, Math.min(w - half * 2, x / 100 * w - half)) + 'px';
    el.setAttribute('aria-valuenow', i + 1); el.setAttribute('aria-valuetext', `${label}, ${value}`);
    if (!quiet) el.dispatchEvent(new CustomEvent('point', { bubbles: true, detail: i }));
  };
  const near = e => { const r = plot.getBoundingClientRect(), x = (e.clientX - r.left) / r.width * 100; return pts.reduce((best, p, i) => (Math.abs(p[0] - x) < Math.abs(pts[best][0] - x) ? i : best), 0); };
  let down = false;
  plot.onpointerdown = e => { down = true; plot.setPointerCapture(e.pointerId); pick(near(e)); };
  plot.onpointermove = e => { if (down) pick(near(e)); };
  plot.onpointerup = plot.onpointercancel = () => { down = false; };
  el.onkeydown = e => { const by = { ArrowLeft: -1, ArrowRight: 1 }[e.key]; if (by) { e.preventDefault(); pick((at ?? pts.length - 1 - by) + by); } };
  el.pick = pick;
  if (el.dataset.on) requestAnimationFrame(() => pick(+el.dataset.on, true));
}

/* ---------- the graph inside an asking card: its silk takes the shape of the spending (Silk in kit.js draws it) ---------- */
const askMemo = {};
/** The month of a category as 8 soft heights, 0 to 1. With fewer than 8 payments, or away from spending, all spending. Compressed scale, so rent does not flatten the rest. */
const askShape = category => (askMemo[category] ??= (() => {
  const mine = spentRows.filter(p => p.category === category), rows = mine.length < 8 ? spentRows : mine;
  const raw = Array.from({ length: 8 }, (_, i) => add(rows.filter(p => p.day > i * TODAY / 8 && p.day <= (i + 1) * TODAY / 8)) ** .5), lo = Math.min(...raw), hi = Math.max(...raw);
  return raw.map(v => (v - lo) / (hi - lo || 1));
})());

/* ---------- every question gets its own colour, at random. Dealt like a shuffled deck, so two in a row never match ---------- */
const ASK_SILKS = ['Transport', 'Shopping', 'Bills', 'Health', 'Entertainment', 'Subscriptions', 'Food', 'Personal'], askDealt = {}; let askDeck = [];
/** 'Colour:Category' for ui.ask: the colour stays with this payment (`key`), the silk's shape follows the category. */
const askColour = (key, category) => {
  if (!askDealt[key]) { const last = Object.values(askDealt).pop(); if (!askDeck.length) { askDeck = ASK_SILKS.map(s => [Math.random(), s]).sort((a, b) => a[0] - b[0]).map(x => x[1]); if (askDeck[0] === last) askDeck.reverse(); } askDealt[key] = askDeck.shift(); }
  return `${askDealt[key]}:${category}`;
};

const askLooks = {}; let askLookDeck = [];
/** Which of the four silks (1 to 4) a card wears when all four are in use. Dealt the same way, and kept. */
const askLook = silk => (askLooks[silk] ??= (() => { const last = Object.values(askLooks).pop(); if (!askLookDeck.length) { askLookDeck = [1, 2, 3, 4].map(n => [Math.random(), n]).sort((a, b) => a[0] - b[0]).map(x => x[1]); if (askLookDeck[0] === last) askLookDeck.reverse(); } return askLookDeck.shift(); })());

/* ---------- swipe a card or a row to answer it ---------- */
/** Right is yes, left is no. yes() and no() run once the card has left. o.keep: the card comes back (use it when you redraw it yourself). Put ui.swipeHint() under it. */
function swipeAnswer(card, { yes, no, keep }) {
  let from = null, y0 = 0;
  card.style.touchAction = 'pan-y';
  const put = (x, slow) => { card.style.transition = slow ? 'transform .26s ease-out' : 'none'; card.style.transform = x ? `translateX(${x}px) rotate(${x / 60}deg)` : ''; card.dataset.lean = x > 30 ? 'yes' : x < -30 ? 'no' : ''; };
  const leave = way => { put(way * 480, true); setTimeout(() => { if (keep) put(0); (way > 0 ? yes : no)(); }, STILL ? 0 : 230); };
  card.addEventListener('pointerdown', e => { if (!e.target.closest('button, input, a')) { from = e.clientX; y0 = e.clientY; card.setPointerCapture(e.pointerId); } });
  card.addEventListener('pointermove', e => { if (from !== null) put(e.clientX - from); });
  for (const end of ['pointerup', 'pointercancel']) card.addEventListener(end, e => { if (from === null) return; const x = e.clientX - from; from = null; Math.abs(x) > 90 && end === 'pointerup' ? leave(Math.sign(x)) : put(0, true); });
  return { yes: () => leave(1), no: () => leave(-1) }; // for the buttons that do the same
}
ui.swipeHint = (yes = 'yes', no = 'later') => `<p class="swh s" aria-hidden="true"><span>${icon('back', 1)}${no}</span><span>${yes}${icon('next', 1)}</span></p>`;

/* ---------- choose payments: the same search, filters and days as All transactions ---------- */
const PICK_WHEN = [['any', 'Any date'], ['week', 'Last 7 days'], ['today', 'Today'], ['day', 'Pick dates']], PICK_SIZE = [['any', 'Any amount', 0, Infinity], ['s', 'Under ₹500', 0, 50000], ['m', '₹500 to ₹2,000', 50000, 200000], ['l', 'Over ₹2,000', 200000, Infinity]];
const pickDay = d => (d === TODAY ? 'Today' : d === TODAY - 1 ? 'Yesterday' : `${dayName(d)} ${d} Dec`);
/** Fills host with a searchable, filterable list of payments grouped by day.
 *  o: {rows: payments to choose from (default: everything spent), many: tick several, picked: [ids ticked at the start], kinds: true adds All, Spent, Received, hint, tall: px the list may take (it then scrolls by itself),
 *      sub(p): second line of a row, onPick(p): one tapped (without many), onChange(payments): ticks changed}
 *  Returns {picked(): payments, set(ids)}. */
function payPicker(host, o = {}) {
  const all = [...(o.rows || spentRows)].sort((a, b) => b.day - a.day || PAYMENTS.indexOf(b) - PAYMENTS.indexOf(a)), ticked = new Set(o.picked || []);
  const f = { q: '', kind: 'all', when: 'any', day: TODAY, to: null, size: 'any', cats: new Set() }; let open = '';
  const cats = [...new Set(all.map(p => p.category || ''))].sort();
  host.classList.add('pkr');
  host.innerHTML = `${o.page ? '<div data-hero></div><div class="pkt mt16">' : ''}${ui.find(o.hint || 'Name, category or amount')}${o.page ? `<button class="ib" data-when="day" aria-label="Choose dates">${icon('calendar')}</button><button class="ib" data-f="tools" aria-expanded="false" aria-label="Filter">${icon('filter')}</button></div>` : ''}${o.kinds ? `<div class="mt12">${ui.seg(['All', 'Spent', 'Received'], 0, { wide: 1 })}</div>` : ''}<div class="x mt12" data-bar${o.page ? ' hidden' : ''}></div><div data-open-filter></div><div data-days${o.tall ? ` style="height:${o.tall}px;overflow-y:auto;scrollbar-width:none"` : ''}></div>`;
  const $ = s => host.querySelector(s);
  const rows = () => { const [, , lo, hi] = PICK_SIZE.find(s => s[0] === f.size); return all.filter(p => (!f.q || `${p.name} ${p.category || 'not sorted'} ${p.amount / 100} ${pickDay(p.day)}`.toLowerCase().includes(f.q)) && (f.kind === 'all' || p.kind === f.kind) && (f.when === 'any' || (f.when === 'week' ? p.day > TODAY - 7 : (f.when === 'today' ? p.day === TODAY : p.day >= f.day && p.day <= (f.to ?? f.day)))) && p.amount >= lo && p.amount < hi && (!f.cats.size || f.cats.has(p.category || ''))); };
  const bar = () => {
    const chip = (k, label, on) => `<button class="chip" data-f="${k}" aria-pressed="${!!on}" aria-expanded="${open === k}">${label}${icon(open === k ? 'up' : 'down', 1)}</button>`, used = f.when !== 'any' || f.size !== 'any' || f.cats.size;
    if (o.page) { $('[data-bar]').hidden = !(f.tools || used); $('[data-f="tools"]').setAttribute('aria-expanded', !$('[data-bar]').hidden); }
    $('[data-bar]').innerHTML = chip('when', f.when === 'day' ? dateSpan(f.day, f.to) : f.when === 'any' ? 'Date' : PICK_WHEN.find(w => w[0] === f.when)[1], f.when !== 'any') + chip('cat', f.cats.size > 1 ? `${f.cats.size} categories` : f.cats.size ? [...f.cats][0] || 'Not sorted' : 'Category', f.cats.size) + chip('size', f.size === 'any' ? 'Amount' : PICK_SIZE.find(s => s[0] === f.size)[1], f.size !== 'any') + (used ? '<button class="chip" data-f="clear">Clear</button>' : '');
    const c = (attr, k, label, on, d) => `<button class="chip" data-${attr}="${k}" aria-pressed="${!!on}"${d ? ` style="${dye(d)}"` : ''}><em></em>${label}</button>`;
    $('[data-open-filter]').innerHTML = !open ? '' : `<div class="mt12 pko">${open === 'when' ? `<div class="chips">${PICK_WHEN.map(([k, t]) => c('when', k, t, f.when === k)).join('')}</div>` : open === 'size' ? `<div class="chips">${PICK_SIZE.map(([k, t]) => c('size', k, t, f.size === k)).join('')}</div>` : `<div class="chips">${cats.map(k => c('cat', k, k || 'Not sorted', f.cats.has(k), k)).join('')}</div>`}</div>`;
  };
  const list = () => {
    const now = rows(), days = [...new Set(now.map(p => p.day))];
    if (o.page) { $('[data-hero]').innerHTML = o.page(now); Silk.soon(); }
    $('[data-days]').innerHTML = days.map(d => { const here = now.filter(p => p.day === d); const got = here.every(p => p.kind === 'received'), sum = (got ? '+' : '') + money(add(here.filter(p => got || p.kind === 'spent'))), cards = o.page || altBy(BY_ID.transactions, pickOf('transactions')).n === 2; return `${cards ? `<section class="card pday"><h2><b class="b">${pickDay(d)}</b><span class="tn">${sum}</span></h2>` : ui.sec(pickDay(d), sum)}${here.map(p => `<div data-pay="${p.id}">${ui.row({ still: 0, tile: ui.tile(p), title: esc(p.name), sub: o.sub ? o.sub(p) : `${p.category || 'Not sorted yet'} · ${p.time}`, end: signed(p), after: o.many ? `<span class="ck" role="img" aria-label="${ticked.has(p.id) ? 'Chosen' : 'Not chosen'}" aria-checked="${ticked.has(p.id)}">${icon('check')}</span>` : '' })}</div>`).join('')}${cards ? '</section>' : ''}`; }).join('') || '<div class="mid" style="padding:40px 0"><p class="say m">No matches</p><p class="p mt8">Try another search or clear the filters.</p></div>';
  };
  const chosen = () => all.filter(p => ticked.has(p.id));
  host.addEventListener('input', e => { if (e.target.type !== 'search') return; e.stopPropagation(); f.q = e.target.value.trim().toLowerCase(); list(); });
  host.addEventListener('click', e => {
    const b = e.target.closest('button'); if (!b) return; const d = b.dataset;
    if (d.f === 'tools') { f.tools = !f.tools; if (!f.tools) { f.when = f.size = 'any'; f.cats.clear(); } open = ''; }
    else if (d.f === 'clear') { f.when = f.size = 'any'; f.cats.clear(); open = ''; } else if (d.f) open = open === d.f ? '' : d.f;
    else if (d.when === 'day') { e.stopPropagation(); pickDate({ from: f.day, to: f.to, range: true }, (a, b) => { f.when = 'day'; f.day = a; f.to = b; open = ''; bar(); list(); }); return; }
    else if (d.when) { f.when = d.when; open = ''; } else if (d.size) { f.size = d.size; open = ''; }
    else if (d.cat != null) f.cats.has(d.cat) ? f.cats.delete(d.cat) : f.cats.add(d.cat);
    else if (b.closest('.seg')) f.kind = ['all', 'spent', 'received'][[...b.parentElement.children].indexOf(b)];
    else if (b.closest('[data-pay]')) {
      e.stopPropagation(); const id = b.closest('[data-pay]').dataset.pay, p = all.find(x => x.id === id);
      if (!o.many) return o.onPick?.(p);
      ticked.has(id) ? ticked.delete(id) : ticked.add(id); const mark = b.querySelector('.ck'); mark.setAttribute('aria-checked', ticked.has(id)); mark.setAttribute('aria-label', ticked.has(id) ? 'Chosen' : 'Not chosen');
      return o.onChange?.(chosen());
    } else return;
    e.stopPropagation(); bar(); list(); if (b.closest('.seg')) for (const x of b.parentElement.children) x.setAttribute('aria-pressed', x === b);
  });
  bar(); list(); o.onChange?.(chosen());
  return { picked: chosen, set(ids) { ticked.clear(); ids.forEach(i => ticked.add(i)); list(); o.onChange?.(chosen()); } };
}

/* ---------- group colours ---------- */
/** Every group has its own silk. A new group gets one at random that its neighbours do not have. */
const GROUP_SILKS = ['Transport', 'Shopping', 'Bills', 'Health', 'Entertainment', 'Subscriptions', 'Food', 'Personal'], GROUP_SILK = { flat: 'Subscriptions', goa: 'Transport', office: 'Bills' };
const randomSilk = (not = []) => { const taken = [...Object.values(GROUP_SILK), ...not], free = GROUP_SILKS.filter(s => !taken.includes(s)), from = free.length ? free : GROUP_SILKS; return from[Math.floor(Math.random() * from.length)]; };

/* ---------- photos ---------- */
/** Pictures of groups. Real files from the owner's computer replace them until the page is reloaded. */
const PHOTOS_AT = new URL('photos/', document.currentScript.src).href, GROUP_PHOTOS = { goa: PHOTOS_AT + 'goa.jpg', flat: PHOTOS_AT + 'flat.jpg' };
/** Opens the file chooser. done(urls). many: allow several. */
function choosePhotos(done, many) {
  const i = document.createElement('input'); i.type = 'file'; i.accept = 'image/*'; i.multiple = !!many;
  i.onchange = () => { const urls = [...i.files].map(f => URL.createObjectURL(f)); if (urls.length) done(urls); };
  i.click();
}
/** A photo that fills its parent, darkened at the foot so page-coloured words stay readable. Words on it: class "onphoto". */
ui.photo = (url, alt = '') => `<span class="ph"><img src="${esc(url)}" alt="${esc(alt)}"></span>`;
