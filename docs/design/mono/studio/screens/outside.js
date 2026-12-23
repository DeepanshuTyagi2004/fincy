// Outside the app: notifications, popups over other apps and the icon menu.
// Columns: 1 the standard lock-screen notice, 2 colour leads, 3 the pulled-down shade / a ledger, 4 one thing at a time.

/* ---------- shared phone furniture ---------- */
const osGroup = 'Outside the app';
const osMark = (big = '') => `<span class="osMark ${big}" aria-hidden="true">f</span>`;
/** Scoped CSS every backdrop needs. */
const osBase = `
  .os { min-height: 100%; display: flex; flex-direction: column; padding-top: 54px; }
  .osMark { flex: none; width: 20px; height: 20px; border-radius: 6px; background: var(--ink); color: var(--page); display: grid; place-items: center; font-size: 13px; font-weight: 600; letter-spacing: -.04em; line-height: 1; }
  .osMark.lg { width: 56px; height: 56px; border-radius: 16px; font-size: 34px; }
  .osHead { display: flex; align-items: center; gap: 8px; font-size: 13px; color: var(--soft); white-space: nowrap; }
  .osHead b { font-weight: 500; color: var(--ink); }
  .silkbox { position: relative; isolation: isolate; overflow: hidden; background: var(--dye2); color: #140a04; --ink: #140a04; --soft: #140a04; --line: color-mix(in srgb, #140a04 26%, transparent); --faint: color-mix(in srgb, #140a04 42%, transparent); --press: color-mix(in srgb, #140a04 9%, transparent); }
  .silkbox > canvas.silk { position: absolute; inset: 0; z-index: -1; }
  .silkbox .btn.full { color: var(--dye2); }
  .silkbox .p, .silkbox .s { color: #140a04; }
  .silkbox .mt { --c: #140a04; }
  .silkbox .osMark { color: var(--dye2); }
  .silkbox .faces .tile { background: #140a04; color: var(--dye2); box-shadow: 0 0 0 2px var(--dye2) !important; }
`;
const osClock = () => `<div class="osClock"><p class="s">Wednesday, 23 December</p><p class="num">9:41</p></div>`;
const osLockFoot = () => `<div class="osFoot">${ui.ib('flash', 'Torch', { say: 'Torch on', cls: 'osRound' })}<span class="s">Swipe up to open</span>${ui.ib('camera', 'Phone camera', { say: 'Opens the phone camera', cls: 'osRound' })}</div>`;
const osLockCss = `
  .osClock { text-align: center; padding: 12px 0 0; } .osClock .num { font-size: 96px; margin-top: 4px; font-weight: 200; }
  .osFoot { margin-top: auto; display: flex; align-items: center; justify-content: space-between; padding: 16px 32px 28px; } .osFoot .osRound { background: var(--press); border-radius: 50%; width: 48px; height: 48px; }
`;
const osSilk = cat => ui.silk(cat);
const osBtn = (a, i, o = {}) => ui.btn(a[0], { ...a[1], ...o, kind: i ? (o.rest || 'line') : (o.first || 'full') });

/* ---------- the four notification designs ---------- */
const osNoticeAlts = s => [
  { name: s.names?.[0] || 'Lock notice', note: s.notes?.[0] || 'A plain notification on the lock screen, buttons right under it.', cls: 'full',
    css: osBase + osLockCss + `
      .os { background: var(--page); }
      .stack { margin: 32px 12px 0; display: grid; gap: 8px; }
      .n { background: var(--raised); border-radius: 24px; overflow: hidden; }
      .tap { display: block; width: 100%; padding: 16px 16px 14px; min-height: 76px; text-align: left; }
      .ttl { display: block; font-size: 17px; font-weight: 500; letter-spacing: -.015em; line-height: 1.3; margin-top: 10px; text-wrap: balance; }
      .bd { display: block; font-size: 15px; color: var(--soft); margin-top: 2px; }
      .ex { display: block; margin-top: 12px; }
      .acts { display: flex; border-top: 1px solid var(--line); padding: 2px 6px; justify-content: space-between; } .acts .btn { font-size: 15px; padding-inline: 10px; }
      .other { padding: 14px 16px; display: grid; gap: 4px; font-size: 15px; } .other span:last-child { color: var(--soft); }`,
    html: () => `<div class="os" style="${ui.dye(s.cat)}">${osClock()}<div class="stack">
      <div class="n"><button class="tap" data-go="${s.tap}"><span class="osHead">${osMark()}<b>Fincy</b><span class="f1">${s.when}</span>${ui.icon('down', 1)}</span><span class="ttl">${s.head()}</span><span class="bd">${s.body()}</span>${s.extra ? `<span class="ex">${s.extra()}</span>` : ''}</button>
        ${s.actions.length ? `<div class="acts">${s.actions.map(a => ui.btn(a[0], { ...a[1], kind: 'text' })).join('')}</div>` : ''}</div>
      <div class="n other"><span class="osHead">${ui.icon('message', 1)}<b>Messages</b><span>8:55 am</span></span><span>Mum: Call me when you are free</span></div>
    </div>${osLockFoot()}</div>` },
  { name: s.names?.[1] || 'Colour card', note: s.notes?.[1] || 'A tall lock-screen card in the category colour, one big figure.', cls: 'full',
    css: osBase + osLockCss + `
      .top2 { display: flex; justify-content: space-between; align-items: end; padding: 8px 28px 0; } .top2 .num { font-size: 56px; font-weight: 200; }
      .card2 { margin: 20px 12px 0; border-radius: var(--r-card); flex: 1; display: flex; flex-direction: column; min-height: 440px; }
      .tap { display: flex; flex-direction: column; width: 100%; flex: 1; padding: 20px 20px 12px; text-align: left; }
      .tap .osHead, .tap .osHead b { color: #140a04; }
      .big { display: block; margin-top: auto; padding-top: 24px; } .say { display: block; margin-top: 12px; } .sb { display: block; font-size: 15px; margin-top: 8px; }
      .art { display: block; margin-top: 20px; } .big .faces .tile { width: 72px; height: 72px; font-size: 26px; margin-left: -14px; } .big .faces .tile:first-child { margin: 0; }
      .acts { display: flex; flex-wrap: wrap; gap: 8px; padding: 8px 20px 20px; } .acts .btn { flex: 1 1 auto; } .acts .btn:first-child { flex-basis: 100%; }
      .osFoot { margin-top: 0; }`,
    html: () => `<div class="os" style="${ui.dye(s.cat)}"><div class="top2"><p class="num">9:41</p><p class="s">Wed, 23 Dec</p></div>
      <div class="card2 silkbox">${osSilk(s.cat)}<button class="tap" data-go="${s.tap}"><span class="osHead">${osMark()}<b>Fincy</b><span>${s.when}</span></span>
        <span class="big">${s.big()}</span><span class="say m">${s.ask()}</span><span class="sb">${s.sub()}</span>${s.art ? `<span class="art">${s.art()}</span>` : ''}</button>
        ${s.actions.length ? `<div class="acts">${s.actions.map((a, i) => osBtn(a, i)).join('')}</div>` : ''}</div>${osLockFoot()}</div>` },
  { name: s.names?.[2] || 'Shade ledger', note: s.notes?.[2] || 'In the pulled-down shade, with the figures you need to answer.', cls: 'full',
    css: osBase + `
      .os { padding-inline: 12px; background: var(--raised); }
      .date { display: flex; align-items: end; justify-content: space-between; padding: 4px 8px 0; } .date .num { font-size: 44px; font-weight: 200; }
      .qs { display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; margin-top: 16px; } .qs span { height: 48px; border-radius: 24px; background: var(--press); display: grid; place-items: center; } .qs span.on { background: var(--ink); color: var(--page); }
      .n { margin-top: 16px; background: var(--page); border-radius: 20px; overflow: hidden; }
      .tap { display: block; width: 100%; padding: 16px 16px 4px; text-align: left; }
      .ttl { display: block; font-size: 17px; font-weight: 500; letter-spacing: -.015em; margin-top: 10px; line-height: 1.3; } .bd { display: block; font-size: 13px; color: var(--soft); margin-top: 2px; }
      .tb { display: block; margin-top: 12px; }
      .tr { display: grid; grid-template-columns: 1fr auto 64px; gap: 12px; align-items: center; min-height: 36px; border-top: 1px solid var(--line); font-size: 15px; font-feature-settings: 'tnum'; }
      .tr > span:first-child { overflow: hidden; white-space: nowrap; text-overflow: ellipsis; } .tr > span:nth-child(2) { text-align: right; } .tr > span:last-child { text-align: right; font-size: 13px; color: var(--soft); }
      .tr.hd { font-size: 13px; color: var(--soft); min-height: 30px; }
      .br { display: block; height: 6px; background: var(--line); } .br i { display: block; height: 100%; width: calc(var(--v) * 100%); background: var(--dye, var(--ink)); }
      .acts { display: flex; border-top: 1px solid var(--ink); } .acts .btn { flex: 1; border: 0; border-radius: 0; background: none; color: var(--ink); box-shadow: none; margin: 0; padding-inline: 6px; white-space: normal; line-height: 1.2; } .acts .btn + .btn { border-left: 1px solid var(--line); } .acts .btn::after { content: none; }
      .rest { margin-top: 8px; background: var(--page); border-radius: 20px; padding: 14px 16px; font-size: 15px; display: flex; gap: 8px; align-items: center; color: var(--soft); }
      .handle { margin: auto auto 12px; width: 96px; height: 4px; border-radius: 2px; background: var(--faint); flex: none; }`,
    html: () => `<div class="os" style="${ui.dye(s.cat)}"><div class="date"><p class="num">9:41</p><p class="s">Wed, 23 December</p></div>
      <div class="qs" aria-hidden="true"><span class="on">${ui.icon('globe')}</span><span class="on">${ui.icon('phone')}</span><span>${ui.icon('flash')}</span><span>${ui.icon('moon')}</span></div>
      <div class="n"><button class="tap" data-go="${s.tap}"><span class="osHead">${osMark()}<b>Fincy</b><span class="f1">${s.when}</span>${ui.icon('up', 1)}</span><span class="ttl">${s.head()}</span><span class="bd">${s.sub()}</span>
        <span class="tb">${s.table().map((r, i) => `<span class="tr ${i ? '' : 'hd'}"><span>${r[0]}</span><span>${r[1]}</span><span>${typeof r[2] === 'number' ? `<span class="br" style="--v:${Math.min(1, r[2])}"><i></i></span>` : r[2] ?? ''}</span></span>`).join('')}</span></button>
        ${s.actions.length ? `<div class="acts">${s.actions.map(a => ui.btn(a[0], { ...a[1], kind: 'line' })).join('')}</div>` : ''}</div>
      <div class="rest">${ui.icon('message', 1)}<span>Mum: Call me when you are free</span></div><div class="handle"></div></div>` },
  { name: s.names?.[3] || 'Whole screen', note: s.notes?.[3] || 'Takes over the lock screen: one question, thumb-sized answers.', cls: 'full',
    css: osBase + `
      .os { padding-inline: 20px; }
      .osHead { min-height: 44px; }
      .tap { display: flex; flex-direction: column; justify-content: center; align-items: center; text-align: center; flex: 1; width: 100%; padding: 16px 0; }
      .big { display: block; max-width: 100%; } .say { display: block; margin-top: 16px; } .sb { display: block; font-size: 15px; color: var(--soft); margin-top: 10px; }
      .art { display: block; margin-top: 28px; align-self: stretch; } .art .faces { justify-content: center !important; } .art .faces .tile { width: 56px; height: 56px; font-size: 20px; margin-left: -10px; } .art .faces .tile:first-child { margin: 0; } .big .faces .tile { width: 104px; height: 104px; font-size: 36px; margin-left: -18px; } .big .faces .tile:first-child { margin: 0; }
      .acts { display: grid; gap: 8px; } .acts .btn { width: 100%; min-height: 56px; }
      .cats { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; } .cats button { min-height: 92px; border-radius: var(--r-card); background: color-mix(in srgb, var(--dye) 18%, var(--page)); padding: 14px 16px; display: flex; flex-direction: column; justify-content: space-between; gap: 10px; font-weight: 500; font-size: 17px; } .cats svg { color: var(--dye); }
      .later { display: flex; justify-content: center; padding: 8px 0 20px; }`,
    html: () => `<div class="os" style="${ui.dye(s.cat)}"><div class="osHead">${osMark()}<b>Fincy</b><span class="f1">${s.when}</span><span>Wed 23, 9:41</span></div>
      <button class="tap" data-go="${s.tap}"><span class="big">${s.big(1)}</span><span class="say">${s.ask()}</span><span class="sb">${s.sub()}</span>${s.art ? `<span class="art">${s.art()}</span>` : ''}</button>
      ${s.stage ? s.stage() : `<div class="acts">${s.actions.slice(0, 2).map((a, i) => osBtn(a, i)).join('')}</div>`}
      <div class="later">${!s.stage && ['Not now', 'Later'].includes(s.actions[1]?.[0]) ? '' : ui.btn('Not now', { kind: 'text', say: 'Left in your notifications' })}</div></div>` },
];
const osNotice = (id, title, s) => define({ id, kind: 'os', group: osGroup, title, alts: osNoticeAlts(s) });

