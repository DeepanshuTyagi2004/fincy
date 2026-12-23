// payments: the list of payments, one payment, its categories, adding by hand and statement import.

/* ---------- data ---------- */
const payZ = spentRows.find(p => p.name === 'Zomato' && p.day === 12);
const payZAll = spentRows.filter(p => p.name === 'Zomato').sort((a, b) => a.day - b.day);
const payR = spentRows.find(p => p.name === 'Ramesh Kumar');
const paySal = gotRows.find(p => p.category === 'Salary');
const payBill = { name: 'ICICI card bill', amount: 1248000, day: 21, time: '10:14 am' };
const paySum = rows => rows.reduce((t, p) => t + p.amount, 0);
const payDate = d => `${dayName(d)} ${d} Dec`;
const payDayName = d => d === TODAY ? 'Today' : d === TODAY - 1 ? 'Yesterday' : payDate(d);
const payMins = p => { const [h, m] = p.time.split(/[: ]/); return (h % 12 + (p.time.endsWith('pm') ? 12 : 0)) * 60 + +m; };
const payAll = [...PAYMENTS].sort((a, b) => b.day - a.day || payMins(b) - payMins(a));
const payDays = rows => [...new Set(rows.map(p => p.day))];
const payN = (n, w = 'payment') => `${n} ${w}${n === 1 ? '' : 's'}`;
const payCustom = [{ name: 'Gifts', icon: 'gift', dye: 'Shopping' }, { name: 'Pets', icon: 'heart', dye: 'Groceries' }];
const payCats = CATEGORIES.map(c => ({ name: c, icon: CATEGORY_ICONS[c], dye: c })).concat(payCustom);
const payKinds = [
  { name: 'Salary', icon: 'wallet', dye: 'Balance', counts: true, why: 'Pay from work' },
  { name: 'Refund', icon: 'refresh', dye: 'Transport', counts: true, why: 'Money back from a shop' },
  { name: 'Gift', icon: 'gift', dye: 'Shopping', counts: true, why: 'Given to you' },
  { name: 'From friends and family', icon: 'users', dye: 'Personal', counts: true, why: 'Someone you know paid you' },
  { name: 'Interest', icon: 'bank', dye: 'Bills', counts: true, why: 'From a bank or a deposit' },
  { name: 'Borrowed', icon: 'swap', dye: 'Rent', counts: false, why: 'You will pay it back' },
  { name: 'Own transfer', icon: 'repeat', dye: 'Subscriptions', counts: false, why: 'From your own account' },
];
const payCatTile = (c, cls = '') => ui.tile({ icon: c.icon, dye: c.dye }, cls);
const paySorted = c => `Sorted as ${c.toLowerCase()}`;

/* ---------- only some payments ---------- */
// The filter belongs to one visit of All transactions. It is stamped on the phone's trail, so redraws, sheets and
// going into a payment and back keep it, while opening the list any other way (a new trail) shows everything.
let payNext = null, payLive = null;
/** Opens All transactions with only these payments, under a chip "label ×" that clears the filter. */
function showPayments(label, rows) { payNext = { label, ids: new Set(rows.map(p => p.id)) }; go('transactions'); }
const payOnly = () => (typeof trail === 'undefined' ? null : trail.payOnly || null);
const payShown = () => { const only = payOnly(); return only ? payAll.filter(p => only.ids.has(p.id)) : payAll; };
/** Called once at each draw of the list. */
function payArrive() { if (payNext) { trail.payOnly = payNext; payNext = null; } if (typeof trail !== 'undefined') payLive = trail.payOnly || null; }
if (document.getElementById('stage')) {
  new MutationObserver(() => { if (!payLive || trail.at(-1) === 'transactions') return; if (trail.includes('transactions')) trail.payOnly = payLive; else payLive = null; }).observe(document.getElementById('stage'), { childList: true });
  // A link to the list from further in also means all of it.
  document.addEventListener('click', e => { if (e.target.closest?.('[data-go="transactions"]')) { payLive = null; if (typeof trail !== 'undefined') delete trail.payOnly; } }, true);
}
const payOnlyChip = () => { const only = payOnly(); return only ? `<div class="mt8" style="flex:none;display:flex;margin-bottom:6px"><button class="chip" data-only-clear aria-label="Clear filter ${esc(only.label)}" style="max-width:100%;min-width:0"><span style="overflow:hidden;text-overflow:ellipsis">${esc(only.label)}</span>${icon('close', 1)}</button></div>` : ''; };
function payOnlyClear(el) { const b = el.querySelector('[data-only-clear]'); if (b) b.onclick = () => { payLive = null; delete trail.payOnly; draw(); el.ownerDocument.querySelector('#stage .screen').scrollTop = 0; }; }
const payTotal = (rows, kind = 'spent') => paySum(rows.filter(p => p.kind === kind));

/** A day's money: what was spent, or what came in on a day with nothing else. */
const payDayMoney = rows => (rows.length && rows.every(p => p.kind === 'received') ? `+${money(paySum(rows))}` : money(payTotal(rows)));

/* ---------- shared behaviour ---------- */
/** Search box and Spent / Received over [data-p] rows inside [data-grp] groups. */
function payList(el) {
  payOnlyClear(el);
  const box = el.querySelector('input[type=search]');
  let kind = 'all';
  const paint = () => {
    const q = (box?.value || '').trim().toLowerCase();
    let seen = 0;
    for (const r of el.querySelectorAll('[data-p]')) { r.hidden = !(r.dataset.p.includes(q) && (kind === 'all' || r.dataset.k === kind)); if (!r.hidden) seen++; }
    for (const g of el.querySelectorAll('[data-grp]')) g.hidden = !g.querySelector('[data-p]:not([hidden])');
    const none = el.querySelector('[data-none]'); if (none) none.hidden = seen > 0;
  };
  box?.addEventListener('input', e => { e.stopPropagation(); paint(); });
  for (const b of el.querySelectorAll('[data-kind]')) b.addEventListener('click', () => { kind = b.dataset.kind; paint(); });
}
const payKey = p => `${p.name} ${p.category || 'not sorted'} ${p.amount / 100}`.toLowerCase();
const payGo = p => p.kind === 'received' ? 'txn-received' : p.category ? 'txn' : 'txn-unsorted';
/** A normal row that the list can hide. */
const payRow = p => `<div data-p="${esc(payKey(p))}" data-k="${p.kind}">${ui.pay(p)}</div>`;
const payBillRow = () => `<div data-p="icici card bill transfer 12480" data-k="moved">${ui.row({ tile: ui.tile({ icon: 'swap' }), title: payBill.name, sub: `Not counted · ${payBill.time}`, end: `<span class="soft">${money(payBill.amount)}</span>`, go: 'txn-transfer' })}</div>`;
const payDayRows = (d, rows) => (d === payBill.day && !payOnly() ? rows.filter(p => payMins(p) > payMins(payBill)).map(payRow).join('') + payBillRow() + rows.filter(p => payMins(p) <= payMins(payBill)).map(payRow).join('') : rows.map(payRow).join(''));
const payNone = '<div data-none hidden class="mid mt36"><p class="say m">No matches</p><p class="p mt8">Try another search or clear the filters.</p></div>';

/* ---------- all payments ---------- */
const payKindSeg = (tabs, labels = ['All', 'Spent', 'Received']) => `<div class="${tabs ? 'tabs' : 'seg'}" role="group">${['all', 'spent', 'received'].map((k, i) => `<button data-kind="${k}" aria-pressed="${!i}">${labels[i]}</button>`).join('')}</div>`;
const payTools = () => `${ui.ib('calendar', 'Choose dates', { open: 'date-range' })}${ui.ib('filter', 'Filter', { open: 'filter-sheet' })}`;

screen('transactions', {
  title: 'All transactions', group: 'Payments', from: 'home',
  alts: [
    { name: 'Day by day', note: 'Search first, then every day with its own total.',
      css: `.day { display: flex; justify-content: space-between; margin: 28px 0 4px; padding-bottom: 10px; border-bottom: 1px solid var(--line); font-size: 15px; color: var(--soft); } .day b { color: var(--ink); font-weight: 500; }`,
      html: () => { payArrive(); const all = payShown(); return `${ui.top('All transactions', { actions: payTools() })}${payOnlyChip()}<div class="mt8">${ui.find('Payee, category or amount')}</div><div class="mt16">${payKindSeg(true)}</div>
        <div class="mt24"><p class="s">Spent in December</p><p class="mt8">${ui.num(payTotal(all), 'n44', { exact: true })}</p><p class="s mt8">${money(payTotal(all, 'received'))} received · ${payN(all.length)}</p></div>
        ${payDays(all).map(d => { const rows = all.filter(p => p.day === d); return `<section data-grp><div class="day"><b>${payDayName(d)}</b><span class="tn">${payDayMoney(rows)}</span></div>${payDayRows(d, rows)}</section>`; }).join('')}${payNone}`; },
      mount: payList },
    { name: 'Month card', note: 'December sits on one coloured card, with each day in its own block.',
      css: `.hero { margin: 8px -8px 0; border-radius: var(--r-card); position: relative; overflow: hidden; background: var(--dye2); color: #140a04; --soft: #140a04; } .hero > canvas { position: absolute; inset: 0; } .hero > div { position: relative; padding: 22px 20px; } .split { display: grid; grid-template-columns: 1fr 1fr; border-top: 1px solid #140a0444; margin-top: 18px; padding-top: 14px; } .day { margin: 12px -8px 0; padding: 14px 16px 6px; } .day h2 { display: flex; justify-content: space-between; gap: 12px; font-size: 15px; } .day h2 span { color: var(--soft); font-weight: 400; }`,
      html: () => { payArrive(); const all = payShown(), cats = new Set(all.map(p => p.category)), hue = payOnly() && cats.size === 1 && CATEGORIES.includes(all[0].category) ? all[0].category : BY_CATEGORY[0].category, inOnly = all.length > 0 && all.every(p => p.kind === 'received'); return `${ui.top('All transactions', { actions: payTools() })}${payOnlyChip()}
        <div class="hero" style="${ui.dye(hue)}">${ui.silk(hue)}<div><p class="s">${inOnly ? 'Received' : 'Spent'} in December</p><p class="mt8">${ui.num(payTotal(all, inOnly ? 'received' : 'spent'), 'n60', { exact: true })}</p><div class="split"><p><span class="s">${inOnly ? 'Spent' : 'Received'}</span><br><b class="b tn">${money(payTotal(all, inOnly ? 'spent' : 'received'))}</b></p><p><span class="s">Payments</span><br><b class="b tn">${all.length}</b></p></div></div></div>
        <div class="mt16">${ui.find('Payee, category or amount')}</div><div class="mt12">${payKindSeg()}</div>
        ${payDays(all).map(d => { const rows = all.filter(p => p.day === d); return `<section data-grp class="card day"><h2><b class="b">${payDayName(d)}</b><span class="tn">${payDayMoney(rows)}</span></h2>${payDayRows(d, rows)}</section>`; }).join('')}${payNone}`; },
      mount: payList },
    { name: 'Ledger', note: 'Twice as many rows on screen, ruled like a passbook.',
      css: `.ln { display: grid; grid-template-columns: 34px 1fr auto; gap: 10px; align-items: center; width: 100%; min-height: 48px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln > i { width: 8px; height: 8px; background: var(--dye, var(--faint)); } .ln .nm { display: flex; gap: 8px; align-items: center; min-width: 0; } .ln .nm span { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; } .ln .nm small { color: var(--soft); font-size: 13px; white-space: nowrap; } .ln .nm i { width: 8px; height: 8px; flex: none; background: var(--dye, var(--faint)); } .ln .d { color: var(--soft); font-size: 13px; } .ln .amt { text-align: right; } .ln .got { font-weight: 600; } .sum { display: grid; grid-template-columns: 1fr 1fr 1fr; border-block: 1px solid var(--ink); margin-top: 8px; } .sum p { padding: 10px 0; } .sum p + p { padding-left: 10px; border-left: 1px solid var(--line); } .sum b { font-weight: 500; font-size: 16px; } .grp { border-bottom: 1px solid var(--ink); }`,
      html: () => { payArrive(); const all = payShown(), out = payTotal(all), inn = payTotal(all, 'received'); return `${ui.top('All transactions', { actions: payTools() })}${payOnlyChip()}${ui.find('Payee, category or amount')}<div class="mt8">${payKindSeg()}</div>
        <div class="sum tn mt8"><p><span class="s">Spent</span><br><b>${money(out)}</b></p><p><span class="s">Received</span><br><b>${money(inn)}</b></p><p><span class="s">${payOnly() ? 'Payments' : 'Kept'}</span><br><b>${payOnly() ? all.length : money(inn - out)}</b></p></div>
        ${payDays(all).map(d => { const rows = all.filter(p => p.day === d).map(p => ({ ...p, sub: p.category || 'Not sorted', go: payGo(p), k: p.kind, key: payKey(p) }));
          if (d === payBill.day && !payOnly()) rows.push({ name: payBill.name, sub: 'Not counted', go: 'txn-transfer', k: 'moved', key: 'icici card bill transfer 12480', amount: payBill.amount });
          return `<section data-grp class="grp">${rows.map((p, i) => `<button class="ln tn" data-p="${esc(p.key)}" data-k="${p.k}" data-go="${p.go}" style="${p.category && p.k === 'spent' ? ui.dye(p.category) : ''}"><span class="d">${i ? '' : `<b class="b" style="color:var(--ink);font-size:15px">${d}</b><br>${dayName(d)}`}</span><span class="nm"><i></i><span>${esc(p.name)}</span><small>${p.sub}</small></span><span class="amt ${p.k === 'received' ? 'got' : p.k === 'moved' ? 'soft' : ''}">${p.k === 'received' ? '+' : ''}${money(p.amount)}</span></button>`).join('')}</section>`; }).join('')}${payNone}`; },
      mount: payList },
    { name: 'One day', note: 'One day fills the screen. Step back and forth, or pick from the strip.', cls: 'fixed',
      css: `.strip { display: flex; gap: 4px; overflow-x: auto; scrollbar-width: none; flex: none; margin-inline: -20px; padding-inline: 20px; } .strip button { flex: none; width: 46px; height: 112px; display: flex; flex-direction: column; justify-content: end; align-items: center; gap: 6px; font-size: 13px; color: var(--soft); } .strip i { width: 3px; height: calc(var(--v) * 70px); min-height: 2px; background: var(--faint); } .strip [aria-pressed=true] { color: var(--ink); font-weight: 600; } .strip [aria-pressed=true] i { width: 6px; background: var(--ink); } .list { overflow-y: auto; scrollbar-width: none; flex: 1; min-height: 0; margin-top: 12px; border-top: 1px solid var(--line); }`,
      html: () => { payArrive(); const all = payShown(), inOnly = all.length > 0 && all.every(p => p.kind === 'received'), bar = d => paySum(all.filter(p => p.day === d && (inOnly || p.kind === 'spent'))), peak = Math.max(1, ...payDays(all).map(bar)); return `${ui.top('All transactions', { actions: ui.ib('search', 'Search', { cls: 'find-on' }) + ui.ib('filter', 'Filter', { open: 'filter-sheet' }) })}${payOnlyChip()}<div data-search hidden class="mt8">${ui.find('Search every day')}</div>
        <div class="mid" style="padding:20px 0 4px"><button class="go" data-open="date-range" style="color:var(--ink)" data-title></button><p class="mt12" data-total></p><p class="s mt12" data-sub></p></div>
        <div class="list" data-list></div>
        <div class="strip">${(payOnly() ? payDays(all).reverse() : Array.from({ length: TODAY }, (_, i) => i + 1)).map(d => `<button data-day="${d}" aria-label="${d} December" style="--v:${Math.sqrt(bar(d) / peak)}"><i></i>${d}</button>`).join('')}</div>`; },
      mount(el) {
        payOnlyClear(el);
        const $ = s => el.querySelector(s), strip = $('.strip'), box = el.querySelector('input'), all = payShown();
        let day = payOnly() ? all[0]?.day ?? TODAY : TODAY;
        const paint = () => {
          const q = box.value.trim().toLowerCase(), rows = q ? all.filter(p => payKey(p).includes(q)) : all.filter(p => p.day === day), got = paySum(rows.filter(p => p.kind === 'received'));
          $('[data-title]').textContent = q ? 'Every day in December' : payDayName(day);
          const only = rows.length > 0 && rows.every(p => p.kind === 'received');
          $('[data-total]').innerHTML = ui.num(only ? got : payTotal(rows), 'n74', { sign: only ? '+' : '' });
          $('[data-sub]').innerHTML = `${payN(rows.length)}${got ? only ? ' received' : ` · ${money(got)} received` : ''}`;
          $('[data-list]').innerHTML = rows.length ? (q ? rows.map(ui.pay).join('') : payDayRows(day, rows)) : '<p class="p mid mt24">Nothing here. Pick another day below.</p>';
          for (const b of strip.children) b.setAttribute('aria-pressed', +b.dataset.day === day);
        };
        for (const b of strip.children) b.onclick = () => { box.value = ''; day = +b.dataset.day; paint(); };
        box.oninput = e => { e.stopPropagation(); paint(); };
        el.querySelector('.find-on').onclick = () => { const s = $('[data-search]'); s.hidden = !s.hidden; if (s.hidden) box.value = ''; else box.focus(); paint(); };
        paint(); strip.scrollLeft = 1e4; requestAnimationFrame(() => strip.scrollLeft = 1e4);
      } },
  ],
});

/* ---------- nothing found ---------- */
const paySwiggyWeek = spentRows.filter(p => p.name === 'Swiggy' && p.day >= TODAY - 6).reverse();
const payOn = () => `<div class="chips">${['Last 7 days', 'Received'].map(c => `<button class="chip" aria-label="Clear filter ${c}" data-go="transactions">${c}${icon('close', 1)}</button>`).join('')}</div>`;
const payTyped = () => `<div class="fx g8"><label class="find f1">${icon('search')}<input type="search" value="Swiggy" aria-label="Search"></label>${ui.ib('filter', 'Filter', { open: 'filter-sheet' })}</div>`;

screen('transactions-empty', {
  title: 'No matches', group: 'Payments', from: 'transactions',
  alts: [
    { name: 'Say why', note: 'Names exactly what is hiding your payments.', cls: 'fixed',
      html: () => `${ui.top('All transactions')}<div class="mt8">${payTyped()}</div><div class="mt16">${payOn()}</div>
        <div class="grow"><h2 class="say xl">No money came in from Swiggy</h2><p class="p mt12">Not in the last 7 days. You paid them ${paySwiggyWeek.length} times.</p><div class="fx fw g8 mt24">${ui.btn('Clear filters', { kind: 'full', go: 'transactions' })}${ui.btn('Change filters', { open: 'filter-sheet' })}</div></div>` },
    { name: 'Near miss', note: 'A card offers the payments that almost matched.',
      html: () => `${ui.top('All transactions')}<div class="mt8">${payTyped()}</div><div class="mt16">${payOn()}</div>
        <div class="mt16" style="margin-inline:-8px">${ui.ask('Food', `<h2 class="say" style="margin-top:64px">Nothing received, but ${paySwiggyWeek.length} paid</h2><p class="p mt12">Swiggy took ${money(paySum(paySwiggyWeek))} in the last 7 days.</p><div class="mt24">${ui.btn('Show those', { kind: 'full', wide: 1, go: 'transactions' })}</div>`)}</div>
        ${ui.sec('Almost matched')}${paySwiggyWeek.map(ui.pay).join('')}<div class="mt16">${ui.btn('Clear filters', { wide: 1, go: 'transactions' })}</div>` },
    { name: 'Undo one', note: 'Each filter shows what you get by dropping it.',
      css: `.ln { display: grid; grid-template-columns: 1fr auto auto; gap: 14px; align-items: center; width: 100%; min-height: 64px; border-bottom: 1px solid var(--line); } .sum { display: grid; grid-template-columns: 1fr 1fr 1fr; border-block: 1px solid var(--ink); } .sum p { padding: 10px 0; } .sum p + p { padding-left: 10px; border-left: 1px solid var(--line); }`,
      html: () => `${ui.top('All transactions')}<div class="mt8">${payTyped()}</div>
        <div class="sum tn mt16"><p><span class="s">Spent</span><br><b class="b">${money(0)}</b></p><p><span class="s">Received</span><br><b class="b">${money(0)}</b></p><p><span class="s">Matches</span><br><b class="b">0</b></p></div>
        ${ui.sec('Remove one to see more')}
        ${[['Only received', 'Show spent too', paySwiggyWeek.length, 'transactions'], ['Last 7 days', 'Show any date', gotRows.filter(p => p.name === 'Swiggy').length, 'date-range'], ['Search “Swiggy”', 'Show every payee', gotRows.filter(p => p.day >= TODAY - 6).length, 'transactions']].map(([a, b, n, go]) => `<button class="ln" data-go="${go}"><span><b class="b">${a}</b><br><span class="s">${b}</span></span><span class="tn ${n ? '' : 'soft'}">${payN(n)}</span>${icon('close', 1)}</button>`).join('')}
        <div class="mt24">${ui.btn('Clear filters', { kind: 'full', wide: 1, go: 'transactions' })}</div>` },
    { name: 'Big zero', note: 'One number, one button.', cls: 'fixed',
      html: () => `${ui.top('All transactions', { actions: ui.ib('filter', 'Filter', { open: 'filter-sheet' }) })}
        <div class="mid" style="margin:auto 0"><p class="num" style="font-size:200px">0</p><p class="say m mt16">payments from Swiggy</p><p class="p mt12">Received, in the last 7 days</p></div>
        <div class="col g8">${ui.btn('Clear filters', { kind: 'full', wide: 1, go: 'transactions' })}${ui.btn('Change filters', { kind: 'text', wide: 1, open: 'filter-sheet' })}</div>` },
  ],
});

