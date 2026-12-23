// Round two of settling up and receipt photos: more options for items defined in splits.js.
// Fincy never moves money. A settle-up only records what already happened, made of one or more parts:
// a payment Fincy has (all or some of it), cash, or one added by hand.

/** Sample: what earlier settle-ups already took from a payment. */
const suUsed = Object.fromEntries([
  [gotRows.find(p => p.name === 'Riya Shah'), { amt: 200000, on: '9 Dec' }],
  [spentRows.find(p => p.name === 'Imran Khan'), { amt: 20000, on: '22 Dec' }],
].map(([p, u]) => [p.id, u]));
const suLeft = p => p.amount - (suUsed[p.id]?.amt || 0);
const suPeople = ['riya', 'karan', 'neha', 'dev'];
/** Parts picked in the sheet, waiting for the settle page. */
let suCarry = null;

const suWho = id => { const net = PEOPLE[id].net; return { id, due: Math.abs(net), pay: net < 0, first: splitsFirst(id), name: PEOPLE[id].name }; };
const suDay = d => (d < TODAY - 1 ? dateShort(d) : dateName(d));
const suSum = parts => parts.reduce((t, x) => t + x.amt, 0);
const suTitle = x => (x.k === 'cash' ? 'Cash' : x.k === 'hand' ? `${x.via}, added by hand` : `${esc(x.p.name)}, ${x.p.day} Dec`);
const suTile = x => (x.k === 'pay' ? ui.tile(x.p) : ui.tile({ icon: x.k === 'cash' ? 'wallet' : 'edit' }));
/** Takes the amount above what is due off the last parts first. */
function suTrim(parts, due) {
  let over = suSum(parts) - due;
  return [...parts].reverse().map(x => { const cut = Math.max(0, Math.min(over, x.amt)); over -= cut; return { ...x, amt: x.amt - cut }; }).reverse().filter(x => x.amt);
}
/** Puts the pad on a value: the next digit replaces it, a sign carries on from it. */
function suPad(el, paise) {
  const a = el.querySelector('[data-amount]');
  a.textContent = '₹' + (paise / 100).toLocaleString('en-IN');
  a.calc = { nums: [String(paise / 100)], ops: [], done: true, shown: a.textContent };
}

const suCss = `display: flex; flex-direction: column; overflow: hidden;
  .su-body { flex: 1; min-height: 0; overflow-y: auto; scrollbar-width: none; margin-inline: -20px; padding-inline: 20px; }
  .su-end { flex: none; padding-top: 12px; }
  .su-who { align-self: center; display: flex; align-items: center; gap: 10px; min-height: 48px; padding: 0 14px 0 6px; border: 1px solid var(--line); border-radius: 24px; font-weight: 500; font-size: 15px; margin-top: 8px; }
  .su-who .tile { width: 36px; height: 36px; font-size: 14px; }
  .su-say { margin: auto 0; text-align: center; padding-top: 24px; }
  .su-way { display: flex; align-items: center; gap: 16px; width: 100%; min-height: 84px; border-bottom: 1px solid var(--line); }
  .su-part { padding: 6px 0 12px; border-bottom: 1px solid var(--line); }
  .su-part .row { min-height: 60px; gap: 12px; }
  .su-part .ib { margin-right: -12px; margin-left: -6px; }
  .su-part .chips { padding-left: 56px; }
  .su-amt { min-height: 44px; min-width: 56px; font-weight: 500; font-size: 17px; text-align: right; font-feature-settings: 'tnum'; text-decoration: underline; text-decoration-color: var(--faint); text-underline-offset: 5px; }
  .su-ln { display: flex; justify-content: space-between; align-items: center; gap: 16px; width: 100%; min-height: 48px; border-bottom: 1px solid var(--line); font-size: 15px; }
  .su-ln > :last-child { text-align: right; font-feature-settings: 'tnum'; }
  .su-bar { border-top: 1px solid var(--ink); margin-inline: -20px; padding: 12px 20px 0; }
  .su-state { min-height: 20px; font-size: 13px; color: var(--soft); }
  .su-ask .su-way { gap: 12px; }
  .su-ask .ck { pointer-events: none; }
  .su-got .sec > span { display: none; }
  .ask .tile.face { background: var(--ask-ink); color: var(--ask); }
  .su-sug { border-block: 1px solid var(--ink); }
  .su-sug .ck { pointer-events: none; }
  .su-like { margin: 12px -8px 0; padding: 14px 16px 6px; border-radius: var(--r-card); background: var(--press); } .su-like .sec { margin: 0 !important; border: 0; padding: 0; min-height: 0; } .su-like .sec h2 { font-size: 15px; } .su-like .su-sug { border: 0; } .su-like > div:not(.su-sug, .sec) { margin: 0; border: 0 !important; padding: 0 0 8px !important; }
  .su-top { display: flex; align-items: center; min-height: 48px; }
  .su-top .ib { margin-left: -12px; }
`;

