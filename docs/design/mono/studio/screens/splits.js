// Splits: the tab, groups, people, settling. Balances come from PEOPLE, GROUPS and SPLITS.
// Which person or group a page shows, and which payment is linked. Rows carry data-who, data-g or data-pick.
let splitsWho = null, splitsGroup = null, splitsLinked = null;
document.addEventListener('click', e => {
  const t = e.target.closest('[data-who],[data-g],[data-pick]');
  if (!t) return;
  if (t.dataset.who) { splitsWho = t.dataset.who; splitsLinked = null; }
  if (t.dataset.g) splitsGroup = t.dataset.g;
  if (t.dataset.pick) splitsLinked = t.dataset.pick;
}, true);
addEventListener('message', ({ data }) => {
  if (data?.to !== 'phone') return;
  splitsWho = data.view === 'settle-payment' ? 'karan' : data.view === 'invite-sheet' ? 'neha' : null;
  splitsGroup = splitsLinked = null;
});

const splitsIds = ['riya', 'karan', 'neha', 'dev'];
const splitsOwed = Object.values(PEOPLE).filter(p => p.net > 0).reduce((t, p) => t + p.net, 0);
const splitsOwe = -Object.values(PEOPLE).filter(p => p.net < 0).reduce((t, p) => t + p.net, 0);
const splitsNet = splitsOwed - splitsOwe;
const splitsFirst = id => PEOPLE[id].name.split(' ')[0];
const splitsSigned = p => (p > 0 ? '+' : p < 0 ? '−' : '') + money(p);
const splitsSays = id => (PEOPLE[id].net > 0 ? 'owes you' : PEOPLE[id].net < 0 ? 'you owe' : 'settled up');
const splitsWhy = { riya: 'Goa trip', karan: 'Flat 12B', neha: 'Flat 12B', dev: 'Goa trip', meera: 'Goa trip', sana: 'Office lunch' };
const splitsPending = { neha: '+91 98•••• 2210' };
const splitsPhone = id => splitsPending[id] || { riya: '+91 99•••• 0381', karan: '+91 98•••• 7745', dev: '+91 90•••• 5126', meera: '+91 97•••• 8802', sana: '+91 96•••• 1234' }[id];
/** What happened between you and one person, oldest first. amt: what it did to the balance. */
const splitsHistory = {
  riya: [{ d: '8 Nov', t: 'Diwali dinner', amt: 125000 }, { d: '29 Nov', t: 'Movie tickets', amt: 75000 }, { d: '9 Dec', t: 'Riya paid you', amt: -200000, settle: 'UPI' }, { d: '20 Dec', t: 'Beach shack dinner', g: 'Goa trip', amt: 110000 }],
  karan: [{ d: '8 Dec', t: 'Electricity', g: 'Flat 12B', amt: 64000 }, { d: '13 Dec', t: 'Weekly vegetables', g: 'Flat 12B', amt: 41000 }, { d: '15 Dec', t: 'Karan paid you', amt: -41000, settle: 'Cash' }],
  neha: [{ d: '8 Dec', t: 'Electricity', g: 'Flat 12B', amt: 64000 }, { d: '10 Dec', t: 'Neha paid you', amt: -64000, settle: 'Cash' }, { d: '13 Dec', t: 'Weekly vegetables', g: 'Flat 12B', amt: 41000 }],
  dev: [{ d: '4 Dec', t: 'Team lunch', g: 'Office lunch', amt: 30000 }, { d: '5 Dec', t: 'Dev paid you', amt: -30000, settle: 'Cash' }, { d: '18 Dec', t: 'Airport cab', g: 'Goa trip', amt: -48000 }, { d: '20 Dec', t: 'Beach shack dinner', g: 'Goa trip', amt: 110000 }, { d: '21 Dec', t: 'Dev paid you', amt: -110000, settle: 'Cash' }],
  meera: [{ d: '20 Dec', t: 'Beach shack dinner', g: 'Goa trip', amt: 110000 }, { d: '22 Dec', t: 'Meera paid you', amt: -110000, settle: 'Cash' }],
  sana: [{ d: '4 Dec', t: 'Team lunch', g: 'Office lunch', amt: 30000 }, { d: '6 Dec', t: 'Sana paid you', amt: -30000, settle: 'Cash' }],
};
const splitsGroups = {
  goa: { ...GROUPS.goa, silk: GROUP_SILK.goa, bal: { riya: 110000, dev: -48000, meera: 0 }, items: SPLITS.filter(s => s.group === 'goa') },
  flat: { ...GROUPS.flat, silk: GROUP_SILK.flat, bal: { karan: 64000, neha: 41000 }, items: SPLITS.filter(s => s.group === 'flat').sort((a, b) => b.day - a.day) },
  office: { ...GROUPS.office, silk: GROUP_SILK.office, bal: { sana: 0, dev: 0 }, items: [{ id: 'lunch', title: 'Team lunch', day: 4, total: 90000, by: 'You', share: 30000 }] },
};
const splitsG = () => ({ id: splitsGroup || 'goa', ...splitsGroups[splitsGroup || 'goa'] });
const splitsTotal = g => g.items.reduce((t, s) => t + s.total, 0);
const splitsMine = g => g.items.reduce((t, s) => t + s.share, 0);
const splitsBy = s => (s.by === 'You' ? 'You paid' : `${s.by.split(' ')[0]} paid`);
const splitsMyLine = s => (s.by === 'You' ? `you get back ${money(s.total - s.share)}` : `your share ${money(s.share)}`);

/** Adds an attribute to the first button of a piece. */
const splitsOnCard = '.ask .tile.face { background: var(--ask-ink); color: var(--ask); }';
const splitsWith = (html, attr) => html.replace('<button', `<button ${attr}`);
const splitsPersonRow = (id, o = {}) => splitsWith(ui.row({ tile: ui.face(id), title: PEOPLE[id].name, sub: o.sub ?? (splitsPending[id] ? `${splitsWhy[id]} · not on Fincy yet` : splitsWhy[id]), end: PEOPLE[id].net ? money(PEOPLE[id].net) : 'Settled', endSub: PEOPLE[id].net ? splitsSays(id) : '', go: 'person' }), `data-who="${id}"`);
const splitsGroupRow = id => { const g = splitsGroups[id]; return splitsWith(ui.row({ tile: ui.tile({ icon: g.icon }), title: g.name, sub: `${g.people.length + 1} people`, end: g.net ? money(g.net) : 'Settled', endSub: g.net ? 'you get back' : '', go: 'group' }), `data-g="${id}"`); };
const splitsItemRow = s => ui.row({ tile: ui.tile({ icon: 'note' }), title: s.title, sub: `${splitsBy(s)} · ${s.day} Dec`, end: money(s.total), endSub: splitsMyLine(s), go: 'split-detail' });
const splitsHead = () => ui.top('Splits', { root: true, actions: ui.ib('users', 'New group', { go: 'group-new' }) + ui.ib('plus', 'New split', { go: 'split-payment' }) });
const splitsInvites = () => `<button class="fx g12" data-go="invites" style="width:100%;min-height:60px;border-block:1px solid var(--line)">${ui.tile({ name: 'Karan' }, 'face xs')}<span class="f1">2 invites are waiting</span>${ui.icon('next', 1)}</button>`;

/** What a group is painted with: its photo if it has one, else its own silk. Words on it: class splitsArtWords(id). */
const splitsArtStyle = id => `${ui.dye(splitsGroups[id].silk)}background:var(--dye2)`;
const splitsArt = id => (GROUP_PHOTOS[id] ? ui.photo(GROUP_PHOTOS[id]) : ui.silk(splitsGroups[id].silk));
const splitsArtWords = id => (GROUP_PHOTOS[id] ? 'onphoto' : 'onsilk');
/** Groups made in this visit, newest first. */
const splitsMade = [];
/** What has been chosen on "New group". Thrown away each time the page is opened, so the colour is new. */
let splitsDraft = null;
const splitsNewGroup = () => (splitsDraft ||= { silk: randomSilk(), name: '', picked: ['riya', 'karan', 'neha'], photo: null, use: false });
document.addEventListener('click', e => { if (e.target.closest('[data-go="group-new"]')) splitsDraft = null; }, true);
addEventListener('message', ({ data }) => { if (data?.to === 'phone') splitsDraft = null; });

/* ---------- the tab ---------- */
screen('splits', {
  title: 'Splits', group: 'Splits', tab: 'Splits',
  alts: [
    { name: 'Net first', note: 'One figure says where you stand, then people or groups.',
      html: () => `${splitsHead()}<p class="soft mt24">Overall, you get back</p><p class="mt8">${ui.num(splitsNet, 'n74')}</p>
        <button class="fx bt" data-go="splits-overview" style="width:100%;min-height:48px"><span class="soft">${money(splitsOwed)} owed to you, ${money(splitsOwe)} you owe</span>${ui.icon('next', 1)}</button>
        <div class="mt16">${splitsInvites()}</div>
        <div class="mt24">${ui.tabs([{ label: 'People', show: 'p' }, { label: 'Groups', show: 'g' }])}</div>
        ${ui.panel('p', `<div class="mt8">${[...splitsIds].map(id => splitsPersonRow(id)).join('')}</div><button class="go soft" data-go="add-person">Add someone</button>`, true)}
        ${ui.panel('g', `<div class="mt8">${Object.keys(splitsGroups).map(splitsGroupRow).join('')}</div><button class="go soft" data-go="group-new">New group</button>`)}` },
    { name: 'Collect next', note: 'The biggest thing owed to you sits on silk, ready to chase.',
      css: `${splitsOnCard} .g { width: 156px; height: 148px; border-radius: var(--r-card); background: var(--raised); padding: 16px; display: flex; flex-direction: column; } .g b { font-weight: 500; }`,
      html: () => `${splitsHead()}<div class="mt16">${ui.ask('~Personal', `<div class="fx g12">${ui.face('riya')}<b class="b f1">Riya Shah</b><button class="tag" data-go="person" data-who="riya">History</button></div>
          <p class="mt36">owes you</p><p class="mt4">${ui.num(PEOPLE.riya.net, 'n74')}</p><p class="p mt8">Beach shack dinner, 3 days ago</p>
          <div class="fx g8 mt24">${ui.btn('Remind', { kind: 'full', flex: 1, small: 1, say: 'Reminder ready to send to Riya' })}${splitsWith(ui.btn('Settle up', { flex: 1, small: 1, go: 'settle' }), 'data-who="riya"')}</div>`)}</div>
        ${ui.sec('Groups', { label: 'New', go: 'group-new' })}<div class="x mt8">${Object.entries(splitsGroups).map(([id, g]) => `<button class="g" data-go="group" data-g="${id}">${ui.icon(g.icon)}<b class="grow">${g.name}</b><span class="s">${g.net ? `get back ${money(g.net)}` : 'Settled up'}</span></button>`).join('')}</div>
        ${ui.sec('Everyone else', { label: 'Overview', go: 'splits-overview' })}${['karan', 'neha', 'dev'].map(id => splitsPersonRow(id)).join('')}
        <div class="mt16">${splitsInvites()}</div>` },
    { name: 'Balance sheet', note: 'Both sides of the account, every name and group in one view.',
      css: `.two { display: grid; grid-template-columns: 1fr 1fr; border-block: 1px solid var(--ink); } .two > div { padding: 12px 0; } .two > div + div { padding-left: 16px; border-left: 1px solid var(--line); }
        .ln { display: grid; grid-template-columns: 62px 1fr 74px; gap: 10px; align-items: center; width: 100%; min-height: 46px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln > :last-child { text-align: right; }
        .dv { position: relative; height: 14px; } .dv::before { content: ''; position: absolute; left: 33%; top: -4px; bottom: -4px; width: 1px; background: var(--faint); } .dv i { position: absolute; top: 2px; height: 10px; background: var(--ink); left: 33%; width: calc(var(--v) * 66%); } .dv i.neg { left: auto; right: 67%; width: calc(var(--v) * 66%); background: none; border: 1.5px solid var(--ink); }
        .gl { display: grid; grid-template-columns: 1fr 50px 80px 84px; gap: 8px; align-items: center; width: 100%; min-height: 46px; border-bottom: 1px solid var(--line); font-size: 15px; } .gl > :nth-child(n+2) { text-align: right; } .hd { min-height: 30px; font-size: 13px; color: var(--soft); }`,
      html: () => `${splitsHead()}<div class="two mt16"><div><p class="s">Owed to you</p><p class="mt8">${ui.num(splitsOwed, 'n32')}</p></div><div><p class="s">You owe</p><p class="mt8">${ui.num(splitsOwe, 'n32')}</p></div></div>
        <button class="fx bt" style="width:100%;min-height:52px;border-bottom:1px solid var(--ink)" data-go="splits-overview"><span class="b">Net, in your favour</span><span class="b tn">${splitsSigned(splitsNet)}</span></button>
        ${ui.sec('People', { label: 'Add', go: 'add-person' })}${[...splitsIds, 'meera', 'sana'].map(id => `<button class="ln tn" data-go="person" data-who="${id}"><span class="b">${splitsFirst(id)}</span><span class="dv">${PEOPLE[id].net ? `<i class="${PEOPLE[id].net < 0 ? 'neg' : ''}" style="--v:${Math.abs(PEOPLE[id].net) / 110000 * (PEOPLE[id].net < 0 ? .5 : 1)}"></i>` : ''}</span><span class="${PEOPLE[id].net ? '' : 'soft'}">${PEOPLE[id].net ? splitsSigned(PEOPLE[id].net) : 'settled'}</span></button>`).join('')}
        ${ui.sec('Groups', { label: 'New', go: 'group-new' })}<div class="gl hd"><span>Name</span><span>Splits</span><span>Spent</span><span>Yours</span></div>${Object.entries(splitsGroups).map(([id, g]) => `<button class="gl tn" data-go="group" data-g="${id}"><span class="b">${g.name}</span><span>${g.items.length}</span><span>${money(splitsTotal(g))}</span><span class="${g.net ? 'b' : 'soft'}">${g.net ? splitsSigned(g.net) : 'settled'}</span></button>`).join('')}
        <div class="mt16">${splitsInvites()}</div>` },
    { name: 'One person', note: 'Swipe between the people with money open, one at a time.', cls: 'fixed',
      css: `.pg { display: flex; gap: 0; padding: 0; overflow-x: auto; scroll-snap-type: x mandatory; scrollbar-width: none; margin-inline: -20px; flex: 1; min-height: 0; } .pg > section { flex: 0 0 100%; scroll-snap-align: start; display: flex; flex-direction: column; justify-content: center; align-items: center; text-align: center; padding: 0 20px; }
        .who { display: flex; justify-content: center; gap: 8px; } .who button { width: 64px; min-height: 66px; display: grid; justify-items: center; gap: 4px; font-size: 13px; color: var(--soft); align-content: center; } .who [aria-pressed=true] { color: var(--ink); font-weight: 500; } .who [aria-pressed=true] .tile { background: var(--ink); color: var(--page); }`,
      html: () => `${splitsHead()}<div class="x pg">${splitsIds.map(id => `<section data-id="${id}">${ui.face(id, 'lg')}<p class="mt16" style="font-size:20px">${PEOPLE[id].net > 0 ? `${splitsFirst(id)} owes you` : `You owe ${splitsFirst(id)}`}</p><p class="num mt12" style="font-size:76px">${money(PEOPLE[id].net)}</p><p class="p mt12">${splitsWhy[id]}</p>
          <div class="fx g8 mt24">${splitsWith(ui.btn(PEOPLE[id].net > 0 ? 'Settle up' : 'Pay back', { kind: 'full', go: 'settle' }), `data-who="${id}"`)}${splitsWith(ui.btn('History', { go: 'person' }), `data-who="${id}"`)}</div></section>`).join('')}</div>
        <div class="who">${splitsIds.map((id, i) => `<button aria-pressed="${!i}" data-one="who" data-to="${i}">${ui.face(id)}${splitsFirst(id)}</button>`).join('')}</div>
        <button class="fx bt" style="min-height:52px;margin-top:8px;border-top:1px solid var(--line)" data-go="splits-overview"><span class="soft">All balances and groups</span><span class="b tn">${splitsSigned(splitsNet)}</span></button>`,
      mount(el) { const pg = el.querySelector('.pg'), tabs = [...el.querySelectorAll('[data-to]')];
        tabs.forEach(b => b.addEventListener('click', () => pg.scrollTo({ left: b.dataset.to * pg.clientWidth, behavior: 'smooth' })));
        pg.onscroll = () => { const i = Math.round(pg.scrollLeft / pg.clientWidth); tabs.forEach((b, n) => b.setAttribute('aria-pressed', n === i)); }; } },
    { name: 'Group covers', note: 'Each group wears its photo, or its own colour when it has none.',
      css: `${splitsOnCard} .g { position: relative; width: 170px; height: 196px; border-radius: var(--r-card); overflow: hidden; display: flex; } .g canvas.silk { position: absolute; inset: 0; }
        .g > .onsilk, .g > .onphoto { position: relative; flex: 1; min-width: 0; padding: 16px; display: flex; flex-direction: column; justify-content: flex-end; gap: 4px; } .onsilk { color: #140a04; }
        .g b { font-size: 19px; font-weight: 500; line-height: 1.2; letter-spacing: -.02em; display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2; overflow: hidden; overflow-wrap: anywhere; } .g small { font-size: 13px; font-weight: 500; }`,
      html: () => { const ids = [...splitsMade, 'goa', 'office', 'flat'];
        return `${splitsHead()}<div class="mt16">${ui.ask('~Personal', `<div class="fx g12">${ui.face('riya')}<b class="b f1">Riya Shah</b><button class="tag" data-go="person" data-who="riya">History</button></div>
          <p class="mt24">owes you</p><p class="mt4">${ui.num(PEOPLE.riya.net, 'n74')}</p><p class="p mt8">Beach shack dinner, 3 days ago</p>
          <div class="fx g8 mt16">${ui.btn('Remind', { kind: 'full', flex: 1, small: 1, say: 'Reminder ready to send to Riya' })}${splitsWith(ui.btn('Settle up', { flex: 1, small: 1, go: 'settle' }), 'data-who="riya"')}</div>`)}</div>
        ${ui.sec('Groups', { label: 'New', go: 'group-new' })}<div class="x mt8">${ids.map(id => { const g = splitsGroups[id]; return `<button class="g" data-go="group" data-g="${id}" style="${splitsArtStyle(id)}">${splitsArt(id)}<span class="${splitsArtWords(id)}"><b>${esc(g.name)}</b><small class="tn">${g.net ? `get back ${money(g.net)}` : g.items.length ? 'Settled up' : 'No splits yet'}</small></span></button>`; }).join('')}</div>
        ${ui.sec('Everyone else', { label: 'Overview', go: 'splits-overview' })}${['karan', 'neha', 'dev'].map(id => splitsPersonRow(id)).join('')}
        <div class="mt16">${splitsInvites()}</div>`; } },
  ],
});

