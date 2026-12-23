// Making a split. One example runs through every item: the Zomato dinner of 12 Dec, ₹876, with Flat 12B.
// The state below is shared, so what you pick in one step shows in the next.
const splitflowNew = () => ({ total: 87600, title: 'Zomato dinner', logo: 'zomato.png', payee: 'Zomato', day: 12, date: 12, time: '10:05 pm', group: 'flat',
  ids: ['me', 'karan', 'neha'], payer: 'me', mode: 'equal', exact: {}, pct: {}, shares: {}, note: '', photos: 0, focus: 'karan', remind: false });
const splitflowS = splitflowNew();
const splitflowMODES = [['equal', 'Equally', 'split equally'], ['exact', 'Exact ₹', 'by exact amounts'], ['percent', 'Percent', 'by percentages'], ['shares', 'Shares', 'by shares']];

/* ---------- money maths, in paise. Every mode adds up to the total exactly ---------- */
function splitflowApportion(total, weights) {
  const sum = weights.reduce((a, b) => a + b, 0);
  if (!sum) return weights.map(() => 0);
  const raw = weights.map(w => total * w / sum), out = raw.map(Math.floor);
  let left = total - out.reduce((a, b) => a + b, 0);
  raw.map((r, i) => [r - out[i], i]).sort((a, b) => b[0] - a[0] || a[1] - b[1]).forEach(([, i]) => { if (left > 0) { out[i]++; left--; } });
  return out;
}
/** Typed values stay as typed; everyone else shares what is left of `whole`. */
function splitflowBalance(whole, fixed, ids) {
  for (const id in fixed) if (!ids.includes(id)) delete fixed[id];
  while (Object.keys(fixed).length >= ids.length) delete fixed[Object.keys(fixed)[0]];
  const free = ids.filter(id => fixed[id] == null), rest = splitflowApportion(Math.max(0, whole - Object.values(fixed).reduce((a, b) => a + b, 0)), free.map(() => 1));
  return ids.map(id => fixed[id] ?? rest[free.indexOf(id)]);
}
function splitflowType(whole, fixed, id, value) {
  const ids = splitflowS.ids;
  delete fixed[id];
  while (Object.keys(fixed).length > Math.max(0, ids.length - 2)) delete fixed[Object.keys(fixed)[0]];
  const others = Object.values(fixed).reduce((a, b) => a + b, 0);
  fixed[id] = ids.length === 1 ? whole : Math.min(Math.max(0, value), whole - others);
}
const splitflowWeight = id => splitflowS.shares[id] ?? 1;
function splitflowCalc() {
  const s = splitflowS;
  let parts, pct;
  if (s.mode === 'exact') parts = splitflowBalance(s.total, s.exact, s.ids);
  else if (s.mode === 'percent') { pct = splitflowBalance(10000, s.pct, s.ids); parts = splitflowApportion(s.total, pct); }
  else parts = splitflowApportion(s.total, s.ids.map(s.mode === 'shares' ? splitflowWeight : () => 1));
  const share = Object.fromEntries(s.ids.map((id, i) => [id, parts[i]]));
  pct ||= splitflowApportion(10000, parts);
  const mine = share.me || 0;
  return { share, pct: Object.fromEntries(s.ids.map((id, i) => [id, pct[i]])), mine, back: s.payer === 'me' ? s.total - mine : 0, owe: s.payer === 'me' ? 0 : mine };
}

/* ---------- words and small pieces ---------- */
const splitflowName = id => id === 'me' ? 'You' : PEOPLE[id].name;
const splitflowFirst = id => id === 'me' ? 'You' : PEOPLE[id].name.split(' ')[0];
const splitflowFace = (id, cls = '') => id === 'me' ? ui.tile({ name: 'Aarav' }, 'face ink ' + cls) : ui.face(id, cls);
const splitflowFaces = ids => `<span class="faces">${ids.map(id => splitflowFace(id)).join('')}</span>`;
const splitflowGroup = () => GROUPS[splitflowS.group]?.name || (splitflowS.ids.length === 2 ? 'Just you two' : 'No group');
/** A date is a day number counted from December 2026: 12 is 12 Dec, 0 is 30 November, -365 reaches last year. */
const splitflowMONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const splitflowAt = d => new Date(Date.UTC(2026, 11, d));
const splitflowDayNo = (y, m, d) => Math.round((Date.UTC(y, m, d) - Date.UTC(2026, 11, 0)) / 864e5);
const splitflowWeekday = d => DAY_NAMES[(splitflowAt(d).getUTCDay() + 6) % 7];
const splitflowShort = d => { const at = splitflowAt(d); return `${at.getUTCDate()} ${splitflowMONTHS[at.getUTCMonth()].slice(0, 3)}${at.getUTCFullYear() === 2026 ? '' : ' ' + at.getUTCFullYear()}`; };
const splitflowDate = d => `${splitflowWeekday(d)} ${splitflowShort(d)}`;
const splitflowList = names => names.length < 2 ? names.join('') : names.slice(0, -1).join(', ') + ' and ' + names.at(-1);
const splitflowOthers = () => splitflowS.ids.filter(id => id !== 'me');
const splitflowBill = () => ({ logo: splitflowS.logo, name: splitflowS.payee || splitflowS.title });
const splitflowPaidBy = () => `Paid by ${splitflowS.payer === 'me' ? 'you' : splitflowFirst(splitflowS.payer)} · ${splitflowMODES.find(m => m[0] === splitflowS.mode)[2]}`;
/** What each person has to do. */
const splitflowOwes = (id, c) => {
  const p = splitflowS.payer;
  if (id === p) return 'Paid the bill';
  if (id === 'me') return `You owe ${splitflowFirst(p)}`;
  return p === 'me' ? 'Owes you' : `Owes ${splitflowFirst(p)}`;
};
const splitflowHead = () => {
  const c = splitflowCalc();
  return splitflowS.payer === 'me' ? { label: 'You get back', paise: c.back } : { label: `You owe ${splitflowFirst(splitflowS.payer)}`, paise: c.owe };
};
/** The action that stays at the foot of a sheet. */
const splitflowAct = inner => `<div class="sf-act">${inner}</div>`;
const splitflowSheet = `background: inherit; display: flex; flex-direction: column; &.inside { padding-bottom: 0; }
  > * { flex: none; }
  .sf-act { position: sticky; bottom: 0; z-index: 3; margin-top: auto; background: inherit; padding: 12px 0 26px; }`;
const splitflowRuled = `.th, .tr { display: grid; align-items: center; gap: 10px; width: 100%; border-bottom: 1px solid var(--line); font-size: 15px; font-feature-settings: 'tnum'; text-align: left; }
  .th { min-height: 32px; font-size: 13px; color: var(--soft); border-bottom-color: var(--ink); } .tr { min-height: 52px; }
  .tr > *, .th > * { min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .total { border-bottom: 0; border-top: 1px solid var(--ink); margin-top: -1px; font-weight: 500; } .r { text-align: right; }`;
/** Re-draws a sheet after a tap on [data-sf="key:value"]. */
function splitflowLive(el, html, act, after) {
  const draw = () => { el.innerHTML = html(); after?.(); Silk.soon(); };
  el.addEventListener('click', e => {
    const t = e.target.closest('[data-sf]');
    if (!t || !el.contains(t)) return;
    const [key, value] = t.dataset.sf.split(':');
    act(key, value, t); draw();
  });
  after?.();
}
function splitflowPick(p) {
  Object.assign(splitflowS, { total: p.amount, title: p.name === 'Zomato' && p.amount === 87600 ? 'Zomato dinner' : p.name, payee: p.name, logo: p.logo, day: p.day, date: p.day, time: p.time, exact: {}, pct: {} });
}
const splitflowById = id => PAYMENTS.find(p => p.id === id);
const splitflowLikely = () => ['Zomato 87600', "Domino's 74300", 'DMart 168500'].map(k => spentRows.find(p => `${p.name} ${p.amount}` === k));
const splitflowRecent = n => [...spentRows].reverse().slice(0, n);
/** Keypad page of the amount. */
const splitflowPad = (label = 'Next') => `${ui.keypad()}${splitflowAct(ui.btn(label, { kind: 'full', wide: 1, open: 'split-who', cls: 'typed' }))}`;
function splitflowTyped(el) {
  el.addEventListener('amount', e => { Object.assign(splitflowS, { total: e.detail || 87600, title: 'Shared expense', payee: '', logo: null, date: TODAY, day: TODAY, exact: {}, pct: {} }); });
}
function splitflowPickRows(el) {
  el.addEventListener('click', e => { const t = e.target.closest('[data-pay]'); if (t) splitflowPick(splitflowById(t.dataset.pay)); }, true);
}
const splitflowPayRow = p => `<div data-pay="${p.id}">${ui.row({ tile: ui.tile(p), title: esc(p.name), sub: `${p.day === TODAY ? 'Today' : splitflowDate(p.day)} · ${p.time}`, end: money(p.amount), open: 'split-who' })}</div>`;