/** The whole flow. Draws one step at a time into el. o.sheet: starts at the picker and hands the parts to the settle page. */
function suFlow(el, ctx, o = {}) {
  const carry = !o.sheet && suCarry; suCarry = null;
  let s, stack;
  const start = id => {
    s = { ...suWho(id), target: suWho(id).due, parts: [], over: null, why: '', date: null, note: '', edit: '' };
    stack = [{ v: o.sheet ? 'pick' : 'amount' }];
  };
  if (o.sheet) start(splitsS().id); else start(carry?.id || (splitsWho && PEOPLE[splitsWho].net ? splitsWho : 'riya'));
  if (carry) { Object.assign(s, { parts: carry.parts, over: carry.over, why: carry.why }); stack.push({ v: 'parts' }); }

  const like = () => o.like ?? (altBy(BY_ID['settle-payment'], pickOf('settle-payment')).name === 'Like All transactions');
  const at = () => stack.at(-1);
  const to = view => { stack.push(view); draw(); };
  const back = () => { stack.pop(); draw(); };
  const payIds = () => s.parts.filter(x => x.k === 'pay').map(x => x.p.id);
  const changed = () => { s.over = null; s.why = ''; };
  const counted = () => (s.over === 'trim' || s.over === 'other' ? s.due : suSum(s.parts));
  const after = () => s.due - counted();
  const afterLine = n => (!n ? 'All square' : n > 0 ? (s.pay ? `You still owe ${s.first} ${money(n)}` : `${s.first} still owes you ${money(n)}`) : s.pay ? `${s.first} now owes you ${money(-n)}` : `You now owe ${s.first} ${money(-n)}`);
  const dateDay = () => s.date ?? (Math.max(0, ...s.parts.filter(x => x.k === 'pay').map(x => x.p.day)) || TODAY);
  const head = title => (o.sheet ? (stack.length > 1 ? `<div class="su-top"><button class="ib" aria-label="Back" data-su="back">${ui.icon('back')}</button><b class="b">${title}</b></div>` : '')
    : ui.top(title).replace(' data-back', stack.length > 1 ? ' data-su="back"' : ' data-back'));
  const btn = (label, act, kind = 'full', off = false) => `<button class="btn ${kind} w" data-su="${act}"${off ? ' disabled' : ''}>${label}</button>`;

  /** Chosen payments become parts. One bigger than what is left to cover is used in part. */
  const take = rows => {
    const kept = s.parts.filter(x => x.k !== 'pay' || rows.includes(x.p));
    for (const p of rows) if (!kept.some(x => x.p === p)) { const need = s.target - suSum(kept); kept.push({ k: 'pay', p, amt: need > 0 ? Math.min(need, suLeft(p)) : suLeft(p) }); }
    s.parts = kept; changed();
  };

  const views = {
    amount: () => `${head('Settle up')}<button class="su-who" data-su="who" aria-label="Change person">${ui.face(s.id)}${s.name}${ui.icon('down', 1)}</button>
      <div class="su-say"><p class="soft">${s.pay ? `You paid ${s.first}` : `${s.first} paid you`}</p><p class="mt36">${ui.amount('0')}</p><p class="s mt12" data-state style="min-height:40px"></p></div>
      <div class="su-end">${ui.keypad()}<div class="mt12">${btn('Next', 'how')}</div></div>`,
    who: () => `${head('Who is it with?')}<div class="su-body mt8">${suPeople.map(id => { const w = suWho(id); return ui.row({ tile: ui.face(id), title: w.name, sub: w.pay ? 'You owe' : 'Owes you', end: money(w.due), after: `<span class="ck" role="img" aria-label="${id === s.id ? 'Chosen' : 'Not chosen'}" aria-checked="${id === s.id}">${ui.icon('check')}</span>` }).replace('<button', `<button data-su="person" data-id="${id}"`); }).join('')}
      <p class="p mt24">Meera and Sana are settled up.</p></div>`,
    how: () => `${head('Settle up')}<div class="su-body"><p class="soft mt24">${money(s.target)} ${s.pay ? `to ${s.first}` : `from ${s.first}`}</p><p class="say xl mt12">${s.pay ? 'How did you pay?' : 'How did it reach you?'}</p>
      <div class="mt24" style="border-top:1px solid var(--line)">${[['cash', 'wallet', 'Cash', 'Just write it down'], ['link', 'link', 'UPI or bank', 'Pick it from your payments'], ['mix', 'split', 'A mix', 'Part UPI, part cash, or several payments']].map(([k, i, t, sub]) => `<button class="su-way" data-su="${k}">${ui.tile({ icon: i })}<span class="f1"><b class="b" style="font-size:20px">${t}</b><br><span class="s">${sub}</span></span>${ui.icon('next', 1)}</button>`).join('')}</div></div>`,
    pick: () => `${head(s.pay ? `Money you sent` : 'Money you received')}<div class="su-body" data-scroll>
      <div data-sug></div><div data-pk class="mt8 ${s.pay ? '' : 'su-got'}"></div>
      <div class="mt16">${ui.row({ tile: ui.tile({ icon: 'edit' }), title: 'Not in Fincy yet?', sub: 'Add it by hand, or as cash', chevron: 1 }).replace('<button', '<button data-su="other"')}</div></div>
      <div class="su-end su-bar"><div class="fx bt tn"><span><span class="num n32" data-total></span> <span class="s">chosen</span></span><span class="s">${money(s.target)} to cover</span></div>
      <div class="mt8" data-meter></div><p class="su-state mt8" data-state aria-live="polite"></p><button class="btn full w mt8" data-su="picked"></button></div>`,
    other: () => `${head('Not in Fincy')}<div class="su-body"><p class="say mt24">What was it?</p><div class="mt24" style="border-top:1px solid var(--line)">${[['newcash', 'wallet', 'Cash', 'Notes and coins'], ['newUPI', 'phone', 'UPI', 'Fincy did not catch it'], ['newBank', 'bank', 'Bank transfer', 'NEFT, IMPS or a cheque']].map(([k, i, t, sub]) => `<button class="su-way" data-su="${k}">${ui.tile({ icon: i })}<span class="f1"><b class="b">${t}</b><br><span class="s">${sub}</span></span>${ui.icon('next', 1)}</button>`).join('')}</div><p class="p mt16">Fincy only writes it down. No money moves.</p></div>`,
    edit: () => { const x = at().x, i = at().i, need = Math.max(0, s.target - suSum(s.parts.filter((_, n) => n !== i))), max = x.k === 'pay' ? suLeft(x.p) : 0;
      return `${head(x.k === 'pay' ? 'How much of it?' : x.k === 'cash' ? 'How much cash?' : `How much by ${x.via === 'UPI' ? 'UPI' : 'bank'}?`)}
      <div class="su-say">${x.k === 'pay' ? `<p class="soft">${suTitle(x)}</p><p class="s mt4">${money(x.p.amount)}${suUsed[x.p.id] ? `, ${money(suUsed[x.p.id].amt)} used on ${suUsed[x.p.id].on}, ${money(max)} left` : ''}</p>` : `<p class="soft">${s.pay ? `To ${s.first}` : `From ${s.first}`}</p>`}<p class="mt36">${ui.amount('0')}</p><p class="s mt12" data-state style="min-height:20px"></p></div>
      <div class="chips" style="justify-content:center">${need && (!max || need < max) ? `<button class="chip" data-su="fill" data-v="${need}">The rest, ${money(need)}</button>` : ''}${max ? `<button class="chip" data-su="fill" data-v="${max}">All, ${money(max)}</button>` : ''}</div>
      <div class="su-end">${ui.keypad()}<div class="fx g8 mt12">${i != null ? btn('Remove', `drop" data-i="${i}`, 'bad') : ''}${btn('Save', 'save')}</div></div>`; },
    parts: () => { const sum = suSum(s.parts), short = s.target - sum, over = sum - s.due;
      const state = !s.parts.length ? 'Nothing added yet. Add how it was paid.'
        : over > 0 ? `${money(over)} more than ${s.pay ? 'you owe' : `${s.first} owes`}. Next asks what it was.`
        : short > 0 ? `${money(short)} of ${money(s.target)} is not covered. Add a part, or record only ${money(sum)}.`
        : sum === s.due ? 'This settles it exactly.' : `${afterLine(s.due - sum)} after this.`;
      return `${head(s.pay ? `You paid ${s.first}` : `${s.first} paid you`)}<div class="su-body">
      <div class="mt16">${s.parts.map((x, i) => `<div class="su-part"><div class="row">${suTile(x)}<span class="mm"><b>${suTitle(x)}</b><small>${x.k !== 'pay' ? (x.k === 'cash' ? 'Not from your payments' : 'Written down only') : suUsed[x.p.id] ? `Of ${money(x.p.amount)} · ${money(suUsed[x.p.id].amt)} used` : x.amt < x.p.amount ? `Part of ${money(x.p.amount)}` : 'All of this payment'}</small></span><button class="su-amt" data-su="edit" data-i="${i}" aria-label="Change amount, ${money(x.amt)}">${money(x.amt)}</button><button class="ib" data-su="drop" data-i="${i}" aria-label="Remove this part">${ui.icon('close', 1)}</button></div>
        ${x.k === 'pay' ? `<div class="chips"><button class="chip" aria-pressed="${x.amt === suLeft(x.p)}" data-su="all" data-i="${i}">${suUsed[x.p.id] ? 'All that is left' : 'All of it'}</button><button class="chip" aria-pressed="${x.amt < suLeft(x.p)}" data-su="edit" data-i="${i}">Only part</button></div>` : ''}</div>`).join('')}</div>
      <div class="fx g8 mt16">${ui.btn('Add cash', { flex: 1, small: 1, icon: 'wallet' }).replace('<button', '<button data-su="newcash"')}${ui.btn('Add payment', { flex: 1, small: 1, icon: 'plus' }).replace('<button', '<button data-su="link"')}</div>
      </div>
      <div class="su-end su-bar"><div class="fx bt tn"><span><span class="num n32">${money(sum)}</span> <span class="s">in ${s.parts.length} ${s.parts.length === 1 ? 'part' : 'parts'}</span></span><span class="s">${money(s.due)} due</span></div>
      <div class="mt8">${ui.meter(sum / s.due)}</div><p class="su-state mt8" aria-live="polite">${state}</p>
      ${short > 0 && s.parts.length && over <= 0 ? `<button class="go" data-su="restcash">Add ${money(short)} as cash</button>` : ''}
      <div class="mt8">${btn(o.sheet ? 'Use these' : 'Next', o.sheet ? 'use' : 'confirm', 'full', !sum)}</div></div>`; },
    extra: () => { const over = suSum(s.parts) - s.due;
      const choice = (k, t, sub) => `<button class="su-way" role="radio" aria-checked="${s.over === k}" data-su="over" data-v="${k}"><span class="f1"><b class="b">${t}</b><br><span class="s">${sub}</span></span><span class="ck" aria-checked="${s.over === k}">${ui.icon('check')}</span></button>`;
      return `${head('The extra')}<div class="su-body"><p class="say mt16">${money(over)} more than ${s.pay ? 'you owed' : `${s.first} owed`}. What was it?</p>
      <div class="su-ask mt24" role="radiogroup" aria-label="The extra amount" style="border-top:1px solid var(--line)">${choice('carry', afterLine(-over), 'Record all of it and carry the extra on the balance')}${choice('trim', `Count only ${money(s.due)}`, 'The extra stays outside this settle-up')}${choice('other', 'It was for something else', `Count ${money(s.due)} and note what the rest was`)}</div>
      ${s.over === 'other' ? `<div class="mt16">${ui.field('What was it for?', { value: s.why, hint: 'Gift, loan, tickets' })}</div>` : ''}</div>
      <div class="su-end">${btn(o.sheet ? 'Use these' : 'Next', o.sheet ? 'use' : 'confirm', 'full', !s.over)}</div>`; },
    confirm: () => { const parts = s.over === 'trim' || s.over === 'other' ? suTrim(s.parts, s.due) : s.parts, total = suSum(parts), n = after(), open = s.edit;
      return `${head('Check and record')}<div class="su-body"><p class="say mt16">${s.pay ? `You paid ${s.name}` : `${s.name} paid you`} ${money(total)}</p>
      <div class="mt24" style="border-top:1px solid var(--ink)">${parts.map(x => `<div class="su-ln"><span>${suTitle(x)}${x.k === 'pay' && x.amt < x.p.amount ? `<br><span class="s">out of ${money(x.p.amount)}</span>` : ''}</span><b class="b">${money(x.amt)}</b></div>`).join('')}
      <div class="su-ln" style="border-bottom:3px double var(--ink)"><b class="b">After this</b><b class="b">${afterLine(n)}</b></div></div>
      <button class="su-ln mt16" data-su="when"><span class="soft">When</span><b class="b">${suDay(dateDay())}${ui.icon('down', 1).replace('class="i s"', 'class="i s" style="display:inline;vertical-align:-4px;margin-left:8px"')}</b></button>
      <button class="su-ln" data-su="note" aria-expanded="${open === 'note'}"><span class="soft">Note</span><b class="b">${esc(s.note) || 'Add one'}</b></button>
      ${open === 'note' ? `<div class="mt12">${ui.field('Note', { value: s.note, hint: 'Optional' })}</div>` : ''}
      ${s.over === 'other' && s.why ? `<p class="p mt16">The other ${money(suSum(s.parts) - s.due)} was for: ${esc(s.why)}</p>` : s.over === 'trim' || s.over === 'other' ? `<p class="p mt16">The other ${money(suSum(s.parts) - s.due)} is not part of this.</p>` : ''}</div>
      <div class="su-end"><p class="s mid" style="margin-bottom:10px">Fincy only records this. No money moves.</p>${btn(`Record ${money(total)}`, 'record')}</div>`; },
    done: () => { const n = after(), total = counted();
      return `<div class="su-body" style="display:flex;flex-direction:column;justify-content:center">${ui.ask('~Personal', `<div class="fx g12">${ui.face(s.id)}<b class="b">${s.name}</b></div><p class="say xl" style="margin-top:88px">${n ? 'Recorded' : 'All square'}</p><p class="mt16">${ui.num(total, 'n60')}</p><p class="p mt8">${n ? afterLine(n) : s.pay ? `You paid ${s.first}` : `${s.first} paid you`}</p>`)}</div>
      <div class="su-end"><button class="btn full w" data-go="person" data-who="${s.id}">Done</button><button class="btn text w mt8" data-su="undo">Undo</button></div>`; },
  };

  /** The picker: suggestions first, then everything, with a running total. */
  const pickView = () => {
    const rows = s.pay ? spentRows : gotRows, sugs = rows.filter(p => suLeft(p) > 0 && (p.name.startsWith(s.first) || (!p.logo && p.category !== 'Salary' && Math.abs(suLeft(p) - s.target) <= s.target * .1)))
      .sort((a, b) => b.name.startsWith(s.first) - a.name.startsWith(s.first) || Math.abs(suLeft(a) - s.target) - Math.abs(suLeft(b) - s.target)).slice(0, 2);
    const why = p => `${suDay(p.day)} · ${p.name.startsWith(s.first) ? (suUsed[p.id] ? `${money(suLeft(p))} left to use` : suLeft(p) === s.target ? 'Exact match' : 'Same name') : 'Close to the amount'}`;
    const sug = el.querySelector('[data-sug]'), total = el.querySelector('[data-total]'), meter = el.querySelector('[data-meter]'), state = el.querySelector('[data-state]'), cta = el.querySelector('[data-su="picked"]');
    sug.innerHTML = sugs.length ? `${ui.sec('Suggested').replace('class="sec"', 'class="sec" style="margin-top:8px"')}<div class="su-sug">${sugs.map(p => ui.row({ tile: ui.tile(p), title: esc(p.name), sub: why(p), end: money(p.amount), after: `<span class="ck" role="img" aria-checked="false" aria-label="Not chosen">${ui.icon('check')}</span>` }).replace('<button', `<button data-su="sug" data-id="${p.id}"`)).join('')}</div>`
      : `<div class="mt8" style="border-block:1px solid var(--line);padding:14px 0"><p class="b">No payment ${s.pay ? `to ${s.first}` : `from ${s.first}`} found</p><p class="s mt4">Pick another below, or add it by hand.</p></div>`;
    let first = true;
    const api = payPicker(el.querySelector('[data-pk]'), {
      rows, many: true, picked: payIds(), page: like() && (now => { const out = add(now), used = add(now.map(p => ({ amount: suUsed[p.id]?.amt || 0 }))), hue = s.pay ? 'Food' : 'Transport';
        return `<div class="pkhero" style="${ui.dye(hue)}">${ui.silk(hue)}<div><p>${s.pay ? 'Sent' : 'Received'} in December</p><p class="num n44 mt4 tn">${money(out)}</p><div class="two"><p>Payments<br><b class="b tn">${now.length}</b></p><p>Free to use<br><b class="b tn">${money(out - used)}</b></p></div></div></div>`; }), hint: 'Name, category or amount',
      sub: p => (!suUsed[p.id] ? `${p.category || 'Not sorted yet'} · ${p.time}` : suLeft(p) ? `${money(suLeft(p))} left to use` : `All used on ${suUsed[p.id].on}`),
      onChange(chosen) {
        const spent = chosen.filter(p => !suLeft(p));
        if (spent.length) { say(`Already used for the ${suUsed[spent[0].id].on} settle-up`); return queueMicrotask(() => api.set(chosen.filter(p => suLeft(p)).map(p => p.id))); }
        const sum = chosen.reduce((t, p) => t + suLeft(p), 0), have = suSum(s.parts.filter(x => x.k !== 'pay')), diff = sum + have - s.target;
        total.innerHTML = money(sum); meter.innerHTML = ui.meter((sum + have) / s.target);
        state.textContent = ''; state.innerHTML = !chosen.length ? (have ? `${money(have)} is already added in other parts.` : 'Tick one or more payments.')
          : diff < 0 ? `${money(-diff)} short. Add the rest next.` : diff ? `${money(diff)} more than needed. Next, use only part.` : 'Covers it exactly.';
        cta.textContent = !chosen.length ? (s.parts.length ? 'Back to the parts' : 'Choose a payment') : `Use ${chosen.length === 1 ? 'this payment' : `${chosen.length} payments`}`;
        cta.disabled = !chosen.length && !s.parts.length;
        for (const r of sug.querySelectorAll('[data-id]')) { const on = chosen.some(p => p.id === r.dataset.id), m = r.querySelector('.ck'); m.setAttribute('aria-checked', on); m.setAttribute('aria-label', on ? 'Chosen' : 'Not chosen'); }
        if (first) first = false; else at().ids = chosen.map(p => p.id);
      },
    });
    at().api = api; at().rows = rows;
    if (like()) { el.querySelector('[data-pk] [data-days]').before(sug); sug.classList.add('su-like'); }
    // Suggestions step aside while you search or filter.
    const host = el.querySelector('[data-pk]'), tidy = () => { sug.hidden = !!host.querySelector('input[type=search]').value.trim() || !!host.querySelector('[data-f="clear"]'); };
    host.addEventListener('input', tidy, true); host.addEventListener('click', () => setTimeout(tidy));
  };

  const draw = () => {
    const v = at().v;
    el.innerHTML = views[v]();
    if (v === 'pick') pickView();
    if (v === 'amount') { suPad(el, s.target); amount(s.target); }
    if (v === 'edit') { const x = at().x; at().val = x.amt; suPad(el, x.amt); editAmount(x.amt); }
    Silk.soon();
  };
  const amount = paise => {
    s.target = paise; const d = s.due - paise;
    el.querySelector('[data-state]').innerHTML = !paise ? 'Enter an amount above zero.' : d > 0 ? `Out of ${money(s.due)}. ${money(d)} stays open.` : d < 0 ? `${money(-d)} more than the ${money(s.due)} due. You will be asked about it.` : `${s.pay ? 'You owe' : `${s.first} owes`} ${money(s.due)}. This settles it.`;
    el.querySelector('[data-su="how"]').disabled = !paise;
  };
  const editAmount = paise => {
    const x = at().x, max = x.k === 'pay' ? suLeft(x.p) : Infinity; at().val = paise;
    el.querySelector('[data-state]').innerHTML = !paise ? 'Enter an amount above zero.' : paise > max ? `This payment has only ${money(max)} to use.` : x.k === 'pay' && paise < max ? `${money(max - paise)} of it is not used here.` : '';
    el.querySelector('[data-su="save"]').disabled = !paise || paise > max;
  };
  const addOwn = (k, via) => {
    const i = k === 'cash' ? s.parts.findIndex(x => x.k === 'cash') : -1;
    if (at().v === 'other') stack.pop();
    if (at().v === 'pick' && stack.length > 1) stack.pop();
    if (at().v !== 'parts') stack.push({ v: 'parts' });
    if (i >= 0) { say('Cash is already a part. Change its amount.'); return to({ v: 'edit', i, x: { ...s.parts[i] } }); }
    to({ v: 'edit', i: null, x: { k, via, amt: Math.max(0, s.target - suSum(s.parts)) } });
  };

  el.addEventListener('amount', e => (at().v === 'amount' ? amount(e.detail) : at().v === 'edit' && editAmount(e.detail)));
  el.addEventListener('input', e => { const f = e.target.closest('.fd input'); if (!f) return; if (at().v === 'extra') s.why = f.value; else s.note = f.value; });
  el.addEventListener('click', e => {
    const b = e.target.closest('[data-su]'); if (!b || !el.contains(b)) return;
    const act = b.dataset.su, i = +b.dataset.i;
    if (act === 'back') back();
    else if (act === 'who' || act === 'how' || act === 'other') to({ v: act });
    else if (act === 'person') { if (b.dataset.id !== s.id) start(b.dataset.id); else stack.pop(); draw(); }
    else if (act === 'cash') { s.parts = [{ k: 'cash', amt: s.target }]; changed(); to({ v: 'parts' }); }
    else if (act === 'mix') { s.parts = []; changed(); to({ v: 'parts' }); }
    else if (act === 'link') to({ v: 'pick' });
    else if (act === 'sug') { const ids = at().api.picked().map(p => p.id), id = b.dataset.id; at().api.set(ids.includes(id) ? ids.filter(x => x !== id) : [...ids, id]); }
    else if (act === 'picked') { take(at().api.picked()); if (stack.length > 1) stack.pop(); if (at().v !== 'parts') stack.push({ v: 'parts' }); draw(); }
    else if (act === 'newcash') addOwn('cash');
    else if (act === 'newUPI' || act === 'newBank') addOwn('hand', act === 'newUPI' ? 'UPI' : 'Bank transfer');
    else if (act === 'restcash') { const c = s.parts.find(x => x.k === 'cash'), rest = s.target - suSum(s.parts); if (c) c.amt += rest; else s.parts.push({ k: 'cash', amt: rest }); changed(); draw(); }
    else if (act === 'edit') to({ v: 'edit', i, x: { ...s.parts[i] } });
    else if (act === 'fill') { suPad(el, +b.dataset.v); editAmount(+b.dataset.v); }
    else if (act === 'save') { const x = { ...at().x, amt: at().val }; if (at().i == null) s.parts.push(x); else s.parts[at().i] = x; changed(); back(); }
    else if (act === 'all') { s.parts[i].amt = suLeft(s.parts[i].p); changed(); draw(); }
    else if (act === 'drop') {
      const [gone] = s.parts.splice(i, 1), parts = s.parts; changed();
      if (at().v === 'edit') stack.pop(); draw();
      say('Part removed', { label: 'Undo', run: () => { if (s.parts !== parts) return; parts.splice(i, 0, gone); changed(); draw(); } });
    }
    else if (act === 'over') { s.over = b.dataset.v; draw(); }
    else if ((act === 'confirm' || act === 'use') && at().v === 'parts' && suSum(s.parts) > s.due) to({ v: 'extra' });
    else if (act === 'confirm') { s.edit = ''; to({ v: 'confirm' }); }
    else if (act === 'when') pickDate({ from: dateDay(), title: 'When was it?' }, n => { s.date = n; draw(); });
    else if (act === 'note') { s.edit = s.edit === act ? '' : act; draw(); }
    else if (act === 'record') to({ v: 'done' });
    else if (act === 'undo') { back(); say('Settle-up removed. Nothing is recorded.'); }
    else if (act === 'use') {
      suCarry = { id: s.id, parts: s.parts, over: s.over, why: s.why };
      splitsWho = s.id; splitsLinked = s.parts.find(x => x.k === 'pay')?.p.id || null;
      ctx.go('settle'); say('Added to the settle-up');
    }
  });
  draw();
}

