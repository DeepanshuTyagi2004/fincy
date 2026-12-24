const FLOWS = [
  ['Hills', 'In the app now. It moves too slowly to notice.'], ['River', 'Long folds running across the card.'], ['Passing light', 'A wide sheen crosses, rests, then returns.'], ['Molten', 'Metal slowly turning over itself.'],
  ['Ribbon', 'One band that twists as it travels, like your logo.'], ['Strands', 'Fine threads drawn along.'], ['Curtain', 'Hanging folds that sway.'], ['Smoke', 'Soft light drifting upward.'],
];
const esc = s => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;');
const money = (a, size, w = 400) => { const [r, p] = a.replace('₹', '').split('.'); return `<span class="amt" style="font-size:${size}px;font-weight:${w}"><i>₹</i>${r}${p ? `<small>.${p}</small>` : ''}</span>`; };
const btn = (l, c = '') => `<button class="b ${c}" data-do="${c.includes('plain') || c.includes('no') ? 'no' : 'yes'}">${esc(l)}</button>`;
const acts = (c, cls = '') => c.acts && c.acts.length ? `<div class="acts ${cls}">${c.acts.map((l, i) => btn(l, i ? 'no' : c.perm ? 'red' : 'yes')).join('')}</div>` : '';
const long = c => (c.acts || []).join('').length > 27 ? 'stack' : '';
const PAYS = [
  { tab: 'With a guess', name: 'Ramesh Kumar', left: '4 to answer', amt: '₹1,240.50', q: 'Groceries?', p: 'Yesterday, 9:42 pm · Your last 4 payments to Ramesh were groceries', acts: ['Yes, groceries', 'Change', 'Split'], picks: ['Groceries', 'Food', 'Home', 'More'] },
  { tab: 'No guess', name: 'UPI payment · slice', left: '9 to answer', amt: '₹107', q: 'What was it?', p: '3 Nov 2026, 10:23 pm · No guess yet', acts: ['Pick a category', 'Split'], picks: ['Food', 'Travel', 'Shopping', 'More'] },
  { tab: 'Large amount', name: 'Prestige Estates', left: '1 to answer', amt: '₹12,34,567', q: 'Rent?', p: '1 Dec 2026, 10:00 am · You paid them last month too', acts: ['Yes, rent', 'Change', 'Split'], picks: ['Rent', 'Bills', 'Home', 'More'] },
];
const head = c => c.name || c.left ? `<div class="row"><span class="name">${esc(c.name || '')}</span>${c.left ? `<span class="left">${esc(c.left)}</span>` : ''}</div>` : '';
const size = (c, s) => c.amt.length > 9 ? s * .78 : s;
const said = c => c.q.replace(/\?$/, '');
const ASKS = [
  ['Now', 'Gap on top, amount first.', c => `${head(c)}<div style="height:52px"></div>${money(c.amt, 52)}<div class="q" style="margin-top:12px">${esc(c.q)}</div><p class="p" style="margin-top:2px">${esc(c.p)}</p>${acts(c, long(c))}`],
  ['Tight', 'Same order, no gap, larger amount.', c => `${head(c)}<div style="margin-top:20px">${money(c.amt, size(c, 64), 300)}</div><div class="q" style="margin-top:14px">${esc(c.q)}</div><p class="p" style="margin-top:4px">${esc(c.p)}</p>${acts(c, long(c))}`],
  ['Said in words', 'One sentence, no small labels to match up.', c => `<div class="big">${money(c.amt, 31, 500)} <span>${esc(c.verb || 'to')}</span> ${esc(c.name || '')}<span>.</span><br>${esc(c.q)}</div><p class="p" style="margin-top:12px">${esc(c.p)}</p>${acts(c, long(c))}`],
  ['Name and amount', 'Reads like a line in your list, then asks.', c => `<div class="row" style="align-items:center"><div style="min-width:0"><div class="name" style="font-size:19px">${esc(c.name || '')}</div><div class="left" style="white-space:normal">${esc(c.p.split(' · ')[0])}</div></div>${money(c.amt, size(c, 34))}</div><div class="t" style="margin-top:28px">${esc(c.q)}</div>${c.p.includes(' · ') ? `<p class="p" style="margin-top:4px">${esc(c.p.split(' · ')[1])}</p>` : ''}${acts(c, long(c))}`],
  ['Centred', 'Quiet and even, one thing under another.', c => `<div style="text-align:center"><div class="name" style="color:var(--ts)">${esc(c.name || '')}</div><div style="margin-top:14px">${money(c.amt, size(c, 60), 300)}</div><div class="q" style="margin-top:14px">${esc(c.q)}</div><p class="p" style="margin-top:4px;text-wrap:balance">${esc(c.p)}</p></div>${acts(c, long(c))}`],
  ['Answer in one tap', 'Likely categories are the buttons.', c => `<div class="row"><span class="name">${esc(c.name || '')}</span>${money(c.amt, size(c, 34))}</div><div class="t" style="margin-top:24px">${esc(c.picks ? 'What was it?' : c.q)}</div><p class="p" style="margin-top:4px">${esc(c.p)}</p>${c.picks ? `<div class="chips">${c.picks.map((l, i) => btn(l, i ? 'no' : c.acts[0][0] === 'Y' ? 'yes' : 'no')).join('')}${btn('Split', 'no')}</div>` : acts(c, long(c))}`],
];
const facts = c => `<div class="facts"><div><span>Goes</span><span>${esc(c.goes)}</span></div>${c.stays ? `<div><span>Stays</span><span>${esc(c.stays)}</span></div>` : ''}</div>${c.note ? `<p class="p" style="margin-top:12px">${esc(c.note)}</p>` : ''}`;
const plain = c => c.goes ? facts(c) : `<p class="p" style="margin-top:10px">${esc(c.p)}</p>`;
const low = s => /^[A-Z][a-z]/.test(s) && !/^(Gmail|Fincy|Google|Rohan|Kabir)/.test(s) ? s[0].toLowerCase() + s.slice(1) : s;
const DIALOGS = [
  ['Goes and stays', 'In the app now.', c => `<div style="height:18px"></div><div class="t">${esc(c.title)}</div>${plain(c)}${acts(c, long(c) || 'even')}`],
  ['Large question', 'The question is the card. Facts stay small.', c => `<div class="big" style="font-weight:400">${esc(c.title)}</div>${plain(c)}${acts(c, long(c) || 'even')}`],
  ['Side by side', 'What goes on the left, what stays on the right.', c => `<div class="t">${esc(c.title)}</div>${c.goes ? `<div class="two"><div><b>Goes</b>${esc(c.goes)}</div><div><b>Stays</b>${esc(c.stays || 'Nothing')}</div></div>${c.note ? `<p class="p" style="margin-top:14px">${esc(c.note)}</p>` : ''}` : plain(c)}${acts(c, long(c) || 'even')}`],
  ['Two sentences', 'Reads the way you would say it.', c => `<div class="t">${esc(c.title)}</div><p class="p" style="margin-top:10px;font-size:16px">${c.goes ? `This removes ${esc(low(c.goes))}.${c.stays ? ` It keeps ${esc(low(c.stays))}.` : ''}${c.note ? ' ' + esc(c.note) : ''}` : esc(c.p)}</p>${acts(c, long(c) || 'even')}`],
  ['Stacked buttons', 'Full-width buttons, easy to reach with a thumb.', c => `<div class="t">${esc(c.title)}</div>${plain(c)}${acts(c, 'stack')}`],
  ['Centred', 'Matches the centred payment card.', c => `<div style="text-align:center"><div class="t">${esc(c.title)}</div><p class="p" style="margin-top:10px;text-wrap:balance">${c.goes ? `Goes: ${esc(low(c.goes))}.${c.stays ? `<br>Stays: ${esc(low(c.stays))}.` : ''}${c.note ? `<br>${esc(c.note)}` : ''}` : esc(c.p)}</p></div>${acts(c, long(c) || 'even')}`],
];
const st = { theme: 'ink', speed: 1, power: .55, flow: 1, metal: 1, ask: 1, dialog: 1, pay: 1, what: 0, view: 'home' };
const $ = id => document.getElementById(id); let seed = 0;
const wear = m => Object.entries(METALS[m][st.theme].css).map(([k, v]) => `--${k}:${v}`).join(';');
const card = (html, o = {}) => `<div class="card ${o.cls || ''}" style="${o.metal === undefined ? '' : wear(o.metal)}"><canvas aria-hidden="true" data-flow="${o.flow ?? ''}" ${o.metal === undefined ? '' : `data-metal="${o.metal}"`} data-seed="${seed++ % 9}"></canvas>${html}</div>`;
const KIND = {
  ask: c => card(ASKS[st.ask][2](c)), dialog: c => card(DIALOGS[st.dialog][2](c)),
  note: c => card(`${head(c)}<div class="t" style="${c.name || c.left ? 'margin-top:20px' : ''}">${esc(c.title)}</div>${c.p ? `<p class="p" style="margin-top:8px">${esc(c.p)}</p>` : ''}${acts(c, long(c))}`),
  banner: c => { const words = `<div class="name">${esc(c.title)}</div>${c.p ? `<p class="p" style="margin-top:2px">${esc(c.p)}</p>` : ''}`; return c.acts.length === 1 ? card(`<div>${words}</div>${btn(c.acts[0], 'yes')}`, { cls: 'banner line' }) : card(words + acts(c, long(c)), { cls: 'banner' }); },
  toast: c => card(`<span style="flex:1;font-weight:500;padding:10px 0">${esc(c.title)}</span>${c.acts ? btn(c.acts[0], 'no') : ''}`, { cls: 'toast' }),
  cover: c => card(`${head(c)}<div class="fill"></div><div class="big">${esc(c.title)}</div>${c.p ? `<p class="p" style="margin-top:10px">${esc(c.p)}</p>` : ''}${acts(c, 'stack')}`, { cls: 'tall' }),
};
const deletes = PLACES.flatMap(g => g.cards).filter(c => c.kind === 'dialog');
const TABS = [['Clear the inbox?', 'Clear inbox'], ['Delete this split?', 'Delete split'], ['Sign out?', 'Sign out'], ['Delete your account?', 'Delete account']].map(([t, tab]) => ({ ...deletes.find(c => c.title === t), tab }));
function phone(come) {
  const bars = [30, 44, 22, 60, 100, 48, 26, 34, 70, 40, 30, 52, 24, 38, 82, 58, 28, 36, 62, 46, 54, 30, 24, 40];
  const home = `<div style="font-weight:600;font-size:15px">12:59</div><div style="font-size:26px;font-weight:300;letter-spacing:-.04em;margin-top:26px">Spent</div><div style="font-size:60px;font-weight:300;letter-spacing:-.05em;line-height:1.1">₹45,539</div><div class="wave">${bars.map(h => `<i style="height:${h}%"></i>`).join('')}${'<i class="off"></i>'.repeat(7)}</div><div class="nav"></div>`;
  $('phone').innerHTML = home + (st.view === 'home' ? `<div class="home">${KIND.ask(PAYS[st.pay])}</div>` : `<div class="scrim"></div><div class="foot">${KIND.dialog(TABS[st.what])}</div>`);
  if (come) $('phone').querySelector('.home .card')?.classList.add('come');
}
function draw() {
  document.documentElement.dataset.theme = st.theme; const m = METALS[st.metal][st.theme];
  Object.assign(flow, { look: st.flow, speed: st.speed, power: st.power, ground: m.ground, deep: m.deep, warm: m.warm, lift: m.lift }); for (const [k, v] of Object.entries(m.css)) document.documentElement.style.setProperty('--' + k, v); seed = 0;
  const set = (id, all) => { const e = $(id), h = e.querySelector('span'); e.innerHTML = (h ? h.outerHTML : '') + all.map(([v, l]) => `<button data-k="${id}" data-v="${v}" aria-pressed="${st[id] == v}">${l}</button>`).join(''); };
  set('theme', [['ink', 'Black'], ['paper', 'Paper']]); set('speed', [[.5, 'Slow'], [1, 'Flowing'], [1.8, 'Lively']]); set('power', [[.38, 'Faint'], [.55, 'Soft'], [.7, 'Clear']]); set('view', [['home', 'Home card'], ['confirm', 'Confirmation']]); set('pay', PAYS.map((c, i) => [i, c.tab])); set('what', TABS.map((c, i) => [i, c.tab]));
  const fig = (k, i, name, note, html) => `<figure style="margin:0">${html}<figcaption class="cap"><div><b>${name}</b><p>${note}</p></div><button class="pick" data-k="${k}" data-v="${i}" aria-pressed="${st[k] === i}" aria-label="Use ${name}">${st[k] === i ? 'Picked' : 'Use'}</button></figcaption></figure>`;
  const words = ASKS[st.ask][2](PAYS[st.pay]);
  $('flow').innerHTML = FLOWS.map((o, i) => fig('flow', i, o[0], o[1], card(words, { flow: i }))).join('');
  $('metal').innerHTML = METALS.map((o, i) => fig('metal', i, o.name, o.note, card(words, { metal: i }))).join('');
  $('ask').innerHTML = ASKS.map((o, i) => fig('ask', i, o[0], o[1], card(o[2](PAYS[st.pay])))).join('');
  $('dialog').innerHTML = DIALOGS.map((o, i) => fig('dialog', i, o[0], o[1], card(o[2](TABS[st.what])))).join('');
  $('count').textContent = `${PLACES.reduce((n, g) => n + g.cards.length, 0)} cards, dialogs, banners and messages, with the app’s real words. They all wear your pick.`;
  $('places').innerHTML = PLACES.map(g => `<h3>${g.name}</h3><div class="grid" style="margin-top:0">${g.cards.map(c => `<div>${KIND[c.kind](c)}<p class="where">${esc(c.where)}</p></div>`).join('')}</div>`).join('');
  phone(); flow.paint(true);
}
document.addEventListener('click', e => {
  const act = e.target.closest('#phone [data-do]');
  if (act) { flow.rush(); if (st.view === 'home') { act.closest('.card').classList.add('gone'); setTimeout(() => { st.pay = (st.pay + 1) % PAYS.length; phone(true); flow.paint(true); }, flow.still ? 0 : 420); } else { st.view = 'home'; draw(); } return; }
  const b = e.target.closest('[data-k]'); if (!b) return; const { k, v } = b.dataset; st[k] = isNaN(v) ? v : +v; if (k === 'ask' || k === 'pay') st.view = 'home'; if (k === 'dialog' || k === 'what') st.view = 'confirm'; draw(); document.querySelector(`[data-k="${k}"][data-v="${v}"]`).focus({ preventScroll: true });
});
$('copy').onclick = async e => { const b = e.currentTarget, x = `Flowing brass: flow ${st.flow} (${FLOWS[st.flow][0]}), brass ${st.metal} (${METALS[st.metal].name}), speed ${{ .5: 'Slow', 1: 'Flowing', 1.8: 'Lively' }[st.speed]}, strength ${{ .38: 'Faint', .55: 'Soft', .7: 'Clear' }[st.power]}, payment words ${st.ask} (${ASKS[st.ask][0]}), confirmation words ${st.dialog} (${DIALOGS[st.dialog][0]})`; try { await navigator.clipboard.writeText(x); b.textContent = 'Copied. Paste it in the chat'; } catch { b.textContent = x; } setTimeout(() => { b.textContent = 'Copy my pick'; }, 4000); };
draw();
