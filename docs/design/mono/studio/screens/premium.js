// Premium: the paywall, what happens after, the two locked pages and the comparison.
// Benefits, prices and words are the app's own (paywall_page.dart, app_en.arb; decisions #66 and #78).
let premiumPlan = 'y';
const premiumPRICE = { y: 79900, m: 9900 }, premiumENDS = '30 Dec';
const premiumFEATURES = [
  { name: 'History beyond 3 months', icon: 'clock', go: 'transactions', free: 'Last 3 months', paid: 'All of it' },
  { name: 'Trends, cash flow and year view', icon: 'chart', go: 'trends', free: 'Not included', paid: '12 months' },
  { name: 'Per-category budgets', icon: 'target', go: 'budgets', free: 'One overall', paid: 'Each category' },
  { name: 'Recurring and subscription detection', icon: 'repeat', go: 'recurring', free: 'Not included', paid: 'Included' },
  { name: 'Unlimited splits', icon: 'split', go: 'splits', free: '3 a day, 2 after a wait', paid: 'Unlimited' },
];
const premiumPer = p => p === 'y' ? 'a year' : 'a month';
const premiumTerms = () => `Free for 7 days, then ${money(premiumPRICE[premiumPlan])} ${premiumPer(premiumPlan)} from ${premiumENDS}. Renews until you cancel. Cancel anytime in your store account.`;
const premiumBuy = () => ui.btn('Start 7-day free trial', { kind: 'full', wide: 1, go: 'paywall-done' });
const premiumLinks = (compare = true) => `<div class="fx" style="justify-content:space-between">${ui.btn('Restore purchases', { kind: 'text', say: 'No purchases found for this store account.' })}${compare ? ui.btn('Compare', { kind: 'text', open: 'plan-compare' }) : ''}${ui.btn('Terms', { kind: 'text', go: 'terms' })}</div>`;
const premiumClose = (actions = '') => `<div class="fx bt" style="min-height:48px;margin:0 -12px">${ui.ib('close', 'Close', { back: true })}${actions}</div>`;
const premiumRadio = (p, inner) => `<button class="plan" role="radio" data-radio="plan" data-plan="${p}" aria-checked="${p === premiumPlan}">${inner}</button>`;
/** Choosing a plan keeps the renewal terms true. */
const premiumWire = el => { for (const b of el.querySelectorAll('[data-plan]')) b.addEventListener('click', () => { premiumPlan = b.dataset.plan; for (const t of el.querySelectorAll('[data-terms]')) t.innerHTML = premiumTerms(); for (const d of el.querySelectorAll('[data-due]')) d.innerHTML = money(premiumPRICE[premiumPlan]); for (const d of el.querySelectorAll('[data-per]')) d.textContent = premiumPer(premiumPlan); }); };
const premiumPlanCss = `.plan { display: flex; align-items: center; gap: 12px; width: 100%; min-height: 66px; padding: 10px 16px; border: 1px solid var(--faint); border-radius: var(--r-ctl); } .plan[aria-checked=true] { border-color: var(--ink); box-shadow: inset 0 0 0 1px var(--ink); } .plan small { display: block; font-size: 13px; color: var(--soft); } .plan strong { margin-left: auto; font-weight: 500; font-feature-settings: 'tnum'; white-space: nowrap; }`;
const premiumPlans = () => `<div class="col g8">${premiumRadio('y', `<span><b class="b">Yearly</b><small>Billed once a year · Save 33%</small></span><strong>${money(premiumPRICE.y)}</strong>`)}${premiumRadio('m', `<span><b class="b">Monthly</b><small>Billed every month</small></span><strong>${money(premiumPRICE.m)}</strong>`)}</div>`;