BY_ID.settle.alts.push({ name: 'Built from parts', note: 'Pick several payments, use all or part of each, add cash for the rest, then check before recording.', cls: 'fixed',
  css: suCss,
  html: () => '',
  mount(el, ctx) { suFlow(el, ctx); } });

BY_ID['settle-payment'].alts.push({ name: 'Tick and total', note: 'Suggested first, tick several, watch the total, then use all or part of each.',
  css: `flex: 1; min-height: 0; padding-bottom: 20px; ${suCss}`,
  html: () => '',
  mount(el, ctx) { suFlow(el, ctx, { sheet: true, like: false }); } });

BY_ID['settle-payment'].alts.push({ name: 'Like All transactions', note: 'The same card, search, dates, filters and day blocks as All transactions, with ticks and a running total. Settle up uses it too.', fresh: true,
  css: `flex: 1; min-height: 0; padding-bottom: 20px; ${suCss}`,
  html: () => '',
  mount(el, ctx) { suFlow(el, ctx, { sheet: true, like: true }); } });

/* ---------- several receipt photos ---------- */
const suPaper = inner => `<div style="${isPaper() ? 'background:var(--raised);color:var(--ink);border:1px solid var(--line)' : 'background:var(--ink);color:var(--page)'};padding:24px 22px;font:400 13px/1.5 ui-monospace,Menlo,monospace;border-radius:3px">${inner}</div>`;
const suLine = (a, b, css = '') => `<div style="display:flex;justify-content:space-between;gap:12px;padding:3px 0;${css}"><span>${a}</span><span>${b}</span></div>`;
const suRule = '<div style="border-top:1.5px dashed currentColor;opacity:.4;margin:10px 0"></div>';
const suSlip = () => suPaper(`<div style="text-align:center"><b style="font-size:16px">Card slip</b><br>Sea Breeze Shack<br>20 Dec 2026, 9:16 pm</div>${suRule}${suLine('Card', '•••• 7710')}${suLine('Auth code', '084219')}${suLine('Type', 'Sale')}${suRule}${suLine('Amount', money(SPLITS[0].total), 'font-size:18px;font-weight:700')}${suRule}<div style="text-align:center;padding:14px 0 0">Approved<br>Customer copy</div>`);
const suMenu = () => suPaper(`<div style="text-align:center"><b style="font-size:16px">Menu</b><br>Sea Breeze Shack</div>${suRule}${splitsItems.map(([n, v]) => suLine(n.replace(/ x\d/, ''), Math.round(v / 100 / (+n.split(' x')[1] || 1)))).join('')}${suRule}<div style="text-align:center">Taxes extra</div>`);
const suShots = () => [{ t: 'Bill', draw: splitsReceipt }, { t: 'Card slip', draw: suSlip }, { t: 'Menu', draw: suMenu }];

