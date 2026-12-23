// Home's other pages: reading, error, the + sheet, inbox, calendar, a day, just paid, today, balance checks.
const hmRows = day => spentRows.filter(p => p.day === day).slice().reverse();
const hmCount = (n, word = 'payment') => `${n} ${word}${n === 1 ? '' : 's'}`;
const hmDate = d => `${dayName(d)} ${d} Dec`;
const hmToday = hmRows(TODAY);
/** The middle day of the month so far: what a usual day costs, rent day and all. */
const hmUsual = (() => { const t = Array.from({ length: TODAY - 1 }, (_, i) => dayTotal(i + 1)).sort((a, b) => a - b); return Math.round(t[Math.floor(t.length / 2)] / 100) * 100; })();
const hmDiff = dayTotal(TODAY) - hmUsual;
const hmVersus = () => `${money(Math.abs(hmDiff))} ${hmDiff < 0 ? 'less' : 'more'} than a usual day`;
const hmBusiest = Array.from({ length: TODAY }, (_, i) => i + 1).sort((a, b) => dayTotal(b) - dayTotal(a))[1]; // second, so rent day does not always win
const hmBy = rows => [...new Set(rows.map(p => p.category))].map(c => ({ category: c, amount: add(rows.filter(p => p.category === c)) })).sort((a, b) => b.amount - a.amount);
const hmShare = (rows, h = 10) => `<div style="display:flex;gap:2px;height:${h}px" role="img" aria-label="Share of each category">${hmBy(rows).map(c => `<i style="${ui.dye(c.category)}background:var(--dye);flex:${c.amount};min-width:3px"></i>`).join('')}</div>`;
/** A small table line: label, then right-aligned cells. */
const hmLine = (cells, cols, o = {}) => `<${o.go || o.open || o.say ? 'button' : 'div'} class="tn ${o.cls || ''}" style="display:grid;grid-template-columns:${cols};gap:12px;align-items:center;width:100%;min-height:${o.h || 44}px;border-bottom:1px solid var(--line);font-size:15px"${ui.to(o)}>${cells.join('')}</${o.go || o.open || o.say ? 'button' : 'div'}>`;
const hmCut = 'overflow:hidden;text-overflow:ellipsis;white-space:nowrap;min-width:0';
const hmT = (t, extra = '') => `<span style="${hmCut};${extra}">${t}</span>`;
const hmR = (t, extra = '') => `<span style="text-align:right;${extra}">${t}</span>`;
const hmStack = 'display:flex;flex-direction:column;min-height:100%';

/* ---------- home, while reading ---------- */
screen('home-reading', {
  title: 'Home, reading messages', group: 'Home', tab: 'Home',
  alts: [
    { name: 'Listening line', note: 'A moving line and one sentence until every total is right.', cls: 'fixed',
      html: () => `${homeTop()}<div style="margin:auto 0"><p class="soft">December</p><h1 class="say xl mt8">Reading your messages</h1><div class="mt36" style="min-height:64px">${ui.wait('')}</div><p class="p mt16" style="font-size:17px">Totals appear when Fincy has read them all.</p></div><p class="s">Messages are read on this phone. Their text never leaves it.</p>` },
    { name: 'Progress card', note: 'A coloured card counts the messages as they go.', cls: 'fixed',
      html: () => `${homeTop()}<div style="margin:16px -8px 0">${ui.ask('~Subscriptions', `<div class="grow"><p class="b">Reading your messages</p><p class="num mt12" style="font-size:66px">809</p><p class="s mt8">of 1,284 read</p><div class="mt16" style="height:4px;background:var(--ask-line);border-radius:2px"><i style="display:block;height:4px;width:63%;background:var(--ask-ink);border-radius:2px"></i></div><p class="p mt16">Totals appear when Fincy has read them all.</p></div>`, 'min-height:360px')}</div>
        <div class="grow">${ui.row({ tile: ui.tile({ icon: 'plus' }), title: 'Add a payment', sub: 'Cash does not send a message', go: 'add', chevron: 1 })}${ui.row({ tile: ui.tile({ icon: 'target' }), title: 'Set a budget meanwhile', sub: 'It fills up once reading ends', go: 'budget-new', chevron: 1 })}</div>` },
    { name: 'Bank by bank', note: 'Shows which bank is done, so you know what is still coming.', cls: 'fixed',
      css: `.bar { height: 3px; background: var(--line); margin-top: 8px; } .bar i { display: block; height: 3px; background: var(--ink); } .bk2 { padding: 14px 0; border-bottom: 1px solid var(--line); }`,
      html: () => `${homeTop()}<h1 class="say mt16">Reading your messages</h1><p class="p mt8">Totals appear when Fincy has read them all.</p>
        <div class="mt24" style="border-top:1px solid var(--ink)">${[['HDFC Bank ••4821', 'Done', 1], ['slice ••0937', 'Done', 1], ['ICICI Bank ••7710', 'Reading', .46], ['Other senders', 'Waiting', 0]].map(([n, s, v]) => `<div class="bk2"><div class="fx bt g12"><span class="b" style="${hmCut}">${n}</span><span class="s">${s}</span></div><div class="bar"><i style="width:${v * 100}%"></i></div></div>`).join('')}</div>
        <div class="fx bt mt16 s tn"><span>809 of 1,284 messages</span><span>About a minute left</span></div>
        <div class="grow">${ui.btn('Which banks Fincy reads', { wide: 1, go: 'banks-supported' })}</div>` },
    { name: 'Big percent', note: 'Only how far along it is, very large.', cls: 'fixed',
      css: `.tube { height: 150px; display: flex; align-items: end; gap: 4px; } .tube i { flex: 1; height: var(--h); background: var(--line); border-radius: 2px; } .tube i.on { background: var(--ink); }`,
      html: () => `${homeTop()}<div style="margin:auto 0;text-align:center" role="status"><p class="soft">Reading your messages</p><p class="num mt12" style="font-size:128px">63<span style="font-size:48px">%</span></p>
        <div class="tube mt36" aria-hidden="true">${Array.from({ length: 36 }, (_, i) => `<i class="${i < 23 ? 'on' : ''}" style="--h:${24 + (i * 37 % 61) + (i % 5) * 12}px"></i>`).join('')}</div></div><p class="p mid">Totals appear when Fincy has read them all.</p>` },
    { name: 'Rising line', note: 'The line fills and grows as the percentage beside it climbs.', cls: 'fixed',
      css: `.rl { display: flex; align-items: center; gap: 12px; height: 76px; } .ls { flex: 1; min-width: 0; height: 100%; display: flex; align-items: center; justify-content: space-between; } .ls i { width: 2px; height: 4px; border-radius: 1px; background: var(--faint); transition: height .9s cubic-bezier(.2,.8,.2,1), background .4s; } .ls i.on { background: var(--ink); animation: wv 1.3s infinite ease-in-out; transform: scaleY(.35); } .pc { flex: none; min-width: 92px; text-align: right; } @media (prefers-reduced-motion: reduce) { .ls i.on { transform: none; } }`,
      html: () => `${homeTop()}<div style="margin:auto 0"><p class="soft">December</p><h1 class="say xl mt8" data-head>Reading your messages</h1>
        <div class="rl mt36"><div class="ls" aria-hidden="true">${Array.from({ length: 34 }, (_, i) => `<i style="animation-delay:${-(i * 37 % 13) / 10}s"></i>`).join('')}</div><span class="pc">${ui.odo(8, 'n44', '%')}</span></div>
        <p class="s tn mt8" data-count></p><p class="p mt16" style="font-size:17px" data-words>Totals appear when Fincy has read them all.</p></div><div data-foot><p class="s">Messages are read on this phone. Their text never leaves it.</p></div>`,
      mount(el, { still }) {
        const lines = [...el.querySelectorAll('.ls i')], odo = el.querySelector('.odo'), flat = still || STILL;
        const paint = v => {
          const on = Math.round(lines.length * v / 100), tall = 10 + 62 * v / 100;
          lines.forEach((l, i) => { const lit = i < on; l.classList.toggle('on', lit); l.style.height = lit ? Math.round(tall * (flat ? [.45, .8, .6, 1, .7][(i * 7) % 5] : 1)) + 'px' : ''; if (flat) l.style.transform = 'none'; });
          setOdo(odo, v);
          el.querySelector('[data-count]').textContent = `${Math.round(1284 * v / 100).toLocaleString('en-IN')} of 1,284 messages`;
        };
        if (still) return paint(63);
        // Uneven on purpose: some messages take longer than others. About 14 seconds in all.
        const steps = [[11, 500], [17, 900], [19, 700], [26, 600], [34, 900], [37, 1100], [41, 600], [52, 800], [55, 1000], [63, 700], [64, 900], [72, 600], [80, 800], [83, 1100], [91, 700], [96, 900], [99, 600], [100, 800]];
        const next = i => setTimeout(() => {
          if (!el.isConnected) return;
          paint(steps[i][0]);
          if (i < steps.length - 1) return next(i + 1);
          el.querySelector('[data-head]').textContent = 'All messages read';
          el.querySelector('[data-words]').innerHTML = `December is ready: ${money(SPENT)} spent.`;
          el.querySelector('[data-foot]').innerHTML = ui.btn('See December', { kind: 'full', wide: 1, go: 'home' });
        }, steps[i][1]);
        paint(8); next(0);
      } },
  ],
});