screen('paywall', {
  title: 'Fincy Premium', group: 'Premium', from: 'home',
  alts: [
    { name: 'Five lines', note: 'What you get as five plain lines, then two plans and one button.', cls: 'fixed',
      css: `${premiumPlanCss} .ft { display: flex; align-items: center; gap: 14px; min-height: 48px; border-top: 1px solid var(--line); font-size: 15px; }`,
      html: () => `${premiumClose()}<h1 class="say xl mt4">Fincy Premium</h1>
        <div style="margin:auto 0">${premiumFEATURES.map(f => `<div class="ft">${ui.icon(f.icon, 1)}<span>${f.name}</span></div>`).join('')}</div>
        ${premiumPlans()}<p class="s mt12 mid" data-terms>${premiumTerms()}</p><div class="mt12">${premiumBuy()}</div>${premiumLinks()}`,
      mount: premiumWire },
    { name: 'Silk cover', note: 'A moving cover sells it; the two plans sit side by side.', cls: 'fixed',
      css: `.plans { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; } .plan { display: block; padding: 14px 16px; border-radius: var(--r-card); border: 1px solid var(--faint); min-height: 112px; } .plan[aria-checked=true] { background: var(--ink); color: var(--page); border-color: var(--ink); } .plan .num { display: block; font-size: 34px; margin: 8px 0 4px; } .plan small { font-size: 13px; opacity: .75; display: block; } .ask { margin: 0 -8px; flex: 1; min-height: 0; justify-content: flex-end; } .ask li { list-style: none; display: flex; gap: 10px; align-items: center; font-size: 15px; min-height: 28px; } .ask ul { padding: 0; margin-top: 16px; }`,
      html: () => `${premiumClose()}${ui.ask('~Subscriptions', `<h1 class="say xl">Fincy Premium</h1><ul>${premiumFEATURES.map(f => `<li>${ui.icon('check', 1)}${f.name}</li>`).join('')}</ul>`)}
        <div class="plans mt12">${premiumRadio('y', `<b class="b">Yearly</b><span class="num">${money(premiumPRICE.y)}</span><small>Save 33%</small>`)}${premiumRadio('m', `<b class="b">Monthly</b><span class="num">${money(premiumPRICE.m)}</span><small>Billed every month</small>`)}</div>
        <p class="s mt12 mid" data-terms>${premiumTerms()}</p><div class="mt12">${premiumBuy()}</div>${premiumLinks()}`,
      mount: premiumWire },
    { name: 'Fine print first', note: 'Free against Premium and every charge date, before you tap.', cls: 'fixed',
      css: `.g { display: grid; grid-template-columns: minmax(0,1fr) 88px 76px; gap: 8px; align-items: center; min-height: 52px; border-bottom: 1px solid var(--line); font-size: 13px; } .g > :first-child { font-size: 14px; line-height: 1.25; } .g > :nth-child(n+2) { text-align: right; } .h { min-height: 30px; border-color: var(--ink); color: var(--soft); } .d { display: flex; justify-content: space-between; min-height: 36px; align-items: center; border-bottom: 1px solid var(--line); font-size: 15px; font-feature-settings: 'tnum'; } .seg { border: 1px solid var(--faint); border-radius: var(--r-ctl); padding: 2px; } .seg button[aria-pressed=true] { background: var(--ink); color: var(--page); border-radius: var(--r-ctl); }`,
      html: () => `${premiumClose(ui.ib('refresh', 'Restore purchases', { say: 'No purchases found for this store account.' }))}<h1 class="say">Fincy Premium</h1>
        <div class="g h mt12"><span>What</span><span>Free</span><span>Premium</span></div>${premiumFEATURES.map(f => `<div class="g"><span>${f.name}</span><span class="soft">${f.free}</span><b class="b">${f.paid}</b></div>`).join('')}
        <div class="grow"><div class="seg w" role="group"><button data-plan="y" aria-pressed="${premiumPlan === 'y'}">Yearly ${money(premiumPRICE.y)}</button><button data-plan="m" aria-pressed="${premiumPlan === 'm'}">Monthly ${money(premiumPRICE.m)}</button></div>
        <div class="mt8"><div class="d"><span>Today, 23 Dec</span><b class="b">${money(0)}</b></div><div class="d"><span>${premiumENDS}, trial ends</span><b class="b" data-due>${money(premiumPRICE[premiumPlan])}</b></div><div class="d"><span>After that</span><span>once <span data-per>${premiumPer(premiumPlan)}</span></span></div></div>
        <p class="s mt8">Renews until you cancel. Cancel anytime in your store account.</p><div class="mt12">${premiumBuy()}</div><div class="fx bt">${ui.btn('Terms', { kind: 'text', go: 'terms' })}${ui.btn('Compare plans', { kind: 'text', open: 'plan-compare' })}</div></div>`,
      mount: premiumWire },
    { name: 'One by one', note: 'Swipe through the five benefits, each shown with your own numbers.', cls: 'fixed',
      css: `.x { flex: 1; min-height: 0; scroll-snap-type: x mandatory; margin-top: 8px; } .x > section { width: 100%; scroll-snap-align: center; display: flex; flex-direction: column; justify-content: center; text-align: center; align-items: center; } .x { gap: 40px; } .x h2 { font-size: 34px; font-weight: 300; letter-spacing: -.045em; line-height: 1.08; text-wrap: balance; } .big { font-size: 96px; } .pg { display: flex; justify-content: center; gap: 4px; margin-bottom: 8px; } .pg button { width: 40px; height: 44px; display: grid; place-items: center; } .pg button::after { content: ''; width: 24px; height: 2px; background: var(--faint); } .pg [aria-pressed=true]::after { background: var(--ink); } .seg { justify-content: center; gap: 24px; } .seg [aria-pressed=false] { color: var(--soft); } .seg [aria-pressed=true] { text-decoration: underline; text-underline-offset: 8px; }`,
      html: () => {
        const slides = [
          ['12', 'months to look back on, not 3', 'Free keeps the last 3 months.'],
          [String(RECURRING.length), 'payments that repeat, found for you', 'Fincy tells you what renews next.'],
          [String(CATEGORIES.length), 'categories, each with its own limit', 'Free has one overall budget.'],
          ['∞', 'splits, as many as you like', 'Free has 3 a day and 2 after a wait.'],
          [money(SPENT).replace(/\.\d+$/, ''), 'is one month. See the whole year', 'Trends, cash flow and year view.'],
        ];
        return `${premiumClose(ui.btn('Compare plans', { kind: 'text', open: 'plan-compare' }))}<p class="p mid">Fincy Premium</p><div class="x">${slides.map(([big, head, sub]) => `<section><p class="num" style="font-size:${big.length > 4 ? 66 : 120}px">${big}</p><h2 class="mt16">${head}</h2><p class="p mt12">${sub}</p></section>`).join('')}</div>
        <div class="pg">${slides.map((s, i) => `<button data-to="${i}" data-one="pg" aria-pressed="${!i}" aria-label="Benefit ${i + 1}"></button>`).join('')}</div>
        <div class="seg" role="group"><button data-plan="y" aria-pressed="${premiumPlan === 'y'}">Yearly ${money(premiumPRICE.y)}</button><button data-plan="m" aria-pressed="${premiumPlan === 'm'}">Monthly ${money(premiumPRICE.m)}</button></div>
        <p class="s mid mt8" data-terms>${premiumTerms()}</p><div class="mt12">${premiumBuy()}</div><div class="fx bt">${ui.btn('Restore purchases', { kind: 'text', say: 'No purchases found for this store account.' })}${ui.btn('Terms', { kind: 'text', go: 'terms' })}</div>`;
      },
      mount(el) {
        premiumWire(el);
        const row = el.querySelector('.x'), pages = [...el.querySelectorAll('[data-to]')];
        for (const b of pages) b.addEventListener('click', () => row.scrollTo({ left: +b.dataset.to * (row.clientWidth), behavior: STILL ? 'auto' : 'smooth' }));
        row.onscroll = () => { const at = Math.round(row.scrollLeft / row.clientWidth); pages.forEach((b, i) => b.setAttribute('aria-pressed', i === at)); };
      } },
  ],
});

