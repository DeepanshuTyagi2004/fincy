// profilemore: banks, invites, UPI IDs, language, help, terms and the goodbye page.

/* ---------- shared ---------- */
const PMORE_G = 'Banks and help';
const pmoreInk = '#140a04';
/** A silk panel whose words stay dark in both themes. */
const pmoreSilkCss = `.sk { position: relative; overflow: hidden; border-radius: var(--r-card); background: var(--dye2); color: ${pmoreInk}; --ink: ${pmoreInk}; --soft: ${pmoreInk}; --line: ${pmoreInk}33; --faint: ${pmoreInk}66; } .sk > canvas.silk { position: absolute; inset: 0; } .sk > .in { position: relative; display: flex; flex-direction: column; padding: 20px; min-height: inherit; } .sk .btn { border-color: ${pmoreInk}55; background: none; } .sk .btn.full { background: ${pmoreInk}; border-color: ${pmoreInk}; color: var(--dye2); }`;
const pmoreSk = (cat, inner, style = '', cls = '') => `<div class="sk ${cls}" style="${ui.dye(cat)}${style}">${ui.silk(cat)}<div class="in">${inner}</div></div>`;
/** Follows a sideways pager: calls fn with the slide nearest the middle. */
function pmorePager(el, fn) {
  const box = el.querySelector('[data-pager]');
  if (!box) return;
  let at = 0;
  box.onscroll = () => {
    const mid = box.scrollLeft + box.clientWidth / 2;
    const n = [...box.children].reduce((best, c, i, all) => Math.abs(c.offsetLeft + c.offsetWidth / 2 - mid) < Math.abs(all[best].offsetLeft + all[best].offsetWidth / 2 - mid) ? i : best, 0);
    if (n !== at) { at = n; fn(n); }
  };
  return n => box.children[n].scrollIntoView({ behavior: 'smooth', inline: 'center', block: 'nearest' });
}
const pmorePagerCss = `[data-pager] { position: relative; } [data-pager] > * { width: calc(100% - 40px); scroll-snap-align: center; } .where { display: flex; justify-content: space-between; align-items: center; min-height: 44px; font-size: 15px; }`;

/* ---------- banks ---------- */
const PMORE_ACCOUNTS = [
  { ...BANKS[0], last: 'Today, 5:30 pm', how: 'Bank SMS and email', cat: 'Transport', msg: () => `Sent ${money(23700)} from HDFC Bank A/c XX4821 to Uber on 23-12-26. Avl bal ${money(6428050)}.`, note: 'Balance read from each message' },
  { ...BANKS[1], last: '21 Dec, 1:11 pm', how: 'Bank SMS', cat: 'Food', msg: () => `${money(25400)} spent from slice A/c XX0937 at Swiggy. Balance ${money(812000)}.`, note: `${money(48000)} came in without a message` },
  { ...BANKS[2], last: '19 Dec, 5:15 pm', how: 'Bank SMS', cat: 'Shopping', msg: () => `${money(89900)} spent on ICICI Bank Card XX7710 at Amazon on 19-Dec.`, note: 'Card messages carry no balance' },
];
const PMORE_KNOWN = PMORE_ACCOUNTS.reduce((t, a) => t + (a.balance || 0), 0);
const pmoreAcctTile = a => ui.tile({ icon: a.kind === 'Credit card' ? 'card' : 'bank' });

screen('banks', {
  title: 'Bank accounts', group: PMORE_G, from: 'profile',
  alts: [
    { name: 'Open account list', note: 'What you have across accounts, then each one with when it last spoke.',
      css: `.acct { display: block; width: 100%; padding: 18px 0; border-bottom: 1px solid var(--line); } .acct .fx { gap: 14px; }`,
      html: () => `${ui.top('Bank accounts')}
        <p class="s mt16">Known balance in 2 accounts</p><p class="mt8">${ui.num(PMORE_KNOWN, 'n60', { exact: true })}</p>
        <div class="mt24" style="border-top:1px solid var(--line)">${PMORE_ACCOUNTS.map(a => `<button class="acct" data-go="transactions"><span class="fx">${pmoreAcctTile(a)}<span class="f1"><b class="b">${a.name}</b><br><span class="s">${a.kind} ending ${a.end}</span></span><span class="end">${a.balance == null ? '<span class="s">No balance</span>' : `<b class="b tn">${money(a.balance)}</b>`}</span></span>
          <span class="s fx bt mt12"><span>${a.how}</span><span>Last message ${a.last.startsWith('Today') ? 'today' : a.last.split(',')[0]}</span></span></button>`).join('')}</div>
        <div class="mt8">${ui.row({ title: 'Balance checks', sub: 'Money that moved without a message', chevron: 1, go: 'balance-checks' })}${ui.row({ title: 'Supported banks', sub: 'What else Fincy can read', chevron: 1, go: 'banks-supported' })}</div>
        <div class="mt16">${ui.btn('Add a bank statement', { wide: 1, icon: 'upload', go: 'statement-import' })}</div>` },
    { name: 'Lead card', note: 'Your main account fills a silk card with its latest message inside.',
      css: `${pmoreSilkCss} .msg { border-top: 1px solid var(--line); margin-top: 20px; padding-top: 14px; font-size: 14px; line-height: 1.45; text-align: left; width: 100%; min-height: 44px; } .two { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; } .two > button { min-height: 188px; display: flex; flex-direction: column; text-align: left; }`,
      html: () => { const [a, ...rest] = PMORE_ACCOUNTS; return `${ui.top('Bank accounts', { actions: ui.ib('plus', 'Supported banks', { go: 'banks-supported' }) })}
        <div class="mt12" style="margin-inline:-8px">${pmoreSk('Groceries', `<div class="fx bt"><b class="b">${a.name}</b><span>${a.end}</span></div>
          <p style="margin-top:80px">Balance</p><p class="mt8">${ui.num(a.balance, 'n60', { exact: true })}</p>
          <button class="msg" data-go="original-sms">${a.msg()}<br><b class="b">${a.last}</b></button>`)}</div>
        <div class="two mt12" style="margin-inline:-8px">${rest.map(r => `<button class="card" data-go="transactions">${pmoreAcctTile(r)}<b class="b mt12">${r.name}</b><span class="s">${r.kind} ${r.end}</span><span class="grow mt16">${r.balance == null ? '<span class="num n24">No balance</span>' : ui.num(r.balance, 'n32')}</span><span class="s mt8">${r.last}</span></button>`).join('')}</div>
        ${ui.sec('How they are read')}<p class="p">From the SMS your bank sends, on this phone. HDFC Bank also from email.</p>
        <div class="mt16">${ui.btn('Balance checks', { wide: 1, go: 'balance-checks' })}</div>`; } },
    { name: 'Account ledger', note: 'Every account, balance, source and last message in ruled tables.',
      css: `table { width: 100%; border-collapse: collapse; font-size: 15px; table-layout: fixed; } th { font-weight: 400; color: var(--soft); font-size: 13px; text-align: left; padding: 8px 0; border-bottom: 1px solid var(--ink); } td { padding: 0; border-bottom: 1px solid var(--line); vertical-align: middle; } td > button { display: block; width: 100%; min-height: 56px; padding: 8px 0; text-align: inherit; } th:nth-child(n+2), td:nth-child(n+2) { text-align: right; } .bar { display: flex; gap: 2px; height: 8px; margin-top: 16px; } .bar i { background: var(--ink); } .bar i + i { background: var(--faint); } .m { width: 100%; text-align: left; min-height: 44px; padding: 12px 0; border-bottom: 1px solid var(--line); font-size: 13px; line-height: 1.45; }`,
      html: () => `${ui.top('Bank accounts')}
        <div class="fx bt mt16"><span class="soft">Known balance</span>${ui.num(PMORE_KNOWN, 'n32', { exact: true })}</div>
        <div class="bar" role="img" aria-label="HDFC Bank holds most of it">${PMORE_ACCOUNTS.filter(a => a.balance).map(a => `<i style="flex:${a.balance}"></i>`).join('')}</div>
        <table class="mt16 tn"><colgroup><col><col style="width:128px"></colgroup><tr><th>Account</th><th>Balance</th></tr>
          ${PMORE_ACCOUNTS.map(a => `<tr><td><button data-go="transactions"><b class="b">${a.name}</b> <span class="s">${a.end}</span><br><span class="s">${a.kind}</span></button></td><td>${a.balance == null ? '<span class="s">Not in messages</span>' : money(a.balance)}</td></tr>`).join('')}</table>
        ${ui.sec('How each is read')}<table><colgroup><col><col style="width:148px"></colgroup><tr><th>Source</th><th>Last message</th></tr>
          ${PMORE_ACCOUNTS.map(a => `<tr><td><button data-go="original-sms">${a.name}<br><span class="s">${a.how}</span></button></td><td class="s">${a.last}</td></tr>`).join('')}</table>
        ${ui.sec('Latest messages')}${PMORE_ACCOUNTS.map(a => `<button class="m" data-go="original-sms">${a.msg()}</button>`).join('')}
        <div class="mt8">${ui.row({ title: 'Balance checks', chevron: 1, go: 'balance-checks' })}${ui.row({ title: 'Supported banks', chevron: 1, go: 'banks-supported' })}</div>` },
    { name: 'One account', note: 'Swipe between accounts; each gets the whole screen.', cls: 'fixed',
      css: `${pmorePagerCss} [data-pager] { flex: 1; min-height: 0; align-items: stretch; margin-top: 8px; } .pg { display: flex; flex-direction: column; border-top: 1.5px solid var(--ink); padding-top: 16px; min-height: 0; overflow-y: auto; scrollbar-width: none; } .big { margin: auto 0; padding: 16px 0; } .q { text-align: left; font-size: 20px; line-height: 1.35; letter-spacing: -.02em; border-top: 1px solid var(--line); padding: 16px 0; min-height: 44px; }`,
      html: () => `${ui.top('Bank accounts', { actions: ui.ib('plus', 'Supported banks', { go: 'banks-supported' }) })}
        <div class="x" data-pager>${PMORE_ACCOUNTS.map(a => `<section class="pg"><h2 class="say m">${a.name}</h2><p class="soft mt4">${a.kind} ending ${a.end}</p>
          <div class="big">${a.balance == null ? '<p class="say xl">Balance<br>not known</p>' : `<p class="s">Balance</p><p class="mt12">${ui.num(a.balance, 'n60')}</p>`}<p class="p mt12">${a.note}</p></div>
          <button class="q" data-go="original-sms">${a.msg()}</button><p class="s">${a.last}. Read from ${a.how.replace('Bank', 'bank')}.</p></section>`).join('')}</div>
        <div class="where"><button class="go" data-go="balance-checks">Balance checks</button><span class="soft" data-n>1 of 3</span></div>
        ${ui.btn('See its payments', { kind: 'full', wide: 1, go: 'transactions' })}`,
      mount(el) { pmorePager(el, n => { el.querySelector('[data-n]').textContent = `${n + 1} of 3`; }); } },
  ],
});

