// Insights and everything behind it. December comes from PAYMENTS; earlier months are sample history that adds up to MONTHS.
const insightsR = p => money(Math.round(p / 100) * 100); // whole rupees
const insightsK = p => (STATE.hide ? '••' : p >= 1e5 ? (p / 1e5).toFixed(1) + 'k' : String(Math.round(p / 100)));
const insightsSum = (list, f = x => x) => list.reduce((t, x) => t + f(x), 0);
const insightsPct = (now, then) => Math.round((now - then) / then * 100);
const insightsSign = n => (n > 0 ? '+' : n < 0 ? '−' : '') + Math.abs(n) + '%';
const insightsName = c => c || 'Not sorted';
const insightsNum = (p, size) => ui.num(Math.round(p / 100) * 100, size);

/* 1 to 23 November, by category. Adds up to NOVEMBER_SO_FAR. */
const insightsNov = { Rent: 1400000, Groceries: 720000, Food: 912000, Shopping: 890000, Transport: 312000, Bills: 198000, Health: 149900, '': 90000, Personal: 230000, Entertainment: 196300, Subscriptions: 76800 };
const insightsCmp = () => BY_CATEGORY.map(c => ({ ...c, then: insightsNov[c.category], diff: c.amount - insightsNov[c.category] }));
const insightsLess = () => NOVEMBER_SO_FAR - SPENT;
const insightsChange = c => c.amount === c.then ? 'Same' : insightsSign(insightsPct(c.amount, c.then));

/* Six months by category. The last column is December, the rest add up to MONTHS. */
const insightsHistory = () => {
  const past = { Rent: [1400000, 1400000, 1400000, 1400000, 1400000], Groceries: [690000, 740000, 710000, 860000, 830000], Food: [780000, 860000, 790000, 1010000, 1040000], Shopping: [520000, 910000, 380000, 1450000, 1060000], Transport: [330000, 340000, 300000, 360000, 355000], Bills: [196000, 205000, 214000, 231000, 209000] };
  const rows = Object.entries(past).map(([category, m]) => ({ category, months: [...m, spentOn(category)] }));
  rows.push({ category: 'Everything else', months: MONTHS.map(([, total], i) => total - insightsSum(rows, r => r.months[i])) });
  return rows;
};

/* Money in. */
const insightsIn = () => [['Salary', 'Salary', 8500000], ['From people', 'From a person', 9e4], ['Refunds', 'Refund', 0], ['Interest', 'Interest', 2e4]]
  .map(([name, key, then]) => { const rows = gotRows.filter(p => p.category === key); return { name, rows, then, amount: add(rows) }; }).filter(s => s.amount);
const insightsNovIn = 8610000;
const insightsInSub = s => s.rows.map(p => p.name).join(', ');

/* Food. */
const insightsFood = () => spentRows.filter(p => p.category === 'Food');
const insightsPlaces = () => [...new Set(insightsFood().map(p => p.name))].map(name => { const rows = insightsFood().filter(p => p.name === name); return { name, rows, logo: rows[0].logo, amount: add(rows), count: rows.length }; }).sort((a, b) => b.amount - a.amount);
const insightsFoodDay = d => add(insightsFood().filter(p => p.day === d));
const insightsBudget = () => BUDGETS.find(b => b.category === 'Food').limit;
const insightsFoodPays = () => insightsFood().slice().reverse();
const insightsDayPays = p => ui.row({ tile: ui.tile(p), title: p.name, sub: `${dayName(p.day)} ${p.day} Dec, ${p.time}`, end: money(p.amount), go: 'txn' });

/* Habits: rent is left out so one payment does not decide the picture. */
const insightsBands = ['Morning', 'Afternoon', 'Evening', 'Night'];
const insightsHour = t => { const [h, rest] = t.split(':'); return +h % 12 + (rest.includes('pm') ? 12 : 0); };
const insightsBand = p => { const h = insightsHour(p.time); return h < 6 ? 3 : h < 12 ? 0 : h < 18 ? 1 : 2; };
const insightsHabit = () => {
  const rows = spentRows.filter(p => p.category !== 'Rent');
  const grid = DAY_NAMES.map(d => insightsBands.map((_, b) => add(rows.filter(p => dayName(p.day) === d && insightsBand(p) === b))));
  const days = grid.map(g => insightsSum(g)), bands = insightsBands.map((_, b) => insightsSum(grid, g => g[b]));
  const top = days.indexOf(Math.max(...days)), band = grid[top].indexOf(Math.max(...grid[top]));
  const weeks = [[1, 7], [8, 14], [15, 21], [22, 23]].map(([a, b]) => ({ label: `${a}–${b}`, value: add(spentRows.filter(p => p.day >= a && p.day <= b)) }));
  const sorted = spentRows.map(p => p.amount).sort((a, b) => a - b);
  const people = add(rows.filter(p => !p.logo));
  return { rows, grid, days, bands, top, band, weeks, total: add(rows), median: sorted[Math.floor(sorted.length / 2)], people: Math.round(people / add(rows) * 100), peak: Math.max(...grid.flat()) };
};
const insightsLong = { Mon: 'Monday', Tue: 'Tuesday', Wed: 'Wednesday', Thu: 'Thursday', Fri: 'Friday', Sat: 'Saturday', Sun: 'Sunday' };

/* Ways to save, each worked out from December's payments. */
const insightsTips = () => {
  const of = names => spentRows.filter(p => names.includes(p.name));
  const orders = of(['Swiggy', 'Zomato', "Domino's"]), cabs = of(['Uber']), bikes = of(['Rapido']), tea = of(['Chaayos']);
  const each = rows => Math.round(add(rows) / rows.length);
  return [
    { id: 'food', cat: 'Food', title: 'Order in four fewer times', why: `${orders.length} delivery orders this month, ${insightsR(add(orders))} in all, about ${insightsR(each(orders))} each.`, keep: each(orders) * 4 },
    { id: 'cab', cat: 'Transport', title: 'Take the bike for half your cab rides', why: `${cabs.length} Uber rides at about ${insightsR(each(cabs))}. Your Rapido rides cost about ${insightsR(each(bikes))}.`, keep: (each(cabs) - each(bikes)) * Math.floor(cabs.length / 2) },
    { id: 'sub', cat: 'Subscriptions', title: 'Is Netflix still worth it?', why: `${insightsR(64900)} goes out each month, seen in 6 months.`, keep: 64900 },
    { id: 'tea', cat: 'Food', title: 'Two fewer Chaayos runs', why: `${tea.length} visits this month, ${insightsR(add(tea))} in all, about ${insightsR(each(tea))} each.`, keep: each(tea) * 2 },
  ];
};
const insightsKeep = () => insightsSum(insightsTips(), t => t.keep);
const insightsRate = () => Math.round((1 - MONTHS[4][1] / insightsNovIn) * 100);
const insightsReach = () => Math.round((insightsNovIn - MONTHS[4][1] + insightsKeep()) / insightsNovIn * 100);

/* Patterns Fincy noticed. */
const insightsPatterns = () => {
  const make = (id, title, cat, rows, when, extra) => ({ id, title, cat, rows, when, count: rows.length, lo: Math.min(...rows.map(p => p.amount)), hi: Math.max(...rows.map(p => p.amount)), ...extra });
  const by = name => spentRows.filter(p => p.name === name);
  return [
    make('rides', 'Morning rides', 'Transport', by('Rapido'), '8–9 am', { who: 'Rapido', tile: { name: 'Rapido', logo: 'rapido.png' }, ask: 'Are these your rides to work?' }),
    make('chai', 'Chai breaks', 'Food', by('Chaayos'), '1–7 pm', { who: 'Chaayos', tile: { name: 'Chaayos', logo: 'chaayos.png' }, ask: 'Always sort Chaayos as food?' }),
    make('dinner', 'Food delivery', 'Food', [...by('Swiggy'), ...by('Zomato')], 'lunch and after 9 pm', { who: 'Swiggy and Zomato', tile: { name: 'Zomato', logo: 'zomato.png' }, ask: 'Sort all delivery orders as food?' }),
    make('veg', 'Quick delivery', 'Groceries', [...by('Blinkit'), ...by('Zepto')], 'mornings and nights', { who: 'Blinkit and Zepto', tile: { name: 'Blinkit', logo: 'blinkit.svg' }, ask: 'Sort these as groceries?' }),
  ];
};
const insightsRange = p => `${insightsR(p.lo)}–${insightsR(p.hi).replace('₹', '')}`;
const insightsFacts = p => `${p.count} payments · usually ${insightsRange(p)} · ${p.when}`;
const insightsAuto = () => [
  { title: 'Rent to Suresh Rao', sub: `Monthly · ${insightsR(1400000)} · Rent`, tile: { name: 'Suresh Rao' } },
  { title: 'Netflix', sub: `Monthly · ${insightsR(64900)} · Subscriptions`, tile: { name: 'Netflix', logo: 'netflix.svg' } },
];
const insightsAutoRows = () => insightsAuto().map(a => ui.row({ tile: ui.tile(a.tile), title: a.title, sub: a.sub, go: 'recurring', chevron: 1 })).join('');
const insightsOffRow = () => ui.row({ tile: ui.tile({ icon: 'car' }), title: 'Late-night cabs', sub: 'Turned off', end: '', after: '<span class="s" style="text-decoration:underline">Turn on</span>', say: 'Late-night cabs turned on' });
/** Buttons with data-yes / data-no inside [data-pat] retire that pattern on the spot. */
const insightsAnswer = (el, say) => el.querySelectorAll('[data-yes],[data-no]').forEach(b => b.onclick = () => {
  const box = b.closest('[data-pat]'), yes = b.hasAttribute('data-yes');
  const count = () => { const n = el.querySelector('[data-left]'); if (n) n.textContent = el.querySelectorAll('[data-pat]:not([hidden])').length; };
  box.hidden = true; count();
  say(yes ? 'Sorting these from now on' : 'Fincy will not ask again', { label: 'Undo', run() { box.hidden = false; count(); } });
});

/* The year. January to June came from older messages. */
const insightsYearRows = () => {
  const names = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  const early = [5120000, 4688000, 5530000, 4974000, 6405000, 5061000], calm = [21, 20, 19, 22, 17, 20, 23, 21, 24, 16, 18];
  const amounts = [...early, ...MONTHS.map(m => m[1])];
  const dec = Array.from({ length: TODAY }, (_, i) => dayTotal(i + 1)).filter(t => t <= 2e5).length;
  return names.map((name, i) => ({ name, short: name.slice(0, 3), amount: amounts[i], calm: i < 11 ? calm[i] : dec, days: i < 11 ? new Date(2026, i + 1, 0).getDate() : TODAY }));
};
const insightsYearFacts = () => {
  const y = insightsYearRows(), full = y.slice(0, 11);
  const low = full.reduce((a, b) => b.amount < a.amount ? b : a), calm = full.reduce((a, b) => b.calm > a.calm ? b : a);
  return { y, total: insightsSum(y, m => m.amount), calm: insightsSum(y, m => m.calm), days: insightsSum(y, m => m.days), low, best: calm, streak: 11 };
};

const insightsMiles = () => [
  { t: '30 days tracked', done: '30 Jul' }, { t: '90 days tracked', done: '28 Sep' }, { t: '100 payments tracked', done: '14 Aug' },
  { t: 'Teach Fincy a rule', done: '6 Dec' }, { t: '500 payments tracked', value: 412, of: 500, hint: 'About 6 weeks at your pace', go: 'transactions' },
  { t: 'Invite 3 friends', value: 2, of: 3, hint: 'Riya and Karan joined', go: 'invite-friends' },
];

/* Entry points to the other pages: [id, icon, title, line]. */
const insightsDoors = () => [
  ['compare', 'swap', 'Compare', `${insightsSign(insightsPct(SPENT, NOVEMBER_SO_FAR))} vs same days of November`],
  ['save-more', 'wallet', 'Save more', `${insightsR(insightsKeep())} a month you could keep`],
  ['habits', 'clock', 'Your habits', `${insightsLong[DAY_NAMES[insightsHabit().top]]}s cost the most`],
  ['patterns', 'repeat', 'Your patterns', '4 need your OK'],
  ['trends', 'chart', 'Trends', 'Six months, category by category'],
  ['year', 'calendar', 'Your year', '2026, month by month'],
  ['milestones', 'flag', 'Milestones', '4 of 6 done'],
];
const insightsDoorRows = list => list.map(([go, icon, title, sub]) => ui.row({ tile: ui.tile({ icon }), title, sub, go, chevron: 1 })).join('');
const insightsHead = () => ui.top('Insights', { root: 1, actions: ui.ib('calendar', 'Open the calendar', { go: 'calendar' }) });
const insightsSwitch = on => ui.seg([{ label: 'Spent', go: on ? 'insights' : '' }, { label: 'Received', go: on ? '' : 'insights-received' }], on, { wide: 1 });
/** A light panel of moving colour with dark words on it. */
const insightsSilk = (cat, inner, style = '') => `<div style="${ui.dye(cat)}position:relative;overflow:hidden;border-radius:var(--r-card);background:var(--dye2);color:#140a04;--ink:#140a04;--soft:#140a04;--line:#140a0440;--faint:#140a0466;--page:var(--dye2);${style}">${ui.silk(cat).replace('class="silk"', 'class="silk" style="position:absolute;inset:0"')}<div style="position:relative;padding:20px">${inner}</div></div>`;
/** Columns with the value written over each one. */
const insightsCols = (list, { h = 150, on = list.length - 1, cat, label = insightsK, gap = 6 } = {}) => {
  const top = Math.max(...list.map(x => x.value), 1);
  return `<div class="tn" style="display:flex;gap:${gap}px;align-items:end;height:${h}px;${cat ? ui.dye(cat) : ''}">${list.map((x, i) => `<div style="flex:1;min-width:0;height:100%;display:flex;flex-direction:column;justify-content:end;align-items:center;gap:6px;font-size:12px;color:var(--${i === on ? 'ink' : 'soft'});font-weight:${i === on ? 600 : 400}"><span>${label(x.value)}</span><i style="width:100%;height:${Math.max(2, x.value / top * (h - 46))}px;border-radius:4px 4px 0 0;background:${i === on ? 'var(--dye, var(--ink))' : 'var(--faint)'}"></i><span>${x.label}</span></div>`).join('')}</div>`;
};
const insightsStrip = (list, h = 40) => `<div style="display:flex;gap:2px;height:${h}px" role="img" aria-label="Share of each category">${list.map(c => `<i style="${ui.dye(c.category)}flex:${c.amount};min-width:3px;background:var(--dye)"></i>`).join('')}</div>`;
const insightsSwipeCss = `.pager { gap: 0; padding: 0; scroll-snap-type: x mandatory; flex: 1; min-height: 0; } .pager > section { flex: none; width: 100%; padding: 0 20px; scroll-snap-align: start; display: flex; flex-direction: column; } .of { text-align: center; font-size: 13px; color: var(--soft); min-height: 24px; }`;
/** Keeps "n of m" in step with a sideways pager, and lets [data-next] move on. */
const insightsPager = el => {
  const p = el.querySelector('.pager'), of = el.querySelector('[data-of]'), n = p.children.length;
  const at = () => Math.round(p.scrollLeft / (p.clientWidth || 1));
  if (of) p.onscroll = () => { of.textContent = `${at() + 1} of ${n} · swipe`; };
  el.querySelectorAll('[data-next]').forEach(b => b.addEventListener('click', () => p.scrollTo({ left: (at() + 1) % n * p.clientWidth, behavior: 'smooth' })));
};
const insightsOf = n => `<p class="of" data-of>1 of ${n} · swipe</p>`;