/* ---------- what each notification says ---------- */
const osNum = (paise, big) => `<span class="num ${big ? '' : 'n74'}" ${big ? 'style="font-size:96px"' : ''}>${money(paise)}</span>`;
const osWord = (text, big) => `<span class="num" style="font-size:${big ? 80 : 60}px">${text}</span>`;
const osSaved = 'popup-saved';
const osFaces = ids => `<span class="faces" style="justify-content:inherit">${ids.map(id => ui.face(id)).join('')}</span>`;
const osMeter = (v, left, right) => `<span style="display:block">${ui.meter(v)}<span class="fx bt s" style="margin-top:6px"><span>${left}</span><span>${right}</span></span></span>`;
const osList = rows => `<span style="display:block">${rows.map(([a, b]) => `<span class="fx bt g12" style="min-height:34px;border-top:1px solid var(--line);font-size:15px"><span style="overflow:hidden;white-space:nowrap;text-overflow:ellipsis;min-width:0">${a}</span><span class="b tn">${b}</span></span>`).join('')}</span>`;
const osToday = spentRows.filter(p => p.day === TODAY);
const osPct = (a, b) => `${Math.round(a / b * 100)}%`;

osNotice('os-pay-unsorted', 'A payment to sort', {
  cat: 'Groceries', tap: 'txn-unsorted', when: 'now',
  head: () => `${money(64000)} to Ramesh Kumar`, body: () => 'Not sorted yet',
  big: b => osNum(64000, b), ask: () => 'What was it for?', sub: () => 'Ramesh Kumar, yesterday at 9:42 pm',
  actions: [['Sort it', { go: 'popup-category' }], ['Split', { go: 'popup-split' }]],
  table: () => [['Before, to Ramesh', 'Amount', 'Sorted'], ['14 Dec, evening', money(52000), 'Groceries'], ['6 Dec, evening', money(61000), 'Groceries'], ['28 Nov, evening', money(48000), 'Groceries']],
  stage: () => `<div class="cats">${['Groceries', 'Food', 'Transport', 'Personal'].map(c => `<button style="${ui.dye(c)}" data-go="${osSaved}">${ui.icon(CATEGORY_ICONS[c])}${c}</button>`).join('')}</div><div class="fx g8 mt8">${ui.btn('More categories', { go: 'popup-category', flex: 1 })}${ui.btn('Split', { go: 'popup-split' })}</div>`,
});
osNotice('os-pay-guess', 'A guess to confirm', {
  cat: 'Groceries', tap: 'txn-unsorted', when: 'now',
  head: () => `${money(64000)} to Ramesh Kumar`, body: () => 'Looks like groceries',
  big: b => osNum(64000, b), ask: () => 'For groceries?', sub: () => 'You sorted your last 4 payments to Ramesh this way.',
  actions: [['Yes, groceries', { go: osSaved }], ['Change', { go: 'popup-category' }], ['Split', { go: 'popup-split' }]],
  table: () => [['Groceries this month', 'Amount', ''], ['Limit', money(800000), 800000 / (spentOn('Groceries') + 64000)], ['Spent so far', money(spentOn('Groceries')), spentOn('Groceries') / (spentOn('Groceries') + 64000)], ['With this payment', money(spentOn('Groceries') + 64000), 1]],
  stage: () => `<div class="acts">${ui.btn('Yes, groceries', { kind: 'full', go: osSaved })}</div><div class="fx g8 mt8">${ui.btn('Change', { go: 'popup-category', flex: 1 })}${ui.btn('Split', { go: 'popup-split', flex: 1 })}</div>`,
});
/* Round two: as in the app on Android 14 and later, swiping the notification away accepts the guess. No Yes button. */
BY_ID['os-pay-guess'].alts.push({ name: 'Swipe to accept', note: 'Swipe it away either side and the guess is saved, with Undo; only Split and Change are buttons.', cls: 'full',
  css: BY_ID['os-pay-guess'].alts[0].css + `
    .os { overflow: hidden; }
    .slot { min-height: 186px; }
    .sw { cursor: grab; user-select: none; -webkit-user-select: none; }
    .sw .tap { cursor: pointer; padding-bottom: 12px; }
    .rail { display: flex; align-items: center; justify-content: space-between; margin: 0 12px 12px; min-height: 36px; padding: 0 10px; border-radius: 18px; background: color-mix(in srgb, var(--dye) 16%, var(--raised)); color: var(--dye); font-size: 13px; font-weight: 500; }
    .rail span:first-child, .rail span:last-child { display: flex; } .rail svg + svg { margin-left: -9px; }
    .rail span:first-child { animation: nudgeL 1.8s ease-in-out infinite; } .rail span:last-child { animation: nudgeR 1.8s ease-in-out infinite; }
    @keyframes nudgeL { 50% { translate: -4px 0; } } @keyframes nudgeR { 50% { translate: 4px 0; } }
    @media (prefers-reduced-motion: reduce) { .rail span { animation: none !important; } }
    .done { display: flex; align-items: center; gap: 12px; min-height: 72px; padding: 10px 8px 10px 16px; border-radius: 24px; background: var(--ink); color: var(--page); }
    .done[hidden], .sw[hidden] { display: none; } .done b { display: block; font-weight: 500; font-size: 15px; } .done small { display: block; font-size: 13px; opacity: .75; } .done .btn { color: var(--page); }`,
  html: () => { const two = way => `<span>${ui.icon(way, 1)}${ui.icon(way, 1)}</span>`; return `<div class="os" style="${ui.dye('Groceries')}">${osClock()}<div class="stack">
    <div class="slot"><div class="n sw" tabindex="0" role="group" aria-label="Fincy notification. Swipe to accept groceries, or press the left or right arrow key."><div class="tap"><span class="osHead">${osMark()}<b>Fincy</b><span class="f1">now</span>${ui.icon('down', 1)}</span><span class="ttl">${money(64000)} to Ramesh Kumar</span><span class="bd">Looks like groceries</span></div>
      <p class="rail">${two('back')}Swipe to accept${two('next')}</p>
      <div class="acts">${ui.btn('Split', { kind: 'text', go: 'popup-split' })}${ui.btn('Change', { kind: 'text', go: 'popup-category' })}</div></div>
      <div class="done" role="status" hidden><span class="f1"><b>Sorted as groceries</b><small>${money(64000)} to Ramesh Kumar</small></span>${ui.btn('Undo', { kind: 'text' })}</div></div>
    <div class="n other"><span class="osHead">${ui.icon('message', 1)}<b>Messages</b><span>8:55 am</span></span><span>Mum: Call me when you are free</span></div>
  </div>${osLockFoot()}</div>`; },
  mount(el, { go }) {
    const card = el.querySelector('.sw'), done = el.querySelector('.done'), accept = () => { card.hidden = true; done.hidden = false; };
    const swipe = swipeAnswer(card, { yes: accept, no: accept });
    // swipeAnswer holds the pointer, so a tap on the words is told apart from a swipe here.
    let x = null;
    card.addEventListener('pointerdown', e => { x = e.target.closest('.tap') ? e.clientX : null; });
    card.addEventListener('pointerup', e => { if (x !== null && Math.abs(e.clientX - x) < 6) go('txn-unsorted'); x = null; });
    card.addEventListener('keydown', e => { if (e.target !== card) return; if (e.key === 'ArrowRight') swipe.yes(); else if (e.key === 'ArrowLeft') swipe.no(); else if (e.key === 'Enter') go('txn-unsorted'); });
    done.querySelector('button').addEventListener('click', () => { done.hidden = true; card.style.transition = 'none'; card.style.transform = ''; card.dataset.lean = ''; card.hidden = false; });
  } });