/* ---------- home could not load ---------- */
const hmRetry = (o = {}) => ui.btn('Try again', { kind: 'full', go: 'home', say: 'Loading again', ...o });
const hmErrTitle = 'Could not load your transactions', hmErrBody = 'Something went wrong reading the data on this phone.';
screen('home-error', {
  title: 'Home could not load', group: 'Home', tab: 'Home',
  alts: [
    { name: 'Plain words', note: 'Says what happened and offers to try again.', cls: 'fixed',
      html: () => `${homeTop()}<div class="grow"><div style="height:1px;background:var(--line);margin-bottom:28px"></div><h1 class="say">${hmErrTitle}</h1><p class="p mt12">${hmErrBody}</p><div class="col g8 mt24">${hmRetry({ wide: 1 })}${ui.btn('Get help', { wide: 1, go: 'help' })}</div></div>` },
    { name: 'Red card', note: 'A coloured card carries the problem and the fix.', cls: 'fixed',
      html: () => `${homeTop()}<div style="margin:auto -8px">${ui.ask('~Rent', `<div class="grow"><h1 class="say xl">${hmErrTitle}</h1><p class="p mt16">${hmErrBody}</p><div class="fx g8 mt24">${hmRetry({ flex: 1 })}${ui.btn('Get help', { go: 'help' })}</div></div>`, 'min-height:420px')}</div>` },
    { name: 'What is safe', note: 'Lists what is affected and what is not.', cls: 'fixed',
      html: () => `${homeTop()}<h1 class="say mt24">${hmErrTitle}</h1><p class="p mt8">${hmErrBody}</p>
        <div class="mt24" style="border-top:1px solid var(--ink)">${hmLine([hmT('Bank messages'), hmR('Untouched', 'color:var(--soft)')], '1fr auto', { h: 52 })}${hmLine([hmT('Saved payments'), hmR('Not loading', 'color:var(--danger)')], '1fr auto', { h: 52 })}${hmLine([hmT('December totals'), hmR('Hidden for now', 'color:var(--soft)')], '1fr auto', { h: 52 })}${hmLine([hmT('Splits'), hmR('Working', 'color:var(--soft)')], '1fr auto', { h: 52, go: 'splits' })}</div>
        <div class="grow col g8">${hmRetry({ wide: 1 })}${ui.btn('Get help', { wide: 1, go: 'help' })}</div>` },
    { name: 'Blank total', note: 'The total you expected, shown empty, with one button.', cls: 'fixed',
      html: () => `${homeTop()}<div style="margin:auto 0;text-align:center"><p class="soft">Spent in December</p><p class="num mt16" style="font-size:96px;color:var(--faint)">₹ –</p><h2 class="mt24">${hmErrTitle}</h2><p class="p mt8" style="max-width:290px;margin-inline:auto">${hmErrBody}</p></div><div class="col g8">${hmRetry({ wide: 1 })}${ui.btn('Get help', { wide: 1, kind: 'text', go: 'help' })}</div>` },
  ],
});

/* ---------- the + sheet ---------- */
const hmRecent = () => hmToday.slice(0, 3);
const HM_ADD = [['plus', 'Add a payment', 'Cash or anything Fincy missed', 'add'], ['income', 'Add money received', 'Salary, refunds, from a friend', 'add-received'], ['split', 'Split a bill', 'Share a payment with people', 'split-payment'], ['file', 'Import a statement', 'Bring in older months', 'statement-import']];
sheet('chooser', {
  title: 'Add or split', group: 'Home', over: 'home',
  alts: [
    { name: 'Plain list', note: 'Four actions, one under another, each with a line of help.',
      css: `.row + .row { border-top: 1px solid var(--line); }`,
      html: () => HM_ADD.map(([i, t, s, go]) => ui.row({ tile: ui.tile({ icon: i }), title: t, sub: s, go, chevron: 1 })).join('') },
    { name: 'Split first', was: 'Scan first', note: 'Splitting a bill leads; the other three are large tiles.',
      css: `.g { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; margin-top: 8px; } .g button { min-height: 100px; padding: 16px; border-radius: var(--r-card); background: var(--press); display: flex; flex-direction: column; justify-content: space-between; gap: 14px; font-weight: 500; font-size: 15px; } .g button:last-child { grid-column: 1 / -1; flex-direction: row; justify-content: flex-start; align-items: center; min-height: 68px; } .sc { display: block; width: 100%; } .sc .ask { min-height: 150px; }`,
      html: () => `<button class="sc" data-go="split-payment" aria-label="Split a bill">${ui.ask('~Transport', `<div style="align-self:flex-end">${ui.icon('split')}</div><div class="grow"><p class="say m">Split a bill</p><p class="s mt4">Share a payment with people.</p></div>`)}</button>
        <div class="g">${HM_ADD.filter(a => a[3] !== 'split-payment').map(([i, t, , go]) => `<button data-go="${go}">${ui.icon(i)}<span>${t}</span></button>`).join('')}</div>` },
    { name: 'Split in one', note: 'Your newest payments are ready to split with one tap.', tall: 1,
      html: () => `<div class="fx bt"><h3 class="s">Split a recent payment</h3><button class="go s" data-go="split-payment">Another one</button></div>
        ${hmRecent().map(p => ui.row({ tile: ui.tile(p), title: esc(p.name), sub: `${p.time} · ${money(p.amount)}`, after: `<span class="s b fx g4">${ui.icon('split', 1)}Split</span>`, go: 'split-who' })).join('')}
        <div class="mt16" style="border-top:1px solid var(--ink)">${HM_ADD.filter(a => a[3] !== 'split-payment').map(([i, t, , go]) => hmLine([ui.icon(i, 1), hmT(t), ui.icon('next', 1)], '18px 1fr 18px', { go, h: 52 })).join('')}</div>` },
    { name: 'Amount first', note: 'Type the amount, then say what it was.', tall: 1,
      html: () => `<p class="mid mt8">${ui.amount('0', 'n74')}</p><div class="mt12">${ui.keypad()}</div>
        <div class="fx g8 mt12">${ui.btn('I spent it', { kind: 'full', flex: 1, go: 'add' })}${ui.btn('I got it', { flex: 1, go: 'add-received' })}${ui.btn('Split', { flex: 1, go: 'split-who' })}</div>
        <div class="mid mt12">${ui.btn('Import a statement', { kind: 'text', icon: 'file', go: 'statement-import' })}</div>` },
  ],
});

/* ---------- inbox ---------- */
const hmShop = () => spentOn('Shopping') - BUDGETS.find(b => b.category === 'Shopping').limit;
const hmBig = () => spentRows.find(p => p.name === 'Myntra');
const HM_NOTES = () => [
  { kind: 'Split', icon: 'users', dye: '~Transport', title: 'Karan added you to a split', body: 'Say yes and it shows in Splits.', when: '9:12 am', day: 'Today', unread: 1, go: 'invites', act: 'See invite' },
  { kind: 'Balance', icon: 'wallet', dye: '~Shopping', title: `${money(48000)} more in slice than Fincy saw`, body: 'Between 20 and 21 Dec. Money received?', when: '8:00 am', day: 'Today', unread: 1, go: 'balance-checks', act: 'Check it' },
  { kind: 'Budget', icon: 'target', dye: 'Shopping', title: hmShop() > 0 ? `Shopping is ${money(hmShop())} over budget` : 'Shopping is close to its budget', body: 'You have spent ₹5,146 of ₹5,000.', when: '19 Dec', day: 'Earlier', go: 'budget-detail', act: 'See budget' },
  { kind: 'Unusual', icon: 'warn', dye: 'Health', title: `${money(hmBig().amount)} at Myntra is unusual`, body: 'Much more than you pay in one go.', when: '12 Dec', day: 'Earlier', go: 'txn', act: 'Open payment' },
  { kind: 'Pattern', icon: 'repeat', dye: '~Subscriptions', title: 'New pattern: chai around 1 pm', body: 'Open Insights to say yes or no.', when: '9 Dec', day: 'Earlier', go: 'patterns', act: 'Have a look' },
];
const hmInboxTop = () => ui.top('Inbox', { actions: ui.ib('check', 'Mark all read', { say: 'Marked all read' }) + ui.ib('trash', 'Clear all', { open: 'dlg-clear-inbox' }) });
const hmNoteRow = n => `<button data-go="${n.go}" style="display:flex;gap:14px;width:100%;padding:16px 0;border-bottom:1px solid var(--line)">${ui.tile({ icon: n.icon })}<span class="f1"><span class="${n.unread ? 'b' : ''}" style="display:block;line-height:1.3">${n.title}</span><span class="s" style="display:block;margin-top:4px">${n.body}</span><span class="s" style="display:block;margin-top:4px">${n.when}${n.unread ? ' · New' : ''}</span></span></button>`;
screen('inbox', {
  title: 'Inbox', group: 'Home',
  alts: [
    { name: 'By day', note: 'Today, then earlier; new ones are bold and say so.',
      html: () => `${hmInboxTop()}${['Today', 'Earlier'].map(d => ui.sec(d) + HM_NOTES().filter(n => n.day === d).map(hmNoteRow).join('')).join('')}` },
    { name: 'Lead notice', note: 'The one that needs you most is a card with its button.',
      html: () => { const [a, ...rest] = HM_NOTES(); return `${hmInboxTop()}<div style="margin:12px -8px 0">${ui.ask(a.dye, `<p class="b">${a.kind} · ${a.when}</p><h2 class="say" style="margin-top:80px">${a.title}</h2><p class="p mt8">${a.body}</p><div class="fx g8 mt16">${ui.btn(a.act, { kind: 'full', flex: 1, go: a.go })}${ui.btn('Later', { say: 'Kept for later' })}</div>`)}</div>${ui.sec('Also', '1 new')}${rest.map(hmNoteRow).join('')}`; } },
    { name: 'Register', note: 'Every notice on one screen, sortable into what needs you.',
      css: `.n { display: grid; grid-template-columns: 56px 1fr 18px; gap: 10px; align-items: center; width: 100%; min-height: 60px; border-bottom: 1px solid var(--line); }`,
      html: () => { const list = rows => rows.map(n => `<button class="n" data-go="${n.go}"><span class="s tn">${n.when.replace(' am', '')}</span><span style="min-width:0"><span class="${n.unread ? 'b' : ''}" style="display:block;font-size:15px;${hmCut}">${n.title}</span><span class="s" style="display:block;${hmCut}">${n.kind}${n.unread ? ' · New' : ''}</span></span>${ui.icon('next', 1)}</button>`).join('');
        const all = HM_NOTES();
        return `${hmInboxTop()}<div class="mt12">${ui.seg([{ label: 'All 5', show: 'all' }, { label: 'Needs you', show: 'you' }, { label: 'For your notice', show: 'fyi' }], 0, { wide: 1 })}</div>
          <div class="mt16" style="border-top:1px solid var(--ink)">${ui.panel('all', list(all), true)}${ui.panel('you', list(all.slice(0, 2)))}${ui.panel('fyi', list(all.slice(2)))}</div>
          <p class="s mt16">5 notices, 2 new. Clearing does not delete any payment.</p>`; } },
    { name: 'One by one', note: 'One notice fills the screen; open it or move on.', cls: 'fixed',
      html: () => `${hmInboxTop()}<div data-spot style="${hmStack};flex:1;min-height:0"></div>`,
      mount(el, { go }) {
        const all = HM_NOTES(), spot = el.querySelector('[data-spot]'); let i = 0;
        const paint = () => {
          const n = all[i];
          spot.innerHTML = `<div class="steps mt8">${all.map((_, k) => `<i class="${k <= i ? 'on' : ''}"></i>`).join('')}<span>${i + 1}<u> of ${all.length}</u></span></div>
            <div style="margin:auto 0">${ui.tile({ icon: n.icon, dye: n.dye }, 'lg')}<p class="s mt24">${n.kind} · ${n.when}</p><h2 class="say xl mt8">${n.title}</h2><p class="p mt16" style="font-size:17px">${n.body}</p></div>
            <div class="col g8">${ui.btn(n.act, { kind: 'full', wide: 1, go: n.go })}<button class="btn line w" data-next>${i === all.length - 1 ? 'Back to Home' : 'Next notice'}</button></div>`;
          spot.querySelector('[data-next]').onclick = () => { if (i === all.length - 1) return go('home'); i++; paint(); };
        };
        paint();
      } },
  ],
});