const premiumManage = () => ui.btn('Manage subscription', { kind: 'text', wide: 1, say: 'Opens your store account' });
const premiumDone = (o = {}) => ui.btn('Done', { kind: 'full', wide: 1, go: 'home', ...o });
const premiumCharge = () => `${money(premiumPRICE[premiumPlan])} ${premiumPer(premiumPlan)}`;

screen('paywall-done', {
  title: 'Premium is on', group: 'Premium', from: 'home',
  alts: [
    { name: 'All open', note: 'Everything that just unlocked, each one tap away.', cls: 'fixed',
      html: () => `<h1 class="say xl mt36">Premium is on.</h1><p class="p mt12">Free until ${premiumENDS}, then ${premiumCharge()}.</p><div class="mt24">${premiumFEATURES.map(f => ui.row({ tile: ui.tile({ icon: f.icon }), title: f.name === 'Recurring and subscription detection' ? 'Recurring payments' : f.name === 'Trends, cash flow and year view' ? 'Trends and year view' : f.name, chevron: true, go: f.go })).join('')}</div><div class="grow">${premiumDone()}<div class="mt8">${premiumManage()}</div></div>` },
    { name: 'Silk welcome', note: 'A full silk panel marks the moment and gives the dates.', cls: 'fixed',
      html: () => `<div style="flex:1;display:flex;margin:0 -8px">${ui.ask('~Entertainment', `<div class="grow"><h1 class="num" style="font-size:72px;white-space:normal;line-height:.98">Premium<br>is on.</h1><p class="p mt16">Your free week ends on ${premiumENDS}. After that it is ${premiumCharge()}, until you cancel in your store account.</p><div class="col g8 mt24">${premiumDone()}${ui.btn('See your trends', { wide: 1, go: 'trends' })}</div></div>`, 'flex:1;justify-content:flex-end')}</div><div class="mt8">${premiumManage()}</div>` },
    { name: 'Receipt', note: 'Plan, what was charged today and when money next moves.', cls: 'fixed',
      css: `.d { display: flex; justify-content: space-between; gap: 16px; min-height: 48px; align-items: center; border-bottom: 1px solid var(--line); font-size: 15px; font-feature-settings: 'tnum'; } .d b { font-weight: 500; text-align: right; } .hd { font-size: 13px; color: var(--soft); border-bottom: 1px solid var(--ink); padding-bottom: 6px; }`,
      html: () => `<h1 class="say mt24">Premium is on.</h1>
        <p class="hd mt24">Your plan</p><div class="d"><span>Plan</span><b>Fincy Premium, ${premiumPlan === 'y' ? 'yearly' : 'monthly'}</b></div><div class="d"><span>Charged today</span><b>${money(0)}</b></div><div class="d"><span>First charge, ${premiumENDS}</span><b>${money(premiumPRICE[premiumPlan])}</b></div><div class="d"><span>Then every</span><b>${premiumPlan === 'y' ? 'year' : 'month'}</b></div><div class="d"><span>Cancel in</span><b>Your store account</b></div>
        <p class="hd mt24">Now open</p>${premiumFEATURES.map(f => `<div class="d"><span>${f.name}</span>${ui.icon('check', 1)}</div>`).join('')}<div class="grow">${premiumDone()}<div class="mt8">${premiumManage()}</div></div>` },
    { name: 'What first', note: 'One question in big type takes you straight into the new thing.', cls: 'fixed',
      css: `.first { display: flex; justify-content: space-between; align-items: center; width: 100%; min-height: 72px; border-bottom: 1px solid var(--line); font-size: 34px; font-weight: 300; letter-spacing: -.045em; }`,
      html: () => `<p class="p mt36">Premium is on. What first?</p><div style="margin:auto 0">${[['Your year in trends', 'trends'], ['What renews next', 'recurring'], ['A budget per category', 'budget-new'], ['Older payments', 'transactions'], ['Split something', 'split-payment']].map(([t, go]) => `<button class="first" style="font-size:30px" data-go="${go}"><span>${t}</span>${ui.icon('next')}</button>`).join('')}</div><p class="s mid">Free until ${premiumENDS}, then ${premiumCharge()}. Cancel anytime in your store account.</p><div class="mt12">${ui.btn('Go to Home', { wide: 1, go: 'home' })}</div>` },
  ],
});

