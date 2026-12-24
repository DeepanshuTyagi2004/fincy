// Budgets: the tab, its empty state, one budget, new, edit, and the tab order.
// The category the user last tapped. The detail page opens on Shopping and the editor on Food when opened directly.
let budgetsPicked = null, budgetsNew = 'Bills';
const budgetsDaysLeft = DAYS - TODAY, budgetsMonthDone = TODAY / DAYS;
const budgetsOf = category => {
  const limit = BUDGETS.find(b => b.category === category)?.limit ?? 0, spentAmount = spentOn(category), left = limit - spentAmount;
  return { category, limit, spent: spentAmount, left, over: left < 0, v: spentAmount / limit, day: Math.floor(Math.max(0, left) / budgetsDaysLeft / 100) * 100, rows: spentRows.filter(p => p.category === category).sort((a, b) => b.day - a.day) };
};
// Over first, then the fullest.
const budgetsAll = () => BUDGETS.map(b => budgetsOf(b.category)).sort((a, b) => b.v - a.v);
const budgetsTotal = () => {
  const all = budgetsAll(), limit = add(all.map(b => ({ amount: b.limit }))), used = add(all.map(b => ({ amount: b.spent })));
  return { limit, spent: used, left: limit - used, day: Math.floor((limit - used) / budgetsDaysLeft / 100) * 100, over: all.filter(b => b.over) };
};
const budgetsRound = paise => Math.round(paise / 100) * 100;
const budgetsSaid = b => `${money(Math.abs(b.left))} ${b.over ? 'over' : 'left'}`;
// Spending in September, October and November, in rupees. Suggestions are the average, to the nearest 500.
const budgetsPAST = { Food: [7900, 10100, 10400], Groceries: [7100, 8600, 8300], Transport: [3000, 3600, 3550], Shopping: [3800, 14500, 10600], Bills: [2140, 2310, 2090], Rent: [14000, 14000, 14000], Health: [1499, 2100, 1850], Entertainment: [1200, 900, 1970], Subscriptions: [768, 768, 768], Personal: [2000, 1200, 2300], Overall: MONTHS.slice(2, 5).map(m => m[1] / 100) };
const budgetsSuggest = c => Math.round(budgetsPAST[c].reduce((t, n) => t + n, 0) / 3 / 500) * 50000;
const budgetsFree = () => CATEGORIES.filter(c => !BUDGETS.some(b => b.category === c));
/** Remembers which budget a link stands for, before the phone follows it. */
const budgetsRemember = el => { for (const b of el.querySelectorAll('[data-cat]')) b.addEventListener('click', () => { budgetsPicked = b.dataset.cat; }); };
const budgetsBar = (b, label = `${Math.round(b.v * 100)} percent used`) => `<span class="bm" role="img" aria-label="${label}" style="--v:${Math.min(1, b.v)};--t:${budgetsMonthDone}"><i></i><u></u></span>`;
const budgetsBarCss = `.bm { display: block; position: relative; height: 4px; background: var(--line); } .bm i { position: absolute; inset: 0 auto 0 0; width: calc(var(--v) * 100%); background: var(--dye, var(--ink)); } .bm u { position: absolute; left: calc(var(--t) * 100%); top: -4px; width: 1.5px; height: 12px; background: var(--ink); }`;
const budgetsTop = () => ui.top('Budgets', { root: true, actions: ui.ib('plus', 'Add a budget', { go: 'budget-new' }) });
const budgetsMonthLine = () => `December · ${TODAY} of ${DAYS} days`;

screen('budgets', {
  title: 'Budgets', group: 'Budgets', tab: 'Budgets',
  alts: [
    { name: 'Left to spend', note: 'What is left leads; every budget is one line with a mark for today.',
      css: `${budgetsBarCss} .bl { display: block; width: 100%; padding: 18px 0; border-top: 1px solid var(--line); } .bl .bm { margin: 12px 0 8px; }`,
      html: () => { const t = budgetsTotal(); return `${budgetsTop()}<p class="s">${budgetsMonthLine()}</p>
        <p class="mt24">${ui.num(t.left, 'n60')}</p><p class="p mt8">left of ${money(t.limit)}. About ${money(t.day)} a day for ${budgetsDaysLeft} days.</p>
        <div class="mt24">${budgetsAll().map(b => `<button class="bl" style="${ui.dye(b.category)}" data-go="budget-detail" data-cat="${b.category}"><span class="fx bt"><b class="b">${b.category}</b><b class="b tn" ${b.over ? 'style="color:var(--danger)"' : ''}>${budgetsSaid(b)}</b></span>${budgetsBar(b)}<span class="fx bt s tn"><span>${money(b.spent)} of ${money(b.limit)}</span><span>${b.over ? 'Over budget' : money(b.day) + ' a day'}</span></span></button>`).join('')}</div>
        ${ui.row({ tile: ui.tile({ icon: 'info' }), title: 'Outside budgets', sub: 'Rent, bills and the rest', end: money(SPENT - t.spent), go: 'category-breakdown' })}
        <div class="mt16">${ui.btn('Add a budget', { wide: 1, go: 'budget-new' })}</div>`; },
      mount: budgetsRemember },
    { name: 'Daily allowance', note: 'One figure to live by today, then the four budgets as cards.',
      css: `.grid { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; } .grid > button { border-radius: var(--r-card); padding: 16px; background: var(--raised); min-height: 148px; display: flex; flex-direction: column; min-width: 0; } .grid > button.ov { background: color-mix(in srgb, var(--dye) 16%, var(--page)); } .grid .num { font-size: 32px; margin-top: auto; }`,
      html: () => { const t = budgetsTotal(); return `${budgetsTop()}<div style="margin:8px -8px 0">${ui.ask('Food', `<p class="b" style="margin-top:88px">You can spend</p><p class="num n74 mt8">${money(t.day)}</p><p class="p mt8">a day until 31 December and stay inside your ${money(t.limit)}.</p>`)}</div>
        ${ui.sec('Four budgets', `${money(t.left)} left`)}<div class="grid mt8">${budgetsAll().map(b => `<button class="${b.over ? 'ov' : ''}" style="${ui.dye(b.category)}" data-go="budget-detail" data-cat="${b.category}"><span class="fx g8"><span style="color:var(--dye)">${ui.icon(CATEGORY_ICONS[b.category], 1)}</span><b class="b">${b.category}</b></span><span class="num">${money(budgetsRound(Math.abs(b.left)))}</span><span class="s mt4">${b.over ? 'over' : 'left'} of ${money(b.limit)}</span><span class="mt12">${ui.meter(b.v, b.category)}</span></button>`).join('')}</div>
        <div class="mt16">${ui.btn('Add a budget', { wide: 1, go: 'budget-new' })}</div>`; },
      mount: budgetsRemember },
    { name: 'Budget ledger', note: 'Spent, limit and left in columns, with what has no budget underneath.',
      css: `.g { display: grid; grid-template-columns: 1fr 72px 68px 74px; gap: 6px; align-items: center; width: 100%; font-size: 15px; font-feature-settings: 'tnum'; } .g > :not(:first-child) { text-align: right; } .h { font-size: 13px; font-weight: 400; letter-spacing: 0; color: var(--soft); min-height: 32px; border-bottom: 1px solid var(--ink); } .r { min-height: 56px; border-bottom: 1px solid var(--line); position: relative; } .r i.u { position: absolute; left: 0; bottom: -1px; height: 2px; width: calc(var(--v) * 100%); background: var(--dye); } .t { min-height: 52px; border-bottom: 1px solid var(--ink); font-weight: 500; } .o { display: flex; align-items: center; gap: 12px; min-height: 48px; border-bottom: 1px solid var(--line); font-size: 15px; }`,
      html: () => { const t = budgetsTotal(), rest = BY_CATEGORY.filter(c => !BUDGETS.some(b => b.category === c.category)); const n = p => money(budgetsRound(p)); return `${budgetsTop()}<p class="s">${budgetsMonthLine()} · ${budgetsDaysLeft} days left</p>
        <div class="g h mt16"><span>Category</span><span>Spent</span><span>Limit</span><span>Left</span></div>
        ${budgetsAll().map(b => `<button class="g r" style="${ui.dye(b.category)}--v:${Math.min(1, b.v)}" data-go="budget-detail" data-cat="${b.category}"><span>${b.category}</span><span>${n(b.spent)}</span><span class="soft">${n(b.limit)}</span><b class="b" ${b.over ? 'style="color:var(--danger)"' : ''}>${b.over ? '−' : ''}${n(Math.abs(b.left))}</b><i class="u"></i></button>`).join('')}
        <div class="g t"><span>All four</span><span>${n(t.spent)}</span><span>${n(t.limit)}</span><span>${n(t.left)}</span></div>
        <p class="p mt12">${t.over.map(b => b.category).join(' and ')} are over. That leaves ${money(t.day)} a day.</p>
        ${ui.sec('No budget yet', money(add(rest.map(c => ({ amount: c.amount })))))}${rest.map(c => `<div class="o" style="${ui.dye(c.category)}"><span class="f1">${c.category || 'Not sorted'}</span><span class="tn">${n(c.amount)}</span>${c.category ? `<button class="go" style="min-width:44px;text-align:right" data-go="budget-new" data-new="${c.category}">Set</button>` : '<button class="go" style="min-width:44px;text-align:right" data-go="just-paid">Sort</button>'}</div>`).join('')}`; },
      mount(el) { budgetsRemember(el); for (const b of el.querySelectorAll('[data-new]')) b.addEventListener('click', () => { budgetsNew = b.dataset.new; }); } },
    { name: 'One budget', note: 'Each budget fills the screen as a column of what you have used.',
      css: `.tabs { justify-content: space-between; border-bottom: 1px solid var(--line); } .tabs [aria-pressed=true] { box-shadow: none; } .pane { display: grid; justify-items: center; text-align: center; padding-top: 24px; } .col-f { position: relative; width: 132px; height: 264px; margin-top: 24px; border-radius: var(--r-card); background: var(--raised); overflow: hidden; } .col-f i { position: absolute; inset: auto 0 0; height: calc(var(--v) * 100%); background: var(--dye2); } .col-f u { position: absolute; inset: auto 0 calc(var(--t) * 100%) 0; border-top: 1.5px dashed var(--ink); }`,
      html: () => `${budgetsTop()}${ui.tabs(budgetsAll().map(b => ({ label: b.category, show: 'b-' + b.category })))}
        ${budgetsAll().map((b, i) => ui.panel('b-' + b.category, `<div class="pane" style="${ui.dye(b.category)}"><p class="num" style="font-size:80px;${b.over ? 'color:var(--danger)' : ''}">${money(budgetsRound(Math.abs(b.left)))}</p><p class="p mt8">${b.over ? 'over' : 'left'} of ${money(b.limit)}${b.over ? '' : `, ${money(b.day)} a day`}</p>
          <div class="col-f" style="--v:${Math.min(1, b.v)};--t:${budgetsMonthDone}" role="img" aria-label="${Math.round(b.v * 100)} percent used"><i></i><u></u></div><p class="s mt12">Dashed line: an even pace by today</p>
          <div class="mt24" style="justify-self:stretch">${`<button class="btn line w" data-go="budget-detail" data-cat="${b.category}">See ${b.category.toLowerCase()}</button>`}</div></div>`, i === 0)).join('')}`,
      mount: budgetsRemember },
  ],
});