const hmEmptyBody = 'Payments, budget alerts, splits and security notices show up here.';
screen('inbox-empty', {
  title: 'Inbox, nothing new', group: 'Home',
  alts: [
    { name: 'Quiet foot', note: 'Says you are caught up, low on the page.', cls: 'fixed',
      html: () => `${ui.top('Inbox')}<div class="grow"><div style="height:1px;background:var(--line);margin-bottom:28px"></div><h2 class="say xl">All caught up</h2><p class="p mt12">${hmEmptyBody}</p><div class="mt24">${ui.btn('Choose what notifies you', { wide: 1, go: 'set-notifications' })}</div></div>` },
    { name: 'Calm card', note: 'A small celebration on colour.', cls: 'fixed',
      html: () => `${ui.top('Inbox')}<div style="margin:auto -8px">${ui.ask('~Subscriptions', `<div class="grow"><h2 class="say xl">All caught up</h2><p class="p mt16">${hmEmptyBody}</p><div class="fx g8 mt24">${ui.btn('Back to Home', { kind: 'full', flex: 1, go: 'home' })}${ui.btn('Settings', { go: 'set-notifications' })}</div></div>`, 'min-height:420px')}</div>` },
    { name: 'What arrives', note: 'Lists what will land here and where to switch each on.', cls: 'fixed',
      html: () => `${ui.top('Inbox')}<h2 class="say mt24">All caught up</h2><p class="p mt8">These show up here when they happen.</p>
        <div class="mt24" style="border-top:1px solid var(--ink)">${[['Payments', 'As you pay'], ['Budget alerts', 'Near a limit'], ['Splits', 'Invites and settling'], ['Patterns', 'A new routine'], ['Security', 'Sign-ins']].map(([a, b]) => hmLine([hmT(a, 'font-weight:500'), hmR(b, 'color:var(--soft)'), ui.icon('next', 1)], '1fr auto 18px', { go: 'set-notifications', h: 56 })).join('')}</div>
        <div class="grow">${ui.btn('Back to Home', { wide: 1, go: 'home' })}</div>` },
    { name: 'Big zero', note: 'Nothing to read, said with one large figure.', cls: 'fixed',
      html: () => `${ui.top('Inbox')}<div style="margin:auto 0;text-align:center"><p class="num" style="font-size:200px;font-weight:200">0</p><h2 class="say mt16">All caught up</h2><p class="p mt12" style="max-width:290px;margin-inline:auto">${hmEmptyBody}</p></div>${ui.btn('Back to Home', { kind: 'full', wide: 1, go: 'home' })}` },
  ],
});

/* ---------- calendar ---------- */
const hmDayList = d => hmRows(d).map(ui.pay).join('') || `<p class="p" style="padding:20px 0">No spending on ${hmDate(d)}.</p>`;
const hmMonthBar = () => `<div class="fx bt mt8" style="margin-inline:-12px">${ui.ib('back', 'Previous month', { go: 'compare-period' })}<h2>December 2026</h2><button class="ib" disabled aria-label="Next month" style="opacity:.3">${ui.icon('next')}</button></div>`;
/** Makes the month grid pick a day and calls paint(day). */
function hmPick(el, paint, first = TODAY) {
  const days = [...el.querySelectorAll('.month button:not(:disabled)')];
  days.forEach((b, i) => { b.onclick = () => { days.forEach(x => x.removeAttribute('aria-pressed')); b.setAttribute('aria-pressed', 'true'); paint(i + 1); }; });
  paint(first);
}
screen('calendar', {
  title: 'Calendar', group: 'Home', from: 'home',
  alts: [
    { name: 'Month grid', note: 'Tap a day and its payments appear under the month.',
      html: () => `${ui.top('Calendar')}${hmMonthBar()}<div class="mt8">${ui.month({ pick: TODAY })}</div><div data-day></div>`,
      mount(el) { const spot = el.querySelector('[data-day]'); hmPick(el, d => { spot.innerHTML = ui.sec(`${dayName(d)}, ${d} Dec`, money(dayTotal(d))) + hmDayList(d); }); } },
    { name: 'Month on silk', note: 'The month total and busiest day lead the grid.',
      css: `.list { padding: 14px 16px 6px; }`,
      html: () => `${ui.top('Calendar')}<div style="margin:8px -8px 0">${ui.ask('Food', `<p class="b">December 2026</p><p class="num n60 mt24">${money(SPENT)}</p><p class="s mt8">Busiest day: ${hmDate(hmBusiest)} · ${money(dayTotal(hmBusiest))}</p>`)}</div>
        <div class="mt16">${ui.month({ pick: TODAY })}</div><div class="card list mt16" data-day></div><div class="mt16">${ui.btn('Compare with November', { wide: 1, go: 'compare-period' })}</div>`,
      mount(el) { const spot = el.querySelector('[data-day]'); hmPick(el, d => { spot.innerHTML = `<div class="fx bt"><b class="b">${dayName(d)}, ${d} Dec</b><span class="tn b">${money(dayTotal(d))}</span></div>${hmDayList(d)}`; }); } },
    { name: 'Day ledger', note: 'Every day is a line with a bar, newest first.',
      css: `.d { display: grid; grid-template-columns: 58px 1fr 74px; gap: 10px; align-items: center; width: 100%; min-height: 44px; border-bottom: 1px solid var(--line); font-size: 15px; } .d[aria-expanded=true] { border-color: var(--ink); font-weight: 500; } .bar { display: flex; height: 10px; gap: 1px; } .bar i { background: var(--dye); min-width: 2px; } .in { padding: 0 0 8px; border-bottom: 1px solid var(--ink); } .in .row { min-height: 52px; }`,
      html: () => { const top = Math.max(...Array.from({ length: TODAY }, (_, i) => dayTotal(i + 1)).filter(t => t < 1000000));
        return `${ui.top('Calendar')}${hmMonthBar()}<div class="fx bt s tn mt8" style="border-bottom:1px solid var(--ink);padding-bottom:8px"><span>${TODAY} days · ${hmCount(spentRows.length)}</span><span>${money(SPENT)}</span></div>
          ${Array.from({ length: TODAY }, (_, i) => TODAY - i).map(d => `<button class="d tn" data-d="${d}" aria-expanded="${d === TODAY}"><span>${dayName(d)} ${d}</span><span class="bar" style="width:${Math.min(100, dayTotal(d) / top * 100)}%">${hmBy(hmRows(d)).map(c => `<i style="${ui.dye(c.category)}flex:${c.amount}"></i>`).join('')}</span><span class="end">${money(Math.round(dayTotal(d) / 100) * 100)}</span></button><div class="in"${d === TODAY ? '' : ' hidden'}>${d === TODAY ? hmDayList(d) : ''}</div>`).join('')}`; },
      mount(el) { for (const b of el.querySelectorAll('[data-d]')) b.onclick = () => { const box = b.nextElementSibling, shut = !box.hidden; box.hidden = shut; b.setAttribute('aria-expanded', !shut); if (!shut) box.innerHTML = hmDayList(+b.dataset.d); }; } },
    { name: 'One day', note: 'A single day fills the page; slide along the dates.',
      css: `.strip { margin-top: 8px; gap: 6px; scroll-snap-type: none; } .strip button { width: 48px; min-height: 68px; border-radius: var(--r-ctl); display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 2px; } .strip button span { font-size: 12px; color: var(--soft); } .strip [aria-pressed=true] { background: var(--ink); color: var(--page); } .strip [aria-pressed=true] span { color: inherit; }`,
      html: () => `${ui.top('December', { actions: ui.ib('chart', 'Compare months', { go: 'compare-period' }) })}<div class="x strip">${Array.from({ length: TODAY }, (_, i) => i + 1).map(d => `<button data-d="${d}" aria-pressed="${d === TODAY}"><span>${dayName(d)}</span><b class="b tn">${d}</b></button>`).join('')}</div><div data-day></div>`,
      mount(el) {
        const spot = el.querySelector('[data-day]'), strip = el.querySelector('.strip');
        const paint = d => {
          for (const b of strip.children) b.setAttribute('aria-pressed', +b.dataset.d === d);
          spot.innerHTML = `<div class="mid mt36"><p class="soft">${d === TODAY ? 'Today' : `${dayName(d)}, ${d} December`}</p><p class="num mt12" style="font-size:76px">${money(dayTotal(d))}</p><p class="s mt12">${hmCount(hmRows(d).length)}</p></div><div class="mt24">${hmShare(hmRows(d), 6)}</div><div class="mt16">${hmDayList(d)}</div>`;
          strip.scrollLeft = (d - 1) * 54 - strip.clientWidth / 2 + 44;
        };
        for (const b of strip.children) b.onclick = () => paint(+b.dataset.d);
        paint(TODAY);
      } },
  ],
});