// Trends without Premium: the three free months are real, the other nine are simply blank.
const premiumMONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const premiumFreeMonths = () => MONTHS.slice(-3);
const premiumUnlock = (o = {}) => ui.btn('Unlock with Premium', { kind: 'full', wide: 1, go: 'paywall', ...o });
const premiumTrendsBenefit = 'See a year of spending and your cash flow month by month.';
const premiumYear = h => { const top = Math.max(...premiumFreeMonths().map(m => m[1])); return `<div class="yr" style="height:${h}px">${premiumMONTHS.map((m, i) => { const free = premiumFreeMonths().find(x => x[0] === m); return `<span class="${free ? 'on' : ''}" aria-label="${free ? m + ' shown' : m + ' locked'}"><i style="height:${free ? free[1] / top * 100 : 100}%"></i><small>${m[0]}</small></span>`; }).join('')}</div>`; };
const premiumYearCss = `.yr { display: grid; grid-template-columns: repeat(12, 1fr); gap: 4px; } .yr span { display: flex; flex-direction: column; justify-content: flex-end; align-items: center; gap: 8px; height: 100%; min-height: 0; color: var(--soft); } .yr i { display: block; width: 100%; flex: none; max-height: calc(100% - 26px); border: 1px dashed var(--faint); } .yr .on i { background: var(--ink); border: 0; } .yr .on { color: var(--ink); } .yr small { font-size: 12px; }`;

