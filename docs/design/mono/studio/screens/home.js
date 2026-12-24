// Home and everything that belongs to it.
const latest = () => [[TODAY, 'Today'], [TODAY - 1, 'Yesterday']];
const homeTop = () => `<header class="fx"><button class="fx g12 b" style="min-height:48px;margin-right:auto" data-go="profile">${ui.tile({ name: 'Aarav' }, 'face ink')}<span>Aarav</span></button>${ui.ib('search', 'Search payments', { go: 'transactions' })}${ui.ib('bell', 'Inbox, 2 new', { go: 'inbox', badge: 2 })}</header>`;
const QUESTIONS = [
  { cat: 'Groceries', who: 'Ramesh Kumar', title: () => `${money(64000)} for groceries?`, body: 'Yesterday, 9:42 pm. You sorted your last 4 payments to Ramesh this way.', yes: 'Yes, groceries', change: 1, done: 'Ramesh Kumar sorted as groceries' },
  { cat: 'Transport', who: 'Imran Khan', title: () => `${money(35000)} for transport?`, body: 'Yesterday, 6:12 pm. Evening payments of this size are usually an auto ride home.', yes: 'Yes, transport', change: 1, done: 'Imran Khan sorted as transport' },
  { cat: 'Linked', who: 'Riya Shah', title: () => `Riya sent ${money(200000)}, you sent ${money(140000)} back`, body: '9 Dec. Count these as one? Only the difference would show.', yes: 'Count as one', no: 'Keep apart', go: 'linked-group', done: 'Counted as one' },
  { cat: 'Balance', who: 'slice account', title: () => `${money(48000)} came in without a message`, body: '20 to 21 Dec. Your balance went up between two bank messages.', yes: 'Add it', no: 'Not now', done: 'Added as received' },
];
let asked = 0; // How many the user has answered in this visit.
const askInner = (q, left, size = 40) => `<div class="fx bt"><b class="b">${q.who}</b><button class="tag" data-go="just-paid">${left} to answer</button></div>
  <h2 class="say grow" style="font-size:${q.change ? size : 32}px;padding-top:36px">${q.title()}</h2><p class="p mt8">${q.body}</p>
  <div class="fx g8 mt16">${ui.btn(q.yes, { kind: 'full', flex: 1, small: 1, cls: 'yes' })}${q.change ? ui.btn('Change', { small: 1, open: 'category-sheet' }) + ui.btn('Split', { small: 1, open: 'split-who' }) : ui.btn(q.no, { small: 1, cls: 'yes' })}</div>`;