const budgetsMonths = c => [...budgetsPAST[c].map((r, i) => ({ label: ['Sep', 'Oct', 'Nov'][i], value: r * 100 })), { label: 'Dec', value: spentOn(c) }];
screen('budgets-empty', {
  title: 'No budgets yet', group: 'Budgets', tab: 'Budgets',
  alts: [
    { name: 'Suggested limits', note: 'Four limits from your own spending, untick what you do not want.',
      css: `.pk { display: flex; align-items: center; gap: 14px; min-height: 68px; border-top: 1px solid var(--line); }`,
      html: () => `${budgetsTop()}<h2 class="say mt16">No budgets yet</h2><p class="p mt12">Set a monthly limit and see what is left as you spend. These come from your last 3 months.</p>
        <div class="mt24">${BUDGETS.map(b => `<div class="pk">${ui.cat(b.category)}<span class="f1"><b class="b">${b.category}</b><br><span class="s">${money(spentOn(b.category))} so far in December</span></span><b class="b tn">${money(budgetsSuggest(b.category))}</b>${ui.check(true, 'Include ' + b.category, {})}</div>`).join('')}</div>
        <div class="mt16"><button class="btn full w" data-set></button></div><div class="mt8">${ui.btn('Choose my own', { wide: 1, kind: 'text', go: 'budget-new' })}</div>`,
      mount(el, { go, say }) {
        const set = el.querySelector('[data-set]'), ticks = [...el.querySelectorAll('.ck')];
        const paint = () => { const n = ticks.filter(t => t.getAttribute('aria-checked') === 'true').length; set.textContent = n === 1 ? 'Set 1 budget' : `Set ${n} budgets`; set.disabled = !n; };
        for (const t of ticks) t.addEventListener('click', () => setTimeout(paint));
        set.onclick = () => { go('budgets'); say('Budgets saved'); };
        paint();
      } },
    { name: 'One big offer', note: 'One overall limit, suggested on a silk card, set in one tap.',
      html: () => `${budgetsTop()}<div style="margin:8px -8px 0">${ui.ask('~Personal', `<p class="b" style="margin-top:128px">Suggested for everything</p><p class="num n74 mt8">${money(budgetsSuggest('Overall'))}</p><p class="p mt8">a month. Based on your last 3 months of spending.</p><div class="col g8 mt24">${ui.btn('Set this budget', { kind: 'full', wide: 1, go: 'budgets', say: 'Budget saved' })}${ui.btn('Choose another amount', { wide: 1, go: 'budget-new' })}</div>`)}</div>
        ${ui.sec('Or start with one category')}<div class="mt8">${BUDGETS.map(b => ui.row({ tile: ui.cat(b.category), title: b.category, sub: `Usually about ${money(budgetsSuggest(b.category))}`, chevron: true, go: 'budget-new' }).replace('<button', `<button data-new="${b.category}"`)).join('')}</div>`,
      mount(el) { for (const b of el.querySelectorAll('[data-new]')) b.addEventListener('click', () => { budgetsNew = b.dataset.new; }); } },
    { name: 'Month table', note: 'Your last months side by side, with the limit each one points to.',
      css: `.g { display: grid; grid-template-columns: 1fr 52px 52px 52px 62px; gap: 6px; align-items: center; font-size: 13px; font-feature-settings: 'tnum'; } .g > :not(:first-child) { text-align: right; } .h { color: var(--soft); min-height: 32px; border-bottom: 1px solid var(--ink); } .r { min-height: 56px; border-bottom: 1px solid var(--line); } .r > :first-child { font-size: 15px; } .r > b { font-size: 15px; } .st { display: flex; justify-content: space-between; align-items: center; min-height: 56px; border-bottom: 1px solid var(--line); }`,
      html: () => { const k = r => (r / 1000).toFixed(1).replace('.0', '') + 'k'; return `${budgetsTop()}<h2 class="say m mt16">Your spending already suggests limits</h2>
        <div class="g h mt24"><span>Category</span><span>Sep</span><span>Oct</span><span>Nov</span><span>Limit</span></div>
        ${BUDGETS.map(b => `<div class="g r"><span>${b.category}</span>${budgetsPAST[b.category].map(r => `<span class="soft">${STATE.hide ? '••' : k(r)}</span>`).join('')}<b class="b">${money(budgetsSuggest(b.category))}</b></div>`).join('')}
        <p class="s mt8">Limit is the 3-month average, to the nearest ${money(50000)}.</p>
        ${ui.sec('Turn on')}${BUDGETS.map(b => `<div class="st"><span>${b.category} at ${money(budgetsSuggest(b.category))}</span>${ui.toggle(true, b.category + ' budget')}</div>`).join('')}
        <div class="mt24">${ui.btn('Save budgets', { kind: 'full', wide: 1, go: 'budgets', say: 'Budgets saved' })}</div><div class="mt8">${ui.btn('Choose my own', { wide: 1, kind: 'text', go: 'budget-new' })}</div>`; } },
    { name: 'One at a time', note: 'Say yes or skip to one suggested limit, then the next.',
      css: `.st { display: grid; justify-items: center; text-align: center; padding-top: 20px; } .st .bars { width: 100%; }`,
      html: () => `${budgetsTop()}<div data-step></div>`,
      mount(el, { go }) {
        let i = 0, kept = 0;
        const box = el.querySelector('[data-step]');
        const paint = () => {
          const b = BUDGETS[i];
          box.innerHTML = b ? `<div class="st" style="${ui.dye(b.category)}">${ui.cat(b.category, 'lg')}<p class="p mt16">${b.category}, a month</p><p class="num mt8" style="font-size:80px">${money(budgetsSuggest(b.category))}</p><p class="s mt8">Based on your last 3 months</p><div class="mt24" style="justify-self:stretch">${ui.bars(budgetsMonths(b.category), 3, { h: 150 })}</div></div>
              <div class="mt36">${`<button class="btn full w" data-yes>Set this budget</button>`}</div><div class="fx bt mt8"><button class="btn text" data-no>Skip</button><span class="s">${i + 1} of ${BUDGETS.length}</span><button class="btn text" data-go="budget-new" data-new="${b.category}">Change amount</button></div>`
            : `<div class="st"><p class="say xl mt36">${kept === 1 ? '1 budget is set' : `${kept} budgets are set`}</p><p class="p mt16">You can change any of them later.</p><div class="mt36" style="justify-self:stretch">${ui.btn('See my budgets', { kind: 'full', wide: 1, go: 'budgets' })}</div></div>`;
          if (!b) return;
          box.querySelector('[data-yes]').onclick = () => { kept++; i++; paint(); };
          box.querySelector('[data-no]').onclick = () => { i++; paint(); };
          box.querySelector('[data-new]').addEventListener('click', () => { budgetsNew = b.category; });
        };
        paint();
      } },
  ],
});