/* ---------- supported banks ---------- */
const PMORE_KINDS = [
  ['Banks', 'HDFC Bank|State Bank of India|ICICI Bank|Axis Bank|Kotak Mahindra Bank|Canara Bank|Punjab National Bank|Bank of Baroda|Union Bank of India|Indian Bank|Bank of India|Central Bank of India|IDFC First Bank|Yes Bank|IndusInd Bank|Federal Bank|IDBI Bank|RBL Bank|Bandhan Bank|HSBC|Standard Chartered|South Indian Bank|City Union Bank|Karnataka Bank|Karur Vysya Bank|Tamilnad Mercantile Bank|Dhanlaxmi Bank|CSB Bank|DCB Bank|DBS Bank|UCO Bank|Indian Overseas Bank|Bank of Maharashtra|Punjab & Sind Bank|Jammu & Kashmir Bank|Saraswat Bank|SVC Bank|Post Office Savings Bank|Citi|Kerala Gramin Bank|Kerala Bank'],
  ['Small finance banks', 'slice|AU Small Finance Bank|Equitas Small Finance Bank|Ujjivan Small Finance Bank|Jana Small Finance Bank|Suryoday Small Finance Bank|Utkarsh Small Finance Bank|ESAF Small Finance Bank'],
  ['Payments banks', 'Paytm Payments Bank|Airtel Payments Bank|Jio Payments Bank|India Post Payments Bank|NSDL Payments Bank|Fino Payments Bank'],
  ['Wallets', 'MobiKwik'],
  ['Cards', 'SBI Card|American Express|OneCard|BOBCARD'],
].map(([kind, names]) => [kind, names.split('|')]);
const PMORE_ALL = PMORE_KINDS.flatMap(k => k[1]);
const PMORE_FOUND = BANKS.map(b => b.name);
const pmoreRest = () => PMORE_KINDS.map(([k, names]) => [k, names.filter(n => !PMORE_FOUND.includes(n))]).filter(k => k[1].length);
const pmoreBankRow = (name, found) => ui.row({ still: 1, tile: ui.tile({ name }), title: name, after: found ? `<span class="s">On your phone</span>` : '' });
const pmoreGroups = () => `<section data-group>${ui.sec('Found on your phone')}${PMORE_FOUND.map(n => pmoreBankRow(n, false)).join('')}</section>
  ${pmoreRest().map(([k, names]) => `<section data-group>${ui.sec(k, String(names.length))}${names.map(n => pmoreBankRow(n)).join('')}</section>`).join('')}
  <div data-none class="mt36" hidden><p class="say m">No bank matches</p><p class="p mt8">Check the spelling, or tell us which bank to add.</p></div>`;
/** Hides headings with nothing under them while searching. */
function pmoreSearch(el, item = '.row') {
  el.querySelector('input').addEventListener('input', e => {
    const q = e.target.value.trim().toLowerCase();
    for (const r of el.querySelectorAll(item)) r.hidden = !r.textContent.toLowerCase().includes(q);
    for (const g of el.querySelectorAll('[data-group]')) g.hidden = ![...g.querySelectorAll(item)].some(r => !r.hidden);
    el.querySelector('[data-none]').hidden = [...el.querySelectorAll(item)].some(r => !r.hidden);
  });
}

screen('banks-supported', {
  title: 'Supported banks', group: PMORE_G, from: 'banks',
  alts: [
    { name: 'Searchable list', note: 'Search on top, yours first, then every name by kind.',
      css: `.un { width: 100%; text-align: left; border-block: 1px solid var(--line); padding: 14px 0; margin-top: 16px; display: flex; gap: 12px; align-items: center; }`,
      html: () => `${ui.top('Supported banks')}<div class="mt8">${ui.find('Search banks')}</div>
        <button class="un" data-open="bank-request"><span class="f1">We saw messages from 2 senders we can't read yet.<br><b class="b">Request your bank</b></span>${ui.icon('next', 1)}</button>
        ${pmoreGroups()}<div class="mt24">${ui.btn("My bank isn't listed", { wide: 1, open: 'bank-request' })}</div>`,
      mount(el) { pmoreSearch(el); } },
    { name: 'Unread first', note: 'The senders Fincy cannot read lead, as something to act on.',
      html: () => `${ui.top('Supported banks')}
        <div class="mt12" style="margin-inline:-8px">${ui.ask('~Personal', `<h2 class="say" style="padding-top:64px">2 senders we can't read yet</h2><p class="p mt12">Tell us the bank and Fincy learns its messages.</p><div class="mt16">${ui.btn('Request your bank', { kind: 'full', wide: 1, open: 'bank-request' })}</div>`)}</div>
        <div class="mt16">${ui.find(`Search ${PMORE_ALL.length} banks`)}</div>${pmoreGroups()}`,
      mount(el) { pmoreSearch(el); } },
    { name: 'Directory', note: 'Names in two columns, so you can scan the whole list quickly.',
      css: `.cols { display: grid; grid-template-columns: 1fr 1fr; column-gap: 16px; } .n { border-bottom: 1px solid var(--line); min-height: 44px; display: flex; align-items: center; justify-content: space-between; gap: 6px; font-size: 13px; line-height: 1.3; padding: 6px 0; min-width: 0; } .n.on { font-weight: 600; } .n svg { width: 16px; height: 16px; }`,
      html: () => `${ui.top('Supported banks', { actions: ui.ib('plus', "My bank isn't listed", { open: 'bank-request' }) })}<div class="mt8">${ui.find('Search banks')}</div>
        <section data-group>${ui.sec('Found on your phone', String(PMORE_FOUND.length))}<div class="cols">${PMORE_FOUND.map(n => `<span class="n on">${n}${ui.icon('check', 1)}</span>`).join('')}</div></section>
        ${pmoreRest().map(([k, names]) => `<section data-group>${ui.sec(k, String(names.length))}<div class="cols">${names.map(n => `<span class="n">${n}</span>`).join('')}</div></section>`).join('')}
        <div data-none class="mt36" hidden><p class="say m">No bank matches</p><p class="p mt8">Check the spelling, or tell us which bank to add.</p></div>
        <div class="mt24">${ui.btn("My bank isn't listed", { wide: 1, open: 'bank-request' })}</div>`,
      mount(el) { pmoreSearch(el, '.n'); } },
    { name: 'Yes or no', note: 'Type your bank and get one plain answer.', cls: 'fixed',
      css: `.ans { margin: auto 0; min-height: 0; } .ans .say { font-size: 56px; line-height: .98; letter-spacing: -.05em; } .try { display: flex; flex-wrap: wrap; gap: 8px; }`,
      html: () => `${ui.top('Supported banks')}<h2 class="say m mt24">Which is your bank?</h2><div class="mt16">${ui.find('Bank name')}</div>
        <div class="ans" data-ans aria-live="polite"></div>
        <p class="s">Found on your phone</p><div class="try mt8">${PMORE_FOUND.map(n => `<button class="chip" data-try="${n}">${n}</button>`).join('')}</div>
        <div class="mt16" data-ask>${ui.btn("My bank isn't listed", { wide: 1, open: 'bank-request' })}</div>`,
      mount(el) {
        const input = el.querySelector('input'), box = el.querySelector('[data-ans]');
        const paint = () => {
          const q = input.value.trim().toLowerCase(), hits = q ? PMORE_ALL.filter(n => n.toLowerCase().includes(q)) : [];
          box.innerHTML = !q ? `<p class="num n74">${PMORE_ALL.length}</p><p class="p mt12">banks, cards and wallets can be read. Messages from 2 senders on this phone cannot yet.</p>`
            : hits.length ? `<p class="say">Yes, it's read.</p><p class="p mt16">${hits.slice(0, 4).join(', ')}${hits.length > 4 ? ` and ${hits.length - 4} more` : ''}</p>`
              : `<p class="say">Not yet.</p><p class="p mt16">Ask for it below and Fincy will learn its messages.</p>`;
        };
        input.addEventListener('input', paint);
        el.querySelectorAll('[data-try]').forEach(b => b.onclick = () => { input.value = b.dataset.try; paint(); });
        paint();
      } },
  ],
});