osNotice('os-pay-group', 'Several payments', {
  cat: 'Food', tap: 'just-paid', when: 'now',
  names: ['Grouped lines', 'Day so far', 'Day ledger', 'Total first'],
  notes: ['One notification that lists every payment of today.', 'The day’s total in big, the payments as a short list.', 'Every payment with time and sort state, in the shade.', 'Only the total and the count, then one button to go through them.'],
  head: () => `${osToday.length} payments today · ${money(add(osToday))}`, body: () => 'All sorted by Fincy',
  extra: () => osList(osToday.map(p => [p.name, money(p.amount)]).reverse()),
  big: b => osNum(add(osToday), b), ask: () => `${osToday.length} payments today`, sub: () => 'Fincy sorted them. Check if they look right.',
  art: () => osList(osToday.map(p => [`${p.name}, ${p.category.toLowerCase()}`, money(p.amount)]).reverse()),
  actions: [['Check them', { go: 'just-paid' }], ['All fine', { say: 'Kept as sorted' }]],
  table: () => [['Payee', 'Amount', 'Time'], ...osToday.map(p => [p.name, money(p.amount), p.time]).reverse()],
});

const osHidden = '₹••••';
osNotice('os-pay-hidden', 'Amounts hidden', {
  cat: 'Personal', tap: 'lock', when: 'now',
  names: ['Just a ping', 'Sealed card', 'Masked ledger', 'Locked face'],
  notes: ['Says a payment happened and nothing else.', 'A colour card that keeps the figure covered until you unlock.', 'The same layout as ever with every amount masked.', 'A large lock: unlock first, then answer.'],
  head: () => 'New payment', body: () => 'Unlock to see it',
  big: b => `<span class="num" style="font-size:${b ? 80 : 64}px">${osHidden}</span>`, ask: () => 'A new payment', sub: () => 'Amounts and names stay hidden on the lock screen.',
  art: null,
  actions: [['Unlock to see', { go: 'lock' }], ['Later', { say: 'Left in your notifications' }]],
  table: () => [['Today', 'Amount', 'Time'], ...[0, 1, 2].map(i => ['Payment', osHidden, ['5:30 pm', '1:12 pm', '11:04 am'][i]])],
  stage: () => `<div class="acts">${ui.btn('Unlock to see', { kind: 'full', go: 'lock', icon: 'lock' })}</div>`,
});
osNotice('os-balance', 'Money without a message', {
  cat: 'Balance', tap: 'balance-checks', when: '8:00 am',
  head: () => `Fincy noticed ${money(48000)} more in slice ••0937`, body: () => 'Tap to check',
  big: b => `<span class="num ${b ? '' : 'n74'}" ${b ? 'style="font-size:88px"' : ''}>+${money(48000)}</span>`, ask: () => 'It came in without a message', sub: () => 'slice ••0937, between 20 and 21 December',
  art: () => osList([['Balance on 20 Dec', money(764000)], ['Balance on 21 Dec', money(812000)]]),
  actions: [['Add as received', { go: 'balance-checks', say: 'Added as received' }], ['Check', { go: 'balance-checks' }]],
  table: () => [['slice ••0937', 'Balance', 'Source'], ['20 Dec', money(764000), 'SMS'], ['Not seen', '+' + money(48000), ''], ['21 Dec', money(812000), 'SMS']],
});