/** Spent so far, day by day, against the limit and an even pace. */
const budgetsLine = (b, h = 150) => {
  const top = Math.max(b.limit, b.spent) * 1.12, x = d => 1 + d / DAYS * 348, y = v => h - 4 - v / top * (h - 24);
  let sum = 0, path = `M${x(0)} ${y(0)}`;
  for (let d = 1; d <= TODAY; d++) { sum += add(b.rows.filter(p => p.day === d)); path += `H${x(d)}V${y(sum)}`; }
  return `<svg viewBox="0 0 350 ${h}" style="display:block;width:100%;height:auto;overflow:visible" role="img" aria-label="Spent so far against the limit"><path d="M0 ${y(0)}H350" stroke="var(--line)" fill="none"/><path d="M0 ${y(b.limit)}H350" stroke="var(--ink)" fill="none"/><path d="M${x(0)} ${y(0)}L${x(DAYS)} ${y(b.limit)}" stroke="var(--faint)" stroke-dasharray="3 5" fill="none"/><path d="${path}" stroke="var(--dye)" stroke-width="2.5" fill="none" stroke-linejoin="round"/><text x="0" y="${y(b.limit) - 7}" font-size="12" fill="var(--soft)">Limit ${money(b.limit)}</text></svg><div class="fx bt s tn mt4"><span>1 Dec</span><span>Today, ${TODAY}</span><span>31</span></div>`;
};
const budgetsShown = () => { const b = budgetsOf(budgetsPicked || 'Shopping'); return { ...b, pace: budgetsRound(b.spent / TODAY * DAYS), even: budgetsRound(b.limit * budgetsMonthDone), biggest: [...b.rows].sort((x, y) => y.amount - x.amount)[0] }; };
const budgetsPays = b => b.rows.map(p => ui.row({ tile: ui.tile(p), title: esc(p.name), sub: `${dayName(p.day)} ${p.day} Dec`, end: signed(p), go: 'txn' })).join('');
const budgetsHead = b => ui.top(b.category, { actions: ui.ib('edit', 'Change limit', { go: 'budget-edit' }) });
const budgetsKeep = b => () => { budgetsPicked = b; };
let budgetsDay = null; // the day last picked on the "Day by day" line