/* ---------- who owes whom ---------- */
screen('splits-overview', {
  title: 'Overview', group: 'Splits', tab: 'Splits', from: 'splits',
  alts: [
    { name: 'With reasons', note: 'Each balance shows which group it came from.',
      html: () => `${ui.top('Overview')}<p class="say mt16">You get back ${money(splitsNet)} across 4 people.</p>
        <div class="mt24">${splitsIds.map(id => `<button data-go="person" data-who="${id}" style="display:block;width:100%;padding:18px 0;border-top:1px solid var(--line)"><span class="fx g12">${ui.face(id)}<span class="f1"><b class="b">${PEOPLE[id].name}</b><br><span class="s">${splitsSays(id)}</span></span>${ui.num(PEOPLE[id].net, 'n32')}</span>
          <span class="fx bt s tn" style="padding:10px 0 0 58px"><span>${splitsWhy[id]}</span><span>${splitsSigned(PEOPLE[id].net)}</span></span></button>`).join('')}</div>
        <p class="p" style="border-top:1px solid var(--line);padding-top:16px">Meera and Sana are settled up.</p>` },
    { name: 'Two sides', note: 'Money coming to you, then money going out, each with its action.',
      css: `.hero { margin-inline: -8px; } .pp { display: flex; align-items: center; gap: 12px; min-height: 76px; border-bottom: 1px solid var(--line); }`,
      html: () => `${ui.top('Overview')}<div class="hero mt8">${ui.ask('~Personal', `<p class="mt36">Overall you get back</p><p class="mt8">${ui.num(splitsNet, 'n74')}</p><p class="p mt8">${money(splitsOwed)} coming in, ${money(splitsOwe)} going out</p>`)}</div>
        ${[['To collect', ['riya', 'karan', 'neha'], splitsOwed, 'Remind'], ['To pay', ['dev'], splitsOwe, 'Pay']].map(([h, ids, sum, act]) => `${ui.sec(h, money(sum))}${ids.map(id => `<div class="pp"><button class="fx g12 f1" data-go="person" data-who="${id}" style="min-height:64px">${ui.face(id)}<span class="f1"><b class="b">${splitsFirst(id)}</b><br><span class="s">${splitsWhy[id]}</span></span><span class="b tn" style="font-size:20px">${money(PEOPLE[id].net)}</span></button>${act === 'Pay' ? splitsWith(ui.btn('Pay', { small: 1, go: 'settle', kind: 'full' }), `data-who="${id}" style="width:92px"`) : ui.btn('Remind', { small: 1, say: `Reminder ready to send to ${splitsFirst(id)}` }).replace('<button', '<button style="width:92px"')}</div>`).join('')}`).join('')}` },
    { name: 'Matrix', note: 'People down, groups across: every rupee in one table.',
      css: `.g { display: grid; grid-template-columns: 1fr 66px 66px 76px; gap: 6px; align-items: center; width: 100%; min-height: 52px; border-bottom: 1px solid var(--line); font-size: 15px; } .g > :nth-child(n+2) { text-align: right; } .g.hd { min-height: 36px; font-size: 13px; color: var(--soft); border-bottom-color: var(--ink); } .g.tot { border-top: 1px solid var(--ink); border-bottom: 3px double var(--ink); font-weight: 500; margin-top: -1px; }`,
      html: () => { const cell = v => `<span class="${v ? '' : 'soft'}">${v ? splitsSigned(v) : '·'}</span>`, col = g => Object.fromEntries(Object.entries(splitsGroups[g].bal));
        return `${ui.top('Overview')}<p class="p mt12">Plus means they owe you. Minus means you owe them.</p><div class="mt16"><div class="g hd"><span>Person</span><span>Goa trip</span><span>Flat 12B</span><span>Total</span></div>
        ${[...splitsIds, 'meera', 'sana'].map(id => `<button class="g tn" data-go="person" data-who="${id}"><span>${splitsFirst(id)}</span>${cell(col('goa')[id])}${cell(col('flat')[id])}<b class="b ${PEOPLE[id].net ? '' : 'soft'}">${PEOPLE[id].net ? splitsSigned(PEOPLE[id].net) : 'settled'}</b></button>`).join('')}
        <div class="g tot tn"><span>Net</span><span>${splitsSigned(GROUPS.goa.net)}</span><span>${splitsSigned(GROUPS.flat.net)}</span><span>${splitsSigned(splitsNet)}</span></div></div>
        ${ui.sec('This month')}${ui.fact('Lent in splits', money(SPLITS.filter(s => s.by === 'You').reduce((t, s) => t + s.total - s.share, 0)))}${ui.fact('Borrowed in splits', money(48000))}${ui.fact('Office lunch', 'Settled up', { go: 'group' }).replace('<button', '<button data-g="office"')}` } },
    { name: 'The scale', note: 'Bars sized by money: what comes in above the line, what goes out below.',
      css: `.col2 { display: flex; flex-direction: column; gap: 3px; } .bar { display: flex; flex: none; justify-content: space-between; align-items: center; width: 100%; padding: 0 18px; min-height: 52px; border-radius: var(--r-tile); background: var(--ink); color: var(--page); height: max(48px, calc(var(--v) * 1px)); } .bar.neg { background: none; color: var(--ink); box-shadow: inset 0 0 0 1.5px var(--ink); } .mid2 { display: flex; justify-content: space-between; align-items: baseline; padding: 18px 0; }`,
      html: () => { const bk = id => `<button class="bar ${PEOPLE[id].net < 0 ? 'neg' : ''}" style="--v:${Math.abs(PEOPLE[id].net) / 1000}" data-go="person" data-who="${id}"><span class="b">${splitsFirst(id)}</span><span class="num n24">${money(PEOPLE[id].net)}</span></button>`;
        return `${ui.top('Overview')}<p class="soft mt16">Coming to you</p><p class="mt8">${ui.num(splitsOwed, 'n60')}</p><div class="col2 mt16">${['riya', 'karan', 'neha'].map(bk).join('')}</div>
        <div class="mid2" style="border-bottom:1px solid var(--ink)"><span>Net in your favour</span><span class="num n32">${splitsSigned(splitsNet)}</span></div>
        <div class="col2 mt16">${bk('dev')}</div><p class="soft mt12">Going out</p><p class="mt8">${ui.num(splitsOwe, 'n44')}</p>` } },
    { name: 'By group', note: 'Switch between people and groups; the totals stay the same.',
      css: `.hero { margin-inline: -8px; } .pp { display: flex; align-items: center; gap: 12px; min-height: 68px; border-bottom: 1px solid var(--line); }
        .gp { margin-top: 24px; } .gh { display: flex; align-items: center; gap: 12px; width: 100%; min-height: 64px; border-bottom: 1px solid var(--ink); } .gh b { display: block; font-weight: 500; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; } .gh small { display: block; font-size: 13px; color: var(--soft); } .gh > .f1 { min-width: 0; }
        .sw { position: relative; flex: none; width: 44px; height: 44px; border-radius: var(--r-tile); overflow: hidden; } .sw canvas.silk { position: absolute; inset: 0; } .sw .ph::after { display: none; } .even { padding: 12px 0 0; }
        .tot { margin-top: 32px; border-top: 1px solid var(--ink); border-bottom: 3px double var(--ink); } .tot p { min-height: 44px; align-items: center; }`,
      html: () => `${ui.top('Overview')}<div class="hero mt8">${ui.ask('~Personal', `<p class="mt16">Overall you get back</p><p class="mt8">${ui.num(splitsNet, 'n74')}</p><p class="p mt8">${money(splitsOwed)} coming in, ${money(splitsOwe)} going out</p>`)}</div>
        <div class="mt16 sd">${ui.seg([{ label: 'People', show: 'p' }, { label: 'Groups', show: 'g' }], splitsSide === 'g' ? 1 : 0, { wide: 1 })}</div>
        ${ui.panel('p', splitsByPeople(), splitsSide === 'p')}${ui.panel('g', splitsByGroups(), splitsSide === 'g')}`,
      mount(el) { el.querySelectorAll('.sd [data-show]').forEach(b => b.addEventListener('click', () => { splitsSide = b.dataset.show; })); } },
  ],
});

/* people or groups, added to the overview */
let splitsSide = 'p';
const splitsPayBtn = id => (PEOPLE[id]?.net < 0 ? splitsWith(ui.btn('Pay', { small: 1, go: 'settle', kind: 'full' }), `data-who="${id}" style="width:92px"`) : ui.btn('Remind', { small: 1, say: `Reminder ready to send to ${splitsFirst(id)}` }).replace('<button', '<button style="width:92px"'));
const splitsByPeople = () => [['To collect', ['riya', 'karan', 'neha'], splitsOwed], ['To pay', ['dev'], splitsOwe]].map(([h, ids, sum]) => `${ui.sec(h, money(sum))}${ids.map(id => `<div class="pp"><button class="fx g12 f1" data-go="person" data-who="${id}" style="min-height:64px">${ui.face(id)}<span class="f1"><b class="b">${splitsFirst(id)}</b><br><span class="s">${splitsWhy[id]}</span></span><span class="b tn" style="font-size:20px">${money(PEOPLE[id].net)}</span></button>${splitsPayBtn(id)}</div>`).join('')}`).join('');
const splitsByGroups = () => `${Object.entries(splitsGroups).map(([id, g]) => { const open = Object.entries(g.bal).filter(([, v]) => v), even = Object.entries(g.bal).filter(([, v]) => !v).map(([p]) => splitsFirst(p));
    return `<section class="gp"><button class="gh" data-go="group" data-g="${id}"><span class="sw" style="${splitsArtStyle(id)}">${splitsArt(id)}</span><span class="f1"><b>${esc(g.name)}</b><small>${g.net > 0 ? 'you get back' : g.net < 0 ? 'you owe' : 'settled up'}</small></span><span class="num n24">${money(Math.abs(g.net))}</span>${ui.icon('next', 1)}</button>
      ${open.map(([p, v]) => `<div class="pp"><button class="fx g12 f1" data-go="person" data-who="${p}" style="min-height:56px">${ui.face(p)}<span class="f1">${v > 0 ? `${splitsFirst(p)} owes you` : `You owe ${splitsFirst(p)}`}</span><span class="b tn">${money(Math.abs(v))}</span></button>${splitsPayBtn(p)}</div>`).join('')}
      ${even.length ? `<p class="s even">${even.join(' and ')} ${even.length > 1 ? 'are' : 'is'} settled up</p>` : ''}</section>`; }).join('')}
  <div class="tot tn">${[['Owed to you', splitsOwed], ['You owe', splitsOwe], ['Net, you get back', splitsNet]].map(([k, v]) => `<p class="fx bt"><span>${k}</span><b>${money(v)}</b></p>`).join('')}</div>`;

/* ---------- nothing yet ---------- */
const splitsBig = () => spentRows.filter(p => ['DMart', 'Domino\'s', 'Zomato'].includes(p.name)).sort((a, b) => b.day - a.day).slice(0, 4);
screen('splits-empty', {
  title: 'Splits, empty', group: 'Splits', tab: 'Splits',
  alts: [
    { name: 'Plain start', note: 'Says what Splits does and offers the two ways in.', cls: 'fixed',
      html: () => `${splitsHead()}<div class="grow"><p class="say xl">No splits yet.</p><p class="p mt16" style="font-size:16px">Split a bill with friends and see who owes what here.</p>
        <div class="mt24">${ui.row({ tile: ui.tile({ icon: 'split' }), title: 'Split a bill', sub: 'From a payment, or type an amount', chevron: 1, go: 'split-payment' })}${ui.row({ tile: ui.tile({ icon: 'users' }), title: 'New group', sub: 'Trips, flats, anything you share', chevron: 1, go: 'group-new' })}${ui.row({ tile: ui.tile({ icon: 'gift' }), title: 'Invite friends', sub: 'You both get 30 days of Premium', chevron: 1, go: 'invite-friends' })}</div></div>` },
    { name: 'A shared bill', note: 'Shows a split on silk, so you see what you get.', cls: 'fixed',
      css: `.ask { flex: 1; min-height: 0; } .rows div { display: flex; justify-content: space-between; min-height: 40px; align-items: center; border-top: 1px solid var(--ask-line); }`,
      html: () => `${splitsHead()}<div class="col" style="flex:1;margin-top:16px">${ui.ask('~Food', `<h2 class="say xl" style="margin-top:40px">One pays. Everyone knows.</h2><div class="grow rows tn"><p class="s" style="margin-bottom:8px">For example, dinner for 4 at ${money(440000)}</p>${['You paid', 'Riya owes you', 'Dev owes you', 'Meera owes you'].map((t, i) => `<div><span>${t}</span><b class="b">${money(i ? 110000 : 440000)}</b></div>`).join('')}</div><div class="mt24">${ui.btn('Split a bill', { kind: 'full', wide: 1, go: 'split-payment' })}</div>`)}</div>
        <button class="go mt8" style="align-self:center" data-go="group-new">Make a group first</button>` },
    { name: 'Open book', note: 'An empty ledger with your recent bills ready to enter.',
      css: `.blank { display: grid; grid-template-columns: 1fr 90px; min-height: 44px; border-bottom: 1px solid var(--line); align-items: center; font-size: 15px; color: var(--faint); } .blank span + span { text-align: right; } .hd { color: var(--soft); border-color: var(--ink); font-size: 13px; }`,
      html: () => `${splitsHead()}<div class="mt16"><div class="blank hd"><span>Who owes you</span><span>Amount</span></div>${[1, 2, 3].map(() => `<div class="blank"><span>No one yet</span><span>${money(0)}</span></div>`).join('')}</div>
        ${ui.sec('Bills you could split', { label: 'All', go: 'split-payment' })}${splitsBig().map(p => ui.row({ tile: ui.tile(p), title: p.name, sub: `${p.day} Dec`, end: money(p.amount), after: '', go: 'split-who' })).join('')}
        <div class="fx g8 mt24">${ui.btn('Split a bill', { kind: 'full', flex: 1, go: 'split-payment' })}${ui.btn('New group', { flex: 1, go: 'group-new' })}</div>` },
    { name: 'This one?', note: 'Offers one recent bill at a time, so the first split is one tap.', cls: 'fixed',
      html: () => `${splitsHead()}<div style="margin:auto 0;text-align:center"><p class="soft">Did you pay for others?</p><div class="mt24" data-spot></div></div>
        <div class="col g8">${ui.btn('Split this bill', { kind: 'full', wide: 1, go: 'split-who' })}<div class="fx g8">${ui.btn('Another bill', { flex: 1, cls: 'nx' })}${ui.btn('New group', { flex: 1, go: 'group-new' })}</div></div>`,
      mount(el) { const list = splitsBig(); let i = 0; const spot = el.querySelector('[data-spot]');
        const paint = () => { const p = list[i % list.length]; spot.innerHTML = `${ui.tile(p, 'lg').replace('class="tile', 'style="margin:auto" class="tile')}<p class="num mt24" style="font-size:72px">${money(p.amount)}</p><p class="mt12" style="font-size:20px">${p.name}</p><p class="p mt4">${p.day} Dec, ${p.time}</p>`; };
        el.querySelector('.nx').onclick = () => { i++; paint(); }; paint(); } },
  ],
});