osNotice('os-split-invite', 'Invite to split', {
  cat: 'Food', tap: 'invites', when: '9:30 am',
  names: ['Invite notice', 'Welcome card', 'Who is in', 'Faces first'],
  head: () => 'Sana Ali added you to Office lunch', body: () => 'Join to split bills with them',
  big: () => osFaces(['sana', 'dev']), ask: () => 'Sana added you to Office lunch', sub: () => 'Join to see what is shared and split new bills together.',
  actions: [['Join', { go: 'group', say: 'Joined Office lunch' }], ['Not now', { say: 'You can join later from Splits' }]],
  table: () => [['In the group', 'Balance', ''], ['Sana Ali', money(0), 'Admin'], ['Dev Patel', money(0), ''], ['You', money(0), 'Invited']],
});
const osCab = SPLITS.find(s => s.id === 'cab');
osNotice('os-split-new', 'A new split', {
  cat: 'Transport', tap: 'split-detail', when: '9:12 am',
  names: ['Split notice', 'Your share', 'Share ledger', 'One figure'],
  head: () => `Dev Patel added ${money(osCab.total)} in Goa trip`, body: () => `Your share is ${money(osCab.share)}`,
  big: b => osNum(osCab.share, b), ask: () => 'is your share of the airport cab', sub: () => `Dev paid ${money(osCab.total)} for 4 people, Goa trip`,
  art: () => osFaces(['dev', 'riya', 'meera']),
  actions: [['See the split', { go: 'split-detail' }], ['Settle up', { go: 'settle' }]],
  table: () => [['Airport cab', 'Share', ''], ['Dev Patel', money(osCab.share), 'Paid'], ['Riya Shah', money(osCab.share), 'Owes'], ['Meera Nair', money(osCab.share), 'Owes'], ['You', money(osCab.share), 'Owe']],
});
osNotice('os-settled', 'Settled up', {
  cat: 'Health', tap: 'settlement', when: 'now',
  names: ['Settle notice', 'Paid back', 'Before and after', 'Even again'],
  head: () => `Riya Shah recorded a ${money(110000)} settle-up with you`, body: () => 'You and Riya are even',
  big: b => osNum(110000, b), ask: () => 'from Riya. You are even.', sub: () => 'For the beach shack dinner, Goa trip',
  art: () => osFaces(['riya']),
  actions: [['See it', { go: 'settlement' }], ['Say thanks', { say: 'Thanks sent to Riya' }]],
  table: () => [['With Riya', 'Amount', ''], ['Owed to you before', money(110000), ''], ['Settled today', '−' + money(110000), ''], ['Owed now', money(0), 'Even']],
});
const osShop = spentOn('Shopping'), osOver = osShop - 500000;
osNotice('os-budget', 'Budget crossed', {
  cat: 'Shopping', tap: 'budget-detail', when: 'now',
  names: ['Budget notice', 'Over the line', 'Where it went', 'By how much'],
  head: () => `Shopping is over budget by ${money(osOver)}`, body: () => `${money(osShop)} of ${money(500000)}, 8 days left`,
  extra: () => ui.meter(1, 'Shopping'),
  big: b => osNum(osOver, b), ask: () => 'over your shopping budget', sub: () => 'December has 8 days left.',
  art: () => osMeter(1, `${money(osShop)} spent`, `${money(500000)} limit`),
  actions: [['See budget', { go: 'budget-detail' }], ['Raise limit', { go: 'budget-edit' }]],
  table: () => [['Shopping', 'Amount', 'Of limit'], ...spentRows.filter(p => p.category === 'Shopping').sort((a, b) => b.amount - a.amount).map(p => [`${p.name}, ${p.day} Dec`, money(p.amount), p.amount / 500000]), ['Total', money(osShop), osPct(osShop, 500000)]],
});
const osZomato = spentRows.filter(p => p.name === 'Zomato'), osOdd = osZomato.reduce((a, b) => (b.amount > a.amount ? b : a)),
  osUsual = Math.round(add(osZomato.filter(p => p !== osOdd)) / (osZomato.length - 1) / 100) * 100;
const osCompare = () => `<span style="display:block">${[['This time', osOdd.amount, 'var(--dye, var(--ink))'], ['Usually', osUsual, 'var(--faint)']].map(([l, v, c]) => `<span style="display:grid;grid-template-columns:72px 1fr auto;gap:10px;align-items:center;min-height:30px;font-size:13px;text-align:left"><span>${l}</span><span style="height:10px"><span style="display:block;height:100%;width:${v / osOdd.amount * 100}%;background:${c === 'var(--faint)' ? c : 'var(--ink)'}"></span></span><span class="b tn">${money(v)}</span></span>`).join('')}</span>`;
osNotice('os-unusual', 'Bigger than usual', {
  cat: 'Food', tap: 'txn', when: 'now',
  names: ['Heads-up', 'Twice as much', 'Past orders', 'Side by side'],
  head: () => `${money(osOdd.amount)} at Zomato is more than usual`, body: () => `You usually pay about ${money(osUsual)} there`,
  extra: osCompare,
  big: b => osNum(osOdd.amount, b), ask: () => 'at Zomato, over twice your usual', sub: () => `12 Dec at ${osOdd.time}`,
  art: osCompare,
  actions: [['It was me', { say: 'Good to know' }], ['Look at it', { go: 'txn' }]],
  table: () => [['Zomato', 'Amount', ''], ...[...osZomato].reverse().map(p => [`${p.day} Dec, ${p.time}`, money(p.amount), p.amount / osOdd.amount])],
});

/* ---------- popups over another app ---------- */
/** A chat app underneath, dimmed. A tap above the popup closes it. */
const osUnder = () => `<div class="under" aria-hidden="true"><div class="fx g12"><span class="tile face">M</span><span class="b">Mum</span></div>
  <p class="bub">Did you reach home?</p><p class="bub me">Yes, a while ago</p><p class="bub">Good. Eat something proper today</p><p class="bub me">I will. Ordering now</p><p class="bub">Not only fried things</p></div>`;
const osPopCss = osBase + `
  .os { height: 100%; position: relative; padding-top: 0; }
  .under { position: absolute; inset: 0; padding: 62px 16px 0; display: flex; flex-direction: column; gap: 10px; }
  .bub { align-self: flex-start; max-width: 76%; background: var(--raised); border-radius: 18px; padding: 10px 14px; font-size: 15px; } .bub.me { align-self: flex-end; background: var(--press); }
  .dim { position: relative; flex: 1; min-height: 54px; width: 100%; background: color-mix(in srgb, var(--page) 62%, transparent); }
  [data-theme=paper] & .dim { background: color-mix(in srgb, var(--ink) 44%, transparent); }
  .sh { position: relative; margin-top: calc(-1 * var(--r-card)); background: var(--raised); border-radius: var(--r-card) var(--r-card) 0 0; padding: 0 20px 28px; }
  .grip { display: block; width: 36px; height: 4px; border-radius: 2px; background: var(--faint); margin: 9px auto 0; }
  .sh .osHead { min-height: 52px; }
`;
const osPop = inner => `<div class="os">${osUnder()}<button class="dim" aria-label="Close" data-back></button>${inner}</div>`;
const osSheet = (inner, cls = '') => osPop(`<div class="sh ${cls}"><i class="grip"></i>${inner}</div>`);
const osPopHead = () => `<div class="osHead">${osMark()}<b>Fincy</b><span class="f1"></span>${ui.ib('close', 'Close', { back: true })}</div>`;
const osPopup = (id, title, alts) => define({ id, kind: 'os', group: osGroup, title, alts: alts.map(a => ({ cls: 'full', ...a, css: osPopCss + (a.css || '') })) });
const osCats = ['Groceries', 'Food', 'Transport', 'Personal', 'Shopping', 'Bills', 'Health', 'Entertainment'];