screen('budget-detail', {
  title: 'One budget', group: 'Budgets', from: 'budgets',
  alts: [
    { name: 'Month line', note: 'Your spending climbs through the month towards the limit line.',
      html: () => { const b = budgetsShown(); return `<div style="${ui.dye(b.category)}">${budgetsHead(b)}<p class="s mt8">December</p><p class="mt8" ${b.over ? 'style="color:var(--danger)"' : ''}>${ui.num(Math.abs(b.left), 'n60')}</p><p class="p mt8">${b.over ? 'over' : 'left'}. ${money(b.spent)} spent of ${money(b.limit)}.</p>
        <div class="mt24">${budgetsLine(b)}</div><p class="p mt16">At this pace December ends near ${money(b.pace)}.</p>${ui.sec(`${b.rows.length} payments`, money(b.spent))}${budgetsPays(b)}<div class="mt16">${ui.btn('Change limit', { wide: 1, go: 'budget-edit' })}</div></div>`; },
      mount() { budgetsPicked ||= 'Shopping'; } },
    { name: 'Plain verdict', note: 'A silk card says how you stand and what that means for the month.',
      html: () => { const b = budgetsShown(); return `${budgetsHead(b)}<div style="margin:8px -8px 0">${ui.ask(b.category, `<p class="b" style="margin-top:104px">${b.over ? 'Over by' : 'Still left'}</p><p class="num n74 mt8">${money(Math.abs(b.left))}</p><p class="p mt8">${b.over ? `${budgetsDaysLeft} days to go. Anything more adds to it.` : `About ${money(b.day)} a day for ${budgetsDaysLeft} days.`}</p><div class="mt16" style="--c:var(--ask-ink)"><span class="mt" style="--v:${Math.min(1, b.v)};--c:var(--ask-ink);background:var(--ask-line)"><i></i></span></div><div class="fx bt s tn mt8"><span>${money(b.spent)} spent</span><span>${money(b.limit)} limit</span></div>`)}</div>
        <div class="mt16">${ui.fact('An even pace by today', money(b.even))}${ui.fact('At this pace, by 31 Dec', money(b.pace))}${ui.fact(`Biggest: ${b.biggest.name}`, money(b.biggest.amount), { go: 'txn' })}</div>
        ${ui.sec('Payments', `${b.rows.length}`)}${budgetsPays(b)}<div class="mt16">${ui.btn('Change limit', { wide: 1, go: 'budget-edit' })}</div>`; },
      mount() { budgetsPicked ||= 'Shopping'; } },
    { name: 'Running balance', note: 'A statement: each payment and what the limit had left after it.',
      css: `.f { display: grid; grid-template-columns: 1fr 1fr; border-top: 1px solid var(--ink); } .f > div { padding: 12px 0; border-bottom: 1px solid var(--line); } .f > div:nth-child(even) { padding-left: 16px; border-left: 1px solid var(--line); } .f b { display: block; font-size: 20px; font-weight: 500; font-feature-settings: 'tnum'; margin-top: 2px; } .g { display: grid; grid-template-columns: 36px 1fr 74px 74px; gap: 8px; align-items: center; width: 100%; font-size: 15px; font-feature-settings: 'tnum'; min-height: 52px; border-bottom: 1px solid var(--line); } .g > :nth-child(n+3) { text-align: right; } .g > :nth-child(2) { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; } .h { font-size: 13px; color: var(--soft); min-height: 32px; border-color: var(--ink); }`,
      html: () => { const b = budgetsShown(); let left = b.limit; const lines = [...b.rows].reverse().map(p => { left -= p.amount; return `<button class="g" data-go="txn"><span class="soft">${p.day}</span><span>${esc(p.name)}</span><span>${money(p.amount)}</span><span ${left < 0 ? 'style="color:var(--danger)"' : ''}>${left < 0 ? '−' : ''}${money(Math.abs(left))}</span></button>`; }).join(''); return `${budgetsHead(b)}<p class="s mt4">December · ${budgetsDaysLeft} days left</p>
        <div class="f mt12"><div><span class="s">Limit</span><b>${money(b.limit)}</b></div><div><span class="s">Spent</span><b>${money(b.spent)}</b></div><div><span class="s">${b.over ? 'Over' : 'Left'}</span><b ${b.over ? 'style="color:var(--danger)"' : ''}>${money(Math.abs(b.left))}</b></div><div><span class="s">A day from now</span><b>${money(b.day)}</b></div><div><span class="s">Even pace today</span><b>${money(b.even)}</b></div><div><span class="s">Month ends near</span><b>${money(b.pace)}</b></div></div>
        <div class="g h mt24"><span>Dec</span><span>Paid to</span><span>Amount</span><span>Left</span></div>${lines}
        <p class="s mt12">November: ${money(budgetsPAST[b.category][2] * 100)}. September: ${money(budgetsPAST[b.category][0] * 100)}.</p><div class="mt24">${ui.btn('Change limit', { wide: 1, go: 'budget-edit' })}</div>`; },
      mount() { budgetsPicked ||= 'Shopping'; } },
    { name: 'Big answer', note: 'One figure at a time: where you are, the payments, the months.',
      css: `${budgetsBarCss} .seg { justify-content: center; gap: 28px; } .seg [aria-pressed=true] { text-decoration: underline; text-underline-offset: 8px; } .mid-c { display: flex; flex-direction: column; justify-content: center; text-align: center; min-height: 480px; }`,
      html: () => { const b = budgetsShown(); return `<div style="${ui.dye(b.category)}">${budgetsHead(b)}${ui.seg([{ label: 'Now', show: 'now' }, { label: 'Payments', show: 'pays' }, { label: 'Months', show: 'months' }])}
        ${ui.panel('now', `<div class="mid-c"><p class="p">${b.category} is ${b.over ? 'over by' : 'down to'}</p><p class="num mt16" style="font-size:96px;${b.over ? 'color:var(--danger)' : ''}">${money(budgetsRound(Math.abs(b.left)))}</p><p class="p mt16">${money(b.spent)} of ${money(b.limit)}, ${budgetsDaysLeft} days left</p><div class="mt36">${budgetsBar(b)}</div><p class="s mt12">The mark is today</p></div>`, true)}
        ${ui.panel('pays', `<p class="num n60 mid mt36">${money(b.spent)}</p><p class="p mid mt8">${b.rows.length} payments in December</p><div class="mt24">${budgetsPays(b)}</div>`)}
        ${ui.panel('months', `<p class="num n60 mid mt36">${money(b.pace)}</p><p class="p mid mt8">December at this pace</p><div class="mt36">${ui.bars(budgetsMonths(b.category), 3, { h: 240 })}</div>`)}
        <div class="mt16">${ui.btn('Change limit', { kind: 'full', wide: 1, go: 'budget-edit' })}</div></div>`; },
      mount() { budgetsPicked ||= 'Shopping'; } },
    { name: 'Day by day', note: 'Drag along the line to see any day and what you paid on it.',
      html: () => { const b = budgetsShown(); return `<div style="${ui.dye(b.category)}">${budgetsHead(b)}<p class="s mt8">December</p><p class="mt8" ${b.over ? 'style="color:var(--danger)"' : ''}>${ui.num(Math.abs(b.left), 'n60')}</p><p class="p mt8">${b.over ? 'over' : 'left'}. ${money(b.spent)} spent of ${money(b.limit)}.</p>
        <div class="mt16" data-graph></div><div data-below></div><p class="p mt16">At this pace December ends near ${money(b.pace)}.</p><div class="mt16">${ui.btn('Change limit', { wide: 1, go: 'budget-edit' })}</div></div>`; },
      mount(el) {
        budgetsPicked ||= 'Shopping';
        const b = budgetsShown(), graph = el.querySelector('[data-graph]'), below = el.querySelector('[data-below]');
        let sum = 0;
        const points = Array.from({ length: TODAY }, (_, i) => { const spent = add(b.rows.filter(p => p.day === i + 1)); sum += spent; return { label: `${i + 1} Dec`, value: sum, note: spent ? `${money(spent)} that day` : 'nothing that day' }; });
        const draw = () => {
          graph.innerHTML = ui.curve(points, { h: 150, dye: b.category, slots: DAYS, limit: { value: b.limit, label: `Limit ${money(b.limit)}` }, ticks: [[0, '1 Dec'], [TODAY - 1, 'Today'], [DAYS - 1, '31']], label: `${b.category} spent so far, day by day` });
          wireCurve(graph.firstElementChild);
        };
        const month = () => { below.innerHTML = `<p class="s mid mt8">Touch the line to see a day</p>${ui.sec(`${b.rows.length} payments`, money(b.spent))}${budgetsPays(b)}`; };
        const day = i => {
          const rows = b.rows.filter(p => p.day === i + 1);
          below.innerHTML = `${ui.sec(`${dayName(i + 1)} ${i + 1} Dec`, { label: 'Whole month' })}<p class="s tn">${rows.length ? `${money(add(rows))} on ${b.category.toLowerCase()}` : 'Nothing added to the total'}</p>${budgetsPays({ rows }) || `<div class="mid" style="padding:28px 0"><p class="say m">No payments this day</p><p class="p mt8">The line stays flat.</p></div>`}`;
          below.querySelector('.sec button').onclick = () => { budgetsDay = null; draw(); month(); };
        };
        el.addEventListener('point', e => { budgetsDay = { category: b.category, i: e.detail }; day(e.detail); });
        draw();
        // Coming back from a payment keeps the day that was open.
        if (budgetsDay?.category === b.category) { const i = budgetsDay.i; requestAnimationFrame(() => graph.firstElementChild.pick(i, true)); day(i); }
        else month();
      } },
  ],
});
const budgetsSaveBtn = (o = {}) => ui.btn('Save budget', { kind: 'full', wide: 1, go: 'budgets', say: 'Budget saved', ...o });
const budgetsRupees = paise => (paise / 100).toLocaleString('en-IN');
screen('budget-new', {
  title: 'New budget', group: 'Budgets', from: 'budgets',
  alts: [
    { name: 'Type it', note: 'Pick a category, type the limit, or take the suggestion.', cls: 'fixed',
      html: () => `${ui.top('New budget')}<p class="s mt8">Applies to</p><div class="chips mt8">${[...budgetsFree(), 'Overall'].map(c => `<button class="chip" data-one="cat" data-cat="${c}" aria-pressed="${c === budgetsNew}">${c}</button>`).join('')}</div>
        <div class="grow mid" style="padding-bottom:4px"><p data-amt style="padding-top:28px">${ui.amount('0', 'n60')}</p><button class="go p" data-use style="color:var(--ink)"></button></div>${ui.keypad()}<div class="mt8">${budgetsSaveBtn()}</div>`,
      mount(el) {
        const amt = el.querySelector('[data-amt]'), use = el.querySelector('[data-use]');
        const paint = () => { amt.innerHTML = ui.amount('0', 'n60'); use.textContent = `Use ${money(budgetsSuggest(budgetsNew))}, your 3-month average`; };
        for (const c of el.querySelectorAll('[data-cat]')) c.onclick = () => { budgetsNew = c.dataset.cat; paint(); };
        use.onclick = () => { el.querySelector('[data-amount]').textContent = '₹' + budgetsRupees(budgetsSuggest(budgetsNew)); };
        paint();
      } },
    { name: 'Suggested card', note: 'The limit is already filled from your months; nudge it and save.',
      css: `.cats { display: flex; gap: 4px; } .cats button { width: 76px; min-height: 76px; display: grid; justify-items: center; gap: 6px; font-size: 13px; color: var(--soft); } .cats [aria-pressed=true] { color: var(--ink); font-weight: 500; } .cats [aria-pressed=true] .tile { background: var(--dye); color: var(--page); } .stp { width: 52px; height: 52px; border-radius: 50%; border: 1px solid var(--ask-line); font-size: 26px; font-weight: 300; text-align: center; flex: none; }`,
      html: () => `${ui.top('New budget')}<div class="x mt8 cats">${[...budgetsFree(), 'Overall'].map(c => `<button data-one="cat" data-cat="${c}" aria-pressed="${c === budgetsNew}" style="${ui.dye(c)}">${c === 'Overall' ? ui.tile({ icon: 'wallet', dye: 'Overall' }) : ui.cat(c)}<span>${c === 'Subscriptions' ? 'Subs' : c === 'Entertainment' ? 'Fun' : c}</span></button>`).join('')}</div><div data-card style="margin:20px -8px 0"></div><div class="mt16" data-past></div><div class="mt16">${budgetsSaveBtn()}</div>`,
      mount(el) {
        let limit = budgetsSuggest(budgetsNew);
        const card = el.querySelector('[data-card]'), past = el.querySelector('[data-past]');
        const paint = () => {
          card.innerHTML = ui.ask(budgetsNew === 'Overall' ? 'Personal' : budgetsNew, `<p class="b" style="margin-top:76px">${budgetsNew === 'Overall' ? 'Everything' : budgetsNew}, a month</p><div class="fx bt g8 mt16"><button class="stp" data-step="-50000" aria-label="Less">−</button><span class="num" style="font-size:${limit >= 1000000 ? 48 : 60}px">${money(limit)}</span><button class="stp" data-step="50000" aria-label="More">+</button></div><p class="p mt12 mid">${limit === budgetsSuggest(budgetsNew) ? 'Suggested from your last 3 months' : `Your average is ${money(budgetsSuggest(budgetsNew))}`}</p>`);
          past.innerHTML = ui.bars(budgetsPAST[budgetsNew].map((r, i) => ({ label: ['Sep', 'Oct', 'Nov'][i] + ' ' + money(r * 100), value: r * 100 })), 2, { h: 112 });
          for (const b of card.querySelectorAll('[data-step]')) b.onclick = () => { limit = Math.max(50000, limit + +b.dataset.step); paint(); Silk.soon(); };
          Silk.soon();
        };
        for (const c of el.querySelectorAll('[data-cat]')) c.onclick = () => { budgetsNew = c.dataset.cat; limit = budgetsSuggest(budgetsNew); paint(); };
        paint();
      } },
    { name: 'From the table', note: 'Choose a row knowing what each category cost in past months.',
      css: `.g { display: grid; grid-template-columns: 26px minmax(0,1fr) 54px 54px 58px; gap: 8px; align-items: center; width: 100%; min-height: 52px; border-bottom: 1px solid var(--line); font-size: 13px; font-feature-settings: 'tnum'; } .g > :nth-child(n+3) { text-align: right; } .h { min-height: 32px; font-size: 13px; color: var(--soft); border-color: var(--ink); } .fd { margin-top: 24px; border-bottom: 1px solid var(--ink); } .fd input { font-size: 34px; font-weight: 300; height: 56px; letter-spacing: -.04em; }`,
      html: () => `${ui.top('New budget')}<div class="g h mt12"><span></span><span>Applies to</span><span>Oct</span><span>Nov</span><span>Average</span></div>
        ${[...budgetsFree(), 'Overall'].map(c => `<div class="g">${ui.check(c === budgetsNew, c, { radio: 'cat' }).replace('<button', `<button data-cat="${c}"`)}<span>${c}</span><span class="soft">${money(budgetsPAST[c][1] * 100)}</span><span class="soft">${money(budgetsPAST[c][2] * 100)}</span><b class="b">${money(budgetsRound(budgetsPAST[c].reduce((t, n) => t + n, 0) / 3 * 100))}</b></div>`).join('')}
        ${ui.field('Monthly limit in rupees', { value: budgetsRupees(budgetsSuggest(budgetsNew)), mode: 'numeric' })}<p class="s mt8">Filled with the average, to the nearest ${money(50000)}.</p><div class="mt16">${budgetsSaveBtn()}</div>`,
      mount(el) { const input = el.querySelector('input'); for (const c of el.querySelectorAll('[data-cat]')) c.addEventListener('click', () => { budgetsNew = c.dataset.cat; input.value = budgetsRupees(budgetsSuggest(budgetsNew)); }); } },
    { name: 'Two questions', note: 'First which category, then how much, each on its own screen.',
      css: `.q { display: flex; justify-content: space-between; align-items: baseline; width: 100%; min-height: 66px; border-bottom: 1px solid var(--line); } .q span:first-child { font-size: 30px; font-weight: 300; letter-spacing: -.04em; } .two { display: flex; flex-direction: column; min-height: 600px; text-align: center; }`,
      html: () => `${ui.top('New budget')}<div data-one-q><h2 class="say mt16">What should have a limit?</h2><div class="mt24">${[...budgetsFree(), 'Overall'].map(c => `<button class="q" data-cat="${c}"><span>${c}</span><span class="s">about ${money(budgetsSuggest(c))}</span></button>`).join('')}</div></div><div data-two-q hidden></div>`,
      mount(el) {
        const one = el.querySelector('[data-one-q]'), two = el.querySelector('[data-two-q]');
        for (const c of el.querySelectorAll('[data-cat]')) c.onclick = () => {
          budgetsNew = c.dataset.cat;
          const s = budgetsSuggest(budgetsNew), picks = [s - 50000, s, s + 50000].filter(v => v > 0);
          two.innerHTML = `<div class="two"><h2 class="say mt36">How much a month for ${budgetsNew === 'Overall' ? 'everything' : budgetsNew.toLowerCase()}?</h2><div style="margin:auto 0"><p class="num" style="font-size:88px" data-big>${money(s)}</p><div class="chips mt24" style="justify-content:center">${picks.map(v => `<button class="chip" data-one="amt" data-v="${v}" aria-pressed="${v === s}">${money(v)}</button>`).join('')}</div><p class="p mt16">The middle one is your 3-month average.</p></div>${budgetsSaveBtn()}<button class="btn text w mt8" data-again>Choose another category</button></div>`;
          one.hidden = true; two.hidden = false;
          for (const v of two.querySelectorAll('[data-v]')) v.onclick = () => { two.querySelector('[data-big]').innerHTML = money(+v.dataset.v); };
          two.querySelector('[data-again]').onclick = () => { one.hidden = false; two.hidden = true; };
        };
      } },
    { name: 'Build your own', note: 'One category, or your own mix of categories and payees, for any period.', cls: 'fixed',
      css: `.box { flex: 1; min-height: 0; display: flex; flex-direction: column; } .scroll { flex: 1; min-height: 0; overflow-y: auto; scrollbar-width: none; } .fd { border-bottom: 1px solid var(--ink); } .fd input { height: 48px; font-size: 20px; } .two { display: grid; grid-template-columns: 1fr 1fr; gap: 16px; } .lk { display: block; width: 100%; min-height: 44px; } .pr { display: flex; align-items: center; gap: 12px; width: 100%; min-height: 56px; border-bottom: 1px solid var(--line); } .pr > span:nth-child(2) { flex: 1; min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; } .nm { max-width: 100%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }`,
      html: () => `<div class="box" data-box></div>`,
      mount(el, { go }) {
        const box = el.querySelector('[data-box]'), $ = s => box.querySelector(s);
        const d = { name: '', cats: new Set(), payees: new Set(), period: 'month', from: 24, to: 31, amount: 0, custom: false };
        const payees = [...new Set(spentRows.map(p => p.name))].sort();
        const head = (title, back) => back ? ui.top(title).replace(' data-back', ' data-step') : ui.top(title);
        const show = (html, back) => { box.innerHTML = html; const b = $('[data-step]'); if (b) b.onclick = back; };
        const days = () => d.period === 'week' ? 7 : d.period === 'month' ? DAYS : d.to - d.from + 1;
        const periodSaid = () => d.period === 'week' ? 'Every week' : d.period === 'month' ? 'Every month' : dateSpan(d.from, d.to);
        const covers = () => [...d.cats, ...d.payees].join(', ');
        const inPeriod = p => d.period === 'week' ? p.day > TODAY - 3 && p.day <= TODAY + 4 : d.period === 'month' || (p.day >= d.from && p.day <= d.to);
        const matched = () => spentRows.filter(p => d.custom ? (d.cats.has(p.category) || d.payees.has(p.name)) : d.name === 'Overall' || p.category === d.name);
        /** Categories go by their last three months. A payee outside them goes by December, the only month with names. */
        const usual = () => {
          const cats = d.custom ? [...d.cats] : [d.name];
          const month = cats.reduce((t, c) => t + budgetsPAST[c].reduce((x, n) => x + n, 0) / 3 * 100, 0)
            + (d.custom ? add(spentRows.filter(p => d.payees.has(p.name) && !d.cats.has(p.category))) * DAYS / TODAY : 0);
          const to = month * (d.period === 'month' ? 1 : days() / DAYS), step = d.period === 'month' ? 50000 : 10000; // as the other suggestions: a month to the nearest ₹500
          return Math.round(to / step) * step;
        };

        /* the amount, for one category or for your own */
        const pad = () => `<div class="mid grow" style="padding-top:28px">${ui.amount(budgetsRupees(d.amount), 'n60')}<button class="go p lk" data-use style="color:var(--ink)"></button><p class="err" data-err></p></div>${ui.keypad()}<button class="btn full w mt8" data-save>Save budget</button>`;
        const wirePad = () => {
          const s = usual(), use = $('[data-use]'), from = !d.custom || !d.payees.size ? 'from your last 3 months' : d.cats.size ? 'from your past spending' : 'going by December';
          use.innerHTML = s ? `Use ${money(s)}, ${from}` : 'No past spending to go by'; use.disabled = !s;
          use.onclick = () => { d.amount = s; const a = $('[data-amount]'); a.textContent = '₹' + budgetsRupees(s); a.calc = null; a.parentElement.querySelector('.tape').textContent = ''; $('[data-err]').textContent = ''; };
          $('[data-save]').onclick = () => { if (!d.amount) { $('[data-err]').textContent = 'Type an amount above ₹0'; return; } saved(); };
        };
        box.addEventListener('amount', e => { d.amount = e.detail; $('[data-err]').textContent = ''; });

        const one = () => {
          d.custom = false; d.period = 'month'; d.name = budgetsNew;
          show(`${head('New budget')}<p class="s mt8">Applies to</p><div class="chips mt8"><button class="chip" data-custom>${ui.icon('plus', 1)}Custom</button>${[...budgetsFree(), 'Overall'].map(c => `<button class="chip" data-one="own-cat" data-c="${c}" aria-pressed="${c === budgetsNew}">${c}</button>`).join('')}</div>${pad()}`);
          for (const c of box.querySelectorAll('[data-c]')) c.onclick = () => { budgetsNew = d.name = c.dataset.c; wirePad(); };
          $('[data-custom]').onclick = () => { d.custom = true; d.name = ''; d.amount = 0; build(); };
          wirePad();
        };

        const build = () => {
          show(`${head('Custom budget', true)}<div class="scroll mt8">${ui.field('Name', { value: d.name, hint: 'Eating out, Goa trip' })}
              <p class="s mt24">What it covers</p><div class="chips mt8">${CATEGORIES.map(c => `<button class="chip" data-c="${c}" aria-pressed="${d.cats.has(c)}" style="${ui.dye(c)}"><em></em>${c}</button>`).join('')}</div>
              <div class="mt12">${ui.row({ tile: ui.tile({ icon: 'person' }), title: d.payees.size ? `${d.payees.size} ${d.payees.size === 1 ? 'payee' : 'payees'} chosen` : 'Add payees', sub: d.payees.size ? esc([...d.payees].join(', ')) : 'Shops or people, like Chaayos', chevron: 1 }).replace('<button', '<button data-payees')}</div>
              <p class="s mt16">How long</p>${ui.seg(['Week', 'Month', 'Dates'], ['week', 'month', 'dates'].indexOf(d.period), { wide: 1 })}
              <div class="two mt12" data-dates ${d.period === 'dates' ? '' : 'hidden'}><button class="btn w" data-span>${ui.icon('calendar', 1)}<span>${d.from ? dateSpan(d.from, d.to) : 'Pick the dates'}</span></button></div></div>
            <p class="err mid mt8" data-err role="alert"></p><button class="btn full w mt8" data-next>Set the amount</button>`, () => { d.amount = 0; one(); });
          const name = box.querySelector('.fd input'), err = $('[data-err]'), clear = () => { err.textContent = ''; };
          name.maxLength = 30;
          name.oninput = () => { d.name = name.value.trim(); clear(); };
          for (const c of box.querySelectorAll('[data-c]')) c.onclick = () => { d.cats.has(c.dataset.c) ? d.cats.delete(c.dataset.c) : d.cats.add(c.dataset.c); clear(); };
          $('[data-payees]').onclick = choose;
          [...box.querySelectorAll('.seg button')].forEach((b, i) => { b.onclick = () => { d.period = ['week', 'month', 'dates'][i]; $('[data-dates]').hidden = d.period !== 'dates'; clear(); if (d.period === 'dates') requestAnimationFrame(() => { $('.scroll').scrollTop = 999; }); }; });
          $('[data-span]').onclick = () => pickDate({ from: d.from || TODAY, to: d.to || null, range: true, max: 760, title: 'Budget dates' }, (a, z) => { d.from = a; d.to = z; $('[data-span] span').textContent = dateSpan(a, z); clear(); });
          $('[data-next]').onclick = () => {
            const wrong = !d.name ? 'Give the budget a name'
              : BUDGETS.some(b => b.category.toLowerCase() === d.name.toLowerCase()) ? `There is already a ${d.name} budget`
              : !d.cats.size && !d.payees.size ? 'Choose a category or a payee'
              : d.period !== 'dates' ? '' : !d.from ? 'Choose the dates' : '';
            if (wrong) err.textContent = wrong; else amount();
          };
        };

        const choose = () => {
          const count = () => d.payees.size ? `Done, ${d.payees.size} chosen` : 'Done';
          show(`${head('Choose payees', true)}${ui.find('Search payees')}<div class="scroll">${payees.map(n => `<button class="pr" role="checkbox" aria-checked="${d.payees.has(n)}" data-n="${esc(n)}">${ui.tile(spentRows.find(p => p.name === n), 'xs')}<span>${esc(n)}</span><span class="ck" aria-checked="${d.payees.has(n)}">${ui.icon('check')}</span></button>`).join('')}<p class="p mid mt36" data-none hidden></p></div><button class="btn full w mt8" data-ok>${count()}</button>`, build);
          const find = $('input[type=search]');
          find.oninput = e => {
            e.stopPropagation();
            const q = find.value.trim().toLowerCase(); let shown = 0;
            for (const r of box.querySelectorAll('.pr')) { r.hidden = !r.dataset.n.toLowerCase().includes(q); shown += !r.hidden; }
            $('[data-none]').hidden = !!shown; $('[data-none]').textContent = `No payee called “${find.value.trim()}”`;
          };
          // The phone flips aria-checked on the row first; the tick follows it.
          for (const r of box.querySelectorAll('.pr')) r.onclick = () => setTimeout(() => { const on = r.getAttribute('aria-checked') === 'true'; on ? d.payees.add(r.dataset.n) : d.payees.delete(r.dataset.n); r.querySelector('.ck').setAttribute('aria-checked', on); $('[data-ok]').textContent = count(); });
          $('[data-ok]').onclick = build;
        };

        const amount = () => {
          show(`${head('Amount', true)}<p class="say m mt8 nm">${esc(d.name)}</p><p class="s mt4 nm">${periodSaid()} · ${esc(covers())}</p><p class="s mt4">${money(add(matched().filter(inPeriod)))} already spent on these${d.period === 'week' ? ' this week' : d.period === 'month' ? ' this month' : ' in these dates'}</p>${pad()}`, build);
          wirePad();
        };

        const saved = () => {
          const name = d.custom ? d.name : d.name === 'Overall' ? 'Everything' : d.name, used = add(matched().filter(inPeriod)), left = d.amount - used;
          show(`<div class="box mid" style="justify-content:center;align-items:stretch"><p class="soft">Budget saved</p><p class="say xl mt8 nm">${esc(name)}</p><p class="mt24">${ui.num(Math.abs(left), 'n60')}</p><p class="p mt8">${left < 0 ? 'over' : 'left'} of ${money(d.amount)}. ${periodSaid()}.</p><div class="mt24">${ui.meter(used / d.amount)}</div>${d.custom ? `<p class="s mt12">Covers ${esc(covers())}</p>` : ''}</div>
            <button class="btn full w" data-see>See my budgets</button><button class="btn text w mt8" data-undo>Undo</button>`);
          $('[data-see]').onclick = () => go('budgets');
          $('[data-undo]').onclick = () => d.custom ? amount() : one();
        };

        one();
      } },
  ],
});