/* ================= 1. split-payment ================= */
sheet('split-payment', {
  title: 'Split a bill', group: 'Making a split', over: 'home',
  alts: [
    { name: 'Recent first', note: 'Likely shared payments on top, or switch to typing the amount.', tall: true,
      css: splitflowSheet,
      html: () => `${ui.seg([{ label: 'Pick a payment', show: 'sf-pick' }, { label: 'Enter amount', show: 'sf-type' }], 0, { wide: 1 })}
        ${ui.panel('sf-pick', `<div class="mt16">${ui.find('Search payments')}</div>${ui.sec('Likely shared')}${splitflowLikely().map(splitflowPayRow).join('')}${ui.sec('Recent')}${splitflowRecent(8).map(splitflowPayRow).join('')}<div style="height:24px"></div>`, true)}
        <div data-panel="sf-type" hidden class="col" style="flex:1"><div class="mid" style="margin:auto 0;padding:24px 0">${ui.amount('0')}<p class="p mt12">What was the bill?</p></div>${splitflowPad()}</div>`,
      mount(el) { splitflowPickRows(el); splitflowTyped(el); } },
    { name: 'The likely one', note: 'Offers the dinner you probably mean; everything else is below it.', tall: true,
      css: `${splitflowSheet} .ask h2 { padding-top: 44px; }`,
      html: () => { const p = splitflowLikely()[0]; return `<div data-pay="${p.id}" style="margin-inline:-8px">${ui.ask('Food', `<div class="fx g12">${ui.tile(p)}<div class="f1"><b class="b">${p.name}</b><p class="s">${splitflowDate(p.day)} · ${p.time}</p></div></div><h2 class="grow">${ui.num(p.amount, 'n74')}</h2><p class="p mt8">A late dinner this size is often shared.</p><div class="mt16">${ui.btn('Split this', { kind: 'full', wide: 1, open: 'split-who' })}</div>`)}</div>
        ${ui.sec('Or another payment', { label: 'Search', go: 'transactions' })}${[...splitflowLikely().slice(1), ...splitflowRecent(5)].map(splitflowPayRow).join('')}
        ${splitflowAct(ui.btn('Enter an amount instead', { wide: 1, cls: 'typed-open' }))}
        <div class="sf-type" hidden>${''}<div class="mid" style="padding:36px 0">${ui.amount('0')}<p class="p mt12">What was the bill?</p></div>${ui.keypad()}<div class="mt12" style="padding-bottom:26px">${ui.btn('Next', { kind: 'full', wide: 1, open: 'split-who' })}<div class="mid mt8">${ui.btn('Pick a payment instead', { kind: 'text', cls: 'typed-close' })}</div></div></div>`; },
      mount(el) {
        splitflowPickRows(el); splitflowTyped(el);
        const pad = el.querySelector('.sf-type'), rest = [...el.children].filter(x => x !== pad);
        const flip = on => { pad.hidden = !on; for (const x of rest) x.hidden = on; el.scrollTop = 0; Silk.soon(); };
        el.querySelector('.typed-open').onclick = () => flip(true);
        el.querySelector('.typed-close').onclick = () => flip(false);
      } },
    { name: 'Day ledger', note: 'Every recent payment in ruled lines by date, with a typed amount at the top.', tall: true,
      css: `${splitflowSheet} ${splitflowRuled} .tr { grid-template-columns: 52px 1fr auto 18px; min-height: 48px; } .th { grid-template-columns: 52px 1fr auto 18px; }
        .own { display: flex; align-items: center; gap: 12px; border-bottom: 1px solid var(--line); margin-bottom: 8px; min-height: 64px; } .own input { flex: 1; min-width: 0; height: 52px; outline: 0; font-size: 26px; letter-spacing: -.03em; }`,
      html: () => `<div class="own"><span class="soft">₹</span><input inputmode="decimal" placeholder="Type an amount" aria-label="Amount in rupees">${ui.btn('Next', { small: 1, open: 'split-who' })}</div>
        ${ui.find('Search payments')}
        <div class="th mt16"><span>Date</span><span>Paid to</span><span class="r">Amount</span><span></span></div>
        ${splitflowRecent(16).map((p, i, a) => `<button class="row tr" data-pay="${p.id}" data-open="split-who"><span class="soft">${i && a[i - 1].day === p.day ? '' : p.day + ' Dec'}</span><span>${esc(p.name)}</span><b class="b r">${money(p.amount)}</b>${ui.icon('next', 1)}</button>`).join('')}
        <div style="min-height:26px"></div>`,
      mount(el) {
        splitflowPickRows(el);
        el.querySelector('.own input').oninput = e => { const v = Math.round(parseFloat(e.target.value) * 100); if (v > 0) Object.assign(splitflowS, { total: v, title: 'Shared expense', payee: '', logo: null, date: TODAY, exact: {}, pct: {} }); };
      } },
    { name: 'Amount first', note: 'One big number: type it, or tap a recent payment to fill it.', tall: true,
      css: `${splitflowSheet} .pay { display: flex; align-items: center; gap: 10px; min-height: 60px; padding: 0 16px 0 8px; border: 1px solid var(--line); border-radius: var(--r-ctl); } .pay[aria-pressed=true] { border-color: var(--ink); box-shadow: inset 0 0 0 1px var(--ink); } .pay small { display: block; font-size: 13px; color: var(--soft); white-space: nowrap; } .pay .tile { width: 40px; height: 40px; }`,
      html: () => `<div class="mid" style="margin:auto 0;padding:12px 0">${ui.amount(Math.floor(splitflowS.total / 100).toLocaleString('en-IN'), 'n74')}<p class="p mt8" data-what>${esc(splitflowS.payee || 'Typed amount')}${splitflowS.payee ? ` · ${splitflowDate(splitflowS.day)}` : ''}</p></div>
        <div class="x">${[...splitflowLikely(), ...splitflowRecent(4)].map(p => `<button class="pay" data-pay="${p.id}" data-one="sfpay" aria-pressed="${p.amount === splitflowS.total && p.name === splitflowS.payee}">${ui.tile(p)}<span><b class="b tn">${money(p.amount)}</b><small>${esc(p.name)} · ${p.day} Dec</small></span></button>`).join('')}</div>
        <div class="mt12">${splitflowPad('Choose who’s in')}</div>`,
      mount(el) {
        splitflowTyped(el);
        el.addEventListener('amount', e => { el.querySelector('[data-what]').textContent = 'Typed amount'; for (const b of el.querySelectorAll('.pay')) b.setAttribute('aria-pressed', 'false'); });
        for (const b of el.querySelectorAll('.pay')) b.onclick = () => { const p = splitflowById(b.dataset.pay); splitflowPick(p); el.querySelector('[data-amount]').textContent = '₹' + Math.floor(p.amount / 100).toLocaleString('en-IN'); el.querySelector('[data-what]').textContent = `${p.name} · ${splitflowDate(p.day)}`; };
      } },
    { name: 'All payments', note: 'Search, filter and every payment by day, as in All transactions; or work the amount out on the pad.', tall: true,
      css: `${splitflowSheet} .likely { margin-top: 16px; } .likely p { margin-bottom: 8px; } .likely button { display: flex; align-items: center; gap: 10px; min-height: 60px; padding: 0 16px 0 8px; border-radius: var(--r-tile); background: var(--press); } .likely .tile { width: 40px; height: 40px; } .likely b { display: block; white-space: nowrap; } .likely small { display: block; font-size: 13px; color: var(--soft); white-space: nowrap; }`,
      html: () => `${ui.seg([{ label: 'Pick a payment', show: 'sf-all' }, { label: 'Enter amount', show: 'sf-sum' }], 0, { wide: 1 })}
        ${ui.panel('sf-all', '<div class="mt16" data-picker></div>', true)}
        <div data-panel="sf-sum" hidden class="col" style="flex:1"><div class="mid" style="margin:auto 0;padding:36px 0 16px">${ui.amount('0')}<p class="p mt12">What was the bill?</p></div>${ui.keypad({ open: 1 })}${splitflowAct(ui.btn('Next', { kind: 'full', wide: 1, open: 'split-who', off: 1, cls: 'sum' }))}</div>`,
      mount(el, { open }) {
        const host = el.querySelector('[data-picker]');
        payPicker(host, { onPick: p => { splitflowPick(p); open('split-who'); } });
        // The likely ones stay on top until you search or filter. The picker answers their taps like any row.
        host.querySelector('[data-days]').insertAdjacentHTML('beforebegin', `<div class="likely"><p class="s">Likely shared</p><div class="x">${splitflowLikely().map(p => `<button data-pay="${p.id}">${ui.tile(p)}<span><b class="b tn">${money(p.amount)}</b><small>${esc(p.name)} · ${p.day} Dec</small></span></button>`).join('')}</div></div>`);
        const likely = host.querySelector('.likely'), tidy = () => { likely.hidden = !!(host.querySelector('input').value.trim() || host.querySelector('[data-f=clear]') || host.querySelector('.pko')); };
        host.addEventListener('input', tidy); host.addEventListener('click', tidy);
        splitflowTyped(el);
        el.addEventListener('amount', e => { el.querySelector('.sum').disabled = !e.detail; });
      } },
  ],
});

/* ================= 2. split-who ================= */
const splitflowPEOPLE = ['karan', 'neha', 'riya', 'dev', 'meera', 'sana'];
const splitflowEach = () => { const n = splitflowS.ids.length; return n < 2 ? 'Pick at least one person' : `${n} people · ${money(splitflowApportion(splitflowS.total, splitflowS.ids.map(() => 1))[0])} each`; };
const splitflowNext = () => splitflowAct(`<p class="s mid tn" style="margin-bottom:8px" aria-live="polite">${splitflowEach()}</p>${ui.btn('Next', { kind: 'full', wide: 1, open: 'split-how', off: splitflowS.ids.length < 2 })}`);
function splitflowWho(key, value) {
  const s = splitflowS;
  if (key === 'group') { s.group = value; s.ids = ['me', ...GROUPS[value].people]; }
  if (key === 'person') {
    s.ids = s.ids.includes(value) ? s.ids.filter(x => x !== value) : [...s.ids, value];
    s.group = Object.keys(GROUPS).find(g => GROUPS[g].people.length === s.ids.length - 1 && GROUPS[g].people.every(p => s.ids.includes(p))) || null;
  }
  if (!s.ids.includes(s.payer)) s.payer = 'me';
}
const splitflowSearch = (el, pick) => el.addEventListener('input', e => { const q = e.target.value.trim().toLowerCase(); for (const x of el.querySelectorAll(pick)) x.hidden = !x.textContent.toLowerCase().includes(q); });
sheet('split-who', {
  title: 'Who’s in?', group: 'Making a split', over: 'home',
  alts: [
    { name: 'Open list', note: 'Search, then groups and people in one plain list you tick.', tall: true,
      css: splitflowSheet,
      html: () => `${ui.find('Search groups and people')}
        ${ui.sec('Groups', { label: 'New group', go: 'group-new' })}${Object.entries(GROUPS).map(([id, g]) => `<div data-sf="group:${id}">${ui.row({ tile: ui.tile({ icon: g.icon }), title: g.name, sub: 'You, ' + g.people.map(splitflowFirst).join(', '), after: `<span class="ck" role="radio" aria-checked="${splitflowS.group === id}">${ui.icon('check')}</span>` })}</div>`).join('')}
        ${ui.sec('People')}${splitflowPEOPLE.map(id => `<div data-sf="person:${id}">${ui.row({ tile: ui.face(id), title: PEOPLE[id].name, sub: id === 'neha' ? 'Not on Fincy yet' : 'On Fincy', after: `<span class="ck" role="checkbox" aria-checked="${splitflowS.ids.includes(id)}">${ui.icon('check')}</span>` })}</div>`).join('')}
        ${ui.row({ tile: ui.tile({ icon: 'plus' }), title: 'Add person', sub: 'From contacts or a number', open: 'add-person' })}
        ${splitflowNext()}`,
      mount(el) { splitflowLive(el, this.html, splitflowWho); splitflowSearch(el, '[data-sf]'); } },
    { name: 'Group first', note: 'Your usual group is one big coloured card; change people under it.', tall: true,
      css: `${splitflowSheet} .g { flex: none; min-width: 148px; padding: 14px 16px; border: 1px solid var(--line); border-radius: var(--r-card); } .g[aria-current=true] { border-color: var(--ink); box-shadow: inset 0 0 0 1px var(--ink); } .g b { display: block; white-space: nowrap; } .g small { font-size: 13px; color: var(--soft); }
        .ask .faces .tile { width: 44px; height: 44px; font-size: 16px; background: var(--ask-ink); color: var(--ask); box-shadow: 0 0 0 2px var(--ask) !important; }`,
      html: () => { const s = splitflowS, g = GROUPS[s.group]; return `<div style="margin-inline:-8px">${ui.ask('~Personal', `${splitflowFaces(s.ids)}<h2 class="say" style="padding-top:44px">${g ? g.name : `${s.ids.length} of you`}</h2><p class="p mt4">${splitflowList(s.ids.map(splitflowFirst))}</p>`, 'min-height:196px')}</div>
        <div class="x mt16">${Object.entries(GROUPS).map(([id, x]) => `<button class="g" data-sf="group:${id}" aria-current="${s.group === id}"><b>${x.name}</b><small>${x.people.length + 1} people</small></button>`).join('')}<button class="g" data-go="group-new"><b>New group</b><small>Trips, flats</small></button></div>
        ${ui.sec('People')}${ui.chips(splitflowPEOPLE.map(id => `<span data-sf="person:${id}">${ui.chip(splitflowFirst(id), { on: s.ids.includes(id), icon: s.ids.includes(id) ? 'check' : '' })}</span>`).concat(ui.chip('Add person', { icon: 'plus', open: 'add-person' })))}
        <div style="height:12px"></div>${splitflowNext()}`; },
      mount(el) { splitflowLive(el, this.html, splitflowWho); } },
    { name: 'Roster', note: 'Everyone in one table with what already stands between you.', tall: true,
      css: `${splitflowSheet} ${splitflowRuled} .th, .tr { grid-template-columns: 32px 1fr auto 26px; } .tr .tile { width: 32px; height: 32px; font-size: 13px; }`,
      html: () => `${ui.chips(Object.entries(GROUPS).map(([id, g]) => `<span data-sf="group:${id}">${ui.chip(g.name, { on: splitflowS.group === id })}</span>`))}
        <div class="mt12">${ui.find('Search people')}</div>
        <div class="th mt16"><span></span><span>Person</span><span class="r">Balance now</span><span></span></div>
        ${splitflowPEOPLE.map(id => { const n = PEOPLE[id].net; return `<button class="tr" data-sf="person:${id}">${ui.face(id)}<span>${PEOPLE[id].name}</span><span class="r ${n ? '' : 'soft'}">${n > 0 ? 'owes ' + money(n) : n < 0 ? 'you owe ' + money(-n) : 'settled'}</span><span class="ck" role="checkbox" aria-checked="${splitflowS.ids.includes(id)}">${ui.icon('check')}</span></button>`; }).join('')}
        ${ui.row({ tile: ui.tile({ icon: 'plus' }, 'xs'), title: 'Add person', open: 'add-person' })}
        ${splitflowNext()}`,
      mount(el) { splitflowLive(el, this.html, splitflowWho); splitflowSearch(el, 'button.tr'); } },
    { name: 'Faces', note: 'Tap big faces and watch each share change.', tall: true,
      css: `${splitflowSheet} .grid { display: grid; grid-template-columns: repeat(3, 1fr); row-gap: 18px; margin-top: auto; padding-top: 12px; } .p1 { display: grid; justify-items: center; gap: 8px; text-align: center; min-width: 0; font-size: 15px; }
        .p1 .tile { width: 72px; height: 72px; font-size: 26px; border-radius: 50%; } .p1[aria-current=false] .tile { opacity: .55; } .p1[aria-current=false] span:last-child { color: var(--soft); } .p1[aria-current=true] .tile:not(.plus) { background: var(--ink); color: var(--page); } .p1 .plus { background: none; border: 1px dashed var(--faint); }`,
      html: () => { const s = splitflowS, n = s.ids.length; return `<div class="mid" style="padding-top:8px"><p class="num n74 tn">${money(splitflowApportion(s.total, s.ids.map(() => 1))[0])}</p><p class="p mt8">${n < 2 ? 'Just you so far' : `each, between ${n} of you`}</p></div>
        <div class="grid">${splitflowPEOPLE.map(id => `<button class="p1" data-sf="person:${id}" aria-current="${s.ids.includes(id)}">${ui.face(id)}<span>${splitflowFirst(id)}</span></button>`).join('')}<button class="p1" data-open="add-person" aria-current="false">${ui.tile({ icon: 'plus' }, 'face plus')}<span>Add person</span></button></div>
        <div style="margin-top:auto;padding-top:20px">${ui.chips(Object.entries(GROUPS).map(([id, g]) => `<span data-sf="group:${id}">${ui.chip(g.name, { on: s.group === id })}</span>`))}</div>
        ${splitflowAct(ui.btn('Next', { kind: 'full', wide: 1, open: 'split-how', off: n < 2 }))}`; },
      mount(el) { splitflowLive(el, this.html, splitflowWho); } },
  ],
});