/* ---------- sign-in ---------- */
screen('splits-signin', {
  title: 'Splits, signed out', group: 'Splits', tab: 'Splits',
  alts: [
    { name: 'Why', note: 'Three plain reasons, one button.', cls: 'fixed',
      html: () => `${ui.top('Splits', { root: true })}<div class="grow"><p class="say xl">Sign in to split.</p><p class="p mt16" style="font-size:16px">Friends need to know it is you. Everything else in Fincy keeps working without this.</p>
        <div class="mt24">${[['users', 'Friends see the same balance as you'], ['phone', 'Your number is how they find you'], ['lock', 'Your bank messages are never shared']].map(([i, t]) => `<div class="fx g16" style="min-height:56px;border-top:1px solid var(--line)">${ui.icon(i)}<span>${t}</span></div>`).join('')}</div>
        <div class="mt16">${ui.btn('Sign in', { kind: 'full', wide: 1, go: 'signin' })}</div></div>` },
    { name: 'Friends waiting', note: 'One silk card with the people you would split with.', cls: 'fixed',
      css: `.ask { flex: 1; min-height: 0; justify-content: flex-end; } .ask .faces .tile { width: 56px; height: 56px; font-size: 20px; box-shadow: none !important; margin-left: -10px; background: var(--ask); color: var(--ask-ink); border: 2px solid var(--ask-ink); } .ask .faces .tile:first-child { margin: 0; }`,
      html: () => `${ui.top('Splits', { root: true })}<div class="col" style="flex:1;margin-top:16px">${ui.ask('Linked', `${ui.faces(['riya', 'karan', 'neha', 'dev'])}<h2 class="say xl mt24">Splits need your number</h2><p class="p mt12">So a split you save shows up for your friends too.</p><div class="mt24">${ui.btn('Sign in', { kind: 'full', wide: 1, go: 'signin' })}</div>`)}</div>
        <button class="go mt8" style="align-self:center" data-go="home">Not now</button>` },
    { name: 'What changes', note: 'Lists what works signed out and what needs an account.',
      css: `.g { display: grid; grid-template-columns: 1fr 72px 72px; min-height: 50px; align-items: center; border-bottom: 1px solid var(--line); font-size: 15px; } .g > :nth-child(n+2) { display: grid; justify-items: center; color: var(--soft); } .g b { color: var(--ink); } .hd { min-height: 36px; border-color: var(--ink); font-size: 13px; } .hd span { color: var(--soft); }`,
      html: () => `${ui.top('Splits', { root: true })}<p class="say m mt16">Splitting is the one thing that needs an account.</p>
        <div class="mt24"><div class="g hd"><span>What you can do</span><span>Now</span><span>Signed in</span></div>${[['Read bank messages', 1], ['See where money goes', 1], ['Set budgets', 1], ['Split a bill', 0], ['Make groups', 0], ['See who owes what', 0], ['Settle up', 0]].map(([t, now]) => `<div class="g"><span>${t}</span><span>${now ? `<b>${ui.icon('check', 1)}</b>` : 'No'}</span><span><b>${ui.icon('check', 1)}</b></span></div>`).join('')}</div>
        <div class="mt24">${ui.btn('Sign in', { kind: 'full', wide: 1, go: 'signin' })}</div>` },
    { name: 'Right here', note: 'Type your number on this page and carry on to the code.', cls: 'fixed',
      html: () => `${ui.top('Splits', { root: true })}<div style="margin:auto 0"><p class="say xl">What is your number?</p><p class="p mt12" style="font-size:16px">Sign in once to split bills with friends.</p><div class="mt36">${ui.field('Mobile number, 10 digits', { mode: 'numeric', hint: '98765 43210', type: 'tel' })}</div></div>
        ${ui.btn('Get OTP', { kind: 'full', wide: 1, go: 'otp' })}<button class="go mt8" style="align-self:center" data-go="signin">Other ways to sign in</button>` },
  ],
});

/* ---------- one group ---------- */
const splitsGear = () => ui.ib('gear', 'Group settings', { go: 'group-settings' });
const splitsMembers = g => g.people.map(id => ({ id, net: g.bal[id] }));
const splitsSettleBtn = (g, o) => { const owing = splitsMembers(g).filter(m => m.net).sort((a, b) => a.net - b.net)[0];
  return owing ? splitsWith(ui.btn('Settle up', { go: 'settle', ...o }), `data-who="${owing.id}"`) : ui.btn('Settle up', { say: 'Everyone here is settled up', ...o }); };
const splitsBalRow = m => splitsWith(ui.row({ tile: ui.face(m.id), title: PEOPLE[m.id].name, sub: m.net > 0 ? 'owes you' : m.net < 0 ? 'you owe' : splitsPending[m.id] ? 'Not on Fincy yet' : 'settled up', end: m.net ? money(m.net) : '—', go: 'person' }), `data-who="${m.id}"`);
const splitsCap = g => (g.net > 0 ? 'You get back' : g.net < 0 ? 'You owe' : 'Settled up');
screen('group', {
  title: 'Group', group: 'Splits', from: 'splits',
  alts: [
    { name: 'Balances first', note: 'Your figure, who it is with, then every split.',
      html: () => { const g = splitsG(); return `${ui.top(g.name, { actions: splitsGear() })}<p class="soft mt16">${splitsCap(g)}</p><p class="mt8">${ui.num(g.net, 'n74')}</p>
        <div class="mt16">${splitsMembers(g).map(splitsBalRow).join('')}</div>${ui.sec('Splits', `${money(splitsTotal(g))} in all`)}${g.items.map(splitsItemRow).join('')}
        ${ui.foot(`<div class="fx g8">${ui.btn('Add a split', { kind: 'full', flex: 1, go: 'split-payment' })}${splitsSettleBtn(g, { flex: 1 })}</div>`)}`; } },
    { name: 'Cover', note: 'The group gets a silk cover; splits read like a diary.',
      css: `.cv { margin: 0 -12px; height: 300px; border-radius: var(--r-card); overflow: hidden; position: relative; color: #140a04; } .cv > div { position: absolute; inset: 0; padding: 0 20px 20px; display: flex; flex-direction: column; justify-content: flex-end; } .cv .faces .tile { background: #140a04; color: var(--dye2); box-shadow: none !important; margin-left: -6px; border: 1.5px solid #140a0400; } .cv .faces .tile:first-child { margin: 0; }
        .day { display: grid; grid-template-columns: 40px 1fr; gap: 12px; padding: 18px 0; border-bottom: 1px solid var(--line); width: 100%; }`,
      html: () => { const g = splitsG(); return `${ui.top('', { actions: splitsGear() })}<div class="cv" style="${ui.dye(g.silk)}background:var(--dye2)">${ui.silk(g.silk)}<div>${ui.faces(g.people)}<h2 class="say xl mt16" style="font-weight:var(--num-w)">${g.name}</h2><p class="mt8" style="font-size:17px">${g.net ? `${splitsCap(g)} ${money(g.net)}` : 'Everyone is settled up'}</p></div></div>
        <div class="fx g8 mt16">${splitsSettleBtn(g, { flex: 1 })}${ui.btn('Balances', { flex: 1, go: 'splits-overview' })}</div>
        <div class="mt8">${g.items.map(s => `<button class="day" data-go="split-detail"><span><span class="num n32">${s.day}</span><br><span class="s">Dec</span></span><span class="f1"><b class="b">${s.title}</b><br><span class="s">${splitsBy(s)} ${money(s.total)}</span><br><span class="tn" style="font-size:15px">${splitsMyLine(s)}</span></span></button>`).join('')}</div>
        ${ui.foot(ui.btn('Add a split', { kind: 'full', wide: 1, go: 'split-payment' }))}`; } },
    { name: 'Ledger', note: 'Splits and balances as two ruled tables, totals included.',
      css: `.g { display: grid; grid-template-columns: 30px 1fr 76px 76px; gap: 8px; align-items: center; width: 100%; min-height: 56px; border-bottom: 1px solid var(--line); font-size: 15px; } .g > :nth-child(n+3) { text-align: right; } .hd { min-height: 32px; font-size: 13px; color: var(--soft); border-color: var(--ink); } .tot { border-top: 1px solid var(--ink); margin-top: -1px; border-bottom: 3px double var(--ink); min-height: 44px; font-weight: 500; }
        .m { display: grid; grid-template-columns: 64px 1fr 76px; gap: 10px; align-items: center; width: 100%; min-height: 46px; border-bottom: 1px solid var(--line); font-size: 15px; } .m > :last-child { text-align: right; }`,
      html: () => { const g = splitsG(), top = Math.max(1, ...splitsMembers(g).map(m => Math.abs(m.net)));
        return `${ui.top(g.name, { actions: splitsGear() })}<div class="fx bt mt12" style="align-items:flex-end"><div><p class="s">${splitsCap(g)}</p><p class="mt8">${ui.num(g.net, 'n44')}</p></div><p class="s end">${g.items.length} ${g.items.length === 1 ? 'split' : 'splits'}<br>${g.people.length + 1} people</p></div>
        <div class="mt24"><div class="g hd"><span>Dec</span><span>Split</span><span>Total</span><span>Yours</span></div>${g.items.map(s => `<button class="g tn" data-go="split-detail"><span class="soft">${s.day}</span><span><b class="b">${s.title}</b><br><span class="s">${splitsBy(s)}</span></span><span>${money(s.total)}</span><span>${money(s.share)}</span></button>`).join('')}<div class="g tot tn"><span></span><span>Total</span><span>${money(splitsTotal(g))}</span><span>${money(splitsMine(g))}</span></div></div>
        ${ui.sec('Balances', 'with you')}${splitsMembers(g).map(m => `<button class="m tn" data-go="person" data-who="${m.id}"><span class="b">${splitsFirst(m.id)}</span>${m.net ? ui.meter(Math.abs(m.net) / top) : '<span class="s">settled up</span>'}<span>${m.net ? splitsSigned(m.net) : money(0)}</span></button>`).join('')}
        ${ui.foot(`<div class="fx g8">${ui.btn('Add a split', { kind: 'full', flex: 1, go: 'split-payment' })}${splitsSettleBtn(g, { flex: 1 })}</div>`)}`; } },
    { name: 'Settle round', note: 'Clears the group one person at a time; splits sit behind a tab.', cls: 'fixed',
      css: `.st { flex: 1; min-height: 0; display: flex; flex-direction: column; } .big { margin: auto 0; text-align: center; } .who { display: flex; justify-content: center; gap: 12px; margin-bottom: 8px; } .who button { min-width: 72px; min-height: 76px; display: grid; justify-items: center; align-content: center; gap: 6px; font-size: 13px; color: var(--soft); border-radius: var(--r-tile); } .who [aria-pressed=true] { color: var(--ink); font-weight: 500; background: var(--press); }`,
      html: () => { const g = splitsG(), ms = [...splitsMembers(g)].sort((a, b) => Math.abs(b.net) - Math.abs(a.net));
        return `${ui.top(g.name, { actions: splitsGear() })}<div class="mt8">${ui.tabs([{ label: 'Settle', show: 'a' }, { label: `Splits, ${g.items.length}`, show: 'b' }])}</div>
        <div class="st" data-panel="a">${ms.map((m, i) => `<div class="big" data-p="${m.id}" ${i ? 'hidden' : ''}>${ui.face(m.id, 'lg').replace('class="tile', 'style="margin:auto" class="tile')}<p class="mt16" style="font-size:20px">${m.net > 0 ? `${splitsFirst(m.id)} owes you` : m.net < 0 ? `You owe ${splitsFirst(m.id)}` : `You and ${splitsFirst(m.id)}`}</p><p class="num mt12" style="font-size:76px">${m.net ? money(m.net) : 'Even'}</p>
          <div class="mt24">${m.net ? splitsWith(ui.btn(m.net > 0 ? `Record ${splitsFirst(m.id)}'s payment` : `Pay ${splitsFirst(m.id)}`, { go: 'settle' }), `data-who="${m.id}"`) : ui.btn('See history', { go: 'person' }).replace('<button', `<button data-who="${m.id}"`)}</div></div>`).join('')}
          <div class="who">${ms.map((m, i) => `<button aria-pressed="${!i}" data-one="who" data-m="${m.id}">${ui.face(m.id)}${splitsFirst(m.id)}</button>`).join('')}</div></div>
        <div class="st" data-panel="b" hidden><div class="mt16">${g.items.map(splitsItemRow).join('')}</div></div>
        <div style="margin-top:12px">${ui.btn('Add a split', { kind: 'full', wide: 1, go: 'split-payment' })}</div>`; },
      mount(el) { el.querySelectorAll('[data-m]').forEach(b => b.addEventListener('click', () => el.querySelectorAll('[data-p]').forEach(p => { p.hidden = p.dataset.p !== b.dataset.m; }))); } },
    { name: 'Day by day', note: 'Splits and paybacks by day, with search and filters, under the group\'s cover.',
      css: `.cv { margin: 0 -12px; height: 236px; border-radius: var(--r-card); overflow: hidden; position: relative; } .cv canvas.silk { position: absolute; inset: 0; } .cv > .onsilk, .cv > .onphoto { position: absolute; inset: 0; padding: 0 20px 18px; display: flex; flex-direction: column; justify-content: flex-end; } .onsilk { color: #140a04; }
        .cv .faces .tile { box-shadow: none !important; margin-left: -6px; } .cv .faces .tile:first-child { margin: 0; } .onsilk .faces .tile { background: #140a04; color: var(--dye2); } .onphoto .faces .tile { background: var(--ink); color: var(--page); }
        .cv h2 { font-weight: var(--num-w); display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2; overflow: hidden; overflow-wrap: anywhere; }`,
      html: () => { const g = splitsG(); return `${ui.top('', { actions: splitsGear() })}<div class="cv" style="${splitsArtStyle(g.id)}">${splitsArt(g.id)}<div class="${splitsArtWords(g.id)}">${ui.faces(g.people)}<h2 class="say xl mt12">${esc(g.name)}</h2><p class="mt8" style="font-size:17px">${g.net ? `${splitsCap(g)} ${money(g.net)}` : 'Everyone is settled up'}</p></div></div>
        <div class="fx g8 mt12">${splitsSettleBtn(g, { flex: 1 })}${ui.btn('Balances', { flex: 1, go: 'splits-overview' })}</div>
        <div class="df mt12">${ui.find('Title, person or amount')}<div class="x mt8" data-bar></div><div data-menu></div><div data-days></div></div>
        ${ui.foot(ui.btn('Add a split', { kind: 'full', wide: 1, go: 'split-payment' }))}`; },
      mount(el) { const id = splitsG().id; if (splitsFind.id !== id) splitsFind = splitsFindFresh(id); splitsDiary(el); } },
  ],
});

/* day by day, added to the group page. Older splits that are already paid back, so balances stay as they are. */
const splitsOld = {
  goa: { items: [{ title: 'Train tickets', day: 2, total: 360000, by: 'You', share: 90000 }, { title: 'Hostel advance', day: 3, total: 400000, by: 'Riya Shah', share: 100000 }, { title: 'Scooter rental', day: 19, total: 120000, by: 'Dev Patel', share: 30000 }],
    paid: [['riya', 5, -10000], ['dev', 22, 60000], ['meera', 4, 90000]] },
  flat: { items: [{ title: 'Cook, November', day: 1, total: 600000, by: 'Neha Jain', share: 200000 }, { title: 'Broadband', day: 2, total: 150000, by: 'You', share: 50000 }, { title: 'Gas cylinder and pipe', day: 16, total: 111000, by: 'Karan Mehta', share: 37000 }],
    paid: [['neha', 7, -150000], ['karan', 17, 13000]] },
  office: { items: [{ title: 'Chai and samosa', day: 18, total: 36000, by: 'You', share: 12000 }, { title: 'Birthday cake', day: 22, total: 90000, by: 'Sana Ali', share: 30000 }],
    paid: [['dev', 19, 12000], ['sana', 19, 12000], ['sana', 23, -30000]] },
};
/** What is still open on a split: positive is owed to you. */
const splitsOpen = { dinner: 110000, cab: -48000, power: 64000, veg: 41000 };
/** Splits and paybacks of a group, newest first. who: the payer's id, or 'me'. */
function splitsFeed(id) {
  const idOf = name => Object.keys(PEOPLE).find(p => PEOPLE[p].name === name) || 'me';
  const splits = [...splitsGroups[id].items, ...(splitsOld[id]?.items || [])].map(s => ({ kind: 'split', day: s.day, title: s.title, total: s.total, share: s.share, by: s.by, who: idOf(s.by), open: splitsOpen[s.id] || 0 }));
  const paid = [...(splitsOld[id]?.paid || []), ...(splitsOld[id] ? splitsGroups[id].people : []).flatMap(p => (splitsHistory[p] || []).filter(h => h.settle && splitsPaidIn(id, p, h)).map(h => [p, parseInt(h.d), -h.amt]))]
    .map(([p, day, v]) => ({ kind: 'paid', day, total: Math.abs(v), who: v > 0 ? p : 'me', title: v > 0 ? `${splitsFirst(p)} paid you` : `You paid ${splitsFirst(p)}` }));
  return [...splits, ...paid].sort((a, b) => b.day - a.day || (a.kind === 'paid' ? -1 : 1));
}
/** Keeps out what paid for something else: Riya's payment of 9 Dec was for bills outside any group, and Dev, who is in two groups, paid for lunch before the trip. */
const splitsPaidIn = (id, p, h) => (p === 'riya' ? parseInt(h.d) >= 18 : p !== 'dev' || (id === 'office' ? parseInt(h.d) < 18 : parseInt(h.d) >= 18));
let splitsFind = {};
const splitsFindFresh = id => ({ id, q: '', who: '', when: 'any', day: TODAY, open: false, menu: '' });
// Filters are kept while you look at one split and come back; opening a group again starts clean.
document.addEventListener('click', e => { if (e.target.closest('[data-g]')) splitsFind = {}; }, true);
addEventListener('message', ({ data }) => { if (data?.to === 'phone') splitsFind = {}; });
const splitsFeedRow = x => (x.kind === 'paid' ? ui.row({ tile: ui.tile({ icon: x.who === 'me' ? 'send' : 'income' }), title: x.title, sub: 'Payment', end: money(x.total), endSub: 'paid back', go: 'settlement' })
  : ui.row({ tile: ui.tile({ icon: 'note' }), title: x.title, sub: `${x.who === 'me' ? 'You' : splitsFirst(x.who)} paid ${money(x.total)}`, end: money(Math.abs(x.open) || x.share), endSub: x.open > 0 ? 'to get back' : x.open < 0 ? 'you owe' : 'settled', go: 'split-detail' }));