screen('premium-locked-trends', {
  title: 'Trends, locked', group: 'Premium', from: 'insights',
  alts: [
    { name: 'Three of twelve', note: 'Your three free months drawn true; nine empty places show what is missing.',
      css: premiumYearCss,
      html: () => `${ui.top('Trends')}<h2 class="say mt24">Trends are on Premium</h2><p class="p mt12">${premiumTrendsBenefit}</p><div class="mt36">${premiumYear(200)}</div><p class="s mt12">Filled: the 3 months free shows. Dashed: the rest of a 12-month view.</p>
        <div class="mt16">${premiumFreeMonths().reverse().map(([m, v]) => ui.fact(`${{ Oct: 'October', Nov: 'November', Dec: 'December so far' }[m]}`, money(v))).join('')}</div><div class="mt24">${premiumUnlock()}</div>` },
    { name: 'Silk door', note: 'One card says what a year shows and asks once.',
      html: () => `${ui.top('Trends')}<div style="margin:8px -8px 0">${ui.ask('~Transport', `<p class="b" style="margin-top:96px">Free shows 3 months</p><h2 class="num mt8" style="font-size:52px;white-space:normal;line-height:1">Premium shows 12 months</h2><p class="p mt12">${premiumTrendsBenefit}</p><div class="mt24">${premiumUnlock()}</div>`)}</div>
        ${ui.sec('Still yours, free')}${ui.row({ tile: ui.tile({ icon: 'chart' }), title: 'This month and last', sub: 'Categories and totals', chevron: true, go: 'insights' })}${ui.row({ tile: ui.tile({ icon: 'swap' }), title: 'Compare with November', chevron: true, go: 'compare' })}` },
    { name: 'Locked ledger', note: 'The whole page as a table, with a lock wherever Premium fills it.',
      css: `.g { display: flex; justify-content: space-between; align-items: center; min-height: 38px; border-bottom: 1px solid var(--line); font-size: 15px; font-feature-settings: 'tnum'; } .hd { font-size: 13px; color: var(--soft); border-bottom: 1px solid var(--ink); padding-bottom: 6px; } .lk { display: flex; gap: 6px; align-items: center; color: var(--soft); font-size: 13px; }`,
      html: () => { const lk = `<span class="lk">${ui.icon('lock', 1)}Premium</span>`; return `${ui.top('Trends')}<p class="p mt8">${premiumTrendsBenefit}</p><p class="hd mt16">Cash flow in December</p>${['Money in', 'Money out', 'Left over'].map(t => `<div class="g"><span>${t}</span>${lk}</div>`).join('')}
        <p class="hd mt24">Spent each month, 2026</p>${premiumMONTHS.map(m => { const free = premiumFreeMonths().find(x => x[0] === m); return `<div class="g"><span>${m}</span>${free ? `<span>${money(free[1])}</span>` : lk}</div>`; }).reverse().join('')}<div class="mt24">${premiumUnlock()}</div>`; } },
    { name: 'One number', note: 'A single huge figure says how much of the year you can see.', cls: 'fixed',
      css: `${premiumYearCss} .yr small { font-size: 12px; }`,
      html: () => `${ui.top('Trends')}<div class="mid" style="margin:auto 0"><p class="num" style="font-size:200px">3</p><h2 class="say m mt8">of 12 months are yours to see for free</h2><p class="p mt12">${premiumTrendsBenefit}</p><div class="mt36">${premiumYear(72)}</div></div>${premiumUnlock()}<div class="mt8">${ui.btn('Back to Insights', { kind: 'text', wide: 1, go: 'insights' })}</div>` },
  ],
});