/** The stack of questions. Put <div data-asks></div> on the page and call this in mount(). */
function askStack(el, { say }, size) {
  const spot = el.querySelector('[data-asks]');
  const paint = () => {
    const q = QUESTIONS[asked];
    spot.innerHTML = q ? `<div style="position:relative;margin:0 -8px;padding-bottom:9px">${asked < 3 ? '<div style="position:absolute;inset:auto 14px 0;height:60px;border-radius:0 0 var(--r-card) var(--r-card);background:var(--faint)"></div>' : ''}<div class="mv" style="touch-action:pan-y">${ui.ask(askColour(q.who, q.cat), askInner(q, 4 - asked, size), 'min-height:296px')}</div></div>` : '';
    if (!q) return;
    const card = spot.querySelector('.mv');
    const leave = way => { card.style.transition = 'transform .28s ease-in'; card.style.transform = `translateX(${way * 480}px)`; const was = asked; setTimeout(() => { asked++; paint(); say(way > 0 ? q.done : 'Left for later', { label: 'Undo', run() { asked = was; paint(); } }); }, STILL ? 0 : 240); };
    for (const b of spot.querySelectorAll('.yes')) b.onclick = () => leave(b.classList.contains('full') ? 1 : -1);
    let from = null;
    card.onpointerdown = e => { if (!e.target.closest('button')) { from = e.clientX; card.setPointerCapture(e.pointerId); } };
    card.onpointermove = e => { if (from !== null) { const x = e.clientX - from; card.style.transition = 'none'; card.style.transform = `translateX(${x}px) rotate(${x / 60}deg)`; } };
    card.onpointerup = card.onpointercancel = e => { if (from === null) return; const x = e.clientX - from; from = null; if (Math.abs(x) > 90) return leave(Math.sign(x)); card.style.transition = 'transform .3s'; card.style.transform = ''; };
    Silk.soon();
  };
  paint();
}
/** Wires a wave, the big number and the line of words under it. */
function monthWave(el) {
  const c = el.querySelector('canvas[data-wave]'), total = el.querySelector('[data-total]'), says = el.querySelector('[data-says]'), axis = el.querySelector('[data-axis]');
  let mode = 'spent';
  const x = d => 20 + (d - .5) * (c.clientWidth - 40) / DAYS;
  const paint = day => {
    const rows = (mode === 'spent' ? spentRows : gotRows).filter(p => !day || p.day === day);
    total.innerHTML = money(add(rows), { exact: true });
    says.innerHTML = day ? `<button class="go" data-open="day-sheet" style="color:var(--ink)">${rows.length} ${rows.length === 1 ? 'payment' : 'payments'} on ${dayName(day)} ${day} Dec</button><button class="go whole" style="color:var(--ink)">Whole month</button>` : `<span>${mode === 'spent' ? '12% less than this time in November' : `${rows.length} payments in December so far`}</span>`;
    says.querySelector('.whole')?.addEventListener('click', () => { c.setMode(mode); paint(); });
    if (axis) axis.innerHTML = [1, 8, 15, 23, 31].filter(d => Math.abs(d - (day || TODAY)) > 2).map(d => `<span style="position:absolute;translate:-50% 0;left:${x(d)}px">${d}</span>`).join('') + `<b style="position:absolute;translate:-50% 0;left:${Math.max(26, x(day || TODAY))}px;color:var(--ink)">${day || 'Today'}</b>`;
  };
  c.addEventListener('day', e => paint(e.detail));
  el.querySelectorAll('[data-mode]').forEach(b => b.onclick = () => { mode = b.dataset.mode; c.setMode(mode); paint(); });
  paint();
}
const saysLine = '<div data-says class="fx bt soft" style="font-size:15px;min-height:44px"></div>', axisLine = '<div data-axis class="bleed s tn" style="position:relative;height:20px;margin-top:4px"></div>';
const modes = () => `<div class="fx"><div class="tabs f1" role="group" style="border:0"><button data-mode="spent" aria-pressed="true">Spent</button><button data-mode="received" aria-pressed="false">Received</button></div>${ui.ib('calendar', 'Open the calendar', { go: 'calendar', cls: 'cal' })}</div>`;
const owedLine = () => `<button class="fx" style="width:100%;min-height:72px;margin-top:24px;border-block:1px solid var(--line)" data-go="splits"><span class="f1">Owed to you</span>${ui.faces(['riya', 'karan', 'neha'])}<b class="b tn" style="margin-left:12px">${money(215000)}</b></button>`;