function splitsDiary(el) {
  const g = splitsG(), f = splitsFind, all = splitsFeed(g.id), $ = s => el.querySelector(s);
  const names = ['me', ...g.people], call = p => (p === 'me' ? 'You' : splitsFirst(p)), whenName = () => (f.when === 'day' ? dateSpan(f.day, f.to) : f.when === 'any' ? 'Date' : PICK_WHEN.find(w => w[0] === f.when)[1]);
  const fits = x => (!f.q || `${x.title} ${x.total / 100} ${pickDay(x.day)} ${x.kind === 'split' ? x.by : ''}`.toLowerCase().includes(f.q)) && (!f.who || x.who === f.who) && (!f.open || x.open) && (f.when === 'any' || (f.when === 'week' ? x.day > TODAY - 7 : (f.when === 'today' ? x.day === TODAY : x.day >= f.day && x.day <= (f.to ?? f.day))));
  const used = () => f.q || f.who || f.open || f.when !== 'any';
  const bar = () => {
    const chip = (k, label, on) => `<button class="chip" data-f="${k}" aria-pressed="${!!on}" aria-expanded="${f.menu === k}">${label}${icon(f.menu === k ? 'up' : 'down', 1)}</button>`;
    $('[data-bar]').innerHTML = chip('who', f.who ? `${call(f.who)} paid` : 'Who paid', f.who) + chip('when', whenName(), f.when !== 'any') + `<button class="chip" data-f="open" aria-pressed="${f.open}">Unsettled</button>` + (used() ? '<button class="chip" data-f="clear">Clear</button>' : '');
    const c = (attr, k, label, on) => `<button class="chip" data-${attr}="${k}" aria-pressed="${on}"><em></em>${label}</button>`;
    $('[data-menu]').innerHTML = f.menu === 'who' ? `<div class="chips mt12 pko">${[['', 'Anyone'], ...names.map(p => [p, call(p)])].map(([k, t]) => c('who', k, t, f.who === k)).join('')}</div>`
      : f.menu === 'when' ? `<div class="mt12 pko"><div class="chips">${PICK_WHEN.map(([k, t]) => c('when', k, t, f.when === k)).join('')}</div></div>` : '';
  };
  const list = () => {
    const now = all.filter(fits), days = [...new Set(now.map(x => x.day))];
    $('[data-days]').innerHTML = days.map(d => { const here = now.filter(x => x.day === d), bills = here.filter(x => x.kind === 'split');
      return `${ui.sec(pickDay(d), bills.length ? money(add(bills.map(x => ({ amount: x.total })))) : `${money(add(here.map(x => ({ amount: x.total }))))} paid back`)}${here.map(splitsFeedRow).join('')}`; }).join('')
      || (all.length ? `<div class="mid" style="padding:40px 0"><p class="say m">No matches</p><p class="p mt8">${f.open && !all.some(x => x.open) ? 'Nothing is unsettled in this group.' : 'Try another search or clear the filters.'}</p><button class="btn line mt16" data-f="clear">Clear filters</button></div>`
        : '<div class="mid" style="padding:40px 0"><p class="say m">No splits yet</p><p class="p mt8">The first one you add shows up here.</p></div>');
  };
  const input = $('input[type=search]'); input.value = f.q;
  input.addEventListener('input', e => { e.stopPropagation(); f.q = input.value.trim().toLowerCase(); bar(); list(); });
  $('.df').addEventListener('click', e => {
    const b = e.target.closest('button'); if (!b) return; const d = b.dataset;
    if (d.f === 'clear') { Object.assign(f, splitsFindFresh(g.id)); input.value = ''; }
    else if (d.f === 'open') { f.open = !f.open; f.menu = ''; } else if (d.f) f.menu = f.menu === d.f ? '' : d.f;
    else if (d.who != null) { f.who = d.who; f.menu = ''; } else if (d.when === 'day') { e.stopPropagation(); return pickDate({ from: f.day, to: f.to, range: true }, (a, z) => { Object.assign(f, { when: 'day', day: a, to: z, menu: '' }); bar(); list(); }); }
    else if (d.when) { f.when = d.when; f.menu = ''; }
    else return;
    e.stopPropagation(); bar(); list();
  });
  bar(); list();
}

/* ---------- group settings ---------- */
const splitsRemove = (g, id) => (g.bal[id] ? { say: `${splitsFirst(id)} has an unsettled balance. Settle up first.` } : { open: 'dlg-remove-person' });
const splitsMemberRow = (g, id) => `<div class="fx g12" style="min-height:64px">${ui.face(id)}<span class="f1"><b class="b">${PEOPLE[id].name}</b><br><span class="s">${splitsPending[id] ? 'Not on Fincy yet' : g.bal[id] ? `${g.bal[id] > 0 ? 'owes you' : 'you owe'} ${money(g.bal[id])}` : 'settled up'}</span></span>${ui.ib('close', `Remove ${splitsFirst(id)}`, splitsRemove(g, id))}</div>`;
const splitsYouRow = () => `<div class="fx g12" style="min-height:64px">${ui.tile({ name: ME.name }, 'face ink')}<span class="f1"><b class="b">You</b><br><span class="s">${ME.phone}</span></span></div>`;
const splitsLeave = () => `${ui.btn('Leave group', { wide: 1, open: 'dlg-leave-group' })}${ui.btn('Delete group', { kind: 'bad', wide: 1, open: 'dlg-delete-group', cls: 'mt8' })}`;
/** Simplify debts preview, from the group's own balances. */
const splitsSimplified = g => {
  const owe = Object.entries(g.bal).filter(([, v]) => v > 0), pay = Object.entries(g.bal).filter(([, v]) => v < 0);
  return owe.length && pay.length ? `On: ${splitsFirst(owe[0][0])} pays you ${money(g.net)} and ${splitsFirst(pay[0][0])} ${money(-pay[0][1])}. You pay nothing.` : 'On: fewer payments clear the same balances.';
};
const splitsSimplify = g => `<div class="fx g16" style="min-height:76px"><span class="f1"><b class="b">Simplify debts</b><br><span class="s" data-simp>Off: each person pays back whoever paid.</span></span>${ui.toggle(false, 'Simplify debts', {}).replace('<button', '<button data-sw')}</div>`;
/** Every "Change photo" on group settings opens the file chooser. */
function splitsPhotoMount(el, ctx) {
  for (const b of el.querySelectorAll('[data-photo]')) b.onclick = () => { const id = splitsG().id; choosePhotos(([url]) => { GROUP_PHOTOS[id] = url; ctx.say('Photo changed'); }); };
}
const splitsSimpMount = (el, ctx) => { splitsPhotoMount(el, ctx); splitsSimpWire(el); };
const splitsSimpWire = el => el.querySelector('[data-sw]')?.addEventListener('click', e => setTimeout(() => { el.querySelector('[data-simp]').innerHTML = e.target.closest('[data-sw]').getAttribute('aria-checked') === 'true' ? splitsSimplified(splitsG()) : 'Off: each person pays back whoever paid.'; }));
screen('group-settings', {
  title: 'Group settings', group: 'Splits', from: 'group',
  alts: [
    { name: 'One list', note: 'Name, people and the exits, top to bottom.',
      html: () => { const g = splitsG(); return `${ui.top('Group settings', { actions: ui.btn('Save', { kind: 'text', go: 'group', say: 'Group saved' }) })}
        <div class="fx g16 mt16">${ui.tile({ icon: g.icon }, 'lg')}<div><button class="go" data-photo>Change photo</button></div></div><div class="mt16">${ui.field('Group name', { value: g.name })}</div>
        ${ui.sec('Members', { label: 'Add people', go: 'add-person' })}${splitsYouRow()}${g.people.map(id => splitsMemberRow(g, id)).join('')}
        <div style="border-block:1px solid var(--line);margin-top:8px">${splitsSimplify(g)}</div><div class="mt24">${splitsLeave()}</div>`; }, mount: splitsSimpMount },
    { name: 'Cover and faces', note: 'The photo leads; members are faces you can tap to remove.',
      css: `.cv { margin: 8px -12px 0; height: 224px; border-radius: var(--r-card); overflow: hidden; position: relative; } .cv canvas.silk { position: absolute; inset: 0; } .cv > .acts { position: absolute; inset: auto 14px 14px; display: flex; gap: 8px; } .cv .onsilk .btn { background: #140a04; border-color: #140a04; color: var(--dye2); } .cv .onphoto .btn { background: color-mix(in srgb, var(--page) 55%, transparent); }
        .fc { display: grid; grid-template-columns: repeat(4, 1fr); gap: 4px; } .fc button { display: grid; justify-items: center; align-content: start; gap: 8px; min-height: 104px; padding-top: 8px; font-size: 13px; text-align: center; } .fc .x1 { position: relative; } .fc .x1 i { position: absolute; right: -4px; top: -2px; width: 22px; height: 22px; border-radius: 50%; background: var(--ink); color: var(--page); display: grid; place-items: center; } .fc .x1 i svg { width: 12px; height: 12px; stroke-width: 2.4; } .fc .add { width: 72px; height: 72px; border-radius: 50%; border: 1px dashed var(--soft); display: grid; place-items: center; }`,
      html: () => { const g = splitsG(); return `${ui.top('Group settings', { actions: ui.btn('Save', { kind: 'text', go: 'group', say: 'Group saved' }) })}
        <div class="cv" style="${splitsArtStyle(g.id)}">${splitsArt(g.id)}<div class="acts"><span class="${splitsArtWords(g.id)} fx g8">${ui.btn(GROUP_PHOTOS[g.id] ? 'Change photo' : 'Add a photo', { small: 1, icon: 'camera', cls: 'ph1' })}${GROUP_PHOTOS[g.id] ? ui.btn('Remove', { small: 1, cls: 'ph0' }) : ''}</span></div></div>
        <div class="mt24">${ui.field('Group name', { value: g.name })}</div>${ui.sec('Members', `${g.people.length + 1}`)}
        <div class="fc mt8">${g.people.map(id => `<button aria-label="Remove ${splitsFirst(id)}"${ui.to(splitsRemove(g, id))}><span class="x1">${ui.face(id, 'lg')}<i>${ui.icon('close')}</i></span>${splitsFirst(id)}</button>`).join('')}<button data-go="add-person"><span class="add">${ui.icon('plus')}</span>Add</button></div>
        <div style="border-block:1px solid var(--line);margin-top:8px">${splitsSimplify(g)}</div><div class="mt24">${splitsLeave()}</div>`; },
      mount(el, ctx) { splitsSimpWire(el); const id = splitsG().id, redraw = () => ctx.go('group-settings');
        el.querySelector('.ph1').onclick = () => choosePhotos(([url]) => { GROUP_PHOTOS[id] = url; redraw(); });
        const off = el.querySelector('.ph0'); if (off) off.onclick = () => { delete GROUP_PHOTOS[id]; redraw(); }; } },
    { name: 'Register', note: 'Members with their balances in a table, settings as ruled lines.',
      css: `.g { display: grid; grid-template-columns: 1fr 84px 44px; gap: 8px; align-items: center; min-height: 50px; border-bottom: 1px solid var(--line); font-size: 15px; } .g > :nth-child(2) { text-align: right; } .hd { min-height: 32px; font-size: 13px; color: var(--soft); border-color: var(--ink); } .ln { display: flex; justify-content: space-between; align-items: center; width: 100%; min-height: 52px; border-bottom: 1px solid var(--line); gap: 16px; font-size: 15px; } .ln input { flex: 1; min-width: 0; text-align: right; font-weight: 500; height: 44px; }`,
      html: () => { const g = splitsG(); return `${ui.top('Group settings', { actions: ui.btn('Save', { kind: 'text', go: 'group', say: 'Group saved' }) })}
        <div class="mt12" style="border-top:1px solid var(--ink)"><label class="ln"><span class="soft">Group name</span><input value="${g.name}" aria-label="Group name"></label><button class="ln" data-photo><span class="soft">Group photo</span><span class="b">Add photo</span></button><button class="ln" data-go="group"><span class="soft">Spent together</span><span class="b tn">${money(splitsTotal(g))}</span></button></div>
        ${ui.sec('Members', { label: 'Add people', go: 'add-person' })}<div class="g hd"><span>Name</span><span>Balance</span><span></span></div><div class="g"><span class="b">You</span><span class="tn">${g.net ? splitsSigned(g.net) : 'settled'}</span><span></span></div>
        ${g.people.map(id => `<div class="g"><span class="b">${PEOPLE[id].name}</span><span class="tn ${g.bal[id] ? '' : 'soft'}">${g.bal[id] ? splitsSigned(g.bal[id]) : 'settled'}</span>${ui.ib('close', `Remove ${splitsFirst(id)}`, splitsRemove(g, id))}</div>`).join('')}
        <div style="border-bottom:1px solid var(--line)">${splitsSimplify(g)}</div>
        <div style="margin-top:24px">${splitsLeave()}</div>`; }, mount: splitsSimpMount },
    { name: 'One job', note: 'People, group and leaving each get their own tab.',
      html: () => { const g = splitsG(); return `${ui.top(g.name)}<div class="mt8">${ui.tabs([{ label: 'People', show: 'p' }, { label: 'Group', show: 'g' }, { label: 'Leave', show: 'l' }])}</div>
        ${ui.panel('p', `<div class="mt16">${splitsYouRow()}${g.people.map(id => splitsMemberRow(g, id)).join('')}</div><div class="mt16">${ui.btn('Add people', { kind: 'full', wide: 1, go: 'add-person', icon: 'plus' })}</div>`, true)}
        ${ui.panel('g', `<div class="mid mt36">${ui.tile({ icon: g.icon }, 'lg').replace('class="tile', 'style="margin:auto" class="tile')}<button class="go mt8" data-photo>Change photo</button></div><div class="mt24">${ui.field('Group name', { value: g.name })}</div><div class="mt16">${splitsSimplify(g)}</div><div class="mt16">${ui.btn('Save group', { kind: 'full', wide: 1, go: 'group', say: 'Group saved' })}</div>`)}
        ${ui.panel('l', `<p class="say m mt36">${g.net ? `Settle up before you leave ${g.name}.` : `Leaving ${g.name}?`}</p><p class="p mt12">A group can be left or deleted only when the balances are clear.</p><div class="mt36">${splitsLeave()}</div>`)}`; }, mount: splitsSimpMount },
  ],
});