/* ---------- one day, as a sheet ---------- */
/** The day picked on Home's wave, if there is one. */
const hmSheetDay = () => +(document.querySelector('#stage [data-says] button')?.textContent.match(/(\d+) Dec/)?.[1] || 12);
/** Draws a day into [data-day] and lets the arrows walk the month. */
function hmDaySheet(body) {
  return (el) => {
    let d = hmSheetDay();
    const paint = () => {
      el.querySelector('[data-day]').innerHTML = body(d);
      el.querySelector('[data-prev]').disabled = d === 1; el.querySelector('[data-next]').disabled = d === TODAY;
      Silk.soon();
    };
    el.querySelector('[data-prev]').onclick = () => { d--; paint(); };
    el.querySelector('[data-next]').onclick = () => { d++; paint(); };
    paint();
  };
}
const hmWalk = () => `<div class="fx g8 mt16"><button class="btn line f" data-prev>${ui.icon('back', 1)}Day before</button><button class="btn line f" data-next>Day after${ui.icon('next', 1)}</button></div>`;
sheet('day-sheet', {
  title: 'One day', group: 'Home', over: 'home',
  alts: [
    { name: 'Total and list', note: 'The day, its total, then each payment.',
      html: () => `<div data-day></div>${hmWalk()}`,
      mount: hmDaySheet(d => `<p class="soft">${dayName(d)}, ${d} December</p><p class="mt8">${ui.num(dayTotal(d), 'n60')}</p><div class="mt12">${hmDayList(d)}</div>`) },
    { name: 'Colour of day', note: 'The card takes the colour of what cost most that day.', head: 'That day',
      html: () => `<div data-day></div>${hmWalk()}`,
      mount: hmDaySheet(d => { const by = hmBy(hmRows(d)); return `<div style="margin-inline:-8px">${ui.ask(by[0]?.category || 'Personal', `<p class="b">${dayName(d)}, ${d} December</p><p class="num n60" style="margin-top:56px">${money(dayTotal(d))}</p><p class="s mt8">${by.length ? `Mostly ${(by[0].category || 'not sorted').toLowerCase()}` : 'Nothing spent'}</p>`)}</div><div class="mt8">${hmDayList(d)}</div>`; }) },
    { name: 'By the clock', note: 'Payments sit on a time line, with a running total.',
      head: 'Through the day',
      html: () => `<div data-day></div>${hmWalk()}`,
      mount: hmDaySheet(d => { let run = 0; const rows = spentRows.filter(p => p.day === d);
        return `<div class="fx bt" style="border-bottom:1px solid var(--ink);padding-bottom:10px"><b class="b">${hmDate(d)}</b><span class="tn b">${money(dayTotal(d))}</span></div>
          ${rows.map(p => { run += p.amount; return hmLine([`<span class="s">${p.time.replace(' ', '&nbsp;')}</span>`, `<span style="min-width:0"><span style="display:block;${hmCut}">${esc(p.name)}</span><span class="s">${p.category || 'Not sorted'}</span></span>`, `<span class="end"><span class="b">${money(p.amount)}</span><br><span class="s">${money(run)}</span></span>`], '62px 1fr auto', { h: 60, go: p.category ? 'txn' : 'txn-unsorted' }); }).join('') || '<p class="p mt16">No spending.</p>'}`; }) },
    { name: 'Share first', note: 'A large total split by category, details below.', head: 'That day',
      css: `.k { display: flex; align-items: center; gap: 8px; min-height: 28px; font-size: 13px; } .k i { width: 10px; height: 10px; border-radius: 3px; background: var(--dye); }`,
      html: () => `<div data-day></div>${hmWalk()}`,
      mount: hmDaySheet(d => `<div class="mid"><p class="num" style="font-size:72px">${money(dayTotal(d))}</p><p class="soft mt12">${dayName(d)}, ${d} December · ${hmCount(hmRows(d).length)}</p></div><div class="mt24">${hmShare(hmRows(d), 56)}</div>
        <div class="fx fw g16 mt12">${hmBy(hmRows(d)).map(c => `<span class="k" style="${ui.dye(c.category)}"><i></i>${c.category || 'Not sorted'} ${money(c.amount)}</span>`).join('')}</div><div class="mt12">${hmDayList(d)}</div>`) },
  ],
});