/* ---------- filter ---------- */
const PAY_WHEN = [['Any date', 1], ['This month', 1], ['Last 7 days', TODAY - 6]];
const payWhenChips = () => `${PAY_WHEN.map(([w, from], i) => `<button class="chip" data-one="when" data-from="${from}" aria-pressed="${i === 1}"><em></em>${w}</button>`).join('')}<button class="chip" data-one="when" data-from="0" data-dates aria-pressed="false"><em></em>${icon('calendar', 1)}<span>Pick dates</span></button>`;
const payShow = tabs => `<div class="seg w" role="group">${['all', 'spent', 'received'].map((k, i) => `<button data-kind="${k}" aria-pressed="${!i}">${['All', 'Spent', 'Received'][i]}</button>`).join('')}</div>`;
/** Keeps the count on the button true to what is picked. */
function payFilter(el, { close }) {
  const f = { kind: 'all', from: 1, to: TODAY, cats: new Set(), unsure: false };
  const match = () => payShown().filter(p => (f.kind === 'all' || p.kind === f.kind) && p.day >= f.from && p.day <= f.to && (!f.cats.size || f.cats.has(p.category)) && (!f.unsure || !p.category));
  const paint = () => {
    const rows = match();
    for (const n of el.querySelectorAll('[data-n]')) n.textContent = rows.length;
    for (const n of el.querySelectorAll('[data-money]')) n.innerHTML = money(paySum(rows.filter(p => f.kind === 'received' || p.kind === 'spent')));
    for (const n of el.querySelectorAll('[data-what]')) n.textContent = f.kind === 'received' ? 'received' : 'spent';
  };
  el.addEventListener('click', e => {
    const b = e.target.closest('button'); if (!b) return;
    if (b.dataset.kind) f.kind = b.dataset.kind;
    if ('dates' in b.dataset) return pickDate({ from: f.from, to: f.to, range: true }, (a, z) => { f.from = a; f.to = z; b.querySelector('span').textContent = dateSpan(a, z); paint(); });
    if (b.dataset.from) { f.from = +b.dataset.from; f.to = TODAY; }
    if (b.dataset.c != null) { f.cats.has(b.dataset.c) ? f.cats.delete(b.dataset.c) : f.cats.add(b.dataset.c); if (b.classList.contains('pick')) b.setAttribute('aria-pressed', f.cats.has(b.dataset.c)); }
    if (b.dataset.unsure != null) f.unsure = b.getAttribute('aria-checked') !== 'true';
    if (b.hasAttribute('data-reset')) { f.kind = 'all'; f.from = 1; f.to = TODAY; f.cats.clear(); f.unsure = false; for (const x of el.querySelectorAll('[data-kind],[data-from],[data-c]')) x.setAttribute('aria-pressed', x.dataset.kind === 'all' || x.dataset.from === '1' && x.textContent.trim() === 'This month'); for (const x of el.querySelectorAll('[data-unsure]')) x.setAttribute('aria-checked', false); }
    paint();
  });
  paint();
}
const payCatChips = () => CATEGORIES.map(c => `<button class="chip" data-c="${c}" aria-pressed="false" style="${ui.dye(c)}"><em></em>${icon(CATEGORY_ICONS[c], 1)}${c}</button>`).join('');
const payShowBtn = () => `<button class="btn full w" data-close><span>Show <span data-n></span> payments</span></button>`;
const payUnsure = () => `<div class="fx bt g16" style="min-height:60px;border-block:1px solid var(--line)"><span>Only payments to review</span><button class="tg" role="switch" data-unsure aria-checked="false" aria-label="Only payments to review"><i></i><b>Off</b><b>On</b></button></div>`;
const payReset = '<button class="go" data-reset>Clear filters</button>';

sheet('filter-sheet', {
  title: 'Filter', group: 'Payments', over: 'transactions',
  alts: [
    { name: 'All at once', note: 'Everything you can narrow by, with a live count on the button.',
      html: () => `<p class="s">Money</p><div class="mt8">${payShow()}</div><p class="s mt24">When</p><div class="chips mt8">${payWhenChips()}</div><p class="s mt24">Category</p><div class="chips mt8">${payCatChips()}</div><div class="mt24">${payUnsure()}</div><div class="mt24">${payShowBtn()}</div><div class="mid mt8">${payReset}</div>`,
      mount: payFilter },
    { name: 'Live total', note: 'The money you are about to see leads, and changes as you tap.', tall: true,
      css: `.top3 { margin: 0 -8px; border-radius: var(--r-card); position: relative; overflow: hidden; background: var(--dye2); color: #140a04; } .top3 canvas { position: absolute; inset: 0; } .top3 div { position: relative; padding: 20px; } .go3 { position: sticky; bottom: -34px; background: linear-gradient(transparent, var(--raised) 20px); margin: 0 -20px -34px; padding: 24px 20px 28px; }`,
      html: () => `<div class="top3" style="${ui.dye('~Subscriptions')}">${ui.silk('~Subscriptions')}<div><p class="num n60" data-money></p><p class="mt8"><span data-what></span> across <span data-n></span> payments</p></div></div>
        <div class="mt16">${payShow()}</div><div class="x mt16">${payWhenChips()}</div><div class="chips mt16">${payCatChips()}</div><div class="mt16">${payUnsure()}</div><div class="go3">${payShowBtn()}</div>`,
      mount: payFilter },
    { name: 'Tick list', note: 'Every category with its count and money, so you know before you tick.', tall: true,
      css: `.ln { display: grid; grid-template-columns: 26px 1fr 40px 96px; gap: 10px; align-items: center; width: 100%; min-height: 46px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln i { width: 20px; height: 20px; border: 1.5px solid var(--soft); border-radius: 5px; display: grid; place-items: center; } .ln i svg { opacity: 0; width: 14px; height: 14px; stroke-width: 2.6; } .ln[aria-pressed=true] i { background: var(--dye); border-color: var(--dye); color: var(--dye-ink); } .ln[aria-pressed=true] i svg { opacity: 1; } .ln span:nth-child(n+3) { text-align: right; } .hd { min-height: 30px; font-size: 13px; color: var(--soft); border-bottom: 1px solid var(--ink); }`,
      html: () => `${payShow()}<div class="x mt12">${payWhenChips()}</div>
        <div class="ln hd mt16"><span></span><span>Category</span><span>Count</span><span>Spent</span></div>
        ${BY_CATEGORY.filter(c => c.category).map(c => `<button class="ln tn pick" data-c="${c.category}" aria-pressed="false" style="${ui.dye(c.category)}"><i>${icon('check')}</i><span>${c.category}</span><span class="soft">${c.count}</span><span>${money(Math.round(c.amount / 100) * 100)}</span></button>`).join('')}
        <div class="mt16">${payUnsure()}</div><div class="mt16">${payShowBtn()}</div><div class="mid">${payReset}</div>`,
      mount: payFilter },
    { name: 'One question', note: 'Money, then dates, then category: one short choice at a time.',
      css: `.pane { min-height: 392px; } .big { display: flex; justify-content: space-between; align-items: center; width: 100%; min-height: 84px; border-bottom: 1px solid var(--line); font-size: 34px; font-weight: 300; letter-spacing: -.045em; color: var(--soft); } .big svg { opacity: 0; } .big[aria-pressed=true] { color: var(--ink); } .big[aria-pressed=true] svg { opacity: 1; }`,
      html: () => `${ui.tabs([{ label: 'Money', show: 'm' }, { label: 'When', show: 'w' }, { label: 'Category', show: 'c' }])}
        <div class="pane mt12">${ui.panel('m', ['all', 'spent', 'received'].map((k, i) => `<button class="big" data-kind="${k}" data-one="kind" aria-pressed="${!i}">${['Everything', 'Spent', 'Received'][i]}${icon('check')}</button>`).join(''), true)}
        ${ui.panel('w', `${PAY_WHEN.map(([w, from], i) => `<button class="big" data-one="when" data-from="${from}" aria-pressed="${i === 1}">${w}${icon('check')}</button>`).join('')}<button class="big" data-open="date-range">Pick dates${icon('next')}</button>`)}
        ${ui.panel('c', `<div class="chips mt8">${payCatChips()}</div>`)}</div>
        <div class="mt16">${payShowBtn()}</div><div class="mid">${payReset}</div>`,
      mount: payFilter },
  ],
});

/* ---------- date range ---------- */
/** Tap a start, then an end, on any .month in el. */
function payRange(el) {
  let from = 12, to = 18, next = 'from';
  const days = [...el.querySelectorAll('.month button')];
  const paint = () => {
    const rows = spentRows.filter(p => p.day >= from && p.day <= (to ?? from));
    for (const b of days) { const d = parseInt(b.firstChild.textContent); b.classList.toggle('in', d >= from && d <= (to ?? from)); b.classList.toggle('end', d === from || d === to); }
    const put = (s, v) => { for (const n of el.querySelectorAll(s)) n.innerHTML = v; };
    put('[data-from-d]', `${from}`); put('[data-to-d]', to ?? '?'); put('[data-money]', money(paySum(rows))); put('[data-count]', payN(rows.length));
    put('[data-label]', to && to !== from ? `${from} to ${to} Dec` : `${from} Dec`);
  };
  const set = d => {
    if (next === 'from') { from = d; to = null; next = 'to'; }
    else { if (d < from) { to = from; from = d; } else to = d; next = 'from'; }
    paint();
    for (const b of el.querySelectorAll('[data-side]')) b.setAttribute('aria-pressed', b.dataset.side === next);
  };
  for (const b of days) if (!b.disabled) b.onclick = () => set(parseInt(b.firstChild.textContent));
  for (const b of el.querySelectorAll('[data-range]')) b.onclick = () => { [from, to] = b.dataset.range.split('-').map(Number); next = 'from'; paint(); };
  for (const b of el.querySelectorAll('[data-side]')) b.onclick = () => { next = b.dataset.side; };
  paint();
}
const PAY_RANGE_CSS = `.month .now:not(.end) { background: none; color: var(--ink); text-decoration: underline; text-underline-offset: 5px; } .month .now:not(.end) small { color: var(--soft); } .month button.in { background: var(--press); border-radius: 0; } .month button.end { background: var(--ink); color: var(--page); border-radius: 10px; } .month button.end small { color: inherit; } .month button.end i { background: var(--page); }`;
const payPresets = () => `<div class="x">${[['This week', `21-${TODAY}`], ['Last 7 days', `${TODAY - 6}-${TODAY}`], ['This month', `1-${TODAY}`]].map(([n, r]) => `<button class="chip" data-one="preset" aria-pressed="false" data-range="${r}">${n}</button>`).join('')}<button class="chip" data-close data-say="Showing November">Last month</button></div>`;
const payRangeBtn = () => `<button class="btn full w" data-close><span>Show <span data-label></span></span></button>`;

sheet('date-range', {
  title: 'Dates', group: 'Payments', over: 'transactions', head: 'Choose dates',
  alts: [
    { name: 'Calendar', note: 'Tap the first day, then the last. Presets sit on top.', css: PAY_RANGE_CSS,
      html: () => `${payPresets()}<div class="fx bt mt16"><b class="b">December 2026</b><span class="s tn"><span data-money></span> spent</span></div><div class="mt12">${ui.month({ plain: true })}</div><div class="mt16">${payRangeBtn()}</div>`,
      mount: payRange },
    { name: 'Range card', note: 'What you spent in those days is the headline.', tall: true,
      css: PAY_RANGE_CSS + ` .top3 { margin: 0 -8px; border-radius: var(--r-card); position: relative; overflow: hidden; background: var(--dye2); color: #140a04; } .top3 canvas { position: absolute; inset: 0; } .top3 > div { position: relative; padding: 20px; }`,
      html: () => `<div class="top3" style="${ui.dye('~Entertainment')}">${ui.silk('~Entertainment')}<div><p class="b"><span data-label></span></p><p class="num n60 mt12" data-money></p><p class="mt8">spent in <span data-count></span></p></div></div><div class="mt16">${ui.month({ plain: false })}</div><div class="mt16">${payPresets()}</div><div class="mt16">${payRangeBtn()}</div>`,
      mount: payRange },
    { name: 'Ready ranges', note: 'Each common range with its total, the calendar only if you need it.', tall: true,
      css: PAY_RANGE_CSS + ` .ln { display: grid; grid-template-columns: 1fr auto; gap: 12px; align-items: center; width: 100%; min-height: 56px; border-bottom: 1px solid var(--line); }`,
      html: () => `${[['Today', TODAY], ['Yesterday', TODAY - 1, TODAY - 1], ['This week', 21], ['Last 7 days', TODAY - 6], ['This month', 1]].map(([n, a, b = TODAY]) => `<button class="ln tn" data-close data-say="Showing ${n.toLowerCase()}"><span><b class="b">${n}</b><br><span class="s">${a === b ? `${a} Dec` : `${a} to ${b} Dec`}</span></span><span>${money(paySum(spentRows.filter(p => p.day >= a && p.day <= b)))}</span></button>`).join('')}
        <button class="ln tn" data-close data-say="Showing November"><span><b class="b">Last month</b><br><span class="s">1 to 30 Nov</span></span><span>${money(MONTHS[4][1])}</span></button>
        ${ui.sec('Your own range')}<div>${ui.month({ plain: true })}</div><div class="mt16">${payRangeBtn()}</div>`,
      mount: payRange },
    { name: 'Two numbers', note: 'The start and end day are huge. Tap one, then a day.',
      css: PAY_RANGE_CSS + ` .two { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; } .two button { text-align: center; padding: 12px 0 14px; border-bottom: 2px solid var(--line); color: var(--soft); } .two [aria-pressed=true] { color: var(--ink); border-color: var(--ink); } .two span { display: block; }`,
      html: () => `<div class="two"><button data-side="from" data-one="side" aria-pressed="true">From<span class="num n74 mt8" data-from-d></span></button><button data-side="to" data-one="side" aria-pressed="false">To<span class="num n74 mt8" data-to-d></span></button></div><div class="mt16">${ui.month({ plain: true })}</div><p class="mid s mt8"><span data-money></span> spent in December, <span data-count></span></p><div class="mt12">${payRangeBtn()}</div>`,
      mount: payRange },
    { name: 'Any dates', note: 'What you spent in the chosen days leads. Any month, any year, then the list shows only those days.', tall: true, fresh: true,
      css: `.top3 { margin: 0 -8px; border-radius: var(--r-card); position: relative; overflow: hidden; background: var(--dye2); color: #140a04; } .top3 canvas { position: absolute; inset: 0; } .top3 > div { position: relative; padding: 16px 20px; }`,
      html: () => `<div class="top3" style="${ui.dye('Entertainment')}">${ui.silk('Entertainment')}<div><p class="b" data-label></p><p class="num n44 mt8" data-money></p><p class="mt4" data-count></p></div></div><div class="mt8" data-host></div><div class="x mt8">${[['Last 7 days', TODAY - 6, TODAY], ['This month', 1, TODAY], ['Last month', -29, 0]].map(([t, x, y]) => `<button class="chip" data-set="${x},${y}" aria-pressed="false"><em></em>${t}</button>`).join('')}</div><button class="btn full w mt16" data-ok></button>`,
      mount(el, { close, say }) {
        const $ = q => el.querySelector(q); let from = 12, to = 18;
        const paint = () => {
          const rows = PAYMENTS.filter(p => p.day >= from && p.day <= (to ?? from)), old = (to ?? from) < 1;
          $('[data-label]').textContent = to == null ? `${dateShort(from)} to …` : dateSpan(from, to); $('[data-money]').innerHTML = old && from === -29 && to === 0 ? money(MONTHS[4][1]) : money(payTotal(rows));
          $('[data-count]').textContent = old ? (from === -29 && to === 0 ? 'spent in November' : 'No sample payments in these days') : `spent · ${payN(rows.length)}`; $('[data-ok]').textContent = `Show ${to == null ? dateShort(from) : dateSpan(from, to)}`;
          for (const b of el.querySelectorAll('[data-set]')) b.setAttribute('aria-pressed', b.dataset.set === `${from},${to}`);
        };
        const grid = dateGrid($('[data-host]'), { from, to, range: true, onChange(x, y) { from = x; to = y; paint(); } });
        for (const b of el.querySelectorAll('[data-set]')) b.onclick = e => { e.stopPropagation(); grid.set(...b.dataset.set.split(',').map(Number)); };
        $('[data-ok]').onclick = () => { const rows = PAYMENTS.filter(p => p.day >= from && p.day <= (to ?? from)), label = dateSpan(from, to); close(); rows.length ? showPayments(label, rows) : say(`No sample payments for ${label}`); };
        paint();
      } },
  ],
});

/* ---------- one payment ---------- */
const payZSms = () => `${money(87600)} debited from HDFC Bank A/c XX4821 on 12-12-26 to VPA zomato@hdfcbank. UPI Ref 634712908841. Not you? Call 18002586161.`;
const payMoreBtn = () => ui.ib('more', 'More', { open: 'txn-more' });
/** The count-in-totals switch and the receipt button. */
function payDetail(el, { say }) {
  const t = el.querySelector('[data-count-it]');
  if (t) t.addEventListener('click', () => say(t.getAttribute('aria-checked') === 'true' ? 'Left out of your totals' : 'Counted in your totals'));
  for (const r of el.querySelectorAll('[data-receipt]')) r.onclick = () => {
    if (r.dataset.has) return say('Receipt opened');
    r.dataset.has = 1; r.querySelector('[data-r]').textContent = 'Receipt added'; say('Receipt added');
  };
}
const payCount = () => `<div class="fx bt g16" style="min-height:58px;border-top:1px solid var(--line)"><span>Count in totals</span><button class="tg" role="switch" data-count-it aria-checked="true" aria-label="Count in totals"><i></i><b>Off</b><b>On</b></button></div>`;
const payLine = (name, label, o = '') => `<button class="fx g12" style="width:100%;min-height:56px;border-top:1px solid var(--line)" ${o}>${icon(name)}<span class="f1">${label}</span>${icon('next', 1)}</button>`;
const payReceipt = () => payLine('image', '<span data-r>Add a receipt</span>', 'data-receipt');
const payNote = () => `<label class="fx g12" style="min-height:56px;border-top:1px solid var(--line)">${icon('note')}<input aria-label="Note" placeholder="Add a note" style="flex:1;min-width:0;height:44px;outline:0"></label>`;