/* ================= 3. split-how ================= */
const splitflowInputValue = (id, c) => STATE.hide ? '••' : splitflowS.mode === 'percent' ? String(c.pct[id] / 100) : (c.share[id] / 100).toFixed(2).replace('.00', '');
/** The control that sets one person's part, for the current mode. Empty when splitting equally. */
function splitflowControl(id, c) {
  const s = splitflowS;
  if (!s.ids.includes(id) || s.mode === 'equal') return '';
  if (s.mode === 'shares') return `<span class="sf-step"><button data-sf="less:${id}" aria-label="One share less for ${splitflowFirst(id)}">−</button><b>${splitflowWeight(id)}</b><button data-sf="more:${id}" aria-label="One share more for ${splitflowFirst(id)}">+</button></span>`;
  return `<label class="sf-in">${s.mode === 'exact' ? '<i>₹</i>' : ''}<input inputmode="decimal" data-in="${id}" value="${splitflowInputValue(id, c)}" aria-label="${s.mode === 'exact' ? 'Amount' : 'Percent'} for ${splitflowFirst(id)}">${s.mode === 'percent' ? '<i>%</i>' : ''}</label>`;
}
const splitflowHowCss = `.sf-step { display: inline-flex; align-items: center; border: 1px solid var(--faint); border-radius: var(--r-ctl); flex: none; } .sf-step button { width: 40px; height: 44px; text-align: center; font-size: 20px; } .sf-step b { min-width: 18px; text-align: center; font-weight: 500; font-feature-settings: 'tnum'; }
  .sf-in { display: inline-flex; align-items: center; gap: 2px; width: 100px; height: 44px; padding: 0 12px; border-radius: var(--r-tile); background: var(--press); flex: none; } .sf-in:focus-within { box-shadow: inset 0 0 0 1.5px var(--ink); } .sf-in input { width: 100%; min-width: 0; height: 44px; outline: 0; text-align: right; font-weight: 500; font-feature-settings: 'tnum'; } .sf-in i { color: var(--soft); }
  .out { opacity: .5; }`;
const splitflowTick = id => `<button class="ck" role="checkbox" data-sf="in:${id}" aria-checked="${splitflowS.ids.includes(id)}" aria-label="${splitflowName(id)} is in">${ui.icon('check')}</button>`;
/** Everyone who could be in: the split's people, plus any who were unticked here. */
let splitflowRoster = [];
function splitflowAll() {
  const keep = splitflowRoster.filter(id => GROUPS[splitflowS.group]?.people.includes(id) || id === 'me' || splitflowS.ids.includes(id));
  return splitflowRoster = [...new Set(['me', ...(GROUPS[splitflowS.group]?.people || []), ...splitflowS.ids, ...keep])];
}
const splitflowPayer = () => ui.chips(splitflowAll().map(id => `<span data-sf="payer:${id}">${ui.chip(splitflowFirst(id), { on: splitflowS.payer === id })}</span>`));
const splitflowModes = () => ui.seg(splitflowMODES.map(m => m[1]), splitflowMODES.findIndex(m => m[0] === splitflowS.mode), { wide: 1 });
/** One line under the rows: what is typed and what Fincy filled in. */
function splitflowNote() {
  const s = splitflowS;
  if (s.mode === 'equal') return 'Leftover paise go to the first names';
  if (s.mode === 'shares') return `${s.ids.reduce((t, id) => t + splitflowWeight(id), 0)} shares in all`;
  return Object.keys(s.mode === 'exact' ? s.exact : s.pct).length ? 'The others share what is left' : 'Type one; the rest adjusts';
}
function splitflowAct3(key, id) {
  const s = splitflowS;
  if (key === 'in') {
    if (s.ids.includes(id)) { if (s.ids.length > 1) s.ids = s.ids.filter(x => x !== id); }
    else s.ids = splitflowAll().filter(x => x === id || s.ids.includes(x));
  }
  if (key === 'payer') s.payer = id;
  if (key === 'mode') s.mode = id;
  if (key === 'more') s.shares[id] = Math.min(99, splitflowWeight(id) + 1);
  if (key === 'less' && s.ids.reduce((t, x) => t + splitflowWeight(x), 0) > 1) s.shares[id] = Math.max(0, splitflowWeight(id) - 1);
  if (key === 'focus') s.focus = id;
}
/** Wires one split-how. Typing changes only the numbers, so the field keeps the cursor. */
function splitflowHow(el, html) {
  const paint = skip => {
    const c = splitflowCalc(), head = splitflowHead();
    for (const x of el.querySelectorAll('[data-amt]')) x.innerHTML = splitflowS.ids.includes(x.dataset.amt) ? money(c.share[x.dataset.amt]) : '<span class="soft">Not in</span>';
    for (const x of el.querySelectorAll('[data-pct]')) x.textContent = splitflowS.ids.includes(x.dataset.pct) ? Math.round(c.pct[x.dataset.pct] / 100) + '%' : '';
    for (const x of el.querySelectorAll('[data-in]')) if (x !== skip) x.value = splitflowInputValue(x.dataset.in, c);
    for (const x of el.querySelectorAll('[data-bar]')) x.style.flexGrow = c.share[x.dataset.bar] || 0;
    for (const x of el.querySelectorAll('[data-back-amt]')) x.innerHTML = money(head.paise);
    for (const x of el.querySelectorAll('[data-note]')) x.textContent = splitflowNote();
  };
  splitflowLive(el, html, splitflowAct3, paint);
  el.addEventListener('click', e => { const b = e.target.closest('.seg button'); if (!b) return; splitflowAct3('mode', splitflowMODES[[...b.parentElement.children].indexOf(b)][0]); el.innerHTML = html(); paint(); Silk.soon(); });
  el.addEventListener('input', e => {
    const id = e.target.dataset?.in; if (!id) return;
    const v = Math.round((parseFloat(e.target.value.replace(/,/g, '')) || 0) * 100);
    splitflowType(splitflowS.mode === 'exact' ? splitflowS.total : 10000, splitflowS.mode === 'exact' ? splitflowS.exact : splitflowS.pct, id, v);
    paint(e.target);
  });
  el.addEventListener('change', e => { if (e.target.dataset?.in) paint(); });
}
const splitflowDone = () => splitflowAct(ui.btn('Next', { kind: 'full', wide: 1, open: 'split-details' }));
sheet('split-how', {
  title: 'How to split', group: 'Making a split', over: 'home', tall: true,
  alts: [
    { name: 'Name by name', note: 'Who paid, how, then one line per person that recalculates as you type.',
      css: `${splitflowSheet} ${splitflowHowCss} .ln { display: flex; align-items: center; gap: 12px; min-height: 72px; border-bottom: 1px solid var(--line); } .ln .mm { flex: 1; min-width: 0; } .ln b, .ln small { display: block; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; } .ln b { font-weight: 500; } .ln small { font-size: 13px; color: var(--soft); }`,
      html: () => { const c = splitflowCalc(); return `<div class="fx bt g12" style="align-items:flex-end">${ui.num(splitflowS.total, 'n44')}<p class="s end">${esc(splitflowS.title)}<br>${splitflowDate(splitflowS.date)}</p></div>
        <p class="s mt24" style="margin-bottom:8px">Who paid?</p>${splitflowPayer()}
        <div class="mt24">${splitflowModes()}</div>
        <div class="mt8">${splitflowAll().map(id => `<div class="ln">${splitflowTick(id)}<span class="mm ${splitflowS.ids.includes(id) ? '' : 'out'}"><b>${splitflowFirst(id)}</b>${splitflowS.mode === 'equal' ? '' : `<small class="tn" data-amt="${id}"></small>`}</span>${splitflowS.mode === 'equal' ? `<strong class="b tn" data-amt="${id}"></strong>` : splitflowControl(id, c)}</div>`).join('')}</div>
        <div class="fx bt g12 s mt12" style="padding-bottom:8px"><span data-note></span><b class="b tn" style="color:var(--ink);white-space:nowrap">Adds up to ${money(splitflowS.total)}</b></div>
        ${splitflowDone()}`; },
      mount(el) { splitflowHow(el, this.html); } },
    { name: 'What returns', note: 'Leads with what comes back to you, shown as one bar cut into shares.',
      css: `${splitflowSheet} ${splitflowHowCss} .bar { display: flex; gap: 3px; height: 40px; margin-top: 20px; } .bar span { flex-basis: 0; min-width: 0; overflow: hidden; display: flex; align-items: center; padding-inline: 8px; font-size: 13px; font-weight: 500; background: var(--ask-ink); color: var(--ask); border-radius: 6px; white-space: nowrap; }
        .hero { margin-inline: -8px; } .ln { display: flex; align-items: center; gap: 12px; min-height: 68px; } .ln .mm { flex: 1; min-width: 0; font-weight: 500; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; } .ln .mm small { display: block; font-weight: 400; font-size: 13px; color: var(--soft); }`,
      html: () => { const c = splitflowCalc(), head = splitflowHead(); return `<div class="hero">${ui.ask('Groceries', `<p class="b">${head.label}</p><p class="num n74 mt8" data-back-amt></p><div class="bar">${splitflowS.ids.map(id => `<span data-bar="${id}">${splitflowFirst(id)}</span>`).join('')}</div><p class="s mt12 tn">of ${money(splitflowS.total)} · ${esc(splitflowS.title)}</p>`)}</div>
        <div class="mt16">${splitflowModes()}</div>
        <div class="mt8">${splitflowAll().map(id => `<div class="ln"><button data-sf="in:${id}" aria-label="${splitflowName(id)} is in" class="${splitflowS.ids.includes(id) ? '' : 'out'}">${splitflowFace(id)}</button><span class="mm ${splitflowS.ids.includes(id) ? '' : 'out'}">${splitflowFirst(id)}<small>${splitflowS.ids.includes(id) ? splitflowOwes(id, c) : 'Tap the face to add'}</small></span>${splitflowControl(id, c)}<strong class="b tn" data-amt="${id}" style="min-width:56px;text-align:right"></strong></div>`).join('')}</div>
        <p class="s mt8" data-note></p><p class="s mt16" style="margin-bottom:8px">Who paid?</p>${splitflowPayer()}<div style="height:8px"></div>
        ${splitflowDone()}`; },
      mount(el) { splitflowHow(el, this.html); } },
    { name: 'Split table', note: 'Every person, part, percent and rupee on one ruled sheet.',
      css: `${splitflowSheet} ${splitflowHowCss} ${splitflowRuled} .th, .tr { grid-template-columns: 26px 1fr auto 62px; gap: 10px; } .tr { min-height: 60px; } .tr .r small { display: block; font-size: 12px; color: var(--soft); } .sf-in { width: 92px; padding: 0 10px; } .sf-step button { width: 36px; }
        .facts { display: flex; justify-content: space-between; align-items: center; gap: 12px; min-height: 52px; border-bottom: 1px solid var(--line); } .facts .r { font-weight: 500; }`,
      html: () => { const c = splitflowCalc(), s = splitflowS; return `<div class="facts"><span class="soft">Total</span><b class="r tn">${money(s.total)}</b></div><div class="facts"><span class="soft">For</span><span class="r">${esc(s.title)}, ${splitflowDate(s.date)}</span></div>
        <p class="s mt16" style="margin-bottom:8px">Paid by</p>${splitflowPayer()}<div class="mt16">${splitflowModes()}</div>
        <div class="th mt16"><span></span><span>Person</span><span>${s.mode === 'exact' ? 'Amount' : s.mode === 'percent' ? 'Percent' : s.mode === 'shares' ? 'Shares' : ''}</span><span class="r">Share</span></div>
        ${splitflowAll().map(id => `<div class="tr">${splitflowTick(id)}<span class="${s.ids.includes(id) ? '' : 'out'}">${splitflowFirst(id)}</span><span>${splitflowControl(id, c)}</span><span class="r"><b class="b" data-amt="${id}"></b><small data-pct="${id}"></small></span></div>`).join('')}
        <div class="tr total"><span></span><span>Total</span><span></span><span class="r">${money(s.total)}</span></div>
        <div class="tr" style="grid-template-columns:1fr auto"><span class="soft">${splitflowHead().label}</span><b class="b r" data-back-amt></b></div>
        <p class="s mt8" data-note></p>${splitflowDone()}`; },
      mount(el) { splitflowHow(el, this.html); } },
    { name: 'One at a time', note: 'Set one person’s share large, then tap the next face.',
      css: `${splitflowSheet} ${splitflowHowCss} .big { margin: auto 0; display: grid; justify-items: center; gap: 12px; text-align: center; padding: 12px 0; } .big .sf-in { width: 200px; height: 64px; } .big .sf-in input { height: 64px; font-size: 32px; font-weight: 300; letter-spacing: -.04em; text-align: center; } .big .sf-step button { width: 72px; height: 56px; font-size: 28px; } .big .sf-step b { min-width: 48px; font-size: 24px; }
        .who { display: grid; grid-auto-flow: column; grid-auto-columns: minmax(0, 1fr); border-top: 1px solid var(--line); border-bottom: 1px solid var(--line); } .who button { display: grid; justify-items: center; gap: 2px; padding: 12px 2px 10px; font-size: 13px; min-width: 0; border-bottom: 2px solid transparent; margin-bottom: -1px; } .who button[aria-current=true] { border-color: var(--ink); } .who b { font-weight: 500; font-size: 15px; font-feature-settings: 'tnum'; } .who .tile { width: 32px; height: 32px; font-size: 13px; margin-bottom: 4px; }`,
      html: () => { const c = splitflowCalc(), s = splitflowS, all = splitflowAll(); if (!all.includes(s.focus)) s.focus = all.at(-1); const id = s.focus, inIt = s.ids.includes(id); return `${splitflowModes()}
        <div class="big">${splitflowFace(id, 'lg')}<p class="p">${inIt ? (id === 'me' ? 'Your share' : `${splitflowFirst(id)}’s share`) : `${splitflowFirst(id)} ${id === 'me' ? 'are' : 'is'} not in`} of ${money(s.total)}</p>
          <p class="num n74 ${inIt ? '' : 'soft'}">${inIt ? `<span data-amt="${id}"></span>` : money(0)}</p>
          ${splitflowControl(id, c)}
          <div class="fx g8">${ui.btn(inIt ? 'Leave out' : 'Add back', { small: 1, cls: 'io' }).replace('<button', `<button data-sf="in:${id}"`)}${ui.btn(s.payer === id ? 'Paid the bill' : 'Mark as payer', { small: 1, icon: s.payer === id ? 'check' : '' }).replace('<button', `<button data-sf="payer:${id}"`)}</div></div>
        <div class="who">${all.map(x => `<button data-sf="focus:${x}" aria-current="${x === id}" class="${s.ids.includes(x) ? '' : 'out'}">${splitflowFace(x)}<span>${splitflowFirst(x)}</span><b data-amt="${x}"></b></button>`).join('')}</div>
        <p class="s mid mt12" data-note></p>${splitflowDone()}`; },
      mount(el) { splitflowHow(el, this.html); } },
    { name: 'Calculator rows', note: 'Tap a person’s amount to work it out on the pad while the others share the rest.',
      css: `${splitflowSheet} .ln { display: flex; align-items: center; gap: 12px; border-bottom: 1px solid var(--line); } .ln .who { flex: 1; min-width: 0; display: flex; align-items: center; gap: 12px; min-height: 68px; } .ln .mm { flex: 1; min-width: 0; text-align: left; } .ln b, .ln small { display: block; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; } .ln b { font-weight: 500; } .ln small { font-size: 13px; color: var(--soft); }
        .ln strong { min-width: 96px; height: 44px; padding: 0 12px; display: flex; align-items: center; justify-content: flex-end; border-radius: var(--r-tile); background: var(--press); font-weight: 500; white-space: nowrap; } .ln strong.typed { box-shadow: inset 0 0 0 1px var(--faint); } .ln .out { opacity: .5; } .ln .out strong { background: none; }
        .strip { display: flex; overflow-x: auto; scrollbar-width: none; border-block: 1px solid var(--line); } .strip button { flex: 1 0 80px; display: grid; justify-items: center; gap: 2px; padding: 10px 2px; font-size: 13px; border-bottom: 2px solid transparent; margin-bottom: -1px; } .strip button[aria-current=true] { border-color: var(--ink); } .strip b { font-weight: 500; font-size: 15px; white-space: nowrap; } .strip .tile { width: 32px; height: 32px; font-size: 13px; margin-bottom: 4px; }
        .sum { display: flex; align-items: center; justify-content: center; gap: 6px; font-size: 15px; font-weight: 500; min-height: 24px; margin-bottom: 8px; } .sum.no { color: var(--danger); }
        .pd { position: sticky; bottom: 0; z-index: 3; margin-top: auto; background: inherit; padding: 12px 0 12px; } .val { padding-top: 26px; margin-bottom: 8px; }`,
      html: () => { splitflowPadFor = null; return splitflowCalcRows(); },
      mount(el) { splitflowPadSplit(el); } },
  ],
});