screen('home', {
  title: 'Home', group: 'Home', tab: 'Home',
  alts: [
    { name: 'Wave', note: 'The first prototype: the month as a wave, then one card that asks.',
      html: () => `${homeTop()}<div class="mt8">${modes()}</div><p class="num n74 mt4" data-total></p>${saysLine}${ui.wave()}${axisLine}<div class="mt24" data-asks></div>${owedLine()}
        ${latest().map(([d, n]) => ui.sec(n, money(dayTotal(d))) + spentRows.filter(p => p.day === d).reverse().map(ui.pay).join('')).join('')}<div class="mt24">${ui.btn('All payments', { wide: 1, go: 'transactions' })}</div>`,
      mount(el, c) { monthWave(el); askStack(el, c); } },
    { name: 'Silk', note: 'Your month sits on moving colour. Questions slide sideways.',
      css: `.hero { margin: 8px -12px 0; height: 392px; border-radius: var(--r-card); position: relative; overflow: hidden; color: #140a04; --ink: #140a04; --soft: #140a04; --line: #140a0444; --faint: #140a0466; } .hero > canvas.silk { position: absolute; inset: 0; } .hero > div { position: absolute; inset: 0; padding: 14px 20px 20px; display: flex; flex-direction: column; } .hero [data-wave] { color: #140a04; } .x > div { width: 318px; } .list { margin-inline: -12px; padding: 6px 16px; }`,
      html: () => `${homeTop()}<div class="hero" style="${ui.dye('Groceries')}background:var(--dye2)">${ui.silk('Groceries')}<div>${modes()}<p class="num n74 mt4" data-total></p>${saysLine}<div class="grow">${ui.wave({ h: 120 })}</div>${axisLine}</div></div>
        ${ui.sec('Four things to answer', { label: 'All', go: 'just-paid' })}<div class="x mt8">${QUESTIONS.map(q => `<div>${ui.ask(askColour(q.who, q.cat), `<b class="b">${q.who}</b><h2 class="say m grow" style="padding-top:30px">${q.title()}</h2><div class="fx g8 mt16">${ui.btn(q.yes, { kind: 'full', small: 1, flex: 1, say: q.done })}${q.change ? ui.btn('Change', { small: 1, open: 'category-sheet' }) : ui.btn(q.no, { small: 1, say: 'Left as it is' })}</div>`, 'height:212px')}</div>`).join('')}</div>
        ${ui.sec('Today', money(dayTotal(TODAY)))}<div class="card list">${spentRows.filter(p => p.day === TODAY).reverse().map(ui.pay).join('')}</div>${owedLine()}<div class="mt24">${ui.btn('All payments', { wide: 1, go: 'transactions' })}</div>`,
      mount(el) { monthWave(el); el.querySelector('.hero').onclick = null; } },
    { name: 'Index', note: 'Dense and exact: where the money went, line by line, before anything else.',
      css: `.share { display: flex; height: 44px; gap: 2px; } .share i { background: var(--dye); min-width: 3px; } .ln { display: grid; grid-template-columns: 10px 1fr auto 44px; gap: 12px; align-items: center; width: 100%; min-height: 44px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln i { width: 10px; height: 10px; background: var(--dye); } .ln span:last-child { text-align: right; } .q { display: flex; align-items: center; gap: 12px; min-height: 60px; border-bottom: 1px solid var(--line); } .top2 { display: grid; grid-template-columns: 1fr auto; align-items: end; }`,
      html: () => `${homeTop()}<div class="top2 mt16"><div><p class="s">December, spent</p><p class="mt8">${ui.num(SPENT, 'n44', { exact: true })}</p></div><button class="end s" style="min-height:44px" data-go="calendar">12% less<br>than November</button></div>
        <div class="share mt16" role="img" aria-label="Share of each category">${BY_CATEGORY.map(c => `<i style="${ui.dye(c.category)}flex:${c.share}"></i>`).join('')}</div>
        <div class="mt8">${BY_CATEGORY.slice(0, 6).map(c => `<button class="ln tn" style="${ui.dye(c.category)}" data-go="category-breakdown"><i></i><span>${c.category || 'Not sorted'}</span><b class="b">${money(Math.round(c.amount / 100) * 100)}</b><span class="soft">${Math.round(c.share * 100)}%</span></button>`).join('')}</div>
        ${ui.sec('To answer', { label: 'All 4', go: 'just-paid' })}${QUESTIONS.slice(0, 2).map(q => `<div class="q"><span class="f1"><b class="b">${q.who}</b><br><span class="s">${q.title()}</span></span>${ui.btn('Yes', { kind: 'full', small: 1, say: q.done })}${ui.btn('Change', { small: 1, open: 'category-sheet' })}</div>`).join('')}
        ${ui.sec('Today', money(dayTotal(TODAY)))}${spentRows.filter(p => p.day === TODAY).reverse().map(ui.pay).join('')}${ui.row({ tile: ui.tile({ icon: 'users' }), title: 'Owed to you', sub: 'Riya, Karan and Neha', end: money(215000), go: 'splits' })}` },
    { name: 'Stage', note: 'One thing at a time. Swipe up: the month, the question, the day.', cls: 'full',
      css: `height: 100%; scroll-snap-type: y mandatory; > section { height: 100%; scroll-snap-align: start; padding: 54px 20px 116px; display: flex; flex-direction: column; } .more { align-self: center; color: var(--soft); font-size: 13px; display: grid; justify-items: center; gap: 2px; } [data-says] { justify-content: center; gap: 20px; }`,
      html: () => `<section>${homeTop()}<div style="margin:auto 0;text-align:center"><p class="soft">Spent in December</p><p class="num mt12" style="font-size:80px" data-total></p>${saysLine}<div class="mt24">${ui.wave({ h: 210 })}</div></div><p class="more">4 questions${ui.icon('down', 1)}</p></section>
        <section><div style="margin:auto 0" data-asks></div><p class="more">Today${ui.icon('down', 1)}</p></section>
        <section><p class="soft mt16">Today</p><p class="mt8">${ui.num(dayTotal(TODAY), 'n74')}</p><div class="grow">${spentRows.filter(p => p.day === TODAY).reverse().map(ui.pay).join('')}<div class="mt16">${ui.btn('All payments', { wide: 1, go: 'transactions' })}</div></div></section>`,
      mount(el, c) { monthWave(el); askStack(el, c, 52); } },
  ],
});