screen('txn', {
  title: 'Payment', group: 'Payments', from: 'transactions',
  alts: [
    { name: 'Open page', note: 'Amount and category first, everything else in quiet lines.',
      html: () => `${ui.top('Payment', { actions: payMoreBtn() })}
        <div class="fx g12 mt16">${ui.tile(payZ)}<div><h2>Zomato</h2><p class="s">${payDate(12)}, ${payZ.time}</p></div></div>
        <p class="mt16">${ui.num(payZ.amount, 'n74', { sign: '−' })}</p>
        <div class="fx fw g8 mt16">${ui.chip('Food', { open: 'category-sheet', icon: 'food', dye: 'Food' })}${ui.btn('Split this', { open: 'split-who', icon: 'split', small: 1 })}</div>
        <div class="mt24">${ui.fact('Paid from', 'HDFC Bank ••4821')}${ui.fact('Method', 'UPI')}${ui.fact('Source', 'Bank SMS, read on this phone')}${payCount()}${payNote()}${payReceipt()}${payLine('message', 'View original SMS', 'data-open="original-sms"')}</div>
        <button class="card mt24 fx bt g12" style="width:100%" data-go="category-breakdown"><span><span class="s">Zomato this month</span><br><b class="b tn">${money(paySum(payZAll))} · ${payN(payZAll.length)}</b></span>${icon('next', 1)}</button>`,
      mount: payDetail },
    { name: 'Slip', note: 'The payment is a coloured slip you can read at a glance.',
      css: `.slip { margin: 8px -8px 0; border-radius: var(--r-card); overflow: hidden; position: relative; background: var(--dye2); color: #140a04; --soft: #140a04; } .slip canvas { position: absolute; inset: 0; } .slip > div { position: relative; padding: 20px; } .tear { border-top: 1.5px dashed #140a0488; margin-top: 20px; padding-top: 14px; display: grid; gap: 8px; } .tear p { display: flex; justify-content: space-between; gap: 16px; font-size: 15px; } .slip .cat { background: #140a04; color: var(--dye2); border-radius: var(--r-ctl); min-height: 44px; padding: 0 16px; display: inline-flex; gap: 8px; align-items: center; font-weight: 500; }`,
      html: () => `${ui.top('Payment', { actions: payMoreBtn() })}
        <div class="slip" style="${ui.dye('Food')}">${ui.silk('Food')}<div><div class="fx bt">${ui.tile(payZ)}<button class="cat" data-open="category-sheet">${icon('food', 1)}Food</button></div>
          <h2 class="mt24">Zomato</h2><p class="mt8">${ui.num(payZ.amount, 'n74', { exact: true, sign: '−' })}</p>
          <div class="tear"><p><span>When</span><b class="b">${payDate(12)}, ${payZ.time}</b></p><p><span>Paid from</span><b class="b">HDFC Bank ••4821</b></p><p><span>Method</span><b class="b">UPI</b></p></div></div></div>
        <div class="fx g8 mt16">${ui.btn('Split this', { kind: 'full', flex: 1, open: 'split-who', icon: 'split' })}${ui.btn('Original SMS', { flex: 1, open: 'original-sms', icon: 'message' })}</div>
        <div class="mt16">${payCount()}${payNote()}${payReceipt()}${payLine('clock', `Zomato this month<br><span class="s tn">${money(paySum(payZAll))} · ${payN(payZAll.length)}</span>`, 'data-go="category-breakdown"')}</div>`,
      mount: payDetail },
    { name: 'Record', note: 'Every field in one table, with your Zomato habit under it.',
      css: `.tb { border-top: 1px solid var(--ink); } .ln { display: grid; grid-template-columns: 92px 1fr; gap: 12px; align-items: center; width: 100%; min-height: 44px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln > span:first-child { color: var(--soft); font-size: 13px; } .ln .r { display: flex; justify-content: space-between; align-items: center; gap: 8px; min-width: 0; } .hd { display: flex; justify-content: space-between; align-items: end; gap: 12px; padding: 12px 0; } .z { display: grid; grid-template-columns: 62px 1fr 78px; gap: 10px; align-items: center; min-height: 34px; font-size: 13px; } .z i { height: 8px; width: calc(var(--v) * 100%); background: var(--faint); } .z.on i { background: var(--dye); } .z.on { font-weight: 600; } .z span:last-child { text-align: right; }`,
      html: () => `${ui.top('Payment', { actions: payMoreBtn() })}<div class="hd"><div><h2>Zomato</h2><p class="s">Spent</p></div>${ui.num(payZ.amount, 'n44', { exact: true, sign: '−' })}</div>
        <div class="tb"><button class="ln" data-open="category-sheet"><span>Category</span><span class="r"><b class="b" style="${ui.dye('Food')}color:var(--dye)">Food</b>${icon('next', 1)}</span></button>
        ${[['When', `${payDate(12)}, ${payZ.time}`], ['Paid from', 'HDFC Bank ••4821'], ['Method', 'UPI'], ['UPI ID', 'zomato@hdfcbank'], ['Reference', '634712908841'], ['Source', 'Bank SMS']].map(([a, b]) => `<div class="ln tn"><span>${a}</span><span>${b}</span></div>`).join('')}
        <button class="ln" data-open="original-sms"><span>Message</span><span class="r">View original SMS${icon('next', 1)}</span></button>
        <button class="ln" data-open="split-who"><span>Split</span><span class="r">Not split yet<b class="b">Split this</b></span></button>
        <button class="ln" data-receipt><span>Receipt</span><span class="r"><span data-r>Add a receipt</span>${icon('image', 1)}</span></button>
        <div class="ln"><span>Totals</span><span class="r">Counted<button class="tg" role="switch" data-count-it aria-checked="true" aria-label="Count in totals"><i></i><b>Off</b><b>On</b></button></span></div></div>
        ${ui.sec('Zomato this month', money(paySum(payZAll)))}${payZAll.map(p => `<div class="z tn ${p === payZ ? 'on' : ''}" style="${ui.dye('Food')}--v:${p.amount / Math.max(...payZAll.map(x => x.amount))}"><span>${payDate(p.day).slice(4)}</span><span><i style="display:block"></i></span><span>${money(p.amount)}</span></div>`).join('')}`,
      mount: payDetail },
    { name: 'Just the money', note: 'The amount fills the screen. Details are one tab away.', cls: 'fixed',
      css: `.stage { flex: 1; min-height: 0; display: flex; flex-direction: column; justify-content: center; align-items: center; text-align: center; } .acts { display: grid; grid-template-columns: repeat(3, 1fr); margin-top: 16px; } .acts button { display: grid; justify-items: center; gap: 8px; font-size: 13px; min-height: 84px; } .acts .ring { width: 58px; height: 58px; border-radius: 50%; border: 1px solid var(--faint); display: grid; place-items: center; } .pane { height: 236px; overflow-y: auto; scrollbar-width: none; flex: none; }`,
      html: () => `${ui.top('Payment', { actions: payMoreBtn() })}
        <div class="stage">${ui.tile(payZ, 'lg')}<p class="mt16 b">Zomato</p><p class="num mt12" style="font-size:88px">${money(payZ.amount)}</p><p class="s mt12">${payDate(12)}, ${payZ.time}</p></div>
        <div style="flex:none">${ui.tabs([{ label: 'Actions', show: 'a' }, { label: 'Details', show: 'd' }])}</div>
        <div class="pane">${ui.panel('a', `<div class="acts"><button data-open="category-sheet"><span class="ring" style="${ui.dye('Food')}color:var(--dye)">${icon('food')}</span>Food</button><button data-open="split-who"><span class="ring">${icon('split')}</span>Split</button><button data-open="original-sms"><span class="ring">${icon('message')}</span>Original SMS</button></div><div class="mt16">${payCount()}${payReceipt()}</div>`, true)}
        ${ui.panel('d', `<div class="mt8">${ui.fact('Paid from', 'HDFC Bank ••4821')}${ui.fact('Method', 'UPI')}${ui.fact('Source', 'Bank SMS')}${payNote()}${ui.fact('Zomato this month', `${money(paySum(payZAll))} · ${payZAll.length} times`, { go: 'category-breakdown' })}</div>`)}</div>`,
      mount: payDetail },
  ],
});

/* ---------- money received ---------- */
const paySalFacts = () => `${ui.fact('Received in', 'HDFC Bank ••4821')}${ui.fact('Method', 'NEFT')}${ui.fact('Source', 'Bank SMS, read on this phone')}`;
const payKindChip = () => ui.chip('Salary', { open: 'income-sheet', icon: 'wallet', dye: 'Balance' });

screen('txn-received', {
  title: 'Money received', group: 'Payments', from: 'transactions',
  alts: [
    { name: 'Came in', note: 'What came in, what kind of money it is, and your month.',
      html: () => `${ui.top('Money received', { actions: payMoreBtn() })}
        <div class="fx g12 mt16">${ui.tile(paySal)}<div><h2>Northwind Pay</h2><p class="s">${payDate(1)}, ${paySal.time}</p></div></div>
        <p class="mt16">${ui.num(paySal.amount, 'n74', { sign: '+' })}</p><div class="fx g12 mt16">${payKindChip()}<span class="s">Counts as income</span></div>
        <div class="mt24">${paySalFacts()}${payCount()}${payLine('message', 'View original SMS', 'data-open="original-sms"')}</div>
        ${ui.sec('Received in December', money(RECEIVED))}${[...gotRows].reverse().filter(p => p !== paySal).map(ui.pay).join('')}`,
      mount: payDetail },
    { name: 'Payday', note: 'Salary gets a moment, and shows what is left of it.',
      css: `.pd { margin: 8px -8px 0; } .left { display: grid; gap: 10px; }`,
      html: () => `${ui.top('Money received', { actions: payMoreBtn() })}
        <div class="pd">${ui.ask('Balance', `<div class="fx bt"><b class="b">Northwind Pay</b><button class="tag" data-open="income-sheet">Salary</button></div><p class="num n74" style="margin-top:104px">+${money(paySal.amount)}</p><p class="p mt12">Salary is in. ${payDate(1)}, ${paySal.time}</p>`)}</div>
        <div class="mt24 left"><div class="fx bt"><span>Spent since</span><b class="b tn">${money(SPENT)}</b></div>${ui.meter(SPENT / paySal.amount)}<div class="fx bt"><span>Left of this salary</span><b class="b tn">${money(paySal.amount - SPENT)}</b></div></div>
        <div class="mt24">${paySalFacts()}${payCount()}${payLine('message', 'View original SMS', 'data-open="original-sms"')}</div>`,
      mount: payDetail },
    { name: 'Credit record', note: 'The fields, then every rupee that came in this month.',
      css: `.tb { border-top: 1px solid var(--ink); } .ln { display: grid; grid-template-columns: 92px 1fr; gap: 12px; align-items: center; width: 100%; min-height: 44px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln > span:first-child { color: var(--soft); font-size: 13px; } .ln .r { display: flex; justify-content: space-between; gap: 8px; } .hd { padding: 12px 0; } .g { display: grid; grid-template-columns: 48px 1fr auto; gap: 10px; align-items: center; width: 100%; min-height: 48px; border-bottom: 1px solid var(--line); font-size: 15px; } .g.on { font-weight: 600; } .g span:first-child { color: var(--soft); font-size: 13px; }`,
      html: () => `${ui.top('Money received', { actions: payMoreBtn() })}<div class="hd"><h2>Northwind Pay</h2><p class="mt8">${ui.num(paySal.amount, 'n60', { exact: true, sign: '+' })}</p></div>
        <div class="tb"><button class="ln" data-open="income-sheet"><span>Kind</span><span class="r"><b class="b">Salary</b>${icon('next', 1)}</span></button>
        ${[['When', `${payDate(1)}, ${paySal.time}`], ['Received in', 'HDFC Bank ••4821'], ['Method', 'NEFT'], ['Source', 'Bank SMS']].map(([a, b]) => `<div class="ln tn"><span>${a}</span><span>${b}</span></div>`).join('')}
        <button class="ln" data-open="original-sms"><span>Message</span><span class="r">View original SMS${icon('next', 1)}</span></button></div>
        ${payCount()}${ui.sec('December, received', money(RECEIVED))}<div style="border-top:1px solid var(--ink)">${gotRows.map(p => `<button class="g tn ${p === paySal ? 'on' : ''}" data-go="txn-received"><span>${p.day} Dec</span><span>${esc(p.name)} · ${p.category === 'From a person' ? 'Friend' : p.category}</span><span>+${money(p.amount)}</span></button>`).join('')}</div>`,
      mount: payDetail },
    { name: 'What was it', note: 'The amount, then one question: what kind of money is this?', cls: 'fixed',
      css: `.stage { flex: 1; display: flex; flex-direction: column; justify-content: center; align-items: center; text-align: center; min-height: 0; } .kinds { display: flex; flex-wrap: wrap; gap: 8px; justify-content: center; flex: none; }`,
      html: () => `${ui.top('Money received', { actions: payMoreBtn() })}
        <div class="stage">${ui.tile(paySal, 'lg')}<p class="b mt16">Northwind Pay</p><p class="num mt12" style="font-size:68px">+${money(paySal.amount)}</p><p class="s mt12">${payDate(1)} · HDFC Bank ••4821</p></div>
        <p class="mid s">This money is</p><div class="kinds mt12">${['Salary', 'Refund', 'Gift', 'Borrowed', 'Own transfer'].map((k, i) => ui.chip(k, { on: !i, one: 'kind', say: `Saved as ${k.toLowerCase()}` })).join('')}${ui.chip('More', { open: 'income-sheet' })}</div>
        <div class="fx g8 mt24">${ui.btn('Original SMS', { flex: 1, open: 'original-sms' })}${ui.btn('Done', { flex: 1, kind: 'full', back: 1 })}</div>` },
  ],
});

/* ---------- not sorted yet ---------- */
const payYes = () => ui.btn('Yes, groceries', { kind: 'full', flex: 1, back: 1, say: 'Ramesh Kumar sorted as groceries' });
let payGuess = 0; // the guess on the card, so that Undo brings the same one back
const payRFacts = () => `${ui.fact('Paid from', 'HDFC Bank ••4821')}${ui.fact('Method', 'UPI')}${ui.fact('UPI ID', 'ramesh.k@okaxis')}`;

screen('txn-unsorted', {
  title: 'Not sorted', group: 'Payments', from: 'transactions',
  alts: [
    { name: 'Ask below', note: 'The payment, then one card with Fincy’s guess.',
      html: () => `${ui.top('Payment', { actions: payMoreBtn() })}
        <div class="fx g12 mt16">${ui.tile(payR)}<div><h2>Ramesh Kumar</h2><p class="s">${payDate(22)}, ${payR.time} · Not sorted yet</p></div></div>
        <p class="mt16">${ui.num(payR.amount, 'n74', { sign: '−' })}</p>
        <div class="mt24" style="margin-inline:-8px">${ui.ask('Groceries', `<h2 class="say" style="padding-top:56px">Was this groceries?</h2><p class="p mt8">You sorted your last 4 payments to Ramesh this way.</p><div class="fx g8 mt16">${payYes()}${ui.btn('Change', { open: 'category-sheet' })}</div>`)}</div>
        <div class="mt24">${ui.btn('Split this', { wide: 1, open: 'split-who', icon: 'split' })}</div>
        <div class="mt24">${payRFacts()}${payLine('message', 'View original SMS', 'data-open="original-sms"')}</div>` },
    { name: 'Full colour', note: 'The question takes the whole screen, in the colour of the guess.', cls: 'fixed',
      css: `.big { margin: 8px -8px 0; flex: 1; min-height: 0; } .big .ask { height: 100%; }`,
      html: () => `${ui.top('Not sorted', { actions: payMoreBtn() })}
        <div class="big">${ui.ask('Groceries', `<div class="fx bt"><b class="b">Ramesh Kumar</b><span class="tag">${payDayName(22)}</span></div><div class="grow"><p class="num n74">${money(payR.amount)}</p><h2 class="say xl mt16">for groceries?</h2><p class="p mt12">${payR.time}, from HDFC Bank ••4821. Your last 4 to Ramesh were groceries.</p><div class="fx mt24">${payYes()}</div><div class="fx g8 mt8">${ui.btn('Something else', { flex: 1, open: 'category-sheet' })}${ui.btn('Split', { flex: 1, open: 'split-who' })}</div></div>`)}</div>` },
    { name: 'Pick here', note: 'Every category is on the page, with what you have spent in each.',
      css: `.hd { display: flex; justify-content: space-between; align-items: end; gap: 12px; padding: 12px 0 14px; border-bottom: 1px solid var(--ink); } .ln { display: grid; grid-template-columns: 20px 1fr auto auto; gap: 12px; align-items: center; width: 100%; min-height: 48px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln svg { color: var(--dye); } .ln .now { color: var(--soft); font-size: 13px; } .ln .g { font-size: 12px; border: 1px solid var(--dye); color: var(--dye); border-radius: var(--r-ctl); padding: 1px 8px; margin-left: 8px; }`,
      html: () => `${ui.top('Not sorted', { actions: payMoreBtn() })}<div class="hd"><div><h2>Ramesh Kumar</h2><p class="s">${payDate(22)}, ${payR.time} · HDFC ••4821</p></div>${ui.num(payR.amount, 'n44', { sign: '−' })}</div>
        <p class="s mt12">Tap a category. December so far is shown beside it.</p>
        <div class="mt8">${['Groceries', ...CATEGORIES.filter(c => c !== 'Groceries')].map((c, i) => `<button class="ln tn" style="${ui.dye(c)}" data-back data-say="Ramesh Kumar sorted as ${c.toLowerCase()}">${icon(CATEGORY_ICONS[c], 1)}<span>${c}${i ? '' : '<span class="g">Guess</span>'}</span><span class="now">${money(Math.round(spentOn(c) / 100) * 100)}</span>${icon('next', 1)}</button>`).join('')}</div>
        <div class="fx g8 mt16">${ui.btn('Split this', { flex: 1, open: 'split-who' })}${ui.btn('New category', { flex: 1, open: 'category-new' })}</div>` },
    { name: 'One guess', note: 'One huge guess at a time: yes, or show the next.', cls: 'fixed',
      css: `.stage { flex: 1; display: flex; flex-direction: column; justify-content: center; align-items: center; text-align: center; min-height: 0; } .word { font-size: 54px; font-weight: 300; letter-spacing: -.05em; line-height: 1; color: var(--dye); } .stage .tile.lg { width: 120px; height: 120px; border-radius: 50%; } .stage .tile.lg svg { width: 48px; height: 48px; }`,
      html: () => `${ui.top('Not sorted', { actions: payMoreBtn() })}
        <div class="mid mt16"><p class="b">Ramesh Kumar</p><p class="mt12">${ui.num(payR.amount, 'n60')}</p><p class="s mt8">${payDayName(22)}, ${payR.time}</p></div>
        <div class="stage" data-guess></div>
        <div class="col g8"><button class="btn full w" data-yes></button><div class="fx g8">${ui.btn('Not that', { flex: 1, cls: 'nope' })}${ui.btn('All categories', { flex: 1, open: 'category-sheet' })}</div>${ui.btn('Split this payment', { kind: 'text', wide: 1, open: 'split-who' })}</div>`,
      mount(el, { back, say }) {
        const guesses = ['Groceries', 'Food', 'Personal', 'Bills', 'Health'];
        let i = 0;
        const paint = () => {
          const c = guesses[i];
          el.querySelector('[data-guess]').innerHTML = `<div style="${ui.dye(c)}display:grid;justify-items:center">${ui.cat(c, 'lg')}<p class="word mt24">${c}?</p><p class="p mt12">${i ? 'Another likely one' : 'Your last 4 to Ramesh were groceries'}</p></div>`;
          el.querySelector('[data-yes]').textContent = `Yes, ${c.toLowerCase()}`;
        };
        el.querySelector('[data-yes]').onclick = () => { const c = guesses[i]; back(); say(`Ramesh Kumar sorted as ${c.toLowerCase()}`); };
        el.querySelector('.nope').onclick = () => { i = (i + 1) % guesses.length; paint(); };
        paint();
      } },
    { name: 'Swipe to sort', note: 'Swipe the guess right to accept it, left to leave it for later, with undo.', cls: 'fixed',
      css: `.deck { flex: 1; min-height: 0; display: flex; margin: 16px 0 8px; position: relative; } .card5 { flex: 1; position: relative; user-select: none; cursor: grab; } .card5 .ask { height: 100%; } .word { font-size: 48px; font-weight: 300; letter-spacing: -.05em; line-height: 1; } .stamp { position: absolute; top: 18px; padding: 6px 14px; border: 1.5px solid var(--ink); border-radius: var(--r-ctl); font-weight: 500; font-size: 15px; opacity: 0; } .stamp.y { left: 18px; } .stamp.n { right: 18px; } .card5[data-lean=yes] .y, .card5[data-lean=no] .n { opacity: 1; }`,
      html: () => `${ui.top('Not sorted', { actions: payMoreBtn() })}
        <div class="mid mt8"><p class="b">Ramesh Kumar</p><p class="mt8">${ui.num(payR.amount, 'n60', { sign: '−' })}</p><p class="s mt4">${payDayName(22)}, ${payR.time} · HDFC ••4821</p></div>
        <div class="deck" data-deck></div>${ui.swipeHint('yes', 'later')}
        <div class="fx g8 mt12"><button class="btn f" data-later>Later</button><button class="btn full f" data-yes></button></div>
        <div class="fx bt g8 mt4">${ui.btn('Not that', { kind: 'text', cls: 'nope' })}${ui.btn('All categories', { kind: 'text', open: 'category-sheet' })}${ui.btn('Split', { kind: 'text', open: 'split-who' })}</div>`,
      mount(el, { go, back, say }) {
        const guesses = ['Groceries', 'Food', 'Personal', 'Bills', 'Health'];
        let i = payGuess, hand = null;
        const done = text => { back(); say(text, { label: 'Undo', run: () => { go('txn-unsorted'); say('Undone. Still not sorted.'); } }); };
        const paint = () => { // the same card as on Home, in the same colour
          const c = guesses[i], deck = el.querySelector('[data-deck]');
          deck.innerHTML = `<div class="card5">${ui.ask(askColour('Ramesh Kumar', c), `<span class="stamp y">Sort it</span><span class="stamp n">Later</span><p class="word" style="margin-top:auto">${c}?</p><p class="p mt12">${i ? 'Another likely one' : 'Your last 4 to Ramesh were groceries'}</p>`)}</div>`;
          el.querySelector('[data-yes]').textContent = `Yes, ${c.toLowerCase()}`;
          hand = swipeAnswer(deck.firstElementChild, { yes: () => { payGuess = 0; done(`Ramesh Kumar sorted as ${c.toLowerCase()}`); }, no: () => { payGuess = i; done('Ramesh Kumar left for later'); } });
        };
        el.querySelector('[data-yes]').onclick = () => hand.yes();
        el.querySelector('[data-later]').onclick = () => hand.no();
        el.querySelector('.nope').onclick = () => { payGuess = i = (i + 1) % guesses.length; paint(); };
        paint();
      } },
  ],
});