osPopup('popup-category', 'Quick category', [
  { name: 'Short sheet', note: 'Chips, one switch for next time, Save.',
    html: () => osSheet(`${osPopHead()}<p class="num n44">${money(64000)}</p><p class="p mt8">Ramesh Kumar, yesterday at 9:42 pm</p>
      <div class="chips mt16">${osCats.map((c, i) => ui.chip(c, { on: !i, one: 'cat', dye: c })).join('')}</div>
      <div class="fx bt g12 mt16" style="min-height:56px;border-block:1px solid var(--line)"><span style="font-size:15px">Always for Ramesh Kumar</span>${ui.toggle(true, 'Always sort Ramesh Kumar this way')}</div>
      <div class="mt16">${ui.btn('Save', { kind: 'full', wide: 1, go: osSaved })}</div>`) },
  { name: 'Colour tiles', note: 'Your payment in colour, eight large tiles, one tap saves.',
    css: `.sh { padding: 0; overflow: hidden; } .hd { padding: 0 20px 20px; } .hd .osHead, .hd .osHead b { color: #140a04; } .grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 4px; padding: 12px 12px 4px; } .grid button { display: grid; justify-items: center; gap: 6px; padding: 8px 0; min-height: 80px; font-size: 12px; text-align: center; min-width: 0; } .grid button > span:last-child { max-width: 100%; overflow: hidden; text-overflow: ellipsis; } .end2 { padding: 0 20px 24px; display: flex; justify-content: space-between; }`,
    html: () => osPop(`<div class="sh"><div class="hd silkbox" style="${ui.dye('Groceries')}">${osSilk('Groceries')}<i class="grip"></i>${osPopHead()}<p class="num n60 mt8">${money(64000)}</p><p class="say m mt8">What was it for?</p><p class="s mt4">Ramesh Kumar, yesterday at 9:42 pm</p></div>
      <div class="grid">${osCats.map(c => `<button data-go="${osSaved}">${ui.cat(c)}<span>${c}</span></button>`).join('')}</div>
      <div class="end2">${ui.btn('New category', { kind: 'text', go: 'category-new' })}${ui.btn('Split instead', { kind: 'text', go: 'popup-split' })}</div></div>`) },
  { name: 'Ledger picker', note: 'Each category shows its month so far. Tap a line to save.',
    css: `.ln { display: grid; grid-template-columns: 10px 1fr 64px auto; gap: 12px; align-items: center; width: 100%; min-height: 46px; border-top: 1px solid var(--line); font-size: 15px; font-feature-settings: 'tnum'; } .ln i { width: 10px; height: 10px; background: var(--dye); } .br { height: 6px; background: var(--line); display: block; } .br em { display: block; height: 100%; background: var(--dye); } .ln > span:last-child { min-width: 72px; text-align: right; } .first { font-weight: 500; }`,
    html: () => osSheet(`${osPopHead()}<div class="fx bt g12"><span class="b">Ramesh Kumar</span><span class="num n24">${money(64000)}</span></div><p class="s mt4" style="margin-bottom:12px">Last 4 times: groceries. Figures are December so far.</p>
      ${osCats.map((c, i) => `<button class="ln ${i ? '' : 'first'}" style="${ui.dye(c)}" data-go="${osSaved}"><i></i><span>${c}${i ? '' : ' · suggested'}</span><span class="br"><em style="width:${Math.min(1, spentOn(c) / 800000) * 100}%"></em></span><span>${money(Math.round(spentOn(c) / 100) * 100)}</span></button>`).join('')}
      <div class="fx bt" style="border-top:1px solid var(--ink)">${ui.btn('Split instead', { kind: 'text', go: 'popup-split' })}${ui.btn('New category', { kind: 'text', go: 'category-new' })}</div>`) },
  { name: 'One guess', note: 'A single big guess. Arrows move to the next one.',
    css: `.mid2 { display: grid; grid-template-columns: 48px 1fr 48px; align-items: center; text-align: center; padding: 28px 0; } .big { width: 112px; height: 112px; margin: 0 auto; border-radius: 50%; background: color-mix(in srgb, var(--dye) 18%, var(--raised)); color: var(--dye); display: grid; place-items: center; } .big svg { width: 48px; height: 48px; }`,
    html: () => osSheet(`${osPopHead()}<p class="mid p">${money(64000)} to Ramesh Kumar</p>
      <div class="mid2">${ui.ib('back', 'Previous category')}<div data-guess style="${ui.dye('Groceries')}"></div>${ui.ib('next', 'Next category')}</div>
      ${ui.btn('Yes, groceries', { kind: 'full', wide: 1, go: osSaved, cls: 'yes' })}`),
    mount(el) {
      let at = 0; const spot = el.querySelector('[data-guess]'), yes = el.querySelector('.yes');
      const paint = () => { const c = osCats[at]; spot.style.cssText = ui.dye(c); spot.innerHTML = `<div class="big">${ui.icon(CATEGORY_ICONS[c])}</div><p class="say xl mt16" style="font-size:36px">${c}?</p>`; yes.textContent = `Yes, ${c.toLowerCase()}`; };
      el.querySelector('[aria-label="Previous category"]').onclick = () => { at = (at + osCats.length - 1) % osCats.length; paint(); };
      el.querySelector('[aria-label="Next category"]').onclick = () => { at = (at + 1) % osCats.length; paint(); };
      paint();
    } },
]);

const osFriends = ['riya', 'karan', 'neha', 'dev'];
const osEach = n => Math.round(64000 / n / 100) * 100;
/** Toggling people rewrites every [data-each] and, per row, [data-share]. */
function osSplitMount(el) {
  const picks = [...el.querySelectorAll('[data-who]')];
  const paint = () => {
    const on = picks.filter(b => b.getAttribute('aria-pressed') === 'true' || b.getAttribute('aria-checked') === 'true'), n = on.length + 1;
    el.querySelectorAll('[data-each]').forEach(x => x.innerHTML = money(osEach(n)));
    el.querySelectorAll('[data-count]').forEach(x => x.textContent = n);
    el.querySelectorAll('[data-share]').forEach(x => x.innerHTML = x.dataset.share === 'me' || on.some(b => b.dataset.who === x.dataset.share) ? money(osEach(n)) : '—');
    el.querySelectorAll('[data-save]').forEach(b => b.disabled = !on.length);
  };
  picks.forEach(b => b.addEventListener('click', () => setTimeout(paint)));
  paint();
}
const osSave = o => ui.btn('Save split', { kind: 'full', wide: 1, go: osSaved, ...o }).replace('<button', '<button data-save');
osPopup('popup-split', 'Quick split', [
  { name: 'Short sheet', note: 'Tap people, see each share, save.',
    html: () => osSheet(`${osPopHead()}<h2>Split ${money(64000)} · Ramesh Kumar</h2><p class="p mt4">Paid by you, split equally</p>
      <div class="chips mt16">${osFriends.map((id, i) => ui.chip(PEOPLE[id].name.split(' ')[0], { on: i < 2 }).replace('<button', `<button data-who="${id}"`)).join('')}${ui.chip('Add', { icon: 'plus', go: 'add-person' })}</div>
      <div class="fx bt mt16" style="min-height:64px;border-block:1px solid var(--line)"><span>Each of <span data-count></span></span><span class="num n32" data-each></span></div>
      <div class="mt16">${osSave()}</div><div class="mid">${ui.btn('More ways to split', { kind: 'text', go: 'split-how' })}</div>`), mount: osSplitMount },
  { name: 'Share in colour', note: 'What each person pays is the headline; faces add or drop people.',
    css: `.sh { padding: 0; overflow: hidden; } .hd { padding: 0 20px 24px; } .hd .osHead, .hd .osHead b { color: #140a04; } .fs { display: grid; grid-template-columns: repeat(5, 1fr); padding: 16px 12px 12px; } .fs > button { display: grid; justify-items: center; gap: 6px; min-height: 76px; font-size: 13px; text-align: center; color: var(--soft); } .fs [data-who] .tile { opacity: .45; } .fs [aria-pressed=true] { color: var(--ink); font-weight: 500; } .fs [data-who][aria-pressed=true] .tile { opacity: 1; box-shadow: 0 0 0 2px var(--raised), 0 0 0 4px var(--ink); } .end2 { padding: 0 20px 28px; }`,
    html: () => osPop(`<div class="sh"><div class="hd silkbox" style="${ui.dye('~Transport')}">${osSilk('~Transport')}<i class="grip"></i>${osPopHead()}<p class="num n74 mt8" data-each></p><p class="say m mt8">each, between <span data-count></span></p><p class="s mt4">${money(64000)} to Ramesh Kumar, paid by you</p></div>
      <div class="fs">${osFriends.map((id, i) => `<button data-who="${id}" aria-pressed="${i < 2}">${ui.face(id)}<span>${PEOPLE[id].name.split(' ')[0]}</span></button>`).join('')}<button data-go="add-person"><span class="tile face">${ui.icon('plus')}</span><span>Add</span></button></div>
      <div class="end2">${osSave()}</div></div>`), mount: osSplitMount },
  { name: 'Share table', note: 'Everyone on a line with a tick and their amount.',
    css: `.ln { display: grid; grid-template-columns: 26px 1fr auto; gap: 14px; align-items: center; min-height: 50px; border-top: 1px solid var(--line); font-size: 15px; font-feature-settings: 'tnum'; } .tot { border-top: 1px solid var(--ink); font-weight: 500; }`,
    html: () => osSheet(`${osPopHead()}<div class="fx bt g12" style="margin-bottom:12px"><span class="b">Ramesh Kumar</span><span class="num n24">${money(64000)}</span></div>
      <div class="ln">${ui.icon('check', 1)}<span>You, paid</span><span data-share="me"></span></div>
      ${osFriends.map((id, i) => `<div class="ln">${ui.check(i < 2, 'Include ' + PEOPLE[id].name).replace('<button', `<button data-who="${id}"`)}<span>${PEOPLE[id].name}</span><span data-share="${id}"></span></div>`).join('')}
      <div class="ln tot"><span></span><span>Total</span><span>${money(64000)}</span></div>
      <div class="fx bt">${ui.btn('Add a person', { kind: 'text', go: 'add-person' })}${ui.btn('Split unequally', { kind: 'text', go: 'split-how' })}</div><div class="mt8">${osSave()}</div>`), mount: osSplitMount },
  { name: 'Count heads', note: 'No names yet: say how many, save, add names later.',
    css: `.ctr { display: grid; grid-template-columns: 64px 1fr 64px; align-items: center; text-align: center; margin: 20px 0 8px; } .ctr .ib { width: 64px; height: 64px; border: 1px solid var(--faint); border-radius: 50%; } .ctr .ib:first-child svg { transform: none; }`,
    html: () => osSheet(`${osPopHead()}<p class="mid p">${money(64000)} to Ramesh Kumar</p><p class="mid num mt16" style="font-size:88px" data-each></p><p class="mid p mt8">each</p>
      <div class="ctr"><button class="ib" aria-label="One person fewer"><span style="font-size:28px;font-weight:300">−</span></button><p class="say m" data-n></p><button class="ib" aria-label="One person more">${ui.icon('plus')}</button></div>
      <div class="mt16">${ui.btn('Save split', { kind: 'full', wide: 1, go: osSaved })}</div><div class="mid">${ui.btn('Pick the people', { kind: 'text', go: 'split-who' })}</div>`),
    mount(el) {
      let n = 3;
      const paint = () => { el.querySelector('[data-each]').innerHTML = money(osEach(n)); el.querySelector('[data-n]').textContent = `${n} people`; };
      el.querySelector('[aria-label="One person fewer"]').onclick = () => { n = Math.max(2, n - 1); paint(); };
      el.querySelector('[aria-label="One person more"]').onclick = () => { n = Math.min(20, n + 1); paint(); };
      paint();
    } },
]);