/** The limit being edited, with what it means. */
const budgetsEditing = () => budgetsOf(budgetsPicked || 'Food');
const budgetsMeans = (b, limit) => { const left = limit - b.spent; return left < 0 ? `${money(-left)} over already this month` : `${money(left)} left, about ${money(Math.floor(left / budgetsDaysLeft / 100) * 100)} a day`; };
const budgetsWarnAt = limit => `At ${money(Math.round(limit * .8 / 100) * 100)} spent`;
/** The remove dialog is shared and names Food; say the budget actually being removed. */
const budgetsRemoveName = (el, b) => { for (const r of el.querySelectorAll('[data-open="dlg-remove-budget"]')) r.addEventListener('click', () => setTimeout(() => { for (const n of document.querySelectorAll('#tops h2')) n.textContent = n.textContent.replace('Food', b.category); })); };
const budgetsWarn = (limit, b) => `<div class="fx g16" style="min-height:68px;border-block:1px solid var(--line)"><span class="f1"><b class="b">Warn me at 80%</b><br><span class="s" data-warn>${budgetsWarnAt(limit)}</span></span>${ui.toggle(true, 'Warn me at 80%')}</div>`;
const budgetsRemoveBtn = () => ui.btn('Remove budget', { kind: 'bad', wide: 1, cls: 'text', open: 'dlg-remove-budget' });
/** Keeps the lines that depend on the limit up to date. */
const budgetsSync = (el, b, limit) => { const m = el.querySelector('[data-means]'), w = el.querySelector('[data-warn]'); if (m) m.innerHTML = budgetsMeans(b, limit); if (w) w.innerHTML = budgetsWarnAt(limit); };