/* ---------- transfers and card bills ---------- */
const payNotSpend = () => ui.btn('Count it as spending', { wide: 1, back: 1, say: 'Now counted in your spending' });
const payAcc = (tile, name, sub) => `<div class="fx g12" style="min-height:64px">${ui.tile({ icon: tile })}<div><b class="b">${name}</b><p class="s">${sub}</p></div></div>`;

screen('txn-transfer', {
  title: 'Card bill', group: 'Payments', from: 'transactions',
  alts: [
    { name: 'From and to', note: 'Shows where the money went and why it is not spending.',
      css: `.flow { position: relative; } .flow .to { margin-left: 21px; width: 2px; height: 28px; background: var(--faint); }`,
      html: () => `${ui.top('Card bill', { actions: payMoreBtn() })}<p class="mt16">${ui.num(payBill.amount, 'n74')}</p><p class="p mt8">${payDate(21)}, ${payBill.time}</p>
        <div class="flow mt24">${payAcc('bank', 'HDFC Bank ••4821', 'From your savings')}<div class="to"></div>${payAcc('card', 'ICICI Bank ••7710', 'To your credit card')}</div>
        <div class="mt24" style="border-block:1px solid var(--line);padding:16px 0"><h2>Not counted as spending</h2><p class="p mt8">What you bought on the card is already counted. Counting the bill would count it twice.</p></div>
        <div class="mt24">${payNotSpend()}</div><div class="mt16">${payLine('message', 'View original SMS', 'data-open="original-sms"')}</div>` },
    { name: 'Your own money', note: 'One solid card says it only moved between your accounts.',
      css: `.mv { margin: 8px -8px 0; } .mv .acc { display: flex; justify-content: space-between; gap: 12px; padding: 14px 0; border-top: 1px solid var(--ask-line); }`,
      html: () => `${ui.top('Card bill', { actions: payMoreBtn() })}
        <div class="card ink mv"><p class="b">You paid your card</p><p class="num n74" style="margin:40px 0 12px">${money(payBill.amount)}</p><p class="p">${payDate(21)}, ${payBill.time}</p><div class="mt24"><div class="acc"><span class="soft">From</span><b class="b">HDFC Bank ••4821</b></div><div class="acc"><span class="soft">To</span><b class="b">ICICI card ••7710</b></div></div></div>
        <p class="say m mt24">Your December spending stays at ${money(SPENT)}.</p><p class="p mt12">The card’s own payments are what count.</p>
        <div class="mt24">${payNotSpend()}</div><div class="mid mt8">${ui.btn('View original SMS', { kind: 'text', open: 'original-sms' })}</div>` },
    { name: 'Both sides', note: 'Two sides of the entry and what each total does with it.',
      css: `.two { display: grid; grid-template-columns: 1fr 1fr; border-block: 1px solid var(--ink); } .two div { padding: 12px 0; } .two div + div { padding-left: 14px; border-left: 1px solid var(--line); } .ln { display: grid; grid-template-columns: 1fr auto auto; gap: 16px; align-items: center; min-height: 48px; border-bottom: 1px solid var(--line); font-size: 15px; } .hd { display: flex; justify-content: space-between; align-items: end; padding: 12px 0; gap: 12px; }`,
      html: () => `${ui.top('Card bill', { actions: payMoreBtn() })}<div class="hd"><div><h2>ICICI card bill</h2><p class="s">${payDate(21)}, ${payBill.time}</p></div>${ui.num(payBill.amount, 'n44')}</div>
        <div class="two"><div><p class="s">Out of</p><b class="b">HDFC Bank</b><p class="s">••4821 · Savings</p></div><div><p class="s">Into</p><b class="b">ICICI Bank</b><p class="s">••7710 · Credit card</p></div></div>
        ${ui.sec('December totals', 'This adds')}${[['Spent', SPENT], ['Received', RECEIVED], ['Food budget', spentOn('Food')]].map(([n, v]) => `<div class="ln tn"><span>${n}</span><span class="soft">${money(v)}</span><b class="b">${money(0)}</b></div>`).join('')}
        <div class="mt16">${ui.fact('Method', 'NEFT')}${ui.fact('Source', 'Bank SMS')}${payLine('message', 'View original SMS', 'data-open="original-sms"')}</div><div class="mt24">${payNotSpend()}</div>` },
    { name: 'Down the line', note: 'One tall path from your bank to your card.', cls: 'fixed',
      css: `.path { flex: 1; min-height: 0; display: flex; flex-direction: column; align-items: center; text-align: center; justify-content: center; } .path .ln { width: 2px; flex: 1; max-height: 90px; background: var(--faint); margin: 14px 0; }`,
      html: () => `${ui.top('Card bill', { actions: payMoreBtn() })}
        <div class="path">${ui.tile({ icon: 'bank' }, 'lg')}<p class="b mt12">HDFC Bank ••4821</p><div class="ln"></div><p class="num n74">${money(payBill.amount)}</p><p class="s mt8">${payDate(21)}, ${payBill.time}</p><div class="ln"></div>${ui.tile({ icon: 'card' }, 'lg')}<p class="b mt12">ICICI card ••7710</p></div>
        <p class="p mid" style="margin:8px 0 16px">Your own money moving. It is not in your spending.</p>${payNotSpend()}` },
  ],
});

/* ---------- more ---------- */
/** "Edit name and note" swaps the list for two fields. */
function payMore(el, { close, say }) {
  const main = el.querySelector('[data-main]'), form = el.querySelector('[data-form]');
  el.querySelector('[data-edit]').onclick = () => { main.hidden = true; form.hidden = false; };
  el.querySelector('[data-save]').onclick = () => { close(); say('Saved'); };
}
const payForm = () => `<div data-form hidden>${ui.field('Name', { value: 'Zomato' })}<div class="mt16">${ui.field('Note', { hint: 'Optional' })}</div><div class="mt24"><button class="btn full w" data-save>Save changes</button></div></div>`;
const PAY_MORE = [
  ['edit', 'Edit name and note', 'data-edit', 'How it shows in your lists'],
  ['tag', 'Change category', 'data-open="category-sheet"', 'Now in food'],
  ['split', 'Split this', 'data-open="split-who"', 'Share it with friends'],
  ['link', 'Link to another payment', 'data-go="linked"', 'Count two as one'],
  ['swap', 'Mark as self-transfer', 'data-close data-say="Marked as your own transfer"', 'Your own money moving'],
  ['eyeoff', 'Not a payment', 'data-close data-say="Left out of your totals"', 'Leaves your totals'],
  ['trash', 'Delete entry', 'data-open="dlg-delete-entry"', 'Removed from every total'],
];
const payMoreLine = ([i, t, attr], cls = '') => `<button class="ml ${cls}" ${attr}>${icon(i)}<span>${t}</span></button>`;
const PAY_ML = `.ml { display: flex; align-items: center; gap: 14px; width: 100%; min-height: 54px; } .ml + .ml { border-top: 1px solid var(--line); } .ml.bad { color: var(--danger); }`;

sheet('txn-more', {
  title: 'More', group: 'Payments', over: 'txn',
  alts: [
    { name: 'Plain list', note: 'Every action in one list, delete last and red.', css: PAY_ML,
      html: () => `<div data-main>${PAY_MORE.map((m, i) => payMoreLine(m, i === 6 ? 'bad' : '')).join('')}</div>${payForm()}`, mount: payMore },
    { name: 'Big buttons', note: 'The payment on top, the common actions as large squares.',
      css: PAY_ML + ` .grid { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; } .grid button { border-radius: var(--r-tile); background: var(--press); padding: 14px; min-height: 92px; display: flex; flex-direction: column; justify-content: space-between; gap: 10px; font-weight: 500; font-size: 15px; } .who { display: flex; align-items: center; gap: 12px; margin-bottom: 16px; }`,
      html: () => `<div data-main><div class="who">${ui.tile(payZ)}<div class="f1"><b class="b">Zomato</b><p class="s">${payDate(12)}</p></div>${ui.num(payZ.amount, 'n32')}</div><div class="grid">${PAY_MORE.slice(0, 4).map(([i, t, a]) => `<button ${a}>${icon(i)}${t}</button>`).join('')}</div><div class="mt12">${PAY_MORE.slice(4).map((m, i) => payMoreLine(m, i === 2 ? 'bad' : '')).join('')}</div></div>${payForm()}`, mount: payMore },
    { name: 'With reasons', note: 'Each action says what it will do to your money.',
      css: `.ln { display: grid; grid-template-columns: 1fr 18px; gap: 12px; align-items: center; width: 100%; min-height: 58px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln small { display: block; font-size: 13px; color: var(--soft); } .ln:first-child { border-top: 1px solid var(--ink); } .ln.bad b { color: var(--danger); }`,
      html: () => `<div data-main><p class="s tn" style="margin-bottom:10px">Zomato · ${money(payZ.amount)} · ${payDate(12)}</p>${PAY_MORE.map(([i, t, a, why], n) => `<button class="ln ${n === 6 ? 'bad' : ''}" ${a}><span><b class="b">${t}</b><small>${why}</small></span>${icon(i, 1)}</button>`).join('')}</div>${payForm()}`, mount: payMore },
    { name: 'Two first', note: 'Split and category are huge. The rest waits underneath.',
      css: PAY_ML + ` .big { display: flex; align-items: center; justify-content: space-between; width: 100%; min-height: 76px; font-size: 28px; font-weight: 300; letter-spacing: -.045em; border-bottom: 1px solid var(--line); } .rest { margin-top: 8px; } .rest .ml { min-height: 48px; font-size: 15px; color: var(--soft); } .rest .ml + .ml { border: 0; } .rest .ml.bad { color: var(--danger); }`,
      html: () => `<div data-main><button class="big" data-open="split-who">Split this${icon('split')}</button><button class="big" data-open="category-sheet">Change category${icon('tag')}</button><div class="rest">${[0, 3, 4, 5, 6].map(i => payMoreLine(PAY_MORE[i], i === 6 ? 'bad' : '')).join('')}</div></div>${payForm()}`, mount: payMore },
  ],
});

/* ---------- pick a category ---------- */
const payScope = () => `<div class="seg w" role="group"><button data-scope="1" aria-pressed="true">Always for Ramesh</button><button data-scope="0" aria-pressed="false">Just this one</button></div>`;
const payScopeNote = () => '<p class="s mt8" data-note>Every payment to Ramesh Kumar will use the category you pick.</p>';
const payFor = () => `<p class="s">Ramesh Kumar · ${money(payR.amount)} · ${payDate(22)}</p>`;
const payNewLine = () => `<button class="fx g12 b" data-new data-open="category-new" style="width:100%;min-height:54px">${icon('plus')}<span data-new-text>New category</span></button>`;
/** Scope, search and picking, over [data-cat] buttons. */
function payPick(el, { close, say }) {
  let always = true;
  const note = el.querySelector('[data-note]');
  for (const b of el.querySelectorAll('[data-scope]')) b.addEventListener('click', () => { always = b.dataset.scope === '1'; note.textContent = always ? 'Every payment to Ramesh Kumar will use the category you pick.' : 'Only this payment changes.'; });
  const sw = el.querySelector('[data-remember]');
  sw?.addEventListener('click', () => { always = sw.getAttribute('aria-checked') !== 'true'; });
  for (const b of el.querySelectorAll('[data-cat]')) b.addEventListener('click', () => { close(); say(always ? `Payments to Ramesh are now ${b.dataset.cat.toLowerCase()}` : paySorted(b.dataset.cat)); });
  const box = el.querySelector('input[type=search]'), made = el.querySelector('[data-new-text]');
  box?.addEventListener('input', e => {
    e.stopPropagation();
    const q = box.value.trim();
    for (const b of el.querySelectorAll('[data-cat]')) b.hidden = !b.dataset.cat.toLowerCase().includes(q.toLowerCase());
    if (made) made.textContent = q ? `Create “${q}”` : 'New category';
  });
}
const payOrder = () => [payCats.find(c => c.name === 'Groceries'), ...payCats.filter(c => c.name !== 'Groceries')];

sheet('category-sheet', {
  title: 'Choose a category', group: 'Payments', over: 'txn-unsorted', tall: true,
  alts: [
    { name: 'Search and list', note: 'Guess on top, one list, remember-for-this-person above it.',
      css: `.row .g { font-size: 13px; color: var(--soft); white-space: nowrap; }`,
      html: () => `${payFor()}<div class="mt8">${ui.find('Search or create a category')}</div><div class="mt16">${payScope()}${payScopeNote()}</div><div class="mt12">${payOrder().map((c, i) => `<button class="row" data-cat="${c.name}" style="min-height:60px">${payCatTile(c)}<span class="mm"><b>${c.name}</b></span>${i ? '' : '<span class="g">Fincy’s guess</span>'}</button>`).join('')}</div>${payNewLine()}`,
      mount: payPick },
    { name: 'Guess and grid', note: 'One tap accepts the guess. The rest are colour tiles.',
      css: `.grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; } .grid button { display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 8px; min-height: 86px; border-radius: var(--r-tile); background: color-mix(in srgb, var(--dye) 13%, transparent); font-size: 13px; font-weight: 500; min-width: 0; text-align: center; } .grid svg { color: var(--dye); } .guess { display: block; width: 100%; border-radius: var(--r-card); position: relative; overflow: hidden; background: var(--dye2); color: #140a04; } .guess canvas { position: absolute; inset: 0; } .guess > span { position: relative; display: flex; align-items: flex-end; justify-content: space-between; padding: 18px 20px; min-height: 104px; gap: 12px; }`,
      html: () => `<button class="guess" data-cat="Groceries" style="${ui.dye('Groceries')}">${ui.silk('Groceries')}<span><span>Fincy’s guess<br><b class="say m" style="display:block">Groceries</b></span><b class="b">Use it</b></span></button>
        <div class="mt12">${ui.find('Search or create a category')}</div><div class="grid mt12">${payOrder().slice(1).map(c => `<button data-cat="${c.name}" style="${ui.dye(c.dye)}">${icon(c.icon)}${c.name}</button>`).join('')}<button data-open="category-new">${icon('plus')}<span data-new-text>New category</span></button></div>
        <div class="fx bt g16 mt16" style="min-height:54px;border-top:1px solid var(--line)"><span>Remember for Ramesh</span><button class="tg" role="switch" data-remember aria-checked="true" aria-label="Remember for Ramesh"><i></i><b>Off</b><b>On</b></button></div>`,
      mount: payPick },
    { name: 'Two columns', note: 'All categories without scrolling, each with this month’s money.',
      css: `.tb { display: grid; grid-template-columns: 1fr 1fr; column-gap: 16px; border-top: 1px solid var(--ink); } .tb button { display: grid; grid-template-columns: 8px 1fr; column-gap: 10px; align-content: center; min-height: 56px; border-bottom: 1px solid var(--line); font-size: 15px; min-width: 0; } .tb i { width: 8px; height: 8px; background: var(--dye); align-self: center; } .tb small { grid-column: 2; font-size: 13px; color: var(--soft); white-space: nowrap; }`,
      html: () => `${payFor()}<div class="mt8">${ui.find('Search or create a category')}</div><div class="tb mt12">${payOrder().map((c, i) => `<button data-cat="${c.name}" style="${ui.dye(c.dye)}"><i></i><b class="b">${c.name}</b><small class="tn">${i ? money(Math.round(spentOn(c.name) / 100) * 100) : 'Fincy’s guess'}</small></button>`).join('')}</div>${payNewLine()}<div class="mt12">${payScope()}${payScopeNote()}</div>`,
      mount: payPick },
    { name: 'Spin to pick', note: 'Swipe big category cards, then confirm the one in front.',
      css: `.wheel { display: flex; gap: 12px; overflow-x: auto; scrollbar-width: none; scroll-snap-type: x mandatory; margin-inline: -20px; padding-inline: calc(50% - 110px); } .wheel::-webkit-scrollbar { display: none; } .wheel button { flex: none; width: 220px; height: 244px; scroll-snap-align: center; border-radius: var(--r-card); background: color-mix(in srgb, var(--dye) 14%, transparent); display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 16px; font-size: 24px; letter-spacing: -.03em; opacity: .4; transition: opacity .2s; } .wheel button.on { opacity: 1; } .wheel svg { width: 64px; height: 64px; color: var(--dye); stroke-width: 1.2; }`,
      html: () => `${payFor()}<div class="mt8">${ui.find('Search or create a category')}</div><div class="x wheel mt16">${payOrder().map(c => `<button data-spin="${c.name}" style="${ui.dye(c.dye)}">${icon(c.icon)}${c.name}</button>`).join('')}</div>
        <div class="mt16">${payScope()}${payScopeNote()}</div><div class="mt16"><button class="btn full w" data-use></button></div>${payNewLine()}`,
      mount(el, ctx) {
        const { close, say } = ctx, wheel = el.querySelector('.wheel'), cards = [...wheel.children], use = el.querySelector('[data-use]');
        payPick(el, ctx);
        let on = cards[0];
        const set = c => { on = c; for (const x of cards) x.classList.toggle('on', x === c); use.textContent = `Use ${c.dataset.spin.toLowerCase()}`; };
        const centre = c => wheel.scrollTo({ left: c.offsetLeft - cards[0].offsetLeft, behavior: 'smooth' });
        wheel.onscroll = () => { const step = cards[1].offsetLeft - cards[0].offsetLeft; set(cards.filter(c => !c.hidden)[Math.round(wheel.scrollLeft / (step || 232))] || on); };
        for (const c of cards) c.onclick = () => { set(c); centre(c); };
        el.querySelector('input').addEventListener('input', e => { const q = e.target.value.trim().toLowerCase(); for (const c of cards) c.hidden = !c.dataset.spin.toLowerCase().includes(q); const first = cards.find(c => !c.hidden); wheel.scrollLeft = 0; if (first) set(first); el.querySelector('[data-new-text]').textContent = q ? `Create “${e.target.value.trim()}”` : 'New category'; });
        use.onclick = () => { const all = el.querySelector('[data-scope="1"]').getAttribute('aria-pressed') === 'true', n = on.dataset.spin.toLowerCase(); close(); say(all ? `Payments to Ramesh are now ${n}` : paySorted(n)); };
        set(on);
      } },
  ],
});