BY_ID['photo-view'].alts.push({ name: 'The pile', note: 'Several receipts on the table: swipe, zoom, add, remove with undo, choose the first one.', cls: 'full',
  css: `height: 100%; position: relative; color: #140a04;
    > canvas.silk { position: absolute; inset: 0; }
    .in { position: relative; height: 100%; display: flex; flex-direction: column; padding: 54px 20px 24px; }
    header { color: #140a04; }
    .deck { gap: 0; padding: 0; flex: 1; min-height: 0; display: flex; overflow-x: auto; scroll-snap-type: x mandatory; scrollbar-width: none; margin-inline: -20px; }
    .deck > button { flex: 0 0 100%; scroll-snap-align: center; overflow: hidden; display: grid; grid-template-columns: 100%; place-content: center; padding: 0 34px; touch-action: pan-x; cursor: zoom-in; user-select: none; }
    .deck > button > div { transition: transform .2s; }
    .deck img { width: 100%; max-height: 100%; object-fit: contain; display: block; pointer-events: none; }
    .deck.big { overflow: hidden; } .deck.big > button { touch-action: none; cursor: grab; } .deck.big > button > div { transition: none; }
    .nav2 { display: flex; justify-content: center; align-items: center; gap: 8px; min-height: 44px; font-weight: 500; font-size: 15px; } .nav2 .ib:disabled { opacity: .3; }
    .strip { display: flex; gap: 8px; overflow-x: auto; scrollbar-width: none; margin-inline: -20px; padding: 4px 20px; }
    .th { flex: none; width: 56px; height: 68px; border-radius: 10px; overflow: hidden; position: relative; border: 2px solid transparent; }
    .th[aria-current=true] { border-color: #140a04; }
    .th > span { position: absolute; top: 2px; left: 3px; width: 280px; transform: scale(.165); transform-origin: 0 0; pointer-events: none; }
    .th > img { width: 100%; height: 100%; object-fit: cover; display: block; }
    .add { flex: none; width: 56px; height: 68px; border-radius: 10px; border: 1.5px dashed #140a04; display: grid; place-items: center; }
    .card { background: var(--page); color: var(--ink); padding: 8px 8px 8px 20px; margin-top: 8px; min-height: 68px; flex: none; }
    .none { margin: auto 0; text-align: center; }
    .none .btn { background: #140a04; border-color: #140a04; color: var(--dye2); }`,
  html: () => `<div style="position:absolute;inset:0;${ui.dye('Food')}background:var(--dye2)">${ui.silk('Food')}</div><div class="in" style="${ui.dye('Food')}"></div>`,
  mount(el) {
    const box = el.querySelector('.in');
    let list = suShots(), now = 0, z = { s: 1, x: 0, y: 0 };
    const pic = p => (p.url ? `<img src="${esc(p.url)}" alt="${p.t}">` : p.draw());
    const draw = () => {
      z = { s: 1, x: 0, y: 0 };
      now = Math.max(0, Math.min(now, list.length - 1));
      box.innerHTML = `${splitsPhotoTop(list.length ? `${list[now].t}` : 'Receipt photos')}
        ${list.length ? `<div class="deck x">${list.map((p, i) => `<button data-shot="${i}" aria-label="Zoom ${p.t}, photo ${i + 1} of ${list.length}"><div>${pic(p)}</div></button>`).join('')}</div>
        <div class="nav2"><button class="ib" data-ph="prev" aria-label="Previous photo">${ui.icon('back')}</button><span class="tn" data-count></span><button class="ib" data-ph="next" aria-label="Next photo">${ui.icon('next')}</button></div>`
        : `<div class="none"><p class="say">No photos yet</p><p class="mt12" style="font-size:15px">Add the bill so everyone can check it.</p><div class="mt24"><button class="btn" data-ph="add">Add photos</button></div></div>`}
        ${list.length ? `<div class="strip">${list.map((p, i) => `<button class="th" data-ph="to" data-i="${i}" aria-label="${p.t}">${p.url ? pic(p) : `<span>${pic(p)}</span>`}</button>`).join('')}<button class="add" data-ph="add" aria-label="Add photos">${ui.icon('plus')}</button></div>
        <div class="card fx bt g8"><span class="f1" data-pos></span><button class="btn text sm" data-ph="first">Make first</button><button class="ib" data-ph="drop" aria-label="Remove this photo">${ui.icon('trash')}</button></div>`
        : `<button class="card fx bt" data-go="split-detail" style="padding:14px 20px"><b class="b">Back to the split</b>${ui.icon('next', 1)}</button>`}`;
      const deck = box.querySelector('.deck');
      if (!deck) return;
      // Shrinks a drawn receipt that is taller than the room it has.
      for (const b of deck.children) { const d = b.firstElementChild; d.dataset.fit = Math.min(1, (b.clientHeight - 16) / d.offsetHeight || 1); }
      put(); deck.scrollLeft = now * deck.clientWidth; mark();
      deck.onscroll = () => { const i = Math.round(deck.scrollLeft / deck.clientWidth); if (i !== now && list[i]) { now = i; mark(); } };
      wireZoom(deck);
    };
    const put = () => box.querySelectorAll('[data-shot] > div').forEach((d, i) => { const big = i === now && z.s > 1; d.style.transform = `translate(${big ? z.x : 0}px, ${big ? z.y : 0}px) scale(${d.dataset.fit * (big ? z.s : 1)})`; });
    const mark = () => {
      box.querySelector('header b').textContent = list[now].t;
      box.querySelector('[data-count]').textContent = z.s > 1 ? 'Tap to zoom out' : `${now + 1} of ${list.length}`;
      box.querySelector('[data-pos]').innerHTML = `<b class="b">${now ? `Photo ${now + 1}` : 'First photo'}</b><br><span class="s">${now ? 'Shown after the first' : 'Shown on the split'}</span>`;
      box.querySelector('[data-ph="first"]').hidden = !now;
      box.querySelector('[data-ph="prev"]').disabled = !now;
      box.querySelector('[data-ph="next"]').disabled = now === list.length - 1;
      box.querySelectorAll('.th').forEach((t, i) => t.setAttribute('aria-current', i === now));
    };
    const zoom = s => { const deck = box.querySelector('.deck'); z = { s: Math.max(1, Math.min(3, s)), x: s > 1 ? z.x : 0, y: s > 1 ? z.y : 0 }; deck.classList.toggle('big', z.s > 1); put(); mark(); };
    const show = i => { now = i; zoom(1); box.querySelector('.deck').scrollLeft = i * box.querySelector('.deck').clientWidth; };
    /** Tap zooms, two fingers pinch, a drag moves a zoomed photo or (with a mouse) turns to the next one. */
    const wireZoom = deck => {
      const down = new Map(); let from = null, moved = false;
      const gap = () => { const [a, b] = [...down.values()]; return Math.hypot(a.clientX - b.clientX, a.clientY - b.clientY); };
      deck.onpointerdown = e => { down.set(e.pointerId, e); if (down.size === 1) moved = false; from = { x: e.clientX - z.x, y: e.clientY - z.y, start: e.clientX, y0: e.clientY, gap: down.size === 2 ? gap() : 0, s: z.s }; };
      deck.onpointermove = e => {
        if (!down.has(e.pointerId)) return; down.set(e.pointerId, e);
        if (Math.hypot(e.clientX - from.start, e.clientY - from.y0) > 8) moved = true;
        if (down.size === 2 && from.gap) { moved = true; zoom(from.s * gap() / from.gap); }
        else if (z.s > 1) { z.x = e.clientX - from.x; z.y = e.clientY - from.y; put(); }
      };
      deck.onpointerup = deck.onpointercancel = e => {
        if (!down.delete(e.pointerId) || e.type !== 'pointerup' || down.size) return;
        const by = e.clientX - from.start;
        if (e.pointerType === 'mouse' && z.s === 1 && Math.abs(by) > 50 && list[now - Math.sign(by)]) show(now - Math.sign(by));
      };
      deck.onclick = e => {
        if (moved) return;
        if (z.s > 1) return zoom(1);
        const r = deck.getBoundingClientRect(); // the tapped spot stays under the finger
        z.x = r.left + r.width / 2 - e.clientX; z.y = r.top + r.height / 2 - e.clientY; zoom(2);
      };
    };
    box.addEventListener('click', e => {
      const b = e.target.closest('[data-ph]'); if (!b) return;
      const act = b.dataset.ph;
      if (act === 'prev' || act === 'next') show(now + (act === 'next' ? 1 : -1));
      else if (act === 'to') show(+b.dataset.i);
      else if (act === 'add') choosePhotos(urls => { now = list.length; list.push(...urls.map((url, i) => ({ t: `Photo ${list.length + i + 1}`, url }))); draw(); say(urls.length > 1 ? `${urls.length} photos added` : 'Photo added'); }, true);
      else if (act === 'first') { list.unshift(...list.splice(now, 1)); now = 0; draw(); say('Now the first photo'); }
      else if (act === 'drop') {
        const at = now, [gone] = list.splice(at, 1); draw();
        say('Photo removed', { label: 'Undo', run: () => { list.splice(at, 0, gone); now = at; draw(); } });
      }
    });
    draw();
  } });