screen('budget-edit', {
  title: 'Edit budget', group: 'Budgets', from: 'budgets',
  alts: [
    { name: 'Open form', note: 'Type the new limit and see at once what it leaves you.',
      css: `.fd { margin-top: 20px; border-bottom: 1px solid var(--ink); } .fd input { font-size: 60px; font-weight: 300; letter-spacing: -.05em; height: 80px; }`,
      html: () => { const b = budgetsEditing(); return `${ui.top(b.category + ' budget')}<div style="${ui.dye(b.category)}">${ui.field('Monthly limit in rupees', { value: budgetsRupees(b.limit), mode: 'numeric' })}<p class="p mt12" data-means>${budgetsMeans(b, b.limit)}</p>
        <div class="chips mt16">${[b.limit - 200000, b.limit, b.limit + 200000].map(v => `<button class="chip" data-one="amt" data-v="${v}" aria-pressed="${v === b.limit}">${money(v)}</button>`).join('')}</div>
        <div class="mt36">${budgetsWarn(b.limit, b)}</div><div class="mt36">${budgetsSaveBtn({ go: undefined, back: true })}</div><div class="mt8">${budgetsRemoveBtn()}</div></div>`; },
      mount(el) {
        const b = budgetsEditing(), input = el.querySelector('input');
        input.oninput = () => budgetsSync(el, b, +input.value.replace(/\D/g, '') * 100);
        for (const c of el.querySelectorAll('[data-v]')) c.onclick = () => { input.value = budgetsRupees(+c.dataset.v); input.oninput(); };
        budgetsRemoveName(el, b);
      } },
    { name: 'Slide the limit', note: 'Drag one slider on a silk card and watch the daily figure move.',
      css: `input[type=range] { width: 100%; height: 44px; margin-top: 16px; accent-color: var(--ask-ink); }`,
      html: () => { const b = budgetsEditing(); return `${ui.top(b.category + ' budget')}<div style="margin:8px -8px 0">${ui.ask(b.category, `<p class="b" style="margin-top:96px">Limit a month</p><p class="num n74 mt8" data-big>${money(b.limit)}</p><p class="p mt8" data-means>${budgetsMeans(b, b.limit)}</p><input type="range" min="${Math.round(b.limit * .5)}" max="${b.limit * 2}" step="50000" value="${b.limit}" aria-label="Monthly limit"><div class="fx bt s tn"><span>${money(Math.round(b.limit * .5))}</span><span>${money(b.limit * 2)}</span></div>`)}</div>
        <p class="s mt16">You spent ${money(budgetsPAST[b.category][2] * 100)} on ${b.category.toLowerCase()} in November.</p><div class="mt16">${budgetsWarn(b.limit, b)}</div><div class="mt24">${budgetsSaveBtn({ go: undefined, back: true })}</div><div class="mt8">${budgetsRemoveBtn()}</div>`; },
      mount(el) {
        const b = budgetsEditing(), range = el.querySelector('input[type=range]');
        range.oninput = () => { el.querySelector('[data-big]').innerHTML = money(+range.value); budgetsSync(el, b, +range.value); };
        budgetsRemoveName(el, b);
      } },
    { name: 'All settings', note: 'Limit, warning, past months and removal as ruled rows.',
      css: `.r { display: flex; align-items: center; justify-content: space-between; gap: 12px; min-height: 56px; border-bottom: 1px solid var(--line); width: 100%; } .r .tn { font-weight: 500; } .stp { width: 44px; height: 44px; border: 1px solid var(--faint); border-radius: var(--r-ctl); text-align: center; font-size: 22px; } .hd { border-bottom: 1px solid var(--ink); font-size: 13px; color: var(--soft); padding-bottom: 6px; margin-top: 32px; }`,
      html: () => { const b = budgetsEditing(); return `${ui.top(b.category + ' budget', { actions: '' })}<p class="hd" style="margin-top:12px">This budget</p><div class="r"><span>Limit a month</span><span class="fx g12"><button class="stp" data-step="-50000" aria-label="Less">−</button><b class="tn" data-big style="min-width:76px;text-align:center">${money(b.limit)}</b><button class="stp" data-step="50000" aria-label="More">+</button></span></div>
        <div class="r"><span>Warn me at 80%<br><span class="s" data-warn>${budgetsWarnAt(b.limit)}</span></span>${ui.toggle(true, 'Warn me at 80%')}</div>
        <div class="r"><span>Spent in December</span><span class="tn">${money(b.spent)}</span></div><div class="r"><span data-means class="p">${budgetsMeans(b, b.limit)}</span></div>
        <p class="hd">Past months</p>${budgetsPAST[b.category].map((r, i) => `<div class="r"><span>${['September', 'October', 'November'][i]}</span><span class="tn">${money(r * 100)}</span></div>`).join('')}
        <div class="mt24">${budgetsSaveBtn({ go: undefined, back: true })}</div><div class="mt8">${budgetsRemoveBtn()}</div>`; },
      mount(el) {
        const b = budgetsEditing();
        let limit = b.limit;
        for (const s of el.querySelectorAll('[data-step]')) s.onclick = () => { limit = Math.max(50000, limit + +s.dataset.step); el.querySelector('[data-big]').innerHTML = money(limit); budgetsSync(el, b, limit); };
        budgetsRemoveName(el, b);
      } },
    { name: 'Keypad', note: 'Just the number and a keypad; removing sits in the corner.', cls: 'fixed',
      html: () => { const b = budgetsEditing(); return `${ui.top(b.category + ' budget', { actions: ui.ib('trash', 'Remove budget', { open: 'dlg-remove-budget' }) })}<div class="grow mid" style="padding-bottom:16px">${ui.amount(budgetsRupees(b.limit), 'n74')}<p class="p mt12" data-means>${budgetsMeans(b, b.limit)}</p></div>${budgetsWarn(b.limit, b)}<div class="mt8">${ui.keypad()}</div><div class="mt8">${budgetsSaveBtn({ go: undefined, back: true })}</div>`; },
      mount(el) { const b = budgetsEditing(); el.addEventListener('amount', e => budgetsSync(el, b, e.detail)); budgetsRemoveName(el, b); } },
  ],
});