/* Glimpses of other pages, and lines you can run a finger along. */
/** 1 to 23 November day by day, sample history like the earlier months. Rent goes out on the 1st; it adds up to NOVEMBER_SO_FAR. */
const insightsNovDays = () => {
  const first = 1452000, w = [34, 29, 38, 46, 41, 30, 33, 39, 24, 22, 19, 17, 25, 15, 11, 14, 9, 13, 11, 8, 9, 10], all = insightsSum(w);
  const mid = w.map(v => Math.round(v / all * (NOVEMBER_SO_FAR - first) * .96 / 100) * 100);
  return [first, ...mid.slice(0, -1), NOVEMBER_SO_FAR - first - insightsSum(mid.slice(0, -1))];
};
const insightsRun = days => days.reduce((l, v) => [...l, (l.at(-1) || 0) + v], []);
const insightsDecRun = () => insightsRun(Array.from({ length: TODAY }, (_, i) => dayTotal(i + 1)));
/** A stretched drawing with strokes that keep their width. */
const insightsSvg = (inner, style = '') => `<svg viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true" style="display:block;width:100%;height:100%;overflow:visible;${style}">${inner}</svg>`;
const insightsStroke = (d, look) => `<path d="${d}" fill="none" vector-effect="non-scaling-stroke" stroke-linecap="round" stroke-linejoin="round" ${look}/>`;
const insightsGauge = () => {
  const by = {}; for (const t of insightsTips()) by[t.cat] = (by[t.cat] || 0) + t.keep;
  let from = 0;
  return `<svg viewBox="0 0 140 76" aria-hidden="true" style="display:block;width:100%;height:100%">${Object.entries(by).sort((a, b) => b[1] - a[1]).map(([cat, v]) => { const len = v / insightsKeep() * 100, at = from; from += len; return `<path d="M9 70A61 61 0 0 1 131 70" pathLength="100" fill="none" stroke="var(--dye)" stroke-width="13" stroke-dasharray="${Math.max(1, len - 1.4)} 200" stroke-dashoffset="${-at}" style="${ui.dye(cat)}"/>`; }).join('')}<text x="70" y="70" text-anchor="middle" fill="var(--soft)" style="font-size:13px">${insightsTips().length} changes</text></svg>`;
};
const insightsTwoLines = () => {
  const dec = insightsDecRun(), nov = insightsRun(insightsNovDays()), top = Math.max(...dec, ...nov), y = v => 92 - v / top * 80, path = list => smoothLine(list.map((v, i) => [i / (TODAY - 1) * 100, y(v)]));
  return `<div style="position:relative;height:100%;margin-right:28px">${insightsSvg(insightsStroke(path(nov), 'stroke="var(--soft)" stroke-width="1.5" stroke-dasharray="3 4"') + insightsStroke(path(dec), 'stroke="var(--ink)" stroke-width="2.5"'))}<span style="position:absolute;left:100%;margin-left:5px;top:${y(nov.at(-1))}%;translate:0 -75%;font-size:12px;color:var(--soft)">Nov</span><span style="position:absolute;left:100%;margin-left:5px;top:${y(dec.at(-1))}%;translate:0 -25%;font-size:12px;font-weight:600">Dec</span></div>`;
};
const insightsMiniHeat = () => {
  const h = insightsHabit();
  return `<div style="display:grid;grid-template-columns:repeat(7,1fr);grid-template-rows:repeat(4,1fr) 16px;gap:2px;height:100%;${ui.dye('Food')}">${insightsBands.map((_, b) => h.grid.map((row, d) => `<i style="border-radius:3px;background:color-mix(in srgb, var(--dye) ${row[b] ? Math.round(24 + Math.sqrt(row[b] / h.peak) * 76) : 9}%, var(--page));${d === h.top && b === h.band ? 'outline:1.5px solid var(--ink)' : ''}"></i>`).join('')).join('')}${DAY_NAMES.map(d => `<span style="font-size:12px;line-height:16px;text-align:center;color:var(--soft)">${d[0]}</span>`).join('')}</div>`;
};
const insightsSpark = () => {
  const v = MONTHS.map(m => m[1]), lo = Math.min(...v) * .8, top = Math.max(...v), pts = v.map((x, i) => [3 + i / 5 * 94, 90 - (x - lo) / (top - lo) * 80]), line = smoothLine(pts);
  return `<div style="display:flex;flex-direction:column;height:100%"><div style="position:relative;flex:1;min-height:0">${insightsSvg(`<path d="${line}L97 100L3 100Z" fill="var(--ink)" opacity=".12"/>` + insightsStroke(line, 'stroke="var(--ink)" stroke-width="2"'), 'position:absolute;inset:0')}<i style="position:absolute;left:97%;top:${pts[5][1]}%;width:9px;height:9px;border-radius:5px;background:var(--ink);translate:-50% -50%"></i></div><p style="display:flex;justify-content:space-between;font-size:12px;color:var(--soft);margin-top:4px"><span>Jul</span><span>Dec</span></p></div>`;
};
const insightsGlimpses = () => {
  const h = insightsHabit();
  return `<div class="gl">${[
    ['save-more', 'Save more', insightsR(insightsKeep()), 'a month to keep', insightsGauge()],
    ['compare', 'Compare', insightsR(insightsLess()), 'less than November', insightsTwoLines()],
    ['habits', 'Your habits', `${insightsLong[DAY_NAMES[h.top]]}s`, 'cost the most', insightsMiniHeat()],
    ['trends', 'Trends', insightsR(insightsSum(MONTHS.slice(0, 5), m => m[1]) / 5), 'a usual month', insightsSpark()],
  ].map(([go, title, big, line, chart]) => `<button data-go="${go}"><span class="fx bt"><b class="b">${title}</b>${ui.icon('next', 1)}</span><span class="num n24">${big}</span><span class="s">${line}</span><span class="ch">${chart}</span></button>`).join('')}</div>`;
};