/* ---------- split-how with the calculator. Typed parts stay as typed, the others share what is left, and it may not add up yet ---------- */
function splitflowParts() {
  const s = splitflowS, percent = s.mode === 'percent', whole = percent ? 10000 : s.total, fixed = percent ? s.pct : s.mode === 'exact' ? s.exact : {};
  let parts, diff = 0;
  if (s.mode === 'exact' || percent) {
    const free = s.ids.filter(id => fixed[id] == null), typed = s.ids.reduce((t, id) => t + (fixed[id] ?? 0), 0), rest = splitflowApportion(Math.max(0, whole - typed), free.map(() => 1));
    parts = s.ids.map(id => fixed[id] ?? rest[free.indexOf(id)]);
    diff = whole - parts.reduce((a, b) => a + b, 0);
  } else parts = splitflowApportion(s.total, s.ids.map(s.mode === 'shares' ? splitflowWeight : () => 1));
  const rupees = percent ? splitflowApportion(Math.round(s.total * (10000 - diff) / 10000), parts) : parts;
  return { fixed, diff, part: Object.fromEntries(s.ids.map((id, i) => [id, parts[i]])), share: Object.fromEntries(s.ids.map((id, i) => [id, rupees[i]])) };
}
/** Why Next is off, or that it all adds up. */
function splitflowSum(c) {
  const s = splitflowS, gap = Math.abs(c.diff), much = s.mode === 'percent' ? `${gap / 100}%` : money(gap);
  if (s.ids.length < 2) return { ok: false, text: 'Tick one more person to split' };
  if (s.mode === 'shares' && !s.ids.some(id => splitflowWeight(id))) return { ok: false, text: 'Give someone at least one share' };
  if (c.diff > 0) return { ok: false, text: `${much} still left to give out` };
  if (c.diff < 0) return { ok: false, text: `${much} over. Take it off someone` };
  return { ok: true, text: `Adds up to ${s.mode === 'percent' ? '100%' : money(s.total)}` };
}
const splitflowSumLine = c => { const x = splitflowSum(c); return `<p class="sum tn ${x.ok ? '' : 'no'}" role="status">${ui.icon(x.ok ? 'check' : 'warn', 1)}<span>${x.text}</span></p>`; };
/** What the pad holds for one person: a number, and how it is written. */
const splitflowPadValue = (id, c) => splitflowS.mode === 'shares' ? splitflowWeight(id) : c.part[id] / 100;
const splitflowPadText = v => splitflowS.mode === 'percent' ? `${v.toLocaleString('en-IN')}%` : splitflowS.mode === 'shares' ? `${v} ${v === 1 ? 'share' : 'shares'}` : calcRupees(calcPlain(v));
let splitflowPadFor = null;
const splitflowCalcRows = () => {
  const s = splitflowS, c = splitflowParts(), pad = splitflowPadFor;
  const word = id => s.mode === 'percent' ? `${c.part[id] / 100}%` : s.mode === 'shares' ? `× ${splitflowWeight(id)}` : money(c.share[id]);
  const rows = (pad ? [] : splitflowAll()).map(id => {
    const inIt = s.ids.includes(id), typed = c.fixed[id] != null;
    const value = inIt ? word(id) : 'Not in';
    const sub = !inIt ? 'Tick to add' : s.mode === 'percent' || s.mode === 'shares' ? money(c.share[id]) : s.mode === 'exact' ? (typed ? 'You typed this' : 'Shares the rest') : '';
    return `<div class="ln">${splitflowTick(id)}<button class="who ${inIt ? '' : 'out'}" data-pad="${id}" ${inIt ? '' : 'disabled'} aria-label="${splitflowName(id)}, ${STATE.hide ? 'hidden' : value}. Change"><span class="mm"><b>${splitflowFirst(id)}</b>${sub ? `<small class="tn">${sub}</small>` : ''}</span><strong class="tn ${typed ? 'typed' : ''}">${value}</strong></button></div>`;
  }).join('');
  if (!pad) return `<div class="fx bt g12" style="align-items:flex-end">${ui.num(s.total, 'n44')}<p class="s end">${esc(s.title)}<br>${splitflowDate(s.date)}</p></div>
    <p class="s mt24" style="margin-bottom:8px">Who paid?</p>${splitflowPayer()}
    <div class="mt24">${splitflowModes()}</div>
    <div class="mt8">${rows}</div>
    <p class="s mt8">Tap an amount to work it out on the calculator.${Object.keys(c.fixed).length ? ' <button class="go" data-clear>Clear typed</button>' : ''}</p>
    ${splitflowAct(`${splitflowSumLine(c)}${ui.btn('Next', { kind: 'full', wide: 1, open: 'split-details', off: !splitflowSum(c).ok })}`)}`;
  const more = s.ids.indexOf(pad) < s.ids.length - 1;
  const strip = s.ids.map(id => `<button data-pad="${id}" aria-current="${pad === id}">${splitflowFace(id)}<span>${splitflowFirst(id)}</span><b class="tn">${word(id)}</b></button>`).join('');
  return `${splitflowModes()}<div class="strip mt12">${strip}</div>
    <div class="pd">${splitflowSumLine(c)}<div class="mid val">${ui.amount('0', 'n44')}</div>${ui.keypad({ open: 1 })}
    <div class="fx g8 mt8">${c.fixed[pad] != null ? ui.btn('Share the rest', { flex: 1, cls: 'un' }) : ui.btn('Done', { flex: 1, cls: 'ok' })}${ui.btn(more ? 'Next person' : 'Done', { kind: 'full', flex: 1, cls: more ? 'nx' : 'ok' })}</div></div>`;
};
/** Draws the list or the pad, and keeps the numbers live while the pad is used. */
function splitflowPadSplit(el) {
  const s = splitflowS;
  const load = () => {
    const a = el.querySelector('[data-amount]'); if (!a) return;
    const v = splitflowPadValue(splitflowPadFor, splitflowParts()), text = splitflowPadText(v);
    a.textContent = text;
    a.calc = { shown: text, nums: [String(v)], ops: [], done: true }; // the first digit replaces what is there
    el.querySelector('.eq b').textContent = text;
  };
  const draw = () => {
    el.innerHTML = splitflowCalcRows(); load(); Silk.soon();
    const strip = el.querySelector('.strip'), on = strip?.querySelector('[aria-current=true]');
    if (on) strip.scrollLeft = on.offsetLeft - strip.clientWidth / 2;
  };
  el.addEventListener('click', e => {
    const b = e.target.closest('button'); if (!b) return;
    if (b.dataset.sf) { const [k, v] = b.dataset.sf.split(':'); splitflowAct3(k, v); }
    else if (b.dataset.pad) { if (s.mode === 'equal') s.mode = 'exact'; splitflowPadFor = b.dataset.pad; }
    else if (b.closest('.seg')) { s.mode = splitflowMODES[[...b.parentElement.children].indexOf(b)][0]; if (s.mode === 'equal') splitflowPadFor = null; }
    else if ('clear' in b.dataset) { for (const k in s.exact) delete s.exact[k]; for (const k in s.pct) delete s.pct[k]; }
    else if (b.classList.contains('un')) delete splitflowParts().fixed[splitflowPadFor];
    else if (b.classList.contains('nx')) splitflowPadFor = s.ids[s.ids.indexOf(splitflowPadFor) + 1];
    else if (b.classList.contains('ok')) splitflowPadFor = null;
    else return;
    e.stopPropagation(); draw();
  });
  el.addEventListener('amount', e => {
    const a = el.querySelector('[data-amount]'), id = splitflowPadFor;
    if (s.mode === 'shares') s.shares[id] = Math.min(99, Math.round(e.detail / 100));
    else (s.mode === 'percent' ? s.pct : s.exact)[id] = e.detail;
    // The pad writes rupees; say percent or shares where that is what is being typed.
    if (s.mode !== 'exact' && !a.calc.ops.length) { const n = a.textContent.replace('₹', ''); a.textContent = s.mode === 'percent' ? n + '%' : n + (n === '1' ? ' share' : ' shares'); a.calc.shown = a.textContent; el.querySelector('.eq b').textContent = a.textContent; }
    const holder = document.createElement('div'); holder.innerHTML = splitflowCalcRows();
    for (const q of ['.strip button', '.sum']) holder.querySelectorAll(q).forEach((x, i) => { el.querySelectorAll(q)[i].innerHTML = x.innerHTML; el.querySelectorAll(q)[i].className = x.className; });
    const swap = el.querySelector('.pd .fx'); swap.innerHTML = holder.querySelector('.pd .fx').innerHTML;
  });
  draw();
}