/* ---------- new category ---------- */
const PAY_ICONS = ['gift', 'heart', 'food', 'cart', 'car', 'bag', 'bolt', 'key', 'ticket', 'repeat', 'person', 'star', 'home', 'globe', 'note', 'wallet', 'phone', 'sun'];
const payIconGrid = (n = 12) => `<div class="icons" role="group" aria-label="Icon">${PAY_ICONS.slice(0, n).map((x, i) => `<button data-icon="${x}" data-one="icon" aria-pressed="${!i}" aria-label="Icon ${i + 1}">${icon(x)}</button>`).join('')}</div>`;
const paySwatches = () => `<div class="sw" role="group" aria-label="Colour">${CATEGORIES.map((c, i) => `<button data-hue="${c}" data-one="hue" aria-pressed="${i === 3}" aria-label="Colour ${i + 1}" style="${ui.dye(c)}"><i></i></button>`).join('')}</div>`;
const PAY_PICKERS = `.icons { display: grid; grid-template-columns: repeat(6, 1fr); gap: 4px; } .icons button { height: 48px; display: grid; place-items: center; border-radius: var(--r-tile); } .icons [aria-pressed=true] { background: var(--ink); color: var(--page); } .sw { display: grid; grid-template-columns: repeat(5, 1fr); gap: 4px; justify-items: center; } .sw button { width: 48px; height: 48px; display: grid; place-items: center; border-radius: 50%; } .sw i { width: 34px; height: 34px; border-radius: 50%; background: var(--dye2); } .sw [aria-pressed=true] { box-shadow: inset 0 0 0 2px var(--ink); } .err { min-height: 18px; }`;
/** Live preview of name, icon and colour, then save. */
function payNewCat(el, { close, say }) {
  const name = el.querySelector('input'), err = el.querySelector('.err');
  let ic = PAY_ICONS[0], hue = CATEGORIES[3];
  const paint = () => {
    for (const p of el.querySelectorAll('[data-view-tile]')) { p.setAttribute('style', ui.dye(hue)); p.querySelector('path').setAttribute('d', PATHS[ic]); }
    for (const p of el.querySelectorAll('[data-view-name]')) p.textContent = name.value.trim() || 'New category';
    const silk = el.querySelector('canvas[data-silk]'); if (silk) { silk.dataset.silk = hue; silk.parentElement.setAttribute('style', ui.dye(hue)); Silk.soon(); }
  };
  name.addEventListener('input', () => { err.textContent = ''; paint(); });
  for (const b of el.querySelectorAll('[data-icon]')) b.addEventListener('click', () => { ic = b.dataset.icon; paint(); });
  for (const b of el.querySelectorAll('[data-hue]')) b.addEventListener('click', () => { hue = b.dataset.hue; paint(); });
  el.querySelector('[data-save]').onclick = () => {
    const v = name.value.trim();
    if (!v || payCats.some(c => c.name.toLowerCase() === v.toLowerCase())) { err.textContent = v ? 'You already have a category with that name.' : 'Give it a name.'; return; }
    close(); say('Category added');
  };
  paint();
}
const payCatName = () => ui.field('Name', { hint: 'Up to 24 characters' }).replace('<input', '<input maxlength="24"');
const paySave = (cls = '') => `<button class="btn full w ${cls}" data-save>Save category</button>`;
const payPreview = () => `<div class="fx g12" style="min-height:64px"><span class="tile dyed" data-view-tile>${icon('gift')}</span><b class="b f1" data-view-name></b><span class="tn soft">${money(0)}</span></div>`;

sheet('category-new', {
  title: 'New category', group: 'Payments', over: 'category-manage', tall: true,
  alts: [
    { name: 'Short form', note: 'Name, icon, colour, with the row as it will look.', css: PAY_PICKERS,
      html: () => `${payCatName()}<p class="err mt4"></p><p class="s mt8">Icon</p><div class="mt8">${payIconGrid()}</div><p class="s mt16">Colour</p><div class="mt8">${paySwatches()}</div><div class="mt12" style="border-block:1px solid var(--line)">${payPreview()}</div><div class="mt16">${paySave()}</div>`,
      mount: payNewCat },
    { name: 'Live card', note: 'A coloured card changes as you choose.',
      css: PAY_PICKERS + ` .pv { margin: 0 -8px; border-radius: var(--r-card); position: relative; overflow: hidden; background: var(--dye2); color: #140a04; } .pv canvas { position: absolute; inset: 0; } .pv > div { position: relative; padding: 18px 20px; min-height: 132px; display: flex; flex-direction: column; justify-content: space-between; gap: 16px; }`,
      html: () => `<div class="pv" style="${ui.dye('Shopping')}">${ui.silk('Shopping')}<div><span data-view-tile>${icon('gift')}</span><p class="say m" data-view-name style="overflow-wrap:anywhere"></p></div></div>
        <div class="mt16">${payCatName()}<p class="err mt4"></p></div>${paySwatches()}<div class="mt16">${payIconGrid()}</div><div class="mt16">${paySave()}</div>`,
      mount: payNewCat },
    { name: 'All choices', note: 'Every icon and colour in view, set out as a form sheet.',
      css: PAY_PICKERS + ` .hd { display: flex; justify-content: space-between; border-top: 1px solid var(--ink); padding: 10px 0 8px; margin-top: 12px; font-size: 13px; color: var(--soft); } .icons { gap: 0; } .icons button { border-radius: 0; height: 48px; border-bottom: 1px solid var(--line); } .sw { grid-template-columns: repeat(5, 1fr); } .sw i { border-radius: 4px; width: 48px; height: 24px; } .sw button { width: 100%; border-radius: 8px; height: 44px; }`,
      html: () => `${payCatName()}<p class="err mt4"></p><div class="hd"><span>Icon</span><span>18</span></div>${payIconGrid(18)}<div class="hd"><span>Colour</span><span>10</span></div>${paySwatches()}<div class="hd"><span>In your lists</span></div>${payPreview()}<div class="mt12">${paySave()}</div>`,
      mount: payNewCat },
    { name: 'Three steps', note: 'Name it, give it an icon, give it a colour.',
      css: PAY_PICKERS + ` .big { display: grid; justify-items: center; gap: 12px; padding: 16px 0 20px; text-align: center; } .big .tile { width: 112px; height: 112px; border-radius: 50%; } .big .tile svg { width: 46px; height: 46px; } .icons { grid-template-columns: repeat(4, 1fr); } .icons button { height: 56px; } .sw { gap: 16px 4px; } .pane { min-height: 236px; }`,
      html: () => `<div class="big"><span class="tile dyed" data-view-tile>${icon('gift')}</span><b class="say m" data-view-name style="max-width:100%;overflow-wrap:anywhere"></b></div>
        ${ui.tabs([{ label: 'Name', show: 'n' }, { label: 'Icon', show: 'i' }, { label: 'Colour', show: 'c' }])}<div class="pane mt16">${ui.panel('n', payCatName() + '<p class="p mt12">Short names fit best in lists and budgets.</p>', true)}${ui.panel('i', payIconGrid(16))}${ui.panel('c', paySwatches())}</div><p class="err mid"></p><div class="mt12">${paySave()}</div>`,
      mount: payNewCat },
    { name: 'Emoji and wheel', note: 'Any emoji or character as the icon, and any colour from a wheel.',
      css: PAY_PICKERS + ` .pv { display: flex; align-items: center; gap: 14px; padding: 12px 14px; border-radius: var(--r-tile); background: color-mix(in srgb, var(--dye) 13%, transparent); } .pv .tile { width: 56px; height: 56px; } .pv b { display: block; color: var(--dye); overflow-wrap: anywhere; line-height: 1.1; }
        .own { display: flex; align-items: center; gap: 4px; margin-top: 8px; } .own input { width: 56px; height: 48px; flex: none; margin-right: 8px; text-align: center; font-size: 24px; outline: 0; border-radius: var(--r-tile); border: 1px dashed var(--soft); color: var(--ink); background: none; } .own input:focus { border-style: solid; border-color: var(--ink); } .own input[data-on=true] { border: 2px solid var(--ink); } .own button { flex: 1; text-align: center; height: 48px; min-width: 0; font-size: 22px; border-radius: var(--r-tile); background: var(--press); }
        .pick { display: flex; gap: 18px; align-items: center; justify-content: space-between; } .wheel { position: relative; width: 176px; height: 176px; flex: none; border-radius: 50%; touch-action: none; cursor: crosshair; background: radial-gradient(closest-side, hsl(0 0% 62%), hsl(0 0% 62% / 0)), conic-gradient(${[0, 60, 120, 180, 240, 300, 360].map(h => `hsl(${h} 85% 55%)`).join(', ')}); } .knob { position: absolute; width: 28px; height: 28px; margin: -14px; border-radius: 50%; border: 3px solid var(--ink); outline: 1.5px solid var(--page); pointer-events: none; }
        .pigs { display: grid; grid-template-columns: repeat(3, 44px); gap: 4px; } .pigs button { height: 44px; display: grid; place-items: center; } .pigs i { width: 32px; height: 32px; border-radius: 50%; background: var(--dye2); }
        input[type=range] { appearance: none; -webkit-appearance: none; width: 100%; height: 44px; background: none; } input[type=range]::-webkit-slider-runnable-track { height: 14px; border-radius: 7px; background: var(--track); } input[type=range]::-webkit-slider-thumb { -webkit-appearance: none; width: 28px; height: 28px; margin-top: -7px; border-radius: 50%; background: var(--page); border: 3px solid var(--ink); }
        .pane { min-height: 260px; }`,
      html: () => `<div class="pv" data-view><span class="tile dyed" data-mark="30"></span><span class="f1"><b class="say m" data-view-name></b><span class="s">New category</span></span></div>
        <div class="fx g12 mt4" data-view style="min-height:60px;border-bottom:1px solid var(--line)"><span class="tile dyed" data-mark="22"></span><span class="f1" style="min-width:0"><b class="b">Meena Tailor</b><br><span class="s" style="display:block;overflow:hidden;white-space:nowrap;text-overflow:ellipsis"><span data-view-name style="color:var(--dye)"></span> · 4:45 pm</span></span><span class="tn">−${money(45000)}</span></div>
        <div class="mt12">${payCatName().replace('<input', '<input data-name')}<p class="err mt4"></p></div>
        ${ui.seg([{ label: 'Icon', show: 'i' }, { label: 'Colour', show: 'c' }], 0, { wide: 1 })}
        <div class="pane mt12">${ui.panel('i', `${payIconGrid(12)}<p class="s mt12">Or use an emoji or any keyboard character</p><div class="own"><input data-emoji aria-label="Use an emoji" placeholder="+" autocomplete="off">${payEmoji.map((e, i) => `<button data-try aria-label="Suggested emoji ${i + 1}">${e}</button>`).join('')}</div>`, true)}
        ${ui.panel('c', `<div class="pick"><div class="wheel" tabindex="0" role="slider" aria-label="Colour wheel. Left and right change the colour, up and down its strength" aria-valuemin="0" aria-valuemax="359"><span class="knob"></span></div><div class="pigs" role="group" aria-label="Suggested colours">${CATEGORIES.slice(0, 9).map((c, i) => `<button data-pig="${c}" aria-label="Suggested colour ${i + 1}" style="${ui.dye(c)}"><i></i></button>`).join('')}</div></div><input class="mt8" type="range" min="18" max="84" aria-label="Brightness"><p class="s" data-note role="status" style="min-height:18px"></p>`)}</div>
        <div class="mt8">${paySave()}</div>`,
      mount: payAnyCat },
  ],
});

/* ---------- any emoji, any colour ---------- */
/** The first character as a person sees it, so a joined emoji stays whole. */
const payFirstChar = text => { const t = text.trim(); return t ? [...new Intl.Segmenter().segment(t)][0].segment : ''; };
const payEmoji = [[0x1F381], [0x1F436], [0x2708, 0xFE0F], [0x1F393], [0x1F468, 0x200D, 0x1F373]].map(c => String.fromCodePoint(...c));
const payLum = ([h, s, l]) => { const a = s / 100 * Math.min(l, 100 - l) / 100, ch = n => { const k = (n + h / 30) % 12, v = l / 100 - a * Math.max(-1, Math.min(k - 3, 9 - k, 1)); return v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4; }; return .2126 * ch(0) + .7152 * ch(8) + .0722 * ch(4); };
const payHexHsl = hex => { const [r, g, b] = [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16) / 255), max = Math.max(r, g, b), min = Math.min(r, g, b), d = max - min, l = (max + min) / 2; const h = !d ? 0 : max === r ? ((g - b) / d + 6) % 6 : max === g ? (b - r) / d + 2 : (r - g) / d + 4; return [Math.round(h * 60), Math.round(d ? d / (1 - Math.abs(2 * l - 1)) * 100 : 0), Math.round(l * 100)]; };
/** The same hue at a lightness that can be read on the page (contrast 4.5 to 1). */
function payReadable([h, s, l]) {
  const paper = isPaper(), page = payLum(payHexHsl(root.style.getPropertyValue('--page').trim())), ok = v => { const c = payLum([h, s, v]); return (Math.max(c, page) + .05) / (Math.min(c, page) + .05) >= 4.5; };
  let v = l; while (!ok(v) && v > 0 && v < 100) v += paper ? -1 : 1;
  return v;
}
function payAnyCat(el, { close, say }) {
  const $ = s => el.querySelector(s), name = $('[data-name]'), err = $('.err'), own = $('[data-emoji]'), wheel = $('.wheel'), knob = $('.knob'), light = $('input[type=range]');
  let mark = { icon: PAY_ICONS[0] }, hsl = payHexHsl(dyeOf('Shopping')[1]);
  const paint = () => {
    const [h, s, l] = hsl, seen = payReadable(hsl), col = v => `hsl(${h} ${s}% ${v}%)`;
    const vars = `--dye:${col(seen)};--dye1:${col(Math.min(l, 42))};--dye2:${col(Math.max(l, 66))};--dye-ink:hsl(0 0% ${isPaper() ? 100 : 6}%);`;
    for (const n of el.querySelectorAll('[data-view]')) n.setAttribute('style', vars);
    for (const n of el.querySelectorAll('[data-mark]')) n.innerHTML = mark.emoji ? `<span style="font-size:${n.dataset.mark}px;line-height:1">${esc(mark.emoji)}</span>` : icon(mark.icon);
    for (const n of el.querySelectorAll('[data-view-name]')) n.textContent = name.value.trim() || 'New category';
    const turn = h * Math.PI / 180; knob.style.left = 50 + Math.sin(turn) * s / 2 + '%'; knob.style.top = 50 - Math.cos(turn) * s / 2 + '%'; knob.style.background = col(l);
    wheel.setAttribute('aria-valuenow', h); wheel.setAttribute('aria-valuetext', `Hue ${h}, strength ${s} percent`);
    light.value = l; light.style.setProperty('--track', `linear-gradient(90deg, ${col(18)}, ${col(50)}, ${col(84)})`);
    $('[data-note]').textContent = Math.abs(seen - l) > 3 ? `Shown ${seen < l ? 'darker' : 'lighter'} here so it stays readable.` : '';
  };
  const setIcon = (next, from) => { mark = next; for (const b of el.querySelectorAll('[data-icon]')) b.setAttribute('aria-pressed', b.dataset.icon === mark.icon); if (from !== own) own.value = mark.emoji || ''; own.setAttribute('data-on', !!mark.emoji); paint(); };
  for (const b of el.querySelectorAll('[data-icon]')) b.addEventListener('click', () => setTimeout(setIcon, 0, { icon: b.dataset.icon }));
  own.addEventListener('input', e => { e.stopPropagation(); if (e.isComposing) return; const c = payFirstChar(own.value); own.value = c; setIcon(c ? { emoji: c } : { icon: PAY_ICONS[0] }, own); });
  own.addEventListener('focus', () => own.select());
  for (const b of el.querySelectorAll('[data-try]')) b.onclick = () => setIcon({ emoji: b.textContent });
  const spot = e => { const r = wheel.getBoundingClientRect(), x = e.clientX - r.left - r.width / 2, y = e.clientY - r.top - r.height / 2; hsl = [Math.round((Math.atan2(x, -y) * 180 / Math.PI + 360) % 360), Math.round(Math.min(1, Math.hypot(x, y) / (r.width / 2)) * 100), hsl[2]]; paint(); };
  let held = false;
  wheel.onpointerdown = e => { held = true; wheel.setPointerCapture(e.pointerId); spot(e); };
  wheel.onpointermove = e => { if (held) spot(e); };
  wheel.onpointerup = wheel.onpointercancel = () => { held = false; };
  wheel.onkeydown = e => { const by = { ArrowLeft: [-6, 0], ArrowRight: [6, 0], ArrowUp: [0, 5], ArrowDown: [0, -5] }[e.key]; if (!by) return; e.preventDefault(); hsl = [(hsl[0] + by[0] + 360) % 360, Math.max(0, Math.min(100, hsl[1] + by[1])), hsl[2]]; paint(); };
  light.addEventListener('input', () => { hsl = [hsl[0], hsl[1], +light.value]; paint(); });
  for (const b of el.querySelectorAll('[data-pig]')) b.onclick = () => { hsl = payHexHsl(dyeOf(b.dataset.pig)[1]); paint(); };
  name.addEventListener('input', () => { err.textContent = ''; paint(); });
  $('[data-save]').onclick = () => {
    const v = name.value.trim();
    if (!v || payCats.some(c => c.name.toLowerCase() === v.toLowerCase())) { err.textContent = v ? 'You already have a category with that name.' : 'Give it a name.'; name.focus(); return; }
    close(); say(`${v} added`);
  };
  paint();
}

/* ---------- manage categories ---------- */
const payStats = c => BY_CATEGORY.find(x => x.category === c.name) || { amount: 0, count: 0 };
const payIsOwn = c => payCustom.includes(c);
const payAddIb = () => ui.ib('plus', 'New category', { open: 'category-new' });
const payRegRow = c => `<div class="ln tn" style="${ui.dye(c.dye)}"><span class="n"><i></i><span>${c.name}</span></span><span class="soft">${payStats(c).count}</span><span>${money(Math.round(payStats(c).amount / 100) * 100)}</span>${ui.toggle(true, 'Show ' + c.name)}</div>`;
/** Hide, edit and delete for the picked [data-row]. */
const payActs = () => `<div class="acts"><button class="btn sm" data-hide>${icon('eyeoff', 1)}<span>Hide</span></button>${ui.btn('Edit', { small: 1, open: 'category-new', icon: 'edit' })}${ui.btn('Delete', { small: 1, kind: 'bad', open: 'dlg-delete-category', icon: 'trash', cls: 'del' })}</div>`;
function payHide(el, scope, { say }) {
  const hide = scope.querySelector('[data-hide]');
  hide.onclick = () => { const off = scope.classList.toggle('off'); hide.querySelector('span').textContent = off ? 'Show' : 'Hide'; say(off ? 'Hidden from your lists' : 'Back in your lists'); };
}