/* ================= Insights: spent ================= */
screen('insights', {
  title: 'Insights', group: 'Insights', tab: 'Insights',
  alts: [
    { name: 'Month in lines', note: 'The month as a wave, then each category with its change on November.',
      css: `.cat { display: block; width: 100%; padding: 13px 0; border-bottom: 1px solid var(--line); } .cat .mt { margin-top: 10px; }`,
      html: () => `${insightsHead()}<div class="mt8">${insightsSwitch(0)}</div><p class="soft mt24">Spent in December</p><p class="num n60 mt8" data-total></p><div data-says class="fx bt soft" style="font-size:15px;min-height:44px"></div>${ui.wave({ h: 108 })}<div data-axis class="bleed s tn" style="position:relative;height:20px"></div>
        ${ui.sec('Where it went', { label: 'Compare', go: 'compare' })}${insightsCmp().slice(0, 6).map(c => `<button class="cat" data-go="${c.category ? 'category-breakdown' : 'transactions'}"><span class="fx bt g12"><b class="b f1">${insightsName(c.category)}</b><span class="s tn">${c.amount === c.then ? 'same as Nov' : `${insightsChange(c)} on Nov`}</span><b class="b tn" style="min-width:72px;text-align:right">${insightsR(c.amount)}</b></span>${ui.meter(c.amount / BY_CATEGORY[0].amount, c.category)}</button>`).join('')}
        <div class="mt8">${ui.btn('All payments', { wide: 1, go: 'transactions' })}</div>${ui.sec('Look closer')}${insightsDoorRows(insightsDoors())}`,
      mount(el) { monthWave(el); el.querySelector('[data-says] span').textContent = `${insightsR(insightsLess())} less than 1–23 November`; } },
    { name: 'Headline', note: 'One coloured card says how the month is going, then doors in a grid.',
      css: `.door { border-radius: var(--r-card); background: var(--raised); padding: 16px; min-height: 124px; display: flex; flex-direction: column; justify-content: space-between; gap: 14px; } .door b { font-weight: 500; display: block; } .two { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }`,
      html: () => `${insightsHead()}<div class="mt8">${insightsSwitch(0)}</div><div class="mt16">${insightsSilk('Groceries', `<p class="b">December so far</p><h2 class="say xl" style="margin-top:56px">${insightsR(insightsLess())} less than November</h2><p class="mt12" style="font-size:15px">${insightsR(SPENT)} spent by the 23rd, on pace for ${insightsR(SPENT / TODAY * DAYS)}.</p><div class="mt16">${ui.btn('Compare the months', { go: 'compare', cls: 'on-silk' })}</div>`)}</div>
        ${ui.sec('Top spends', { label: 'All', go: 'transactions' })}${BY_CATEGORY.filter(c => c.category).slice(0, 4).map(c => ui.row({ tile: ui.cat(c.category), title: c.category, sub: `${c.count} ${c.count === 1 ? 'payment' : 'payments'} · ${Math.round(c.share * 100)}% of December`, end: insightsR(c.amount), go: c.category === 'Food' ? 'category-breakdown' : 'transactions' })).join('')}
        ${ui.sec('Look closer')}<div class="two mt8">${insightsDoors().slice(1).map(([go, icon, title, sub]) => `<button class="door" data-go="${go}">${ui.icon(icon)}<span><b>${title}</b><span class="s">${sub}</span></span></button>`).join('')}</div>` },
    { name: 'Ledger', note: 'Every category against November in one table, nothing hidden.',
      css: `.ln { display: grid; grid-template-columns: 8px 1fr 70px 56px 44px; gap: 8px; align-items: center; width: 100%; min-height: 44px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln i { width: 8px; height: 20px; background: var(--dye); } .ln > :nth-child(n+3) { text-align: right; } .hd { min-height: 30px; font-size: 13px; color: var(--soft); border-color: var(--ink); } .sum { font-weight: 600; border-bottom: 2px solid var(--ink); } .doors { display: grid; grid-template-columns: 1fr 1fr; column-gap: 20px; } .doors button { min-height: 52px; border-bottom: 1px solid var(--line); display: flex; align-items: center; justify-content: space-between; font-size: 15px; font-weight: 500; }`,
      html: () => `${insightsHead()}<div class="mt8">${insightsSwitch(0)}</div><div class="fx bt mt16" style="align-items:end"><div><p class="s">December, 1–23</p><p class="mt8">${ui.num(SPENT, 'n44', { exact: true })}</p></div><p class="s end">On pace for<br><b class="b" style="color:var(--ink)">${insightsR(SPENT / TODAY * DAYS)}</b></p></div>
        <div class="mt16">${insightsStrip(BY_CATEGORY, 32)}</div>
        <div class="mt16 tn"><div class="ln hd"><span></span><span>Category</span><span>Dec</span><span>Nov</span><span>±</span></div>${insightsCmp().map(c => `<button class="ln" style="${ui.dye(c.category)}" data-go="${c.category === 'Food' ? 'category-breakdown' : 'transactions'}"><i></i><span>${insightsName(c.category)}</span><b class="b">${insightsR(c.amount)}</b><span class="soft">${insightsK(c.then)}</span><span class="soft">${c.amount === c.then ? '0%' : insightsChange(c)}</span></button>`).join('')}<div class="ln sum"><span></span><span>Total</span><span>${insightsR(SPENT)}</span><span>${insightsK(NOVEMBER_SO_FAR)}</span><span>${insightsSign(insightsPct(SPENT, NOVEMBER_SO_FAR))}</span></div></div>
        ${ui.sec('Look closer')}<div class="doors">${insightsDoors().map(([go, , title]) => `<button data-go="${go}">${title}${ui.icon('next', 1)}</button>`).join('')}</div>` },
    { name: 'One at a time', note: 'Swipe through your categories, each filling the screen.', cls: 'fixed',
      css: `${insightsSwipeCss}`,
      html: () => `${insightsHead()}<div class="mt8">${insightsSwitch(0)}</div><div class="x pager">${insightsCmp().filter(c => c.category).slice(0, 5).map(c => `<section style="${ui.dye(c.category)}"><div style="margin:auto 0"><p class="soft">${c.category}, ${Math.round(c.share * 100)}% of ${insightsR(SPENT)}</p><p class="num mt12" style="font-size:72px;color:var(--dye)">${insightsR(c.amount)}</p><p class="p mt12">${c.diff === 0 ? 'The same as November.' : `${insightsR(Math.abs(c.diff))} ${c.diff < 0 ? 'less' : 'more'} than by 23 November.`}</p><div class="mt24">${insightsStrip(BY_CATEGORY.map(x => x === undefined ? x : { ...x }), 56).replace(/<i style="/g, '<i style="opacity:.22;').replace(new RegExp(`opacity:.22;(${ui.dye(c.category).replace(/[()]/g, '\\$&')}flex:${c.amount};)`), '$1')}</div></div>${ui.btn(c.category === 'Food' ? 'Open Food' : `See ${c.count === 1 ? 'the payment' : `${c.count} payments`}`, { kind: 'line', wide: 1, go: c.category === 'Food' ? 'category-breakdown' : 'transactions' })}</section>`).join('')}
        <section><h2 class="say" style="margin-top:28px">Look closer</h2><div class="mt12">${insightsDoorRows(insightsDoors().slice(0, 6))}</div></section></div>${insightsOf(6)}`,
      mount(el) { insightsPager(el); } },
    { name: 'Glimpse cards', note: 'Month in lines, with a two by two grid of small live charts that open their pages.',
      css: `.cat { display: block; width: 100%; padding: 13px 0; border-bottom: 1px solid var(--line); } .cat .mt { margin-top: 10px; } .gl { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; margin-top: 8px; } .gl button { display: flex; flex-direction: column; min-width: 0; padding: 14px; text-align: left; border-radius: var(--r-card); background: var(--raised); } .gl .num { margin-top: 12px; } .gl .s { margin-top: 4px; } .gl .ch { display: block; height: 76px; margin-top: 14px; }`,
      html: () => `${insightsHead()}<div class="mt8">${insightsSwitch(0)}</div><p class="soft mt24">Spent in December</p><p class="num n60 mt8" data-total></p><div data-says class="fx bt soft" style="font-size:15px;min-height:44px"></div>${ui.wave({ h: 108 })}<div data-axis class="bleed s tn" style="position:relative;height:20px"></div>
        ${ui.sec('Look closer')}${insightsGlimpses()}
        ${ui.sec('Where it went', { label: 'Compare', go: 'compare' })}${insightsCmp().slice(0, 6).map(c => `<button class="cat" data-go="${c.category ? 'category-breakdown' : 'transactions'}"><span class="fx bt g12"><b class="b f1">${insightsName(c.category)}</b><span class="s tn">${c.amount === c.then ? 'same as Nov' : `${insightsChange(c)} on Nov`}</span><b class="b tn" style="min-width:72px;text-align:right">${insightsR(c.amount)}</b></span>${ui.meter(c.amount / BY_CATEGORY[0].amount, c.category)}</button>`).join('')}
        <div class="mt8">${ui.btn('All payments', { wide: 1, go: 'transactions' })}</div>${ui.sec('Also')}${insightsDoorRows(insightsDoors().filter(d => ['patterns', 'year', 'milestones'].includes(d[0])))}`,
      mount(el) { monthWave(el); el.querySelector('[data-says] span').textContent = `${insightsR(insightsLess())} less than 1–23 November`; } },
  ],
});

/* ================= Insights: received ================= */
screen('insights-received', {
  title: 'Insights, received', group: 'Insights', tab: 'Insights', from: 'insights',
  alts: [
    { name: 'Sources', note: 'What came in, who sent it, and how much of it is left.',
      html: () => `${insightsHead()}<div class="mt8">${insightsSwitch(1)}</div><p class="soft mt24">Received in December</p><p class="num n60 mt8">${insightsR(RECEIVED)}</p><p class="p mt8">${insightsR(RECEIVED - insightsNovIn)} more than 1–23 November</p>
        ${ui.sec('Where it came from')}${insightsIn().map(s => `<button style="display:block;width:100%;padding:14px 0;border-bottom:1px solid var(--line)" data-go="${s.rows.length === 1 ? 'txn-received' : 'transactions'}"><span class="fx bt g12"><b class="b f1">${s.name}</b><b class="b tn">${insightsR(s.amount)}</b></span><span class="s" style="display:block;margin:2px 0 10px">${insightsInSub(s)}</span>${ui.meter(s.amount / RECEIVED)}</button>`).join('')}
        ${ui.sec('Left over')}${ui.fact('Came in', insightsR(RECEIVED))}${ui.fact('Spent', insightsR(SPENT), { go: 'insights' })}${ui.fact('Still with you', insightsR(RECEIVED - SPENT))}
        <div class="mt24">${ui.btn('Who pays you salary', { wide: 1, open: 'income-sheet' })}</div>` },
    { name: 'What stayed', note: 'Leads with what you kept, on colour.',
      html: () => `${insightsHead()}<div class="mt8">${insightsSwitch(1)}</div><div class="mt16">${insightsSilk('~Subscriptions', `<p class="b">Still with you</p><p class="num n60" style="margin-top:88px">${insightsR(RECEIVED - SPENT)}</p><p class="mt12" style="font-size:15px">You kept ${Math.round((RECEIVED - SPENT) / RECEIVED * 100)}% of the ${insightsR(RECEIVED)} that came in this December.</p>`)}</div>
        ${ui.sec('Came in', insightsR(RECEIVED))}${insightsIn().map(s => ui.row({ tile: ui.tile(s.rows[0]), title: s.name, sub: insightsInSub(s), end: '+' + insightsR(s.amount), go: 'txn-received' })).join('')}
        ${ui.sec('Went out', { label: 'By category', go: 'insights' })}<div class="mt8">${insightsStrip(BY_CATEGORY)}</div>${ui.fact('Spent', insightsR(SPENT))}${ui.fact('Save more', `${insightsR(insightsKeep())} a month`, { go: 'save-more' })}` },
    { name: 'Two sides', note: 'Money in and money out as one balanced account.',
      css: `.ln { display: grid; grid-template-columns: 1fr 86px 48px; gap: 8px; align-items: center; width: 100%; min-height: 44px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln > :nth-child(n+2) { text-align: right; } .hd { min-height: 30px; font-size: 13px; color: var(--soft); border-color: var(--ink); margin-top: 24px; } .sum { font-weight: 600; border-bottom: 2px solid var(--ink); }`,
      html: () => `${insightsHead()}<div class="mt8">${insightsSwitch(1)}</div>
        <div class="tn mt16">${[['In', RECEIVED, 'var(--ink)'], ['Out', SPENT, 'var(--faint)']].map(([n, v, c]) => `<div class="fx g12" style="min-height:34px"><span class="s" style="width:26px">${n}</span><span class="f1"><i style="display:block;height:22px;width:${v / RECEIVED * 100}%;background:${c}"></i></span><b class="b" style="width:76px;text-align:right">${insightsR(v)}</b></div>`).join('')}
        <div class="ln hd"><span>Money in</span><span>Dec</span><span>Share</span></div>${insightsIn().map(s => `<button class="ln" data-go="txn-received"><span>${s.name}</span><b class="b">${insightsR(s.amount)}</b><span class="soft">${Math.round(s.amount / RECEIVED * 100)}%</span></button>`).join('')}<div class="ln sum"><span>Total in</span><span>${insightsR(RECEIVED)}</span><span></span></div>
        <div class="ln hd"><span>Money out</span><span>Dec</span><span>Share</span></div>${BY_CATEGORY.slice(0, 5).map(c => `<button class="ln" data-go="transactions"><span>${insightsName(c.category)}</span><b class="b">${insightsR(c.amount)}</b><span class="soft">${Math.round(c.amount / RECEIVED * 100)}%</span></button>`).join('')}<button class="ln" data-go="insights"><span>${BY_CATEGORY.length - 5} more categories</span><b class="b">${insightsR(insightsSum(BY_CATEGORY.slice(5), c => c.amount))}</b><span class="soft">${Math.round(insightsSum(BY_CATEGORY.slice(5), c => c.amount) / RECEIVED * 100)}%</span></button>
        <div class="ln sum"><span>Left over</span><span>${insightsR(RECEIVED - SPENT)}</span><span>${Math.round((RECEIVED - SPENT) / RECEIVED * 100)}%</span></div></div>` },
    { name: 'One jar', note: 'One tall column: what you spent and what is left of this month’s money.', cls: 'fixed',
      css: `.jar { flex: 1; min-height: 0; display: flex; flex-direction: column; gap: 3px; margin-top: 20px; } .jar > button { display: flex; flex-direction: column; justify-content: center; align-items: start; padding: 0 20px; border-radius: var(--r-card); }`,
      html: () => `${insightsHead()}<div class="mt8">${insightsSwitch(1)}</div><p class="soft mt16 mid">${insightsR(RECEIVED)} came in this December</p>
        <div class="jar"><button style="flex:${RECEIVED - SPENT};background:var(--raised)" data-go="save-more"><span class="soft">Still with you</span><span class="num n60 mt8">${insightsR(RECEIVED - SPENT)}</span></button><button style="flex:${SPENT};background:var(--ink);color:var(--page)" data-go="insights"><span>Spent</span><span class="num n60 mt8">${insightsR(SPENT)}</span></button></div>
        <div class="fx mt12">${insightsIn().map(s => `<button class="f1" style="min-height:52px" data-go="txn-received"><span class="s">${s.name}</span><br><b class="b tn">${insightsR(s.amount)}</b></button>`).join('')}</div>` },
  ],
});

/* ================= One category: Food ================= */
const insightsFoodThen = () => `${insightsSign(insightsPct(spentOn('Food'), insightsNov.Food))} vs 1–23 November`;
screen('category-breakdown', {
  title: 'Food', group: 'Insights', from: 'insights',
  alts: [
    { name: 'Places first', note: 'The total, the four places it went, then every payment.',
      html: () => `${ui.top('Food')}<p class="soft mt16">Spent in December</p><p class="num n60 mt8">${insightsR(spentOn('Food'))}</p><p class="p mt8">${insightsFoodThen()}</p>
        <button class="mt16" style="display:block;width:100%;padding:16px 0;border-block:1px solid var(--line);${ui.dye('Food')}" data-go="budget-detail"><span class="fx bt g12"><b class="b">Food budget</b><span class="s tn">${insightsR(insightsBudget() - spentOn('Food'))} left of ${insightsR(insightsBudget())}</span></span><span style="display:block;margin-top:12px">${ui.meter(spentOn('Food') / insightsBudget(), 'Food')}</span></button>
        ${ui.sec('Places', `${insightsPlaces().length}`)}${insightsPlaces().map(p => ui.row({ tile: ui.tile(p), title: p.name, sub: `${p.count} payments · about ${insightsR(p.amount / p.count)}`, end: insightsR(p.amount), go: 'transactions' })).join('')}
        ${ui.sec('Payments', { label: `All ${insightsFood().length}`, go: 'transactions' })}${insightsFoodPays().slice(0, 6).map(insightsDayPays).join('')}` },
    { name: 'Budget on colour', note: 'What is left to eat on leads, then places side by side.',
      css: `.pl { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; } .pl button { background: var(--raised); border-radius: var(--r-card); padding: 16px; min-width: 0; }`,
      html: () => `${ui.top('Food')}<div class="mt12">${insightsSilk('Food', `<p class="b">Left in your Food budget</p><p class="num n60" style="margin-top:64px">${insightsR(insightsBudget() - spentOn('Food'))}</p><p class="mt12" style="font-size:15px">${insightsR((insightsBudget() - spentOn('Food')) / (DAYS - TODAY))} a day for the last ${DAYS - TODAY} days of December.</p><div class="mt16">${ui.meter(spentOn('Food') / insightsBudget())}</div><p class="fx bt tn mt8" style="font-size:13px"><span>${insightsR(spentOn('Food'))} spent</span><span>${insightsR(insightsBudget())}</span></p><div class="mt16">${ui.btn('Open the budget', { go: 'budget-detail' })}</div>`)}</div>
        ${ui.sec('Places', insightsFoodThen().split(' vs')[0] + ' on Nov')}<div class="pl mt8">${insightsPlaces().map(p => `<button data-go="transactions">${ui.tile(p)}<span class="num n24 mt12" style="display:block">${insightsR(p.amount)}</span><span class="s">${p.name} · ${p.count}</span></button>`).join('')}</div>
        ${ui.sec('Latest', { label: `All ${insightsFood().length}`, go: 'transactions' })}${insightsFoodPays().slice(0, 4).map(insightsDayPays).join('')}` },
    { name: 'Food account', note: 'Day by day, place by place and every payment on one page.',
      css: `.ln { display: grid; grid-template-columns: 52px 1fr 62px 64px; gap: 8px; align-items: center; width: 100%; min-height: 44px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln > :last-child { text-align: right; } .hd { min-height: 30px; font-size: 13px; color: var(--soft); border-color: var(--ink); margin-top: 24px; } .pl { display: grid; grid-template-columns: 1fr 34px 90px 72px; gap: 8px; align-items: center; width: 100%; min-height: 44px; border-bottom: 1px solid var(--line); font-size: 15px; } .pl > :last-child { text-align: right; }`,
      html: () => `${ui.top('Food')}<div class="fx bt mt16" style="align-items:end"><div><p class="s">December</p><p class="mt8">${ui.num(spentOn('Food'), 'n44', { exact: true })}</p></div><button class="s end" data-go="budget-detail" style="min-height:44px">Budget ${insightsR(insightsBudget())}<br><b class="b" style="color:var(--ink);text-decoration:underline">${Math.round(spentOn('Food') / insightsBudget() * 100)}% used</b></button></div>
        <div class="mt24" style="display:flex;gap:2px;align-items:end;height:90px;${ui.dye('Food')}" role="img" aria-label="Food spending by day">${Array.from({ length: TODAY }, (_, i) => insightsFoodDay(i + 1)).map((v, _, all) => `<i style="flex:1;height:${Math.max(1, v / Math.max(...all) * 100)}%;background:${v ? 'var(--dye)' : 'var(--faint)'}"></i>`).join('')}</div>
        <p class="fx bt s tn mt8"><span>1 Dec</span><span>Most: ${insightsR(Math.max(...Array.from({ length: TODAY }, (_, i) => insightsFoodDay(i + 1))))} on 12 Dec</span><span>23</span></p>
        <div class="tn"><div class="pl hd" style="min-height:30px;font-size:13px;color:var(--soft);margin-top:20px;border-color:var(--ink)"><span>Place</span><span>No.</span><span></span><span>Spent</span></div>${insightsPlaces().map(p => `<button class="pl" data-go="transactions" style="${ui.dye('Food')}"><span>${p.name}</span><span class="soft">${p.count}</span>${ui.meter(p.amount / insightsPlaces()[0].amount, 'Food')}<b class="b">${insightsR(p.amount)}</b></button>`).join('')}
        <div class="ln hd"><span>Date</span><span>Place</span><span>Time</span><span>Amount</span></div>${insightsFoodPays().map(p => `<button class="ln" data-go="txn"><span class="soft">${p.day} Dec</span><span>${p.name}</span><span class="s">${p.time.replace(' ', ' ')}</span><b class="b">${insightsR(p.amount)}</b></button>`).join('')}</div>` },
    { name: 'Three pages', note: 'A huge total; swipe for places, days and payments.', cls: 'fixed',
      css: `${insightsSwipeCss} .month button { height: 52px; }`,
      html: () => `${ui.top('Food')}<div class="x pager">
        <section><div style="margin:auto 0;text-align:center;${ui.dye('Food')}"><p class="soft">Food in December</p><p class="num mt12" style="font-size:84px;color:var(--dye)">${insightsR(spentOn('Food'))}</p><p class="p mt12">${insightsFoodThen()}</p><p class="p">${insightsFood().length} payments at ${insightsPlaces().length} places</p></div>${ui.btn(`${insightsR(insightsBudget() - spentOn('Food'))} left in budget`, { wide: 1, go: 'budget-detail' })}</section>
        <section><h2 class="say" style="margin-top:24px">Where you ate</h2><div style="margin:auto 0">${insightsPlaces().map(p => `<button style="display:block;width:100%;padding:16px 0;border-bottom:1px solid var(--line);${ui.dye('Food')}" data-go="transactions"><span class="fx g12">${ui.tile(p)}<b class="b f1">${p.name}<br><span class="s">${p.count} payments</span></b><span class="num n32">${insightsR(p.amount)}</span></span></button>`).join('')}</div></section>
        <section><h2 class="say" style="margin-top:24px">Which days</h2><div style="margin:auto 0;${ui.dye('Food')}" class="tn"><div style="display:grid;grid-template-columns:repeat(7,1fr);gap:4px;text-align:center">${DAY_NAMES.map(d => `<span class="s">${d}</span>`).join('')}<i></i>${Array.from({ length: TODAY }, (_, i) => { const v = insightsFoodDay(i + 1); return `<div style="height:54px;border-radius:8px;padding-top:6px;background:color-mix(in srgb, var(--dye) ${v ? Math.round(12 + v / 1e5 * 18) : 0}%, var(--page));border:1px solid var(--line)"><span style="font-size:13px">${i + 1}</span><br><span style="font-size:12px" class="soft">${v ? insightsK(v) : ''}</span></div>`; }).join('')}</div></div></section>
        <section><h2 class="say" style="margin-top:24px">Latest</h2><div class="mt12">${insightsFoodPays().slice(0, 6).map(insightsDayPays).join('')}</div><div class="grow">${ui.btn(`All ${insightsFood().length} payments`, { wide: 1, go: 'transactions' })}</div></section></div>${insightsOf(4)}`,
      mount(el) { insightsPager(el); } },
  ],
});

/* ================= Compare ================= */
const insightsPeriod = () => `<button class="chip" data-open="compare-period">Month so far ${ui.icon('down', 1)}</button>`;
/** A slope from November to December for the biggest categories; rent does not move, so it is left out. */
const insightsSlope = (on) => {
  const list = insightsCmp().filter(c => ['Groceries', 'Food', 'Shopping', 'Transport', 'Health'].includes(c.category)), top = 950000, y = v => 318 - v / top * 300;
  const place = key => { let last = 0; return Object.fromEntries(list.slice().sort((a, b) => b[key] - a[key]).map(c => { last = Math.max(y(c[key]), last + 20); return [c.category, last]; })); };
  const a = place('then'), b = place('amount');
  return `<svg viewBox="0 0 350 340" style="width:100%;display:block;font-size:13px" class="tn" role="img" aria-label="November against December by category">${list.map(c => `<g data-line="${c.category}" style="${ui.dye(c.category)}opacity:${!on || on === c.category ? 1 : .18}"><line x1="78" y1="${y(c.then)}" x2="246" y2="${y(c.amount)}" stroke="var(--dye)" stroke-width="3" stroke-linecap="round"/><text x="68" y="${a[c.category] + 4}" text-anchor="end" fill="var(--ink)">${insightsR(c.then)}</text><text x="258" y="${b[c.category] + 4}" fill="var(--ink)">${insightsR(c.amount)}</text></g>`).join('')}<text x="78" y="338" text-anchor="middle" fill="var(--soft)">November</text><text x="246" y="338" text-anchor="middle" fill="var(--soft)">December</text></svg>`;
};
screen('compare', {
  title: 'Compare', group: 'Insights', from: 'insights',
  alts: [
    { name: 'Paired bars', note: 'Two totals, then this month and last drawn together per category.',
      css: `.pair { display: block; width: 100%; padding: 14px 0; border-bottom: 1px solid var(--line); } .br { display: grid; grid-template-columns: 30px 1fr 68px; gap: 8px; align-items: center; margin-top: 6px; font-size: 13px; color: var(--soft); } .br i { display: block; height: 8px; border-radius: 4px; background: var(--faint); } .br b { font-weight: 500; text-align: right; }`,
      html: () => `${ui.top('Compare')}<div class="mt12">${insightsPeriod()}</div><div class="fx mt24 g16">${[['1–23 Dec', SPENT], ['1–23 Nov', NOVEMBER_SO_FAR]].map(([n, v], i) => `<div class="f1"><p class="s">${n}</p><p class="num n32 mt8" style="${i ? 'color:var(--soft)' : ''}">${insightsR(v)}</p></div>`).join('')}</div><p class="p mt12">${insightsR(insightsLess())} less this month.</p>
        ${ui.sec('By category')}${insightsCmp().filter(c => c.category).slice(0, 7).map(c => `<button class="pair tn" style="${ui.dye(c.category)}" data-go="${c.category === 'Food' ? 'category-breakdown' : 'transactions'}"><span class="fx bt"><b class="b">${c.category}</b><span class="s">${insightsChange(c)}</span></span>${[['Dec', c.amount, 'var(--dye)'], ['Nov', c.then, 'var(--faint)']].map(([n, v, col]) => `<span class="br"><span>${n}</span><span><i style="width:${v / 14e5 * 100}%;background:${col}"></i></span><b style="color:var(--ink)">${insightsR(v)}</b></span>`).join('')}</button>`).join('')}` },
    { name: 'What moved', note: 'The difference first, then what went down and what went up.',
      html: () => { const row = c => ui.row({ tile: ui.cat(c.category), title: insightsName(c.category), sub: `${insightsR(c.amount)} now · ${insightsR(c.then)} before`, end: (c.diff < 0 ? '−' : '+') + insightsR(Math.abs(c.diff)), go: c.category === 'Food' ? 'category-breakdown' : 'transactions' }); const all = insightsCmp().filter(c => c.category), down = all.filter(c => c.diff < 0).sort((a, b) => a.diff - b.diff), up = all.filter(c => c.diff > 0).sort((a, b) => b.diff - a.diff); return `${ui.top('Compare')}<div class="mt12">${insightsSilk('~Shopping', `<p class="b">1–23 Dec against 1–23 Nov</p><p class="num n60" style="margin-top:48px">${insightsR(insightsLess())}</p><p class="say m mt8">less spent, down ${Math.abs(insightsPct(SPENT, NOVEMBER_SO_FAR))}%</p><div class="mt16">${ui.btn('Change the periods', { open: 'compare-period' })}</div>`)}</div>
        ${ui.sec('Went down')}${down.map(row).join('')}${ui.sec('Went up')}${up.map(row).join('')}`; } },
    { name: 'Side by side', note: 'A table with both periods and the difference in rupees.',
      css: `.ln { display: grid; grid-template-columns: 1fr 66px 66px 70px; gap: 6px; align-items: center; width: 100%; min-height: 46px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln > :nth-child(n+2) { text-align: right; } .ln span:first-child { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; } .hd { min-height: 32px; font-size: 13px; color: var(--soft); border-color: var(--ink); } .sum { font-weight: 600; border-bottom: 2px solid var(--ink); }`,
      html: () => `${ui.top('Compare')}<div class="x mt12">${insightsPeriod()}${['All categories', 'People and shops', 'All banks', 'UPI and cards'].map(t => `<button class="chip" data-open="filter-sheet">${t} ${ui.icon('down', 1)}</button>`).join('')}</div>
        <div class="tn mt16"><div class="ln hd"><span>Category</span><span>Dec</span><span>Nov</span><span>Change</span></div>${insightsCmp().map(c => `<button class="ln" data-go="transactions"><span>${insightsName(c.category)}</span><b class="b">${insightsR(c.amount).slice(1)}</b><span class="soft">${insightsR(c.then).slice(1)}</span><span>${c.diff ? (c.diff < 0 ? '−' : '+') + insightsR(Math.abs(c.diff)).slice(1) : '0'}</span></button>`).join('')}<div class="ln sum"><span>Total</span><span>${insightsR(SPENT).slice(1)}</span><span>${insightsR(NOVEMBER_SO_FAR).slice(1)}</span><span>−${insightsR(insightsLess()).slice(1)}</span></div></div>
        <p class="s mt8">All amounts in rupees. ${insightsR(165000)} is not sorted yet.</p><div class="mt16">${ui.btn('Sort those payments', { wide: 1, go: 'transactions' })}</div>` },
    { name: 'Slopes', note: 'Lines falling or rising between the two months; tap one to follow it.', cls: 'fixed',
      css: `padding: 54px 20px 30px;`,
      html: () => `${ui.top('Compare', { actions: ui.ib('calendar', 'Choose the periods', { open: 'compare-period' }) })}<p class="num n60 mt12" data-big>−${insightsR(insightsLess())}</p><p class="p mt8" data-line-says>All spending, against 1–23 November</p><div style="margin:auto 0">${insightsSlope()}</div>
        <div class="chips">${['All', 'Groceries', 'Food', 'Shopping', 'Transport', 'Health'].map((n, i) => ui.chip(n, { on: !i, one: 'slope', dye: i ? n : undefined })).join('')}</div>`,
      mount(el) { const chips = el.querySelectorAll('.chips .chip'); chips.forEach(b => b.addEventListener('click', () => { const name = b.textContent.trim(), c = insightsCmp().find(x => x.category === name); el.querySelectorAll('[data-line]').forEach(g => { g.style.opacity = !c || g.dataset.line === name ? 1 : .18; }); el.querySelector('[data-big]').textContent = c ? (c.diff < 0 ? '−' : '+') + insightsR(Math.abs(c.diff)) : '−' + insightsR(insightsLess()); el.querySelector('[data-line-says]').textContent = c ? `${name}, against 1–23 November` : 'All spending, against 1–23 November'; })); } },
    { name: 'Running total', note: 'This month’s total climbing over last month’s; run a finger along to compare any day.',
      css: `.curve .lim { display: none; } .curve .was { fill: none; stroke: var(--soft); stroke-width: 1.5px; stroke-dasharray: 3 4; vector-effect: non-scaling-stroke; } .nm { position: absolute; right: 0; font-size: 13px; pointer-events: none; } .ring { position: absolute; width: 4px; height: 14px; border-radius: 2px; background: var(--soft); translate: -50% -50%; } .pair { display: block; width: 100%; padding: 14px 0; border-bottom: 1px solid var(--line); } .br { display: grid; grid-template-columns: 30px 1fr 68px; gap: 8px; align-items: center; margin-top: 6px; font-size: 13px; color: var(--soft); } .br i { display: block; height: 12px; border-radius: 6px; } .br b { font-weight: 500; text-align: right; }`,
      html: () => `${ui.top('Compare')}<div class="mt12">${insightsPeriod()}</div><div class="fx mt24 g16 tn"><div class="f1"><p class="s" data-dl>1–23 Dec</p><p class="num n32 mt8" data-d>${insightsR(SPENT)}</p></div><div class="f1"><p class="s" data-nl>1–23 Nov</p><p class="num n32 mt8" style="color:var(--soft)" data-n>${insightsR(NOVEMBER_SO_FAR)}</p></div></div><p class="p mt12" data-says aria-live="polite">${insightsR(insightsLess())} less this month.</p>
        <div class="mt16">${ui.curve(insightsDecRun().map((v, i) => ({ label: `${i + 1} Dec`, value: Math.round(v / 100) * 100 })), { h: 190, limit: { value: NOVEMBER_SO_FAR, label: '' }, ticks: [[0, '1'], [7, '8'], [14, '15'], [22, '23']], label: 'December spending so far, day by day, against November' })}</div>
        ${ui.sec('By category')}${insightsCmp().filter(c => c.category).slice(0, 7).map(c => `<button class="pair tn" style="${ui.dye(c.category)}" data-go="${c.category === 'Food' ? 'category-breakdown' : 'transactions'}"><span class="fx bt"><b class="b">${c.category}</b><span class="s">${insightsChange(c)}</span></span>${[['Dec', c.amount, 'var(--dye)'], ['Nov', c.then, 'var(--faint)']].map(([n, v, col]) => `<span class="br"><span>${n}</span><span><i style="width:${v / 14e5 * 100}%;background:${col}"></i></span><b style="color:var(--ink)">${insightsR(v)}</b></span>`).join('')}</button>`).join('')}`,
      mount(el) {
        const dec = insightsDecRun(), nov = insightsRun(insightsNovDays()), top = NOVEMBER_SO_FAR * 1.06, x = i => i / (TODAY - 1) * 100, y = v => 100 - v / top * 100, $ = s => el.querySelector(s);
        $('.curve svg').insertAdjacentHTML('beforeend', `<path class="was" d="${smoothLine(nov.map((v, i) => [x(i), y(v)]))}"/>`);
        $('.curve .plot').insertAdjacentHTML('beforeend', `<span class="nm soft" style="top:calc(${y(nov.at(-1))}% - 20px)">November</span><span class="nm b" style="top:calc(${y(dec.at(-1))}% + 26px)">December</span><i class="ring" hidden></i>`);
        el.addEventListener('point', e => {
          const i = e.detail, less = nov[i] - dec[i], ring = $('.ring');
          ring.hidden = false; ring.style.left = x(i) + '%'; ring.style.top = y(nov[i]) + '%';
          $('[data-dl]').textContent = i ? `1–${i + 1} Dec` : '1 Dec'; $('[data-nl]').textContent = i ? `1–${i + 1} Nov` : '1 Nov';
          $('[data-d]').innerHTML = insightsR(dec[i]); $('[data-n]').innerHTML = insightsR(nov[i]);
          $('[data-says]').innerHTML = `${insightsR(Math.abs(less))} ${less < 0 ? 'more' : 'less'} this month${i < TODAY - 1 ? ` by the ${i + 1}${[, 'st', 'nd', 'rd'][(i + 1) % 10 > 3 || Math.floor((i + 1) / 10) === 1 ? 0 : (i + 1) % 10] || 'th'}` : ''}.`;
        });
      } },
  ],
});

/* ================= Compare: choose the periods ================= */
const insightsChoices = () => [
  { name: 'Month so far', sub: '1–23 Dec against 1–23 Nov', val: NOVEMBER_SO_FAR },
  { name: 'Full month', sub: 'So far against all of November', val: MONTHS[4][1] },
  { name: '3-month average', sub: 'Same days, September to November', pro: 1 },
  { name: '6-month average', sub: 'Same days, June to November', pro: 1 },
  { name: 'Same month last year', sub: '1–23 December 2025', pro: 1 },
  { name: 'Custom', sub: 'Pick the dates', pro: 1 },
];
const insightsUse = c => (c.pro ? { go: 'paywall' } : { close: 1, say: `Comparing ${c.name.toLowerCase()}` });
sheet('compare-period', {
  title: 'Compare with', group: 'Insights', over: 'compare',
  alts: [
    { name: 'Plain list', note: 'Six choices, one tap picks and closes.',
      html: () => insightsChoices().map((c, i) => `<button class="fx g12" style="width:100%;min-height:62px;border-bottom:1px solid var(--line)"${ui.to(insightsUse(c))}><span class="f1"><b class="b">${c.name}</b><br><span class="s">${c.sub}</span></span>${c.pro ? '<span class="s">Premium</span>' : i ? '' : ui.icon('check')}</button>`).join('') },
    { name: 'Two cards', note: 'Shows both sides as cards, so you see what you are setting against what.',
      css: `.side { border-radius: var(--r-card); padding: 16px; border: 1px solid var(--line); }`,
      html: () => `<div class="side" style="background:var(--ink);color:var(--page)"><p style="font-size:13px">This side</p><p class="say m mt8">1–23 December</p></div><p class="s mid" style="margin:8px 0">against</p><div class="side"><p class="s">That side</p><p class="say m mt8" data-side>1–23 November</p></div>
        <div class="chips mt16">${insightsChoices().map((c, i) => `<button class="chip" ${c.pro ? 'data-go="paywall"' : `aria-pressed="${!i}" data-one="cmp" data-text="${i ? 'All of November' : '1–23 November'}"`}>${c.name}${c.pro ? ' ' + ui.icon('lock', 1) : ''}</button>`).join('')}</div><p class="s mt12">Averages, last year and your own dates are on Premium.</p><div class="mt16">${ui.btn('Compare', { kind: 'full', wide: 1, close: 1, say: 'Comparison updated' })}</div>`,
      mount(el) { el.querySelectorAll('[data-text]').forEach(b => b.addEventListener('click', () => { el.querySelector('[data-side]').textContent = b.dataset.text; })); } },
    { name: 'With totals', note: 'Each choice carries its total, so you can pick by the number.',
      css: `.ln { display: grid; grid-template-columns: 1fr auto; gap: 12px; align-items: center; width: 100%; min-height: 58px; border-bottom: 1px solid var(--line); text-align: left; } .hd { min-height: 30px; font-size: 13px; color: var(--soft); border-color: var(--ink); }`,
      html: () => `<div class="ln hd"><span>Against</span><span>They spent</span></div>${insightsChoices().map(c => `<button class="ln"${ui.to(insightsUse(c))}><span><b class="b">${c.name}</b><br><span class="s">${c.sub}</span></span><span class="end tn">${c.pro ? `<span class="s">Premium</span>` : `<b class="b">${insightsR(c.val)}</b><br><span class="s">${insightsSign(insightsPct(SPENT, c.val))}</span>`}</span></button>`).join('')}<p class="s mt12">This side is December so far, ${insightsR(SPENT)}.</p>` },
    { name: 'Flip through', note: 'One choice at a time, large, with arrows.',
      css: `.big { min-height: 190px; display: flex; flex-direction: column; justify-content: center; text-align: center; }`,
      html: () => `<div class="fx g8">${ui.ib('back', 'Previous choice', { cls: 'prev' })}<div class="big f1"><p class="say" data-n></p><p class="p mt12" data-s></p><p class="s mt8" data-p></p></div>${ui.ib('next', 'Next choice', { cls: 'nxt' })}</div><p class="s mid" data-c></p><div class="mt16"><button class="btn full w" data-use></button></div>`,
      mount(el, { close, go, say }) { let i = 0; const list = insightsChoices(); const paint = () => { const c = list[i]; el.querySelector('[data-n]').textContent = c.name; el.querySelector('[data-s]').textContent = c.sub; el.querySelector('[data-p]').innerHTML = c.pro ? 'On Premium' : `Spent then: ${insightsR(c.val)}`; el.querySelector('[data-c]').textContent = `${i + 1} of ${list.length}`; el.querySelector('[data-use]').textContent = c.pro ? 'See Premium' : 'Compare this'; }; el.querySelector('.prev').onclick = () => { i = (i + 5) % 6; paint(); }; el.querySelector('.nxt').onclick = () => { i = (i + 1) % 6; paint(); }; el.querySelector('[data-use]').onclick = () => { if (list[i].pro) return go('paywall'); close(); say('Comparison updated'); }; paint(); } },
  ],
});

/* ================= Save more ================= */
screen('save-more', {
  title: 'Save more', group: 'Insights', from: 'insights',
  alts: [
    { name: 'Four changes', note: 'What you could keep, then each change with the facts behind it.',
      html: () => `${ui.top('Save more')}<p class="soft mt16">You could keep</p><p class="num n60 mt8">${insightsR(insightsKeep())}</p><p class="p mt8">a month, from ${insightsTips().length} small changes. You kept ${insightsRate()}% of November’s income and could reach ${insightsReach()}%.</p>
        <div class="mt24">${insightsTips().map(t => `<div data-tip style="padding:18px 0;border-top:1px solid var(--line);${ui.dye(t.cat)}"><div class="fx bt g12" style="align-items:start"><h2 class="f1">${t.title}</h2><b class="b tn" style="color:var(--dye)">${insightsR(t.keep)}</b></div><p class="p mt8">${t.why}</p><div class="fx g16 mt8">${ui.btn('See payments', { kind: 'text', go: 'transactions', small: 1 })}<button class="btn text sm soft" data-drop>Not for me</button></div></div>`).join('')}</div>`,
      mount(el, { say }) { el.querySelectorAll('[data-drop]').forEach(b => b.onclick = () => { const t = b.closest('[data-tip]'); t.hidden = true; say('Tip removed', { label: 'Undo', run() { t.hidden = false; } }); }); } },
    { name: 'Biggest first', note: 'The largest saving fills a coloured card; the rest stay quiet.',
      html: () => { const [first, ...rest] = insightsTips().sort((a, b) => b.keep - a.keep); return `${ui.top('Save more')}<div class="mt12">${insightsSilk(first.cat, `<p class="b">Biggest saving</p><p class="num n60" style="margin-top:56px">${insightsR(first.keep)}</p><h2 class="say m mt12">${first.title}</h2><p class="mt8" style="font-size:15px">${first.why}</p><div class="fx g8 mt16">${ui.btn('See the orders', { go: 'transactions', small: 1 })}${ui.btn('Set a budget', { go: 'budget-new', small: 1 })}</div>`)}</div>
        ${ui.sec('Also worth it', `${insightsR(insightsSum(rest, t => t.keep))} a month`)}${rest.map(t => `<button class="fx g12" style="width:100%;padding:14px 0;border-bottom:1px solid var(--line)" data-go="${t.id === 'sub' ? 'recurring' : 'transactions'}">${ui.cat(t.cat)}<span class="f1"><b class="b">${t.title}</b><br><span class="s">${t.why}</span></span><b class="b tn">${insightsR(t.keep)}</b></button>`).join('')}
        <p class="p mt24">All four together take you from keeping ${insightsRate()}% of your income to ${insightsReach()}%.</p>`; } },
    { name: 'Add it up', note: 'Tick the changes you will make and watch the total.',
      css: `.ln { display: grid; grid-template-columns: 26px 1fr 66px 72px; gap: 10px; align-items: center; padding: 12px 0; border-bottom: 1px solid var(--line); font-size: 15px; } .ln > :nth-child(n+3) { text-align: right; } .hd { padding: 0 0 8px; font-size: 13px; color: var(--soft); border-color: var(--ink); }`,
      html: () => `${ui.top('Save more')}<div class="fx bt mt16" style="align-items:end"><div><p class="s">Ticked, a month</p><p class="num n44 mt8" data-sum>${insightsR(insightsKeep())}</p></div><p class="s end">A year<br><b class="b" style="color:var(--ink)" data-year>${insightsR(insightsKeep() * 12)}</b></p></div>
        <div class="tn mt24"><div class="ln hd"><span></span><span>Change</span><span>Month</span><span>Year</span></div>${insightsTips().map(t => `<div class="ln">${ui.check(true, t.title, {})}<button class="f1" style="min-height:44px;text-align:left" data-go="transactions"><b class="b">${t.title}</b></button><b class="b" data-keep="${t.keep}">${insightsR(t.keep)}</b><span class="soft">${insightsR(t.keep * 12)}</span></div>`).join('')}</div>
        <p class="p mt16" data-rate>You would keep ${insightsReach()}% of your income, up from ${insightsRate()}%.</p><p class="s mt8">Worked out from December’s payments on this phone.</p><div class="mt24">${ui.btn('Set budgets for these', { kind: 'full', wide: 1, go: 'budgets' })}</div>`,
      mount(el) { const paint = () => { const sum = insightsSum([...el.querySelectorAll('.ck')], c => c.getAttribute('aria-checked') === 'true' ? +c.parentElement.querySelector('[data-keep]').dataset.keep : 0); el.querySelector('[data-sum]').innerHTML = insightsR(sum); el.querySelector('[data-year]').innerHTML = insightsR(sum * 12); el.querySelector('[data-rate]').textContent = `You would keep ${Math.round((insightsNovIn - MONTHS[4][1] + sum) / insightsNovIn * 100)}% of your income, up from ${insightsRate()}%.`; }; el.querySelectorAll('.ck').forEach(c => c.addEventListener('click', () => setTimeout(paint, 0))); } },
    { name: 'One idea', note: 'One change on screen; try it or pass, then the next.', cls: 'fixed',
      css: `${insightsSwipeCss}`,
      html: () => `${ui.top('Save more')}<div class="x pager">${insightsTips().map(t => `<section style="${ui.dye(t.cat)}"><div style="margin:auto 0"><p class="soft">${t.cat}</p><h2 class="say xl mt12">${t.title}</h2><p class="num mt36" style="font-size:72px;color:var(--dye)">${insightsR(t.keep)}</p><p class="soft">a month</p><p class="p mt24" style="font-size:17px">${t.why}</p></div>${ui.btn('I’ll try this', { kind: 'full', wide: 1, say: 'Good. Fincy will watch this one', cls: 'try' }).replace('<button', '<button data-next')}<button class="btn text w mt8" data-next>Not for me</button></section>`).join('')}</div>${insightsOf(4)}`,
      mount(el) { insightsPager(el); } },
  ],
});

/* ================= Habits ================= */
/** Weekday by time of day; a cell opens its payments. */
const insightsHeat = (h, { totals } = {}) => `<div class="tn" style="display:grid;grid-template-columns:34px repeat(4,minmax(0,1fr))${totals ? ' 54px' : ''};gap:3px;align-items:center;text-align:center;font-size:12px;${ui.dye('Food')}"><span></span>${insightsBands.map(b => `<span class="soft" style="padding-bottom:4px">${b === 'Afternoon' ? 'Noon' : b}</span>`).join('')}${totals ? '<span class="soft" style="text-align:right">All</span>' : ''}${h.grid.map((row, d) => `<span class="soft" style="text-align:left">${DAY_NAMES[d]}</span>${row.map((v, b) => `<button data-go="transactions" aria-label="${DAY_NAMES[d]} ${insightsBands[b]}" style="height:44px;border-radius:6px;font-size:12px;text-align:center;border:${d === h.top && b === h.band ? '2px solid var(--ink)' : '1px solid var(--line)'};background:color-mix(in srgb, var(--dye) ${v ? Math.round(10 + Math.sqrt(v / h.peak) * 42) : 0}%, var(--page))">${v ? insightsK(v) : ''}</button>`).join('')}${totals ? `<b class="b" style="text-align:right;font-size:13px">${insightsR(h.days[d])}</b>` : ''}`).join('')}${totals ? `<span class="soft" style="text-align:left">All</span>${h.bands.map(v => `<b class="b" style="font-size:13px;padding-top:6px">${insightsK(v)}</b>`).join('')}<b style="text-align:right;font-size:13px;padding-top:6px">${insightsR(h.total)}</b>` : ''}</div>`;
const insightsPeakLine = h => `${insightsLong[DAY_NAMES[h.top]]} ${insightsBands[h.band].toLowerCase()}s`;
const insightsDayCols = h => h.days.map((value, i) => ({ value, label: DAY_NAMES[i] }));
screen('habits', {
  title: 'Your habits', group: 'Insights', from: 'insights',
  alts: [
    { name: 'When grid', note: 'A week by time-of-day grid, then salary and three plain facts.',
      html: () => { const h = insightsHabit(); return `${ui.top('Your habits')}${ui.sec('When you spend', 'December')}<div class="mt12">${insightsHeat(h)}</div><p class="p mt12">Peak: ${insightsPeakLine(h)}. Rent is left out.</p>
        ${ui.sec('After salary day')}<p class="num n44 mt8">${Math.round(h.weeks[0].value / SPENT * 100)}%</p><p class="p mt8">of the spending after your 1 Dec salary went in the first week, rent included.</p><div class="mt16">${insightsCols(h.weeks, { h: 130, on: 0 })}</div>
        ${ui.sec('Also')}${ui.fact(`Lands on ${insightsLong[DAY_NAMES[h.top]]}s`, `${Math.round(h.days[h.top] / h.total * 100)}%`)}${ui.fact('Your typical payment', insightsR(h.median))}${ui.fact('Goes to people, not shops', `${h.people}%`)}
        <div class="mt24">${ui.btn('4 patterns to confirm', { wide: 1, go: 'patterns' })}</div>`; } },
    { name: 'Big day', note: 'Names your most expensive day first, on colour.',
      html: () => { const h = insightsHabit(); return `${ui.top('Your habits')}<div class="mt12">${insightsSilk('~Transport', `<p class="b">Your big day</p><h2 class="say xl" style="margin-top:56px">${insightsLong[DAY_NAMES[h.top]]}, mostly in the ${insightsBands[h.band].toLowerCase()}</h2><p class="mt12" style="font-size:15px">${insightsR(h.days[h.top])} of ${insightsR(h.total)} this December, rent left out.</p>`)}</div>
        ${ui.sec('Through the week')}<div class="mt16">${insightsCols(insightsDayCols(h), { h: 150, on: h.top })}</div>
        ${ui.sec('Through the day')}${insightsBands.map((b, i) => `<button class="fx g12" style="width:100%;min-height:48px" data-go="transactions"><span style="width:84px;font-size:15px">${b}</span><span class="f1">${ui.meter(h.bands[i] / Math.max(...h.bands))}</span><b class="b tn" style="width:74px;text-align:right">${insightsR(h.bands[i])}</b></button>`).join('')}
        ${ui.sec('After salary')}<p class="p">${Math.round(h.weeks[0].value / SPENT * 100)}% went in the first week after 1 Dec.</p><div class="mt16">${ui.ask('~Personal', `<b class="b">4 patterns to confirm</b><p class="p mt8">Fincy noticed rides, chai and orders that repeat.</p><div class="mt16">${ui.btn('Look at them', { kind: 'full', go: 'patterns' })}</div>`)}</div>`; } },
    { name: 'Time table', note: 'The full grid with totals both ways, and every fact in rows.',
      html: () => { const h = insightsHabit(); return `${ui.top('Your habits')}<p class="s mt12">December so far, rent left out. Outlined: your peak.</p><div class="mt12">${insightsHeat(h, { totals: 1 })}</div>
        ${ui.sec('After salary', insightsR(SPENT))}${h.weeks.map(w => `<div class="fx g12 tn" style="min-height:40px;border-bottom:1px solid var(--line);font-size:15px"><span style="width:52px">${w.label}</span><span class="f1">${ui.meter(w.value / h.weeks[0].value)}</span><b class="b" style="width:72px;text-align:right">${insightsR(w.value)}</b><span class="soft" style="width:36px;text-align:right">${Math.round(w.value / SPENT * 100)}%</span></div>`).join('')}
        ${ui.sec('Facts')}${ui.fact('Biggest weekday', insightsLong[DAY_NAMES[h.top]])}${ui.fact('Typical payment', insightsR(h.median))}${ui.fact('To people, not shops', `${h.people}%`)}${ui.fact('Patterns to confirm', '4', { go: 'patterns' })}`; } },
    { name: 'Habit cards', note: 'Each habit gets a screen of its own; swipe.', cls: 'fixed',
      css: `${insightsSwipeCss}`,
      html: () => { const h = insightsHabit(), page = (lead, big, words, foot) => `<section><div style="margin:auto 0"><p class="soft">${lead}</p><p class="num mt12" style="font-size:80px">${big}</p><p class="say m mt16">${words}</p><div class="mt36">${foot}</div></div></section>`; return `${ui.top('Your habits')}<div class="x pager">
        ${page('Weekdays', `${Math.round(h.days[h.top] / h.total * 100)}%`, `of your spending lands on ${insightsLong[DAY_NAMES[h.top]]}s.`, insightsCols(insightsDayCols(h), { h: 150, on: h.top }))}
        ${page('Time of day', insightsR(h.grid[h.top][h.band]), `goes out on ${insightsPeakLine(h)}.`, insightsCols(insightsBands.map((b, i) => ({ label: b === 'Afternoon' ? 'Noon' : b, value: h.bands[i] })), { h: 150, on: h.band }))}
        ${page('After salary day', `${Math.round(h.weeks[0].value / SPENT * 100)}%`, 'goes in the first week, rent included.', insightsCols(h.weeks, { h: 150, on: 0 }))}
        ${page('Your typical payment', insightsR(h.median), `${h.people}% of the money goes to people, not shops.`, ui.btn('Confirm 4 patterns', { kind: 'full', wide: 1, go: 'patterns' }))}</div>${insightsOf(4)}`; },
      mount(el) { insightsPager(el); } },
  ],
});

/* ================= Patterns ================= */
const insightsPatternsIntro = 'Habits Fincy noticed on this phone. Confirm once and they sort themselves.';
screen('patterns', {
  title: 'Your patterns', group: 'Insights', from: 'insights',
  alts: [
    { name: 'Confirm list', note: 'Each habit with a yes and a no right under it.',
      html: () => `${ui.top('Your patterns')}<p class="p mt12">${insightsPatternsIntro}</p>${ui.sec('Needs your OK', '<span data-left>4</span>')}${insightsPatterns().map(p => `<div data-pat style="padding:16px 0;border-bottom:1px solid var(--line)"><button class="fx g12" style="width:100%" data-open="pattern-sheet">${ui.tile(p.tile)}<span class="f1"><b class="b">${p.title}</b><br><span class="s">${insightsFacts(p)}</span></span></button><div class="fx g8 mt12"><button class="btn sm f" data-yes>Yes, ${p.cat.toLowerCase()}</button><button class="btn sm" data-no>Not this</button></div></div>`).join('')}
        ${ui.sec('Sorting automatically')}${insightsAutoRows()}${ui.sec('Turned off')}${insightsOffRow()}`,
      mount(el, { say }) { insightsAnswer(el, say); } },
    { name: 'Ask first', note: 'The strongest pattern asks on a card; the others wait below.',
      html: () => { const [first, ...rest] = insightsPatterns(); return `${ui.top('Your patterns')}<div class="mt12" data-pat>${ui.ask(first.cat, `<div class="fx bt"><b class="b">${first.title}</b><button class="tag" data-open="pattern-sheet">Why?</button></div><h2 class="say" style="margin-top:72px">${first.ask}</h2><p class="p mt12">${insightsFacts(first)}</p><div class="fx g8 mt16"><button class="btn full sm f" data-yes>Yes, ${first.cat.toLowerCase()}</button><button class="btn sm" data-no>Not this</button></div>`)}</div>
        ${ui.sec('Waiting', '3')}${rest.map(p => ui.row({ tile: ui.tile(p.tile), title: p.title, sub: `${p.count} payments · ${p.who}`, open: 'pattern-sheet', chevron: 1 })).join('')}
        ${ui.sec('Sorting automatically')}${insightsAutoRows()}${ui.sec('Turned off')}${insightsOffRow()}`; },
      mount(el, { say }) { insightsAnswer(el, say); } },
    { name: 'Evidence table', note: 'Count, range and hours lined up, so you can check before agreeing.',
      css: `.ln { display: grid; grid-template-columns: 1fr 44px 44px; gap: 8px; align-items: center; padding: 10px 0; border-bottom: 1px solid var(--line); } .hd { padding: 0 0 8px; font-size: 13px; color: var(--soft); border-color: var(--ink); margin-top: 16px; } .sq { width: 44px; height: 44px; display: grid; place-items: center; border: 1px solid var(--faint); border-radius: var(--r-tile); }`,
      html: () => `${ui.top('Your patterns')}<div class="ln hd"><span>Needs your OK</span><span>Yes</span><span>No</span></div>${insightsPatterns().map(p => `<div class="ln" data-pat style="${ui.dye(p.cat)}"><button style="min-width:0;min-height:44px" data-open="pattern-sheet"><b class="b">${p.title}</b> <span style="font-size:13px;color:var(--dye)">${p.cat}</span><br><span class="s tn">${p.count} × ${insightsRange(p)}<br>${p.when}</span></button><button class="sq" data-yes aria-label="Yes, sort ${p.title} as ${p.cat}">${ui.icon('check')}</button><button class="sq" data-no aria-label="Not this: ${p.title}">${ui.icon('close')}</button></div>`).join('')}
        ${ui.sec('Sorting automatically', '2')}${insightsAuto().map(a => ui.fact(a.title, a.sub.split(' · ').slice(1).join(' · '), { go: 'recurring' })).join('')}${ui.sec('Turned off', '1')}${ui.fact('Late-night cabs', 'Turn on', { say: 'Late-night cabs turned on' })}<div class="mt24">${ui.btn('Manage rules', { wide: 1, go: 'rules' })}</div>`,
      mount(el, { say }) { insightsAnswer(el, say); } },
    { name: 'One question', note: 'Answers one pattern at a time, full screen.', cls: 'fixed',
      css: `.q { flex: 1; display: flex; flex-direction: column; } .done { margin: auto 0; text-align: center; }`,
      html: () => `${ui.top('Your patterns', { actions: ui.ib('order', 'Sorting rules', { go: 'rules' }) })}${insightsPatterns().map((p, i) => `<div class="q" data-pat data-n="${i}" ${i ? 'hidden' : ''} style="${ui.dye(p.cat)}"><p class="s mt8">${i + 1} of 4</p><div style="margin:auto 0"><p class="soft">${p.title} · ${p.who}</p><h2 class="say xl mt12">${p.ask}</h2><p class="num mt36" style="font-size:72px;color:var(--dye)">${p.count}</p><p class="p">payments, ${insightsRange(p)}, ${p.when}</p></div><button class="btn full w" data-yes>Yes, ${p.cat.toLowerCase()}</button><div class="fx g8 mt8">${ui.btn('Change', { flex: 1, open: 'category-sheet' })}<button class="btn f" data-no>Not this</button></div></div>`).join('')}
        <div class="done" data-done hidden><h2 class="say">All answered</h2><p class="p mt12">Fincy asks again when it notices something new.</p><div class="mt24">${ui.btn('Back to Insights', { go: 'insights' })}</div></div>`,
      mount(el, { say }) { const all = [...el.querySelectorAll('.q')]; let at = 0; el.querySelectorAll('[data-yes],[data-no]').forEach(b => b.onclick = () => { all[at].hidden = true; at++; if (all[at]) all[at].hidden = false; else el.querySelector('[data-done]').hidden = false; say(b.hasAttribute('data-yes') ? 'Sorting these from now on' : 'Fincy will not ask again'); }); } },
  ],
});

/* ================= One pattern ================= */
const insightsOne = () => insightsPatterns()[0];
const insightsNo = () => ui.btn('Not this', { flex: 1, close: 1, say: 'Fincy will not ask again' });
const insightsYes = (o = {}) => ui.btn('Yes, transport', { kind: 'full', close: 1, say: 'Morning rides sort themselves now', ...o });
sheet('pattern-sheet', {
  title: 'Morning rides', group: 'Insights', over: 'patterns',
  alts: [
    { name: 'Facts and answer', note: 'The question, four facts, three answers.',
      html: () => { const p = insightsOne(); return `<p class="say m">${p.ask}</p><p class="p mt8">If yes, new ones sort themselves as ${p.cat}.</p><div class="mt16">${ui.fact('Count', `${p.count} payments`)}${ui.fact('Typical', insightsR(add(p.rows) / p.count))}${ui.fact('Amount', insightsRange(p))}${ui.fact('Window', `Weekdays, ${p.when}`)}</div><div class="mt16">${insightsYes({ wide: 1 })}</div><div class="fx g8 mt8">${ui.btn('Change category', { flex: 1, open: 'category-sheet' })}${insightsNo()}</div>`; } },
    { name: 'Asking card', note: 'The question on colour, with the week it happens in.',
      html: () => { const p = insightsOne(); return ui.ask(p.cat, `<div class="fx g12">${ui.tile(p.tile)}<b class="b">${p.who}</b></div><h2 class="say" style="margin-top:56px">${p.ask}</h2><p class="p mt12">${insightsFacts(p)}</p><div class="fx mt16 tn" style="gap:4px">${DAY_NAMES.map(d => { const n = p.rows.filter(r => dayName(r.day) === d).length; return `<span class="f1 mid" style="font-size:12px;border:1px solid var(--ask-line);border-radius:8px;padding:6px 0;${n ? 'background:var(--ask-ink);color:var(--ask)' : ''}">${d}<br>${n}</span>`; }).join('')}</div><div class="mt24">${insightsYes({ wide: 1 })}</div><div class="fx g8 mt8">${ui.btn('Change', { flex: 1, open: 'category-sheet' })}${insightsNo()}</div>`); } },
    { name: 'Every payment', note: 'Lists the payments behind the pattern before you decide.',
      html: () => { const p = insightsOne(); return `<p class="p">${p.ask} These ${p.count} look alike.</p><div class="mt12 tn">${p.rows.slice().reverse().map(r => `<button class="fx g12" style="width:100%;min-height:44px;border-bottom:1px solid var(--line);font-size:15px" data-go="txn"><span class="f1">${dayName(r.day)} ${r.day} Dec</span><span class="soft">${r.time}</span><b class="b" style="width:52px;text-align:right">${insightsR(r.amount)}</b></button>`).join('')}</div><div class="fx g8 mt16">${insightsYes({ flex: 1 })}${ui.btn('Change', { open: 'category-sheet' })}</div><button class="btn text w mt8" data-close data-say="Fincy will not ask again">Not this</button>`; } },
    { name: 'Pick and go', note: 'One big question; tap the category it should be.',
      html: () => { const p = insightsOne(); return `<div class="mid"><p class="num" style="font-size:84px;${ui.dye('Transport')}color:var(--dye)">${insightsR(add(p.rows) / p.count)}</p><p class="say m mt12">to Rapido, most weekday mornings. What is it?</p></div><div class="chips mt24" style="justify-content:center">${['Transport', 'Food', 'Personal', 'Bills'].map((c, i) => ui.chip(c, { on: !i, one: 'pick', dye: c })).join('')}${ui.chip('More', { open: 'category-sheet' })}</div><div class="mt24">${ui.btn('Always sort it this way', { kind: 'full', wide: 1, close: 1, say: 'Morning rides sort themselves now' })}</div><button class="btn text w mt8" data-close data-say="Fincy will not ask again">These are not a habit</button>`; } },
    { name: 'All its payments', note: 'Facts and answer, plus one button that lists exactly these payments.',
      html: () => { const p = insightsOne(); return `<p class="say m">${p.ask}</p><p class="p mt8">If yes, new ones sort themselves as ${p.cat}.</p><div class="mt16">${ui.fact('Count', `${p.count} payments`)}${ui.fact('Typical', insightsR(add(p.rows) / p.count))}${ui.fact('Amount', insightsRange(p))}${ui.fact('Window', `Weekdays, ${p.when}`)}</div><button class="fx bt g12" data-see style="width:100%;min-height:52px;border-block:1px solid var(--line)"><b class="b">See all ${p.rows.length} payments</b>${ui.icon('next', 1)}</button><div class="mt16">${insightsYes({ wide: 1 })}</div><div class="fx g8 mt8">${ui.btn('Change category', { flex: 1, open: 'category-sheet' })}${insightsNo()}</div>`; },
      mount(el) { el.querySelector('[data-see]').onclick = () => { const p = insightsOne(); showPayments(p.title, p.rows); }; } },
  ],
});

/* ================= Year ================= */
screen('year', {
  title: 'Your year', group: 'Insights', from: 'insights',
  alts: [
    { name: 'Twelve months', note: 'The year total, a column per month, then the best of it.',
      html: () => { const f = insightsYearFacts(); return `${ui.top('Your year')}<p class="soft mt16">Spent in 2026</p><p class="num n60 mt8">${insightsR(f.total)}</p><p class="p mt8">By month, in thousands. December is still running.</p>
        <div class="mt24">${insightsCols(f.y.map(m => ({ value: m.amount, label: m.short[0] })), { h: 190, gap: 4, label: v => (STATE.hide ? '••' : Math.round(v / 1e5)) })}</div>
        ${ui.sec('Days under ' + insightsR(2e5), `${f.calm} of ${f.days}`)}${ui.fact('Best month', `${f.best.name} · ${f.best.calm} days`, { go: 'calendar' })}${ui.fact('Longest streak', `${f.streak} days`)}${ui.fact('Lowest spend', `${f.low.name} · ${insightsR(f.low.amount)}`)}${ui.fact('A usual month', insightsR(insightsSum(f.y.slice(0, 11), m => m.amount) / 11))}
        <div class="mt24">${ui.btn('Open trends', { wide: 1, go: 'trends' })}</div>`; } },
    { name: 'Year in colour', note: 'A poster of the year you can share, then each month.',
      html: () => { const f = insightsYearFacts(); return `${ui.top('Your year', { actions: ui.ib('share', 'Share your year', { say: 'Year card ready to share' }) })}<div class="mt12">${insightsSilk('~Bills', `<p class="b">2026 so far</p><p class="num n60" style="margin-top:88px">${insightsR(f.total)}</p><p class="mt12" style="font-size:15px">${f.calm} days under ${insightsR(2e5)}. ${f.low.name} was your lightest month at ${insightsR(f.low.amount)}.</p>`)}</div>
        ${ui.sec('Month by month')}${f.y.slice().reverse().map(m => `<button class="fx g12 tn" style="width:100%;min-height:48px" data-go="calendar"><span style="width:36px">${m.short}</span><span class="f1">${ui.meter(m.amount / Math.max(...f.y.map(x => x.amount)))}</span><b class="b" style="width:76px;text-align:right">${insightsR(m.amount)}</b></button>`).join('')}`; } },
    { name: 'Year book', note: 'Every month with spend, change and calm days in one table.',
      css: `.ln { display: grid; grid-template-columns: 1fr 82px 52px 58px; gap: 6px; align-items: center; width: 100%; min-height: 44px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln > :nth-child(n+2) { text-align: right; } .hd { min-height: 32px; font-size: 13px; color: var(--soft); border-color: var(--ink); } .sum { font-weight: 600; border-bottom: 2px solid var(--ink); }`,
      html: () => { const f = insightsYearFacts(); return `${ui.top('Your year')}<div class="tn mt16"><div class="ln hd"><span>2026</span><span>Spent</span><span>±</span><span>Calm</span></div>${f.y.map((m, i) => `<button class="ln" data-go="calendar"><span>${m.name}${m === f.low ? ' <span class="s">lowest</span>' : ''}</span><b class="b">${insightsR(m.amount)}</b><span class="soft">${i && i < 11 ? insightsSign(insightsPct(m.amount, f.y[i - 1].amount)) : ''}</span><span>${m.calm}/${m.days}</span></button>`).join('')}<div class="ln sum"><span>Year</span><span>${insightsR(f.total)}</span><span></span><span>${f.calm}</span></div></div><p class="s mt12">Calm: days under ${insightsR(2e5)}. Longest run of them: ${f.streak} days.</p>`; } },
    { name: 'Month flipper', note: 'Flip through the year one month at a time.', cls: 'fixed',
      css: `.pick { display: grid; grid-template-columns: repeat(6, 1fr); gap: 4px; } .pick button { min-height: 48px; text-align: center; border-radius: 10px; font-size: 13px; color: var(--soft); border: 1px solid var(--line); } .pick button[aria-pressed=true] { background: var(--ink); color: var(--page); }`,
      html: () => { const f = insightsYearFacts(), m = f.y[11]; return `${ui.top('Your year')}<div style="margin:auto 0;text-align:center"><p class="say m" data-m>${m.name}</p><p class="num mt16" style="font-size:80px" data-a>${insightsR(m.amount)}</p><p class="p mt16" data-c>${m.calm} of ${m.days} days under ${insightsR(2e5)}</p><div class="mt16">${ui.btn('Open the calendar', { go: 'calendar' })}</div></div><p class="s mid" style="margin-bottom:12px">${insightsR(f.total)} in 2026</p><div class="pick">${f.y.map((x, i) => `<button aria-pressed="${i === 11}" data-one="month" data-i="${i}">${x.short}</button>`).join('')}</div>`; },
      mount(el) { const f = insightsYearFacts(); el.querySelectorAll('[data-i]').forEach(b => b.addEventListener('click', () => { const m = f.y[+b.dataset.i]; el.querySelectorAll('[data-i]').forEach(x => x.setAttribute('aria-pressed', x === b)); el.querySelector('[data-m]').textContent = m.name; el.querySelector('[data-a]').innerHTML = insightsR(m.amount); el.querySelector('[data-c]').textContent = `${m.calm} of ${m.days} days under ${insightsR(2e5)}`; })); } },
    { name: 'Press a month', note: 'Press any column for that month’s story, with calm days drawn underneath.',
      css: `.calm { display: grid; grid-template-columns: repeat(12, minmax(0, 1fr)); gap: 3px; text-align: center; font-size: 12px; } .calm span { line-height: 34px; border-radius: 8px; border: 1.5px solid transparent; } .calm span.on { border-color: var(--ink); font-weight: 600; } .calm u { text-decoration: none; color: var(--soft); border: 0; line-height: 20px; }`,
      html: () => { const f = insightsYearFacts(), top = f.y.reduce((b, m, i) => m.amount > f.y[b].amount ? i : b, 0); return `${ui.top('Your year')}<p class="soft mt16">Spent in 2026</p><p class="num n60 mt8">${insightsR(f.total)}</p>
        <div class="mt24">${ui.bars(f.y.map(m => ({ label: m.short[0], value: m.amount })), top, { h: 210 })}</div>
        <div class="mt16" style="border-block:1px solid var(--line);padding:14px 0" aria-live="polite"><div class="fx bt g12"><b class="b" data-m></b><span class="num n32" data-a></span></div><p class="s mt8" data-v></p></div>
        <p class="fx bt mt24"><b class="b">Calm days</b><span class="s">days under ${insightsR(2e5)}</span></p><div class="calm tn mt12">${f.y.map(m => `<span style="background:color-mix(in srgb, var(--ink) ${Math.round(Math.max(0, m.calm / m.days - .4) * 55)}%, var(--page))" aria-label="${m.name}: ${m.calm}">${m.calm}</span>`).join('')}${f.y.map(m => `<u>${m.short[0]}</u>`).join('')}</div><p class="s mt8" data-c></p>
        <div class="mt24">${ui.fact('Best month', `${f.best.name} · ${f.best.calm} days`, { go: 'calendar' })}${ui.fact('Longest streak', `${f.streak} days`)}${ui.fact('Lowest spend', `${f.low.name} · ${insightsR(f.low.amount)}`)}</div><div class="mt24">${ui.btn('Open trends', { wide: 1, go: 'trends' })}</div>`; },
      mount(el) {
        const f = insightsYearFacts(), usual = insightsSum(f.y.slice(0, 11), m => m.amount) / 11, bars = [...el.querySelectorAll('.bars > button')], cells = [...el.querySelectorAll('.calm span')];
        const show = i => { const m = f.y[i], by = m.amount - usual;
          el.querySelector('[data-m]').textContent = `${m.name} 2026`; el.querySelector('[data-a]').innerHTML = insightsR(m.amount);
          el.querySelector('[data-v]').innerHTML = i === 11 ? `Still running, ${TODAY} days so far. A usual month is ${insightsR(usual)}.` : `${insightsR(Math.abs(by))} ${by > 0 ? 'above' : 'below'} a usual month of ${insightsR(usual)}.`;
          el.querySelector('[data-c]').textContent = `${m.name}: ${m.calm} of ${m.days} days were calm.`;
          cells.forEach((c, k) => c.classList.toggle('on', k === i)); };
        bars.forEach((b, i) => b.addEventListener('click', () => { show(i); Silk.soon(); }));
        show(Math.max(0, bars.findIndex(b => b.getAttribute('aria-pressed') === 'true')));
        // A finger sliding over the columns presses them without a click.
        new MutationObserver(() => { const i = bars.findIndex(b => b.getAttribute('aria-pressed') === 'true'); if (i >= 0) show(i); }).observe(el.querySelector('.bars'), { subtree: true, attributeFilter: ['aria-pressed'] });
      } },
  ],
});

/* ================= Milestones ================= */
const insightsOpenMiles = () => insightsMiles().filter(m => !m.done);
const insightsDoneMiles = () => insightsMiles().filter(m => m.done);
screen('milestones', {
  title: 'Milestones', group: 'Insights', from: 'profile',
  alts: [
    { name: 'Done and next', note: 'What is still coming with its progress, then what you reached.',
      html: () => `${ui.top('Milestones')}<p class="num n60 mt16">4 <span class="soft">of 6</span></p><p class="p mt8">2 in progress</p>${ui.sec('Coming up')}${insightsOpenMiles().map(m => `<button style="display:block;width:100%;padding:16px 0;border-bottom:1px solid var(--line)" data-go="${m.go}"><span class="fx bt g12"><b class="b">${m.t}</b><span class="s tn">${m.value} of ${m.of}</span></span><span style="display:block;margin:12px 0 8px">${ui.meter(m.value / m.of)}</span><span class="s">${m.hint}</span></button>`).join('')}
        ${ui.sec('Done')}${insightsDoneMiles().reverse().map(m => `<div class="fx g12" style="min-height:56px;border-bottom:1px solid var(--line)">${ui.icon('check')}<span class="f1">${m.t}</span><span class="s">${m.done}</span></div>`).join('')}` },
    { name: 'Latest win', note: 'Celebrates the newest one on colour, then points to the next.',
      html: () => { const next = insightsOpenMiles()[0]; return `${ui.top('Milestones')}<div class="mt12">${insightsSilk('~Entertainment', `<p class="b">Reached on 6 Dec</p><h2 class="say xl" style="margin-top:96px">You taught Fincy a rule</h2><p class="mt12" style="font-size:15px">Payments like that one now sort themselves.</p><div class="mt16">${ui.btn('See your rules', { go: 'rules' })}</div>`)}</div>
        ${ui.sec('Next', `${next.of - next.value} to go`)}<p class="num n44 mt8">${next.value}</p><p class="p mt4">of ${next.of} payments tracked</p><div class="mt12">${ui.meter(next.value / next.of)}</div>
        ${ui.sec('Also')}${ui.row({ tile: ui.tile({ icon: 'users' }), title: 'Invite 3 friends', sub: '2 of 3 joined', go: 'invite-friends', chevron: 1 })}${insightsDoneMiles().slice(0, 3).map(m => ui.row({ tile: ui.tile({ icon: 'check' }), title: m.t, sub: `Done ${m.done}`, still: 1 })).join('')}`; } },
    { name: 'Record', note: 'All six in one ruled list with dates and progress.',
      css: `.ln { display: grid; grid-template-columns: 1fr 96px 58px; gap: 10px; align-items: center; width: 100%; min-height: 52px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln > :last-child { text-align: right; } .hd { min-height: 32px; font-size: 13px; color: var(--soft); border-color: var(--ink); }`,
      html: () => `${ui.top('Milestones')}<div class="tn mt16"><div class="ln hd"><span>Milestone</span><span>Progress</span><span>Date</span></div>${insightsMiles().map(m => `<${m.done ? 'div' : 'button'} class="ln" ${m.done ? '' : `data-go="${m.go}"`}><span class="${m.done ? '' : 'b'}">${m.t}</span><span>${ui.meter(m.done ? 1 : m.value / m.of)}</span><span class="soft">${m.done || `${m.value}/${m.of}`}</span></${m.done ? 'div' : 'button'}>`).join('')}</div><p class="p mt16">4 of 6 done. Fincy has been reading your messages since July.</p>` },
    { name: 'Next one', note: 'Only the next goal, huge; the rest tucked below.', cls: 'fixed',
      css: `.won { display: flex; gap: 8px; } .won div { flex: 1; min-width: 0; border-top: 2px solid var(--ink); padding-top: 8px; font-size: 13px; line-height: 1.25; }`,
      html: () => { const n = insightsOpenMiles()[0]; return `${ui.top('Milestones')}<div style="margin:auto 0;text-align:center"><p class="soft">Next milestone</p><p class="num mt12" style="font-size:120px">${n.of - n.value}</p><p class="say m">payments until ${n.of} tracked</p><p class="p mt12">${n.hint}</p><div class="mt24" style="padding-inline:40px">${ui.meter(n.value / n.of)}</div><p class="s tn mt8">${n.value} of ${n.of}</p></div><p class="s" style="margin-bottom:12px">4 already reached</p><div class="won">${insightsDoneMiles().map(m => `<div>${m.t}<br><span class="soft">${m.done}</span></div>`).join('')}</div><div class="mt24">${ui.btn('Invite one more friend', { wide: 1, go: 'invite-friends' })}</div>`; } },
  ],
});

/* ================= Trends ================= */
const insightsMonthCols = values => values.map((value, i) => ({ value, label: MONTHS[i][0] }));
const insightsAvg = values => insightsSum(values.slice(0, 5)) / 5;
screen('trends', {
  title: 'Trends', group: 'Insights', from: 'insights',
  alts: [
    { name: 'Six columns', note: 'Six months of everything, or of the category you tap.',
      html: () => { const rows = insightsHistory(), sets = [['All', MONTHS.map(m => m[1])], ...rows.slice(0, 6).map(r => [r.category, r.months])]; return `${ui.top('Trends')}<div class="x mt12">${sets.map(([n], i) => ui.chip(n, { on: !i, one: 'trend', dye: i ? n : undefined }).replace('<button', `<button data-pick="${i}"`)).join('')}</div>
        ${sets.map(([n, v], i) => ui.panel('t' + i, `<p class="soft mt24">${n === 'All' ? 'All spending' : n}, a usual month</p><p class="num n60 mt8">${insightsR(insightsAvg(v))}</p><p class="p mt8">December so far: ${insightsR(v[5])}</p><div class="mt24">${insightsCols(insightsMonthCols(v), { h: 220, cat: i ? n : undefined })}</div>`, !i)).join('')}
        ${ui.sec('Cash flow in December')}${ui.fact('Money in', insightsR(RECEIVED), { go: 'insights-received' })}${ui.fact('Money out', insightsR(SPENT), { go: 'insights' })}${ui.fact('Left over', insightsR(RECEIVED - SPENT))}`; },
      mount(el) { el.querySelectorAll('[data-pick]').forEach(b => b.addEventListener('click', () => { el.querySelectorAll('[data-panel]').forEach(p => { p.hidden = p.dataset.panel !== 't' + b.dataset.pick; }); el.querySelectorAll('[data-pick]').forEach(x => x.setAttribute('aria-pressed', x === b)); })); } },
    { name: 'Small charts', note: 'A little chart per category, so risers stand out at a glance.',
      css: `.sm { display: grid; grid-template-columns: 1fr 1fr; gap: 0 20px; } .sm > button { border-top: 1px solid var(--line); padding: 14px 0 18px; min-width: 0; }`,
      html: () => { const all = MONTHS.map(m => m[1]); return `${ui.top('Trends')}<div class="mt12">${insightsSilk('Groceries', `<p class="b">Spent, last 6 months</p><p class="num n44 mt12">${insightsR(insightsSum(all))}</p><p class="mt8" style="font-size:15px">October was the heaviest at ${insightsR(all[3])}.</p><div class="mt24" style="--faint:#140a0455;--dye:#140a04">${insightsCols(insightsMonthCols(all), { h: 130, on: 3 })}</div>`)}</div>
        <div class="sm mt24">${insightsHistory().slice(1, 7).map(r => `<button style="${ui.dye(r.category)}" data-go="${r.category === 'Food' ? 'category-breakdown' : 'transactions'}"><b class="b">${r.category === 'Everything else' ? 'The rest' : r.category}</b><p class="num n24 mt8">${insightsR(r.months[5])}</p><p class="s">usual ${insightsR(insightsAvg(r.months))}</p><span style="display:flex;gap:3px;align-items:end;height:48px;margin-top:10px">${r.months.map((v, i) => `<i style="flex:1;height:${v / Math.max(...r.months) * 100}%;background:${i === 5 ? 'var(--dye, var(--ink))' : 'var(--faint)'}"></i>`).join('')}</span><span class="fx bt s"><span>Jul</span><span>Dec</span></span></button>`).join('')}</div>`; } },
    { name: 'Month grid', note: 'Every category and month as numbers, with totals.',
      css: `.ln { display: grid; grid-template-columns: minmax(0, 1fr) repeat(6, 38px); gap: 4px; align-items: center; width: 100%; min-height: 48px; border-bottom: 1px solid var(--line); font-size: 13px; text-align: right; } .ln > :first-child { text-align: left; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; } .hd { min-height: 32px; color: var(--soft); border-color: var(--ink); } .sum { font-weight: 600; border-bottom: 2px solid var(--ink); }`,
      html: () => { const rows = insightsHistory(); return `${ui.top('Trends')}<p class="s mt12">Rupees in thousands. December runs to the 23rd. Shaded: the highest month in each row.</p><div class="tn mt16"><div class="ln hd"><span></span>${MONTHS.map(m => `<span>${m[0]}</span>`).join('')}</div>${rows.map(r => `<button class="ln" style="${ui.dye(r.category)}" data-go="${r.category === 'Food' ? 'category-breakdown' : 'transactions'}"><span style="font-weight:500">${r.category === 'Everything else' ? 'The rest' : r.category}</span>${r.months.map(v => `<span style="line-height:30px;border-radius:4px;${v === Math.max(...r.months) && r.category !== 'Rent' ? 'background:color-mix(in srgb, var(--dye, var(--ink)) 20%, var(--page));font-weight:600' : ''}">${insightsK(v).replace('k', '')}</span>`).join('')}</button>`).join('')}<div class="ln sum"><span>Spent</span>${MONTHS.map(m => `<span>${insightsK(m[1]).replace('k', '')}</span>`).join('')}</div></div>
        ${ui.sec('Each month')}<div class="mt12">${insightsCols(insightsMonthCols(MONTHS.map(m => m[1])), { h: 130 })}</div><div class="mt24">${ui.btn('Your year', { wide: 1, go: 'year' })}</div>`; } },
    { name: 'One line each', note: 'Swipe category by category, each with a large six-month line.', cls: 'fixed',
      css: `${insightsSwipeCss}`,
      html: () => `${ui.top('Trends')}<div class="x pager">${insightsHistory().slice(1, 6).map(r => { const top = Math.max(...r.months) * 1.15, pt = (v, i) => [20 + i * 62, 210 - v / top * 180], avg = insightsAvg(r.months); return `<section style="${ui.dye(r.category)}"><div style="margin:auto 0"><p class="soft">${r.category} this month</p><p class="num mt12" style="font-size:72px;color:var(--dye)">${insightsR(r.months[5])}</p><p class="p mt8">A usual month is ${insightsR(avg)}.</p><svg viewBox="0 0 350 240" class="tn mt36" style="width:100%;display:block;font-size:13px" role="img" aria-label="${r.category} over six months"><polyline fill="none" stroke="var(--dye)" stroke-width="3" stroke-linejoin="round" points="${r.months.map((v, i) => pt(v, i).join(',')).join(' ')}"/>${r.months.map((v, i) => { const [x, y] = pt(v, i); return `<line x1="${x}" x2="${x}" y1="${y}" y2="214" stroke="var(--line)"/><text x="${x}" y="${y - 12}" text-anchor="middle" fill="var(--ink)">${insightsK(v)}</text><text x="${x}" y="234" text-anchor="middle" fill="var(--soft)">${MONTHS[i][0]}</text>`; }).join('')}</svg></div>${ui.btn(r.category === 'Food' ? 'Open Food' : 'See payments', { wide: 1, go: r.category === 'Food' ? 'category-breakdown' : 'transactions' })}</section>`; }).join('')}</div>${insightsOf(5)}`,
      mount(el) { insightsPager(el); } },
    { name: 'Drag the months', note: 'Run a finger along the six months and every small chart follows.',
      css: `.sm { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; } .sm > button { border-radius: var(--r-card); background: var(--raised); padding: 14px; min-width: 0; text-align: left; } .sm .pl { display: block; position: relative; height: 58px; margin-top: 12px; } .sm .pl i { position: absolute; width: 3px; height: 14px; border-radius: 2px; background: var(--dye, var(--ink)); translate: -50% -50%; }`,
      html: () => `${ui.top('Trends')}<div class="mt12">${insightsSilk('Groceries', `<p class="b" data-hl>Spent in December so far</p><p class="num n44 mt12" data-h>${insightsR(SPENT)}</p><p class="mt8" style="font-size:15px" data-hs></p><div class="mt16">${ui.curve(MONTHS.map(([m, v], i) => ({ label: i === 5 ? 'Dec so far' : m, value: Math.round(v / 100) * 100 })), { h: 120, on: 5, ticks: MONTHS.map((m, i) => [i, m[0]]), label: 'Spending over six months' })}</div>`, '--dye:#140a04;')}</div>
        ${ui.sec('By category', '<span data-mn>December</span>')}<div class="sm mt8">${insightsHistory().slice(1, 7).map(r => { const top = Math.max(...r.months) * 1.08, x = i => 4 + i * 18.4, y = v => 100 - v / top * 100, line = smoothLine(r.months.map((v, i) => [x(i), y(v)])), usual = y(insightsAvg(r.months)), name = r.category === 'Everything else' ? 'The rest' : r.category;
          return `<button style="${ui.dye(r.category)}" data-go="${r.category === 'Food' ? 'category-breakdown' : 'transactions'}"><b class="b">${name}</b><span class="num n24 mt8" style="display:block" data-v></span><span class="s tn" style="display:block;margin-top:4px" data-c></span><span class="pl">${insightsSvg(`<path d="${line}L96 100L4 100Z" fill="var(--dye, var(--ink))" opacity=".18"/>` + insightsStroke(`M0 ${usual.toFixed(1)}H100`, 'stroke="var(--soft)" stroke-width="1" stroke-dasharray="2 4"') + insightsStroke(line, 'stroke="var(--dye, var(--ink))" stroke-width="2.5"'))}<i></i></span></button>`; }).join('')}</div><p class="s mt12">Dashed line: a usual month, July to November.</p>
        ${ui.sec('Cash flow in December')}${ui.fact('Money in', insightsR(RECEIVED), { go: 'insights-received' })}${ui.fact('Money out', insightsR(SPENT), { go: 'insights' })}${ui.fact('Left over', insightsR(RECEIVED - SPENT))}`,
      mount(el) {
        const rows = insightsHistory().slice(1, 7), cards = [...el.querySelectorAll('.sm > button')], usual = insightsAvg(MONTHS.map(m => m[1])), full = ['July', 'August', 'September', 'October', 'November', 'December'], $ = s => el.querySelector(s);
        const show = i => {
          const by = MONTHS[i][1] - usual;
          $('[data-hl]').textContent = i === 5 ? 'Spent in December so far' : `Spent in ${full[i]}`; $('[data-h]').innerHTML = insightsR(MONTHS[i][1]);
          $('[data-hs]').innerHTML = `${insightsR(Math.abs(by))} ${by > 0 ? 'above' : 'below'} a usual month.`; $('[data-mn]').textContent = full[i];
          cards.forEach((card, k) => { const r = rows[k], v = r.months[i], u = insightsAvg(r.months), p = insightsPct(v, u), dot = card.querySelector('.pl i');
            card.querySelector('[data-v]').innerHTML = insightsR(v); card.querySelector('[data-c]').textContent = p ? `${insightsSign(p)} on usual` : 'As usual';
            dot.style.left = 4 + i * 18.4 + '%'; dot.style.top = 100 - v / (Math.max(...r.months) * 1.08) * 100 + '%'; });
        };
        el.addEventListener('point', e => show(e.detail)); show(5);
      } },
  ],
});