/* ================= 4. split-details ================= */
const splitflowWaitsFirst = () => altBy(BY_ID['split-wait'], pickOf('split-wait')).n === 5;
const splitflowSave = () => splitflowAct(`${ui.btn('Save split', { kind: 'full', wide: 1, ...(splitflowWaitsFirst() ? { open: 'split-saved' } : { go: 'split-wait' }) })}<div class="mid"><button class="go s" data-go="split-limit" style="margin-top:4px">2 of 5 free splits left today</button></div>`);
const splitflowPhoto = () => splitflowS.photos ? `${splitflowS.photos} of 4 added` : 'Up to 4';
const splitflowDateLabel = () => splitflowS.date === TODAY ? 'Today' : splitflowS.date === TODAY - 1 ? 'Yesterday' : splitflowDate(splitflowS.date);
/** Keeps name and note as they are typed, and adds a photo on tap. */
function splitflowFields(el, say) {
  el.addEventListener('input', e => { const k = e.target.closest('[data-f]')?.dataset.f; if (k) splitflowS[k] = e.target.value; });
  for (const b of el.querySelectorAll('[data-photo]')) b.onclick = () => {
    if (splitflowS.photos >= 4) return say('4 photos is the most');
    splitflowS.photos++; say('Photo added');
    const t = el.querySelector('[data-photos]'); if (t) t.textContent = splitflowPhoto();
  };
}
sheet('split-details', {
  title: 'Details', group: 'Making a split', over: 'home',
  alts: [
    { name: 'Plain form', note: 'A short summary, then name, group, date, note and photo.', tall: true,
      css: splitflowSheet,
      html: () => `<button class="fx g12" data-open="split-how" style="width:100%;min-height:64px;border-block:1px solid var(--line)">${splitflowFaces(splitflowS.ids)}<span class="f1"><b class="b tn" style="display:block">${money(splitflowS.total)}</b><span class="s">${splitflowPaidBy()}</span></span>${ui.icon('next', 1)}</button>
        <div class="mt24" data-f="title">${ui.field('What was it for?', { value: splitflowS.title })}</div>
        <div class="mt8">${ui.row({ tile: ui.tile({ icon: 'users' }), title: 'Group', end: splitflowGroup(), open: 'split-who', chevron: 1 })}${ui.row({ tile: ui.tile({ icon: 'calendar' }), title: 'Date', end: splitflowDateLabel(), open: 'split-date', chevron: 1 })}</div>
        <div class="mt8" data-f="note">${ui.field('Note', { value: splitflowS.note, hint: 'Add note' })}</div>
        <div class="fx bt g12 mt24">${ui.btn('Add photo', { icon: 'camera', small: 1, cls: 'ph' }).replace('<button', '<button data-photo')}<span class="s" data-photos>${splitflowPhoto()}</span></div>
        ${splitflowSave()}`,
      mount(el, { say }) { splitflowFields(el, say); } },
    { name: 'The slip', note: 'Shows the split as your friends will get it, with edits under it.', tall: true,
      css: `${splitflowSheet} .ask input { width: 100%; min-width: 0; height: 52px; outline: 0; font-size: 26px; letter-spacing: -.035em; border-bottom: 1.5px solid var(--ask-line); } .ask .ln { display: flex; justify-content: space-between; gap: 12px; padding-top: 8px; font-size: 15px; font-feature-settings: 'tnum'; }`,
      html: () => { const c = splitflowCalc(); return `<div style="margin-inline:-8px">${ui.ask('Food', `<label data-f="title" style="padding-top:12px"><input value="${esc(splitflowS.title)}" aria-label="What was it for?"></label><p class="mt16">${ui.num(splitflowS.total, 'n60')}</p><p class="s mt8">${splitflowGroup()} · ${splitflowDate(splitflowS.date)}</p><div class="mt12" style="border-top:1px solid var(--ask-line);padding-top:4px">${splitflowS.ids.map(id => `<div class="ln"><span>${splitflowFirst(id)}${id === splitflowS.payer ? ' · paid' : ''}</span><b class="b">${money(c.share[id])}</b></div>`).join('')}</div>`)}</div>
        <div class="mt16">${ui.chips([ui.chip(splitflowDateLabel(), { icon: 'calendar', open: 'split-date' }), ui.chip(splitflowGroup(), { icon: 'users', open: 'split-who' }), ui.chip('Split', { icon: 'split', open: 'split-how' }), ui.chip(`<span data-photos>${splitflowS.photos ? splitflowPhoto() : 'Photo'}</span>`, { icon: 'camera' }).replace('<button', '<button data-photo')])}</div>
        <div class="mt16" data-f="note">${ui.field('Note', { value: splitflowS.note, hint: 'Add note' })}</div>
        ${splitflowSave()}`; },
      mount(el, { say }) { splitflowFields(el, say); } },
    { name: 'Fact sheet', note: 'Everything about the split as ruled lines you can tap to change.', tall: true,
      css: `${splitflowSheet} .fc { display: grid; grid-template-columns: 76px 1fr 18px; align-items: center; gap: 12px; width: 100%; min-height: 56px; border-bottom: 1px solid var(--line); font-size: 15px; text-align: left; } .fc > span:first-child { color: var(--soft); } .fc > :nth-child(2) { min-width: 0; text-align: right; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; font-weight: 500; font-feature-settings: 'tnum'; } .fc input { width: 100%; height: 52px; outline: 0; text-align: right; font-weight: 500; } .fc input::placeholder { color: var(--soft); font-weight: 400; } .fc svg { color: var(--soft); }`,
      html: () => { const s = splitflowS, c = splitflowCalc(); const line = (k, v, to) => `<button class="fc" ${to}><span>${k}</span><span>${v}</span>${ui.icon('next', 1)}</button>`; const inp = (k, key, v, hint) => `<label class="fc" data-f="${key}"><span>${k}</span><span><input value="${esc(v)}" placeholder="${hint}" aria-label="${k}"></span>${ui.icon('edit', 1)}</label>`; return `<div style="border-top:1px solid var(--ink)">${inp('Name', 'title', s.title, 'What was it for?')}${line('Amount', money(s.total), 'data-open="split-payment"')}${line('Paid by', splitflowName(s.payer), 'data-open="split-how"')}${line('Split', splitflowList(s.ids.map(id => `${splitflowFirst(id)}`)), 'data-open="split-who"')}${line('Each', s.mode === 'equal' ? money(c.share[s.ids[0]]) : splitflowMODES.find(m => m[0] === s.mode)[2].replace('by ', 'By '), 'data-open="split-how"')}${line('Group', splitflowGroup(), 'data-open="split-who"')}${line('Date', splitflowDateLabel(), 'data-open="split-date"')}${inp('Note', 'note', s.note, 'Add note')}<button class="fc" data-photo><span>Photos</span><span data-photos>${splitflowPhoto()}</span>${ui.icon('camera', 1)}</button></div>
        ${splitflowSave()}`; },
      mount(el, { say }) { splitflowFields(el, say); } },
    { name: 'Name it', note: 'Asks only for a name, large; date, photo and note sit quietly below.', tall: true,
      css: `${splitflowSheet} .nm input { width: 100%; height: 72px; outline: 0; text-align: center; font-size: 34px; font-weight: 300; letter-spacing: -.045em; border-bottom: 1.5px solid var(--faint); } .nm input:focus { border-color: var(--ink); } .nm input::placeholder { color: var(--soft); } .chips { justify-content: center; }
        .quiet { display: grid; grid-template-columns: repeat(3, 1fr); border-block: 1px solid var(--line); margin-top: auto; } .quiet button { display: grid; justify-items: center; gap: 4px; padding: 12px 4px; font-size: 13px; text-align: center; min-width: 0; } .quiet span { color: var(--soft); }`,
      html: () => `<div style="margin:auto 0;padding:16px 0" class="mid"><p class="p tn">${money(splitflowS.total)} between ${splitflowS.ids.length} of you</p>
          <label class="nm mt16" data-f="title" style="display:block"><input value="${esc(splitflowS.title)}" placeholder="What was it for?" aria-label="What was it for?"></label>
          <div class="mt16">${ui.chips(['Zomato dinner', 'Dinner', 'Food order'].map(n => `<span data-name="${n}">${ui.chip(n, { one: 'sfname', on: splitflowS.title === n })}</span>`))}</div></div>
        <div class="quiet"><button data-open="split-date">${ui.icon('calendar')}<b class="b">${splitflowDateLabel()}</b><span>Date</span></button><button data-photo>${ui.icon('camera')}<b class="b">Photo</b><span data-photos>${splitflowPhoto()}</span></button><button data-open="split-who">${ui.icon('users')}<b class="b">${splitflowGroup()}</b><span>Group</span></button></div>
        <div class="mt16" data-f="note">${ui.field('Note', { value: splitflowS.note, hint: 'Add note' })}</div>
        ${splitflowSave()}`,
      mount(el, { say }) { splitflowFields(el, say); for (const x of el.querySelectorAll('[data-name]')) x.onclick = () => { splitflowS.title = x.dataset.name; el.querySelector('.nm input').value = x.dataset.name; }; } },
  ],
});