/* ---------- ask for a bank ---------- */
const PMORE_SMS = 'Dear Customer, A/c XX3021 is debited by Rs.450.00 on 22-12-26 to SHARMA TEA. Ref 635698124410. -Nainital Bank';
const pmoreMask = t => t.replace(/\d/g, 'X');
const pmoreSent = 'Thanks. We\'ll add your bank soon.';
const pmorePaste = `<textarea rows="4" aria-label="Bank message, numbers removed" placeholder="Paste one message from this bank"></textarea>`;
const pmoreAreaCss = `textarea { display: block; width: 100%; resize: none; outline: 0; font-size: 14px; line-height: 1.5; background: none; border: 0; color: inherit; } textarea::placeholder { color: var(--soft); }`;
/** Numbers become X as soon as the message lands, so they never leave the phone. */
function pmoreMasking(el) {
  const area = el.querySelector('textarea');
  area?.addEventListener('input', () => { const at = area.selectionStart; area.value = pmoreMask(area.value); area.setSelectionRange(at, at); area.dispatchEvent(new Event('masked')); });
  el.querySelector('[data-paste]')?.addEventListener('click', () => { area.value = pmoreMask(PMORE_SMS); area.dispatchEvent(new Event('masked')); });
}
const pmorePasteBtn = '<button class="go b" data-paste>Paste</button>';
/** What may leave the phone: UPI IDs and emails, names after "Dear", "to", "from" and the like, then every digit, all as X. */
const pmoreHide = t => t
  .replace(/[^\s@]+@[^\s@]*[^\s@.,;:)]/g, 'XXXX@XXX')
  .replace(/\b([Dd]ear|Mr|Mrs|Ms|Shri|Smt|[Tt]o|TO|[Ff]rom|FROM|[Bb]y)(\.? +)((?:[A-Z][A-Za-z']*(?: +|\b)){1,4})/g, (all, word, gap, name) =>
    /\b(Customer|User|Sir|Madam|Bank|BANK|A|Ac|Acct|Account|Card|UPI|Rs|INR|Avl|VPA|Your|YOUR)\b/.test(name) ? all : word + gap + name.replace(/[A-Za-z']+/g, m => 'X'.repeat(m.length)))
  .replace(/\p{Nd}/gu, 'X');
/** The bank a message names, taking the last one: banks sign at the end. */
const pmoreBankIn = t => [...t.matchAll(/\b(?:Bank of [A-Z][a-z]+|(?:(?!Dear\b|Your\b)[A-Z][A-Za-z]+ ){1,3}Bank(?: of [A-Z][a-z]+)?)\b/g)].at(-1)?.[0] || '';

sheet('bank-request', {
  title: "My bank isn't listed", group: PMORE_G, over: 'banks-supported',
  alts: [
    { name: 'Two fields', note: 'Name the bank, add a message if you like, send.',
      css: `${pmoreAreaCss} .box { border-bottom: 1px solid var(--faint); padding-bottom: 8px; }`,
      html: () => `<div class="mt8">${ui.field('Bank name', { value: 'Nainital Bank', hint: 'Bank name' })}</div>
        <div class="fx bt mt24"><span class="s">A message from it (optional)</span>${pmorePasteBtn}</div><div class="box">${pmorePaste}</div>
        <p class="s mt12">Every number turns into X on your phone before anything is sent.</p>
        <div class="mt24">${ui.btn('Send request', { kind: 'full', wide: 1, close: 1, say: pmoreSent })}</div>`,
      mount: pmoreMasking },
    { name: 'Teach Fincy', note: 'A silk card holds the message and shows its numbers hidden.',
      css: `${pmoreSilkCss} ${pmoreAreaCss} textarea { font-size: 15px; } textarea::placeholder { color: ${pmoreInk}; }`,
      html: () => `<div style="margin-inline:-8px">${pmoreSk('Transport', `<p class="b">What it will look like to us</p><div class="mt36">${pmorePaste.replace('rows="4"', 'rows="5"')}</div><div class="fx bt mt12"><span class="s">Numbers shown as X</span><button class="btn sm" data-paste>Paste message</button></div>`)}</div>
        <div class="mt24">${ui.field('Which bank sent it?', { value: 'Nainital Bank', hint: 'Bank name' })}</div>
        <div class="mt24">${ui.btn('Send request', { kind: 'full', wide: 1, close: 1, say: pmoreSent })}</div>`,
      mount(el) { pmoreMasking(el); el.querySelector('textarea').value = pmoreMask(PMORE_SMS); } },
    { name: 'Receipt', note: 'Shows line by line exactly what is sent, and what never is.',
      css: `${pmoreAreaCss} .l { display: grid; grid-template-columns: 88px 1fr; gap: 12px; border-bottom: 1px solid var(--line); padding: 14px 0; align-items: start; font-size: 15px; } .l input { width: 100%; min-height: 44px; margin: -11px 0; outline: 0; font-weight: 500; }`,
      html: () => `<label class="l"><span class="soft">Bank</span><input value="Nainital Bank" placeholder="Bank name"></label>
        <div class="l"><span class="soft">Message</span><div>${pmorePaste.replace('rows="4"', 'rows="3"')}<div class="end" style="margin-bottom:-12px">${pmorePasteBtn}</div></div></div>
        ${ui.sec('Sent with this request')}
        <div class="l"><span class="soft">Sends</span><span>Bank name and the message above, numbers as X</span></div>
        <div class="l"><span class="soft">Never</span><span>Account numbers, amounts, your payments</span></div>
        <div class="mt24">${ui.btn('Send request', { kind: 'full', wide: 1, close: 1, say: pmoreSent })}</div>`,
      mount: pmoreMasking },
    { name: 'One question', note: 'Asks the name first, then the message, one screen each.', tall: true,
      css: `height: 100%; ${pmoreAreaCss} > div { height: 100%; display: flex; flex-direction: column; } .big { width: 100%; font-size: 36px; font-weight: 300; letter-spacing: -.045em; border-bottom: 1.5px solid var(--ink); outline: 0; padding: 8px 0; } textarea { font-size: 20px; letter-spacing: -.015em; border-bottom: 1.5px solid var(--ink); padding-bottom: 8px; }`,
      html: () => `<div data-step="1">${ui.steps(1, 2)}<p class="say mt36">Which bank should Fincy learn?</p><input class="big mt36" aria-label="Bank name" value="Nainital Bank" placeholder="Bank name"><div class="grow">${ui.btn('Next', { kind: 'full', wide: 1, cls: 'nx' })}</div></div>
        <div data-step="2" hidden>${ui.steps(2, 2)}<p class="say mt36">Paste one of its messages</p><p class="p mt12">Numbers turn into X on your phone. You can skip this.</p><div class="mt24">${pmorePaste}</div><div class="mt8">${pmorePasteBtn}</div><div class="grow">${ui.btn('Send request', { kind: 'full', wide: 1, close: 1, say: pmoreSent })}</div></div>`,
      mount(el) { pmoreMasking(el); el.querySelector('.nx').onclick = () => { el.querySelector('[data-step="1"]').hidden = true; el.querySelector('[data-step="2"]').hidden = false; }; } },
    { name: 'See what is sent', note: 'Paste a message and read, live, exactly what leaves your phone.', tall: true,
      css: `${pmoreSilkCss} textarea { display: block; width: 100%; resize: none; outline: 0; font-size: 15px; line-height: 1.5; } textarea::placeholder { color: ${pmoreInk}; opacity: .48; }
        .sent { border: 1px solid var(--line); border-radius: var(--r-card); padding: 14px 16px; min-height: 112px; font-size: 15px; line-height: 1.5; overflow-wrap: anywhere; } .sent.none { border-style: dashed; color: var(--soft); }
        .bank input { width: 100%; min-height: 44px; outline: 0; font-size: 17px; font-weight: 500; border-bottom: 1px solid var(--faint); } .bank input::placeholder { color: var(--soft); font-weight: 400; } .bank span { font-size: 13px; color: var(--soft); }`,
      html: () => `<div data-form><p class="p">Account numbers, card numbers and amounts are turned into X on this phone, before anything is sent.</p>
        <div class="mt12" style="margin-inline:-8px">${pmoreSk('~Transport', `<div class="fx bt g12"><b class="b">One message from the bank</b><button class="go b" data-fill>Paste</button></div><textarea class="mt8" rows="4" maxlength="500" aria-label="Bank message" placeholder="${esc('Example: ' + PMORE_SMS)}"></textarea>`)}</div>
        <label class="bank mt16" style="display:block"><span data-how>Bank name</span><input placeholder="Which bank is it?" maxlength="40" autocomplete="off"></label>
        <p class="b mt24">What will be sent</p><div class="sent none mt8" aria-live="polite" data-preview></div>
        <p class="s mt8">Names and UPI IDs are hidden where Fincy can spot them. Read the preview before you send.</p>
        <div class="mt16">${ui.btn('Send request', { kind: 'full', wide: 1, off: 1, cls: 'send' })}</div></div>
        <div data-done hidden><p class="say mt24" data-thanks></p><p class="p mt12">We will add it to the banks Fincy reads. This is all that was sent.</p><div class="sent mt16" data-copy></div><div class="mt24">${ui.btn('Done', { kind: 'full', wide: 1, close: 1 })}</div></div>`,
      mount(el) {
        const $ = q => el.querySelector(q), area = $('textarea'), bank = $('.bank input'), send = $('.send'), view = $('[data-preview]');
        let typed = false;
        const paint = () => {
          if (!typed) bank.value = pmoreBankIn(area.value);
          $('[data-how]').textContent = !typed && bank.value ? 'Bank name, read from the message' : 'Bank name';
          const text = pmoreHide(area.value.trim());
          view.textContent = text || 'Nothing yet. Paste a message and it shows here with its numbers as X.';
          view.classList.toggle('none', !text);
          send.disabled = !bank.value.trim();
        };
        area.oninput = paint;
        bank.oninput = () => { typed = !!bank.value; paint(); };
        $('[data-fill]').onclick = () => { area.value = PMORE_SMS; paint(); };
        send.onclick = () => {
          $('[data-thanks]').textContent = `Request sent for ${bank.value.trim()}`;
          $('[data-copy]').textContent = view.classList.contains('none') ? `Bank name: ${bank.value.trim()}. No message.` : view.textContent;
          $('[data-form]').hidden = true; $('[data-done]').hidden = false; el.scrollTop = 0;
        };
        paint();
      } },
  ],
});

/* ---------- invite friends ---------- */
const PMORE_CODE = 'AARAV23';
const pmoreInviteSays = 'Friends who join with your code get 30 days of Premium, and so do you.';
const pmoreShare = (o = {}) => ui.btn('Share invite', { kind: 'full', icon: 'share', open: 'invite-sheet', ...o });

screen('invite-friends', {
  title: 'Invite friends', group: PMORE_G, from: 'profile',
  alts: [
    { name: 'Your code', note: 'The code, large, with who has joined underneath.',
      css: `.code { display: flex; align-items: center; justify-content: space-between; width: 100%; border-block: 1px solid var(--line); min-height: 96px; margin-top: 32px; }`,
      html: () => `${ui.top('Invite friends')}<h2 class="say xl mt24">A month each, on us</h2><p class="p mt16">${pmoreInviteSays}</p>
        <button class="code" data-say="Code copied" aria-label="Copy code ${PMORE_CODE}"><span><span class="s">Your code</span><br><span class="num n44">${PMORE_CODE}</span></span>${ui.icon('copy')}</button>
        ${ui.sec('Joined', '2 free months earned')}${ui.row({ still: 1, tile: ui.face('riya'), title: 'Riya Shah', sub: 'Joined 4 Nov', end: '30 days' })}${ui.row({ still: 1, tile: ui.face('karan'), title: 'Karan Mehta', sub: 'Joined 17 Nov', end: '30 days' })}
        ${ui.foot(pmoreShare({ wide: 1 }))}` },
    { name: 'Gift card', note: 'A silk gift card with your code, made to be passed on.',
      css: `${pmoreSilkCss} .sk { min-height: 420px; }`,
      html: () => `${ui.top('Invite friends')}<div class="mt12" style="margin-inline:-8px">${pmoreSk('Subscriptions', `<div class="fx bt"><b class="b">Fincy Premium</b><span>From ${ME.first}</span></div>
          <p class="say xl grow" style="font-size:60px">30 days,<br>for both<br>of you</p>
          <button class="fx bt mt24" data-say="Code copied" style="width:100%;border-top:1px solid var(--line);min-height:64px;margin-bottom:-12px"><span class="num n32">${PMORE_CODE}</span><span class="b">Copy code</span></button>`, 'min-height:420px')}</div>
        <p class="p mt16">${pmoreInviteSays}</p>
        <button class="fx g12 mt16" data-go="splits" style="width:100%;min-height:56px;border-block:1px solid var(--line)">${ui.faces(['riya', 'karan'])}<span class="f1">2 friends joined</span><b class="b">2 months</b></button>
        ${ui.foot(pmoreShare({ wide: 1 }))}` },
    { name: 'Referral book', note: 'Code, tally, each friend and who you could still ask.',
      css: `.t { display: grid; grid-template-columns: 1fr 1fr; border-block: 1px solid var(--ink); margin-top: 16px; } .t > div { padding: 12px 0; } .t > div + div { border-left: 1px solid var(--line); padding-left: 16px; } .row { border-bottom: 1px solid var(--line); min-height: 60px; }`,
      html: () => `${ui.top('Invite friends')}<p class="p mt12">${pmoreInviteSays}</p>
        <div class="t"><div><span class="s">Friends joined</span><p class="num n32 mt4">2</p></div><div><span class="s">Free months earned</span><p class="num n32 mt4">2</p></div></div>
        ${ui.fact(`Code <b class="b" style="color:var(--ink)">${PMORE_CODE}</b>`, '<span class="go">Copy</span>', { say: 'Code copied' })}
        <div class="mt8">${pmoreShare({ wide: 1 })}</div>
        ${ui.sec('Joined')}${ui.row({ still: 1, tile: ui.face('riya'), title: 'Riya Shah', sub: '4 Nov', end: '+30 days' })}${ui.row({ still: 1, tile: ui.face('karan'), title: 'Karan Mehta', sub: '17 Nov', end: '+30 days' })}
        ${ui.sec('You split with them')}${['neha'].map(p => ui.row({ tile: ui.face(p), title: PEOPLE[p].name, sub: 'Not on Fincy yet', after: '<span class="b">Invite</span>', open: 'invite-sheet' })).join('')}` },
    { name: 'Big code', note: 'Only the code, huge, to read out across a table.', cls: 'fixed',
      css: `.mid2 { margin: auto 0; } .glyph { display: grid; grid-template-columns: repeat(2, 1fr); gap: 0 8px; width: 100%; font-size: 132px; font-weight: var(--num-w); letter-spacing: -.05em; line-height: .92; text-align: left; }`,
      html: () => `${ui.top('Invite friends')}<div class="mid2"><p class="soft">Your code</p>
          <button class="mt16" data-say="Code copied" aria-label="Copy code ${PMORE_CODE}" style="display:block;width:100%;text-align:left"><span class="num" style="display:block;font-size:128px;line-height:.9">AAR<br>AV23</span><span class="go mt12" style="display:inline-block">Tap to copy</span></button></div>
        <p class="p">${pmoreInviteSays}</p><p class="mt12 b">2 friends joined, 2 free months earned</p><div class="mt24">${pmoreShare({ wide: 1 })}</div>` },
  ],
});

/* ---------- UPI IDs ---------- */
// Fincy never sends or receives money. These IDs only tell it which transfers are between your own accounts.
const PMORE_UPI = [
  { id: 'aarav.mehta@okhdfcbank', bank: 'HDFC Bank 4821', via: 'Google Pay' },
  { id: 'aarav4417@ybl', bank: 'HDFC Bank 4821', via: 'PhonePe' },
  { id: 'aarav@slc', bank: 'slice 0937', via: 'slice' },
];
const pmorePlateCss = `.plate { background: var(--ink); color: var(--page); border-radius: var(--r-card); padding: 24px 20px; } :root[data-theme=paper] & .plate { background: var(--raised); color: var(--ink); }`;
const pmoreSelf = 'Payments between your own IDs are self-transfers, not spending.';
const pmoreCopy = (cls, inner) => `<button class="${cls}" data-open="note-copied">${inner}</button>`;
/** An ID, breaking after the @ when it is too long for one line. */
const pmoreId = id => esc(id).replace('@', '<wbr>@');

/* The owner's own list for "Not spending". */
let pmoreOwn = PMORE_UPI.map(u => u.id), pmoreGone = null;
const PMORE_HOP = { to: 'aarav@slc', amount: 500000 };
function pmoreOwnHtml() {
  const n = pmoreOwn.length, out = pmoreOwn.includes(PMORE_HOP.to);
  const card = n
    ? `<p class="b">Counted as you</p><p class="num" style="font-size:96px;margin-top:20px">${n}</p><p class="say m mt8">${n === 1 ? 'UPI ID that is yours' : 'UPI IDs that are yours'}</p><p class="mt12" style="font-size:15px">${pmoreSelf}</p>`
    : `<p class="b">No UPI IDs yet</p><p class="say grow" style="padding-top:64px">Moving your own money looks like spending</p><p class="mt12" style="font-size:15px">Add each ID you own. ${pmoreSelf}</p><div class="mt16">${ui.btn('Add your first ID', { kind: 'full', wide: 1, cls: 'first' })}</div>`;
  return `${ui.top('My UPI IDs')}<div class="mt8" style="margin-inline:-8px">${pmoreSk('~Health', card)}</div>
    ${pmoreGone ? `<div class="undo" role="status"><span class="f1">Removed ${pmoreId(pmoreGone.id)}</span><button class="go b" data-undo>Undo</button></div>` : ''}
    ${n ? `${ui.sec('Your IDs')}${pmoreOwn.map((id, i) => { const u = PMORE_UPI.find(x => x.id === id); return `<div class="own"><span class="f1"><b class="b">${pmoreId(id)}</b><small>${u ? `${u.bank}, ${u.via}` : 'Added by you'}</small></span><button class="go soft" data-rm="${i}" aria-label="Remove ${esc(id)}">Remove</button></div>`; }).join('')}` : ''}
    <form class="addid" novalidate><label class="f1">${n ? 'Add another ID' : 'Your UPI ID'}<input placeholder="name@bank" autocapitalize="off" autocomplete="off" spellcheck="false" maxlength="60" inputmode="email"></label><button class="btn sm" type="submit">Add</button></form>
    <p class="err mt8" role="alert" hidden></p>
    ${ui.sec('For example', 'This month')}<div class="hop ${out ? 'off' : ''}"><div class="fx bt g12"><b class="b">HDFC Bank to slice</b><span class="tn amt">${money(PMORE_HOP.amount)}</span></div><p class="s mt4">To ${PMORE_HOP.to}</p>
      <p class="fx bt g12 mt12 tot"><span>${out ? 'Left out. Spent in December' : 'Counted. Spent in December'}</span><b class="b tn">${money(SPENT + (out ? 0 : PMORE_HOP.amount))}</b></p></div>
    ${out ? '' : `<p class="s mt8">${PMORE_HOP.to} is not on your list, so this looks like spending.</p>`}`;
}
function pmoreOwnWire(el, c) {
  const redraw = () => { const top = el.scrollTop; el.innerHTML = pmoreOwnHtml(); pmoreOwnWire(el, c); el.scrollTop = top; Silk.soon(); };
  const input = el.querySelector('.addid input'), err = el.querySelector('[role=alert]');
  const fail = t => { err.textContent = t; err.hidden = !t; input.setAttribute('aria-invalid', !!t); };
  input.oninput = () => fail('');
  el.querySelector('.addid').onsubmit = e => {
    e.preventDefault();
    const id = input.value.trim().toLowerCase();
    if (!id) return fail('Type a UPI ID first.');
    if (!/^[a-z0-9._-]{2,}@[a-z][a-z0-9]+$/.test(id)) return fail('A UPI ID looks like name@bank.');
    if (pmoreOwn.includes(id)) return fail('That ID is already on your list.');
    pmoreOwn.push(id); pmoreGone = null; redraw(); c.say('UPI ID added');
  };
  el.querySelectorAll('[data-rm]').forEach(b => b.onclick = () => { const at = +b.dataset.rm; pmoreGone = { id: pmoreOwn.splice(at, 1)[0], at }; redraw(); });
  const undo = el.querySelector('[data-undo]');
  if (undo) undo.onclick = () => { if (!pmoreOwn.includes(pmoreGone.id)) pmoreOwn.splice(pmoreGone.at, 0, pmoreGone.id); pmoreGone = null; redraw(); };
  const first = el.querySelector('.first');
  if (first) first.onclick = () => el.querySelector('.addid input').focus();
}

screen('upi-ids', {
  title: 'My UPI IDs', group: PMORE_G, from: 'profile',
  alts: [
    { name: 'One and the rest', note: 'One of your IDs shown large; tap another to bring it up.',
      css: `${pmorePlateCss} .id { font-size: 30px; font-weight: 300; letter-spacing: -.035em; line-height: 1.15; overflow-wrap: anywhere; }`,
      html: () => `${ui.top('My UPI IDs')}<p class="p mt12">${pmoreSelf}</p><div class="plate mt16"><p class="s" style="color:inherit">Yours</p><p class="id" style="margin-top:40px" data-id></p><p class="mt8" data-bank style="font-size:15px"></p></div>
        <div class="mt12">${ui.btn('Copy ID', { wide: 1, icon: 'copy', open: 'note-copied' })}</div>
        <div class="mt16">${PMORE_UPI.map((u, i) => `<button class="row" data-pick="${i}" aria-pressed="${!i}" style="border-top:1px solid var(--line)"><span class="mm"><b>${u.id}</b><small>${u.bank}, ${u.via}</small></span><span class="s" data-tag></span></button>`).join('')}</div>`,
      mount(el) {
        const paint = at => {
          el.querySelector('[data-id]').innerHTML = pmoreId(PMORE_UPI[at].id);
          el.querySelector('[data-bank]').textContent = `${PMORE_UPI[at].bank}, ${PMORE_UPI[at].via}`;
          el.querySelectorAll('[data-pick]').forEach((b, i) => { b.setAttribute('aria-pressed', i === at); b.querySelector('[data-tag]').textContent = i === at ? 'Shown' : ''; });
        };
        el.querySelectorAll('[data-pick]').forEach(b => b.onclick = () => paint(+b.dataset.pick));
        paint(0);
      } },
    { name: 'ID card', was: 'Pay me', note: 'A silk card names the IDs Fincy counts as you.',
      css: `${pmoreSilkCss} .id { font-size: 30px; font-weight: 300; letter-spacing: -.035em; line-height: 1.15; overflow-wrap: anywhere; }`,
      html: () => `${ui.top('My UPI IDs')}<div class="mt12" style="margin-inline:-8px">${pmoreSk('Health', `<p class="b">Counted as you</p><p class="id grow" style="padding-top:88px">${pmoreId(PMORE_UPI[0].id)}</p><p class="mt8" style="font-size:15px">HDFC Bank 4821, Google Pay</p><p class="mt16" style="font-size:15px;border-top:1px solid var(--line);padding-top:12px">${pmoreSelf}</p><div class="mt16">${ui.btn('Copy ID', { kind: 'full', wide: 1, open: 'note-copied' })}</div>`, 'min-height:380px')}</div>
        ${ui.sec('Your other IDs')}${PMORE_UPI.slice(1).map(u => ui.row({ title: u.id, sub: `${u.bank}, ${u.via}`, after: ui.icon('copy', 1), open: 'note-copied' })).join('')}` },
    { name: 'ID register', note: 'Every ID with its account and app, all at once.',
      css: `.e { display: flex; align-items: center; gap: 16px; padding: 16px 0; border-bottom: 1px solid var(--line); } .e b { overflow-wrap: anywhere; }`,
      html: () => `${ui.top('My UPI IDs')}<p class="p mt12">${pmoreSelf}</p><div class="mt12" style="border-top:1px solid var(--ink)">${PMORE_UPI.map(u => `<div class="e"><div class="f1"><b class="b">${pmoreId(u.id)}</b><p class="s">${u.bank}, ${u.via}</p></div>${pmoreCopy('go', 'Copy')}</div>`).join('')}</div>` },
    { name: 'Big ID', note: 'One ID fills the screen; swipe for your others.', cls: 'fixed',
      css: `${pmorePagerCss} ${pmorePlateCss} [data-pager] { margin-block: auto; flex: none; } .plate { min-height: 300px; display: flex; flex-direction: column; justify-content: flex-end; } .plate .say { overflow-wrap: anywhere; }`,
      html: () => `${ui.top('My UPI IDs')}<p class="p mt12">${pmoreSelf}</p><div class="x" data-pager>${PMORE_UPI.map(u => `<section><div class="plate"><p class="say">${pmoreId(u.id)}</p><p class="mt12" style="font-size:15px">${u.bank}, ${u.via}</p></div></section>`).join('')}</div>
        <div class="where"><span class="soft">Swipe for more</span><span class="soft" data-n>1 of 3</span></div>${ui.btn('Copy ID', { kind: 'full', wide: 1, icon: 'copy', open: 'note-copied' })}`,
      mount(el) { pmorePager(el, n => { el.querySelector('[data-n]').textContent = `${n + 1} of 3`; }); } },
    { name: 'Not spending', note: 'Add your own IDs and watch transfers between them drop out of spending.',
      css: `${pmoreSilkCss} .own { display: flex; align-items: center; gap: 12px; min-height: 68px; padding: 10px 0; border-bottom: 1px solid var(--line); } .own b { display: block; overflow-wrap: anywhere; } .own small { display: block; font-size: 13px; color: var(--soft); } .undo { display: flex; align-items: center; gap: 12px; margin-top: 12px; padding: 4px 0; border-block: 1px solid var(--line); font-size: 15px; overflow-wrap: anywhere; }
        .addid { display: flex; align-items: flex-end; gap: 12px; margin-top: 16px; } .addid label { font-size: 13px; color: var(--soft); } .addid input { display: block; width: 100%; min-height: 44px; outline: 0; font-size: 17px; color: var(--ink); border-bottom: 1px solid var(--faint); } .addid input::placeholder { color: var(--soft); } .addid input:focus { border-color: var(--ink); }
        .hop { border: 1px solid var(--line); border-radius: var(--r-card); padding: 16px; } .hop.off .amt { text-decoration: line-through; color: var(--soft); } .tot { border-top: 1px solid var(--line); padding-top: 12px; font-size: 15px; }`,
      html: () => pmoreOwnHtml(),
      mount: pmoreOwnWire },
  ],
});

/* ---------- language ---------- */
const PMORE_LANGS = [
  ['English', 'English', 'Know where your money goes.', 'Food', 'Salary'],
  ['हिन्दी', 'Hindi', 'जानिए आपका पैसा कहाँ जाता है।', 'खाना', 'वेतन'],
  ['தமிழ்', 'Tamil', 'உங்கள் பணம் எங்கே செல்கிறது என்று அறியுங்கள்.', 'உணவு', 'சம்பளம்'],
  ['తెలుగు', 'Telugu', 'మీ డబ్బు ఎక్కడికి వెళ్తుందో తెలుసుకోండి.', 'ఆహారం', 'జీతం'],
  ['বাংলা', 'Bengali', 'আপনার টাকা কোথায় যায় জানুন।', 'খাবার', 'বেতন'],
  ['मराठी', 'Marathi', 'तुमचा पैसा कुठे जातो ते जाणून घ्या.', 'जेवण', 'पगार'],
  ['ಕನ್ನಡ', 'Kannada', 'ನಿಮ್ಮ ಹಣ ಎಲ್ಲಿಗೆ ಹೋಗುತ್ತದೆ ಎಂದು ತಿಳಿಯಿರಿ.', 'ಆಹಾರ', 'ಸಂಬಳ'],
];
let pmoreLang = 0;
const pmoreLangNote = 'The app is in English for now. More Indian languages are coming.';
const pmoreSample = l => `<span>${l[3]} −${money(48600)}</span><span>${l[4]} +${money(8500000)}</span>`;
/** Wires [data-lang] buttons: marks the choice and fills the preview. */
function pmoreLangs(el, after) {
  const paint = () => {
    const l = PMORE_LANGS[pmoreLang];
    el.querySelectorAll('[data-lang]').forEach(b => { const on = +b.dataset.lang === pmoreLang; b.setAttribute('aria-checked', on); if (b.matches('.chip')) b.setAttribute('aria-pressed', on); });
    const line = el.querySelector('[data-line]'); if (line) line.textContent = l[2];
    const sample = el.querySelector('[data-sample]'); if (sample) sample.innerHTML = pmoreSample(l);
    after?.(l);
  };
  el.querySelectorAll('[data-lang]').forEach(b => b.onclick = () => { pmoreLang = +b.dataset.lang; paint(); });
  paint();
}

screen('language', {
  title: 'Language', group: PMORE_G, from: 'settings',
  alts: [
    { name: 'Name list', note: 'Each language in its own script, with a sample line below.',
      css: `.l { display: flex; align-items: center; width: 100%; min-height: 58px; border-bottom: 1px solid var(--line); gap: 12px; } .l b { font-size: 20px; font-weight: 400; } .l svg { visibility: hidden; } .l[aria-checked=true] svg { visibility: visible; } .l[aria-checked=true] b { font-weight: 600; }`,
      html: () => `${ui.top('Language')}<div class="mt8">${PMORE_LANGS.map((l, i) => `<button class="l" role="radio" aria-checked="${i === pmoreLang}" data-lang="${i}"><b>${l[0]}</b><span class="s f1">${l[1]}</span>${ui.icon('check')}</button>`).join('')}</div>
        <p class="say m mt24" data-line style="min-height:60px"></p><p class="fx bt soft mt12 tn" data-sample></p><p class="s mt16">${pmoreLangNote}</p>`,
      mount(el) { pmoreLangs(el); } },
    { name: 'Spoken panel', note: 'The chosen language speaks on a silk panel above the choices.',
      css: `${pmoreSilkCss} .sk .in { min-height: 340px; }`,
      html: () => `${ui.top('Language')}<div class="mt12" style="margin-inline:-8px">${pmoreSk('Bills', `<p class="b" data-name></p><p class="say grow" data-line style="font-size:38px"></p><p class="fx bt mt24 tn b" data-sample style="border-top:1px solid var(--line);padding-top:14px"></p>`, 'min-height:340px')}</div>
        <div class="chips mt24" role="group">${PMORE_LANGS.map((l, i) => `<button class="chip" data-lang="${i}" aria-pressed="${i === pmoreLang}">${l[0]}</button>`).join('')}</div><p class="p mt24">${pmoreLangNote}</p>`,
      mount(el) { pmoreLangs(el, l => { el.querySelector('[data-name]').textContent = `${l[1]} preview`; }); } },
    { name: 'Phrase table', note: 'Compare the same words across every language before choosing.',
      css: `.h, .l { display: grid; grid-template-columns: 1fr 76px 76px 26px; gap: 8px; align-items: center; width: 100%; } .h { font-size: 13px; color: var(--soft); font-weight: 400; letter-spacing: 0; border-bottom: 1px solid var(--ink); padding-bottom: 8px; } .l { min-height: 60px; border-bottom: 1px solid var(--line); font-size: 15px; } .l .ck { width: 22px; height: 22px; justify-self: end; } .l[aria-checked=true] .ck { background: var(--ink); border-color: var(--ink); color: var(--page); } .l[aria-checked=true] .ck svg { opacity: 1; }`,
      html: () => `${ui.top('Language')}<div class="h mt16"><span>Language</span><span>Food</span><span>Salary</span><span></span></div>${PMORE_LANGS.map((l, i) => `<button class="l" role="radio" aria-checked="${i === pmoreLang}" data-lang="${i}"><span><b class="b">${l[0]}</b><br><span class="s">${l[1]}</span></span><span>${l[3]}</span><span>${l[4]}</span><span class="ck">${ui.icon('check')}</span></button>`).join('')}
        ${ui.sec('Sample line')}<p class="say m" data-line></p><p class="s mt16">${pmoreLangNote}</p>`,
      mount(el) { pmoreLangs(el); } },
    { name: 'Script wheel', note: 'Swipe through huge scripts and save the one you read best.', cls: 'fixed',
      css: `${pmorePagerCss} [data-pager] { flex: none; margin-block: auto; align-items: center; } .pg { text-align: center; } .pg .word { font-size: 80px; font-weight: 300; line-height: 1.3; letter-spacing: -.03em; white-space: nowrap; }`,
      html: () => `${ui.top('Language')}<div class="x" data-pager>${PMORE_LANGS.map(l => `<section class="pg"><p class="word">${l[0]}</p><p class="soft mt4">${l[1]}</p><p class="say m mt36">${l[2]}</p></section>`).join('')}</div>
        <p class="s mid">${pmoreLangNote}</p><div class="where"><button class="go" data-step="-1">Previous</button><span class="soft" data-n></span><button class="go" data-step="1">Next</button></div>
        ${ui.btn('Use this language', { kind: 'full', wide: 1, back: 1, cls: 'use', say: 'Language saved' })}`,
      mount(el) {
        let at = 0;
        const n = () => { el.querySelector('[data-n]').textContent = `${at + 1} of ${PMORE_LANGS.length}`; };
        const jump = pmorePager(el, i => { at = i; n(); });
        el.querySelectorAll('[data-step]').forEach(b => b.onclick = () => jump((at + +b.dataset.step + PMORE_LANGS.length) % PMORE_LANGS.length));
        el.querySelector('.use').addEventListener('click', () => { pmoreLang = at; });
        n();
      } },
  ],
});

/* ---------- help ---------- */
const PMORE_FAQ = [
  { topic: 'Messages', cat: 'Transport', q: 'Why does Fincy need SMS access?', short: 'Bank alerts are the only place your payments are written down.', a: 'Fincy reads transaction messages on your phone and ignores everything else.', facts: [['Reads', 'Bank and card transaction messages'], ['Ignores', 'Personal chats, one-time codes, offers'], ['Where', 'On this phone']], act: ['See your banks', 'banks'] },
  { topic: 'Privacy', cat: 'Personal', q: 'Is my data uploaded?', short: 'Your payments and categories stay on this phone.', a: 'Splits with people on Fincy, with their notes and photos, are kept on our server so everyone in them can see them.', facts: [['On this phone', 'Payments and categories'], ['On our server', 'Splits, their notes and photos'], ['Who sees a split', 'Everyone in it']], act: ['Open privacy settings', 'set-privacy'] },
  { topic: 'Splits', cat: 'Food', q: 'How are splits counted?', short: 'Each expense you split counts once, however many share it.', a: 'Free includes 3 a day. Premium has no limit.', facts: [['Counts as one', 'One expense, any number of people'], ['Free', '3 a day'], ['Premium', 'No limit']], act: ['Open splits', 'splits'] },
  { topic: 'Premium', cat: 'Subscriptions', q: 'How do I cancel Premium?', short: 'Open Settings, then Plan, and choose Manage.', a: 'You keep Premium until the end of the period you paid for.', facts: [['Where', 'Settings, Plan, Manage'], ['Billed by', 'Your store account'], ['After cancelling', 'Works until the period ends']], act: ['Open your plan', 'set-plan'] },
];
const PMORE_NEW = [['Payment alerts', 'A notification for each payment, with Split.', 'set-alerts'], ['Split limit', '3 free splits a day, then a short wait.', 'split-limit'], ['Trends', 'A year of spending, month by month.', 'trends']];
let pmoreTopic = 0;
const pmoreQ = (i, sub) => `<button class="row" data-go="help-topic" data-topic="${i}"><span class="mm"><b style="white-space:normal">${PMORE_FAQ[i].q}</b>${sub ? `<small>${PMORE_FAQ[i].topic}</small>` : ''}</span>${ui.icon('next', 1)}</button>`;
const pmorePickTopic = el => el.querySelectorAll('[data-topic]').forEach(b => b.addEventListener('click', () => { pmoreTopic = +b.dataset.topic; }));
const pmoreNewRows = () => PMORE_NEW.map(([t, b, go]) => ui.row({ title: t, sub: b, chevron: 1, go })).join('');
const pmoreWrite = (o = {}) => ui.btn('Write to us', { icon: 'mail', say: 'Opening your mail app', ...o });

screen('help', {
  title: 'Help', group: PMORE_G, from: 'profile',
  alts: [
    { name: 'Questions first', note: 'Search, the common questions, then what is new.',
      css: `.faq .row { border-bottom: 1px solid var(--line); }`,
      html: () => `${ui.top('Help and what is new')}<div class="mt8">${ui.find('Search help')}</div><div class="faq mt8">${PMORE_FAQ.map((f, i) => pmoreQ(i, 1)).join('')}</div>
        ${ui.sec('What is new')}${pmoreNewRows()}
        ${ui.sec('Still stuck?')}<p class="p">A person reads every message.</p><div class="mt16">${pmoreWrite({ wide: 1 })}</div>`,
      mount: pmorePickTopic },
    { name: 'Topic panel', note: 'A silk panel asks what you need and sorts answers by topic.',
      css: `${pmoreSilkCss} .tp { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; margin-top: 24px; } .tp button { min-height: 52px; border-radius: var(--r-tile); border: 1px solid var(--faint); padding: 0 14px; font-weight: 500; }`,
      html: () => `${ui.top('Help')}<div class="mt12" style="margin-inline:-8px">${pmoreSk('Entertainment', `<p class="say" style="padding-top:56px">What do you need a hand with?</p><div class="tp">${PMORE_FAQ.map((f, i) => `<button data-go="help-topic" data-topic="${i}">${f.topic}</button>`).join('')}<button data-go="banks-supported">Banks</button><button data-go="add">Adding cash</button></div>`)}</div>
        ${ui.sec('What is new')}${pmoreNewRows()}
        <div class="mt24">${pmoreWrite({ wide: 1, kind: 'full' })}</div><button class="go mt8 mid" data-go="terms" style="display:block;width:100%">Terms</button>`,
      mount: pmorePickTopic },
    { name: 'Manual', note: 'Every topic and its answer in one short line, like a contents page.',
      css: `.e { display: grid; grid-template-columns: 76px 1fr; gap: 12px; width: 100%; padding: 12px 0; border-bottom: 1px solid var(--line); font-size: 15px; line-height: 1.35; min-height: 56px; } .e small { display: block; font-size: 13px; color: var(--soft); margin-top: 4px; } .e > span:first-child { color: var(--soft); font-size: 13px; line-height: 1.55; }`,
      html: () => `${ui.top('Help', { actions: ui.ib('mail', 'Write to us', { say: 'Opening your mail app' }) })}<div class="mt8">${ui.find('Search help')}</div>
        <div class="mt8">${PMORE_FAQ.map((f, i) => `<button class="row e" data-go="help-topic" data-topic="${i}"><span>${f.topic}</span><span><b class="b">${f.q}</b><small>${f.short}</small></span></button>`).join('')}
          ${PMORE_NEW.map(([t, b, go]) => `<button class="row e" data-go="${go}"><span>New</span><span><b class="b">${t}</b><small>${b}</small></span></button>`).join('')}
          <button class="row e" data-go="add"><span>Cash</span><span><b class="b">Adding a cash payment</b><small>Add it by hand. It counts like any other.</small></span></button>
          <button class="row e" data-go="terms"><span>Legal</span><span><b class="b">Terms</b><small>What you agree to by using Fincy.</small></span></button></div>`,
      mount(el) { pmorePickTopic(el); } },
    { name: 'One at a time', note: 'Swipe through the big questions; write to us if none fits.', cls: 'fixed',
      css: `${pmorePagerCss} [data-pager] { flex: 1; min-height: 0; align-items: stretch; margin-top: 16px; } .pg { border-top: 1.5px solid var(--ink); padding: 16px 0 0; display: flex; flex-direction: column; text-align: left; } .pg .say { font-size: 46px; line-height: 1.04; margin: auto 0; }`,
      html: () => `${ui.top('Help')}<div class="x" data-pager>${PMORE_FAQ.map((f, i) => `<button class="pg" data-go="help-topic" data-topic="${i}"><span class="soft">${f.topic}</span><span class="say">${f.q}</span><span class="fx bt" style="width:100%;min-height:44px"><b class="b">Read the answer</b>${ui.icon('next')}</span></button>`).join('')}</div>
        <div class="where"><span class="soft">Swipe for more</span><span class="soft" data-n>1 of 4</span></div>${pmoreWrite({ wide: 1 })}`,
      mount(el) { pmorePickTopic(el); pmorePager(el, n => { el.querySelector('[data-n]').textContent = `${n + 1} of 4`; }); } },
  ],
});

/* ---------- one answer ---------- */
const pmoreHelped = () => `<div class="fx g8" style="border-top:1px solid var(--line);padding-top:12px"><span class="f1 soft">Did this help?</span>${ui.btn('Yes', { small: 1, say: 'Thanks for telling us' })}${ui.btn('No', { small: 1, say: 'Opening your mail app' })}</div>`;
const pmoreOthers = () => PMORE_FAQ.map((f, i) => i === pmoreTopic ? '' : pmoreQ(i)).join('');
/** Choosing another question redraws this answer in place. */
function pmoreSwap(el, c, alt) {
  el.querySelectorAll('[data-topic]').forEach(b => b.addEventListener('click', () => { pmoreTopic = +b.dataset.topic; el.innerHTML = alt.html(); alt.mount(el, c); el.scrollTop = 0; Silk.soon(); }));
}

screen('help-topic', {
  title: 'Help answer', group: PMORE_G, from: 'help',
  alts: [
    { name: 'Plain answer', note: 'The question large, the answer in two short paragraphs.',
      html: () => { const f = PMORE_FAQ[pmoreTopic]; return `${ui.top(f.topic)}<h2 class="say xl mt24" style="font-size:42px">${f.q}</h2><p class="mt24" style="font-size:20px;line-height:1.4;letter-spacing:-.015em">${f.short}</p><p class="p mt16" style="font-size:16px">${f.a}</p>
        <button class="go mt12 b" data-go="${f.act[1]}">${f.act[0]}</button><div class="mt24">${pmoreHelped()}</div>${ui.sec('Other questions')}${pmoreOthers()}`; },
      mount(el, c) { pmoreSwap(el, c, this); } },
    { name: 'Headline card', note: 'The short answer sits on silk, with one button to act on it.',
      css: `${pmoreSilkCss}`,
      html: () => { const f = PMORE_FAQ[pmoreTopic]; return `${ui.top('Help')}<div class="mt12" style="margin-inline:-8px">${pmoreSk(f.cat, `<p class="b">${f.q}</p><p class="say grow" style="padding-top:88px">${f.short}</p><div class="mt24">${ui.btn(f.act[0], { kind: 'full', wide: 1, go: f.act[1] })}</div>`)}</div>
        <p class="mt24" style="font-size:17px;line-height:1.5">${f.a}</p><div class="mt24">${pmoreHelped()}</div>${ui.sec('Other questions')}${pmoreOthers()}`; },
      mount(el, c) { pmoreSwap(el, c, this); } },
    { name: 'Fact sheet', note: 'The answer broken into ruled facts you can check at a glance.',
      html: () => { const f = PMORE_FAQ[pmoreTopic]; return `${ui.top(f.topic)}<h2 class="say m mt16">${f.q}</h2><p class="p mt12">${f.short} ${f.a}</p>
        <div class="mt24" style="border-top:1px solid var(--ink)">${f.facts.map(([k, v]) => `<div style="display:grid;grid-template-columns:112px 1fr;gap:12px;padding:14px 0;border-bottom:1px solid var(--line)"><span class="soft">${k}</span><span class="b">${v}</span></div>`).join('')}</div>
        <div class="mt16">${ui.btn(f.act[0], { wide: 1, go: f.act[1] })}</div>${ui.sec('Other questions')}${pmoreOthers()}<div class="mt16">${pmoreHelped()}</div>`; },
      mount(el, c) { pmoreSwap(el, c, this); } },
    { name: 'One sentence', note: 'A single huge sentence; the detail waits until you ask.', cls: 'fixed',
      css: `.one { font-size: 46px; line-height: 1.05; margin: auto 0; }`,
      html: () => { const f = PMORE_FAQ[pmoreTopic]; return `${ui.top(f.topic)}<p class="soft mt16">${f.q}</p><p class="say one">${f.short}</p>
        <div data-more hidden><p class="p" style="font-size:16px">${f.a}</p><button class="go b" data-go="${f.act[1]}">${f.act[0]}</button></div>
        <div class="mt16">${ui.btn('Tell me more', { wide: 1, cls: 'more' })}</div><div class="mt16">${pmoreHelped()}</div>`; },
      mount(el) { const b = el.querySelector('.more'); b.onclick = () => { el.querySelector('[data-more]').hidden = false; b.parentElement.hidden = true; }; } },
  ],
});

/* ---------- terms ---------- */
const PMORE_TERMS = [
  ['Your payments', 'Fincy keeps your payments and categories on this phone.'],
  ['Splits', 'Splits with people on Fincy are kept on our server.'],
  ['Premium', 'Premium is billed by your store account and renews until you cancel it there.'],
  ['Restoring', 'You can restore a purchase on any phone signed in to the same store account.'],
];
const pmoreDraft = 'Placeholder text. The final terms replace this page before release.';

screen('terms', {
  title: 'Terms', group: PMORE_G, from: 'help',
  alts: [
    { name: 'Reading page', note: 'Large, calm text under short headings.',
      html: () => `${ui.top('Terms')}<p class="s mt12" style="border-block:1px solid var(--line);padding:12px 0">${pmoreDraft}</p>
        ${PMORE_TERMS.map(([h, t]) => `<h2 class="mt36">${h}</h2><p class="mt8" style="font-size:18px;line-height:1.55">${t}</p>`).join('')}
        <button class="go mt36" data-go="help">Questions? Go to help</button>` },
    { name: 'In brief', note: 'One inverted card gives the gist before the clauses.',
      html: () => `${ui.top('Terms')}<div class="card ink mt12" style="margin-inline:-8px;padding:24px 20px"><p class="s">In brief</p><p class="say mt36">Your money stays on your phone. Splits are shared.</p><p class="s mt16">${pmoreDraft}</p></div>
        <div class="mt24">${PMORE_TERMS.map(([h, t]) => `<div style="padding:16px 0;border-bottom:1px solid var(--line)"><b class="b">${h}</b><p class="p mt4">${t}</p></div>`).join('')}</div>
        <div class="mt24">${ui.btn('Privacy settings', { wide: 1, go: 'set-privacy' })}</div>` },
    { name: 'Clause table', note: 'Contents on top; each clause sits beside its heading.',
      css: `.c { display: grid; grid-template-columns: 104px 1fr; gap: 12px; padding: 16px 0; border-bottom: 1px solid var(--line); font-size: 15px; line-height: 1.5; } .toc { display: flex; flex-wrap: wrap; column-gap: 20px; border-block: 1px solid var(--ink); margin-top: 16px; padding: 4px 0; }`,
      html: () => `${ui.top('Terms')}<div class="toc">${PMORE_TERMS.map(([h], i) => `<button class="go" data-jump="${i}">${h}</button>`).join('')}</div>
        ${PMORE_TERMS.map(([h, t]) => `<section class="c"><b class="b">${h}</b><p>${t}</p></section>`).join('')}
        <p class="s mt16">${pmoreDraft}</p><div class="mt16">${ui.row({ title: 'Your plan', sub: 'Manage or restore Premium', chevron: 1, go: 'set-plan' })}${ui.row({ title: 'Privacy', sub: 'What stays on this phone', chevron: 1, go: 'set-privacy' })}</div>`,
      mount(el) { el.querySelectorAll('[data-jump]').forEach(b => b.onclick = () => { el.querySelectorAll('.c').forEach((c, i) => { c.style.background = i === +b.dataset.jump ? 'var(--press)' : ''; }); el.querySelectorAll('.c')[+b.dataset.jump].scrollIntoView({ block: 'center', behavior: 'smooth' }); }); } },
    { name: 'Clause by clause', note: 'One clause fills the screen; Next moves on.', cls: 'fixed',
      css: `.one { margin: auto 0; } .one .say { font-size: 44px; line-height: 1.08; }`,
      html: () => `${ui.top('Terms')}<div class="steps mt8"></div><div class="one" aria-live="polite"><p class="soft" data-h></p><p class="say mt16" data-t></p></div>
        <p class="s">${pmoreDraft}</p><div class="fx g8 mt16">${ui.btn('Back', { cls: 'pv' })}${ui.btn('Next clause', { kind: 'full', flex: 1, cls: 'nx' })}</div>`,
      mount(el, { back }) {
        let at = 0;
        const paint = () => {
          el.querySelector('.steps').outerHTML = ui.steps(at + 1, PMORE_TERMS.length).replace('class="steps"', 'class="steps mt8"');
          el.querySelector('[data-h]').textContent = PMORE_TERMS[at][0]; el.querySelector('[data-t]').textContent = PMORE_TERMS[at][1];
          el.querySelector('.pv').disabled = !at;
          el.querySelector('.nx').textContent = at === PMORE_TERMS.length - 1 ? 'Done' : 'Next clause';
        };
        el.querySelector('.pv').onclick = () => { at--; paint(); };
        el.querySelector('.nx').onclick = () => { if (at === PMORE_TERMS.length - 1) return back(); at++; paint(); };
        paint();
      } },
  ],
});

/* ---------- goodbye ---------- */
const PMORE_GONE = [['Your account', 'Deleted'], ['Splits on our server', 'Deleted'], ['Backup', 'Deleted'], ['Payments on this phone', 'Cleared']];
const pmoreKept = 'Friends keep their own copy of shared splits.';
const pmoreStart = (o = {}) => ui.btn('Back to the start', { kind: 'full', wide: 1, go: 'welcome', ...o });

screen('account-deleted', {
  title: 'Account deleted', group: PMORE_G, from: 'set-delete',
  alts: [
    { name: 'Farewell', note: 'A short goodbye and exactly what was removed.', cls: 'fixed',
      html: () => `<div class="grow"><h2 class="say xl">Your account is deleted</h2><p class="p mt16" style="font-size:16px">Thank you for letting Fincy look after your month. ${pmoreKept}</p></div>
        <div class="mt24">${PMORE_GONE.map(([k, v]) => ui.fact(k, v)).join('')}</div><div class="mt24">${pmoreStart()}</div>` },
    { name: 'Send-off', note: 'A silk card waves you off; coming back is one tap.', cls: 'fixed',
      css: `${pmoreSilkCss} .sk { flex: 1; min-height: 0; margin: 0 -8px; } .sk .in { height: 100%; }`,
      html: () => `${pmoreSk('Linked', `<p class="b">Account deleted</p><p class="say grow" style="font-size:72px;line-height:.96;letter-spacing:-.05em">Go well,<br>${ME.first}.</p><p class="mt16" style="font-size:16px">Everything is cleared from this phone and our servers.</p>`)}
        <p class="s mt16">${pmoreKept}</p><div class="mt16">${pmoreStart()}</div><button class="go mt8" data-go="signin" style="display:block;width:100%;text-align:center">Create a new account</button>` },
    { name: 'Closing statement', note: 'A final receipt of what was deleted and what remains.', cls: 'fixed',
      css: `.r { display: flex; justify-content: space-between; gap: 12px; padding: 14px 0; border-bottom: 1px solid var(--line); }`,
      html: () => `<p class="soft mt24">23 December 2026, 9:41</p><h2 class="say mt8">Account closed</h2>
        <div class="mt24" style="border-top:1px solid var(--ink)">${PMORE_GONE.map(([k, v]) => `<div class="r"><span>${k}</span><b class="b">${v}</b></div>`).join('')}<div class="r"><span>Friends' copies of shared splits</span><b class="b">Kept</b></div></div>
        <p class="p mt16">If you still see payments, open Settings, then Apps, then Fincy, then Clear storage.</p><div class="grow">${pmoreStart()}</div>` },
    { name: 'Blank slate', note: 'Almost nothing on screen, like the data it describes.', cls: 'fixed',
      css: `.z { margin: auto 0; text-align: center; } .z .num { font-size: 200px; }`,
      html: () => `<div class="z"><p class="num">0</p><h2 class="mt16">Nothing of yours is left with us</h2><p class="p mt8">Your account is deleted. ${pmoreKept}</p></div>${pmoreStart()}` },
  ],
});