/* ---------- new group ---------- */
const splitsNewPeople = ['riya', 'karan', 'neha', 'dev', 'meera', 'sana'];
const splitsPickRow = (id, on) => `<button class="row" data-pk="${id}" aria-pressed="${!!on}">${ui.face(id)}<span class="mm"><b>${PEOPLE[id].name}</b><small>${splitsPending[id] ? 'Invite' : 'On Fincy'}</small></span><span class="ck" aria-hidden="true" aria-checked="${!!on}">${ui.icon('check')}</span></button>`;
const splitsMore = () => `<div class="fx g8">${ui.btn('Contacts', { flex: 1, small: 1, open: 'contact-pick', icon: 'users' })}${ui.btn('Number', { flex: 1, small: 1, open: 'add-person', icon: 'phone' })}</div>`;
/** Keeps ticks, the button's words and an optional preview in step with what is picked. */
function splitsPicking(el, after) {
  const host = el.parentElement, make = host.querySelector('[data-make]');
  const paint = () => {
    const on = [...el.querySelectorAll('[data-pk][aria-pressed=true]')].map(b => b.dataset.pk), inv = on.filter(id => splitsPending[id]).length;
    el.querySelectorAll('[data-pk] .ck').forEach(c => c.setAttribute('aria-checked', c.parentElement.getAttribute('aria-pressed')));
    el.querySelectorAll('[data-count]').forEach(c => { c.textContent = on.length ? `${on.length} picked` : 'None picked'; });
    if (make) make.textContent = inv ? `Create and invite ${inv}` : 'Create group';
    after?.(on);
  };
  el.querySelectorAll('[data-pk]').forEach(b => b.addEventListener('click', () => setTimeout(paint)));
  paint();
}
/** The faces to tick, shared by the two cover options. */
const splitsWho4 = `.ppl { display: grid; grid-template-columns: repeat(4, 1fr); gap: 6px; } .ppl button { display: grid; justify-items: center; gap: 6px; padding: 10px 0; font-size: 13px; color: var(--soft); border-radius: var(--r-tile); } .ppl [aria-pressed=true] { color: var(--ink); font-weight: 500; } .ppl [aria-pressed=true] .tile { background: var(--ink); color: var(--page); } .ppl .tile { width: 56px; height: 56px; font-size: 20px; border-radius: 50%; }`;
const splitsWhoGrid = picked => `<div class="ppl mt8">${splitsNewPeople.map(id => `<button data-pk="${id}" aria-pressed="${picked.includes(id)}">${ui.face(id)}${splitsFirst(id)}</button>`).join('')}<button data-go="contact-pick"><span class="tile face">${ui.icon('users')}</span>Contacts</button><button data-go="add-person"><span class="tile face">${ui.icon('phone')}</span>Number</button></div>`;
const splitsMake = () => ui.btn('Create group', { kind: 'full', wide: 1, go: 'splits', say: 'Group created' }).replace('<button', '<button data-make');
screen('group-new', {
  title: 'New group', group: 'Splits', from: 'splits',
  alts: [
    { name: 'Name and tick', note: 'One short form: name it, tick who is in.',
      html: () => `${ui.top('New group')}<div class="mt16">${ui.field('Group name', { hint: 'Goa trip' })}</div>${ui.sec("Who's in?", '<span data-count></span>')}${splitsMore()}<div class="mt12">${ui.find('Search people')}</div>
        <div class="mt8">${splitsNewPeople.map(id => splitsPickRow(id, id === 'riya' || id === 'dev')).join('')}</div>${ui.foot(splitsMake())}`,
      mount(el) { splitsPicking(el); } },
    { name: 'Live cover', note: 'The group takes shape on silk as you type and pick.',
      css: `.cv { margin: 8px -12px 0; height: 210px; border-radius: var(--r-card); overflow: hidden; position: relative; color: #140a04; } .cv > div { position: absolute; inset: 0; padding: 20px; display: flex; flex-direction: column; justify-content: flex-end; } .cv .tile { background: #140a04; color: var(--dye2); box-shadow: none !important; margin-right: 6px; width: 34px; height: 34px; border-radius: 50%; font-size: 13px; }
        ${splitsWho4}`,
      html: () => { const silk = splitsNewGroup().silk; return `${ui.top('New group')}<div class="cv" style="${ui.dye(silk)}background:var(--dye2)">${ui.silk(silk)}<div><h2 class="say" data-title>New group</h2><div class="fx mt12" data-faces></div></div></div>
        <div class="mt24">${ui.field('Group name', { hint: 'Goa trip' })}</div>${ui.sec("Who's in?", '<span data-count></span>')}
        ${splitsWhoGrid(['riya', 'karan', 'neha'])}${ui.foot(splitsMake())}`; },
      mount(el) { const input = el.querySelector('input'), title = el.querySelector('[data-title]'); input.oninput = () => { title.textContent = input.value || 'New group'; };
        splitsPicking(el, on => { el.querySelector('[data-faces]').innerHTML = `<span class="tile ink">A</span>${on.map(id => ui.face(id)).join('')}`; }); } },
    { name: 'Roll call', note: 'A numbered-off register: everyone on the list, tick to add.',
      css: `.ln { display: flex; align-items: center; gap: 16px; border-block: 1px solid var(--ink); min-height: 56px; } .ln input { flex: 1; min-width: 0; height: 44px; text-align: right; font-weight: 500; }
        .g { display: grid; grid-template-columns: 26px 1fr 84px; gap: 12px; align-items: center; width: 100%; min-height: 50px; border-bottom: 1px solid var(--line); font-size: 15px; } .g > :last-child { text-align: right; } .hd { min-height: 32px; font-size: 13px; color: var(--soft); border-color: var(--ink); }`,
      html: () => `${ui.top('New group')}<label class="ln mt12"><span class="soft">Group name</span><input placeholder="Goa trip" aria-label="Group name"></label>
        <div class="mt24"><div class="g hd"><span>In</span><span data-count></span><span>Fincy</span></div><div class="g"><span class="ck" aria-hidden="true" aria-checked="true">${ui.icon('check')}</span><span class="b">You</span><span class="soft">Always in</span></div>
        ${splitsNewPeople.map((id, i) => `<button class="g" data-pk="${id}" aria-pressed="${i < 2}"><span class="ck" aria-hidden="true">${ui.icon('check')}</span><span class="b">${PEOPLE[id].name}</span><span class="soft">${splitsPending[id] ? 'Invite' : 'On Fincy'}</span></button>`).join('')}</div>
        <div class="mt16">${splitsMore()}</div>${ui.foot(splitsMake())}`,
      mount(el) { splitsPicking(el); } },
    { name: 'Two questions', note: 'First what it is for, then who, one screen each.', cls: 'fixed',
      css: `.q { flex: 1; min-height: 0; display: flex; flex-direction: column; } .q input { width: 100%; outline: 0; font-size: 44px; font-weight: 300; letter-spacing: -.05em; height: 64px; border-bottom: 1.5px solid var(--ink); } .q input::placeholder { color: var(--faint); } .ls { flex: 1; min-height: 0; overflow-y: auto; scrollbar-width: none; }`,
      html: () => `${ui.top('New group')}<div class="q" data-s="1"><div style="margin:auto 0"><p class="say m">What is it for?</p><input class="mt24" placeholder="Goa trip" aria-label="Group name"><div class="chips mt24">${['Trip', 'Flat', 'Office lunch', 'Weekend'].map(t => ui.chip(t, { one: 'kind' })).join('')}</div></div>${ui.btn('Next', { kind: 'full', wide: 1, cls: 'nx' })}</div>
        <div class="q" data-s="2" hidden><p class="say m mt24">Who is in <span data-title>the group</span>?</p><p class="soft mt8" data-count></p><div class="ls mt8">${splitsNewPeople.map(id => splitsPickRow(id, id === 'riya')).join('')}</div><div class="mt8">${splitsMore()}</div><div class="mt12">${splitsMake()}</div></div>`,
      mount(el) { const input = el.querySelector('input'), step = n => el.querySelectorAll('[data-s]').forEach(s => { s.hidden = s.dataset.s !== n; });
        el.querySelectorAll('.chip').forEach(c => c.addEventListener('click', () => { input.value = c.textContent.trim(); }));
        el.querySelector('.nx').onclick = () => { el.querySelector('[data-title]').textContent = input.value || 'the group'; step('2'); };
        splitsPicking(el); } },
    { name: 'Photo or colour', note: 'Add a photo of your own, or shuffle the group\'s colour.',
      css: `.cv { margin: 8px -12px 0; height: 236px; border-radius: var(--r-card); overflow: hidden; position: relative; } .cv canvas.silk { position: absolute; inset: 0; } .cv > .onsilk, .cv > .onphoto { position: absolute; inset: 0; padding: 14px 14px 18px; display: flex; flex-direction: column; justify-content: space-between; } .onsilk { color: #140a04; }
        .onsilk .btn { background: #140a04; border-color: #140a04; color: var(--dye2); } .onphoto .btn { background: color-mix(in srgb, var(--page) 55%, transparent); }
        .cv h2 { padding-inline: 6px; display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2; overflow: hidden; overflow-wrap: anywhere; } .cv .fs { display: flex; gap: 6px; padding-inline: 6px; min-height: 34px; } .cv .tile { box-shadow: none !important; width: 34px; height: 34px; border-radius: 50%; font-size: 13px; } .onsilk .fs .tile { background: #140a04; color: var(--dye2); } .onphoto .fs .tile { background: var(--ink); color: var(--page); }
        ${splitsWho4}`,
      html: () => { const d = splitsNewGroup(); return `${ui.top('New group')}<div class="cv"></div><div class="mt12 how" hidden>${ui.seg(['Photo', 'Colour'], d.use ? 0 : 1, { wide: 1 })}</div>
        <div class="mt16">${ui.field('Group name', { value: d.name, hint: 'Goa trip' }).replace('<input', '<input maxlength="40"')}</div>${ui.sec("Who's in?", '<span data-count></span>')}
        ${splitsWhoGrid(d.picked)}${ui.foot(splitsMake())}`; },
      mount(el) {
        const d = splitsNewGroup(), cv = el.querySelector('.cv'), how = el.querySelector('.how'), input = el.querySelector('input'), make = el.parentElement.querySelector('[data-make]');
        const words = () => { cv.querySelector('h2').textContent = d.name.trim() || 'New group'; cv.querySelector('.fs').innerHTML = `<span class="tile">A</span>${d.picked.map(id => ui.face(id)).join('')}`; };
        const ready = () => { const inv = d.picked.filter(id => splitsPending[id]).length; make.disabled = !d.name.trim() || !d.picked.length;
          make.textContent = !d.name.trim() ? 'Name the group first' : !d.picked.length ? 'Pick someone' : inv ? `Create and invite ${inv}` : 'Create group'; };
        const cover = () => {
          const b = (label, cls, i) => ui.btn(label, { small: 1, icon: i, cls });
          cv.style.cssText = `${ui.dye(d.silk)}background:var(--dye2)`;
          cv.innerHTML = `${d.use ? ui.photo(d.photo) : ui.silk(d.silk)}<div class="${d.use ? 'onphoto' : 'onsilk'}"><div class="fx bt g8">${d.use ? b('Change', 'ph1', 'camera') + b('Remove', 'ph0', 'trash') : b(d.photo ? 'Change photo' : 'Add a photo', 'ph1', 'camera') + b('Another colour', 'sh', 'refresh')}</div><div><h2 class="say"></h2><div class="fs mt12"></div></div></div>`;
          how.hidden = !d.photo; [...how.querySelectorAll('button')].forEach((x, i) => x.setAttribute('aria-pressed', i === (d.use ? 0 : 1)));
          words(); Silk.soon();
        };
        cv.addEventListener('click', e => {
          const b = e.target.closest('button'); if (!b) return; e.stopPropagation();
          if (b.classList.contains('ph1')) return choosePhotos(([url]) => { d.photo = url; d.use = true; cover(); });
          if (b.classList.contains('ph0')) { d.photo = null; d.use = false; } else d.silk = randomSilk([d.silk]);
          cover();
        });
        how.querySelectorAll('button').forEach((x, i) => x.addEventListener('click', () => { d.use = !i; cover(); }));
        input.oninput = () => { d.name = input.value; words(); ready(); };
        cover();
        splitsPicking(el, on => { d.picked = on; words(); ready(); });
        make.addEventListener('click', () => {
          const id = 'made' + (splitsMade.length + 1);
          splitsGroups[id] = { name: d.name.trim(), people: [...d.picked], net: 0, icon: 'users', silk: d.silk, bal: Object.fromEntries(d.picked.map(p => [p, 0])), items: [] };
          GROUP_SILK[id] = d.silk; if (d.use) GROUP_PHOTOS[id] = d.photo;
          splitsMade.unshift(id); splitsDraft = null;
        });
      } },
  ],
});

/* ---------- one person ---------- */
const splitsP = () => { const id = splitsWho || 'riya'; return { id, ...PEOPLE[id], first: splitsFirst(id), h: splitsHistory[id], pending: splitsPending[id] }; };
const splitsLine = p => (p.net > 0 ? `${p.first} owes you` : p.net < 0 ? `You owe ${p.first}` : `You and ${p.first} are settled up`);
const splitsGo = h => (h.settle ? 'settlement' : 'split-detail');
const splitsEntry = (p, h) => ui.row({ tile: ui.tile({ icon: h.settle ? 'check' : 'note' }), title: h.t, sub: `${h.settle || h.g || 'Just you two'} · ${h.d}`, end: money(h.amt), endSub: h.settle ? 'settled' : h.amt > 0 ? 'lent' : 'borrowed', go: splitsGo(h) });
const splitsNudge = p => (p.net > 0 ? { label: 'Remind', o: { say: `Reminder ready to send to ${p.first}` } } : { label: 'Split a bill', o: { go: 'split-payment' } });
const splitsPendingLine = p => (p.pending ? `<button class="fx g12" data-open="invite-sheet" style="width:100%;min-height:56px;border-block:1px solid var(--line)">${ui.icon('send')}<span class="f1">Not on Fincy yet · ${p.pending}</span><span class="b">Invite</span></button>` : '');
const splitsDots = () => ui.ib('more', 'More', { open: 'person-more' });
const splitsAct = (p, o) => (p.net ? ui.btn('Settle up', { go: 'settle', ...o }) : ui.btn('Split a bill', { go: 'split-payment', ...o }));
screen('person', {
  title: 'Person', group: 'Splits', from: 'splits',
  alts: [
    { name: 'Balance and history', note: 'The amount, two actions, then what made it.',
      html: () => { const p = splitsP(); return `${ui.top('', { actions: splitsDots() })}<div class="fx g12 mt8">${ui.face(p.id)}<b class="b" style="font-size:20px">${p.name}</b></div><p class="soft mt24">${splitsLine(p)}</p><p class="mt8">${ui.num(p.net, 'n74')}</p>
        <div class="fx g8 mt24">${splitsAct(p, { kind: 'full', flex: 1 })}${ui.btn(splitsNudge(p).label, { flex: 1, ...splitsNudge(p).o })}</div><div class="mt16">${splitsPendingLine(p)}</div>
        ${ui.sec('History')}${[...p.h].reverse().map(h => splitsEntry(p, h)).join('')}`; } },
    { name: 'Calling card', note: 'Their balance on silk, history as a line of moments.',
      css: `${splitsOnCard} .tl { position: relative; padding-left: 26px; } .tl::before { content: ''; position: absolute; left: 6px; top: 34px; bottom: 34px; width: 1px; background: var(--faint); } .tl button { position: relative; display: flex; gap: 12px; align-items: center; width: 100%; min-height: 68px; } .tl button i { position: absolute; left: -26px; width: 13px; height: 13px; border-radius: 3px; background: var(--page); border: 1.5px solid var(--ink); } .tl button.st i { background: var(--ink); }`,
      html: () => { const p = splitsP(); return `${ui.top('', { actions: splitsDots() })}${ui.ask('~Personal', `<div class="fx g12">${ui.tile({ name: p.name }, 'face lg')}<div class="f1"><b class="b" style="font-size:20px">${p.name}</b><p class="s">${p.pending ? 'Not on Fincy yet' : splitsPhone(p.id)}</p></div></div>
          <p class="mt36">${splitsLine(p)}</p><p class="mt8">${ui.num(p.net, 'n74')}</p><div class="fx g8 mt24">${splitsAct(p, { kind: 'full', flex: 1, small: 1 })}${p.pending ? ui.btn('Invite', { flex: 1, small: 1, open: 'invite-sheet' }) : ui.btn(splitsNudge(p).label, { flex: 1, small: 1, ...splitsNudge(p).o })}</div>`)}
        <div class="tl mt16">${[...p.h].reverse().map(h => `<button class="${h.settle ? 'st' : ''}" data-go="${splitsGo(h)}"><i></i><span class="f1"><b class="b">${h.t}</b><br><span class="s">${h.d} · ${h.settle || h.g || 'Just you two'}</span></span><span class="b tn">${money(h.amt)}</span></button>`).join('')}</div>`; } },
    { name: 'Statement', note: 'Like a passbook: each entry and the balance after it.',
      css: `.g { display: grid; grid-template-columns: 52px 1fr 70px 70px; gap: 8px; align-items: center; width: 100%; min-height: 54px; border-bottom: 1px solid var(--line); font-size: 15px; } .g > :nth-child(n+3) { text-align: right; } .hd { min-height: 32px; font-size: 13px; color: var(--soft); border-color: var(--ink); }`,
      html: () => { const p = splitsP(); let run = 0; const rows = p.h.map(h => ({ ...h, run: (run += h.amt) })).reverse();
        return `${ui.top(p.name, { actions: splitsDots() })}<div class="fx bt mt12" style="align-items:flex-end"><div><p class="s">${splitsLine(p)}</p><p class="mt8">${ui.num(p.net, 'n44')}</p></div><p class="s end">${p.pending ? 'Not on Fincy yet<br>' : ''}${splitsPhone(p.id)}</p></div>
        <div class="mt24"><div class="g hd"><span>Date</span><span>Entry</span><span>Amount</span><span>Balance</span></div>${rows.map(h => `<button class="g tn" data-go="${splitsGo(h)}"><span class="soft">${h.d}</span><span style="line-height:1.25">${h.t}</span><span>${splitsSigned(h.amt)}</span><b class="b">${h.run ? splitsSigned(h.run) : money(0)}</b></button>`).join('')}</div>
        <p class="s mt12">Plus: ${p.first} owes you. Minus: you owe ${p.first}.</p><div class="mt16">${splitsPendingLine(p)}</div>
        ${ui.foot(`<div class="fx g8">${splitsAct(p, { kind: 'full', flex: 1 })}${ui.btn(splitsNudge(p).label, { flex: 1, ...splitsNudge(p).o })}</div>`)}`; } },
    { name: 'Just the number', note: 'One huge figure; history waits behind a tap.', cls: 'fixed',
      css: `.v { flex: 1; min-height: 0; display: flex; flex-direction: column; } .big { margin: auto 0; text-align: center; }`,
      html: () => { const p = splitsP(), last = p.h.at(-1); return `${ui.top('', { actions: splitsDots() })}<div class="v" data-v="a"><div class="big">${ui.face(p.id, 'lg').replace('class="tile', 'style="margin:auto" class="tile')}<p class="say m mt16">${splitsLine(p)}</p><p class="num mt16" style="font-size:84px">${money(p.net)}</p><p class="p mt16">Last: ${last.t}, ${last.d}</p></div>
          ${p.pending ? `<button class="go" style="align-self:center" data-open="invite-sheet">Invite ${p.first} to Fincy</button>` : ''}<button class="go" style="align-self:center" data-h="b">History, ${p.h.length} entries</button></div>
        <div class="v" data-v="b" hidden style="overflow-y:auto">${ui.sec(`With ${p.first}`, { label: 'Hide' }).replace('<button', '<button data-h="a"')}${[...p.h].reverse().map(h => splitsEntry(p, h)).join('')}</div>
        <div class="col g8 mt12">${splitsAct(p, { kind: 'full', wide: 1 })}${ui.btn(splitsNudge(p).label, { wide: 1, ...splitsNudge(p).o })}</div>`; },
      mount(el) { el.querySelectorAll('[data-h]').forEach(b => b.onclick = () => el.querySelectorAll('[data-v]').forEach(v => { v.hidden = v.dataset.v !== b.dataset.h; })); } },
  ],
});

/* ---------- more, on a person ---------- */
const splitsMoreRows = (p, skip = []) => [['bell', 'Send a reminder', p.net > 0 && { close: true, say: `Reminder ready to send to ${p.first}` }], ['split', `Split a bill with ${p.first}`, { go: 'split-payment' }], ['wallet', 'Record a payment', p.net && { go: 'settle' }], ['send', 'Invite to Fincy', p.pending && { open: 'invite-sheet' }], ['share', 'Share the balance', { close: true, say: 'Balance ready to share' }]]
  .filter(([i, , o]) => o && !skip.includes(i)).map(([i, t, o]) => ui.row({ tile: ui.tile({ icon: i }), title: t, ...o })).join('');