/* ================= split-date ================= */
const splitflowDayRows = d => spentRows.filter(p => p.day === d);
const splitflowDateDone = () => splitflowAct(ui.btn('Done', { kind: 'full', wide: 1, open: 'split-details' }));
function splitflowDay(el, html, month) {
  const hook = () => { if (!month) return; for (const b of el.querySelectorAll('.month button:enabled')) { b.dataset.sf = 'day:' + b.textContent; b.classList.toggle('on', +b.textContent === splitflowS.date); } };
  splitflowLive(el, html, (k, v) => { splitflowS.date = Math.min(TODAY, Math.max(1, +v)); }, hook);
}
const splitflowQuick = () => ui.chips([[splitflowS.day, `Payment day, ${splitflowS.day} Dec`], [TODAY, 'Today'], [TODAY - 1, 'Yesterday']].filter((x, i, a) => a.findIndex(y => y[0] === x[0]) === i).map(([d, n]) => `<span data-sf="day:${d}">${ui.chip(n, { on: splitflowS.date === d })}</span>`));
const splitflowLongDay = d => ({ Mon: 'Monday', Tue: 'Tuesday', Wed: 'Wednesday', Thu: 'Thursday', Fri: 'Friday', Sat: 'Saturday', Sun: 'Sunday' })[splitflowWeekday(d)];
/** The month on show in "Any month": {y, m, jump}. null means the month of the chosen date. */
let splitflowCal = null;
const splitflowShown = () => splitflowCal || { y: splitflowAt(splitflowS.date).getUTCFullYear(), m: splitflowAt(splitflowS.date).getUTCMonth(), jump: false };
/** Any month of any year, weeks from Monday, days after today off. */
function splitflowGrid({ y, m }) {
  const lead = (new Date(Date.UTC(y, m, 1)).getUTCDay() + 6) % 7, days = new Date(Date.UTC(y, m + 1, 0)).getUTCDate();
  return `<div class="month">${DAY_NAMES.map(w => `<span>${w}</span>`).join('')}${'<b></b>'.repeat(lead)}${Array.from({ length: days }, (_, i) => { const n = splitflowDayNo(y, m, i + 1); return `<button data-sf="day:${n}" class="${n === TODAY ? 'today' : ''}" aria-current="${n === splitflowS.date}" ${n > TODAY ? 'disabled' : ''}>${i + 1}</button>`; }).join('')}${'<b></b>'.repeat(42 - lead - days)}</div>`;
}
const splitflowStep = (key, dir, label, off) => `<button class="arrow" data-sf="${key}:${dir}" aria-label="${label}" ${off ? 'disabled' : ''}>${ui.icon(dir < 0 ? 'back' : 'next')}</button>`;
const splitflowMonthCss = `.month .now { background: none; color: var(--ink); text-decoration: underline; text-underline-offset: 4px; } .month button { height: 46px; justify-content: center; padding: 0; } .month button.on { background: var(--ink); color: var(--page); }`;
sheet('split-date', {
  title: 'Date', group: 'Making a split', over: 'home',
  alts: [
    { name: 'Month grid', note: 'Shortcuts for the payment day and today, then the month.', tall: true,
      css: `${splitflowSheet} ${splitflowMonthCss} .month button { height: 56px; }`,
      html: () => `${splitflowQuick()}<p class="h mt24" style="margin-bottom:16px">December 2026</p>${ui.month({ plain: 1 })}<p class="s mt16">The payment was on ${splitflowDate(splitflowS.day)}.</p>${splitflowDateDone()}`,
      mount(el) { splitflowDay(el, this.html, true); } },
    { name: 'Big date', note: 'The chosen date stands large on colour above the month.', tall: true,
      css: `${splitflowSheet} ${splitflowMonthCss}`,
      html: () => `<div style="margin-inline:-8px">${ui.ask('~Transport', `<p class="num n74">${splitflowShort(splitflowS.date)}</p><p class="p mt8">${splitflowLongDay(splitflowS.date)}${splitflowS.date === splitflowS.day ? ', the day you paid' : splitflowS.date === TODAY ? ', today' : ''}</p>`, 'min-height:150px;justify-content:flex-end')}</div>
        <div class="mt16">${ui.month({ plain: 1 })}</div><div class="mt16">${splitflowQuick()}</div>${splitflowDateDone()}`,
      mount(el) { splitflowDay(el, this.html, true); } },
    { name: 'Day book', note: 'Pick a day by what you spent on it, newest first.', tall: true,
      css: `${splitflowSheet} ${splitflowRuled} .th, .tr { grid-template-columns: 84px 1fr auto 18px; } .tr { min-height: 48px; } .tr[aria-current=true] { font-weight: 600; border-bottom-color: var(--ink); } .tr svg { visibility: hidden; } .tr[aria-current=true] svg { visibility: visible; }`,
      html: () => `<div class="th"><span>Day</span><span>Paid to</span><span class="r">Spent</span><span></span></div>
        ${Array.from({ length: TODAY }, (_, i) => TODAY - i).map(d => { const rows = splitflowDayRows(d); return `<button class="tr" data-sf="day:${d}" aria-current="${splitflowS.date === d}"><span>${dayName(d)} ${d}</span><span class="soft">${d === splitflowS.day && splitflowS.payee ? splitflowS.payee + ', this payment' : rows.map(p => p.name).join(', ')}</span><span class="r">${money(dayTotal(d))}</span>${ui.icon('check', 1)}</button>`; }).join('')}
        ${splitflowDateDone()}`,
      mount(el) { splitflowDay(el, this.html); el.querySelector('[aria-current=true]')?.scrollIntoView({ block: 'center' }); el.closest('.sheet') && (el.closest('.sheet').scrollTop = 0); } },
    { name: 'Day by day', note: 'One large date you step through with two arrows.',
      css: `.d { display: grid; grid-template-columns: 56px 1fr 56px; align-items: center; text-align: center; padding: 24px 0; } .d > button { height: 72px; display: grid; place-items: center; } .d > button:disabled { opacity: .25; } .d .num { font-size: 140px; }`,
      html: () => { const d = splitflowS.date, rows = splitflowDayRows(d); return `<div class="d"><button data-sf="day:${d - 1}" aria-label="Day before" ${d <= 1 ? 'disabled' : ''}>${ui.icon('back')}</button><div><p class="num">${splitflowAt(d).getUTCDate()}</p><p class="say m mt8">${splitflowWeekday(d)}, ${splitflowMONTHS[splitflowAt(d).getUTCMonth()]}</p></div><button data-sf="day:${d + 1}" aria-label="Day after" ${d >= TODAY ? 'disabled' : ''}>${ui.icon('next')}</button></div>
        <p class="p mid" style="min-height:44px">${d === splitflowS.day ? 'The day you paid' : `${rows.length} ${rows.length === 1 ? 'payment' : 'payments'}, ${money(dayTotal(d))}`}</p>
        <div class="fx mt16" style="justify-content:center">${splitflowQuick()}</div><div class="mt24">${ui.btn('Done', { kind: 'full', wide: 1, open: 'split-details' })}</div>`; },
      mount(el) { splitflowDay(el, this.html); } },
    { name: 'Any month', note: 'Step back month by month, or tap the title to jump to any month and year.', tall: true,
      css: `${splitflowSheet} .ask { margin: 0 -8px; min-height: 108px; justify-content: flex-end; padding-block: 16px; }
        .nv { display: grid; grid-template-columns: 48px 1fr 48px; align-items: center; margin: 8px -8px 4px; } .nv .ttl { min-height: 48px; display: flex; align-items: center; justify-content: center; gap: 8px; font-size: 20px; font-weight: 500; white-space: nowrap; } .arrow { height: 48px; display: grid; place-items: center; } .arrow:disabled { opacity: .25; }
        .month { gap: 2px; } .month button { height: 44px; padding: 0; justify-content: center; } .month b { height: 44px; } .month button.today { text-decoration: underline; text-underline-offset: 5px; } .month button[aria-current=true] { background: var(--ink); color: var(--page); } .month button:disabled { opacity: .4; }
        .ms { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; height: 298px; align-content: center; } .ms button { height: 56px; text-align: center; border-radius: var(--r-ctl); background: var(--press); font-weight: 500; } .ms button[aria-current=true] { background: var(--ink); color: var(--page); } .ms button:disabled { opacity: .35; }`,
      html: () => { const v = splitflowShown(), d = splitflowS.date, now = v.y === 2026 && v.m === 11;
        return `${ui.ask('~Transport', `<p class="num n44">${splitflowShort(d)}</p><p class="p mt8">${splitflowLongDay(d)}${d === TODAY ? ', today' : d === TODAY - 1 ? ', yesterday' : d === splitflowS.day ? ', the day you paid' : ''}</p>`)}
        <div class="nv">${v.jump ? splitflowStep('year', -1, 'Year before', v.y <= 2000) : splitflowStep('month', -1, 'Month before', v.y <= 2000 && v.m === 0)}<button class="ttl tn" data-sf="jump:1" aria-expanded="${v.jump}" aria-label="${v.jump ? 'Back to the days' : 'Choose month and year'}">${v.jump ? v.y : `${splitflowMONTHS[v.m]} ${v.y}`}${ui.icon(v.jump ? 'up' : 'down', 1)}</button>${v.jump ? splitflowStep('year', 1, 'Year after', v.y >= 2026) : splitflowStep('month', 1, 'Month after', now)}</div>
        ${v.jump ? `<div class="ms">${splitflowMONTHS.map((n, i) => `<button data-sf="pickm:${i}" aria-current="${i === v.m}" ${v.y === 2026 && i > 11 ? 'disabled' : ''}>${n.slice(0, 3)}</button>`).join('')}</div>` : splitflowGrid(v)}
        <div class="mt8">${ui.chips([[TODAY, 'Today'], [TODAY - 1, 'Yesterday'], [splitflowS.day, `Paid ${splitflowS.day} Dec`]].map(([n, t]) => `<span data-sf="day:${n}">${ui.chip(t, { on: d === n })}</span>`))}</div>${splitflowDateDone()}`; },
      mount(el) {
        splitflowCal = null; el.innerHTML = this.html();
        splitflowLive(el, this.html, (key, value) => {
          const v = { ...splitflowShown() };
          if (key === 'day') { splitflowS.date = Math.min(TODAY, +value); splitflowCal = null; return; }
          if (key === 'month') { const at = new Date(Date.UTC(v.y, v.m + +value, 1)); v.y = at.getUTCFullYear(); v.m = at.getUTCMonth(); }
          if (key === 'year') v.y += +value;
          if (key === 'jump') v.jump = !v.jump;
          if (key === 'pickm') { v.m = +value; v.jump = false; }
          splitflowCal = v;
        });
      } },
  ],
});

/* ================= split-saved ================= */
const splitflowShareText = () => { const c = splitflowCalc(), s = splitflowS; return `${s.title}, ${money(s.total)}. Paid by ${s.payer === 'me' ? ME.first : splitflowFirst(s.payer)} on ${splitflowShort(s.date)}.<br>${s.ids.map(id => `${id === 'me' ? ME.first : splitflowFirst(id)}: ${money(c.share[id])}`).join('<br>')}`; };
const splitflowShare = { say: 'Opens your phone’s share sheet' };
sheet('split-saved', {
  title: 'Split saved', group: 'Making a split', over: 'home',
  alts: [
    { name: 'Receipt', note: 'A clean slip of who owes what, ready to share.', tall: true,
      css: `${splitflowSheet} .slip { border: 1px solid var(--line); border-radius: var(--r-card); padding: 24px 20px; } .cut { border-top: 1.5px dashed var(--faint); margin: 20px -20px 8px; } .ln { display: flex; align-items: center; gap: 12px; min-height: 60px; } .ln .mm { flex: 1; min-width: 0; font-weight: 500; } .ln small { display: block; font-weight: 400; font-size: 13px; color: var(--soft); }`,
      html: () => { const c = splitflowCalc(), s = splitflowS; return `<div class="slip"><div class="fx g12">${ui.tile(splitflowBill())}<div class="f1"><b class="b">${esc(s.title)}</b><p class="s">${splitflowGroup()} · ${splitflowDate(s.date)}</p></div></div><p class="mt24">${ui.num(s.total, 'n60')}</p><p class="s mt8">${splitflowPaidBy()}</p><div class="cut"></div>${s.ids.map(id => `<div class="ln">${splitflowFace(id)}<span class="mm">${splitflowFirst(id)}<small>${splitflowOwes(id, c)}</small></span><b class="b tn">${money(c.share[id])}</b></div>`).join('')}</div>
        <div class="mid mt12">${ui.btn('View split', { kind: 'text', go: 'split-detail' })}</div>
        ${splitflowAct(`<div class="fx g8">${ui.btn('Done', { flex: 1, close: 1 })}${ui.btn('Share', { kind: 'full', flex: 1, icon: 'share', ...splitflowShare })}</div>`)}`; } },
    { name: 'Coming back', note: 'Celebrates what returns to you and lets you remind each person.', tall: true,
      css: splitflowSheet,
      html: () => { const c = splitflowCalc(), s = splitflowS, head = splitflowHead(); return `<div style="margin-inline:-8px">${ui.ask('~Entertainment', `<p class="b" style="padding-top:72px">${head.label}</p><p class="num n74 mt8">${money(head.paise)}</p><p class="p mt12">${esc(s.title)}, ${money(s.total)}, saved to ${splitflowGroup()}.</p>`)}</div>
        <div class="mt16">${splitflowOthers().map(id => ui.row({ tile: ui.face(id), title: splitflowFirst(id), sub: `${splitflowOwes(id, c)} ${money(c.share[id])}`, still: 1, after: s.payer === 'me' ? ui.btn('Remind', { small: 1, say: `Reminder ready for ${splitflowFirst(id)}` }) : '' })).join('')}</div>
        <div class="mid">${ui.btn('View split', { kind: 'text', go: 'split-detail' })}</div>
        ${splitflowAct(`<div class="fx g8">${ui.btn('Done', { flex: 1, close: 1 })}${ui.btn('Share', { kind: 'full', flex: 1, icon: 'share', ...splitflowShare })}</div>`)}`; } },
    { name: 'Account book', note: 'The split entered as a ledger line, with what each person now owes in all.', tall: true,
      css: `${splitflowSheet} ${splitflowRuled} .th, .tr { grid-template-columns: 1fr 72px 92px; }`,
      html: () => { const c = splitflowCalc(), s = splitflowS; const now = id => PEOPLE[id].net + (s.payer === 'me' ? c.share[id] : s.payer === id ? -c.mine : 0); const word = n => n > 0 ? money(n) : n < 0 ? '−' + money(-n) : 'settled'; return `<div class="fx bt g12" style="align-items:flex-end"><div><p class="s">${splitflowDate(s.date)}</p><p class="b">${esc(s.title)}</p></div>${ui.num(s.total, 'n32')}</div>
        <div class="th mt24"><span>Person</span><span class="r">This split</span><span class="r">Owes you</span></div>
        ${s.ids.map(id => `<div class="tr"><span>${splitflowFirst(id)}${id === s.payer ? ' <span class="soft">paid</span>' : ''}</span><span class="r">${money(c.share[id])}</span><b class="b r">${id === 'me' ? '' : word(now(id))}</b></div>`).join('')}
        <div class="tr total"><span>Total</span><span class="r">${money(s.total)}</span><span class="r">${word(splitflowOthers().reduce((t, id) => t + now(id), 0))}</span></div>
        <p class="s mt12">“Owes you” counts everything open between you. A minus means you owe them.</p>
        <div class="fx g16 mt8">${ui.btn('View split', { kind: 'text', go: 'split-detail' })}${ui.btn('Copy text', { kind: 'text', say: 'Copied' })}</div>
        ${splitflowAct(`<div class="fx g8">${ui.btn('Done', { flex: 1, close: 1 })}${ui.btn('Share', { kind: 'full', flex: 1, icon: 'share', ...splitflowShare })}</div>`)}`; } },
    { name: 'Send it', note: 'Shows the exact message and makes sending it the one thing to do.', tall: true,
      css: `${splitflowSheet} .msg { background: var(--press); border-radius: var(--r-card) var(--r-card) 6px var(--r-card); padding: 20px; font-size: 20px; line-height: 1.6; letter-spacing: -.015em; font-feature-settings: 'tnum'; margin-left: 24px; }`,
      html: () => `<div style="margin:auto 0"><h2 class="say xl">Saved.<br>Now tell them.</h2><p class="p mt12">${splitflowList(splitflowOthers().map(splitflowFirst))} on Fincy can already see it.</p><p class="msg mt24">${splitflowShareText()}</p></div>
        ${splitflowAct(`${ui.btn('Share this message', { kind: 'full', wide: 1, icon: 'share', ...splitflowShare })}<div class="fx mt8" style="justify-content:center;gap:24px">${ui.btn('View split', { kind: 'text', go: 'split-detail' })}${ui.btn('Done', { kind: 'text', close: 1 })}</div>`)}` },
  ],
});