/* Round two: pick a group and tick who is in, or search recent people and contacts. Starts from "Share in colour". */
const osContacts = [
  ['Aditi Verma', '98450 12231', 1], ['Arjun Menon', '99860 44102'], ['Bhavna Iyer', '90080 73316', 1], ['Farhan Qureshi', '98861 20984'],
  ['Gaurav Sinha', '97400 58127', 1], ['Ishita Bose', '96320 41875'], ['Kabir Malhotra', '98807 66053', 1], ['Lakshmi Narayanan Subramaniam', '94481 09362'],
  ['Mum', '98440 31207'], ['Nikhil Rao', '91640 87419', 1], ['Pooja Deshpande', '99005 23648'], ['Vikram Chauhan', '93410 75590'],
].map(([name, phone, on], i) => ({ id: 'c' + i, name, phone: '+91 ' + phone, on: !!on }));
BY_ID['popup-split'].alts.push({ name: 'Group or people', note: 'Switch between your groups and your contacts, search either one, and each share updates as you tick.', cls: 'full',
  css: osPopCss + `
    .dim { flex: none; height: calc(54px + var(--r-card)); min-height: 0; }
    .sh { flex: 1; min-height: 0; padding: 0; overflow: hidden; display: flex; flex-direction: column; }
    .hd { flex: none; padding: 0 20px 16px; } .hd .osHead, .hd .osHead b { color: #140a04; }
    .sum { display: flex; align-items: flex-end; justify-content: space-between; gap: 12px; } .sum .num { font-size: 52px; }
    .tot { flex: none; display: flex; align-items: center; gap: 8px; min-height: 44px; padding: 0 14px; border: 1px solid var(--line); border-radius: var(--r-ctl); font-weight: 500; font-size: 17px; font-feature-settings: 'tnum'; }
    .with { white-space: nowrap; overflow: hidden; text-overflow: ellipsis; margin-top: 8px; }
    .pick, .pad { flex: 1; min-height: 0; display: flex; flex-direction: column; } .pick[hidden], .pad[hidden] { display: none; }
    .top3 { flex: none; padding: 4px 20px 0; }
    .list { flex: 1; min-height: 0; overflow-y: auto; scrollbar-width: none; padding: 0 20px 8px; }
    .list .row { min-height: 60px; } .list .ck { pointer-events: none; } .list .sec { margin-top: 16px; }
    .crumb { display: flex; align-items: center; justify-content: space-between; gap: 12px; min-height: 48px; } .crumb b { font-weight: 500; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; min-width: 0; }
    .none { text-align: center; padding: 32px 0; } .none .btn { max-width: 100%; margin-top: 16px; white-space: normal; line-height: 1.25; }
    .end2 { flex: none; padding: 8px 20px 24px; border-top: 1px solid var(--line); }
    .pad { justify-content: flex-end; padding: 0 20px 8px; } .pad .amt { text-align: center; padding: 34px 0 12px; margin: auto 0; }`,
  html: () => osPop(`<div class="sh"><div class="hd silkbox" style="${ui.dye(askColour('Ramesh Kumar', 'Groceries'))}">${osSilk(askColour('Ramesh Kumar', 'Groceries'))}<i class="grip"></i>${osPopHead()}
      <div class="sum"><div><p class="num" data-big></p><p class="say m mt4" data-line></p></div><button class="tot" data-total aria-label="Change the total"><span data-sum></span>${ui.icon('edit', 1)}</button></div>
      <p class="s with" data-with></p></div>
    <div class="pick"><div class="top3">${ui.seg(['Group', 'People'], 0, { wide: true })}<div class="mt8">${ui.find('Search groups or members')}</div></div><div class="list"></div></div>
    <div class="pad" hidden><div class="amt">${ui.amount('640', 'n60')}</div>${ui.keypad()}</div>
    <div class="end2">${ui.btn('Save split', { kind: 'full', wide: 1, go: osSaved, cls: 'save' })}${ui.btn('Done', { kind: 'full', wide: 1, cls: 'ok' })}</div></div>`),
  mount(el) {
    const $ = s => el.querySelector(s), list = $('.list'), input = $('.find input'), seg = [...el.querySelectorAll('.seg button')];
    const recent = Object.entries(PEOPLE).map(([id, p], i) => ({ id, name: p.name, phone: ['+91 98450 66120', '+91 99720 18453', '+91 90350 74281', '+91 98861 50937', '+91 97310 29604', '+91 96860 83175'][i], on: true }));
    const everyone = [...recent, ...osContacts], person = id => (id === 'me' ? { id, name: 'You' } : everyone.find(p => p.id === id));
    let total = 64000, tab = 'group', group = null, q = '';
    const people = new Set(), inGroup = new Set(), members = {};
    for (const [id, g] of Object.entries(GROUPS)) members[id] = ['me', ...g.people];
    const chosen = () => (tab === 'people' ? ['me', ...people] : group ? members[group].filter(id => inGroup.has(id)) : []);
    const others = () => chosen().filter(id => id !== 'me');
    /** Equal shares. Whatever does not divide stays with you, the payer. */
    const share = id => { const n = chosen().length, each = Math.floor(total / n); return id === 'me' ? total - each * (n - 1) : each; };
    const sums = () => {
      const who = others(), n = chosen().length, ok = who.length && total;
      $('[data-sum]').innerHTML = ok ? money(total) : 'Change';
      $('[data-big]').innerHTML = money(ok ? share(who[0]) : total);
      $('[data-line]').textContent = ok ? `each, between ${n}` : total ? 'Who is in?' : 'Enter a total';
      $('[data-with]').textContent = ok ? `${chosen().includes('me') ? 'You' : 'Not you'}, ${who.map(id => person(id).name.split(' ')[0]).join(', ')}` : 'To Ramesh Kumar, paid by you';
      $('.save').disabled = !ok;
    };
    const has = (...words) => { const digits = q.replace(/[\s+-]/g, ''); return !q || words.some(w => w && (w.toLowerCase().includes(q) || (/^\d+$/.test(digits) && w.replace(/\s/g, '').includes(digits)))); };
    const line = (p, on) => `<div data-id="${p.id}">${ui.row({ tile: p.id === 'me' ? ui.tile({ name: ME.first }, 'face') : ui.tile({ name: p.name }, 'face'), title: esc(p.name), sub: p.id === 'me' ? 'Paid' : p.on ? p.phone : `${p.phone && p.phone !== p.name ? p.phone + ' · ' : ''}Not on Fincy`, end: on && total ? money(share(p.id)) : null, after: `<span class="ck" role="img" aria-label="${on ? 'In' : 'Not in'}" aria-checked="${on}">${ui.icon('check')}</span>` })}</div>`;
    const none = () => `<div class="none"><p class="say m">No matches</p><p class="p mt8">${tab === 'group' && !group ? 'No group or member by that name or number.' : 'No one by that name or number.'}</p><button class="btn line" data-new>${ui.icon('plus', 1)}Add “${esc(input.value.trim())}”</button></div>`;
    const draw = () => {
      input.placeholder = tab === 'people' ? 'Search name or number' : group ? 'Search members' : 'Search groups or members';
      input.setAttribute('aria-label', input.placeholder);
      let html = '';
      if (tab === 'people') {
        for (const [title, rows] of [['Recent', recent], ['Contacts', osContacts]]) { const found = rows.filter(p => has(p.name, p.phone)); if (found.length) html += ui.sec(title) + found.map(p => line(p, people.has(p.id))).join(''); }
      } else if (!group) {
        html = Object.entries(GROUPS).filter(([, g]) => has(g.name, ...g.people.map(id => PEOPLE[id].name))).map(([id, g]) => `<div data-group="${id}">${ui.row({ tile: ui.tile({ icon: g.icon, dye: GROUP_SILK[id] }), title: g.name, sub: ['You', ...g.people.map(p => PEOPLE[p].name.split(' ')[0])].join(', '), chevron: true })}</div>`).join('');
      } else {
        const found = members[group].map(person).filter(p => has(p.name, p.phone));
        html = `<div class="crumb"><b>${GROUPS[group].name}</b>${'<button class="btn text" data-groups>Change group</button>'}</div>` + found.map(p => line(p, inGroup.has(p.id))).join('');
        if (!found.length) html += none();
      }
      list.innerHTML = html || none();
      sums();
    };
    const search = text => { q = text; input.value = text; };
    input.addEventListener('input', e => { e.stopPropagation(); q = input.value.trim().toLowerCase(); list.scrollTop = 0; draw(); });
    seg.forEach((b, i) => b.addEventListener('click', () => { tab = i ? 'people' : 'group'; search(''); list.scrollTop = 0; draw(); }));
    list.addEventListener('click', e => {
      const hit = e.target.closest('[data-id], [data-group], [data-groups], [data-new]'); if (!hit) return;
      const d = hit.dataset, keep = list.scrollTop;
      if (d.group) { group = d.group; inGroup.clear(); members[group].forEach(id => inGroup.add(id)); search(''); }
      else if ('groups' in d) { group = null; search(''); }
      else if (d.id) { const set = tab === 'people' ? people : inGroup; set.has(d.id) ? set.delete(d.id) : set.add(d.id); }
      else {
        const typed = input.value.trim(), number = /^[\d\s+-]{6,}$/.test(typed), p = { id: 'n' + everyone.length, name: typed, phone: number ? typed : '', on: false };
        everyone.push(p); osAdded(p);
        if (tab === 'group' && group) { members[group].push(p.id); inGroup.add(p.id); } else { people.add(p.id); if (tab === 'group') { tab = 'people'; seg.forEach((b, i) => b.setAttribute('aria-pressed', i === 1)); } }
        search('');
      }
      draw(); list.scrollTop = d.id ? keep : 0;
    });
    // Someone typed in by hand sits at the top of Recent, ready to tick off again.
    const osAdded = p => recent.unshift(p);
    const amount = $('[data-amount]'), edit = on => { $('.pick').hidden = on; $('.pad').hidden = !on; $('.save').hidden = on; $('.ok').hidden = !on; if (!on) draw(); };
    $('[data-total]').addEventListener('click', () => { const v = String(total / 100); amount.textContent = calcRupees(calcPlain(total / 100)); amount.calc = { nums: [v], ops: [], done: true, shown: amount.textContent }; el.querySelector('.tape').textContent = ''; edit(true); });
    el.addEventListener('amount', e => { total = e.detail; sums(); });
    $('.ok').addEventListener('click', () => edit(false));
    $('.ok').hidden = true;
    draw();
  } });