const splitsRemoveRow = p => `<button class="fx g12" data-open="dlg-remove-person" style="width:100%;min-height:56px;color:var(--danger);border-top:1px solid var(--line)">${ui.icon('trash')}<span class="b">Remove ${p.first}</span></button>`;
const splitsMessage = p => `Hi ${p.first}, a gentle nudge: ${money(p.net)} for ${p.h.at(-1).settle ? splitsWhy[p.id] : p.h.at(-1).t.toLowerCase()} is still open on Fincy.`;
sheet('person-more', {
  title: 'More', group: 'Splits', over: 'person',
  alts: [
    { name: 'Action list', note: 'Plain rows, with removing kept apart.', html: () => { const p = splitsP(); return `${splitsMoreRows(p)}<div class="mt8">${splitsRemoveRow(p)}</div>`; } },
    { name: 'Reminder first', note: 'The nudge is written and ready; the rest sits below.',
      html: () => { const p = splitsP(); return `${p.net > 0 ? ui.ask('~Personal', `<p class="s">To ${p.name}</p><p class="say m mt12">${splitsMessage(p)}</p><div class="mt24">${ui.btn('Send reminder', { kind: 'full', wide: 1, close: true, say: `Reminder ready to send to ${p.first}`, icon: 'send' })}</div>`) : ''}<div class="mt8">${splitsMoreRows(p, ['bell'])}${splitsRemoveRow(p)}</div>`; } },
    { name: 'Record card', note: 'Who this person is to you, then short text actions.',
      css: `.ln { display: flex; justify-content: space-between; align-items: center; min-height: 44px; width: 100%; border-bottom: 1px solid var(--line); font-size: 15px; gap: 12px; }`,
      html: () => { const p = splitsP(); return `<div style="border-top:1px solid var(--ink)">${[['Name', p.name], ['Number', splitsPhone(p.id)], ['Fincy', p.pending ? 'Not on Fincy yet' : 'On Fincy'], ['Shared group', splitsWhy[p.id]], ['Entries', p.h.length], ['Balance', p.net ? splitsSigned(p.net) : 'Settled up']].map(([a, b]) => `<div class="ln"><span class="soft">${a}</span><b class="b tn">${b}</b></div>`).join('')}</div>
        <div class="col mt16">${p.net > 0 ? ui.btn('Send a reminder', { wide: 1, close: true, say: `Reminder ready to send to ${p.first}` }) : ui.btn('Split a bill', { wide: 1, go: 'split-payment' })}${p.pending ? ui.btn('Invite to Fincy', { wide: 1, open: 'invite-sheet', cls: 'mt8' }) : ''}${p.net ? ui.btn('Record a payment', { wide: 1, go: 'settle', cls: 'mt8' }) : ''}${ui.btn(`Remove ${p.first}`, { kind: 'bad', wide: 1, open: 'dlg-remove-person', cls: 'mt8' })}</div>`; } },
    { name: 'Big tiles', note: 'Four large squares, one thumb tap each.',
      css: `.sq { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; } .sq button { height: 112px; border-radius: var(--r-card); background: var(--press); padding: 16px; display: flex; flex-direction: column; justify-content: space-between; font-weight: 500; font-size: 15px; } .sq button:first-child { background: var(--ink); color: var(--page); }`,
      html: () => { const p = splitsP(); return `<div class="sq">${[p.net > 0 ? ['bell', 'Remind', { close: true, say: `Reminder ready to send to ${p.first}` }] : ['wallet', 'Pay back', { go: 'settle' }], ['split', 'Split a bill', { go: 'split-payment' }], p.pending ? ['send', 'Invite to Fincy', { open: 'invite-sheet' }] : ['check', 'Record a payment', { go: 'settle' }], ['share', 'Share balance', { close: true, say: 'Balance ready to share' }]].map(([i, t, o]) => `<button${ui.to(o)}>${ui.icon(i)}${t}</button>`).join('')}</div><button class="go mt16" style="display:block;margin-inline:auto;color:var(--danger)" data-open="dlg-remove-person">Remove ${p.first}</button>`; } },
  ],
});

/* ---------- add a person ---------- */
const splitsNote = 'Fincy checks the number you pick to see if they are on Fincy. Numbers of people not on Fincy stay on your phone.';
const splitsAdded = { close: true, say: 'Person added' };
sheet('add-person', {
  title: 'Add someone', group: 'Splits', over: 'splits',
  alts: [
    { name: 'Name and number', note: 'Two fields, or borrow them from your contacts.',
      html: () => `${ui.field('Name', { hint: 'Their name' })}<div class="mt16">${ui.field('Phone number', { hint: '98765 43210', mode: 'numeric', type: 'tel' })}</div><div class="mt16">${ui.btn('Pick from contacts', { wide: 1, open: 'contact-pick', icon: 'users' })}</div><p class="s mt16">${splitsNote}</p><div class="mt16">${ui.btn('Add person', { kind: 'full', wide: 1, ...splitsAdded })}</div>` },
    { name: 'Contacts first', note: 'Your address book is the big button; typing is the fallback.',
      html: () => `${ui.ask('Linked', `<p class="say m" style="margin-top:56px">Pick someone you already know</p><p class="p mt8">${splitsNote}</p><div class="mt24">${ui.btn('Open contacts', { kind: 'full', wide: 1, open: 'contact-pick' })}</div>`)}
        <div class="mt24">${ui.field('Or type a number', { hint: '98765 43210', mode: 'numeric', type: 'tel' })}</div><div class="mt12">${ui.btn('Check number', { wide: 1, cls: 'ck1' })}</div>
        <div data-found hidden class="mt16"><div class="fx g12" style="min-height:64px;border-block:1px solid var(--line)">${ui.tile({ name: 'Aditya' }, 'face')}<span class="f1"><b class="b">Aditya Rao</b><br><span class="s">On Fincy</span></span>${ui.btn('Add', { kind: 'full', small: 1, ...splitsAdded })}</div></div>`,
      mount(el) { el.querySelector('.ck1').onclick = () => { el.querySelector('[data-found]').hidden = false; el.scrollTop = 999; }; } },
    { name: 'Search or add', note: 'Find someone you have split with before adding a new one.',
      html: () => `${ui.find('Search people')}<div class="mt8">${['riya', 'karan', 'neha', 'dev', 'meera'].map(id => ui.row({ tile: ui.face(id), title: PEOPLE[id].name, sub: splitsPending[id] ? 'Not on Fincy yet' : 'On Fincy', end: 'Add', close: true, say: `${splitsFirst(id)} added` })).join('')}</div>
        <div style="border-top:1px solid var(--ink)" class="mt8">${ui.row({ tile: ui.tile({ icon: 'users' }), title: 'Pick from contacts', chevron: 1, open: 'contact-pick' })}${ui.row({ tile: ui.tile({ icon: 'phone' }), title: 'Type a number', chevron: 1 }).replace('<button', '<button data-ty')}</div>
        <div data-new hidden>${ui.field('Name', { hint: 'Their name' })}<div class="mt12">${ui.field('Phone number', { hint: '98765 43210', type: 'tel', mode: 'numeric' })}</div><div class="mt16">${ui.btn('Add person', { kind: 'full', wide: 1, ...splitsAdded })}</div></div><p class="s mt16">${splitsNote}</p>`,
      mount(el) { el.querySelector('[data-ty]').onclick = () => { el.querySelector('[data-new]').hidden = false; el.scrollTop = 999; }; } },
    { name: 'Dial pad', note: 'Type the number big, then give it a name.', tall: true,
      html: () => `<div class="mid" style="padding:8px 0 4px"><p class="soft">Their mobile number</p><p class="num n44 mt12" data-num style="min-height:46px"></p></div>${ui.keypad().replace(/<button data-key="\."[^<]*<\/button>/, '<span></span>')}
        <div class="mt12">${ui.field('Name', { hint: 'Their name' })}</div><div class="mt16">${ui.btn('Add person', { kind: 'full', wide: 1, ...splitsAdded })}</div><button class="go mt4" style="display:block;margin-inline:auto" data-open="contact-pick">Pick from contacts</button>`,
      mount(el) { let v = ''; const out = el.querySelector('[data-num]'); const paint = () => { const t = '9876543210'; out.innerHTML = `<span>${v.slice(0, 5)}</span><span style="color:var(--faint)">${t.slice(v.length, 5)}</span> <span>${v.slice(5)}</span><span style="color:var(--faint)">${t.slice(Math.max(5, v.length))}</span>`; };
        el.querySelectorAll('[data-key]').forEach(k => k.onclick = () => { v = k.dataset.key === 'x' ? v.slice(0, -1) : (v + k.dataset.key).slice(0, 10); paint(); }); paint(); } },
  ],
});

/* ---------- pick a contact ---------- */
const splitsContacts = [['Aditya Rao', '+91 98•••• 1043', 1], ['Farah Khan', '+91 99•••• 6620', 1], ['Ishaan Verma', '+91 90•••• 3378', 1], ['Kabir Sethi', '+91 97•••• 5501', 0], ['Neha Jain', '+91 98•••• 2210', 0], ['Priya Menon', '+91 96•••• 0917', 0], ['Rohan Das', '+91 93•••• 4482', 0], ['Tanya Bose', '+91 95•••• 7756', 1], ['Vikram Iyer', '+91 98•••• 8830', 0]];
const splitsContactRow = ([n, num, on]) => ui.row({ tile: ui.tile({ name: n }, 'face'), title: n, sub: num, end: on ? 'On Fincy' : 'Invite', close: true, say: `${n.split(' ')[0]} added` });
sheet('contact-pick', {
  title: 'Contacts', group: 'Splits', over: 'splits', tall: true,
  alts: [
    { name: 'A to Z', note: 'Search, then an alphabetical list.',
      css: `.lt { font-size: 13px; color: var(--soft); border-bottom: 1px solid var(--line); padding: 14px 0 4px; }`,
      html: () => { let at = ''; return `${ui.find('Search name or number')}<div>${splitsContacts.map(c => { const head = c[0][0] !== at ? `<p class="lt">${(at = c[0][0])}</p>` : ''; return head + splitsContactRow(c); }).join('')}</div>`; } },
    { name: 'Already here', note: 'Friends on Fincy come first as faces; the rest need an invite.',
      css: `.on { display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; } .on button { display: grid; justify-items: center; gap: 8px; padding: 6px 0; font-size: 13px; } .on .tile { width: 64px; height: 64px; font-size: 22px; background: var(--ink); color: var(--page); }`,
      html: () => `${ui.find('Search name or number')}${ui.sec('On Fincy', '4')}<div class="on mt8">${splitsContacts.filter(c => c[2]).map(([n]) => `<button data-close data-say="${n.split(' ')[0]} added">${ui.tile({ name: n }, 'face')}${n.split(' ')[0]}</button>`).join('')}</div>
        ${ui.sec('Not on Fincy yet', '5')}${splitsContacts.filter(c => !c[2]).map(([n, num]) => ui.row({ tile: ui.tile({ name: n }, 'face'), title: n, sub: num, end: 'Invite', open: 'invite-sheet' })).join('')}` },
    { name: 'Tick several', note: 'A tight list to add many people in one go.',
      css: `.g { display: grid; grid-template-columns: 26px 1fr auto; gap: 14px; align-items: center; width: 100%; min-height: 52px; border-bottom: 1px solid var(--line); font-size: 15px; } .bar { position: sticky; bottom: -34px; background: var(--raised); padding: 12px 0 34px; margin-bottom: -34px; }`,
      html: () => `${ui.find('Search name or number')}<div>${splitsContacts.map(([n, num, on], i) => `<button class="g row" style="min-height:52px" aria-pressed="${i === 0 || i === 7}"><span class="ck" aria-hidden="true" aria-checked="${i === 0 || i === 7}">${ui.icon('check')}</span><span style="min-width:0"><b>${n}</b><small class="s" style="display:block">${num}</small></span><span class="s">${on ? 'On Fincy' : 'Invite'}</span></button>`).join('')}</div>
        <div class="bar">${ui.btn('Add 2 people', { kind: 'full', wide: 1, close: true, say: 'People added' }).replace('<button', '<button data-add')}</div>`,
      mount(el) { const rows = [...el.querySelectorAll('.g')], add = el.querySelector('[data-add]');
        rows.forEach(r => r.addEventListener('click', () => setTimeout(() => { r.querySelector('.ck').setAttribute('aria-checked', r.getAttribute('aria-pressed')); const n = rows.filter(x => x.getAttribute('aria-pressed') === 'true').length; add.textContent = n ? `Add ${n} ${n === 1 ? 'person' : 'people'}` : 'Pick someone'; add.disabled = !n; }))); } },
    { name: 'Type to find', note: 'A big search and only the closest few matches.',
      css: `.big input { width: 100%; outline: 0; font-size: 34px; font-weight: 300; letter-spacing: -.05em; height: 60px; border-bottom: 1.5px solid var(--ink); } .big input::placeholder { color: var(--faint); } .r { display: flex; align-items: center; gap: 16px; width: 100%; min-height: 88px; border-bottom: 1px solid var(--line); }`,
      html: () => `<div class="big"><input placeholder="Who?" aria-label="Search name or number"></div><p class="s mt12" data-cap>Recently in your messages and calls</p><div data-res></div><div class="mt24">${ui.btn('Type a number instead', { wide: 1, open: 'add-person' })}</div>`,
      mount(el) { const input = el.querySelector('input'), res = el.querySelector('[data-res]'), cap = el.querySelector('[data-cap]');
        const paint = () => { const q = input.value.trim().toLowerCase(), list = (q ? splitsContacts.filter(c => (c[0] + c[1]).toLowerCase().includes(q)) : [splitsContacts[0], splitsContacts[7], splitsContacts[3]]).slice(0, 3);
          cap.textContent = q ? (list.length ? 'Matches' : 'No one matches.') : 'Suggested';
          res.innerHTML = list.map(([n, num, on]) => `<button class="r" data-close data-say="${n.split(' ')[0]} added">${ui.tile({ name: n }, 'face lg')}<span class="f1"><b class="b" style="font-size:20px">${n}</b><br><span class="s">${on ? 'On Fincy' : 'Not on Fincy yet'} · ${num}</span></span></button>`).join(''); };
        input.oninput = paint; paint(); } },
  ],
});

/* ---------- invite to Fincy ---------- */
const splitsLink = 'fincy.app/i/AARAV23';
const splitsInviteText = p => `Hi ${p.first}! ${ME.first} uses Fincy to split bills and track spending. Join me on Fincy: ${splitsLink}`;
const splitsInvitee = () => { const id = splitsPending[splitsWho] ? splitsWho : 'neha'; return { id, first: splitsFirst(id), name: PEOPLE[id].name, phone: splitsPending[id] }; };
const splitsCopy = { say: 'Message copied', close: true };
const splitsVia = [['message', 'WhatsApp'], ['phone', 'SMS'], ['mail', 'Email'], ['copy', 'Copy']];
sheet('invite-sheet', {
  title: 'Invite to Fincy', group: 'Splits', over: 'person',
  alts: [
    { name: 'Write and send', note: 'Edit the message, pick an app, send.',
      css: `textarea { width: 100%; height: 108px; resize: none; outline: 0; font-size: 15px; background: var(--press); border-radius: var(--r-tile); padding: 14px; } .via { display: grid; grid-template-columns: repeat(4, 1fr); gap: 6px; } .via button { min-height: 68px; display: grid; justify-items: center; align-content: center; gap: 6px; font-size: 13px; border-radius: var(--r-tile); border: 1px solid var(--line); } .via [aria-pressed=true] { border-color: var(--ink); border-width: 1.5px; font-weight: 500; }`,
      html: () => { const p = splitsInvitee(); return `<p class="soft">${p.name} · ${p.phone}</p><textarea class="mt12" aria-label="Message">${splitsInviteText(p)}</textarea><div class="via mt16">${splitsVia.map(([i, t], n) => `<button aria-pressed="${!n}" data-one="via">${ui.icon(i)}${t}</button>`).join('')}</div>
        <div class="mt16">${ui.btn('Send on WhatsApp', { kind: 'full', wide: 1, close: true, say: `Opening WhatsApp for ${p.first}` }).replace('<button', '<button data-send')}</div>`; },
      mount(el) { const send = el.querySelector('[data-send]'); el.querySelectorAll('[data-one]').forEach(b => b.addEventListener('click', () => { const t = b.textContent.trim(); send.textContent = t === 'Copy' ? 'Copy message' : `Send on ${t}`; send.dataset.say = t === 'Copy' ? 'Message copied' : `Opening ${t}`; })); } },
    { name: 'Invite card', note: 'What they get, shown as a card with your link.',
      html: () => { const p = splitsInvitee(); return `${ui.ask('~Subscriptions', `<p class="s">For ${p.name}</p><p class="say" style="margin-top:56px">Split bills with ${ME.first} on Fincy</p><p class="p mt12">${splitsLink}</p>`)}
        <div class="mt16">${ui.btn('Send on WhatsApp', { kind: 'full', wide: 1, close: true, say: `Opening WhatsApp for ${p.first}` })}</div><div class="fx g8 mt8">${ui.btn('SMS', { flex: 1, close: true, say: 'Opening SMS' })}${ui.btn('Email', { flex: 1, close: true, say: 'Opening email' })}${ui.btn('Copy', { flex: 1, ...splitsCopy })}</div>`; } },
    { name: 'Ways to send', note: 'Each way to reach them on its own line, with where it goes.',
      css: `.msg { font-size: 15px; padding: 14px 0; border-block: 1px solid var(--line); color: var(--soft); }`,
      html: () => { const p = splitsInvitee(); return `<p class="b">Invite ${p.name}</p><p class="msg mt12">${splitsInviteText(p)}</p><div class="mt8">${[['message', 'WhatsApp', p.phone], ['phone', 'SMS', p.phone], ['mail', 'Email', 'Choose an address'], ['copy', 'Copy message', splitsLink], ['share', 'More ways', 'Any app on this phone']].map(([i, t, s]) => ui.row({ tile: ui.tile({ icon: i }), title: t, sub: s, chevron: 1, close: true, say: i === 'copy' ? 'Message copied' : `Opening ${i === 'share' ? 'share sheet' : t}` })).join('')}</div>`; } },
    { name: 'One tap', note: 'Big face and one button; other apps tucked away.',
      html: () => { const p = splitsInvitee(); return `<div class="mid">${ui.tile({ name: p.name }, 'face lg').replace('class="tile', 'style="margin:12px auto 0" class="tile')}<p class="say m mt16">${p.first} is not on Fincy yet</p><p class="p mt8">Send a link so you both see the same balance.</p></div>
        <div class="mt24">${ui.btn('Send on WhatsApp', { kind: 'full', wide: 1, close: true, say: `Opening WhatsApp for ${p.first}` })}</div><button class="go mt8" data-more style="display:block;margin-inline:auto">More ways</button><div class="fx g8 mt8" data-ways hidden>${ui.btn('SMS', { flex: 1, close: true, say: 'Opening SMS' })}${ui.btn('Email', { flex: 1, close: true, say: 'Opening email' })}${ui.btn('Copy', { flex: 1, ...splitsCopy })}</div>`; },
      mount(el) { el.querySelector('[data-more]').onclick = e => { el.querySelector('[data-ways]').hidden = false; e.currentTarget.hidden = true; }; } },
  ],
});