/* ================= split-detail ================= */
const splitflowIcons = () => ui.ib('edit', 'Edit split', { open: 'split-details' }) + ui.ib('share', 'Share split', splitflowShare);
const splitflowHistory = () => [['You added this', 'Today, 9:41 am'], [`${splitflowS.payer === 'me' ? 'You' : splitflowFirst(splitflowS.payer)} paid ${splitflowS.payee || 'the bill'}`, `${splitflowDate(splitflowS.day)}, ${splitflowS.time}`]];
const splitflowDelete = () => ui.btn('Delete split', { kind: 'text', icon: 'trash', open: 'dlg-delete-split', cls: 'bad' });
screen('split-detail', {
  title: 'Split', group: 'Making a split', from: 'splits',
  alts: [
    { name: 'Open receipt', note: 'The amount, each share, then how it happened.',
      css: `.h1 { display: grid; grid-template-columns: 24px 1fr; gap: 12px; padding-bottom: 18px; position: relative; } .h1 i { width: 1px; background: var(--faint); justify-self: center; position: relative; top: 4px; } .h1 i::before { content: ''; position: absolute; top: 4px; left: -3px; width: 7px; height: 7px; background: var(--ink); transform: rotate(45deg); }`,
      html: () => { const c = splitflowCalc(), s = splitflowS; return `${ui.top('', { actions: splitflowIcons() })}
        <div class="fx g12 mt16">${ui.tile(splitflowBill())}<div class="f1"><h2>${esc(s.title)}</h2><p class="s">${splitflowGroup()} · ${splitflowDate(s.date)}</p></div></div>
        <p class="mt24">${ui.num(s.total, 'n74')}</p><p class="p mt12">${splitflowPaidBy()}</p>
        ${ui.sec('Shares')}${s.ids.map(id => ui.row({ tile: splitflowFace(id), title: splitflowFirst(id), sub: splitflowOwes(id, c), end: money(c.share[id]), go: id === 'me' ? '' : 'person', still: id === 'me' })).join('')}
        ${ui.sec('History')}<div class="mt8">${splitflowHistory().map(([a, b]) => `<div class="h1"><i></i><div><p class="b">${a}</p><p class="s">${b}</p></div></div>`).join('')}</div>
        <div class="mt16">${splitflowDelete()}</div>`; } },
    { name: 'Lead colour', note: 'What returns to you leads on colour, with a settle button right there.',
      css: `.ask .ib { color: var(--ask-ink); }`,
      html: () => { const c = splitflowCalc(), s = splitflowS, head = splitflowHead(); return `${ui.top(esc(s.title), { actions: splitflowIcons() })}
        <div class="mt8" style="margin-inline:-8px">${ui.ask('Food', `<p class="s">${splitflowGroup()} · ${splitflowDate(s.date)}</p><p class="b" style="padding-top:72px">${head.label}</p><p class="num n74 mt8">${money(head.paise)}</p><p class="p mt8">of ${money(s.total)}. ${splitflowPaidBy()}.</p><div class="mt16">${ui.btn('Settle up', { kind: 'full', wide: 1, open: 'settle' })}</div>`)}</div>
        <div class="mt24">${ui.seg([{ label: 'Shares', show: 'sf-sh' }, { label: 'History', show: 'sf-hi' }], 0, { wide: 1 })}</div>
        ${ui.panel('sf-sh', `<div class="mt8">${s.ids.map(id => ui.row({ tile: splitflowFace(id), title: splitflowFirst(id), sub: splitflowOwes(id, c), end: money(c.share[id]), still: 1 })).join('')}</div>`, true)}
        ${ui.panel('sf-hi', `<div class="mt8">${splitflowHistory().map(([a, b]) => ui.row({ tile: ui.tile({ icon: 'clock' }), title: a, sub: b, still: 1 })).join('')}</div>`)}
        <div class="mt16 mid">${splitflowDelete()}</div>`; } },
    { name: 'Ledger page', note: 'Paid, share and balance for each person on one ruled page.',
      css: `${splitflowRuled} .th, .tr { grid-template-columns: 1fr 74px 74px 82px; gap: 8px; } .two { grid-template-columns: 90px 1fr !important; }`,
      html: () => { const c = splitflowCalc(), s = splitflowS; const bal = id => (id === s.payer ? s.total : 0) - c.share[id]; return `${ui.top('Split', { actions: splitflowIcons() })}
        <div class="fx bt g12 mt16" style="align-items:flex-end"><div class="f1"><h2>${esc(s.title)}</h2><p class="s">${splitflowDate(s.date)} · ${s.time}</p></div>${ui.num(s.total, 'n44')}</div>
        <div class="th mt24"><span>Person</span><span class="r">Paid</span><span class="r">Share</span><span class="r">Balance</span></div>
        ${s.ids.map(id => `<div class="tr"><span>${splitflowFirst(id)}</span><span class="r ${id === s.payer ? '' : 'soft'}">${money(id === s.payer ? s.total : 0)}</span><span class="r">${money(c.share[id])}</span><b class="b r">${bal(id) > 0 ? '+' : bal(id) < 0 ? '−' : ''}${money(bal(id))}</b></div>`).join('')}
        <div class="tr total"><span>Total</span><span class="r">${money(s.total)}</span><span class="r">${money(s.total)}</span><span class="r">${money(0)}</span></div>
        <div class="mt24" style="border-top:1px solid var(--ink)">${[['Group', splitflowGroup()], ['Split', splitflowMODES.find(m => m[0] === s.mode)[1]], ['Paid by', splitflowName(s.payer)], ['Note', esc(s.note) || 'None'], ['Photos', s.photos ? `${s.photos} added` : 'None']].map(([a, b]) => `<div class="tr two"><span class="soft">${a}</span><span class="r">${b}</span></div>`).join('')}</div>
        ${ui.sec('History')}${splitflowHistory().map(([a, b]) => `<div class="tr two"><span class="soft">${b.split(',')[0]}</span><span class="r">${a}</span></div>`).join('')}
        <div class="fx g8 mt24">${ui.btn('Settle up', { flex: 1, open: 'settle' })}${ui.btn('Delete split', { flex: 1, kind: 'bad', open: 'dlg-delete-split' })}</div>`; } },
    { name: 'Person cards', note: 'One big figure, then swipe through each person’s share.',
      css: `.pc { width: 220px; border: 1px solid var(--line); border-radius: var(--r-card); padding: 20px; display: flex; flex-direction: column; gap: 4px; min-height: 248px; }`,
      cls: 'fixed',
      html: () => { const c = splitflowCalc(), s = splitflowS, head = splitflowHead(); return `${ui.top('', { actions: splitflowIcons() })}
        <div class="mid" style="margin:auto 0"><p class="soft">${head.label}</p><p class="num mt12" style="font-size:96px">${money(head.paise)}</p><p class="p mt16">${esc(s.title)}, ${money(s.total)}<br>${splitflowGroup()} · ${splitflowDate(s.date)}</p></div>
        <div class="x">${[...splitflowOthers(), ...s.ids.filter(id => id === 'me')].map(id => `<div class="pc">${splitflowFace(id, 'lg')}<p class="b mt12">${splitflowFirst(id)}</p><p class="s">${splitflowOwes(id, c)}</p><p class="mt8">${ui.num(c.share[id], 'n44')}</p>${id !== 'me' && s.payer === 'me' ? `<div class="mt12">${ui.btn('Remind', { small: 1, wide: 1, say: `Reminder ready for ${splitflowFirst(id)}` })}</div>` : ''}</div>`).join('')}</div>
        <div class="fx bt mt16">${ui.btn('History', { kind: 'text', icon: 'clock', say: splitflowHistory()[0].join(', ').replace(',', '') })}${splitflowDelete()}</div>
        <div style="margin-bottom:-12px">${ui.btn('Settle up', { kind: 'full', wide: 1, open: 'settle' })}</div>`; } },
  ],
});