/* ---------- just paid ---------- */
const hmAsk = () => {
  const find = n => spentRows.find(p => p.name === n && !p.category);
  return [
    { p: find('Ramesh Kumar'), when: 'Yesterday, 9:42 pm', guess: 'Groceries', why: 'You sorted your last 4 this way' },
    { p: find('Imran Khan'), when: 'Yesterday, 6:12 pm', guess: 'Transport', why: 'Looks like a ride home' },
    { p: find('Sunrise Tuition'), when: 'Mon, 8:18 pm', guess: '', why: 'No guess yet' },
  ];
};
const HM_PAIR = () => ({ got: 200000, sent: 140000, net: 60000 });
const hmTotalOpen = () => hmAsk().length + 1;
let hmPicking = 'Imran Khan'; // Whose payment the pick sheet is about.
const hmYes = q => `${q.p.name} is ${q.guess.toLowerCase()}`;
/** Answer buttons shared by the list layouts. Each [data-q] leaves when answered. */
function hmQueue(el, { go, say }) {
  const left = () => el.querySelectorAll('[data-q]').length;
  const drop = row => { row.remove(); for (const c of el.querySelectorAll('[data-left]')) c.textContent = left(); if (!left()) go('just-paid-done'); };
  for (const b of el.querySelectorAll('[data-done]')) b.onclick = () => { say(b.dataset.done); drop(b.closest('[data-q]')); };
  el.addEventListener('click', e => { const name = e.target.closest('[data-q]')?.dataset.q; if (name) hmPicking = name; });
  el.addEventListener('hm-picked', e => { const row = el.querySelector(`[data-q="${e.detail}"]`); if (row) drop(row); });
}
const hmDone = (label, said, cls = 'line', extra = '') => `<button class="btn ${cls} sm ${extra}" data-done="${esc(said)}">${label}</button>`;
const hmPairLine = () => { const x = HM_PAIR(); return `${ui.row({ still: 1, tile: ui.face('riya'), title: 'Riya Shah sent you', sub: '9 Dec, 11:40 am', end: '+' + money(x.got) })}${ui.row({ still: 1, tile: ui.face('riya'), title: 'You sent back', sub: '9 Dec, 6:05 pm', end: '−' + money(x.sent) })}`; };
/** Cards one at a time. draw(item, i, total) returns the card for one item. */
function hmOneByOne(el, { go, say }, draw) {
  const all = [...hmAsk(), { pair: 1 }], spot = el.querySelector('[data-spot]');
  let done = 0;
  const paint = () => {
    if (!all.length) return go('just-paid-done');
    spot.innerHTML = draw(all[0], done, done + all.length, all.slice(1));
    for (const b of spot.querySelectorAll('[data-done]')) b.onclick = () => { all.shift(); done++; say(b.dataset.done); paint(); };
    const later = spot.querySelector('[data-later]');
    if (later) later.onclick = () => { all.push(all.shift()); paint(); };
    Silk.soon();
  };
  el.addEventListener('click', () => { if (all[0]?.p) hmPicking = all[0].p.name; });
  el.addEventListener('hm-picked', e => { if (all[0]?.p?.name === e.detail) { all.shift(); done++; paint(); } });
  paint();
}
const hmLater = (label = 'Later') => `<button class="btn text sm" data-later>${label}</button>`;
screen('just-paid', {
  title: 'Just paid', group: 'Home',
  alts: [
    { name: 'Open questions', note: 'Every question down the page, each answered in place.',
      css: `.q { padding: 20px 0; border-bottom: 1px solid var(--line); }`,
      html: () => `${ui.top('Just paid')}<p class="p"><span data-left>${hmTotalOpen()}</span> left</p>
        ${hmAsk().map(q => `<section class="q" data-q="${q.p.name}"><div class="fx g12">${ui.tile(q.p)}<span class="f1"><b class="b" style="display:block;${hmCut}">${q.p.name}</b><span class="s">${q.when}</span></span>${ui.num(q.p.amount, 'n32')}</div>
          <p class="say m mt16">${q.guess ? `${q.guess}?` : 'What was it?'}</p><p class="s mt4">${q.guess ? `Fincy’s guess · ${q.why}` : q.why}</p>
          <div class="fx g8 mt12">${q.guess ? hmDone('Yes', hmYes(q), 'line', 'f') + ui.btn('Change', { small: 1, open: 'just-paid-pick' }) : ui.btn('Pick a category', { small: 1, flex: 1, open: 'just-paid-pick' })}${ui.btn('Split', { small: 1, open: 'split-who', icon: 'split' })}</div></section>`).join('')}
        <section class="q" data-q style="border:0">${hmPairLine()}<p class="say m mt12">Count these as one?</p><p class="s mt4">Only the ${money(HM_PAIR().net)} difference would show.</p><div class="fx g8 mt12">${hmDone('Count as one', 'Counted as one', 'line', 'f')}${hmDone('Keep apart', 'Kept apart', 'line', 'f')}</div><button class="go s mt8" data-go="linked-group">See both payments</button></section>`,
      mount: hmQueue },
    { name: 'Silk deck', note: 'One coloured card at a time, the rest waiting below.',
      html: () => `${ui.top('Just paid')}<div data-spot></div>`,
      mount(el, c) {
        hmOneByOne(el, c, (q, done, total, rest) => {
          const card = q.pair
            ? ui.ask('Linked', `<p class="b">Riya Shah · 9 Dec</p><h2 class="say grow" style="padding-top:64px">Riya sent ${money(HM_PAIR().got)}, you sent ${money(HM_PAIR().sent)} back</h2><p class="p mt8">Count these as one? Only the difference would show.</p><div class="fx g8 mt16">${hmDone('Count as one', 'Counted as one', 'full', 'f')}${hmDone('Keep apart', 'Kept apart', 'line', 'f')}</div><div class="fx bt mt8">${ui.btn('See both', { kind: 'text', small: 1, go: 'linked-group' })}${hmLater()}</div>`, 'min-height:400px')
            : ui.ask(askColour(q.p.name, q.guess || 'Personal'), `<b class="b" style="display:block;${hmCut}">${q.p.name}</b><span class="s">${q.when}</span><p class="num n60 grow" style="padding-top:56px">${money(q.p.amount)}</p><h2 class="say m mt12">${q.guess ? `${q.guess}?` : 'What was it?'}</h2><p class="s mt4">${q.why}</p>
              <div class="fx g8 mt16">${q.guess ? hmDone('Yes', hmYes(q), 'full', 'f') + ui.btn('Change', { small: 1, open: 'just-paid-pick' }) : ui.btn('Pick a category', { kind: 'full', small: 1, flex: 1, open: 'just-paid-pick' })}</div><div class="fx bt mt8">${ui.btn('Split this', { kind: 'text', small: 1, icon: 'split', open: 'split-who' })}${hmLater()}</div>`, 'min-height:400px');
          return `<div class="steps mt8">${Array.from({ length: total }, (_, i) => `<i class="${i < done ? 'on' : ''}"></i>`).join('')}<span>${done}<u> of ${total} sorted</u></span></div><div style="margin:12px -8px 0">${card}</div>
            ${rest.length ? ui.sec('Next') + rest.map(r => r.pair ? ui.row({ still: 1, tile: ui.face('riya'), title: 'Riya Shah, two payments', sub: 'Count as one?', end: money(HM_PAIR().net) }) : ui.row({ still: 1, tile: ui.tile(r.p), title: r.p.name, sub: r.guess ? `${r.guess}?` : 'No guess yet', end: money(r.p.amount) })).join('') : ''}`;
        });
      } },
    { name: 'Answer sheet', note: 'All on one screen, with one button for every guess.',
      css: `.q { display: grid; grid-template-columns: 1fr auto; gap: 8px 12px; padding: 12px 0; border-bottom: 1px solid var(--line); } .q .a { grid-column: 1 / -1; display: flex; gap: 8px; }`,
      html: () => `${ui.top('Just paid')}<div class="fx bt s" style="border-bottom:1px solid var(--ink);padding-bottom:8px"><span><span data-left>${hmTotalOpen()}</span> left</span><span>${money(add(hmAsk().map(q => q.p)))} not sorted</span></div>
        ${hmAsk().map(q => `<section class="q" data-q="${q.p.name}" ${q.guess ? 'data-g' : ''}><span style="min-width:0"><b class="b" style="display:block;${hmCut}">${q.p.name}</b><span class="s">${q.when}</span></span><span class="end tn b">${money(q.p.amount)}</span>
          <div class="a">${q.guess ? hmDone(`Yes, ${q.guess.toLowerCase()}`, hmYes(q), 'line', 'f') : ui.btn('Pick a category', { small: 1, flex: 1, open: 'just-paid-pick' })}${q.guess ? ui.ib('edit', 'Change category', { open: 'just-paid-pick' }) : ''}${ui.ib('split', 'Split', { open: 'split-who' })}</div></section>`).join('')}
        <section class="q" data-q><button class="b" style="text-align:left;min-height:44px" data-go="linked-group">Riya Shah, two payments<br><span class="s">+${money(HM_PAIR().got)} and −${money(HM_PAIR().sent)} on 9 Dec</span></button><span class="end tn b">+${money(HM_PAIR().net)}</span><div class="a">${hmDone('Count as one', 'Counted as one', 'line', 'f')}${hmDone('Keep apart', 'Kept apart', 'line', 'f')}</div></section>
        <div class="mt24"><button class="btn full w" data-all>Accept both guesses</button></div>`,
      mount(el, c) {
        hmQueue(el, c);
        el.querySelector('[data-all]').onclick = e => { el.querySelectorAll('[data-g]').forEach(x => x.remove()); el.querySelector('[data-left]').textContent = el.querySelectorAll('[data-q]').length; e.target.remove(); c.say('2 payments sorted'); };
      } },
    { name: 'Full focus', note: 'The amount fills the screen and the answer sits under your thumb.', cls: 'fixed',
      html: () => `${ui.top('Just paid')}<div data-spot style="${hmStack};flex:1;min-height:0"></div>`,
      mount(el, c) {
        hmOneByOne(el, c, (q, done, total) => {
          const head = `<div class="steps">${Array.from({ length: total }, (_, i) => `<i class="${i < done ? 'on' : ''}"></i>`).join('')}<span>${done + 1}<u> of ${total}</u></span></div>`;
          if (q.pair) return `${head}<div class="mid" style="margin:auto 0"><div class="fx" style="justify-content:center">${ui.face('riya', 'lg')}</div><p class="num mt24" style="font-size:84px">+${money(HM_PAIR().net)}</p><p class="p mt16">Riya sent ${money(HM_PAIR().got)} and you sent ${money(HM_PAIR().sent)} back, both on 9 Dec. Count them as one?</p><button class="go s" data-go="linked-group">See both payments</button></div>
            <div class="col g8">${hmDone('Count as one', 'Counted as one', 'full', 'w')}${hmDone('Keep apart', 'Kept apart', 'line', 'w')}<div class="mid">${hmLater()}</div></div>`;
          return `${head}<div class="mid" style="margin:auto 0;display:grid;justify-items:center">${ui.tile(q.p, 'lg')}<p class="b mt16" style="font-size:20px">${q.p.name}</p><p class="s mt4">${q.when}</p><p class="num mt24" style="font-size:96px">${money(q.p.amount)}</p><p class="say m mt24">${q.guess ? `${q.guess}?` : 'What was it?'}</p><p class="s mt4">${q.why}</p></div>
            <div class="col g8">${q.guess ? hmDone(`Yes, ${q.guess.toLowerCase()}`, hmYes(q), 'full', 'w') : ui.btn('Pick a category', { kind: 'full', wide: 1, open: 'just-paid-pick' })}<div class="fx g8">${q.guess ? ui.btn('Change', { small: 1, flex: 1, open: 'just-paid-pick' }) : ''}${ui.btn('Split', { small: 1, flex: 1, open: 'split-who' })}<button class="btn line sm f" data-later>Later</button></div></div>`;
        });
      } },
  ],
});