/* ---------- invites waiting ---------- */
const splitsAsks = [
  { n: 'Karan Mehta', g: 'Cricket Sundays', icon: 'ticket', people: 6, when: 'Today', silk: '~Entertainment' },
  { n: 'Tanya Bose', g: '', icon: 'users', people: 2, when: '21 Dec', silk: 'Linked' },
];
const splitsAskLine = a => (a.g ? `${a.n.split(' ')[0]} added you to ${a.g}` : `${a.n.split(' ')[0]} wants to split with you`);
const splitsAnswer = (a, i) => `<div class="fx g8">${ui.btn('Accept', { kind: 'full', flex: 1, small: 1, say: a.g ? `You joined ${a.g}` : `You and ${a.n.split(' ')[0]} are connected` }).replace('<button', `<button data-ans="${i}"`)}${ui.btn('Reject', { flex: 1, small: 1, say: 'Invite rejected' }).replace('<button', `<button data-ans="${i}"`)}</div>`;
const splitsNone = `<div data-none hidden><p class="say m mt36">No invites waiting.</p><p class="p mt12">When someone adds you, it shows up here.</p><div class="mt24">${ui.btn('Back to Splits', { wide: 1, go: 'splits' })}</div></div>`;
function splitsAnswering(el, next) {
  el.querySelectorAll('[data-ans]').forEach(b => b.addEventListener('click', () => {
    el.querySelector(`[data-inv="${b.dataset.ans}"]`).remove();
    const left = el.querySelectorAll('[data-inv]');
    if (!left.length) el.querySelector('[data-none]').hidden = false;
    next?.(left);
  }));
}
screen('invites', {
  title: 'Invites', group: 'Splits', from: 'splits',
  alts: [
    { name: 'Answer in line', note: 'Each invite with its two answers under it.',
      html: () => `${ui.top('Invites')}<div class="mt16">${splitsAsks.map((a, i) => `<div data-inv="${i}" style="padding:20px 0;border-bottom:1px solid var(--line)"><div class="fx g12">${ui.tile({ name: a.n }, 'face')}<span class="f1"><b class="b">${splitsAskLine(a)}</b><br><span class="s">${a.g ? `${a.people} people` : 'Just you two'} · ${a.when}</span></span></div><div class="mt16">${splitsAnswer(a, i)}</div></div>`).join('')}</div>${splitsNone}
        <p class="s mt16">Accepting shares your name and balances with them. Your payments stay private.</p>`,
      mount(el) { splitsAnswering(el); } },
    { name: 'Invitations', note: 'Each one arrives as its own silk card.',
      html: () => `${ui.top('Invites')}<div class="col mt12" style="gap:12px">${splitsAsks.map((a, i) => `<div data-inv="${i}">${ui.ask(a.silk, `<div class="fx bt"><b class="b">${a.n} · ${a.when}</b></div><p class="say" style="margin:52px 0 24px">${a.g ? `Join ${a.g}` : 'Split with me'}</p>${splitsAnswer(a, i)}`)}</div>`).join('')}</div>${splitsNone}`,
      mount(el) { splitsAnswering(el); } },
    { name: 'Register', note: 'Who, what, how many and when, before you say yes.',
      css: `.ln { display: flex; justify-content: space-between; min-height: 40px; align-items: center; border-bottom: 1px solid var(--line); font-size: 15px; gap: 12px; }`,
      html: () => `${ui.top('Invites')}${splitsAsks.map((a, i) => `<div data-inv="${i}" class="mt24" style="border-top:1px solid var(--ink)">${[['From', a.n], ['To join', a.g || 'Splits with you'], ['People', a.people], ['Sent', a.when]].map(([k, v]) => `<div class="ln"><span class="soft">${k}</span><b class="b">${v}</b></div>`).join('')}<div class="mt12">${splitsAnswer(a, i)}</div></div>`).join('')}${splitsNone}`,
      mount(el) { splitsAnswering(el); } },
    { name: 'One by one', note: 'A single question fills the screen, then the next.', cls: 'fixed',
      css: `[data-inv] { flex: 1; display: flex; flex-direction: column; }`,
      html: () => `${ui.top('Invites')}${splitsAsks.map((a, i) => `<div data-inv="${i}" ${i ? 'hidden' : ''}><div style="margin:auto 0;text-align:center">${ui.tile({ name: a.n }, 'face lg').replace('class="tile', 'style="margin:auto" class="tile')}<p class="say xl mt24">${splitsAskLine(a)}</p><p class="p mt16">${a.g ? `${a.people} people are in it` : 'Just you two'} · ${a.when}</p></div><p class="s mid" style="margin-bottom:12px">${i + 1} of ${splitsAsks.length}</p>${splitsAnswer(a, i)}</div>`).join('')}${splitsNone}`,
      mount(el) { splitsAnswering(el, left => { if (left[0]) left[0].hidden = false; }); } },
  ],
});

/* ---------- settle up ---------- */
const splitsS = () => { const id = splitsWho && PEOPLE[splitsWho].net ? splitsWho : 'dev'; const net = PEOPLE[id].net;
  return { id, net, sum: Math.abs(net), first: splitsFirst(id), name: PEOPLE[id].name, pay: net < 0, pending: splitsPending[id], linked: splitsLinked && PAYMENTS.find(p => p.id === splitsLinked) }; };
const splitsWays = s => (s.pay ? [['link', 'link', 'Already paid by UPI or bank', 'Link the payment'], ['cash', 'income', 'Paid in cash', 'Just record it']] : [['cash', 'income', 'Got cash', 'Just record it'], ['link', 'link', 'Got it by UPI or bank', 'Link the payment']]);
const splitsWay = s => (s.linked ? 'link' : splitsWays(s)[0][0]);
const splitsCta = (s, way, sum = s.sum) => (way === 'link' && !s.linked ? 'Pick the payment' : s.pay ? 'Record a payment' : 'Record a payment I received');
/** The one full button, wired for the chosen way. */
const splitsGoBtn = s => `<button class="btn full w" data-cta>${splitsCta(s, splitsWay(s))}</button>`;
function splitsSettling(el, onSum) {
  const s = splitsS(), cta = el.parentElement.querySelector('[data-cta]'), input = el.querySelector('input[data-amt]'), err = el.querySelector('[data-err]');
  let way = splitsWay(s), sum = s.sum;
  const paint = () => {
    cta.innerHTML = splitsCta(s, way, sum);
    const problem = !sum ? 'Enter an amount above zero.' : s.linked && way === 'link' && sum > s.linked.amount ? `This payment was ${money(s.linked.amount)}. Use at most that.` : '';
    cta.disabled = !!problem; if (err) err.textContent = problem || (sum < s.sum ? `${money(s.sum - sum)} stays open after this.` : sum > s.sum ? `${money(sum - s.sum)} more than is owed.` : '');
    delete cta.dataset.go; delete cta.dataset.say; delete cta.dataset.open;
    if (way === 'link' && !s.linked) cta.dataset.open = 'settle-payment'; else { cta.dataset.go = 'person'; cta.dataset.say = `Recorded with ${s.first}`; cta.dataset.who = s.id; }
    onSum?.(sum);
  };
  el.querySelectorAll('[data-way]').forEach(b => b.addEventListener('click', () => { way = b.dataset.way; el.querySelectorAll('[data-way][role=radio]').forEach(r => r.setAttribute('aria-checked', r === b)); paint(); }));
  const when = el.querySelector('[data-when]'); let on = TODAY; if (when) when.onclick = () => pickDate({ from: on }, n => { on = n; when.querySelector('b').textContent = dateName(n); });
  if (input) input.oninput = () => { sum = Math.round((parseFloat(input.value.replace(/,/g, '')) || 0) * 100); paint(); };
  el.addEventListener('amount', e => { sum = e.detail || 0; paint(); });
  paint();
}
const splitsWayRow = (s, [k, i, t, sub]) => `<button class="fx g12" role="radio" aria-checked="${splitsWay(s) === k}" data-way="${k}"${k === 'link' && !s.linked ? ' data-open="settle-payment"' : ''} style="width:100%;min-height:64px;border-bottom:1px solid var(--line)">${ui.icon(i)}<span class="f1"><b class="b">${t}</b><br><span class="s">${k === 'link' && s.linked ? `${esc(s.linked.name)} · ${money(s.linked.amount)} · ${s.linked.day} Dec` : sub}</span></span><span class="rd"></span></button>`;
const splitsRadio = `.rd { width: 22px; height: 22px; border-radius: 50%; border: 1.5px solid var(--soft); flex: none; } [aria-checked=true] > .rd { border: 7px solid var(--ink); }`;
const splitsDate = () => `<div class="fx g8">${ui.chip('Today', { on: true, one: 'd' })}${ui.chip('Yesterday', { one: 'd' })}${ui.dateChip('d')}</div>`;
const splitsValue = p => (p / 100).toLocaleString('en-IN');
screen('settle', {
  title: 'Settle up', group: 'Splits', from: 'person',
  alts: [
    { name: 'Amount, then how', note: 'Type the amount, choose how the money moved.',
      css: `.am { display: flex; align-items: baseline; border-bottom: 1.5px solid var(--ink); font-size: 74px; font-weight: var(--num-w); letter-spacing: var(--num-t); line-height: 1.2; } .am input { width: 100%; min-width: 0; outline: 0; font-weight: inherit; letter-spacing: inherit; } ${splitsRadio}`,
      html: () => { const s = splitsS(); return `${ui.top(`Settle up with ${s.first}`)}<p class="soft mt24">${s.pay ? 'You are paying' : 'You are receiving'}</p><label class="am mt8">₹<input data-amt inputmode="decimal" value="${splitsValue(s.sum)}" aria-label="Amount"></label><p class="s mt8" data-err style="min-height:20px"></p>
        <div class="mt16" style="border-top:1px solid var(--line)">${splitsWays(s).map(w => splitsWayRow(s, w)).join('')}</div><div class="mt24">${splitsDate()}</div><div class="mt16">${ui.field('Note', { hint: 'Optional' })}</div>${ui.foot(splitsGoBtn(s))}`; },
      mount(el) { splitsSettling(el); } },
    { name: 'Hand to hand', note: 'Who pays whom, drawn large on silk.',
      css: `.ask .tile { width: 64px; height: 64px; font-size: 22px; border-radius: 50%; background: var(--ask); color: var(--ask-ink); border: 1.5px solid var(--ask-ink); } .pair { display: flex; justify-content: space-between; align-items: center; gap: 12px; } .pair div { text-align: center; display: grid; justify-items: center; gap: 8px; font-size: 13px; } .pair i { flex: 1; height: 1px; background: var(--ask-ink); position: relative; top: -12px; } .pair i::after { content: ''; position: absolute; right: 0; top: -4px; width: 9px; height: 9px; border: solid var(--ask-ink); border-width: 1.5px 1.5px 0 0; rotate: 45deg; }
        .wys { display: grid; gap: 8px; } .wys button { display: flex; align-items: center; gap: 12px; min-height: 56px; padding: 0 18px; border-radius: var(--r-ctl); border: 1px solid var(--line); font-weight: 500; width: 100%; } .wys [aria-checked=true] { border: 1.5px solid var(--ink); background: var(--press); }`,
      html: () => { const s = splitsS(), me = `<div>${ui.tile({ name: ME.name })}You</div>`, them = `<div>${ui.face(s.id)}${s.first}</div>`;
        return `${ui.top('Settle up')}<div class="mt8">${ui.ask('~Personal', `<div class="pair" style="margin-top:28px">${s.pay ? me : them}<i></i>${s.pay ? them : me}</div><p class="mid mt24"><span class="num n74" data-big>${money(s.sum)}</span></p><p class="mid p mt8">${s.pay ? `You owe ${s.name}` : `${s.name} owes you`}</p>`)}</div>
        <div class="wys mt16">${splitsWays(s).map(([k, i, t]) => `<button role="radio" data-way="${k}" aria-checked="${splitsWay(s) === k}"${k === 'link' && !s.linked ? ' data-open="settle-payment"' : ''}>${ui.icon(i)}<span class="f1">${k === 'link' && s.linked ? `Linked: ${money(s.linked.amount)}, ${s.linked.day} Dec` : t}</span></button>`).join('')}</div>
        ${ui.foot(splitsGoBtn(s))}`; },
      mount(el) { splitsSettling(el); } },
    { name: 'Payment slip', note: 'A filled slip: what it clears and what is left after.',
      css: `.ln { display: flex; justify-content: space-between; align-items: center; width: 100%; min-height: 48px; border-bottom: 1px solid var(--line); gap: 16px; font-size: 15px; } .ln input { flex: 1; min-width: 0; text-align: right; font-weight: 500; height: 44px; outline: 0; font-feature-settings: 'tnum'; } .ln .seg { margin: 4px 0; }`,
      html: () => { const s = splitsS(), last = s.id === 'dev' ? splitsHistory.dev[2] : [...splitsHistory[s.id]].reverse().find(h => h.amt > 0 === !s.pay && !h.settle);
        return `${ui.top('Settle up')}<div class="mt12" style="border-top:1px solid var(--ink)"><div class="ln"><span class="soft">From</span><b class="b">${s.pay ? 'You' : s.name}</b></div><div class="ln"><span class="soft">To</span><b class="b">${s.pay ? s.name : 'You'}</b></div><label class="ln"><span class="soft">Amount, ₹</span><input data-amt inputmode="decimal" value="${splitsValue(s.sum)}"></label>
        <div class="ln"><span class="soft">How</span>${ui.seg((s.pay ? ['UPI or bank', 'Cash'] : ['Cash', 'UPI or bank']), s.linked && !s.pay ? 1 : 0).replace(/<button /g, () => '<button ')}</div>
        <button class="ln" data-when><span class="soft">Date</span><b class="b">Today</b></button><label class="ln"><span class="soft">Note</span><input placeholder="Optional"></label>${s.linked ? `<button class="ln" data-open="settle-payment"><span class="soft">Linked payment</span><b class="b">${money(s.linked.amount)}, ${s.linked.day} Dec</b></button>` : ''}</div>
        ${ui.sec('Clears')}<div class="ln tn"><span>${last.t}, ${last.d}</span><b class="b">${money(last.amt)}</b></div><div class="ln tn"><span class="soft">Balance now</span><span>${money(s.sum)}</span></div><div class="ln tn" style="border-bottom:3px double var(--ink)"><b class="b">Left after this</b><b class="b" data-left>${money(0)}</b></div>
        <p class="s mt8" data-err></p>${ui.foot(splitsGoBtn(s))}`; },
      mount(el) { const s = splitsS(), keys = s.pay ? ['link', 'cash'] : ['cash', 'link'];
        el.querySelectorAll('.seg button').forEach((b, i) => { b.dataset.way = keys[i]; if (keys[i] === 'link' && !s.linked) b.dataset.open = 'settle-payment'; });
        splitsSettling(el, sum => { el.querySelector('[data-left]').innerHTML = money(Math.max(0, s.sum - sum)); }); } },
    { name: 'Keypad', note: 'The amount is the screen; change it with your thumb.', cls: 'fixed',
      html: () => { const s = splitsS(); return `${ui.top(`Settle up with ${s.first}`)}<div style="margin:auto 0;text-align:center"><p class="soft">${s.pay ? `You owe ${money(s.sum)}` : `${s.first} owes you ${money(s.sum)}`}</p><p class="mt16">${ui.amount(splitsValue(s.sum))}</p><p class="s mt12" data-err style="min-height:20px"></p></div>
        <div class="fx" style="justify-content:center">${ui.seg((s.pay ? ['UPI or bank', 'Cash'] : ['Cash', 'UPI or bank']), s.linked && !s.pay ? 1 : 0)}</div><div class="mt12">${ui.keypad()}</div><div class="mt12">${splitsGoBtn(s)}</div>`; },
      mount(el) { const s = splitsS(), keys = s.pay ? ['link', 'cash'] : ['cash', 'link'];
        el.querySelectorAll('.seg button').forEach((b, i) => { b.dataset.way = keys[i]; if (keys[i] === 'link' && !s.linked) b.dataset.open = 'settle-payment'; });
        splitsSettling(el); } },
  ],
});