/* ================= split-wait ================= */
const splitflowWAIT = 10;
/** Counts down, then sends. Undo goes back to the details with nothing sent. */
function splitflowCount(el, { go, open, say, still }) {
  let left = splitflowWAIT;
  el.querySelector('[data-undo]').onclick = () => { left = -1; go('home'); open('split-details'); say('Not sent'); };
  if (still) return;
  const tick = setInterval(() => {
    if (!el.isConnected || left < 0) return clearInterval(tick);
    left--;
    for (const x of el.querySelectorAll('[data-left]')) x.textContent = left;
    for (const x of el.querySelectorAll('[data-drain]')) x.style.width = left / splitflowWAIT * 100 + '%';
    if (left === 0) { clearInterval(tick); go('home'); open('split-saved'); }
  }, 1000);
}
const splitflowUndo = (kind = 'full') => ui.btn('Undo, don’t send', { kind, wide: 1 }).replace('<button', '<button data-undo');
const splitflowFree = 'Free plan: 3 splits a day without waiting.';
const splitflowSendsTo = () => splitflowList(splitflowOthers().map(splitflowFirst)) || 'your friends';
const splitflowTicks = `.tk { display: grid; grid-template-columns: repeat(3, 1fr) 12px repeat(2, 1fr); gap: 6px; } .tk i { height: 44px; background: var(--ink); border-radius: 6px; } .tk i.w { background: repeating-linear-gradient(135deg, var(--ink) 0 3px, transparent 3px 7px); border: 1px solid var(--ink); } .tk b { grid-column: span 3; font-weight: 500; font-size: 13px; } .tk b + b { grid-column: span 3; text-align: right; }`;
const splitflowDrain = `.dr { display: block; height: 3px; background: var(--line); } .dr i { display: block; height: 100%; width: 100%; background: var(--ink); transition: width 1s linear; }`;
screen('split-wait', {
  title: 'Wait before a split', group: 'Making a split', from: 'home',
  alts: [
    { name: 'Countdown', note: 'Seconds, a draining line, and who is about to hear of it.', cls: 'fixed',
      css: splitflowDrain,
      html: () => { const c = splitflowCalc(); return `${ui.top('')}<h2 class="say mt24">One moment</h2><p class="p mt8">Sends to ${splitflowSendsTo()} in</p>
        <p class="mt16 fx g12" style="align-items:baseline"><span class="num" style="font-size:120px" data-left>${splitflowWAIT}</span><span class="soft">seconds</span></p><span class="dr mt16"><i data-drain></i></span>
        <div class="mt16">${splitflowOthers().map(id => ui.row({ tile: ui.face(id), title: splitflowFirst(id), sub: splitflowOwes(id, c), end: money(c.share[id]), still: 1 })).join('')}</div>
        <div class="grow"><p class="s mid">${splitflowFree}</p><div class="mid">${ui.btn('Go unlimited', { kind: 'text', go: 'paywall' })}</div><div class="mt8">${splitflowUndo()}</div></div>`; },
      mount: splitflowCount },
    { name: 'On colour', note: 'The seconds fill a coloured panel; undo waits below.', cls: 'fixed',
      css: `${splitflowDrain} .ask { margin: 8px -8px 0; flex: 1; justify-content: space-between; } .ask .dr { background: var(--ask-line); } .ask .dr i { background: var(--ask-ink); }`,
      html: () => `${ui.top('')}${ui.ask('~Subscriptions', `<div><h2 class="say">One moment</h2><p class="p mt8">${esc(splitflowS.title)}, ${money(splitflowS.total)}, goes to ${splitflowSendsTo()}.</p></div><div><p class="num" style="font-size:180px;margin-left:-8px" data-left>${splitflowWAIT}</p><p class="p" style="margin-bottom:16px">seconds to go</p><span class="dr"><i data-drain></i></span></div>`)}
        <p class="s mid mt16">${splitflowFree}</p><div class="fx g8 mt12">${ui.btn('Go unlimited', { flex: 1, go: 'paywall' })}${ui.btn('Undo', { kind: 'full', flex: 1 }).replace('<button', '<button data-undo')}</div>`,
      mount: splitflowCount },
    { name: 'Outbox', note: 'A send table: each person, their share and the time left.', cls: 'fixed',
      css: `${splitflowRuled} ${splitflowDrain} .th, .tr { grid-template-columns: 1fr 80px 64px; }`,
      html: () => { const c = splitflowCalc(); return `${ui.top('Outbox')}<div class="fx bt g12 mt16" style="align-items:flex-end"><div class="f1"><h2>${esc(splitflowS.title)}</h2><p class="s">${splitflowGroup()} · ${splitflowDate(splitflowS.date)}</p></div>${ui.num(splitflowS.total, 'n32')}</div>
        <div class="th mt24"><span>Goes to</span><span class="r">Share</span><span class="r">Sends in</span></div>
        ${splitflowOthers().map(id => `<div class="tr"><span>${splitflowName(id)}</span><b class="b r">${money(c.share[id])}</b><span class="r"><span data-left>${splitflowWAIT}</span> s</span></div>`).join('')}
        <span class="dr"><i data-drain></i></span>
        <div class="mt36" style="border-top:1px solid var(--ink)">${[['Splits 1 to 3 today', 'No wait'], ['Splits 4 and 5', `${splitflowWAIT} seconds`], ['This one', 'Your 4th']].map(([a, b]) => `<div class="tr" style="grid-template-columns:1fr auto"><span class="soft">${a}</span><span class="r">${b}</span></div>`).join('')}</div>
        <div class="grow"><div class="mid">${ui.btn('Go unlimited', { kind: 'text', go: 'paywall' })}</div><div class="mt8">${splitflowUndo()}</div></div>`; },
      mount: splitflowCount },
    { name: 'Big undo', note: 'A huge second count and one large button to stop it.', cls: 'fixed',
      css: `.un { height: 132px; border-radius: var(--r-card); border: 1.5px solid var(--ink); display: grid; place-content: center; text-align: center; width: 100%; } .un b { font-size: 34px; font-weight: 300; letter-spacing: -.045em; display: block; } .un:active { background: var(--press); }`,
      html: () => `${ui.top('')}<div class="mid" style="margin:auto 0"><p class="num" style="font-size:240px;line-height:.9" data-left>${splitflowWAIT}</p><p class="say m mt24">Sending to ${splitflowSendsTo()}</p><p class="p mt12 tn">${money(splitflowS.total)} · ${esc(splitflowS.title)}</p></div>
        <button class="un" data-undo><b>Undo</b><span class="s">Nothing has been sent yet</span></button>
        <p class="s mid mt16">${splitflowFree}</p><div class="mid" style="margin-bottom:-24px">${ui.btn('Go unlimited', { kind: 'text', go: 'paywall' })}</div>`,
      mount: splitflowCount },
    { name: 'Wait first', note: 'The 10 seconds come when you tap Split, before you have filled in anything.', cls: 'fixed',
      css: `${splitflowDrain} ${splitflowTicks} .tk i.o { background: none; border: 1px solid var(--faint); } .odo { font-size: 200px; justify-content: center; } .dr { width: 160px; margin: 8px auto 0; }`,
      html: () => `${ui.top('')}<h2 class="say xl mt16">4th split today</h2><p class="p mt12">Your first 3 went straight through. The 4th and 5th each wait ${splitflowWAIT} seconds.</p>
        <div class="tk mt24" role="img" aria-label="3 free splits used, this is the 4th of 5"><i></i><i></i><i></i><span></span><i class="w"></i><i class="o"></i><b>3 free</b><b>2 after a wait</b></div>
        <div class="mid" style="margin:auto 0">${ui.odo(splitflowWAIT, '')}<p class="p mt8" data-then>Then you choose the payment</p><span class="dr mt16"><i data-drain></i></span></div>
        ${ui.btn('Choose a payment', { kind: 'full', wide: 1, off: 1, cls: 'on' })}<div class="mt8">${ui.btn('Skip the wait with Premium', { wide: 1, go: 'paywall' })}</div><div class="mid" style="margin-bottom:-20px">${ui.btn('Not now', { kind: 'text', back: 1 })}</div>`,
      mount(el, { go, open, still }) {
        const next = el.querySelector('.on'), on = () => { go('home'); open('split-payment'); };
        next.onclick = on;
        if (still) return;
        let left = splitflowWAIT;
        const drain = el.querySelector('[data-drain]'), tick = setInterval(() => {
          if (!el.isConnected) return clearInterval(tick);
          left--;
          setOdo(el.querySelector('.odo'), left);
          drain.style.width = left / splitflowWAIT * 100 + '%';
          if (left) return;
          clearInterval(tick);
          next.disabled = false;
          el.querySelector('[data-then]').textContent = 'Ready. Opening your payments';
          setTimeout(() => { if (el.isConnected && !document.querySelector('#tops .sheet')) on(); }, 1200);
        }, 1000);
      } },
  ],
});

/* ================= split-limit ================= */
const splitflowLimitTitle = 'You’ve used today’s free splits';
const splitflowLimitBody = 'Free plan includes 3 splits a day, and 2 more after a short wait. New splits at 12 am, or go unlimited.';
const splitflowPremium = () => ui.btn('See Premium', { kind: 'full', wide: 1, go: 'paywall' });
screen('split-limit', {
  title: 'Daily limit', group: 'Making a split', from: 'home',
  alts: [
    { name: 'Five used', note: 'Says it plainly and shows the five you used.', cls: 'fixed',
      css: splitflowTicks,
      html: () => `${ui.top('')}<div style="margin:auto 0"><div class="tk" role="img" aria-label="5 of 5 free splits used"><i></i><i></i><i></i><span></span><i class="w"></i><i class="w"></i><b>3 free</b><b>2 after a wait</b></div>
        <h2 class="say xl mt36">${splitflowLimitTitle}</h2><p class="p mt16">${splitflowLimitBody}</p></div>
        ${splitflowPremium()}<div class="mt8">${ui.btn('Not now', { wide: 1, back: 1 })}</div>` },
    { name: 'Premium card', note: 'The way past the limit leads, on a coloured card.', cls: 'fixed',
      css: `.ask { margin: 8px -8px 0; flex: 1; justify-content: flex-end; }`,
      html: () => `${ui.top('')}${ui.ask('~Entertainment', `<h2 class="say xl">${splitflowLimitTitle}</h2><p class="p mt16">${splitflowLimitBody}</p><div class="mt24">${splitflowPremium()}</div>`)}
        <div class="mt16">${ui.fact('Used today', '5 of 5')}${ui.fact('New splits', 'At 12 am')}</div><div class="mt12">${ui.btn('Not now', { wide: 1, back: 1 })}</div>` },
    { name: 'Plan table', note: 'Free and Premium side by side with today’s count.', cls: 'fixed',
      css: `${splitflowRuled} .th, .tr { grid-template-columns: 1fr 84px 84px; } .th { min-height: 40px; } .tr > :not(:first-child), .th > :not(:first-child) { text-align: right; }`,
      html: () => `${ui.top('Daily limit')}<h2 class="say mt16">${splitflowLimitTitle}</h2><p class="p mt12">New splits at 12 am, or go unlimited.</p>
        <div class="th mt36"><span>Splits each day</span><span>Free</span><span>Premium</span></div>
        <div class="tr"><span>Without waiting</span><span>3</span><b class="b">Unlimited</b></div>
        <div class="tr"><span>After a short wait</span><span>2 more</span><b class="b">No wait</b></div>
        <div class="tr total"><span>Used today</span><span>5 of 5</span><span></span></div>
        <div class="tr"><span class="soft">New splits</span><span></span><span>At 12 am</span></div>
        <div class="grow">${splitflowPremium()}<div class="mt8">${ui.btn('Not now', { wide: 1, back: 1 })}</div></div>` },
    { name: 'Until midnight', note: 'Counts down to when your free splits return.', cls: 'fixed',
      css: `.u { font-size: 32px; letter-spacing: 0; margin-left: 8px; color: var(--soft); }`,
      html: () => `${ui.top('')}<div class="mid" style="margin:auto 0"><p class="soft">Free splits return in</p><p class="num mt16" style="font-size:96px">14<span class="u">h</span> 19<span class="u">m</span></p>
        <h2 class="say m mt36">${splitflowLimitTitle}</h2><p class="p mt12" style="max-width:300px;margin-inline:auto">3 without waiting and 2 after a short wait. All 5 are done.</p></div>
        ${splitflowPremium()}<div class="mid mt8" style="margin-bottom:-16px">${ui.btn('Not now', { kind: 'text', back: 1 })}</div>` },
    { name: 'Back at 12 am', note: 'What you used, a live countdown to 12 am, and a reminder if you want one.', cls: 'fixed',
      css: `${splitflowTicks} .tk i.o { background: none; border: 1px solid var(--faint); } .num u { text-decoration: none; font-size: .36em; color: var(--soft); margin: 0 10px 0 4px; letter-spacing: 0; }
        .rm { display: flex; align-items: center; justify-content: space-between; gap: 12px; min-height: 68px; border-block: 1px solid var(--line); margin-bottom: 16px; } .rm span b { display: block; font-weight: 500; }`,
      html: () => `${ui.top('')}<div style="margin:auto 0"><div class="tk" role="img" aria-label="5 of 5 free splits used today"><i></i><i></i><i></i><span></span><i class="w"></i><i class="w"></i><b>3 free</b><b>2 after a wait</b></div>
        <h2 class="say mt36" data-head>You’ve used all 5 splits today</h2><p class="p mt24" data-when>New splits at 12 am, in</p><p class="num n60 mt12" data-clock role="timer">14<u>h</u>19<u>min</u>00<u>s</u></p></div>
        <div class="rm"><span><b>Remind me at 12 am</b><span class="s">One notification when they are back</span></span>${ui.toggle(splitflowS.remind, 'Remind me at 12 am')}</div>
        ${splitflowPremium()}<div class="mid mt8" style="margin-bottom:-16px">${ui.btn('Not now', { kind: 'text', back: 1 })}</div>`,
      mount(el, { say, still, open }) {
        const sw = el.querySelector('.tg');
        sw.addEventListener('click', () => { splitflowS.remind = sw.getAttribute('aria-checked') !== 'true'; say(splitflowS.remind ? 'Reminder set for 12 am' : 'Reminder off'); });
        if (still) return;
        const until = Date.now() + (14 * 60 + 19) * 60000, two = n => String(n).padStart(2, '0'); // 9:41 am to 12 am
        const tick = setInterval(() => {
          if (!el.isConnected) return clearInterval(tick);
          const left = Math.max(0, Math.round((until - Date.now()) / 1000));
          el.querySelector('[data-clock]').innerHTML = `${Math.floor(left / 3600)}<u>h</u>${two(Math.floor(left / 60) % 60)}<u>min</u>${two(left % 60)}<u>s</u>`;
          if (left) return;
          clearInterval(tick);
          el.querySelector('[data-head]').textContent = 'Your free splits are back';
          el.querySelector('[data-when]').textContent = '3 straight away, 2 more after a short wait';
          el.querySelector('[data-clock]').hidden = true; el.querySelector('.rm').hidden = true;
          for (const x of el.querySelectorAll('.tk i')) x.className = 'o';
          const b = el.querySelector('.btn.full'); b.textContent = 'Split a bill'; delete b.dataset.go; b.onclick = () => open('split-payment');
        }, 1000);
      } },
  ],
});
