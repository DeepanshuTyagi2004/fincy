const $ = (s, from = document) => from.querySelector(s), $$ = (s, from = document) => [...from.querySelectorAll(s)];
const root = document.documentElement, still = matchMedia('(prefers-reduced-motion: reduce)').matches;
const state = { mode: 'spent', picked: null, hide: false, ask: 0 };
const WEEKDAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const weekday = day => WEEKDAYS[(FIRST_WEEKDAY + day - 1) % 7];
const sum = rows => rows.reduce((t, p) => t + p.amount, 0);
const on = (kind, day) => PAYMENTS.filter(p => p.kind === kind && (day == null || p.day === day));
const count = n => `${n} ${n === 1 ? 'payment' : 'payments'}`;
const safe = text => text.replace(/[&<>"]/g, c => `&#${c.charCodeAt(0)};`);

function money(paise, { exact = false } = {}) {
  if (state.hide) return '₹••••';
  const part = String(paise % 100).padStart(2, '0');
  return '₹' + Math.floor(paise / 100).toLocaleString('en-IN') + (exact ? `<small>.${part}</small>` : paise % 100 ? '.' + part : '');
}
const signed = p => (p.kind === 'spent' ? '−' : '+') + money(p.amount);
const tile = p => p.logo
  ? `<span class="tile ${p.logo.endsWith('.svg') ? 'fit' : 'edge'}"><img src="${LOGOS}${p.logo}" alt=""></span>`
  : `<span class="tile" aria-hidden="true">${p.name[0]}</span>`;
const row = p => `<button class="row" data-pay="${p.id}">${tile(p)}<em>${safe(p.name)}</em><small>${p.category || 'Not sorted yet'} · ${p.time}</small><strong>${signed(p)}</strong></button>`;

/* ---------- the month ---------- */
let shown = 0, ticket = 0;
function countTo(value) {
  const mine = ++ticket, from = shown, began = performance.now(), length = still ? 0 : 420;
  const tick = now => {
    if (mine !== ticket) return;
    const k = length ? Math.min(1, (now - began) / length) : 1;
    shown = Math.round(from + (value - from) * (1 - (1 - k) ** 4));
    $('#total').innerHTML = money(shown, { exact: true });
    if (k < 1) requestAnimationFrame(tick);
  };
  tick(performance.now());
}
function paintMonth() {
  const { mode, picked } = state, rows = on(mode, picked), total = sum(rows), says = $('#says');
  $$('[data-mode]').forEach(b => b.setAttribute('aria-pressed', b.dataset.mode === mode));
  countTo(total);
  const change = Math.round((total / NOVEMBER_SO_FAR - 1) * 100);
  says.className = picked && rows.length ? 'go' : '';
  says.textContent = picked
    ? (rows.length ? `${count(rows.length)} on ${weekday(picked)} ${picked} Dec` : `Nothing on ${weekday(picked)} ${picked} Dec`)
    : mode === 'spent' ? `${Math.abs(change)}% ${change < 0 ? 'less' : 'more'} than this time in November` : `${count(rows.length)} in December so far`;
  $('#whole').hidden = !picked;
  const mark = picked ?? TODAY, w = $('#wave');
  $('#axis').innerHTML = [1, 8, 15, 23, 31].filter(d => Math.abs(d - mark) > 2).map(d => `<span style="left:${month.xOf(d)}px">${d}</span>`).join('')
    + `<span class="on" style="left:${Math.max(24, month.xOf(mark))}px">${picked ? mark : 'Today'}</span>`;
  w.setAttribute('aria-valuenow', mark);
  w.setAttribute('aria-valuetext', picked ? says.textContent : 'Whole month');
  month.set({ mode, picked });
}
const month = wave($('#wave'), day => { if (day !== state.picked) { state.picked = day; navigator.vibrate?.(4); paintMonth(); } });
$$('[data-mode]').forEach(b => b.onclick = () => { state.mode = b.dataset.mode; state.picked = null; paintMonth(); });
$('#whole').onclick = () => { state.picked = null; paintMonth(); };
$('#says').onclick = () => state.picked ? openDay(state.picked) : openSheet('search');

/* ---------- payments by day ---------- */
function paintDays() {
  $('#days').innerHTML = [[TODAY, 'Today'], [TODAY - 1, 'Yesterday']].map(([day, name]) =>
    `<section class="day"><h2>${name}<span>${money(sum(on('spent', day)))}</span></h2>${on('spent', day).reverse().map(row).join('')}</section>`).join('');
  $$('[data-money]').forEach(e => { e.innerHTML = money(+e.dataset.money); });
}

/* ---------- the one card that asks ---------- */
const find = (day, name) => PAYMENTS.find(p => p.day === day && p.name === name);
const sortAsk = (p, guess, why, picks) => ({ dye: guess, who: p.name, when: `${p.day === TODAY - 1 ? 'Yesterday' : weekday(p.day) + ' ' + p.day + ' Dec'}, ${p.time}`, title: () => `${money(p.amount)} for ${guess.toLowerCase()}?`,
  why, yes: `Yes, ${guess.toLowerCase()}`, no: 'Change', picks, split: true, undo: () => { p.category = ''; },
  done: c => { p.category = c || guess; return `${p.name} sorted as ${p.category.toLowerCase()}`; } });
const ASKS = [
  sortAsk(find(22, 'Ramesh Kumar'), 'Groceries', 'You sorted your last 4 payments to Ramesh this way.', ['Groceries', 'Food', 'Personal', 'Bills', 'Health', 'Shopping']),
  sortAsk(find(22, 'Imran Khan'), 'Transport', 'Evening payments of this size are usually an auto ride home.', ['Transport', 'Food', 'Personal', 'Groceries', 'Shopping', 'Bills']),
  { dye: 'Linked', who: 'Riya Shah', when: '9 Dec', title: () => `Riya sent ${money(200000)}, you sent ${money(140000)} back`, why: () => `Count these as one? Only the ${money(60000)} difference would show.`, long: true, yes: 'Count as one', no: 'Keep apart', done: () => 'Counted as one', kept: 'Kept apart' },
  { dye: 'Balance', who: 'slice account', when: '20 to 21 Dec', title: () => `${money(48000)} came in without a message`, why: 'Your balance went up between two bank messages, with no payment to explain it.', long: true, yes: 'Add it', no: 'Not now', done: () => 'Added as received', kept: 'Left out' },
];
const card = $('#ask'), sheen = silk($('#silk'));
function paintAsk() {
  const a = ASKS[state.ask], left = ASKS.length - state.ask;
  $('#asks').classList.toggle('done', !a);
  $('#asks').style.height = a ? '' : '0px';
  $('#asks').inert = !a;
  if (!a) return;
  sheen.dye(PIGMENT[a.dye]);
  $('.peek').style.opacity = left > 1 ? 1 : 0;
  $('#askBody').innerHTML = `<div class="who"><span>${a.who}</span><span class="left">${left} to answer</span></div>
    <h2 class="${a.long ? 'long' : ''}">${a.title()}</h2><p>${a.when}. ${typeof a.why === 'function' ? a.why() : a.why}</p>
    <div class="do"><button class="pill full" data-yes>${a.yes}</button><button class="pill" data-no>${a.no}</button>${a.split ? '<button class="pill" data-split>Split</button>' : ''}</div>`;
  $('[data-yes]', card).onclick = () => answer(1);
  $('[data-no]', card).onclick = () => a.picks ? paintPicks(a) : answer(-1, a.kept);
  if (a.split) $('[data-split]', card).onclick = () => say('Splitting comes with the next screens');
}
function paintPicks(a) {
  $('#askBody').innerHTML = `<div class="who"><span>${a.who}</span><span class="left">${a.when}</span></div><h2 class="long">What was it for?</h2>
    <div class="chips">${a.picks.map(c => `<button class="pill">${c}</button>`).join('')}</div><div class="do"><button class="pill" data-back>Back</button></div>`;
  $$('.chips button', card).forEach(b => b.onclick = () => answer(1, null, b.textContent));
  $('[data-back]', card).onclick = paintAsk;
}
const move = (x, how = '') => { card.style.transition = still ? 'none' : how; card.style.transform = x ? `translateX(${x}px) rotate(${x / 60}deg)` : ''; };
let busy = false;
function answer(way, message, choice) {
  if (busy) return;
  busy = true;
  const a = ASKS[state.ask];
  const text = way > 0 ? a.done(choice) : message;
  $('.behind b').style.opacity = $('.behind i').style.opacity = 0;
  move(way * 480, 'transform .3s cubic-bezier(.5,0,.8,.4)');
  setTimeout(() => {
    const later = way < 0 && !message; // a swipe left only moves it to the end
    if (later) ASKS.push(ASKS.splice(state.ask, 1)[0]); else state.ask++;
    paintAsk(); paintDays();
    card.style.transition = 'none'; card.style.transform = 'translateY(9px) scale(.93)';
    card.offsetWidth; move(0, 'transform .45s cubic-bezier(.2,.9,.2,1)');
    busy = false;
    say(later ? 'Left for later' : text, later ? null : () => { state.ask--; a.undo?.(); paintAsk(); paintDays(); });
  }, still ? 0 : 260);
}
let drag = null;
card.addEventListener('pointerdown', e => { if (!busy) drag = { x: e.clientX, y: e.clientY, by: 0, live: false, id: e.pointerId }; });
card.addEventListener('pointermove', e => {
  if (!drag) return;
  const x = e.clientX - drag.x;
  if (!drag.live && Math.abs(x) > 8 && Math.abs(x) > Math.abs(e.clientY - drag.y)) { drag.live = true; card.setPointerCapture(drag.id); }
  if (!drag.live) return;
  drag.by = x; move(x);
  $('.behind b').style.opacity = Math.min(1, Math.max(0, x / 90)); $('.behind i').style.opacity = Math.min(1, Math.max(0, -x / 90));
  $('.peek').style.opacity = 0;
});
const drop = () => {
  if (!drag) return;
  const { by, live } = drag; drag = null;
  if (!live) return;
  if (Math.abs(by) > 100) return answer(Math.sign(by));
  move(0, 'transform .4s cubic-bezier(.2,.9,.2,1)');
  $('.behind b').style.opacity = $('.behind i').style.opacity = 0; $('.peek').style.opacity = ASKS.length - state.ask > 1 ? 1 : 0;
};
card.addEventListener('pointerup', drop); card.addEventListener('pointercancel', drop);

/* ---------- sheets ---------- */
let opener = null, closing = 0;
function showSheet(title, html, tall) {
  clearTimeout(closing); $('#note').classList.remove('on');
  if ($('#sheet').hidden) opener = document.activeElement;
  const s = $('#sheet');
  s.className = 'sheet' + (tall ? ' tall' : ''); s.style.transform = '';
  $('#sheetTitle').textContent = title; $('#inside').innerHTML = html; $('#inside').scrollTop = 0;
  s.hidden = $('#scrim').hidden = false; $('main').inert = $('nav').inert = true; s.focus({ preventScroll: true });
}
function closeSheet() {
  if ($('#sheet').hidden) return;
  $('#sheet').classList.add('gone'); $('#scrim').hidden = true; $('main').inert = $('nav').inert = false;
  closing = setTimeout(() => { $('#sheet').hidden = true; }, still ? 0 : 260);
  opener?.focus({ preventScroll: true });
}
const openDay = day => {
  const rows = [...on('received', day), ...on('spent', day)];
  showSheet(`${weekday(day)} ${day} December`, `<p class="big">${money(sum(on('spent', day)), { exact: true })}</p>${rows.map(row).join('') || '<p class="none">No payments this day.</p>'}`);
};
function openPayment(id) {
  const p = PAYMENTS.find(x => x.id === id);
  showSheet(p.name, `<p class="big">${p.kind === 'spent' ? '−' : '+'}${money(p.amount, { exact: true })}</p>
    <div class="fact"><span>When</span><span>${weekday(p.day)} ${p.day} Dec, ${p.time}</span></div>
    <button class="fact" id="recat"><span>Category</span><span>${p.category || 'Not sorted yet'}<u>Change</u></span></button>
    <div class="fact"><span>Paid with</span><span>UPI, HDFC Bank ••4821</span></div>
    <div class="fact"><span>Read from</span><span>Bank SMS</span></div>
    <div class="two"><button class="pill full" data-soon="Splitting">Split</button><button class="pill" data-soon="Notes">Add a note</button></div>`);
  $('#recat').onclick = () => {
    showSheet('What was it for?', `<div class="chips">${CATEGORIES.map(c => `<button class="pill ${c === p.category ? 'full' : ''}">${c}</button>`).join('')}</div>`);
    $$('.chips button', $('#inside')).forEach(b => b.onclick = () => { p.category = b.textContent; paintDays(); openPayment(id); });
  };
}
const SHEETS = {
  profile() {
    showSheet('Aarav', `<div class="fact"><span>Theme</span><span class="switch">${['black', 'white'].map(t => `<button data-theme-to="${t}" aria-pressed="${root.dataset.theme === t}">${t === 'black' ? 'Black' : 'White'}</button>`).join('')}</span></div>
      <div class="fact"><span>Amounts</span><span class="switch"><button data-hide="" aria-pressed="${!state.hide}">Show</button><button data-hide="1" aria-pressed="${state.hide}">Hide</button></span></div>`);
    $$('[data-theme-to]').forEach(b => b.onclick = () => { root.dataset.theme = b.dataset.themeTo; sheen.tint(b.dataset.themeTo === 'white'); month.wake(); SHEETS.profile(); });
    $$('[data-hide]').forEach(b => b.onclick = () => { state.hide = !!b.dataset.hide; paintMonth(); paintDays(); paintAsk(); SHEETS.profile(); });
  },
  search() {
    showSheet('Payments', '<input class="find" placeholder="Name or category" aria-label="Search payments"><div id="found"></div>', true);
    const list = () => {
      const q = $('.find').value.trim().toLowerCase();
      const rows = PAYMENTS.filter(p => (p.name + ' ' + p.category).toLowerCase().includes(q));
      const days = [...new Set(rows.map(p => p.day))].sort((a, b) => b - a);
      $('#found').innerHTML = days.map(d => `<section class="day" style="margin-top:20px"><h2>${d === TODAY ? 'Today' : `${weekday(d)} ${d} Dec`}</h2>${rows.filter(p => p.day === d).reverse().map(row).join('')}</section>`).join('')
        || '<p class="none">Nothing matches. Try a shop, a person or a category.</p>';
    };
    $('.find').oninput = list; list(); $('.find').focus({ preventScroll: true });
  },
  inbox() {
    $('#unread').hidden = true; $('[data-open=inbox]').setAttribute('aria-label', 'Inbox');
    showSheet('Inbox', `<div class="item">Karan added you to Goa trip<small>Today, 4:10 pm</small></div><div class="item">Netflix renews in 3 days, ${money(64900)}<small>Today, 9:00 am</small></div><div class="item">Cult.fit was charged again after a month off<small>15 Dec</small></div>`);
  },
  owed() {
    showSheet('Owed to you', `<p class="big">${money(215000, { exact: true })}</p>` + [['Riya Shah', 110000], ['Karan Mehta', 64000], ['Neha Jain', 41000]].map(([n, a]) => `<div class="fact"><span style="color:var(--ink)">${n}</span><span>${money(a)}</span></div>`).join('') + '<div class="two"><button class="pill full" data-soon="Splits">Open Splits</button></div>');
  },
  add() {
    showSheet('New', '<button class="item" data-soon="Adding a payment">Add a payment<small>Cash, or anything Fincy could not see</small></button><button class="item" data-soon="Splitting">Split a payment<small>With a group or a few people</small></button>');
  },
  calendar() {
    const top = Math.max(...Array.from({ length: TODAY }, (_, i) => sum(on('spent', i + 1))));
    const cells = Array.from({ length: DAYS }, (_, i) => {
      const d = i + 1, t = sum(on('spent', d));
      const dye = PIGMENT[on('spent', d).sort((a, b) => b.amount - a.amount)[0]?.category] || ['var(--ink)', 'var(--ink)'];
      const short = t >= 100000 ? (t / 100000).toFixed(1).replace('.0', '') + 'k' : Math.round(t / 100);
      return `<button data-day="${d}" ${d > TODAY ? 'disabled' : ''} class="${d === TODAY ? 'now' : ''}" aria-label="${weekday(d)} ${d} December">${d}${t ? `<small>${state.hide ? '••' : short}</small><i style="width:${8 + 28 * Math.sqrt(t / top)}px;background:light-dark(${dye})"></i>` : ''}</button>`;
    });
    showSheet('December', `<div class="month">${WEEKDAYS.map(w => `<span>${w}</span>`).join('')}${'<b></b>'.repeat(FIRST_WEEKDAY)}${cells.join('')}</div>`);
  },
};
const openSheet = name => SHEETS[name]();
document.addEventListener('click', e => {
  const hit = s => e.target.closest(s);
  if (hit('[data-open]')) openSheet(hit('[data-open]').dataset.open);
  else if (hit('[data-pay]')) openPayment(hit('[data-pay]').dataset.pay);
  else if (hit('[data-day]')) openDay(+hit('[data-day]').dataset.day);
  else if (hit('[data-close]') || e.target.id === 'scrim') closeSheet();
  else if (hit('[data-soon]')) say(`${hit('[data-soon]').dataset.soon} comes with the next screens`);
  else if (hit('[data-tab]') && !hit('[aria-current]')) say(`${hit('[data-tab]').dataset.tab} comes after you pick this look`);
  else if (hit('[data-tab]')) $('main').scrollTo({ top: 0, behavior: still ? 'auto' : 'smooth' });
});
addEventListener('keydown', e => {
  if (e.key === 'Escape') closeSheet();
  if (e.key !== 'Tab' || $('#sheet').hidden) return;
  const all = $$('button, input', $('#sheet')), last = all.at(-1);
  if (e.shiftKey && [all[0], $('#sheet')].includes(document.activeElement)) { e.preventDefault(); last.focus(); }
  else if (!e.shiftKey && document.activeElement === last) { e.preventDefault(); all[0].focus(); }
});
{ // Drag the handle down to close.
  const grab = $('.grab'), sheet = $('#sheet'); let from = null;
  grab.addEventListener('pointerdown', e => { if (!e.target.closest('button')) { from = e.clientY; grab.setPointerCapture(e.pointerId); } });
  grab.addEventListener('pointermove', e => { if (from !== null) { sheet.style.transition = 'none'; sheet.style.transform = `translateY(${Math.max(0, e.clientY - from)}px)`; } });
  const end = e => { if (from === null) return; const by = e.clientY - from; from = null; sheet.style.transition = 'transform .25s'; by > 110 ? closeSheet() : (sheet.style.transform = ''); };
  grab.addEventListener('pointerup', end); grab.addEventListener('pointercancel', end);
}

let quiet = 0;
function say(text, undo) {
  const n = $('#note');
  n.textContent = text;
  if (undo) { const b = document.createElement('button'); b.textContent = 'Undo'; b.onclick = () => { undo(); n.classList.remove('on'); }; n.append(b); }
  n.classList.add('on'); clearTimeout(quiet); quiet = setTimeout(() => n.classList.remove('on'), undo ? 4500 : 2200);
}

sheen.tint(root.dataset.theme === 'white');
paintMonth(); paintDays(); paintAsk();
addEventListener('resize', paintMonth);