let budgetsOrder = ['Home', 'Insights', 'Budgets', 'Splits'];
const budgetsTABS = { Home: ['home', 'The month and what needs you'], Insights: ['chart', 'Where the money went'], Budgets: ['target', 'Limits and what is left'], Splits: ['users', 'Who owes whom'] };
const budgetsArrows = (t, i) => ['up', 'down'].map(d => `<button class="ib" data-move="${d}" data-t="${t}" aria-label="Move ${t} ${d}" ${(d === 'up' ? i === 0 : i === budgetsOrder.length - 1) ? 'disabled style="opacity:.25"' : ''}>${ui.icon(d)}</button>`).join('');
const budgetsPreview = () => `<div class="pv">${budgetsOrder.map((t, i) => `<span class="${i ? '' : 'on'}">${ui.icon(budgetsTABS[t][0])}<small>${t}</small></span>`).join('')}</div>`;
const budgetsPvCss = `.pv { display: grid; grid-template-columns: repeat(4, 1fr); border-block: 1px solid var(--line); padding: 12px 0; } .pv span { display: grid; justify-items: center; gap: 4px; color: var(--soft); } .pv span.on { color: var(--ink); font-weight: 500; } .pv small { font-size: 13px; }`;
/** Draws with render() and draws again after every move or reset. */
const budgetsSortable = (el, render) => {
  const box = el.querySelector('[data-list]');
  const paint = () => {
    box.innerHTML = render();
    for (const b of box.querySelectorAll('[data-move]')) b.onclick = () => { const i = budgetsOrder.indexOf(b.dataset.t), j = i + (b.dataset.move === 'up' ? -1 : 1); [budgetsOrder[i], budgetsOrder[j]] = [budgetsOrder[j], budgetsOrder[i]]; paint(); Silk.soon(); };
    for (const r of box.querySelectorAll('[data-reset]')) r.onclick = () => { budgetsOrder = Object.keys(budgetsTABS); paint(); Silk.soon(); };
    Silk.soon();
  };
  paint();
};
const budgetsReset = () => `<button class="btn line w" data-reset>Reset to default</button>`;
const budgetsHint = 'Move tabs with the arrows. The first tab is where the app opens.';