/* ---------- pick a category for one payment ---------- */
const hmOne = () => hmAsk().find(q => q.p.name === hmPicking) || hmAsk()[1];
const hmGuess = () => hmOne().guess || 'Personal';
/** Tells the page behind which payment was answered. */
const hmTell = el => el.addEventListener('click', e => { if (e.target.closest('[data-close]')) document.querySelector('#stage .screen')?.dispatchEvent(new CustomEvent('hm-picked', { detail: hmOne().p.name })); });
const HM_SUGGEST = ['Transport', 'Personal', 'Food'];
const hmSaved = c => ({ close: 1, say: `${hmOne().p.name} sorted as ${c.toLowerCase()}` });
const hmWho = () => ui.row({ still: 1, tile: ui.tile(hmOne().p), title: hmOne().p.name, sub: hmOne().when, end: money(hmOne().p.amount) });
const hmAlways = () => `<div class="fx bt g12" style="min-height:56px;border-top:1px solid var(--line)"><span class="f1">Use for every ${hmOne().p.name} payment</span>${ui.toggle(true, `Use for every ${hmOne().p.name} payment`)}</div>`;
const hmPickFoot = () => `<div class="fx bt">${ui.btn('New category', { kind: 'text', icon: 'plus', open: 'category-new' })}${ui.btn('Split instead', { kind: 'text', icon: 'split', open: 'split-who' })}</div>`;
sheet('just-paid-pick', {
  title: 'What was it?', group: 'Home', over: 'just-paid',
  alts: [
    { name: 'Category grid', note: 'All categories at once; one tap saves.',
      css: `.g { display: grid; grid-template-columns: repeat(3, 1fr); gap: 16px 8px; margin: 16px 0; } .g button { display: grid; justify-items: center; gap: 6px; font-size: 13px; text-align: center; min-width: 0; }`,
      html: () => `${hmWho()}<div class="g">${CATEGORIES.map(c => `<button${ui.to(hmSaved(c))}>${ui.cat(c)}<span>${c}</span></button>`).join('')}</div>${hmAlways()}${hmPickFoot()}`, mount: hmTell },
    { name: 'Best guess', note: 'The likeliest answer leads, the rest follow as chips.',
      html: () => `<div style="margin-inline:-8px">${ui.ask(askColour(hmOne().p.name, hmGuess()), `<p class="b">${hmOne().p.name} · ${money(hmOne().p.amount)}</p><h3 class="say" style="margin-top:56px">${hmGuess()}?</h3><p class="s mt4">${hmOne().guess ? hmOne().why : 'Payments to a name are often personal'}</p><div class="mt16">${ui.btn(`Yes, ${hmGuess().toLowerCase()}`, { kind: 'full', wide: 1, ...hmSaved(hmGuess()) })}</div>`)}</div>
        <p class="s mt24">Or something else</p><div class="mt8">${ui.chips(CATEGORIES.filter(c => c !== hmGuess()).map(c => ui.chip(c, { dye: c, ...hmSaved(c) })))}</div><div class="mt16">${hmAlways()}</div>${hmPickFoot()}`, mount: hmTell },
    { name: 'With spend', note: 'Each category shows what it holds this month.', tall: 1,
      head: 'Pick a category',
      html: () => { const rest = CATEGORIES.filter(c => !HM_SUGGEST.includes(c)), line = c => hmLine([`<i style="${ui.dye(c)}width:10px;height:10px;background:var(--dye)"></i>`, hmT(c), hmR(money(spentOn(c)), 'color:var(--soft)')], '10px 1fr auto', { h: 46, ...hmSaved(c) });
        return `${hmWho()}<p class="s mt12" style="border-bottom:1px solid var(--ink);padding-bottom:6px">Likely</p>${HM_SUGGEST.map(line).join('')}<p class="s mt16" style="border-bottom:1px solid var(--ink);padding-bottom:6px">All others, with December so far</p>${rest.map(line).join('')}<div class="mt8">${hmAlways()}</div>${hmPickFoot()}`; }, mount: hmTell },
    { name: 'Slide to choose', note: 'One large category at a time; swipe, then save.', tall: 1,
      css: `.wheel { gap: 10px; padding-block: 8px; scroll-snap-type: x mandatory; } .wheel button { width: 200px; height: 240px; border-radius: var(--r-card); background: var(--dye2); color: #140a04; display: flex; flex-direction: column; justify-content: space-between; padding: 24px; } .wheel svg { width: 56px; height: 56px; } .wheel b { font-size: 26px; font-weight: 400; letter-spacing: -.035em; } .wheel [aria-pressed=false] { background: var(--press); color: var(--ink); } .wheel::before, .wheel::after { content: ''; flex: none; width: calc(50% - 110px); }`,
      html: () => `${hmWho()}<div class="x wheel mt12">${[...HM_SUGGEST, ...CATEGORIES.filter(c => !HM_SUGGEST.includes(c))].map((c, i) => `<button aria-pressed="${i === 0}" data-one="hm-wheel" data-c="${c}" style="${ui.dye(c)}">${ui.icon(CATEGORY_ICONS[c])}<b>${c}</b></button>`).join('')}</div>
        <p class="s mid mt8">Swipe for more, tap to choose</p><div class="mt16">${hmAlways()}</div><button class="btn full w mt8" data-save data-close>Save as transport</button>${hmPickFoot()}`,
      mount(el, { say }) {
        hmTell(el);
        const wheel = el.querySelector('.wheel'), save = el.querySelector('[data-save]');
        let pick = 'Transport';
        for (const b of wheel.querySelectorAll('button')) b.addEventListener('click', () => { pick = b.dataset.c; save.textContent = `Save as ${pick.toLowerCase()}`; wheel.scrollTo({ left: b.offsetLeft - (wheel.clientWidth - b.offsetWidth) / 2, behavior: 'smooth' }); });
        save.addEventListener('click', () => say(hmSaved(pick).say));
        requestAnimationFrame(() => { wheel.scrollLeft = 0; });
      } },
    { name: 'Search first', note: 'Type a few letters, even “chai” or “petrol”, and press Enter.', tall: 1,
      css: `.find { border-bottom: 1px solid var(--ink); } .row { min-height: 60px; border-bottom: 1px solid var(--line); } .row.first { background: var(--press); margin-inline: -12px; width: calc(100% + 24px); padding-inline: 12px; border-radius: var(--r-tile); border-color: transparent; }`,
      html: () => `${ui.find('Search: auto, chai, medicine')}
        <div data-rest><p class="s mt12" style="${hmCut}">${esc(hmOne().p.name)} · ${money(hmOne().p.amount)} · ${hmOne().when}</p>
          <div style="margin:8px -8px 0">${ui.ask(askColour(hmOne().p.name, hmGuess()), `<h3 class="say" style="margin-top:36px">${hmGuess()}?</h3><p class="s mt4">${hmOne().guess ? hmOne().why : 'Payments to a name are often personal'}</p><div class="mt12">${ui.btn(`Yes, ${hmGuess().toLowerCase()}`, { kind: 'full', wide: 1, ...hmSaved(hmGuess()) })}</div>`)}</div>
          <p class="s mt16">Or something else</p><div class="mt8">${ui.chips(CATEGORIES.filter(c => c !== hmGuess()).map(c => ui.chip(c, { dye: c, ...hmSaved(c) })))}</div></div>
        <div data-found hidden></div><div class="mt12">${hmAlways()}</div>${hmPickFoot()}`,
      mount(el) {
        hmTell(el);
        const box = el.querySelector('input'), rest = el.querySelector('[data-rest]'), found = el.querySelector('[data-found]');
        // The category's own name wins over an everyday word for it.
        const match = q => CATEGORIES.flatMap(c => {
          if (c.toLowerCase().startsWith(q)) return [{ c, rank: 0 }];
          const word = HM_WORDS[c].find(w => w.startsWith(q));
          return word ? [{ c, rank: 1, word }] : [];
        }).sort((a, b) => a.rank - b.rank);
        box.addEventListener('input', e => {
          e.stopPropagation();
          const typed = box.value.trim(), list = typed ? match(typed.toLowerCase()) : [];
          rest.hidden = !!typed; found.hidden = !typed;
          if (!typed) return;
          found.innerHTML = list.length
            ? list.map((m, i) => ui.row({ tile: ui.cat(m.c), title: m.c, sub: m.word ? `Matches “${m.word}”` : `${money(spentOn(m.c))} in December`, after: i ? '' : '<span class="s">Enter</span>', ...hmSaved(m.c) }).replace('class="row"', i ? 'class="row"' : 'class="row first"')).join('')
            : `<div class="mid" style="padding:32px 0"><p class="say m" style="overflow-wrap:anywhere">No category for “${esc(typed)}”</p><button class="btn line w mt16" data-make style="white-space:normal;overflow-wrap:anywhere;padding-block:10px;text-align:center">Add “${esc(typed)}” as a category</button></div>`;
          const make = found.querySelector('[data-make]');
          if (make) make.onclick = () => {
            open('category-new');
            const name = document.querySelector('#tops .inside input');
            if (name) { name.value = typed; name.dispatchEvent(new Event('input', { bubbles: true })); }
          };
        });
        box.addEventListener('keydown', e => {
          if (e.key !== 'Enter') return;
          e.preventDefault();
          (found.hidden ? null : found.querySelector('.row, [data-make]'))?.click();
        });
      } },
  ],
});

/** Everyday words people type for a category. */
const HM_WORDS = {
  Food: ['chai', 'tea', 'coffee', 'lunch', 'dinner', 'breakfast', 'snacks', 'swiggy', 'zomato', 'restaurant', 'pizza'],
  Groceries: ['kirana', 'vegetables', 'sabzi', 'milk', 'fruit', 'ration', 'blinkit', 'zepto', 'dmart'],
  Transport: ['auto', 'petrol', 'diesel', 'cab', 'taxi', 'uber', 'ola', 'rapido', 'metro', 'bus', 'fuel', 'parking', 'ride'],
  Shopping: ['clothes', 'shoes', 'amazon', 'myntra', 'flipkart', 'tailor'],
  Bills: ['electricity', 'recharge', 'wifi', 'internet', 'gas', 'water', 'mobile'],
  Rent: ['house', 'landlord', 'flat', 'maintenance'],
  Health: ['medicine', 'doctor', 'pharmacy', 'gym', 'hospital'],
  Entertainment: ['movie', 'bookmyshow', 'game', 'concert'],
  Subscriptions: ['netflix', 'spotify', 'prime', 'youtube'],
  Personal: ['friend', 'family', 'salon', 'haircut', 'gift', 'maid', 'tuition'],
};

/* ---------- all caught up ---------- */
const hmSorted = () => [...hmAsk().map(q => ({ p: q.p, category: q.guess || 'Personal' }))];
const hmDoneBody = '4 sorted. Fincy will sort new payments to these payees the same way.';
screen('just-paid-done', {
  title: 'Just paid, all sorted', group: 'Home',
  alts: [
    { name: 'What changed', note: 'Shows each answer you gave, so a wrong one is easy to open.', cls: 'fixed',
      html: () => `${ui.top('Just paid')}<h2 class="say xl mt24">All caught up</h2><p class="p mt12">${hmDoneBody}</p><div class="mt24">${hmSorted().map(x => ui.row({ tile: ui.cat(x.category), title: x.p.name, sub: x.category, end: money(x.p.amount), go: 'txn' })).join('')}${ui.row({ tile: ui.face('riya'), title: 'Riya Shah', sub: 'Counted as one', end: '+' + money(HM_PAIR().net), go: 'linked-group' })}</div><div class="grow">${ui.btn('Back to Home', { kind: 'full', wide: 1, go: 'home' })}</div>` },
    { name: 'Well done', note: 'A full coloured card marks the finish.', cls: 'fixed',
      html: () => `${ui.top('Just paid')}<div style="margin:auto -8px">${ui.ask('~Groceries', `<div class="grow"><h2 class="say xl">All caught up</h2><p class="p mt16">${hmDoneBody}</p><div class="fx g8 mt24">${ui.btn('Back to Home', { kind: 'full', flex: 1, go: 'home' })}${ui.btn('See rules', { go: 'rules' })}</div></div>`, 'min-height:520px')}</div>` },
    { name: 'New month view', note: 'Shows where December stands now that nothing is unsorted.', cls: 'fixed',
      html: () => { const by = new Map(BY_CATEGORY.filter(c => c.category).map(c => [c.category, c.amount]));
        for (const x of hmSorted()) by.set(x.category, (by.get(x.category) || 0) + x.p.amount);
        return `${ui.top('Just paid')}<h2 class="say mt16">All caught up</h2><p class="p mt8">${hmDoneBody}</p><div class="fx bt mt24" style="border-bottom:1px solid var(--ink);padding-bottom:8px"><b class="b">December, all sorted</b><span class="tn b">${money(SPENT)}</span></div>
          ${[...by].sort((a, b) => b[1] - a[1]).slice(0, 6).map(([c, a]) => hmLine([hmT(c), ui.meter(a / SPENT, c), hmR(money(Math.round(a / 100) * 100))], '104px 1fr 80px', { go: 'category-breakdown' })).join('')}
          <div class="grow col g8">${ui.btn('Back to Home', { kind: 'full', wide: 1, go: 'home' })}${ui.btn('Rules Fincy learned', { wide: 1, go: 'rules' })}</div>`; } },
    { name: 'Zero left', note: 'One huge zero and the way home.', cls: 'fixed',
      html: () => `${ui.top('Just paid')}<div class="mid" style="margin:auto 0"><p class="num" style="font-size:220px;font-weight:200">0</p><p class="say mt16">left to sort</p><p class="p mt16" style="max-width:290px;margin-inline:auto">${hmDoneBody}</p></div><div class="col g8">${ui.btn('Back to Home', { kind: 'full', wide: 1, go: 'home' })}${ui.btn('Rules Fincy learned', { kind: 'text', wide: 1, go: 'rules' })}</div>` },
  ],
});