/* ---------- link a real payment ---------- */
const splitsPickData = () => {
  const s = splitsS(), rows = [...(s.pay ? spentRows : gotRows)].sort((a, b) => b.day - a.day);
  const best = rows.find(p => p.amount === s.sum && p.name.startsWith(s.first));
  const used = p => !s.pay && p.name === 'Riya Shah';
  return { s, best, rows: rows.filter(p => p !== best).slice(0, 7), used, over: p => (p.amount >= s.sum ? `use ${money(s.sum)}` : 'part of it') };
};
const splitsPickAttr = p => `data-pick="${p.id}" data-go="settle" data-say="Payment linked"`;
const splitsPickRow2 = (d, p) => (d.used(p) ? ui.row({ tile: ui.tile(p), title: esc(p.name), sub: `${p.day} Dec · already used`, end: money(p.amount), say: 'Already used for an earlier settle-up' })
  : ui.row({ tile: ui.tile(p), title: esc(p.name), sub: `${p.day} Dec, ${p.time}`, end: money(p.amount) }).replace('<button', `<button ${splitsPickAttr(p)}`));
const splitsNoBest = d => `<p class="p">No ${d.s.pay ? `payment to ${d.s.first}` : `payment from ${d.s.first}`} for ${money(d.s.sum)} yet. Pick another, or just type the amount.</p>`;
sheet('settle-payment', {
  title: 'Pick a payment', group: 'Splits', over: 'settle', tall: true,
  alts: [
    { name: 'Suggested first', note: 'The likely match on top, then everything recent.',
      html: () => { const d = splitsPickData(); return `${ui.find('Search all payments')}${d.best ? `${ui.sec('Suggested')}<div style="border-block:1px solid var(--ink)">${splitsPickRow2(d, d.best)}</div>` : `<div class="mt16">${splitsNoBest(d)}</div>`}${ui.sec(d.s.pay ? 'Your payments' : 'Money received')}${d.rows.map(p => splitsPickRow2(d, p)).join('')}`; } },
    { name: 'Is it this one?', note: 'The match is asked as a yes or no; others wait below.',
      html: () => { const d = splitsPickData(), p = d.best || d.rows[0]; return `${ui.ask('Balance', `<p class="s">${d.best ? 'Looks like the one' : 'Most recent'}</p><p class="mt36">${ui.num(p.amount, 'n74')}</p><p class="say m mt12">${d.s.pay ? 'to' : 'from'} ${esc(p.name)}, ${p.day} Dec</p><div class="mt24"><button class="btn full w" ${splitsPickAttr(p)}>Use this payment</button></div>`)}
        <button class="go mt16" data-other style="display:block;margin-inline:auto">Show other payments</button><div data-rest hidden>${d.rows.filter(x => x !== p).map(x => splitsPickRow2(d, x)).join('')}</div><button class="go soft" data-close style="display:block;margin-inline:auto">No payment, type the amount</button>`; },
      mount(el) { el.querySelector('[data-other]').onclick = e => { el.querySelector('[data-rest]').hidden = false; e.currentTarget.hidden = true; el.scrollTop = 240; }; } },
    { name: 'Match table', note: 'Each payment with how much of it would be used.',
      css: `.g { display: grid; grid-template-columns: 52px 1fr 76px 76px; gap: 8px; align-items: center; width: 100%; min-height: 52px; border-bottom: 1px solid var(--line); font-size: 15px; } .g > :nth-child(n+3) { text-align: right; } .hd { min-height: 32px; font-size: 13px; color: var(--soft); border-color: var(--ink); } .hit { background: var(--press); box-shadow: 0 0 0 8px var(--press); border-radius: 2px; }`,
      html: () => { const d = splitsPickData(), all = [...(d.best ? [d.best] : []), ...d.rows];
        return `<p class="p">To clear ${money(d.s.sum)} with ${d.s.first}.</p>${ui.find('Search all payments')}<div class="mt12"><div class="g hd"><span>Date</span><span>${d.s.pay ? 'Paid to' : 'From'}</span><span>Amount</span><span>Used</span></div>${all.map(p => `<button class="g row tn ${p === d.best ? 'hit' : ''}" style="min-height:52px" ${d.used(p) ? 'data-say="Already used for an earlier settle-up"' : splitsPickAttr(p)}><span class="soft">${p.day} Dec</span><span style="overflow:hidden;white-space:nowrap;text-overflow:ellipsis">${esc(p.name)}</span><span>${money(p.amount)}</span><span class="${d.used(p) ? 'soft' : 'b'}">${d.used(p) ? 'used' : money(Math.min(p.amount, d.s.sum))}</span></button>`).join('')}</div>`; } },
    { name: 'One at a time', note: 'Flip through payments until you see the right one.',
      css: `height: 100%; display: flex; flex-direction: column;`,
      html: () => `<div style="margin:auto 0;text-align:center" data-spot></div><div class="fx g8">${ui.btn('Newer', { flex: 1, cls: 'pv' })}${ui.btn('Older', { flex: 1, cls: 'nx' })}</div><div class="mt8" data-use></div>`,
      mount(el) { const d = splitsPickData(), list = [...(d.best ? [d.best] : []), ...d.rows].filter(p => !d.used(p)); let i = 0;
        const paint = () => { const p = list[i];
          el.querySelector('[data-spot]').innerHTML = `${ui.tile(p, 'lg').replace('class="tile', 'style="margin:auto" class="tile')}<p class="num mt24" style="font-size:72px">${money(p.amount)}</p><p class="say m mt16">${d.s.pay ? 'to' : 'from'} ${esc(p.name)}</p><p class="p mt8">${p.day} Dec, ${p.time}</p><p class="s mt16">${p === d.best ? 'Same amount and same name' : `${i + 1} of ${list.length}`}</p>`;
          el.querySelector('[data-use]').innerHTML = `<button class="btn full w" ${splitsPickAttr(p)}>Use this payment</button>`;
          el.querySelector('.pv').disabled = !i; el.querySelector('.nx').disabled = i === list.length - 1; };
        el.querySelector('.pv').onclick = () => { i--; paint(); }; el.querySelector('.nx').onclick = () => { i++; paint(); }; paint(); } },
  ],
});

/* ---------- one settled payment ---------- */
const splitsPaid = gotRows.find(p => p.name === 'Riya Shah');
const splitsCleared = splitsHistory.riya.slice(0, 2);
const splitsDel = () => ui.btn('Delete settle-up', { kind: 'bad', wide: 1, open: 'dlg-delete-settlement' });
screen('settlement', {
  title: 'Settle-up', group: 'Splits', from: 'person',
  alts: [
    { name: 'Receipt of it', note: 'Amount, facts and the real payment behind it.',
      html: () => `${ui.top('Settle-up')}<p class="soft mt24">Riya paid you</p><p class="mt8">${ui.num(splitsPaid.amount, 'n74')}</p><div class="mt24">${ui.fact('Date', 'Wed 9 Dec')}${ui.fact('Recorded by', 'You')}${ui.fact('Note', 'Diwali dinner and the movie')}</div>
        ${ui.sec('Linked payment')}${ui.row({ tile: ui.tile({ name: 'Riya' }, 'face'), title: 'Riya Shah', sub: `9 Dec, ${splitsPaid.time} · UPI`, end: money(splitsPaid.amount), chevron: 1, go: 'txn-received' })}<p class="s mt8">All of this payment was used here, so it does not count as income.</p><div class="mt36">${splitsDel()}</div>` },
    { name: 'All square', note: 'A silk card marks that the two of you got even.', css: splitsOnCard,
      html: () => `${ui.top('Settle-up')}<div class="mt8">${ui.ask('Linked', `<div class="fx g12">${ui.face('riya')}<b class="b">Riya Shah</b></div><p class="say xl" style="margin-top:96px">All square</p><p class="mt16">${ui.num(splitsPaid.amount, 'n60')}</p><p class="p mt8">Riya paid you on 9 Dec</p>`)}</div>
        <div class="mt16">${ui.row({ tile: ui.tile({ icon: 'link' }), title: 'Linked payment', sub: `Riya Shah · ${money(splitsPaid.amount)} · 9 Dec`, chevron: 1, go: 'txn-received' })}${ui.row({ tile: ui.tile({ icon: 'person' }), title: 'History with Riya', sub: 'Every split and settle-up', chevron: 1 }).replace('<button', '<button data-go="person" data-who="riya"')}</div><div class="mt24">${splitsDel()}</div>` },
    { name: 'Voucher', note: 'What the money cleared, line by line, adding up.',
      css: `.ln { display: flex; justify-content: space-between; align-items: center; width: 100%; min-height: 48px; border-bottom: 1px solid var(--line); gap: 16px; font-size: 15px; } .tot { border-bottom: 3px double var(--ink); }`,
      html: () => `${ui.top('Settle-up')}<div class="mt12" style="border-top:1px solid var(--ink)">${[['From', 'Riya Shah'], ['To', 'You'], ['Date', '9 Dec 2026'], ['Recorded by', 'You']].map(([a, b]) => `<div class="ln"><span class="soft">${a}</span><b class="b">${b}</b></div>`).join('')}</div>
        ${ui.sec('Cleared')}${splitsCleared.map(h => `<button class="ln tn" data-go="split-detail"><span>${h.t}<span class="s"> · ${h.d}</span></span><b class="b">${money(h.amt)}</b></button>`).join('')}<div class="ln tot tn"><b class="b">Paid</b><b class="b">${money(splitsPaid.amount)}</b></div>
        ${ui.sec('Linked payment')}<button class="ln tn" data-go="txn-received"><span>UPI from Riya Shah<span class="s"> · ${splitsPaid.time}</span></span><b class="b">${money(splitsPaid.amount)}</b></button><div class="mt36">${splitsDel()}</div>` },
    { name: 'Just the fact', note: 'One sentence fills the screen; details open on request.', cls: 'fixed',
      html: () => `${ui.top('Settle-up')}<div style="margin:auto 0;text-align:center">${ui.face('riya', 'lg').replace('class="tile', 'style="margin:auto" class="tile')}<p class="say m mt24">Riya paid you</p><p class="num mt16" style="font-size:84px">${money(splitsPaid.amount)}</p><p class="p mt16">Wed 9 Dec, by UPI</p></div>
        <div data-d hidden>${ui.fact('Note', 'Diwali dinner and the movie')}${ui.fact('Recorded by', 'You')}${ui.fact('Linked payment', `Riya, ${money(splitsPaid.amount)}`, { go: 'txn-received' })}<div class="mt12">${splitsDel()}</div></div><button class="go" data-more style="align-self:center">Details</button>`,
      mount(el) { el.querySelector('[data-more]').onclick = e => { const d = el.querySelector('[data-d]'); d.hidden = !d.hidden; e.currentTarget.textContent = d.hidden ? 'Details' : 'Hide details'; }; } },
  ],
});

/* ---------- receipt photo ---------- */
const splitsItems = [['Kingfish thali x2', 118000], ['Prawn curry rice', 56000], ['Chicken cafreal', 62000], ['Poi bread x4', 20000], ['Drinks', 115000], ['Bebinca x2', 48000]];
/** A drawn thermal receipt. It stays paper-coloured in both themes. */
const splitsReceipt = (extra = '') => { const sub = splitsItems.reduce((t, [, v]) => t + v, 0), gst = Math.round(sub * .05), total = SPLITS[0].total;
  const ln = (a, b, c = '') => `<div style="display:flex;justify-content:space-between;gap:12px;padding:3px 0;${c}"><span>${a}</span><span>${b}</span></div>`, rule = '<div style="border-top:1.5px dashed currentColor;opacity:.4;margin:10px 0"></div>';
  return `<div class="rc" style="${isPaper() ? 'background:var(--raised);color:var(--ink);border:1px solid var(--line)' : 'background:var(--ink);color:var(--page)'};padding:24px 22px;font:400 13px/1.5 ui-monospace,Menlo,monospace;border-radius:3px;${extra}"><div style="text-align:center"><b style="font-size:16px">Sea Breeze Shack</b><br>Anjuna beach road, Goa<br>20 Dec 2026, 9:14 pm · Table 7</div>${rule}${splitsItems.map(([n, v]) => ln(n, (v / 100).toFixed(2))).join('')}${rule}${ln('Subtotal', (sub / 100).toFixed(2))}${ln('GST 5%', (gst / 100).toFixed(2))}${ln('Round off', ((total - sub - gst) / 100).toFixed(2))}${rule}${ln('Total', money(total), 'font-size:18px;font-weight:700')}${rule}<div style="text-align:center">Paid by UPI. Come again.</div></div>`; };
const splitsPhotoTop = title => `<header class="fx g8" style="min-height:48px">${ui.ib('close', 'Close photo', { back: true }).replace('class="ib ', 'style="margin-left:-12px" class="ib ')}<b class="b f1" style="font-size:17px">${title}</b>${ui.ib('share', 'Share photo', { say: 'Photo ready to share' }).replace('class="ib ', 'style="margin-right:-12px" class="ib ')}</header>`;
screen('photo-view', {
  title: 'Receipt photo', group: 'Splits', from: 'split-detail',
  alts: [
    { name: 'Full view', note: 'The receipt alone, whole, with share and close.', cls: 'fixed',
      html: () => `${splitsPhotoTop('Beach shack dinner')}<div style="margin:auto 8px">${splitsReceipt()}</div><p class="s mid">Added by you, 20 Dec</p>` },
    { name: 'On the table', note: 'The receipt lies on silk with the split under it.', cls: 'full',
      css: `height: 100%; position: relative; color: #140a04; > canvas.silk { position: absolute; inset: 0; } .in { position: relative; height: 100%; display: flex; flex-direction: column; padding: 54px 20px 24px; } .in > header { color: #140a04; } .card { background: var(--page); color: var(--ink); width: 100%; min-height: 76px; }`,
      html: () => `<div style="position:absolute;inset:0;${ui.dye('Food')}background:var(--dye2)">${ui.silk('Food')}</div><div class="in">${splitsPhotoTop('Beach shack dinner')}<div style="margin:auto 14px;rotate:-2deg">${splitsReceipt()}</div>
        <button class="card fx bt" data-go="split-detail" style="padding:14px 20px"><span><b class="b">Split 4 ways</b><br><span class="s">You get back ${money(SPLITS[0].total - SPLITS[0].share)}</span></span><span class="num n32">${money(SPLITS[0].share)} <span class="s">each</span></span></button></div>` },
    { name: 'Read lines', note: 'The bill typed out next to who shares it, to check the total.',
      css: `.ln { display: flex; justify-content: space-between; align-items: center; min-height: 44px; border-bottom: 1px solid var(--line); font-size: 15px; gap: 12px; } .th { height: 190px; overflow: hidden; position: relative; display: block; width: 100%; border-radius: var(--r-tile); -webkit-mask: linear-gradient(currentColor 60%, transparent); mask: linear-gradient(currentColor 60%, transparent); } .th > div { margin: 0 24px; }`,
      html: () => `${splitsPhotoTop('Receipt')}<button class="th mt8" data-all aria-label="Show the whole photo"><div>${splitsReceipt()}</div></button>
        ${ui.sec('On the bill', money(SPLITS[0].total))}${splitsItems.map(([n, v]) => `<div class="ln tn"><span>${n}</span><span>${money(v)}</span></div>`).join('')}<div class="ln tn"><span class="soft">Tax and round off</span><span>${money(SPLITS[0].total - splitsItems.reduce((t, [, v]) => t + v, 0))}</span></div>
        ${ui.sec('Split equally', '4 people')}${['You', 'Riya Shah', 'Dev Patel', 'Meera Nair'].map(n => `<div class="ln tn"><span>${n}</span><b class="b">${money(SPLITS[0].share)}</b></div>`).join('')}<div class="mt24">${ui.btn('Open the split', { wide: 1, go: 'split-detail' })}</div>`,
      mount(el) { el.querySelector('[data-all]').onclick = e => { const t = e.currentTarget, open = t.style.height === 'auto'; t.style.height = open ? '' : 'auto'; t.style.mask = t.style.webkitMask = open ? '' : 'none'; }; } },
    { name: 'Zoom in', note: 'Tap to magnify where you are looking; photos swipe.', cls: 'fixed',
      css: `.vp { flex: 1; min-height: 0; overflow: hidden; display: grid; align-items: center; margin-inline: -20px; padding: 0 34px; cursor: zoom-in; } .vp > div { transition: transform .25s; }`,
      html: () => `${splitsPhotoTop('Photo 1 of 2')}<button class="vp" aria-label="Zoom the photo"><div>${splitsReceipt()}</div></button><div class="fx g8" style="justify-content:center">${['Bill', 'UPI proof'].map((t, i) => ui.chip(t, { on: !i, one: 'ph' })).join('')}</div>`,
      mount(el) { const vp = el.querySelector('.vp'), pic = vp.firstElementChild;
        vp.onclick = e => { const big = !pic.style.transform, r = vp.getBoundingClientRect(); pic.style.transformOrigin = `${e.clientX - r.left}px ${e.clientY - r.top}px`; pic.style.transform = big ? 'scale(1.9)' : ''; vp.style.cursor = big ? 'zoom-out' : 'zoom-in'; };
        el.querySelectorAll('.chip').forEach((c, i) => c.addEventListener('click', () => { el.querySelector('header b').textContent = `Photo ${i + 1} of 2`; pic.style.transform = '';
          pic.innerHTML = i ? `<div class="card mid" style="padding:40px 20px"><p class="soft">Paid to Sea Breeze Shack</p><p class="mt16">${ui.num(SPLITS[0].total, 'n60')}</p><p class="p mt16">20 Dec, 9:16 pm · UPI, successful</p></div>` : splitsReceipt(); })); } },
  ],
});