const osTick = (size = 40) => `<svg class="i" viewBox="0 0 24 24" aria-hidden="true" style="width:${size}px;height:${size}px"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg>`;
const osDone = () => ui.btn('Done', { kind: 'full', wide: 1, go: 'home' });
const osUndo = () => ui.btn('Undo', { kind: 'text', go: 'popup-category', say: 'Undone' });
osPopup('popup-saved', 'Saved', [
  { name: 'Tick and go', note: 'A small sheet that says what was saved, with Undo.',
    html: () => osSheet(`<div class="fx g16 mt24"><span class="tile face ink">${osTick(24)}</span><div class="f1"><h2>Saved as groceries</h2><p class="s">${money(64000)} to Ramesh Kumar</p></div>${osUndo()}</div><div class="mt24">${osDone()}</div>`) },
  { name: 'Month moves', note: 'Colour confirms it and shows what it did to the month.',
    css: `.sh { padding: 0; overflow: hidden; } .hd { padding: 0 20px 28px; } .bt2 { padding: 16px 20px 28px; }`,
    html: () => osPop(`<div class="sh"><div class="hd silkbox" style="${ui.dye('Groceries')}">${osSilk('Groceries')}<i class="grip"></i><div class="mt36">${osTick(48)}</div><p class="say xl mt16">Sorted as<br>groceries</p><p class="p mt36">Groceries this December</p><p class="num n60 mt8">${money(spentOn('Groceries') + 64000)}</p><div class="mt16">${ui.meter((spentOn('Groceries') + 64000) / 800000)}</div><p class="s mt8">${money(spentOn('Groceries') + 64000 - 800000)} over your ${money(800000)} budget</p></div>
      <div class="bt2">${osDone()}<div class="mid mt8">${osUndo()}</div></div></div>`) },
  { name: 'Receipt', note: 'Exactly what was written, line by line.',
    html: () => osSheet(`${osPopHead()}<h2>Saved</h2><div class="mt12">${[['Payee', 'Ramesh Kumar'], ['Amount', money(64000)], ['Category', 'Groceries'], ['Next time', 'Sorts itself'], ['Groceries in December', money(spentOn('Groceries') + 64000)]].map(([a, b]) => ui.fact(a, b)).join('')}</div>
      <div class="fx g8 mt12">${ui.btn('Undo', { go: 'popup-category', say: 'Undone', flex: 1 })}${ui.btn('Open in Fincy', { kind: 'full', go: 'txn', flex: 1 })}</div>`) },
  { name: 'Just the tick', note: 'A mark in the middle of the screen, then it is gone.',
    css: `.card3 { position: absolute; inset: 0; margin: auto; width: 240px; height: max-content; background: var(--raised); border-radius: var(--r-card); padding: 32px 20px 16px; text-align: center; display: grid; justify-items: center; gap: 4px; } .dim { flex: 1; }`,
    html: () => osPop(`<div class="card3" role="status">${osTick(72)}<p class="say m mt16">Saved</p><p class="s">${money(64000)}, groceries</p><div class="mt8">${ui.btn('Done', { kind: 'text', go: 'home' })}</div></div>`) },
]);

const osSignAct = () => ui.btn('Open Fincy', { kind: 'full', wide: 1, go: 'signin' });
const osNotNow = () => `<div class="mid mt8">${ui.btn('Not now', { kind: 'text', back: true })}</div>`;
osPopup('popup-signin', 'Sign in first', [
  { name: 'Short sheet', note: 'One sentence and one button.',
    html: () => osSheet(`${osPopHead()}<p class="say mt12">Sign in to split</p><p class="p mt12">${money(64000)} to Ramesh Kumar stays here. Split it once you are in.</p><div class="mt24">${osSignAct()}</div>${osNotNow()}`) },
  { name: 'Friends ahead', note: 'Shows who you could split with, in colour.',
    css: `.sh { padding: 0; overflow: hidden; } .hd { padding: 0 20px 28px; } .hd .osHead, .hd .osHead b { color: #140a04; } .hd .faces .tile { width: 56px; height: 56px; font-size: 20px; margin-left: -12px; } .hd .faces .tile:first-child { margin: 0; } .bt2 { padding: 16px 20px 24px; }`,
    html: () => osPop(`<div class="sh"><div class="hd silkbox" style="${ui.dye('~Food')}">${osSilk('~Food')}<i class="grip"></i>${osPopHead()}<div class="mt36">${ui.faces(['riya', 'karan', 'neha', 'dev'])}</div><p class="say xl mt24">Sign in<br>to split</p><p class="p mt12">Your number is how friends find you.</p></div>
      <div class="bt2">${osSignAct()}${osNotNow()}</div></div>`) },
  { name: 'What needs it', note: 'A short table of what works without signing in.',
    css: `.ln { display: grid; grid-template-columns: 1fr auto; gap: 12px; align-items: center; min-height: 46px; border-top: 1px solid var(--line); font-size: 15px; } .ln span:last-child { color: var(--soft); }`,
    html: () => osSheet(`${osPopHead()}<h2>Sign in to split</h2><div class="mt12">${[['Reading bank messages', 'Works now'], ['Sorting and budgets', 'Works now'], ['Splitting with friends', 'Needs sign in'], ['Settling up', 'Needs sign in']].map(([a, b]) => `<div class="ln"><span>${a}</span><span>${b}</span></div>`).join('')}</div><div class="mt16">${osSignAct()}</div>${osNotNow()}`) },
  { name: 'Full stop', note: 'Fills the screen so there is only one thing to do.',
    css: `.under, .dim { display: none; } .full2 { flex: 1; display: flex; flex-direction: column; justify-content: center; align-items: center; text-align: center; } .sh { flex: 1; display: flex; flex-direction: column; background: var(--page); border-radius: 0; padding-top: 54px; } .grip { display: none; }`,
    html: () => osSheet(`${osPopHead()}<div class="full2">${ui.tile({ icon: 'lock' }, 'lg face')}<p class="say xl mt24">Sign in<br>to split</p><p class="p mt16">It takes your phone number and one code.</p></div>${osSignAct()}${osNotNow()}`) },
]);