/* ---------- today ---------- */
const hmChrono = () => hmToday.slice().reverse();
screen('today', {
  title: 'Today', group: 'Home',
  alts: [
    { name: 'Today’s page', note: 'The total, how it compares, then each payment.',
      html: () => `${ui.top('Today', { actions: ui.ib('calendar', 'Open the calendar', { go: 'calendar' }) })}<p class="soft mt16">Wednesday, 23 December</p><p class="mt8">${ui.num(dayTotal(TODAY), 'n74')}</p><p class="p mt8">${hmVersus()}</p>
        <div class="mt24">${hmShare(hmToday, 6)}</div>${ui.sec(hmCount(hmToday.length))}${hmToday.map(ui.pay).join('')}<div class="col g8 mt24">${ui.btn('Looks right', { kind: 'full', wide: 1, go: 'today-done' })}${ui.btn('Split one of these', { wide: 1, go: 'split-payment' })}</div>` },
    { name: 'Against usual', note: 'A coloured card weighs today against a usual day.',
      html: () => { const top = Math.max(dayTotal(TODAY), hmUsual), bar = (label, v, o) => `<div class="fx g12 mt12"><span class="s" style="width:52px">${label}</span><span class="f1"><i style="display:block;height:12px;border-radius:6px;width:${v / top * 100}%;background:var(--ask-ink);opacity:${o}"></i></span><span class="tn s end" style="width:52px">${money(v)}</span></div>`;
        return `${ui.top('Today')}<div style="margin:8px -8px 0">${ui.ask('Food', `<p class="b">Wednesday, 23 December</p><p class="num n74" style="margin-top:40px">${money(dayTotal(TODAY))}</p><p class="p mt8">${hmVersus()}</p><div class="mt8">${bar('Today', dayTotal(TODAY), 1)}${bar('Usual', hmUsual, .4)}</div>`)}</div>
          ${ui.sec(hmCount(hmToday.length))}${hmToday.map(ui.pay).join('')}<div class="mt24">${ui.btn('Looks right', { kind: 'full', wide: 1, go: 'today-done' })}</div>`; } },
    { name: 'Daybook', note: 'Times, names and sums in a table, with the past week beside it.',
      html: () => `${ui.top('Today')}<div class="fx bt mt8" style="align-items:flex-end"><p>${ui.num(dayTotal(TODAY), 'n44')}</p><p class="s end">${money(Math.abs(hmDiff))} ${hmDiff < 0 ? 'under' : 'over'}<br>a usual ${money(hmUsual)}</p></div>
        <div class="mt16" style="border-top:1px solid var(--ink)">${hmChrono().map(p => hmLine([`<span class="s">${p.time.replace(' ', '&nbsp;')}</span>`, `<span style="min-width:0"><span style="display:block;${hmCut}">${esc(p.name)}</span><span class="s">${p.category}</span></span>`, hmR(money(p.amount), 'font-weight:500')], '62px 1fr auto', { h: 54, go: 'txn' })).join('')}</div>
        ${ui.sec('Past seven days')}${ui.bars(Array.from({ length: 7 }, (_, i) => ({ label: dayName(TODAY - 6 + i), value: dayTotal(TODAY - 6 + i) })), 6, { h: 110 })}
        <div class="mt16">${ui.btn('Looks right', { kind: 'full', wide: 1, go: 'today-done' })}</div>` },
    { name: 'One at a time', note: 'Check each payment in turn, then the day is done.', cls: 'fixed',
      html: () => `${ui.top('Today')}<div data-spot style="${hmStack};flex:1;min-height:0"></div>`,
      mount(el, { go }) {
        const rows = hmChrono(), spot = el.querySelector('[data-spot]'); let i = 0;
        const paint = () => {
          const p = rows[i];
          spot.innerHTML = `<div class="steps">${rows.map((_, k) => `<i class="${k < i ? 'on' : ''}"></i>`).join('')}<span>${i + 1}<u> of ${rows.length}</u></span></div><p class="s mid mt16">${money(dayTotal(TODAY))} today · ${hmVersus()}</p>
            <div class="mid" style="margin:auto 0;display:grid;justify-items:center">${ui.tile(p, 'lg')}<p class="b mt16" style="font-size:20px">${esc(p.name)}</p><p class="s mt4">${p.time}</p><p class="num mt24" style="font-size:96px">${money(p.amount)}</p><button class="chip mt24" data-open="category-sheet">${ui.icon(CATEGORY_ICONS[p.category], 1)}${p.category} · change</button></div>
            <div class="col g8"><button class="btn full w" data-ok>Looks right</button><div class="fx g8">${ui.btn('Split', { small: 1, flex: 1, open: 'split-who' })}${ui.btn('Open', { small: 1, flex: 1, go: 'txn' })}</div></div>`;
          spot.querySelector('[data-ok]').onclick = () => { if (++i === rows.length) return go('today-done'); paint(); };
        };
        paint();
      } },
  ],
});

const hmTodayBody = () => `${hmCount(hmToday.length)} dealt with today. New payments show up here.`;
screen('today-done', {
  title: 'Today, all done', group: 'Home',
  alts: [
    { name: 'Day closed', note: 'The total stays, with a plain all clear.', cls: 'fixed',
      html: () => `${ui.top('Today')}<div class="grow"><p class="soft">Spent today</p><p class="mt8">${ui.num(dayTotal(TODAY), 'n74')}</p><div style="height:1px;background:var(--line);margin:28px 0"></div><h2 class="say">All caught up for today</h2><p class="p mt12">${hmTodayBody()}</p><div class="mt24">${ui.btn('Back to Home', { kind: 'full', wide: 1, go: 'home' })}</div></div>` },
    { name: 'Good day card', note: 'A coloured card says how the day went.', cls: 'fixed',
      html: () => `${ui.top('Today')}<div style="margin:auto -8px">${ui.ask('~Transport', `<div class="grow"><h2 class="say xl">All caught up for today</h2><p class="p mt16">${money(dayTotal(TODAY))} spent, ${hmVersus()}.</p><div class="fx g8 mt24">${ui.btn('Back to Home', { kind: 'full', flex: 1, go: 'home' })}${ui.btn('See month', { go: 'calendar' })}</div></div>`, 'min-height:480px')}</div>` },
    { name: 'Receipt', note: 'The day written out like a till slip.', cls: 'fixed',
      css: `.tear { height: 8px; background: repeating-linear-gradient(90deg, var(--faint) 0 6px, transparent 6px 12px) top / 100% 1px no-repeat; }`,
      html: () => `${ui.top('Today')}<h2 class="say mt16">All caught up for today</h2><p class="p mt8">${hmTodayBody()}</p><div class="tear mt24"></div>
        ${hmChrono().map(p => `<div class="fx bt g12 tn" style="min-height:36px;font-size:15px"><span style="${hmCut}">${esc(p.name)}</span><span>${money(p.amount)}</span></div>`).join('')}
        <div class="tear mt12"></div><div class="fx bt b tn"><span>Total</span><span>${money(dayTotal(TODAY))}</span></div><div class="fx bt s tn mt8"><span>A usual day</span><span>${money(hmUsual)}</span></div>
        <div class="grow col g8">${ui.btn('Back to Home', { kind: 'full', wide: 1, go: 'home' })}${ui.btn('Open the calendar', { wide: 1, go: 'calendar' })}</div>` },
    { name: 'Big tick', note: 'A large tick, one line, and home.', cls: 'fixed',
      html: () => `${ui.top('Today')}<div class="mid" style="margin:auto 0;display:grid;justify-items:center"><svg viewBox="0 0 24 24" width="160" height="160" fill="none" stroke="currentColor" stroke-width=".5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 13l6 6L21 6"/></svg><h2 class="say mt24">All caught up for today</h2><p class="p mt12" style="max-width:280px">${hmTodayBody()}</p></div>${ui.btn('Back to Home', { kind: 'full', wide: 1, go: 'home' })}` },
  ],
});