const premiumRecBenefit = 'Fincy spots subscriptions and tells you what renews next.';
const premiumShort = r => r.name.split(',')[0];
const premiumHidden = label => `<span class="lk" aria-label="${label} hidden">${ui.icon('lock', 1)}</span>`;
const premiumRecTitle = 'Recurring payments are on Premium';

screen('premium-locked-recurring', {
  title: 'Recurring, locked', group: 'Premium', from: 'profile',
  alts: [
    { name: 'Next one shown', note: 'The next renewal is shown in full; the other five stay closed.',
      css: `.lk { display: flex; color: var(--soft); } .r { display: flex; align-items: center; min-height: 44px; border-bottom: 1px solid var(--line); font-size: 15px; }`,
      html: () => { const first = RECURRING[0]; return `${ui.top('Recurring')}<h2 class="say mt24">${premiumRecTitle}</h2><p class="p mt12">${premiumRecBenefit}</p>
        ${ui.sec('Next to renew')}${ui.row({ tile: ui.cat(first.category), title: premiumShort(first), sub: `${first.next} · Every month`, end: money(first.amount), still: true })}
        ${ui.sec(`${RECURRING.length - 1} more found`)}${RECURRING.slice(1).map(r => `<div class="r"><span class="f1 soft">A monthly payment</span>${premiumHidden('Payee and amount')}</div>`).join('')}<div class="mt24">${premiumUnlock()}</div>`; } },
    { name: 'Silk count', note: 'A silk card leads with how many repeat payments were found.',
      css: `.logos { display: flex; gap: 8px; margin-top: 20px; }`,
      html: () => `${ui.top('Recurring')}<div style="margin:8px -8px 0">${ui.ask('~Subscriptions', `<p class="num" style="font-size:120px;margin-top:80px">${RECURRING.length}</p><h2 class="say m mt8">payments come back every month</h2><div class="logos">${RECURRING.map(r => r.logo ? ui.tile(r) : ui.cat(r.category)).join('')}</div><div class="mt24">${premiumUnlock()}</div>`)}</div>
        <p class="b mt24">${premiumRecTitle}</p><p class="p mt4">${premiumRecBenefit}</p><div class="mt12">${ui.btn('What else Premium has', { wide: 1, open: 'plan-compare' })}</div>` },
    { name: 'Closed table', note: 'Every payee is named; dates and amounts are what Premium opens.',
      css: `.g { display: grid; grid-template-columns: 44px minmax(0,1fr) 56px 72px; gap: 12px; align-items: center; min-height: 64px; border-bottom: 1px solid var(--line); } .g > :nth-child(n+3) { display: flex; justify-content: flex-end; color: var(--soft); } .g b { font-weight: 500; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; } .h { min-height: 32px; font-size: 13px; color: var(--soft); border-color: var(--ink); }`,
      html: () => `${ui.top('Recurring')}<p class="p mt8">${RECURRING.length} found. ${premiumRecBenefit}</p><div class="g h mt16"><span></span><span>Paid to</span><span>Next</span><span>Amount</span></div>
        ${RECURRING.map(r => `<div class="g">${r.logo ? ui.tile(r) : ui.cat(r.category)}<b>${premiumShort(r)}</b>${premiumHidden('Next date')}${premiumHidden('Amount')}</div>`).join('')}
        <div class="g"><span></span><b>Every month</b><span></span>${premiumHidden('Monthly total')}</div><p class="s mt12">${premiumRecTitle}.</p><div class="mt16">${premiumUnlock()}</div>` },
    { name: 'Big count', note: 'Only the number, the promise and one button.', cls: 'fixed',
      html: () => `${ui.top('Recurring')}<div class="mid" style="margin:auto 0"><p class="num" style="font-size:200px">${RECURRING.length}</p><h2 class="say m">repeating payments found</h2><p class="p mt16">${premiumRecTitle}. It tells you what renews next.</p></div>${premiumUnlock()}<div class="mt8">${ui.btn('Not now', { kind: 'text', wide: 1, back: true })}</div>` },
  ],
});