screen('tab-order', {
  title: 'Tab order', group: 'Budgets', from: 'settings',
  alts: [
    { name: 'Arrow list', note: 'Four rows with up and down, and the bar as it will look.',
      css: `${budgetsPvCss} .r { display: flex; align-items: center; gap: 14px; min-height: 76px; border-bottom: 1px solid var(--line); }`,
      html: () => `${ui.top('Tab order')}<p class="p mt8">${budgetsHint}</p><div data-list></div>`,
      mount(el) { budgetsSortable(el, () => `<div class="mt16">${budgetsOrder.map((t, i) => `<div class="r">${ui.tile({ icon: budgetsTABS[t][0] })}<span class="f1"><b class="b">${t}</b>${i ? '' : '<br><span class="s">Opens first</span>'}</span><span class="fx" style="margin-right:-12px">${budgetsArrows(t, i)}</span></div>`).join('')}</div><p class="s mt36 mid">Your bar</p><div class="mt8">${budgetsPreview()}</div><div class="mt24">${budgetsReset()}</div>`); } },
    { name: 'Opens on', note: 'The card names the screen the app will open on as you move things.',
      css: `.ask .pv { display: grid; grid-template-columns: repeat(4, 1fr); border-top: 1px solid var(--ask-line); padding-top: 14px; margin-top: 24px; } .ask .pv span { display: grid; justify-items: center; gap: 4px; color: var(--ask-soft); } .ask .pv span.on { color: var(--ask-ink); font-weight: 600; } .pv small { font-size: 13px; } .r { display: flex; align-items: center; gap: 12px; min-height: 64px; border-bottom: 1px solid var(--line); }`,
      html: () => `${ui.top('Tab order')}<div data-list></div>`,
      mount(el) { budgetsSortable(el, () => `<div style="margin:8px -8px 0">${ui.ask('~Transport', `<p class="b" style="margin-top:96px">Fincy opens on</p><p class="num n60 mt8">${budgetsOrder[0]}</p><p class="p mt8">${budgetsTABS[budgetsOrder[0]][1]}</p>${budgetsPreview()}`)}</div><div class="mt16">${budgetsOrder.map((t, i) => `<div class="r"><span style="color:var(--soft)">${ui.icon(budgetsTABS[t][0])}</span><b class="b f1">${t}</b><span class="fx" style="margin-right:-12px">${budgetsArrows(t, i)}</span></div>`).join('')}</div><div class="mt24">${budgetsReset()}</div>`); } },
    { name: 'Position table', note: 'Each place on the bar, what lives there, and arrows to swap.',
      css: `${budgetsPvCss} .g { display: grid; grid-template-columns: 56px 1fr 88px; gap: 10px; align-items: center; min-height: 72px; border-bottom: 1px solid var(--line); } .h { min-height: 32px; font-size: 13px; color: var(--soft); border-color: var(--ink); } .g .ib { width: 44px; }`,
      html: () => `${ui.top('Tab order')}<div data-list></div><p class="p mt16">${budgetsHint}</p>`,
      mount(el) { budgetsSortable(el, () => `<div class="mt8">${budgetsPreview()}</div><div class="g h mt24"><span>Place</span><span>Tab</span><span style="text-align:right">Move</span></div>${budgetsOrder.map((t, i) => `<div class="g"><span class="s">${['First', 'Second', 'Third', 'Fourth'][i]}</span><span><b class="b">${t}</b><br><span class="s">${budgetsTABS[t][1]}</span></span><span class="fx">${budgetsArrows(t, i)}</span></div>`).join('')}<div class="mt24">${budgetsReset()}</div>`); } },
    { name: 'Big words', note: 'Tap a tab in giant type, then push it up or down.', cls: 'fixed',
      css: `.big { display: block; width: 100%; min-height: 84px; font-size: 52px; font-weight: 300; letter-spacing: -.05em; color: var(--faint); text-align: center; } .big[aria-pressed=true] { color: var(--ink); }`,
      html: () => `${ui.top('Tab order')}<div data-list style="display:flex;flex-direction:column;flex:1;padding-bottom:4px"></div>`,
      mount(el) {
        let sel = budgetsOrder[0];
        const box = el.querySelector('[data-list]');
        const paint = () => {
          const i = budgetsOrder.indexOf(sel);
          box.innerHTML = `<p class="p mid mt16">The top one opens first.</p><div style="margin:auto 0">${budgetsOrder.map(t => `<button class="big" data-pick="${t}" aria-pressed="${t === sel}">${t}</button>`).join('')}</div><div class="fx g8">${['up', 'down'].map(d => `<button class="btn line f" data-move="${d}" ${(d === 'up' ? i === 0 : i === 3) ? 'disabled' : ''}>${ui.icon(d, 1)}Move ${d}</button>`).join('')}</div><button class="btn full w mt8" data-back data-say="Tab order saved">Save order</button>`;
          for (const b of box.querySelectorAll('[data-pick]')) b.onclick = () => { sel = b.dataset.pick; paint(); };
          for (const b of box.querySelectorAll('[data-move]')) b.onclick = () => { const j = i + (b.dataset.move === 'up' ? -1 : 1); [budgetsOrder[i], budgetsOrder[j]] = [budgetsOrder[j], budgetsOrder[i]]; paint(); };
        };
        paint();
      } },
  ],
});