const osRetry = () => ui.btn('Try again', { kind: 'full', wide: 1, go: osSaved });
const osShut = () => `<div class="mid mt8">${ui.btn('Close', { kind: 'text', back: true })}</div>`;
const osFailed = 'Could not save. Try again.';
osPopup('popup-error', 'Could not save', [
  { name: 'Line under it', note: 'Your choice stays picked, with the problem written under it.',
    html: () => osSheet(`${osPopHead()}<p class="num n44">${money(64000)}</p><p class="p mt8">Ramesh Kumar, yesterday at 9:42 pm</p><div class="chips mt16">${osCats.slice(0, 4).map((c, i) => ui.chip(c, { on: !i, one: 'cat', dye: c })).join('')}</div>
      <div class="fx g8 mt16" style="color:var(--danger);font-size:15px" role="alert">${ui.icon('warn', 1)}${osFailed}</div><div class="mt16">${osRetry()}</div>${osShut()}`) },
  { name: 'Inverted card', note: 'A dark card states it plainly and keeps your answer.',
    html: () => osSheet(`${osPopHead()}<div class="card ink" role="alert"><p class="say">That did not save</p><p class="p mt12">Your answer, groceries for ${money(64000)}, is still here.</p><div class="mt36">${osRetry()}</div></div>${osShut()}`) },
  { name: 'Unsaved line', note: 'Shows which line is written and which is not.',
    css: `.ln { display: grid; grid-template-columns: 1fr auto; gap: 12px; align-items: center; min-height: 48px; border-top: 1px solid var(--line); font-size: 15px; } .bad { color: var(--danger); font-weight: 500; }`,
    html: () => osSheet(`${osPopHead()}<h2 role="alert">${osFailed}</h2><div class="mt12"><div class="ln"><span>${money(64000)} to Ramesh Kumar</span><span class="soft">In Fincy</span></div><div class="ln"><span>Category: groceries</span><span class="bad">Not saved</span></div><div class="ln"><span>Rule for next time</span><span class="bad">Not saved</span></div></div>
      <div class="mt16">${osRetry()}</div><div class="fx bt mt8">${ui.btn('Close', { kind: 'text', back: true })}${ui.btn('Open in Fincy', { kind: 'text', go: 'txn-unsorted' })}</div>`) },
  { name: 'Full stop', note: 'Large and centred: nothing was saved, try once more.',
    css: `.under, .dim { display: none; } .full2 { flex: 1; display: flex; flex-direction: column; justify-content: center; align-items: center; text-align: center; color: var(--ink); } .sh { flex: 1; display: flex; flex-direction: column; background: var(--page); border-radius: 0; padding-top: 54px; } .grip { display: none; }`,
    html: () => osSheet(`${osPopHead()}<div class="full2" role="alert"><span style="color:var(--danger)">${ui.icon('warn')}</span><p class="say xl mt16">Not saved</p><p class="p mt16">${osFailed}</p></div>${osRetry()}${osShut()}`) },
]);

/* ---------- the icon menu ---------- */
const osApps = [['Phone', 'phone'], ['Messages', 'message'], ['Camera', 'camera'], ['Photos', 'image'], ['Mail', 'mail'], ['Maps', 'globe'], ['Clock', 'clock'], ['Calendar', 'calendar']];
const osApp = ([name, i]) => `<span class="app2"><span class="ic">${ui.icon(i)}</span><span>${name}</span></span>`;
const osFincy = (o = { go: 'home' }) => `<button class="app2"${ui.to(o)}>${osMark('lg')}<span>Fincy</span></button>`;
const osHomeCss = `
  .os { height: 100%; padding-inline: 20px; }
  .grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 16px 0; }
  .app2 { display: grid; justify-items: center; align-content: start; gap: 6px; font-size: 12px; text-align: center; min-width: 0; }
  .ic { width: 56px; height: 56px; border-radius: 16px; background: var(--press); display: grid; place-items: center; }
  .day { padding: 8px 4px 20px; }
`;
const osDayLine = () => `<div class="day"><p class="say m">Wednesday 23</p><p class="s">December</p></div>`;
const osToday$ = () => money(add(osToday));
const osCuts = [['Add a payment', 'plus', 'add'], ['Split a bill', 'split', 'split-payment'], ['Answer questions', 'check', 'just-paid']];
const osMenuCss = osBase + osHomeCss + `
  .behind { opacity: .34; }
  .low { margin-top: auto; padding-bottom: 24px; }
  .menu { background: var(--raised); border-radius: var(--r-card); overflow: hidden; margin-bottom: 12px; }
  .under2 { display: grid; grid-template-columns: repeat(4, 1fr); padding-top: 16px; border-top: 1px solid var(--line); }
`;
const osMenu = menu => `<div class="os"><div class="behind" aria-hidden="true">${osDayLine()}<div class="grid">${osApps.slice(3).map(osApp).join('')}</div></div><div class="low">${menu}<div class="under2">${osApps.slice(0, 3).map(a => `<span class="behind">${osApp(a)}</span>`).join('')}${osFincy()}</div></div></div>`;
define({ id: 'app-shortcuts', kind: 'os', group: osGroup, title: 'Icon long-press menu', alts: [
  { name: 'Plain list', note: 'Four actions in the phone’s own menu style.', cls: 'full',
    css: osMenuCss + `.menu { width: 260px; margin-left: auto; } .mi { display: flex; align-items: center; gap: 14px; width: 100%; min-height: 56px; padding: 0 18px; font-size: 15px; font-weight: 500; } .mi + .mi { border-top: 1px solid var(--line); }`,
    html: () => osMenu(`<div class="menu">${osCuts.map(([n, i, to]) => `<button class="mi" data-go="${to}">${ui.icon(i)}<span>${n}</span></button>`).join('')}</div>`) },
  { name: 'Add on top', note: 'Adding a payment is a large colour block; the rest sit under it.', cls: 'full',
    css: osMenuCss + `.menu { width: 280px; margin-left: auto; } .hero2 { display: flex; flex-direction: column; justify-content: space-between; width: 100%; height: 150px; padding: 18px; } .hero2 svg { width: 40px; height: 40px; stroke-width: 1.2; } .hero2 .say { display: block; } .trio { display: grid; grid-template-columns: 1fr 1fr; } .trio button { display: grid; justify-items: center; gap: 6px; padding: 14px 2px; font-size: 13px; text-align: center; } .trio button + button { border-left: 1px solid var(--line); }`,
    html: () => osMenu(`<div class="menu"><button class="hero2 silkbox" style="${ui.dye('~Food')}" data-go="add">${osSilk('~Food')}${ui.icon('plus')}<span class="say m">Add a payment</span></button><div class="trio">${[['Split a bill', 'split', 'split-payment'], ['Answer questions', 'check', 'just-paid']].map(([n, i, to]) => `<button data-go="${to}">${ui.icon(i)}<span>${n}</span></button>`).join('')}</div></div>`) },
  { name: 'With counts', note: 'Each line says what is waiting behind it.', cls: 'full',
    css: osMenuCss + `.menu { padding: 4px 16px; } .mi { display: grid; grid-template-columns: 24px 1fr auto; gap: 14px; align-items: center; width: 100%; min-height: 56px; font-size: 15px; font-weight: 500; } .mi + .mi { border-top: 1px solid var(--line); } .mi small { font-size: 13px; font-weight: 400; color: var(--soft); font-feature-settings: 'tnum'; }`,
    html: () => osMenu(`<div class="menu">${osCuts.map(([n, i, to]) => `<button class="mi" data-go="${to}">${ui.icon(i)}<span>${n}</span><small>${{ add: `${osToday$()} today`, 'split-payment': `${money(215000)} owed to you`, 'just-paid': '4 waiting' }[to]}</small></button>`).join('')}</div>`) },
  { name: 'Three big keys', note: 'A large Add key with Split and Answer under it, one word each.', cls: 'full',
    css: osMenuCss + `.pad { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; margin-bottom: 16px; } .pad button { min-height: 144px; border-radius: var(--r-card); background: var(--raised); padding: 18px; display: flex; flex-direction: column; justify-content: space-between; } .pad svg { width: 32px; height: 32px; } .pad button:first-child { grid-column: span 2; background: var(--ink); color: var(--page); } .pad span { font-size: 26px; font-weight: 300; letter-spacing: -.035em; }`,
    html: () => osMenu(`<div class="pad">${[['Add', 'plus', 'add'], ['Split', 'split', 'split-payment'], ['Answer', 'check', 'just-paid']].map(([n, i, to]) => `<button data-go="${to}">${ui.icon(i)}<span>${n}</span></button>`).join('')}</div>`) },
] });