/* Round two: "Silk count" with one payment shown and the rest masked. A masked row is drawn from nothing: no name, logo, amount or colour of the real one. */
const premiumMask = (w, i) => `<div class="msk" aria-hidden="true"><i class="t"></i><span class="f1"><i style="width:${w}%"></i><i class="thin" style="width:${w - 14 - (i % 2) * 8}%"></i></span><i class="amt"></i></div>`;
BY_ID['premium-locked-recurring'].alts.push({ name: 'One shown', note: 'The next renewal is real; every other one is a masked row until you unlock.',
  css: `.ask .num { font-size: 72px; } .ask .say { text-wrap: balance; max-width: 200px; }
    .hero3 { display: flex; align-items: flex-end; gap: 16px; margin-top: 88px; }
    .more { display: flex; justify-content: center; align-items: center; gap: 8px; }
    .msk { display: flex; align-items: center; gap: 14px; min-height: 48px; border-top: 1px solid var(--line); }
    .msk i { display: block; background: var(--faint); filter: blur(3px); border-radius: 6px; } .msk .t { flex: none; width: 36px; height: 36px; border-radius: var(--r-tile); opacity: .7; }
    .msk span i { height: 11px; } .msk span i.thin { height: 8px; margin-top: 8px; opacity: .6; } .msk .amt { flex: none; width: 58px; height: 13px; }`,
  html: () => { const first = RECURRING[0], rest = RECURRING.length - 1; return `${ui.top('Recurring')}<div style="margin:4px -8px 0">${ui.ask('~Subscriptions', `<div class="hero3"><p class="num">${RECURRING.length}</p><h2 class="say m">payments come back every month</h2></div>`)}</div>
    <div class="mt12">${ui.row({ tile: ui.cat(first.category), title: premiumShort(first), sub: `Next on ${first.next} · Every month`, end: money(first.amount), still: true })}</div>
    <div role="img" aria-label="${rest} more payments, hidden">${[62, 48, 70, 54, 66].slice(0, rest).map(premiumMask).join('')}</div>
    <p class="b more mt12">${ui.icon('lock', 1)}${rest} more hidden</p><p class="s mid mt4">${premiumRecBenefit}</p>
    <div class="mt16">${premiumUnlock()}</div>`; } });