/* ---------- balance checks ---------- */
const HM_GAP = { amount: 48000, before: 764000, after: 812000 };
const hmGapAdd = (o = {}) => ui.btn('Add it', { kind: 'full', go: 'add-received', ...o });
const hmGapNo = (label, said, o = {}) => ui.btn(label, { go: 'balance-checks-empty', say: said, ...o });
const hmGapOthers = (o = {}) => [hmGapNo('Not now', 'Hidden for now', o), hmGapNo('Already have it', 'Marked as already counted', o)].join('');
const hmImport = () => ui.btn('Import statement', { kind: 'text', icon: 'file', go: 'statement-import' });
screen('balance-checks', {
  title: 'Balance checks', group: 'Home',
  alts: [
    { name: 'Before after', note: 'Two balances and the money between them.',
      html: () => `${ui.top('Balance checks')}<p class="p mt8">Your balance moved without a bank message.</p>
        <h2 class="say mt24">${money(HM_GAP.amount)} more in slice&nbsp;••0937 than Fincy saw</h2><p class="p mt8">Money received?</p>
        <div class="mt24">${ui.fact('20 Dec, 6:40 pm', money(HM_GAP.before))}${ui.fact('No message', '+' + money(HM_GAP.amount))}${ui.fact('21 Dec, 10:05 am', money(HM_GAP.after))}</div>
        <div class="mt24">${hmGapAdd({ wide: 1 })}<div class="fx g8 mt8">${hmGapOthers({ flex: 1 })}</div></div><div class="mid mt24">${hmImport()}</div>` },
    { name: 'Found money', note: 'The missing sum is a coloured card with the answers on it.',
      html: () => `${ui.top('Balance checks')}<div style="margin:8px -8px 0">${ui.ask('Balance', `<p class="b">slice ••0937</p><p class="num n74" style="margin-top:80px">+${money(HM_GAP.amount)}</p><h2 class="say m mt12">came in without a message</h2><p class="p mt8">Between 20 Dec, 6:40 pm and 21 Dec, 10:05 am.</p><div class="mt16">${hmGapAdd({ wide: 1 })}</div><div class="fx g8 mt8">${hmGapOthers({ flex: 1, small: 1 })}</div>`)}</div>
        ${ui.sec('Older months')}${ui.row({ tile: ui.tile({ icon: 'file' }), title: 'Import statement', sub: 'Fills gaps a message never covered', go: 'statement-import', chevron: 1 })}` },
    { name: 'Passbook', note: 'The gap sits as a blank line in the account’s history.',
      css: `.gap { border-block: 1.5px dashed var(--ink); padding: 14px 0; }`,
      html: () => { const line = (when, what, amt, bal) => hmLine([`<span class="s">${when}</span>`, hmT(what), hmR(amt), hmR(bal, 'color:var(--soft)')], '48px 1fr auto 62px', { h: 52 });
        return `${ui.top('Balance checks')}<div class="fx bt mt12"><b class="b">slice ••0937</b><span class="s">1 gap</span></div>
          <div class="fx bt s mt16" style="border-bottom:1px solid var(--ink);padding-bottom:6px"><span>Date and entry</span><span>Amount and balance</span></div>
          ${line('20 Dec', 'Balance message', '', money(HM_GAP.before))}
          <div class="gap"><div class="fx bt b"><span>No message</span><span class="tn">+${money(HM_GAP.amount)}</span></div><p class="s mt4">Money received? Fincy saw nothing for it.</p><div class="mt12">${hmGapAdd({ wide: 1 })}</div><div class="fx g8 mt8">${hmGapOthers({ flex: 1, small: 1 })}</div></div>
          ${line('21 Dec', 'Balance message', '', money(HM_GAP.after))}${line('Now', 'Latest balance', '', money(BANKS[1].balance))}
          <div class="mt24">${ui.btn('Import statement', { wide: 1, icon: 'file', go: 'statement-import' })}</div>`; } },
    { name: 'One question', note: 'Only the sum and three answers.', cls: 'fixed',
      html: () => `${ui.top('Balance checks')}<div class="mid" style="margin:auto 0"><p class="soft">slice ••0937, 20 to 21 Dec</p><p class="num mt16" style="font-size:104px">+${money(HM_GAP.amount)}</p><p class="say mt24">Did you receive this?</p><p class="p mt12" style="max-width:300px;margin-inline:auto">Your balance went from ${money(HM_GAP.before)} to ${money(HM_GAP.after)} with no bank message.</p></div>
        <div class="col g8">${hmGapAdd({ wide: 1 })}<div class="fx g8">${hmGapOthers({ flex: 1 })}</div><div class="mid">${hmImport()}</div></div>` },
    { name: 'Edit the amount', note: 'Change the sum on the calculator before adding it.', cls: 'fixed',
      css: `.big { display: block; width: 100%; text-align: center; }`,
      html: () => `${ui.top('Balance checks')}
        <div data-ask style="margin:auto 0" class="mid"><p class="soft">slice ••0937, 20 to 21 Dec</p><button class="big num mt16" data-edit style="font-size:104px" aria-label="Edit the amount"></button><button class="btn line sm mt16" data-edit>${ui.icon('edit', 1)}Edit</button><p class="say mt24" data-q></p><p class="p mt12" style="max-width:300px;margin-inline:auto" data-why></p></div>
        <div data-pad hidden style="flex:1;display:flex;flex-direction:column;min-height:0"><div class="mid" style="margin:auto 0;padding-top:30px"><p class="soft">Money received</p><p class="mt12">${ui.amount('480', 'n74')}</p><p class="p mt12" data-left role="status"></p></div>${ui.keypad()}<div class="fx g8 mt8"><button class="btn line sm f" data-reset>Reset</button><button class="btn line sm f" data-done>Done</button></div></div>
        <div class="col g8 mt8"><button class="btn full w" data-add></button><div data-others class="col g8"><div class="fx g8">${hmGapOthers({ flex: 1 })}</div><div class="mid">${hmImport()}</div></div></div>`,
      mount(el, { go, say }) {
        const $ = s => el.querySelector(s), ask = $('[data-ask]'), pad = $('[data-pad]'), addBtn = $('[data-add]'), a = $('[data-amount]');
        let gap = HM_GAP.amount, value = gap; // what is still unexplained, and what will be added
        const rupees = p => (p / 100).toLocaleString('en-IN');
        const left = () => !value ? 'Type an amount' : value < gap ? `${money(gap - value)} still unexplained` : value > gap ? `${money(value - gap)} more than the gap` : 'Matches the gap';
        const paint = () => {
          $('.big').innerHTML = (value === gap ? '+' : '') + money(value);
          $('[data-q]').textContent = 'Did you receive this?';
          $('[data-why]').innerHTML = value !== gap ? left() : gap === HM_GAP.amount ? `Your balance went from ${money(HM_GAP.before)} to ${money(HM_GAP.after)} with no bank message.` : `This is what is left of the ${money(HM_GAP.amount)} gap.`;
          $('[data-left]').innerHTML = left();
          addBtn.innerHTML = `Add ${money(value)}`; addBtn.disabled = !value;
        };
        // The pad starts on the current sum: a digit replaces it, a sign carries on from it.
        const load = p => { a.textContent = '₹' + rupees(p); a.calc = { nums: [String(p / 100)], ops: [], done: true, shown: a.textContent }; a.parentElement.querySelector('.tape').textContent = ''; const eq = $('.eq b'); if (eq) eq.textContent = a.textContent; };
        const editing = on => { ask.hidden = on; pad.hidden = !on; $('[data-others]').hidden = on; if (on) load(value); };
        for (const b of el.querySelectorAll('[data-edit]')) b.onclick = () => editing(true);
        el.addEventListener('amount', e => { value = e.detail; paint(); });
        $('[data-reset]').onclick = () => { value = gap; load(gap); paint(); };
        $('[data-done]').onclick = () => { if (!value) value = gap; editing(false); paint(); };
        addBtn.onclick = () => {
          const added = value, before = gap;
          if (added >= gap) { go('balance-checks-empty'); return say(`${money(added)} added as received`); }
          gap -= added; value = gap; editing(false); paint();
          say(`${money(added)} added`, { label: 'Undo', run() { gap = before; value = before; paint(); } });
        };
        paint();
      } },
  ],
});

const hmNoGap = 'Your balances add up with what Fincy has seen.';
screen('balance-checks-empty', {
  title: 'Balance checks, no gaps', group: 'Home',
  alts: [
    { name: 'No gaps', note: 'Says all is well, with import as the next step.', cls: 'fixed',
      html: () => `${ui.top('Balance checks')}<div class="grow"><div style="height:1px;background:var(--line);margin-bottom:28px"></div><h2 class="say xl">No gaps</h2><p class="p mt12">${hmNoGap}</p><div class="mt24">${ui.btn('Import statement', { wide: 1, go: 'statement-import' })}</div></div>` },
    { name: 'Balanced card', note: 'A coloured card confirms your books agree.', cls: 'fixed',
      html: () => `${ui.top('Balance checks')}<div style="margin:auto -8px">${ui.ask('~Subscriptions', `<div class="grow"><h2 class="say xl">No gaps</h2><p class="p mt16">${hmNoGap}</p><div class="fx g8 mt24">${ui.btn('Back to Home', { kind: 'full', flex: 1, go: 'home' })}${ui.btn('Import', { go: 'statement-import' })}</div></div>`, 'min-height:420px')}</div>` },
    { name: 'By account', note: 'Each account with its latest balance and check.', cls: 'fixed',
      html: () => `${ui.top('Balance checks')}<h2 class="say mt24">No gaps</h2><p class="p mt8">${hmNoGap}</p>
        <div class="mt24" style="border-top:1px solid var(--ink)">${BANKS.map(b => hmLine([`<span style="min-width:0"><span class="b" style="display:block;${hmCut}">${b.name} ••${b.end}</span><span class="s">${b.balance == null ? 'No balance in its messages' : 'Adds up'}</span></span>`, hmR(b.balance == null ? '–' : money(b.balance))], '1fr auto', { h: 64, go: 'banks' })).join('')}</div>
        <div class="grow">${ui.btn('Import statement', { wide: 1, go: 'statement-import' })}</div>` },
    { name: 'Equals', note: 'One large equals sign: what you have matches what Fincy saw.', cls: 'fixed',
      html: () => `${ui.top('Balance checks')}<div class="mid" style="margin:auto 0"><p class="num" style="font-size:180px;font-weight:200">=</p><h2 class="say mt16">No gaps</h2><p class="p mt12" style="max-width:280px;margin-inline:auto">${hmNoGap}</p></div><div class="col g8">${ui.btn('Back to Home', { kind: 'full', wide: 1, go: 'home' })}${ui.btn('Import statement', { wide: 1, kind: 'text', go: 'statement-import' })}</div>` },
  ],
});