screen('category-manage', {
  title: 'Categories', group: 'Payments', from: 'settings',
  alts: [
    { name: 'Open list', note: 'Tap a category and its actions open under it.',
      css: `.acts { display: flex; gap: 8px; padding: 4px 0 14px 58px; flex-wrap: wrap; } .item.off .row { opacity: .45; } .item:not(.open) .acts { display: none; } .item:not(.open) .row > svg { rotate: 0deg; } .item.open .row > svg { rotate: 180deg; }`,
      html: () => `${ui.top('Categories', { actions: payAddIb() })}<p class="p mt8">Hide the ones you never use. Make your own for the rest.</p>
        ${[['Your own', payCustom], ['Built in', payCats.filter(c => !payIsOwn(c))]].map(([h, list]) => ui.sec(h) + list.map(c => `<div class="item"><button class="row">${payCatTile(c)}<span class="mm"><b>${c.name}</b><small>${payN(payStats(c).count)} in December</small></span>${icon('down', 1)}</button>${payActs().replace(payIsOwn(c) ? '∅' : /<button class="btn bad.*?<\/button>/s, '')}</div>`).join('')).join('')}
        <div class="mt24">${ui.btn('New category', { wide: 1, open: 'category-new', icon: 'plus' })}</div>`,
      mount(el, ctx) { for (const it of el.querySelectorAll('.item')) { it.querySelector('.row').onclick = () => { const was = it.classList.contains('open'); for (const x of el.querySelectorAll('.item')) x.classList.remove('open'); it.classList.toggle('open', !was); }; payHide(el, it, ctx); } } },
    { name: 'Colour wall', note: 'All your colours at once. Pick a tile to change it.', cls: 'fixed',
      css: `.wall { flex: 1; min-height: 0; display: grid; grid-template-columns: repeat(3, 1fr); grid-auto-rows: 1fr; gap: 8px; margin: 12px 0; } .wall button { border-radius: var(--r-tile); background: var(--dye2); color: #140a04; padding: 10px 8px; display: flex; flex-direction: column; justify-content: space-between; min-width: 0; overflow: hidden; } .wall b { font-weight: 500; font-size: 13px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; } .wall button[aria-pressed=true] { box-shadow: inset 0 0 0 3px var(--ink); } .wall button.off { background: transparent; color: var(--soft); box-shadow: inset 0 0 0 1px var(--faint); } .acts { display: flex; gap: 8px; } .acts .btn { flex: 1; } .acts .del[disabled] { visibility: visible; }`,
      html: () => `${ui.top('Categories', { actions: payAddIb() })}<div class="wall" role="group">${payCats.map((c, i) => `<button data-row="${i}" data-one="wall" aria-pressed="${i === 10}" style="${ui.dye(c.dye)}">${icon(c.icon)}<b>${c.name}</b></button>`).join('')}</div>
        <p class="s mid" data-about style="margin-bottom:10px"></p>${payActs()}`,
      mount(el, { say }) {
        const tiles = [...el.querySelectorAll('[data-row]')], hide = el.querySelector('[data-hide]'), del = el.querySelector('.del'), about = el.querySelector('[data-about]');
        let on = tiles[10];
        const paint = () => { const c = payCats[on.dataset.row]; about.textContent = `${c.name}: ${payN(payStats(c).count)} in December${payIsOwn(c) ? ', made by you' : ''}`; del.disabled = !payIsOwn(c); hide.querySelector('span').textContent = on.classList.contains('off') ? 'Show' : 'Hide'; };
        for (const t of tiles) t.onclick = () => { on = t; paint(); };
        hide.onclick = () => { const off = on.classList.toggle('off'); paint(); say(off ? 'Hidden from your lists' : 'Back in your lists'); };
        paint();
      } },
    { name: 'Register', note: 'Count, money and show-or-hide for every category in one table.',
      css: `.ln { display: grid; grid-template-columns: 1fr 34px 82px 52px; gap: 10px; align-items: center; min-height: 52px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln > :nth-child(2), .ln > :nth-child(3) { text-align: right; } .ln .n { display: flex; align-items: center; gap: 10px; min-width: 0; min-height: 44px; } .ln .n i { width: 8px; height: 8px; background: var(--dye); flex: none; } .hd { min-height: 32px; font-size: 13px; color: var(--soft); border-bottom: 1px solid var(--ink); }`,
      html: () => `${ui.top('Categories', { actions: payAddIb() })}<div class="ln hd mt8"><span>Category</span><span>No.</span><span>Spent</span><span>Show</span></div>
        ${payCats.filter(c => !payIsOwn(c)).sort((a, b) => payStats(b).amount - payStats(a).amount).map(payRegRow).join('')}
        ${ui.sec('Your own')}${payCustom.map(c => `${payRegRow(c)}<div class="fx g16" style="justify-content:flex-end"><button class="go" data-open="category-new">Edit</button><button class="go" data-open="dlg-delete-category" style="color:var(--danger)">Delete</button></div>`).join('')}
        <div class="mt24">${ui.btn('New category', { wide: 1, open: 'category-new', icon: 'plus' })}</div>` },
    { name: 'One at a time', note: 'Swipe through categories and see what each one holds.', cls: 'fixed',
      css: `.deck { flex: 1; min-height: 0; display: flex; gap: 12px; overflow-x: auto; scroll-snap-type: x mandatory; scrollbar-width: none; margin: 16px -20px 8px; padding-inline: 28px; scroll-padding-inline: 28px; } .deck::-webkit-scrollbar { display: none; } .cd { flex: none; width: calc(100% - 20px); scroll-snap-align: center; border-radius: var(--r-card); background: color-mix(in srgb, var(--dye) 13%, transparent); padding: 24px 20px 20px; display: flex; flex-direction: column; } .cd > svg { width: 56px; height: 56px; color: var(--dye); stroke-width: 1.2; } .cd.off { background: none; box-shadow: inset 0 0 0 1px var(--faint); } .cd.off > svg { color: var(--soft); } .acts { display: flex; gap: 8px; margin-top: 20px; } .acts .btn { flex: 1; padding: 0 8px; }`,
      html: () => `${ui.top('Categories', { actions: payAddIb() })}<div class="x deck">${[...payCustom, ...payCats.filter(c => !payIsOwn(c))].map(c => `<article class="cd" style="${ui.dye(c.dye)}">${icon(c.icon)}<h2 class="say xl mt16">${c.name}</h2><p class="p mt8">${payIsOwn(c) ? 'Made by you' : 'Built in'}</p><div class="grow"><p class="num n60">${money(Math.round(payStats(c).amount / 100) * 100)}</p><p class="s mt8">${payN(payStats(c).count)} in December</p>${payIsOwn(c) ? payActs() : payActs().replace(/<button class="btn bad.*?<\/button>/s, '')}</div></article>`).join('')}</div>
        <p class="s mid">Swipe for the next one</p><div class="mt12">${ui.btn('New category', { wide: 1, open: 'category-new', icon: 'plus' })}</div>`,
      mount(el, ctx) { for (const c of el.querySelectorAll('.cd')) payHide(el, c, ctx); } },
  ],
});

/* ---------- original SMS ---------- */
const paySmsMarked = () => `<mark data-f="Amount">${money(87600)}</mark> debited from <mark data-f="Account">HDFC Bank A/c XX4821</mark> on <mark data-f="Date">12-12-26</mark> to VPA <mark data-f="Paid to">zomato@hdfcbank</mark>. UPI Ref 634712908841. Not you? Call 18002586161.`;
const PAY_MARK = `mark { background: none; color: inherit; border-bottom: 2px solid var(--dye); }`;
const paySmsNote = () => '<p class="s mt16">Read from your phone just now. Fincy doesn’t keep a copy.</p>';

sheet('original-sms', {
  title: 'Original SMS', group: 'Payments', over: 'txn',
  alts: [
    { name: 'The message', note: 'The text as it came, with what Fincy read underlined.', css: PAY_MARK,
      html: () => `<div style="${ui.dye('Food')}"><div class="fx bt g12 s"><span>From VM-HDFCBK</span><span>${payDate(12)}, ${payZ.time}</span></div><p class="mt12" style="font-size:20px;line-height:1.55;letter-spacing:-.01em">${paySmsMarked()}</p></div>${paySmsNote()}<div class="mt16">${ui.btn('Copy message', { wide: 1, icon: 'copy', say: 'Message copied' })}</div>` },
    { name: 'As received', note: 'It looks like the message on your phone.',
      css: `.bub { background: var(--ask); color: var(--ask-ink); border-radius: 22px 22px 22px 4px; padding: 18px; font-size: 17px; line-height: 1.5; margin-right: 24px; overflow-wrap: anywhere; } mark { background: var(--dye2); color: #140a04; border-radius: 3px; padding: 0 2px; }`,
      html: () => `<div style="${ui.dye('Food')}"><div class="fx g12">${ui.tile({ icon: 'bank' })}<div><b class="b">VM-HDFCBK</b><p class="s">${payDate(12)}, ${payZ.time}</p></div></div><div class="bub mt16">${paySmsMarked()}</div></div>${paySmsNote()}
        <div class="fx g8 mt16">${ui.btn('Copy', { flex: 1, icon: 'copy', say: 'Message copied' })}${ui.btn('Read it wrong?', { flex: 1, open: 'txn-more' })}</div>` },
    { name: 'Read out', note: 'Each thing Fincy took from the message, line by line.',
      css: `.ln { display: grid; grid-template-columns: 92px 1fr; gap: 12px; align-items: center; min-height: 46px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln span:first-child { color: var(--soft); font-size: 13px; } .raw { border-block: 1px solid var(--ink); padding: 12px 0; font-size: 13px; line-height: 1.6; color: var(--soft); overflow-wrap: anywhere; } mark { background: none; color: var(--ink); font-weight: 500; }`,
      html: () => `<p class="raw">${paySmsMarked()}</p>${[['Amount', money(87600)], ['Paid to', 'Zomato'], ['UPI ID', 'zomato@hdfcbank'], ['Account', 'HDFC Bank ••4821'], ['Date', payDate(12)], ['Reference', '634712908841'], ['From', 'VM-HDFCBK'], ['Received', `${payDate(12)}, ${payZ.time}`]].map(([a, b]) => `<div class="ln tn"><span>${a}</span><span>${b}</span></div>`).join('')}${paySmsNote()}` },
    { name: 'Tap a word', note: 'Large type. Tap an underlined part to see how it was read.',
      css: `.msg { font-size: 26px; font-weight: 300; letter-spacing: -.025em; line-height: 1.5; color: var(--soft); overflow-wrap: anywhere; } mark { background: none; color: var(--ink); border-bottom: 2px solid var(--dye); cursor: pointer; padding: 6px 0 1px; } mark.on { background: var(--ink); color: var(--page); } .is { min-height: 76px; border-block: 1px solid var(--line); margin-top: 20px; display: flex; flex-direction: column; justify-content: center; }`,
      html: () => `<div style="${ui.dye('Food')}"><p class="msg">${paySmsMarked()}</p></div><div class="is"><p class="s" data-k></p><p class="say m" data-v></p></div><p class="s mt12">VM-HDFCBK · ${payDate(12)}, ${payZ.time}</p>${paySmsNote()}`,
      mount(el) {
        const marks = [...el.querySelectorAll('mark')], read = { Amount: money(87600), Account: 'HDFC Bank ••4821', Date: payDate(12), 'Paid to': 'Zomato' };
        const set = m => { for (const x of marks) x.classList.toggle('on', x === m); el.querySelector('[data-k]').textContent = m.dataset.f; el.querySelector('[data-v]').innerHTML = read[m.dataset.f]; };
        for (const m of marks) m.onclick = () => set(m);
        set(marks[3]);
      } },
  ],
});

/* ---------- what kind of money ---------- */
const paySaved = k => `Saved as ${k.name.toLowerCase()}`;
const payWho = () => `<p class="s">Northwind Pay · +${money(paySal.amount)} · ${payDate(1)}</p>`;
const payNextTime = '<p class="s mt16">Next time Northwind Pay pays you, Fincy sorts it the same way.</p>';
const payMyKinds = []; // kinds made in the sheet, kept until the page is reloaded
const payKindBtn = k => `data-close data-say="${paySaved(k)}"`;

sheet('income-sheet', {
  title: 'What was this money?', group: 'Payments', over: 'txn-received', tall: true,
  alts: [
    { name: 'Plain choices', note: 'One list, each with a line on what it means.',
      html: () => `${payWho()}<div class="mt8">${payKinds.map((k, i) => `<button class="row" ${payKindBtn(k)}>${payCatTile(k)}<span class="mm"><b>${k.name}</b><small>${k.why}</small></span>${i ? '' : icon('check')}</button>`).join('')}</div>${payNextTime}` },
    { name: 'Colour tiles', note: 'Large tiles, split into income and not income.',
      css: `.grid { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; } .grid button { min-height: 88px; border-radius: var(--r-tile); background: color-mix(in srgb, var(--dye) 13%, transparent); padding: 14px; display: flex; flex-direction: column; justify-content: space-between; gap: 10px; font-weight: 500; font-size: 15px; line-height: 1.2; } .grid svg { color: var(--dye); } .grid [aria-pressed=true] { box-shadow: inset 0 0 0 2px var(--ink); }`,
      html: () => `${payWho()}${[['Counts as income', true], ['Not income', false]].map(([h, c]) => `<p class="s mt16">${h}</p><div class="grid mt8">${payKinds.filter(k => k.counts === c).map(k => `<button ${payKindBtn(k)} style="${ui.dye(k.dye)}" aria-pressed="${k.name === 'Salary'}">${icon(k.icon)}${k.name}</button>`).join('')}</div>`).join('')}${payNextTime}` },
    { name: 'Effect table', note: 'Shows what each choice does to December’s income.',
      css: `.ln { display: grid; grid-template-columns: 1fr auto; gap: 12px; align-items: center; width: 100%; min-height: 54px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln small { display: block; font-size: 13px; color: var(--soft); } .hd { min-height: 34px; font-size: 13px; color: var(--soft); border-bottom: 1px solid var(--ink); } .ln > span:last-child { text-align: right; } .ln.on { background: var(--press); box-shadow: 0 0 0 8px var(--press); border-radius: 2px; }`,
      html: () => `${payWho()}<div class="ln hd mt8"><span>Kind</span><span>December income</span></div>${payKinds.map((k, i) => `<button class="ln tn ${i ? '' : 'on'}" ${payKindBtn(k)}><span><b class="b">${k.name}</b><small>${k.why}</small></span><span class="${k.counts ? '' : 'soft'}">${money(k.counts ? RECEIVED : RECEIVED - paySal.amount)}</span></button>`).join('')}${payNextTime}` },
    { name: 'Two steps', note: 'First: is it yours to keep? Then only the fitting answers.',
      css: `.big { display: block; width: 100%; padding: 20px 0; border-bottom: 1px solid var(--line); } .big b { display: flex; justify-content: space-between; align-items: center; font-size: 34px; font-weight: 300; letter-spacing: -.045em; }`,
      html: () => `${payWho()}<div data-step="q"><h2 class="say mt16">Is this money yours to keep?</h2><div class="mt16"><button class="big" data-to="y"><b>Yes${icon('next')}</b><span class="p">Salary, refund, gift</span></button><button class="big" data-to="n"><b>No${icon('next')}</b><span class="p">Borrowed, or your own money moving</span></button></div></div>
        ${[['y', true], ['n', false]].map(([s, c]) => `<div data-step="${s}" hidden><button class="go mt8" data-to="q">Start again</button>${payKinds.filter(k => k.counts === c).map(k => `<button class="big" ${payKindBtn(k)}><b>${k.name}${icon(k.icon)}</b><span class="p">${k.why}</span></button>`).join('')}</div>`).join('')}${payNextTime}`,
      mount(el) { for (const b of el.querySelectorAll('[data-to]')) b.onclick = () => { for (const s of el.querySelectorAll('[data-step]')) s.hidden = s.dataset.step !== b.dataset.to; }; } },
    { name: 'Add a kind', note: 'The colour tiles, with a new kind of money you can make right here.',
      css: `.grid { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; } .grid button { min-height: 84px; min-width: 0; border-radius: var(--r-tile); background: color-mix(in srgb, var(--dye) 13%, transparent); padding: 14px; display: flex; flex-direction: column; justify-content: space-between; gap: 10px; font-weight: 500; font-size: 15px; line-height: 1.2; overflow-wrap: anywhere; } .grid svg { color: var(--dye); } .grid [aria-pressed=true] { box-shadow: inset 0 0 0 2px var(--ink); } .new { width: 100%; min-height: 56px; display: flex; align-items: center; justify-content: center; gap: 8px; border: 1px dashed var(--soft); border-radius: var(--r-tile); font-weight: 500; font-size: 15px; } .icons { display: grid; grid-template-columns: repeat(6, 1fr); gap: 4px; } .icons button { height: 48px; display: grid; place-items: center; border-radius: var(--r-tile); } .icons [aria-pressed=true] { background: var(--ink); color: var(--page); }`,
      html: () => `${payWho()}<div data-tiles></div>
        <div data-form hidden><h2 class="say m mt16">New kind of money</h2><div class="mt16">${ui.field('Name', { hint: 'Rent from tenant' }).replace('<input', '<input maxlength="24"')}<p class="err mt4" style="min-height:18px"></p></div>
          <p class="s">Icon</p><div class="icons mt8" role="group" aria-label="Icon">${['home', 'wallet', 'gift', 'bank', 'star', 'bag', 'car', 'food', 'heart', 'globe', 'note', 'users'].map((x, i) => `<button data-icon="${x}" data-one="icon" aria-pressed="${!i}" aria-label="Icon ${i + 1}">${icon(x)}</button>`).join('')}</div>
          <div class="fx bt g16 mt16" style="min-height:60px;border-block:1px solid var(--line)"><span>Counts as income</span>${ui.toggle(true, 'Counts as income')}</div>
          <div class="fx g8 mt24"><button class="btn f" data-cancel>Cancel</button><button class="btn full f" data-make>Add kind</button></div></div>`,
      mount(el) {
        const $ = s => el.querySelector(s), tiles = $('[data-tiles]'), form = $('[data-form]'), name = form.querySelector('input'), err = $('.err'), tg = $('[role=switch]');
        const paint = made => {
          const all = payKinds.concat(payMyKinds), on = made?.name || 'Salary';
          tiles.innerHTML = [['Counts as income', true], ['Not income', false]].map(([h, c]) => `<p class="s mt16">${h}</p><div class="grid mt8">${all.filter(k => k.counts === c).map(k => `<button data-close data-say="${esc(paySaved(k))}" style="${ui.dye(k.dye)}" aria-pressed="${k.name === on}">${icon(k.icon)}<span>${esc(k.name)}</span></button>`).join('')}</div>`).join('')
            + `<button class="new mt12" data-add-new>${icon('plus', 1)}Add new</button>${made ? `<button class="btn full w mt12" data-close data-say="${esc(paySaved(made))}">Save as ${esc(made.name.toLowerCase())}</button>` : ''}${payNextTime}`;
          tiles.querySelector('[data-add-new]').onclick = () => { tiles.hidden = true; form.hidden = false; name.value = ''; err.textContent = ''; name.focus({ preventScroll: true }); el.scrollTop = 0; };
          if (made) tiles.querySelector('[aria-pressed=true]').scrollIntoView({ block: 'nearest' });
        };
        const shut = made => { form.hidden = true; tiles.hidden = false; paint(made); };
        $('[data-cancel]').onclick = () => shut();
        name.addEventListener('input', () => { err.textContent = ''; });
        $('[data-make]').onclick = () => {
          const v = name.value.trim();
          if (!v || payKinds.concat(payMyKinds).some(k => k.name.toLowerCase() === v.toLowerCase())) { err.textContent = v ? 'You already have a kind with that name.' : 'Give it a name.'; return; }
          const made = { name: v, icon: form.querySelector('[data-icon][aria-pressed=true]').dataset.icon, dye: ['Health', 'Entertainment', 'Food', 'Groceries'][payMyKinds.length % 4], counts: tg.getAttribute('aria-checked') === 'true' };
          payMyKinds.push(made); shut(made);
        };
        paint();
      } },
  ],
});

/* ---------- add by hand ---------- */
const payAddKinds = got => got ? payKinds.slice(0, 5).map(k => ({ ...k, short: k.name.startsWith('From') ? 'Friends' : k.name })) : ['Food', 'Groceries', 'Transport', 'Shopping', 'Bills', 'Health', 'Entertainment', 'Personal', 'Rent', 'Subscriptions'].map(c => ({ name: c, short: c, icon: CATEGORY_ICONS[c], dye: c }));
const payWhenRow = () => `<div class="x">${[['Today', 1], ['Yesterday'], ['Mon 21'], ['Sun 20'], ['Sat 19']].map(([d, on]) => ui.chip(d, { on, one: 'day' })).join('')}${ui.dateChip('day')}</div>`;
const payCatRow = got => `<div class="x">${payAddKinds(got).map((k, i) => `<button class="chip" data-c="${k.short}" data-one="cat" aria-pressed="${!i}" style="${ui.dye(k.dye)}"><em></em>${icon(k.icon, 1)}${k.short}</button>`).join('')}${got ? '' : ui.chip('New', { open: 'category-new', icon: 'plus' })}</div>`;
const payNameRow = got => `<label class="nm">${icon('edit', 1)}<input aria-label="Name or note" placeholder="${got ? 'Who from, or a note' : 'What was it, or a note'}"></label>`;
const PAY_ADD = `.kp button { height: 50px; } [data-c-keypad='2'] & .kp button { height: 54px; width: 54px; } [data-c-keypad='2'] & .kp { gap: 4px 22px; } .nm { display: flex; align-items: center; gap: 10px; min-height: 48px; border-bottom: 1px solid var(--line); flex: none; color: var(--soft); } .nm input { flex: 1; min-width: 0; height: 46px; outline: 0; color: var(--ink); } .nm input::placeholder { color: var(--soft); } .x { flex: none; }`;
const paySaveAdd = got => `<button class="btn full w" data-add>${got ? 'Add money received' : 'Add expense'}</button>`;
const PAY_NOW = new Date(2026, 11, TODAY), payDaysAgo = d => Math.round((PAY_NOW - d) / 864e5);
const payDateName = d => (payDaysAgo(d) === 0 ? 'Today' : payDaysAgo(d) === 1 ? 'Yesterday' : `${DAY_NAMES[(d.getDay() + 6) % 7]} ${d.getDate()} ${d.toLocaleString('en-IN', { month: 'short' })}${d.getFullYear() === 2026 ? '' : ` ${d.getFullYear()}`}`);
/** Keeps the amount, category and save button honest. */
function payAdd(el, { back, say }, got) {
  let paise = 0, cat = payAddKinds(got)[0];
  el.addEventListener('amount', e => { paise = e.detail; for (const n of el.querySelectorAll('[data-sum]')) n.innerHTML = money(paise); });
  for (const b of el.querySelectorAll('[data-c]')) b.addEventListener('click', () => {
    cat = payAddKinds(got).find(k => k.short === b.dataset.c);
    for (const n of el.querySelectorAll('[data-hue]')) n.setAttribute('style', ui.dye(cat.dye));
    for (const n of el.querySelectorAll('[data-cat-name]')) n.textContent = cat.short;
    const silk = el.querySelector('canvas[data-silk]'); if (silk) { silk.dataset.silk = cat.dye; Silk.soon(); }
  });
  for (const b of el.querySelectorAll('[data-add]')) b.onclick = () => { if (!paise) return say('Enter an amount first'); back(); say(got ? `Added ${money(paise)} received` : `Added ${money(paise)}`); };
}
const payAddAlts = got => {
  const title = got ? 'Add money received' : 'Add expense', first = payAddKinds(got)[0];
  const mount = (el, ctx) => payAdd(el, ctx, got);
  return [
    { name: 'Keypad first', note: 'Type the amount, tap a category, done.', cls: 'fixed',
      css: PAY_ADD + ` .amt { flex: 1; min-height: 0; display: flex; align-items: center; justify-content: center; }`,
      html: () => `${ui.top(title)}<div class="amt">${ui.amount()}</div>${payCatRow(got)}<div class="mt8">${payWhenRow()}</div><div class="mt8">${payNameRow(got)}</div><div class="mt8">${ui.keypad()}</div><div class="mt8">${paySaveAdd(got)}</div>`,
      mount },
    { name: 'Colour entry', note: 'The card takes the colour of the category you pick.', cls: 'fixed',
      css: PAY_ADD + ` .pn { margin: 4px -8px 0; flex: 1; min-height: 176px; border-radius: var(--r-card); position: relative; overflow: hidden; background: var(--dye2); color: #140a04; } .pn canvas { position: absolute; inset: 0; } .pn > div { position: absolute; inset: 0; padding: 16px 20px; display: flex; flex-direction: column; justify-content: space-between; } .pn input { width: 100%; height: 44px; flex: none; outline: 0; color: #140a04; border-bottom: 1px solid #140a0466; } .pn input::placeholder { color: #140a04; }`,
      html: () => `${ui.top(title)}<div class="pn" data-hue style="${ui.dye(first.dye)}">${ui.silk(first.dye)}<div><p class="b" data-cat-name>${first.short}</p><p>${ui.amount()}</p><input aria-label="Name or note" placeholder="${got ? 'Who from, or a note' : 'What was it, or a note'}"></div></div>
        <div class="mt12">${payCatRow(got)}</div><div class="mt8">${payWhenRow()}</div><div class="mt8">${ui.keypad()}</div><div class="mt8">${paySaveAdd(got)}</div>`,
      mount },
    { name: 'Entry form', note: 'Every field and its value on one ruled page.', cls: 'fixed',
      css: PAY_ADD + ` .f { display: grid; grid-template-columns: 76px 1fr; gap: 8px; align-items: center; border-bottom: 1px solid var(--line); min-height: 52px; flex: none; } .f > span { font-size: 13px; color: var(--soft); } .f > * { min-width: 0; } .f .x { margin: 0; padding: 4px 0; } .f input { height: 44px; outline: 0; width: 100%; } .f.am { border-top: 1px solid var(--ink); min-height: 76px; margin-top: 8px; } .f.am p { text-align: right; }`,
      html: () => `${ui.top(title)}<div class="f am"><span>Amount</span><p>${ui.amount('0', 'n44')}</p></div>
        <div class="f"><span>${got ? 'Kind' : 'Category'}</span>${payCatRow(got)}</div><div class="f"><span>Date</span>${payWhenRow()}</div>
        <div class="f"><span>Name</span><input aria-label="Name" placeholder="Optional"></div><div class="f"><span>Note</span><input aria-label="Note" placeholder="Optional"></div>
        <div class="grow">${ui.keypad()}</div><div class="mt8">${paySaveAdd(got)}</div>`,
      mount },
    { name: 'Step by step', note: 'Amount, then category, then the rest. One thing each screen.', cls: 'fixed',
      css: PAY_ADD + ` .st { flex: 1; min-height: 0; display: flex; flex-direction: column; } .mid2 { flex: 1; display: flex; flex-direction: column; align-items: center; justify-content: center; min-height: 0; } .grid { display: grid; grid-template-columns: repeat(2, 1fr); gap: 8px; margin-top: 16px; } .grid button { display: flex; align-items: center; gap: 10px; min-height: 64px; padding: 0 14px; border-radius: var(--r-tile); background: color-mix(in srgb, var(--dye) 13%, transparent); font-weight: 500; font-size: 15px; min-width: 0; } .grid svg { color: var(--dye); } .grid [aria-pressed=true] { box-shadow: inset 0 0 0 2px var(--ink); } .kp button { height: 62px; }`,
      html: () => `${ui.top(title)}${ui.steps(1, 3)}
        <div class="st" data-st="1"><div class="mid2">${ui.amount()}<p class="s mt12">${got ? 'How much came in?' : 'How much did you pay?'}</p></div>${ui.keypad()}<div class="mt12"><button class="btn full w" data-to="2">Next</button></div></div>
        <div class="st" data-st="2" hidden><h2 class="say mt24">What was <span data-sum></span> for?</h2><div class="grid">${payAddKinds(got).slice(0, 10).map((k, i) => `<button data-c="${k.short}" data-one="cat" aria-pressed="${!i}" data-to="3" style="${ui.dye(k.dye)}">${icon(k.icon)}${k.short}</button>`).join('')}</div><div class="grow"><button class="btn text w" data-to="1">Back to amount</button></div></div>
        <div class="st" data-st="3" hidden><div class="mid2"><p class="num n74" data-sum></p><p class="b mt12" data-hue style="${ui.dye(first.dye)}color:var(--dye)" data-cat-name>${first.short}</p></div>${payWhenRow()}<div class="mt12">${payNameRow(got)}</div><div class="mt24">${paySaveAdd(got)}</div><button class="btn text w mt8" data-to="2">Change category</button></div>`,
      mount(el, ctx) {
        payAdd(el, ctx, got);
        for (const b of el.querySelectorAll('[data-to]')) b.addEventListener('click', () => {
          const to = +b.dataset.to;
          if (to === 2 && el.querySelector('[data-amount]').textContent.replace(/[₹,.0]/g, '') === '') return ctx.say('Enter an amount first');
          for (const s of el.querySelectorAll('[data-st]')) s.hidden = +s.dataset.st !== to;
          el.querySelectorAll('.steps i').forEach((x, i) => x.classList.toggle('on', i < to)); el.querySelector('.steps span').innerHTML = `${to}<u> of 3</u>`;
          Silk.soon();
        });
      } },
    { name: 'Sum and calendar', note: 'Colour entry with room for the sum, and any date from a calendar.', cls: 'fixed',
      css: PAY_ADD + ` .pn { margin: 4px -8px 0; flex: 1; min-height: 196px; border-radius: var(--r-card); position: relative; overflow: hidden; background: var(--dye2); color: #140a04; } .pn canvas { position: absolute; inset: 0; } .pn > div { position: absolute; inset: 0; padding: 14px 20px 8px; display: flex; flex-direction: column; justify-content: space-between; } .pn .amt { padding-top: 26px; } .pn .tape { opacity: 1; } .pn input { width: 100%; height: 44px; flex: none; outline: 0; color: #140a04; border-bottom: 1px solid #140a0466; } .pn input::placeholder { color: #140a04; }
        .when { display: flex; gap: 8px; flex: none; } .when .chip { flex: 1 1 auto; justify-content: center; padding: 0 10px; min-width: 0; }
        .cm { display: flex; align-items: center; justify-content: space-between; } .cg { display: grid; grid-template-columns: repeat(7, 1fr); text-align: center; font-feature-settings: 'tnum'; } .cg span { font-size: 13px; color: var(--soft); padding-bottom: 4px; } .cg button { height: 44px; border-radius: var(--r-tile); font-size: 15px; } .cg button:disabled { color: var(--faint); } .cg .now { text-decoration: underline; text-underline-offset: 5px; } .cg .on { background: var(--ink); color: var(--page); } .cm .ib:disabled { opacity: .3; }`,
      html: () => `${ui.top(title)}<div class="pn" data-hue style="${ui.dye(first.dye)}">${ui.silk(first.dye)}<div><p class="b" data-cat-name>${first.short}</p><p class="amt">${ui.amount()}</p><input aria-label="Name or note" placeholder="${got ? 'Who from, or a note' : 'What was it, or a note'}"></div></div>
        <div class="mt12">${payCatRow(got)}</div>
        <div class="when mt8" role="group" aria-label="Date"><button class="chip" data-day="0" aria-pressed="true">Today</button><button class="chip" data-day="1" aria-pressed="false">Yesterday</button><button class="chip" data-pick-date aria-pressed="false" aria-haspopup="dialog">${icon('calendar', 1)}<span>Pick a date</span></button></div>
        <div data-pad><div class="mt8">${ui.keypad()}</div><div class="mt8">${paySaveAdd(got)}</div></div>`,
      mount(el, ctx) {
        payAdd(el, ctx, got);
        const $ = s => el.querySelector(s), pick = $('[data-pick-date]');
        let date = PAY_NOW, paise = 0;
        el.addEventListener('amount', e => { paise = e.detail; });
        // The app toggles aria-pressed on the chip that was tapped, so set all three after it.
        const set = () => setTimeout(() => {
          const ago = payDaysAgo(date);
          for (const b of el.querySelectorAll('[data-day]')) b.setAttribute('aria-pressed', +b.dataset.day === ago);
          pick.setAttribute('aria-pressed', ago > 1); pick.querySelector('span').textContent = ago > 1 ? payDateName(date) : 'Pick a date';
        });
        for (const b of el.querySelectorAll('[data-day]')) b.onclick = () => { date = new Date(2026, 11, TODAY - +b.dataset.day); set(); };
        pick.onclick = () => { pickDate({ from: TODAY - payDaysAgo(date) }, n => { date = new Date(2026, 11, n); set(); }); set(); };
        $('[data-add]').onclick = () => { if (!paise) return ctx.say('Enter an amount first'); const on = payDaysAgo(date) ? ` for ${payDateName(date)}` : ''; ctx.back(); ctx.say(`Added ${money(paise)}${got ? ' received' : ''}${on.replace('Yesterday', 'yesterday')}`); };
      } },
  ];
};
screen('add', { title: 'Add expense', group: 'Payments', from: 'home', alts: payAddAlts(false) });
screen('add-received', { title: 'Add money received', group: 'Payments', from: 'home', alts: payAddAlts(true) });

/* ---------- statement import ---------- */
const payPrivacy = 'Fincy reads it on this phone. The file and its text are not kept or sent anywhere.';
const payPickBtn = (label = 'Choose PDF') => `<button class="btn full w" data-pick>${label}</button>`;
/** Choosing a file shows the reading state, then the found payments. */
function payImport(el, { go }) {
  const before = el.querySelector('[data-before]'), reading = el.querySelector('[data-reading]');
  let timer = 0;
  for (const b of el.querySelectorAll('[data-pick]')) b.onclick = () => { before.hidden = true; reading.hidden = false; timer = setTimeout(() => { if (el.isConnected) go('statement-preview'); }, 1800); };
  el.querySelector('[data-stop]').onclick = () => { clearTimeout(timer); before.hidden = false; reading.hidden = true; };
}
const payStop = () => '<button class="btn text w" data-stop>Cancel</button>';
const PAY_IMP = `.st { flex: 1; min-height: 0; display: flex; flex-direction: column; } .fname { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; max-width: 100%; }`;
const payReading = body => `<div class="st" data-reading hidden>${body}${payStop()}</div>`;

screen('statement-import', {
  title: 'Import statement', group: 'Payments', from: 'settings',
  alts: [
    { name: 'Plain words', note: 'Says what it does and what it keeps, then one button.', cls: 'fixed', css: PAY_IMP,
      html: () => `${ui.top('Import statement')}<div class="st" data-before><div class="grow"><h2 class="say xl">Add what Fincy missed</h2><p class="p mt16">Pick a bank statement PDF. Fincy adds the payments that are not here yet.</p><div class="fx g12 mt24" style="border-block:1px solid var(--line);padding:14px 0">${icon('lock')}<p class="s f1">${payPrivacy}</p></div><div class="mt24">${payPickBtn()}</div></div></div>
        ${payReading(`<div class="grow"><h2 class="say">Reading your statement</h2><p class="p mt12">On this phone. A long one takes a few seconds.</p><div class="mt24">${ui.wait('')}</div></div>`)}`,
      mount: payImport },
    { name: 'Drop card', note: 'One large card is the place to put your statement.', cls: 'fixed',
      css: PAY_IMP + ` .dz { margin: 8px -8px 0; flex: 1; min-height: 0; display: flex; } .dz .ask { flex: 1; }`,
      html: () => `${ui.top('Import statement')}<div class="st" data-before><div class="dz">${ui.ask('~Transport', `${icon('file')}<h2 class="say xl grow">Bring your bank statement</h2><p class="p mt12">A PDF from your bank’s app or website.</p><div class="mt24">${payPickBtn()}</div>`)}</div><div class="fx g12 mt16">${icon('lock')}<p class="s f1">${payPrivacy}</p></div></div>
        ${payReading(`<div class="dz">${ui.ask('~Subscriptions', `<div class="grow">${ui.wait('')}<h2 class="say mt24">Reading your statement</h2><p class="p mt12">Looking for payments that are not in Fincy yet.</p></div>`)}</div>`)}`,
      mount: payImport },
    { name: 'Step list', note: 'The whole job on one ruled page, ticking off as it reads.', cls: 'fixed',
      css: PAY_IMP + ` .ln { display: grid; grid-template-columns: 24px 1fr; gap: 14px; align-items: start; padding: 14px 0; border-bottom: 1px solid var(--line); } .ln b { font-weight: 500; font-size: 15px; } .ln small { display: block; font-size: 13px; color: var(--soft); margin-top: 2px; } .ln.wait2 { opacity: .45; } .tb { border-top: 1px solid var(--ink); }`,
      html: () => { const line = (i, a, b, cls = '', open = '') => `<${open ? `button data-open="${open}" style="width:100%"` : 'div'} class="ln ${cls}">${icon(i)}<span><b>${a}</b><small>${b}</small></span></${open ? 'button' : 'div'}>`;
        return `${ui.top('Import statement')}<div class="st" data-before><p class="p mt8">Fill the gaps from a bank statement PDF.</p><div class="tb mt16">${line('file', 'You choose a PDF', 'Downloaded from your bank, not a scan')}${line('lock', 'It opens on this phone', 'A password is used once, never saved', '', 'dlg-statement-password')}${line('search', 'Fincy compares', 'Payments already here are left alone')}${line('check', 'You tick what to add', 'Nothing is added until you say so')}</div><p class="s mt16">${payPrivacy}</p><div class="grow">${payPickBtn()}</div></div>
          ${payReading(`<p class="p mt8 fname">HDFC_Dec2026.pdf</p><div class="tb mt16">${line('check', 'File opened', '4 pages')}${line('refresh', 'Reading payments', 'On this phone')}${line('search', 'Compare with Fincy', 'Waiting', 'wait2')}${line('check', 'You tick what to add', 'Waiting', 'wait2')}</div><div class="grow">${ui.wait('')}</div>`)}`; },
      mount: payImport },
    { name: 'One file', note: 'A big file in the middle. Tap it to choose.', cls: 'fixed',
      css: PAY_IMP + ` .dz { margin: auto 0; display: grid; justify-items: center; text-align: center; width: 100%; } .sheet2 { width: 168px; height: 216px; border: 1.5px solid var(--ink); border-radius: var(--r-tile); display: grid; place-items: center; } .sheet2 svg { width: 48px; height: 48px; stroke-width: 1.2; }`,
      html: () => `${ui.top('Import statement')}<div class="st" data-before><button class="dz" data-pick><span class="sheet2">${icon('upload')}</span><span class="say mt24">Your statement</span><span class="p mt8">Tap to choose a PDF</span></button><p class="s mid" style="margin-bottom:16px">${payPrivacy}</p>${payPickBtn()}</div>
        ${payReading(`<div class="dz"><span class="sheet2">${ui.wait('')}</span><h2 class="say mt24">Reading</h2><p class="p mt8 fname">HDFC_Dec2026.pdf</p></div>`)}`,
      mount: payImport },
    { name: 'Locked files', note: 'One file, with the password asked in place and a clear ending for every file.', cls: 'fixed',
      css: PAY_IMP + ` .dz { margin: auto 0; display: grid; justify-items: center; text-align: center; width: 100%; } .sheet2 { width: 168px; height: 216px; border: 1.5px solid var(--ink); border-radius: var(--r-tile); display: grid; place-items: center; overflow: hidden; } .sheet2 > svg { width: 48px; height: 48px; stroke-width: 1.2; }
        .pw { display: flex; align-items: center; border-bottom: 1.5px solid var(--ink); } .pw input { flex: 1; min-width: 0; height: 52px; outline: 0; font-size: 22px; color: var(--ink); background: none; } .pw button { min-width: 56px; min-height: 44px; font-weight: 500; font-size: 15px; }
        .bar { height: 6px; border-radius: 3px; background: var(--line); overflow: hidden; margin-top: 16px; } .bar i { display: block; height: 100%; width: 0; background: var(--ink); transition: width .5s; }`,
      html: () => `${ui.top('Import statement')}
        <div class="st" data-s="start"><button class="dz" data-files><span class="sheet2">${icon('upload')}</span><span class="say mt24">Your statement</span><span class="p mt8">Tap to choose a PDF</span></button><p class="s mid" style="margin-bottom:16px">${payPrivacy}</p><button class="btn full w" data-files>Choose PDF</button></div>
        <div class="st" data-s="files" hidden><h2 class="say m mt16">Sample files</h2><p class="p mt8">In the app your phone’s file picker opens here.</p><div class="mt16">${[['HDFC_Dec2026.pdf', 'Locked with a password', 'lock', 'pass'], ['Scan_0412.pdf', 'Cannot be read', 'warn', 'st-statement-unreadable'], ['slice_Dec2026.pdf', 'Nothing new in it', 'file', 'st-statement-nothing']].map(([n, why, i, then]) => `<button class="row" data-file="${n}" data-then="${then}">${ui.tile({ icon: i })}<span class="mm"><b>${n}</b><small>${why}</small></span>${icon('next', 1)}</button>`).join('')}</div><div class="grow"><button class="btn text w" data-home>Cancel</button></div></div>
        <div class="st" data-s="pass" hidden><div class="fx g12 mt16">${ui.tile({ icon: 'lock' })}<div style="min-width:0"><p class="b fname">HDFC_Dec2026.pdf</p><p class="s">Has a password</p></div></div><h2 class="say mt24">Enter its password</h2><p class="p mt12">Often the first four letters of your name and your birth date. It varies by bank.</p>
          <div class="pw mt24"><input type="password" aria-label="Statement password" placeholder="Password" autocomplete="off" autocapitalize="off"><button data-eye aria-pressed="false">Show</button></div><p class="err mt8" role="alert" style="min-height:36px"></p><p class="s">Password is used once and not kept.</p><p class="s mt8">Sample file: aara0704 opens it.</p>
          <div class="grow"><button class="btn full w" data-open-file>Open file</button><button class="btn text w mt8" data-home>Choose another file</button></div></div>
        <div class="st" data-s="read" hidden><div class="dz"><span class="sheet2">${icon('file')}</span><h2 class="say mt24" data-step></h2><p class="p mt8 fname" data-name></p><div class="bar" style="width:220px"><i></i></div></div><button class="btn text w" data-home>Cancel</button></div>`,
      mount(el, { go }) {
        const $ = s => el.querySelector(s), box = $('.pw input'), err = $('.err'), eye = $('[data-eye]'), fill = $('.bar i');
        let timers = [];
        const view = name => { for (const v of el.querySelectorAll('[data-s]')) v.hidden = v.dataset.s !== name; };
        const stop = () => { timers.forEach(clearTimeout); timers = []; };
        const read = (name, then) => {
          view('read'); $('[data-name]').textContent = name; fill.style.width = '0';
          const steps = then === 'statement-preview' ? ['Opening', 'Reading payments', 'Comparing'] : ['Opening', 'Reading payments'];
          steps.forEach((t, i) => timers.push(setTimeout(() => { $('[data-step]').textContent = t; fill.style.width = (i + 1) / steps.length * 100 + '%'; }, i * 700)));
          $('[data-step]').textContent = steps[0];
          timers.push(setTimeout(() => { if (el.isConnected) go(then); }, steps.length * 700 + 300));
        };
        for (const b of el.querySelectorAll('[data-files]')) b.onclick = () => view('files');
        for (const b of el.querySelectorAll('[data-home]')) b.onclick = () => { stop(); view('start'); };
        for (const b of el.querySelectorAll('[data-file]')) b.onclick = () => { if (b.dataset.then !== 'pass') return read(b.dataset.file, b.dataset.then); view('pass'); box.value = ''; box.type = 'password'; eye.textContent = 'Show'; err.textContent = ''; box.focus({ preventScroll: true }); };
        eye.onclick = () => { const show = box.type === 'password'; box.type = show ? 'text' : 'password'; eye.textContent = show ? 'Hide' : 'Show'; };
        const unlock = () => {
          if (box.value.trim().toLowerCase() !== 'aara0704') { err.textContent = box.value ? 'That password did not open the file. Check your bank’s email for the format.' : 'Type the password first.'; box.focus({ preventScroll: true }); return; }
          box.value = ''; read('HDFC_Dec2026.pdf', 'statement-preview');
        };
        $('[data-open-file]').onclick = unlock;
        box.onkeydown = e => { if (e.key === 'Enter') unlock(); };
        box.oninput = () => { err.textContent = ''; };
      } },
  ],
});

/* ---------- found in the statement ---------- */
const PAY_FOUND = [
  { name: 'Groww SIP', day: 5, amount: 500000, kind: 'spent', how: 'ACH debit' },
  { name: 'Indian Oil', day: 7, amount: 120000, kind: 'spent', how: 'Card' },
  { name: 'ATM cash, Koramangala', day: 11, amount: 200000, kind: 'spent', how: 'ATM' },
  { name: 'Sharma General Store', day: 16, amount: 34000, kind: 'spent', how: 'UPI' },
  { name: 'Savings interest', day: 18, amount: 41200, kind: 'received', how: 'Bank credit' },
  { name: 'Sunil Kumar', day: 20, amount: 15000, kind: 'spent', how: 'UPI' },
];
const PAY_HAD = 41;
const payAddN = n => n ? `Add ${payN(n)}` : 'Nothing ticked';
const paySigned = p => `${p.kind === 'received' ? '+' : '−'}${money(p.amount)}`;
const payImportBtn = () => `<button class="btn full w" data-import>${payAddN(PAY_FOUND.length)}</button>`;
const payBankRow = () => `<button class="fx g12" data-open="statement-bank" style="width:100%;min-height:64px;border-block:1px solid var(--line)">${ui.tile({ icon: 'bank' })}<span class="f1"><b class="b">HDFC Bank ••4821</b><br><span class="s">1 to ${TODAY} Dec</span></span><b class="b">Change</b></button>`;
/** Ticks, the running total and the import button. */
function payTicks(el, { go, say }) {
  const boxes = [...el.querySelectorAll('[data-i]')], btn = el.parentElement.querySelector('[data-import]');
  const paint = () => {
    const on = boxes.filter(b => b.getAttribute('aria-checked') === 'true').map(b => PAY_FOUND[b.dataset.i]);
    btn.textContent = payAddN(on.length); btn.disabled = !on.length;
    for (const n of el.querySelectorAll('[data-sum]')) n.innerHTML = money(paySum(on.filter(p => p.kind === 'spent')));
    const all = el.querySelector('[data-all]'); if (all) all.textContent = on.length === boxes.length ? 'Untick all' : 'Tick all';
    return on.length;
  };
  for (const b of boxes) b.addEventListener('click', () => setTimeout(paint));
  el.querySelector('[data-all]')?.addEventListener('click', () => { const v = paint() !== boxes.length; for (const b of boxes) b.setAttribute('aria-checked', v); paint(); });
  btn.onclick = () => { const n = paint(); go('transactions'); say(`Added ${payN(n)} from your statement`); };
  paint();
}
const payTickRow = (p, i) => `<button class="row" role="checkbox" data-i="${i}" aria-checked="true"><span class="ck2">${icon('check', 1)}</span><span class="mm"><b>${p.name}</b><small>${payDate(p.day)} · ${p.how}</small></span><strong>${paySigned(p)}</strong></button>`;
const PAY_CK = `.ck2 { width: 26px; height: 26px; flex: none; border-radius: 50%; border: 1.5px solid var(--soft); display: grid; place-items: center; } .ck2 svg { opacity: 0; stroke-width: 2.4; } [aria-checked=true] .ck2 { background: var(--ink); border-color: var(--ink); color: var(--page); } [aria-checked=true] .ck2 svg { opacity: 1; } [data-i][aria-checked=false] .mm, [data-i][aria-checked=false] strong { opacity: .5; }`;

screen('statement-preview', {
  title: 'Found in statement', group: 'Payments', from: 'statement-import',
  alts: [
    { name: 'Tick list', note: 'Every missing payment, ticked and ready to add.', css: PAY_CK,
      html: () => `${ui.top('Import statement')}<div class="mt8">${payBankRow()}</div><h2 class="say mt24">${PAY_FOUND.length} new payments</h2><div class="fx bt g12 mt8"><p class="p">${PAY_HAD} already in Fincy</p><button class="go" data-all>Untick all</button></div>
        <div class="mt8">${PAY_FOUND.map(payTickRow).join('')}</div>${ui.foot(payImportBtn())}`,
      mount: payTicks },
    { name: 'What was missing', note: 'The missed money leads, on one coloured card.',
      css: PAY_CK + ` .hd { margin: 8px -8px 0; border-radius: var(--r-card); position: relative; overflow: hidden; background: var(--dye2); color: #140a04; } .hd canvas { position: absolute; inset: 0; } .hd > div { position: relative; padding: 20px; } .bk2 { display: flex; justify-content: space-between; align-items: center; width: 100%; min-height: 48px; border-top: 1px solid #140a0455; margin-top: 16px; padding-top: 6px; }`,
      html: () => `${ui.top('Import statement')}<div class="hd" style="${ui.dye('~Health')}">${ui.silk('~Health')}<div><p class="b">Fincy missed ${PAY_FOUND.length} payments</p><p class="num n60 mt24" data-sum></p><p class="mt8">spent and not counted yet</p><button class="bk2" data-open="statement-bank"><span>HDFC Bank ••4821, 1 to ${TODAY} Dec</span><b class="b">Change</b></button></div></div>
        <div class="fx bt g12 mt16"><p class="s">${PAY_HAD} already in Fincy</p><button class="go" data-all>Untick all</button></div>${PAY_FOUND.map(payTickRow).join('')}${ui.foot(payImportBtn())}`,
      mount: payTicks },
    { name: 'Side by side', note: 'The statement as a table: new rows ticked, known rows greyed.',
      css: PAY_CK + ` .sum { display: grid; grid-template-columns: 1fr 1fr 1fr; border-block: 1px solid var(--ink); } .sum p { padding: 10px 0; } .sum p + p { padding-left: 10px; border-left: 1px solid var(--line); } .ln { display: grid; grid-template-columns: 26px 46px 1fr auto; gap: 10px; align-items: center; width: 100%; min-height: 48px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln .ck2 { width: 22px; height: 22px; border-radius: 5px; } .ln .d { color: var(--soft); font-size: 13px; } .ln .nm { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; } .ln.had { color: var(--soft); } .ln.had > span:first-child { color: var(--soft); }`,
      html: () => `${ui.top('Import statement')}<div class="mt8">${payBankRow()}</div><div class="sum tn mt12"><p><span class="s">In statement</span><br><b class="b">${PAY_HAD + PAY_FOUND.length}</b></p><p><span class="s">In Fincy</span><br><b class="b">${PAY_HAD}</b></p><p><span class="s">New spend</span><br><b class="b" data-sum></b></p></div>
        <div class="fx bt g12 mt8"><p class="s">New</p><button class="go" data-all>Untick all</button></div>
        ${PAY_FOUND.map((p, i) => `<button class="ln tn" role="checkbox" data-i="${i}" aria-checked="true"><span class="ck2">${icon('check', 1)}</span><span class="d">${p.day} Dec</span><span class="nm mm">${p.name}</span><strong class="b">${paySigned(p)}</strong></button>`).join('')}
        <p class="s mt24">Already in Fincy</p><div class="mt8">${spentRows.slice(0, 5).map(p => `<div class="ln had tn"><span>${icon('check', 1)}</span><span class="d">${p.day} Dec</span><span class="nm">${esc(p.name)}</span><span>−${money(p.amount)}</span></div>`).join('')}<p class="s mt12">and ${PAY_HAD - 5} more</p></div>${ui.foot(payImportBtn())}`,
      mount: payTicks },
    { name: 'One by one', note: 'Decide each missing payment: add it or skip it.', cls: 'fixed',
      css: `.stage { flex: 1; min-height: 0; display: flex; flex-direction: column; justify-content: center; align-items: center; text-align: center; }`,
      html: () => `${ui.top('Import statement')}<button class="go s" data-open="statement-bank" style="align-self:center">HDFC Bank ••4821 · ${PAY_HAD} already in Fincy</button><div class="stage" data-card></div><div data-acts></div>`,
      mount(el, { go, say }) {
        const keep = new Set(), card = el.querySelector('[data-card]'), acts = el.querySelector('[data-acts]');
        let i = 0;
        const paint = () => {
          const p = PAY_FOUND[i];
          if (p) {
            card.innerHTML = `${ui.tile({ icon: p.kind === 'received' ? 'income' : 'file' }, 'lg')}<p class="b mt16">${p.name}</p><p class="num mt16" style="font-size:72px">${paySigned(p)}</p><p class="p mt16">${payDate(p.day)} · ${p.how}</p><p class="s mt24">${i + 1} of ${PAY_FOUND.length} not in Fincy</p>`;
            acts.innerHTML = `<div class="fx g8"><button class="btn f" data-no>Skip</button><button class="btn full f" data-yes>Add it</button></div><button class="btn text w mt8" data-rest>Add all ${PAY_FOUND.length - i} left</button>`;
          } else {
            card.innerHTML = `<p class="num" style="font-size:160px">${keep.size}</p><p class="say m mt16">${keep.size === 1 ? 'payment' : 'payments'} to add</p><p class="p mt12">${PAY_FOUND.length - keep.size} skipped</p>`;
            acts.innerHTML = `<button class="btn full w" data-import>${payAddN(keep.size)}</button><button class="btn text w mt8" data-again>Start again</button>`;
          }
          const on = (s, f) => { const b = acts.querySelector(s); if (b) b.onclick = f; };
          on('[data-yes]', () => { keep.add(i++); paint(); });
          on('[data-no]', () => { i++; paint(); });
          on('[data-rest]', () => { while (i < PAY_FOUND.length) keep.add(i++); paint(); });
          on('[data-again]', () => { keep.clear(); i = 0; paint(); });
          on('[data-import]', () => { go('transactions'); say(keep.size ? `Added ${payN(keep.size)} from your statement` : 'Nothing added'); });
        };
        paint();
      } },
  ],
});

/* ---------- which bank ---------- */
const PAY_BANKS = [...BANKS.map(b => ({ name: b.name, end: b.end, kind: b.kind })), { name: 'State Bank of India' }, { name: 'Axis Bank' }, { name: 'Kotak Mahindra Bank' }];
const payEnd = () => ui.field('Last 4 digits of the account', { value: '4821', mode: 'numeric' }).replace('<input', '<input maxlength="4"');
const payUse = () => '<button class="btn full w" data-use>Use HDFC Bank</button>';
/** Picking a bank renames the button and fills its account digits. */
function payBank(el, { close, say }) {
  const use = el.querySelector('[data-use]'), end = el.querySelector('input[inputmode]');
  let bank = 'HDFC Bank';
  for (const b of el.querySelectorAll('[data-bank]')) b.addEventListener('click', () => { const x = PAY_BANKS[b.dataset.bank]; bank = x.name; use.textContent = `Use ${bank}`; end.value = x.end || ''; });
  use.onclick = () => { if (!/^\d{4}$/.test(end.value)) return say('Enter the last 4 digits'); close(); say(`Statement is for ${bank}`); };
}
const payMineBank = (b, i) => `${b.end ? `${b.kind} ••${b.end}` : 'Not added yet'}`;

sheet('statement-bank', {
  title: 'Which bank?', group: 'Payments', over: 'statement-preview', tall: true,
  alts: [
    { name: 'Bank list', note: 'Your banks first, then the account’s last four digits.',
      css: `.row .dot { width: 24px; flex: none; opacity: 0; } .row[aria-pressed=true] .dot { opacity: 1; }`,
      html: () => `${PAY_BANKS.map((b, i) => `<button class="row" data-bank="${i}" data-one="bank" aria-pressed="${!i}" style="min-height:60px">${ui.tile({ name: b.name })}<span class="mm"><b>${b.name}</b><small>${payMineBank(b)}</small></span><span class="dot">${icon('check')}</span></button>`).join('')}<div class="mt16">${payEnd()}</div><div class="mt16">${payUse()}</div>`,
      mount: payBank },
    { name: 'Account cards', note: 'Your own accounts as cards, other banks as small chips.',
      css: `.acc { display: flex; flex-direction: column; justify-content: space-between; gap: 24px; width: 100%; padding: 16px 18px; border-radius: var(--r-card); border: 1px solid var(--faint); margin-bottom: 8px; } .acc[aria-pressed=true] { background: var(--ask); color: var(--ask-ink); border-color: var(--ask); }`,
      html: () => `${PAY_BANKS.slice(0, 3).map((b, i) => `<button class="acc" data-bank="${i}" data-one="bank" aria-pressed="${!i}"><b class="b">${b.name}</b><span class="fx bt"><span>${b.kind}</span><span class="tn">•• ${b.end}</span></span></button>`).join('')}
        <p class="s mt12">Another bank</p><div class="chips mt8">${PAY_BANKS.slice(3).map((b, i) => `<button class="chip" data-bank="${i + 3}" data-one="bank" aria-pressed="false">${b.name}</button>`).join('')}</div><div class="mt16">${payEnd()}</div><div class="mt16">${payUse()}</div>`,
      mount: payBank },
    { name: 'Account table', note: 'Bank, type and number side by side, so you pick the right one.',
      css: `.ln { display: grid; grid-template-columns: 1fr 88px 46px; gap: 10px; align-items: center; width: 100%; min-height: 52px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln > span:last-child { text-align: right; } .ln > span:nth-child(2) { font-size: 13px; color: var(--soft); } .hd { min-height: 32px; border-bottom: 1px solid var(--ink); font-size: 13px; color: var(--soft); } .ln[aria-pressed=true] { background: var(--press); box-shadow: 0 0 0 8px var(--press); border-radius: 2px; font-weight: 600; }`,
      html: () => `<div class="ln hd"><span>Bank</span><span>Type</span><span>Ends</span></div>${PAY_BANKS.map((b, i) => `<button class="ln tn" data-bank="${i}" data-one="bank" aria-pressed="${!i}"><span>${b.name}</span><span>${b.kind || 'Not added'}</span><span>${b.end || ''}</span></button>`).join('')}<div class="mt24">${payEnd()}</div><div class="mt16">${payUse()}</div>`,
      mount: payBank },
    { name: 'Big names', note: 'Large bank names you can hit without reading twice.',
      css: `.big { display: flex; justify-content: space-between; align-items: center; gap: 12px; width: 100%; min-height: 62px; font-size: 28px; font-weight: 300; letter-spacing: -.045em; color: var(--soft); line-height: 1.1; } .big small { font-size: 13px; letter-spacing: 0; white-space: nowrap; } .big[aria-pressed=true] { color: var(--ink); } .big[aria-pressed=true] small { font-weight: 600; }`,
      html: () => `${PAY_BANKS.map((b, i) => `<button class="big" data-bank="${i}" data-one="bank" aria-pressed="${!i}"><span>${b.name}</span><small class="tn">${b.end ? '••' + b.end : ''}</small></button>`).join('')}<div class="mt16">${payEnd()}</div><div class="mt16">${payUse()}</div>`,
      mount: payBank },
  ],
});