const premiumFreeAlways = ['Home and this month\'s spending', 'All payments and search', 'Automatic sorting', 'Insights for this and last month', 'One overall budget', 'Splits, up to the daily limit'];
const premiumChoose = () => ui.btn('Back to plans', { kind: 'full', wide: 1, close: true });
sheet('plan-compare', {
  title: 'Free and Premium', group: 'Premium', over: 'paywall',
  alts: [
    { name: 'Two columns', note: 'Five rows, free on the left, Premium on the right.',
      css: `.g { display: grid; grid-template-columns: 1fr 1fr; gap: 16px; padding: 4px 0 14px; font-size: 15px; } .n { border-top: 1px solid var(--line); padding-top: 14px; font-weight: 500; } .h { font-size: 13px; color: var(--soft); padding-bottom: 8px; }`,
      html: () => `<div class="g h"><span>Free</span><span>Premium</span></div>${premiumFEATURES.map(f => `<p class="n">${f.name}</p><div class="g"><span class="soft">${f.free}</span><b class="b">${f.paid}</b></div>`).join('')}<div class="mt8">${premiumChoose()}</div>` },
    { name: 'Premium card', note: 'Premium on an inverted card, what free keeps quietly underneath.', tall: true,
      css: `.li { display: flex; gap: 12px; align-items: center; min-height: 40px; font-size: 15px; }`,
      html: () => `${ui.ask('~Subscriptions', `<p class="num" style="font-size:40px;margin-top:64px">Premium</p><p class="p mt8">${money(premiumPRICE.y)} a year or ${money(premiumPRICE.m)} a month</p><div class="mt16">${premiumFEATURES.map(f => `<div class="li">${ui.icon('check', 1)}${f.name}</div>`).join('')}</div>`)}
        <p class="b mt24">Free keeps</p><div class="mt8">${premiumFreeAlways.map(t => `<div class="li soft">${t}</div>`).join('')}</div><div class="mt16">${premiumChoose()}</div>` },
    { name: 'Full table', note: 'Every feature, both plans and the price on one ruled table.', tall: true,
      css: `.g { display: grid; grid-template-columns: minmax(0,1fr) 56px 64px; gap: 8px; align-items: center; min-height: 40px; border-bottom: 1px solid var(--line); font-size: 14px; line-height: 1.25; } .g > :nth-child(n+2) { display: flex; justify-content: flex-end; text-align: right; font-feature-settings: 'tnum'; } .h { min-height: 28px; font-size: 13px; color: var(--soft); border-color: var(--ink); }`,
      html: () => { const yes = `<span aria-label="Included">${ui.icon('check', 1)}</span>`, no = '<span class="soft" aria-label="Not included">−</span>'; const rows = [['Home, payments and search', yes, yes], ['Automatic sorting', yes, yes], ['Insights, this and last month', yes, yes], ['One overall budget', yes, yes], ['History', '3 mo', 'All'], ['Trends and cash flow', no, yes], ['Year view', no, yes], ['Category budgets', no, yes], ['Recurring detection', no, yes], ['Data export', no, yes], ['Splits a day', '3 + 2', 'No limit'], ['A month', money(0), money(premiumPRICE.m)], ['A year', money(0), money(premiumPRICE.y)]]; return `<div class="g h"><span>Feature</span><span>Free</span><span>Premium</span></div>${rows.map(([t, a, b]) => `<div class="g"><span>${t}</span><span class="soft">${a}</span><b class="b">${b}</b></div>`).join('')}<div class="mt16">${premiumChoose()}</div>`; } },
    { name: 'Flip it', note: 'Switch between the plans and watch the same five lines change.',
      css: `.ln { padding: 12px 0; border-top: 1px solid var(--line); } .ln p:first-child { font-size: 26px; font-weight: 300; letter-spacing: -.035em; line-height: 1.15; }`,
      html: () => `${ui.seg([{ label: 'Free', show: 'free' }, { label: 'Premium', show: 'paid' }], 1, { wide: true })}${[['free', false], ['paid', true]].map(([k, on]) => ui.panel(k, `<div class="mt12">${premiumFEATURES.map(f => `<div class="ln"><p class="${on ? '' : 'soft'}">${on ? f.paid : f.free}</p><p class="s mt4">${f.name}</p></div>`).join('')}</div>`, on)).join('')}<div class="mt12">${premiumChoose()}</div>` },
  ],
});
