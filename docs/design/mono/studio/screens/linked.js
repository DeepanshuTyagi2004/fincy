// Linked payments, rules and recurring.
const linkedOf = (name, days) => PAYMENTS.filter(p => p.name === name && days.includes(p.day)).sort((a, b) => a.day - b.day || b.kind.localeCompare(a.kind));
const LINKED_ASK = [
  { id: 'myntra', name: 'Myntra', why: 'Bought, then part came back', rows: linkedOf('Myntra', [12, 14]), range: '12 to 14 Dec' },
  { id: 'chaayos', name: 'Chaayos', why: 'Three small payments in a week', rows: linkedOf('Chaayos', [15, 18, 22]), range: '15 to 22 Dec' },
  { id: 'uber', name: 'Uber', why: 'Three rides close together', rows: linkedOf('Uber', [18, 22, 23]), range: '18 to 23 Dec' },
];
const linkedRiya = { id: 'riya', name: 'Riya Shah', rows: linkedOf('Riya Shah', [9]), range: '9 Dec', to: 'linked-group' };
const linkedRides = { id: 'rapido', name: 'Rapido', rows: linkedOf('Rapido', [17, 21, 23]), range: '17 to 23 Dec', to: 'linked-clubbed' };
const LINKED_DONE = [linkedRiya, linkedRides];

const linkedNet = rows => rows.reduce((t, p) => t + (p.kind === 'received' ? p.amount : -p.amount), 0);
const linkedSum = (rows, kind) => rows.filter(p => p.kind === kind).reduce((t, p) => t + p.amount, 0);
const linkedSide = n => n > 0 ? 'net received' : n < 0 ? 'net paid' : 'settled';
const linkedSigned = n => (n > 0 ? '+' : n < 0 ? '−' : '') + money(Math.abs(n));
const linkedVerb = p => p.kind === 'received' ? 'Received' : 'Paid';
const linkedWhen = p => `${p.day} Dec · ${p.time}`;
const linkedTile = (g, cls = '') => g.rows[0].logo ? ui.tile(g.rows[0], cls) : ui.tile({ name: g.name }, 'face ' + cls);
const linkedCount = rows => `${rows.length} payments`;
const linkedMember = (p, o = {}) => ui.row({ tile: ui.tile(p.logo ? p : { name: p.name }, p.logo ? '' : 'face'), title: `${linkedVerb(p)} ${p.kind === 'received' ? 'from' : 'to'} ${p.name}`, sub: linkedWhen(p), end: signed(p), open: 'dlg-open-linked', ...o });
const linkedGroupRow = g => ui.row({ tile: linkedTile(g), title: g.name, sub: `${linkedCount(g.rows)} · ${g.range}`, end: money(Math.abs(linkedNet(g.rows))), endSub: linkedSide(linkedNet(g.rows)), go: g.to || 'linked-review' });
/** A silk panel with dark words on it. */
const linkedSilk = (cat, inner, cls = '') => `<section class="lsilk ${cls}" style="${ui.dye(cat)}">${ui.silk(cat)}<div>${inner}</div></section>`;
const linkedSilkCss = `.lsilk { position: relative; overflow: hidden; border-radius: var(--r-card); background: var(--dye2); color: #140a04; --ink: #140a04; --page: var(--dye2); --soft: #140a04; --line: #140a0440; --faint: #140a0470; --press: #140a041a; } .lsilk > canvas { position: absolute; inset: 0; } .lsilk > div { position: relative; padding: 20px; height: 100%; display: flex; flex-direction: column; } .lsilk .btn.full { background: #140a04; border-color: #140a04; color: var(--dye2); }`;

/* ---------- review: one engine, four looks ---------- */
function linkedReview(el, { say }, view, done) {
  const spot = el.querySelector('[data-deck]');
  let at = 0, one = 0, apart = 0, out = new Set();
  const paint = () => {
    const g = LINKED_ASK[at];
    spot.innerHTML = g ? view(g, at, g.rows.filter(p => !out.has(p.id)), out) : done(one, apart);
    Silk.soon();
    if (!g) return;
    spot.querySelectorAll('[data-tick]').forEach(b => b.onclick = e => { e.stopPropagation(); out.has(b.dataset.tick) ? out.delete(b.dataset.tick) : out.add(b.dataset.tick); paint(); });
    spot.querySelectorAll('[data-answer]').forEach(b => b.onclick = () => { const yes = b.dataset.answer === 'one'; yes ? one++ : apart++; at++; out = new Set(); paint(); say(yes ? `${g.name} counted as one` : `${g.name} kept apart`); });
  };
  paint();
}
const linkedAnswers = (kept, cls = '') => `<div class="fx g8 ${cls}"><button class="btn line f" data-answer="apart">Keep apart</button><button class="btn full f" data-answer="one"${kept.length < 2 ? ' disabled' : ''}>${kept.length < 2 ? 'Pick 2 or more' : `Count ${kept.length} as one`}</button></div>`;
const linkedDone = (one, apart) => `<div class="col mid" style="min-height:560px;justify-content:center;align-items:center"><p class="say">All linked payments reviewed</p><p class="p mt12">${one} counted as one · ${apart} kept apart</p><div class="mt24" style="align-self:stretch">${ui.btn('Done', { kind: 'full', wide: 1, go: 'linked' })}</div></div>`;
const linkedTickRow = (p, out) => `<div class="fx g12 ltick ${out.has(p.id) ? 'off' : ''}"><button class="ck" role="checkbox" aria-checked="${!out.has(p.id)}" aria-label="Include ${p.name}, ${linkedWhen(p)}" data-tick="${p.id}">${ui.icon('check')}</button><span class="f1"><b class="b">${linkedVerb(p)}</b><br><span class="s">${linkedWhen(p)}</span></span><b class="b tn">${signed(p)}</b></div>`;
const linkedTickCss = `.ltick { min-height: 64px; border-top: 1px solid var(--line); } .ltick.off > span, .ltick.off > b { opacity: .42; }`;

/* ---------- linked list ---------- */
screen('linked', {
  title: 'Linked payments', group: 'Linked, rules and recurring', from: 'transactions',
  alts: [
    { name: 'Waiting first', note: 'The first suggestion asks you; the rest wait as quiet lines.',
      html: () => { const [a, ...rest] = LINKED_ASK; return `${ui.top('Linked payments')}<p class="p">Counted on their own until you decide.</p>
        <div class="mt16">${ui.ask('Linked', `<b class="b">${a.name}, ${a.range}</b><p class="num n60" style="margin-top:44px">${money(Math.abs(linkedNet(a.rows)))}</p><p class="p mt8">${a.why}. You paid ${money(linkedSum(a.rows, 'spent'))} and got ${money(linkedSum(a.rows, 'received'))} back.</p><div class="fx g8 mt16">${ui.btn('Count as one', { kind: 'full', flex: 1, small: 1, say: 'Myntra counted as one' })}${ui.btn('Keep apart', { small: 1, say: 'Kept apart' })}</div>`)}</div>
        ${ui.sec('Also waiting', { label: 'Review all 3', go: 'linked-review' })}${rest.map(linkedGroupRow).join('')}
        ${ui.sec('Counted as one')}${LINKED_DONE.map(linkedGroupRow).join('')}`; } },
    { name: 'Silk count', note: 'How many are waiting comes first, with one button to go through them.',
      css: `${linkedSilkCss} .lsilk { height: 340px; margin: 4px -8px 0; } .waitx { display: flex; flex-direction: column; justify-content: space-between; width: 200px; height: 168px; padding: 16px; border-radius: var(--r-card); border: 1px solid var(--line); text-align: left; }`,
      html: () => `${ui.top('Linked payments')}${linkedSilk('Linked', `<p class="num" style="font-size:112px">3</p><p class="say m mt8">sets of payments look like one</p><p class="mt8" style="font-size:15px">Your totals do not change until you say so.</p><div class="grow">${ui.btn('Review them', { kind: 'full', wide: 1, go: 'linked-review' })}</div>`)}
        <div class="x mt16">${LINKED_ASK.map(g => `<button class="waitx" data-go="linked-review">${linkedTile(g)}<span><b class="b">${g.name}</b><br><span class="s">${g.rows.length} payments · ${money(Math.abs(linkedNet(g.rows)))}</span></span></button>`).join('')}</div>
        ${ui.sec('Counted as one')}${LINKED_DONE.map(linkedGroupRow).join('')}` },
    { name: 'Open ledger', note: 'Every payment in every set is visible, with its net ruled off.',
      css: `.set { border-top: 1.5px solid var(--ink); padding-top: 4px; margin-top: 20px; } .ln { display: grid; grid-template-columns: 56px 1fr auto; gap: 8px; min-height: 30px; align-items: center; font-size: 15px; border-bottom: 1px solid var(--line); } .net { display: flex; align-items: center; gap: 8px; min-height: 52px; }`,
      html: () => { const block = (g, ask) => `<section class="set"><button class="fx bt g12" style="width:100%;min-height:44px" data-go="${g.to || 'linked-review'}"><b class="b">${g.name}</b><span class="s f1">${g.range}</span>${ui.icon('next', 1)}</button>${g.rows.map(p => `<div class="ln tn"><span class="soft">${p.day} Dec</span><span>${linkedVerb(p)}</span><span>${signed(p)}</span></div>`).join('')}<div class="net tn"><span class="f1"><b class="b">${linkedSigned(linkedNet(g.rows))}</b> <span class="s">net</span></span>${ask ? ui.btn('Apart', { small: 1, say: 'Kept apart' }) + ui.btn('Count as one', { small: 1, say: g.name + ' counted as one' }) : '<span class="s">Counted once</span>'}</div></section>`;
        return `${ui.top('Linked payments', { actions: ui.ib('next', 'Review one by one', { go: 'linked-review' }) })}<p class="s">3 to decide, 2 counted as one</p>${LINKED_ASK.map(g => block(g, true)).join('')}<h2 class="mt36">Counted as one</h2>${LINKED_DONE.map(g => block(g)).join('')}`; } },
    { name: 'One up', note: 'One suggestion fills the screen; counted sets are tucked below.', cls: 'fixed',
      css: `.mid_ { flex: 1; display: flex; flex-direction: column; justify-content: center; align-items: center; text-align: center; } .pair { display: flex; align-items: center; justify-content: center; margin-bottom: 20px; }`,
      html: () => `${ui.top('Linked payments')}<div data-one></div>`,
      mount(el, { say }) {
        const spot = el.querySelector('[data-one]'); spot.style.cssText = 'flex:1;display:flex;flex-direction:column;min-height:0';
        let at = 0; const left = [...LINKED_ASK];
        const paint = () => {
          const g = left[at];
          spot.innerHTML = `<div class="mid_">${g ? `<div class="pair">${linkedTile(g, 'lg')}</div><p class="b">${g.name}</p><p class="num mt16" style="font-size:80px">${money(Math.abs(linkedNet(g.rows)))}</p><p class="soft mt8">${linkedSide(linkedNet(g.rows))} · ${g.range}</p><p class="p mt16">${g.rows.map(p => signed(p)).join(', ')}</p><button class="go mt8" data-go="linked-review">See the payments</button>` : '<p class="say">All decided</p>'}</div>
            ${g ? `<div class="fx g8">${ui.btn('Keep apart', { flex: 1, cls: 'ans' })}${ui.btn('Count as one', { kind: 'full', flex: 1, cls: 'ans yes' })}</div>` : ''}
            <div class="fx bt mt12" style="min-height:44px">${left.length > 1 ? `<button class="go skip">${at + 1} of ${left.length}, next</button>` : '<span></span>'}<button class="go" data-go="linked-group">2 counted as one</button></div>`;
          spot.querySelectorAll('.ans').forEach(b => b.onclick = () => { left.splice(at, 1); at = at % (left.length || 1); paint(); say(b.classList.contains('yes') ? `${g.name} counted as one` : `${g.name} kept apart`); });
          const skip = spot.querySelector('.skip'); if (skip) skip.onclick = () => { at = (at + 1) % left.length; paint(); };
        };
        paint();
      } },
  ],
});

/* ---------- review ---------- */
screen('linked-review', {
  title: 'Review linked payments', group: 'Linked, rules and recurring', from: 'linked',
  alts: [
    { name: 'Tick and count', note: 'Untick what does not belong and the net follows.',
      css: linkedTickCss,
      html: () => `${ui.top('Review linked payments')}<div data-deck></div>`,
      mount(el, c) {
        linkedReview(el, c, (g, i, kept, out) => `${ui.steps(i + 1, 3)}<div class="fx g12 mt24">${linkedTile(g)}<span><b class="b">${g.name}</b><br><span class="s">${g.why}</span></span></div>
          <p class="num n74 mt24">${money(Math.abs(linkedNet(kept)))}</p><p class="soft mt8">${linkedSide(linkedNet(kept))} · ${kept.length} payments · ${g.range}</p>
          <div class="mt24">${g.rows.map(p => linkedTickRow(p, out)).join('')}</div>
          <div style="position:sticky;bottom:0;padding:16px 0 0;background:var(--page)">${linkedAnswers(kept)}</div>`, linkedDone);
      } },
    { name: 'Card pile', note: 'A silk card per set; answer and the next one comes up.',
      css: `${linkedSilkCss} ${linkedTickCss} .pile { position: relative; isolation: isolate; padding-bottom: 12px; } .pile::after { content: ''; position: absolute; inset: auto 16px 0; height: 40px; border-radius: 0 0 var(--r-card) var(--r-card); background: var(--faint); z-index: -1; } .lsilk { min-height: 510px; } .lsilk > div { min-height: 510px; }`,
      html: () => `${ui.top('Review linked payments')}<div data-deck></div>`,
      mount(el, c) {
        linkedReview(el, c, (g, i, kept, out) => `<div class="pile">${linkedSilk('Linked', `<div class="fx bt"><b class="b">${g.name}</b><span class="b">${i + 1} of 3</span></div><p class="say m" style="margin-top:36px">${g.why}</p><p class="num n74 mt16">${money(Math.abs(linkedNet(kept)))}</p><p class="mt8" style="font-size:15px">${linkedSide(linkedNet(kept))} if counted as one</p><div class="grow" style="padding-top:20px">${g.rows.map(p => linkedTickRow(p, out)).join('')}</div>`)}</div>${linkedAnswers(kept, 'mt16')}`, linkedDone);
      } },
    { name: 'All together', note: 'Decide every set on one page, then save once.',
      css: `.set { border-top: 1.5px solid var(--ink); padding: 12px 0 20px; } .ln { display: flex; justify-content: space-between; gap: 8px; min-height: 28px; align-items: center; font-size: 15px; border-bottom: 1px solid var(--line); }`,
      html: () => `${ui.top('Review linked payments')}<p class="s">Count as one shows only the net in your totals.</p><div class="mt16">${LINKED_ASK.map(g => `<section class="set"><div class="fx bt g12"><span><b class="b">${g.name}</b><br><span class="s">${g.range}</span></span><span class="end tn"><b class="b">${money(Math.abs(linkedNet(g.rows)))}</b><br><span class="s">${linkedSide(linkedNet(g.rows))}</span></span></div><div class="mt8">${g.rows.map(p => `<div class="ln tn"><span class="soft">${linkedWhen(p)}</span><span>${signed(p)}</span></div>`).join('')}</div><div class="mt12">${ui.seg(['Count as one', 'Keep apart'], g.id === 'uber' ? 1 : 0, { wide: 1 })}</div></section>`).join('')}</div>${ui.foot(ui.btn('Save answers', { kind: 'full', wide: 1, go: 'linked', say: 'Answers saved' }))}` },
    { name: 'Before and after', note: 'Tap the version of your month that is true.', cls: 'fixed',
      css: `[data-deck] { flex: 1; display: flex; flex-direction: column; min-height: 0; } .half { flex: 1; min-height: 0; display: flex; flex-direction: column; justify-content: center; align-items: center; text-align: center; border-radius: var(--r-card); width: 100%; } .half.a { border: 1px solid var(--faint); } .half.b_ { background: var(--ask); color: var(--ask-ink); margin-top: 12px; }`,
      html: () => `${ui.top('Review linked payments')}<div data-deck></div>`,
      mount(el, c) {
        linkedReview(el, c, (g, i) => `<p class="mid soft">${g.name} · ${g.range} · ${i + 1} of 3</p>
          <button class="half a mt16" data-answer="apart"><span>Keep apart</span><span class="mt12" style="display:block">${g.rows.map(p => `<span class="num n32" style="display:block;margin-top:6px">${signed(p)}</span>`).join('')}</span><span class="s mt12">${linkedCount(g.rows)}, each counted</span></button>
          <button class="half b_" data-answer="one"><span>Count as one</span><span class="num mt16" style="font-size:72px">${money(Math.abs(linkedNet(g.rows)))}</span><span class="mt12" style="font-size:13px">${linkedSide(linkedNet(g.rows))}, one payment</span></button>`, linkedDone);
      } },
    { name: 'Swipe to decide', note: 'Swipe a set right to count it as one or left to keep it apart, with undo.',
      css: `${linkedTickCss} .deck { position: relative; margin-top: 12px; border: 1px solid var(--line); border-radius: var(--r-card); padding: 16px 16px 4px; background: var(--page); user-select: none; cursor: grab; } .stamp { position: absolute; top: 16px; right: 16px; padding: 6px 12px; border-radius: var(--r-ctl); background: var(--ink); color: var(--page); font-size: 13px; font-weight: 600; opacity: 0; pointer-events: none; } .deck[data-lean=yes] .stamp.y, .deck[data-lean=no] .stamp.n { opacity: 1; } .last { display: flex; align-items: center; justify-content: space-between; gap: 12px; min-height: 44px; margin-top: 8px; font-size: 15px; } .last button { min-height: 44px; min-width: 56px; text-decoration: underline; text-underline-offset: 4px; font-weight: 500; } .done { display: flex; justify-content: space-between; align-items: center; gap: 12px; min-height: 64px; border-top: 1px solid var(--line); }`,
      html: () => `${ui.top('Review linked payments')}<div data-deck></div>`,
      mount(el, { say }) {
        const spot = el.querySelector('[data-deck]'), past = []; // past: {g, yes, out}
        let out = new Set();
        const said = a => `${a.g.name} ${a.yes ? 'counted as one' : 'kept apart'}`;
        const undo = () => { const a = past.pop(); out = a.out; paint(); };
        const paint = () => {
          const at = past.length, g = LINKED_ASK[at], last = at ? `<div class="last"><span>${said(past[at - 1])}</span><button data-undo>Undo</button></div>` : '<div class="last"><span class="soft">Nothing changes until you answer.</span></div>';
          if (g) {
            const kept = g.rows.filter(p => !out.has(p.id)), left = LINKED_ASK.length - at;
            spot.innerHTML = `${ui.steps(at + 1, LINKED_ASK.length)}<div class="last"><b class="b">${left} ${left === 1 ? 'set' : 'sets'} left</b>${at ? `<span class="f1 s" style="text-align:right">${said(past[at - 1])}</span><button data-undo>Undo</button>` : ''}</div>
              <article class="deck"><span class="stamp y">Count as one</span><span class="stamp n">Keep apart</span><div class="fx g12">${linkedTile(g)}<span><b class="b">${g.name}</b><br><span class="s">${g.why}</span></span></div>
              <p class="num n60 mt24">${money(Math.abs(linkedNet(kept)))}</p><p class="soft mt8">${linkedSide(linkedNet(kept))} · ${kept.length} ${kept.length === 1 ? 'payment' : 'payments'} · ${g.range}</p><div class="mt16">${g.rows.map(p => linkedTickRow(p, out)).join('')}</div></article>
              <div class="mt12">${ui.swipeHint('count as one', 'keep apart')}</div><div class="fx g8 mt8"><button class="btn line f" data-no>Keep apart</button><button class="btn full f" data-yes>${kept.length < 2 ? 'Pick 2 or more' : `Count ${kept.length} as one`}</button></div>`;
            const card = spot.querySelector('.deck'), answer = yes => { if (yes && kept.length < 2) return say('Pick 2 or more to count as one'); past.push({ g, yes, out }); out = new Set(); paint(); };
            const swipe = swipeAnswer(card, { yes: () => answer(true), no: () => answer(false), keep: true });
            spot.querySelector('[data-yes]').onclick = () => (kept.length < 2 ? answer(true) : swipe.yes()); spot.querySelector('[data-no]').onclick = swipe.no;
            spot.querySelectorAll('[data-tick]').forEach(b => b.onclick = e => { e.stopPropagation(); out.has(b.dataset.tick) ? out.delete(b.dataset.tick) : out.add(b.dataset.tick); paint(); });
          } else {
            const ones = past.filter(a => a.yes).length;
            spot.innerHTML = `<p class="say xl mt36">All ${past.length} reviewed</p><p class="p mt12">${ones} counted as one, ${past.length - ones} kept apart.</p><div class="mt24">${past.map(a => { const rows = a.g.rows.filter(p => !a.out.has(p.id)); return `<div class="done"><span class="fx g12">${linkedTile(a.g)}<span><b class="b">${a.g.name}</b><br><span class="s">${a.yes ? `${linkedCount(rows)} as one` : 'Kept apart'}</span></span></span><b class="b tn">${a.yes ? linkedSigned(linkedNet(rows)) : ''}</b></div>`; }).join('')}</div>${last}<div class="mt16">${ui.btn('Done', { kind: 'full', wide: 1, go: 'linked' })}</div>`;
          }
          const u = spot.querySelector('[data-undo]'); if (u) u.onclick = undo;
        };
        paint();
      } },
  ],
});

/* ---------- one group: Riya ---------- */
const linkedIn = linkedSum(linkedRiya.rows, 'received'), linkedOut = linkedSum(linkedRiya.rows, 'spent'), linkedLeft = linkedIn - linkedOut;
const linkedGroupActs = () => `${ui.btn('Add or remove payments', { wide: 1, open: 'linked-members' })}<div class="mid mt8">${ui.btn('Count separately', { kind: 'text', open: 'dlg-unlink-group' })}</div>`;
screen('linked-group', {
  title: 'Linked payments', group: 'Linked, rules and recurring', from: 'linked',
  alts: [
    { name: 'The sum', note: 'What counts in large type, the two payments under it.',
      html: () => `${ui.top('Linked payments')}<div class="fx g12 mt8">${ui.face('riya')}<b class="b">Riya Shah</b></div><p class="num n74 mt24">${money(linkedLeft)}</p><p class="soft mt8">net received · 2 payments · 9 Dec</p>
        <p class="p mt24">Counted once, as the net. The ${money(linkedOut)} you sent back is not spending.</p>
        ${ui.sec('Payments in this group')}${linkedRiya.rows.map(p => linkedMember(p)).join('')}<div class="mt36">${linkedGroupActs()}</div>` },
    { name: 'There and back', note: 'Silk carries the net; the money’s trip is drawn below.',
      css: `${linkedSilkCss} .lsilk { margin: 4px -8px 0; height: 300px; } .trip { display: flex; gap: 16px; width: 100%; text-align: left; } .trip > i { flex: none; width: 44px; display: flex; flex-direction: column; align-items: center; } .trip > i::after { content: ''; flex: 1; width: 1px; background: var(--faint); } .trip:last-child > i::after { display: none; }`,
      html: () => `${ui.top('Linked payments')}${linkedSilk('Linked', `<p class="b">Riya Shah</p><div class="grow"><p class="num" style="font-size:92px">${money(linkedLeft)}</p><p class="mt12">is what counts, as money received</p></div>`)}
        <div class="mt24">${linkedRiya.rows.map(p => `<button class="trip" data-open="dlg-open-linked"><i>${ui.tile({ icon: p.kind === 'received' ? 'income' : 'send' })}</i><span class="f1" style="padding-bottom:28px"><b class="b">${p.kind === 'received' ? 'Riya sent you' : 'You sent Riya'}</b><br><span class="s">${linkedWhen(p)}</span></span><b class="b tn">${signed(p)}</b></button>`).join('')}</div>
        <div class="mt8">${linkedGroupActs()}</div>` },
    { name: 'Working shown', note: 'In, out, left, and what changes in your totals.',
      css: `.tb { width: 100%; border-collapse: collapse; font-size: 15px; font-feature-settings: 'tnum'; } .tb th { font-size: 13px; font-weight: 400; color: var(--soft); text-align: right; padding: 8px 0; border-bottom: 1.5px solid var(--ink); } .tb td { text-align: right; height: 52px; border-bottom: 1px solid var(--line); } .tb :is(th, td):first-child { text-align: left; } .tb tr:last-child td { border-bottom: 1.5px solid var(--ink); font-weight: 500; } .tb td button { min-height: 50px; display: block; }`,
      html: () => `${ui.top('Linked payments')}<div class="fx bt g12 mt8"><div><h2>Riya Shah</h2><p class="s">9 Dec · counted once</p></div>${ui.face('riya')}</div>
        <table class="tb mt16"><tr><th>Payment</th><th>In</th><th>Out</th></tr>${linkedRiya.rows.map(p => `<tr><td><button data-open="dlg-open-linked">${linkedVerb(p)}<br><span class="s">${p.time}</span></button></td><td>${p.kind === 'received' ? money(p.amount) : ''}</td><td>${p.kind === 'spent' ? money(p.amount) : ''}</td></tr>`).join('')}<tr><td>Total</td><td>${money(linkedIn)}</td><td>${money(linkedOut)}</td></tr></table>
        <div class="fx bt mt16"><span>Net received</span>${ui.num(linkedLeft, 'n44')}</div>
        ${ui.sec('In December totals')}${ui.fact('Left out of spent', money(linkedOut))}${ui.fact('Left out of received', money(linkedOut))}${ui.fact('Counted as received', money(linkedLeft))}<div class="mt24">${linkedGroupActs()}</div>` },
    { name: 'What is left', note: 'One bar: the part that went back and the part that stayed.', cls: 'fixed',
      css: `.col_ { flex: 1; min-height: 0; display: flex; gap: 24px; margin-top: 24px; } .stack { width: 88px; display: flex; flex-direction: column; gap: 3px; } .stack i { display: block; border-radius: var(--r-tile); } .keys { flex: 1; display: flex; flex-direction: column; min-width: 0; } .keys button { display: block; width: 100%; text-align: left; min-height: 44px; }`,
      html: () => `${ui.top('Linked payments')}<p class="soft">Riya sent ${money(linkedIn)}. Only this counts.</p><p class="num mt12" style="font-size:88px">${money(linkedLeft)}</p>
        <div class="col_" style="${ui.dye('Linked')}"><div class="stack" role="img" aria-label="Of what Riya sent, the net stayed and the rest went back"><i style="flex:${linkedLeft};background:var(--dye)"></i><i style="flex:${linkedOut};border:1.5px solid var(--faint)"></i></div>
        <div class="keys"><button style="flex:${linkedLeft}" data-open="dlg-open-linked"><b class="b">Stayed with you</b><br><span class="s">From ${money(linkedIn)} at ${linkedRiya.rows.find(p => p.kind === 'received').time}</span></button><button style="flex:${linkedOut}" data-open="dlg-open-linked"><span class="num n32">${money(linkedOut)}</span><br><b class="b">Went back to Riya</b><br><span class="s">9 Dec, ${linkedRiya.rows.find(p => p.kind === 'spent').time}</span></button></div></div>
        <div class="fx g8 mt16">${ui.btn('Edit payments', { flex: 1, open: 'linked-members' })}${ui.btn('Count separately', { flex: 1, open: 'dlg-unlink-group' })}</div>` },
  ],
});

/* ---------- several small ones ---------- */
const linkedR = linkedRides.rows, linkedRT = linkedSum(linkedR, 'spent');
const linkedUnclub = o => ui.btn('Count separately', { go: 'linked', say: 'The 3 rides count on their own', ...o });
const linkedRide = p => linkedMember(p, { open: null, go: 'txn', title: `${dayName(p.day)} ${p.day} Dec`, sub: p.time });
screen('linked-clubbed', {
  title: 'Linked payments', group: 'Linked, rules and recurring', from: 'linked',
  alts: [
    { name: 'One total', note: 'Three rides read as a single payment.',
      html: () => `${ui.top('Linked payments')}<div class="fx g12 mt8">${linkedTile(linkedRides)}<b class="b">Rapido</b></div><p class="num n74 mt24">${money(linkedRT)}</p><p class="soft mt8">net paid · 3 payments · ${linkedRides.range}</p><p class="p mt24">Counted once, as one payment under Transport.</p>
        ${ui.sec('Payments in this group')}${linkedR.map(linkedRide).join('')}<div class="mt36">${linkedUnclub({ wide: 1 })}</div>` },
    { name: 'Tucked stack', note: 'A silk card with the three slips tucked beneath it.',
      css: `${linkedSilkCss} .lsilk { margin: 4px 0 0; height: 260px; z-index: 3; } .slip { position: relative; display: flex; justify-content: space-between; align-items: end; width: 100%; height: 76px; margin-top: -12px; padding: 0 20px 14px; border: 1px solid var(--line); background: var(--raised); border-radius: 0 0 var(--r-card) var(--r-card); }`,
      html: () => `${ui.top('Linked payments')}${linkedSilk('Transport', `<p class="b">Rapido, counted once</p><div class="grow"><p class="num" style="font-size:84px">${money(linkedRT)}</p><p class="mt12">3 rides, ${linkedRides.range}</p></div>`)}
        ${linkedR.map((p, i) => `<button class="slip tn" style="z-index:${2 - i};margin-inline:${(i + 1) * 8}px;width:calc(100% - ${(i + 1) * 16}px)" data-go="txn"><span>${dayName(p.day)} ${p.day}<span class="s"> · ${p.time}</span></span><b class="b">${money(p.amount)}</b></button>`).join('')}
        <div class="mt36">${linkedUnclub({ wide: 1 })}</div>` },
    { name: 'Receipt', note: 'A ruled bill of the rides with total and average.',
      css: `.ln { display: grid; grid-template-columns: 1fr auto auto; gap: 16px; align-items: center; width: 100%; min-height: 52px; border-bottom: 1px solid var(--line); font-size: 15px; font-feature-settings: 'tnum'; text-align: left; } .ln b { min-width: 56px; text-align: right; } .hd { min-height: 32px; border-bottom: 1.5px solid var(--ink); color: var(--soft); font-size: 13px; } .tot { border-bottom: 1.5px solid var(--ink); font-weight: 500; font-size: 17px; }`,
      html: () => `${ui.top('Linked payments')}<h2 class="mt8">Rapido</h2><p class="s">${linkedRides.range} · Transport</p><div class="ln hd mt16"><span>Day</span><span>Time</span><b style="font-weight:400">Paid</b></div>
        ${linkedR.map(p => `<button class="ln" data-go="txn"><span>${dayName(p.day)} ${p.day} Dec</span><span class="soft">${p.time}</span><b class="b">${money(p.amount)}</b></button>`).join('')}<div class="ln tot"><span>Total</span><span></span><b>${money(linkedRT)}</b></div>
        ${ui.fact('Average a ride', money(Math.round(linkedRT / 3 / 100) * 100))}${ui.fact('Share of Transport', Math.round(linkedRT / spentOn('Transport') * 100) + '%')}${ui.fact('In your list', 'One line')}<div class="mt24">${linkedUnclub({ wide: 1 })}</div>` },
    { name: 'Across the week', note: 'Tap a day to see that ride; the total stays on top.', cls: 'fixed',
      css: `.days { display: grid; grid-template-columns: repeat(7, 1fr); gap: 4px; align-items: end; height: 190px; } .days > * { display: flex; flex-direction: column; justify-content: end; align-items: center; gap: 8px; height: 100%; font-size: 13px; color: var(--soft); } .days i { display: block; width: 100%; height: 2px; background: var(--line); } .days button i { height: calc(var(--v) * 1px); background: var(--faint); border-radius: 8px 8px 2px 2px; } .days button[aria-pressed=true] { color: var(--ink); font-weight: 600; } .days button[aria-pressed=true] i { background: var(--dye); }`,
      html: () => `${ui.top('Linked payments')}<div style="margin:auto 0;text-align:center"><p class="soft">Rapido, counted once</p><p class="num mt12" style="font-size:88px">${money(linkedRT)}</p></div>
        <div class="days" style="${ui.dye('Transport')}">${[17, 18, 19, 20, 21, 22, 23].map(d => { const p = linkedR.find(x => x.day === d); return p ? `<button aria-pressed="${d === 23}" data-one="ride" data-day="${d}" style="--v:${p.amount / 70}" aria-label="${d} December"><i></i>${d}</button>` : `<span><i></i>${d}</span>`; }).join('')}</div>
        <div class="mt24" data-ride style="border-block:1px solid var(--line)"></div><div class="mt24">${linkedUnclub({ wide: 1 })}</div>`,
      mount(el) { const spot = el.querySelector('[data-ride]'), show = d => { spot.innerHTML = linkedRide(linkedR.find(p => p.day === d)); }; el.querySelectorAll('[data-day]').forEach(b => b.addEventListener('click', () => show(+b.dataset.day))); show(23); } },
  ],
});

/* ---------- add or remove ---------- */
/** view(inside, out) draws the sheet; [data-flip] takes a payment out or puts it back. */
function linkedMembers(el, view) {
  const out = new Set(), rows = linkedRiya.rows;
  const paint = () => {
    const inside = rows.filter(p => !out.has(p.id));
    el.innerHTML = view(inside, rows.filter(p => out.has(p.id)));
    el.querySelectorAll('[data-flip]').forEach(b => b.onclick = e => { e.stopPropagation(); out.has(b.dataset.flip) ? out.delete(b.dataset.flip) : out.add(b.dataset.flip); paint(); });
  };
  paint();
}
const linkedSave = inside => inside.length < 2 ? `<p class="p mid">Keep at least 2 payments in the group.</p><div class="mt12">${ui.btn('Count separately', { wide: 1, open: 'dlg-unlink-group' })}</div>` : ui.btn('Save group', { kind: 'full', wide: 1, close: 1, say: 'Group saved' });
const linkedNone = '<p class="p">No other payment with Riya within 7 days.</p>';
const linkedFlip = (p, label) => `<button class="btn line sm" data-flip="${p.id}" aria-label="${label} ${money(p.amount)}">${label}</button>`;
const linkedLine = (p, label) => `<div class="fx g12" style="min-height:68px;border-top:1px solid var(--line)"><span class="f1"><b class="b tn">${signed(p)}</b><br><span class="s">${linkedVerb(p)}, ${p.time}</span></span>${linkedFlip(p, label)}</div>`;
sheet('linked-members', {
  title: 'Payments in this group', group: 'Linked, rules and recurring', over: 'linked-group',
  alts: [
    { name: 'In and out', note: 'Remove above, add back below.',
      html: () => '', mount(el) { linkedMembers(el, (inside, out) => `<p class="p">Riya Shah · ${linkedSigned(linkedNet(inside))} net</p><div class="mt16">${inside.map(p => linkedLine(p, 'Remove')).join('')}</div>
        ${ui.sec('Add a payment')}${out.length ? out.map(p => linkedLine(p, 'Add')).join('') : linkedNone}<div class="mt24">${linkedSave(inside)}</div>`); } },
    { name: 'Live net', note: 'The silk figure changes as you tick.',
      css: `${linkedSilkCss} .lsilk { height: 176px; } ${linkedTickCss}`,
      html: () => '', mount(el) { linkedMembers(el, (inside, out) => { const gone = new Set(out.map(p => p.id)); Silk.soon(); return `${linkedSilk('Linked', `<p class="b">Counts as</p><div class="grow"><p class="num n60">${money(Math.abs(linkedNet(inside)))}</p><p class="mt8">${inside.length ? linkedSide(linkedNet(inside)) : 'nothing ticked'}</p></div>`)}
        <div class="mt16">${linkedRiya.rows.map(p => `<div class="fx g12 ltick ${gone.has(p.id) ? 'off' : ''}"><button class="ck" role="checkbox" aria-checked="${!gone.has(p.id)}" aria-label="Include ${money(p.amount)}" data-flip="${p.id}">${ui.icon('check')}</button><span class="f1"><b class="b">${linkedVerb(p)}</b><br><span class="s">${linkedWhen(p)}</span></span><b class="b tn">${signed(p)}</b></div>`).join('')}</div>
        <p class="s" style="border-top:1px solid var(--line);padding-top:12px">Only payments with Riya within 7 days can join.</p><div class="mt24">${linkedSave(inside)}</div>`; }); } },
    { name: 'Two columns', note: 'Money in on the left, money out on the right.',
      css: `.cols { display: grid; grid-template-columns: 1fr 1fr; border-block: 1.5px solid var(--ink); } .cols > div { padding: 12px 0; min-width: 0; } .cols > div + div { border-left: 1px solid var(--line); padding-left: 16px; } .slot { display: block; width: 100%; text-align: left; min-height: 96px; margin-top: 8px; } .slot.off { opacity: .42; }`,
      html: () => '', mount(el) { linkedMembers(el, (inside, out) => `<div class="cols">${[['received', 'In'], ['spent', 'Out']].map(([k, n]) => `<div><p class="s">${n}</p>${linkedRiya.rows.filter(p => p.kind === k).map(p => { const off = out.includes(p); return `<button class="slot ${off ? 'off' : ''}" data-flip="${p.id}" aria-pressed="${!off}"><span class="num n32">${money(p.amount)}</span><br><span class="s">${p.time}</span><br><span class="b" style="font-size:13px;text-decoration:underline;text-underline-offset:4px">${off ? 'Add back' : 'Take out'}</span></button>`; }).join('')}</div>`).join('')}</div>
        <div class="fx bt mt16"><span>Net</span><b class="num n32">${linkedSigned(linkedNet(inside))}</b></div><div class="mt16">${linkedNone}</div><div class="mt24">${linkedSave(inside)}</div>`); } },
    { name: 'One by one', note: 'Each payment gets a plain yes or no.',
      html: () => '', mount(el) { linkedMembers(el, (inside, out) => `${linkedRiya.rows.map(p => `<div class="mid" style="padding:20px 0;border-bottom:1px solid var(--line)"><p class="s">${linkedVerb(p)} · ${linkedWhen(p)}</p><p class="num n60 mt8" style="${out.includes(p) ? 'opacity:.42' : ''}">${signed(p)}</p><div class="mt12"><button class="btn line sm" data-flip="${p.id}">${out.includes(p) ? 'Add back to group' : 'Take out of group'}</button></div></div>`).join('')}<p class="p mid mt16">No other payment with Riya within 7 days.</p><div class="mt24">${linkedSave(inside)}</div>`); } },
  ],
});

/* ---------- nothing to decide ---------- */
const LINKED_KINDS = [['swap', 'Money sent and returned', 'Only the difference counts'], ['refresh', 'Shop refunds', 'The refund comes off the purchase'], ['link', 'Small payments to one payee', 'They read as one payment']];
screen('linked-empty', {
  title: 'Linked payments', group: 'Linked, rules and recurring', from: 'linked',
  alts: [
    { name: 'All quiet', note: 'Says there is nothing to do and what would appear.',
      html: () => `${ui.top('Linked payments')}<p class="say xl" style="margin-top:96px">Nothing to decide right now.</p><p class="p mt16">When payments look like one, such as a refund or money sent back, Fincy asks you here.</p><div class="mt36">${ui.btn('See all payments', { wide: 1, go: 'transactions' })}</div>` },
    { name: 'Silk rest', note: 'A full silk panel with the one useful way out.', cls: 'fixed',
      css: `${linkedSilkCss} .lsilk { flex: 1; margin: 4px -8px 0; }`,
      html: () => `${ui.top('Linked payments')}${linkedSilk('Linked', `${ui.icon('link')}<div class="grow"><p class="say xl">Nothing to decide right now.</p><p class="mt16">Fincy asks here when payments look like one.</p><div class="mt24">${ui.btn('See all payments', { kind: 'full', wide: 1, go: 'transactions' })}</div></div>`)}` },
    { name: 'What is watched', note: 'Lists the three things Fincy looks for.',
      html: () => `${ui.top('Linked payments')}<div class="fx bt mt8"><span>To decide</span><span class="num n44">0</span></div>${ui.sec('Fincy looks for')}${LINKED_KINDS.map(([i, t, s]) => `<div class="fx g16" style="min-height:76px;border-top:1px solid var(--line)">${ui.icon(i)}<span class="f1"><b class="b">${t}</b><br><span class="s">${s}</span></span></div>`).join('')}<div style="border-top:1px solid var(--line);padding-top:24px">${ui.btn('See all payments', { wide: 1, go: 'transactions' })}</div>` },
    { name: 'Big zero', note: 'A single figure and nothing else.', cls: 'fixed',
      html: () => `${ui.top('Linked payments')}<div class="col mid" style="flex:1;justify-content:center;align-items:center"><p class="num" style="font-size:220px">0</p><p class="say m mt8">waiting for you</p></div><div class="mid">${ui.btn('See all payments', { kind: 'text', go: 'transactions' })}</div>` },
  ],
});

/* ---------- rules ---------- */
const linkedUsed = name => spentRows.filter(p => p.name === name).length;
const LINKED_RULES = [['Ramesh Kumar', 'Groceries', 1], ['Suresh Rao', 'Rent', 1], ['Lakshmi Stores', 'Groceries', 1], ['Meena Tailor', 'Shopping', 1], ['Swiggy', 'Food', 0], ['Uber', 'Transport', 0], ['Blinkit', 'Groceries', 0], ['Netflix', 'Subscriptions', 0]]
  .map(([name, category, you]) => ({ name, category, you: !!you, used: linkedUsed(name), row: spentRows.find(p => p.name === name) }));
let linkedRule = LINKED_RULES[0]; // null while adding one
const linkedFrom = r => r.you ? 'Learned from you' : 'Shared by other Fincy users';
const linkedRuleCount = () => `${LINKED_RULES.length} rules · ${LINKED_RULES.filter(r => r.you).length} from you · ${LINKED_RULES.filter(r => !r.you).length} shared`;
const linkedRuleTile = r => r.row.logo ? ui.tile(r.row) : ui.tile({ name: r.name }, 'face');
const linkedRuleAttr = i => `data-rule="${i}" data-open="rule-edit"`;
const linkedAdd = o => `<button class="btn line ${o || ''}" data-rule="-1" data-open="rule-edit">${ui.icon('plus', 1)}Add a rule</button>`;
const linkedPickRule = el => el.querySelectorAll('[data-rule]').forEach(b => b.addEventListener('click', () => { linkedRule = LINKED_RULES[+b.dataset.rule] || null; }));
screen('rules', {
  title: 'Categories and rules', group: 'Linked, rules and recurring', from: 'settings',
  alts: [
    { name: 'By payee', note: 'Each payee and where their money goes.',
      html: () => `${ui.top('Categories and rules')}<p class="say m mt8">What Fincy learned</p><p class="p mt8">From your corrections. Remove a rule and Fincy asks about it again.</p><p class="s mt12">${linkedRuleCount()}</p>
        <div class="mt16">${LINKED_RULES.map((r, i) => `<button class="row" ${linkedRuleAttr(i)}>${linkedRuleTile(r)}<span class="mm"><b>${r.name}</b><small>${linkedFrom(r)}</small></span><strong style="${ui.dye(r.category)}color:var(--dye)">${r.category}</strong></button>`).join('')}</div>
        <div class="mt24">${linkedAdd('w')}</div>`,
      mount: linkedPickRule },
    { name: 'By category', note: 'Payees gathered under the category they fall into.',
      css: `${linkedSilkCss} .lsilk { height: 220px; margin: 4px -8px 0; } .grp { display: flex; flex-wrap: wrap; gap: 8px; margin-top: 8px; } .who { display: flex; align-items: center; gap: 10px; min-height: 52px; padding: 4px 16px 4px 4px; max-width: 100%; border-radius: var(--r-ctl); background: color-mix(in srgb, var(--dye) 13%, var(--page)); } .who span:last-child { overflow: hidden; white-space: nowrap; text-overflow: ellipsis; font-weight: 500; font-size: 15px; }`,
      html: () => { const cats = [...new Set(LINKED_RULES.map(r => r.category))]; return `${ui.top('Categories and rules')}${linkedSilk('~Groceries', `<p class="b">What Fincy learned</p><div class="grow"><p class="num n74">${LINKED_RULES.reduce((t, r) => t + r.used, 0)}</p><p class="mt8">payments sorted for you in December</p></div>`)}
        ${cats.map(c => `<div style="${ui.dye(c)}" class="mt24"><h2 style="color:var(--dye)">${c}</h2><div class="grp">${LINKED_RULES.map((r, i) => r.category === c ? `<button class="who" ${linkedRuleAttr(i)}>${linkedRuleTile(r)}<span>${r.name}</span></button>` : '').join('')}</div></div>`).join('')}
        <div class="mt36">${linkedAdd('w')}</div><div class="mid mt8">${ui.btn('All categories', { kind: 'text', go: 'category-manage' })}</div>`; },
      mount: linkedPickRule },
    { name: 'Rule book', note: 'A table of every rule, how often it ran and who taught it.',
      css: `.ln { display: grid; grid-template-columns: minmax(0, 1fr) 104px 32px 44px; gap: 8px; align-items: center; width: 100%; min-height: 56px; border-bottom: 1px solid var(--line); font-size: 15px; } .ln > span { overflow: hidden; white-space: nowrap; text-overflow: ellipsis; } .hd { min-height: 32px; border-bottom: 1.5px solid var(--ink); font-size: 13px; color: var(--soft); } .nm { text-align: left; min-height: 54px; min-width: 0; } .nm b, .nm small { display: block; overflow: hidden; white-space: nowrap; text-overflow: ellipsis; } .nm small { font-size: 12px; color: var(--soft); }`,
      html: () => `${ui.top('Categories and rules', { actions: ui.ib('tag', 'All categories', { go: 'category-manage' }) })}<p class="s">${linkedRuleCount()}</p><div class="ln hd mt12"><span>Payee</span><span>Category</span><span class="end">Used</span><span></span></div>
        ${LINKED_RULES.map((r, i) => `<div class="ln"><button class="nm" ${linkedRuleAttr(i)}><b class="b">${r.name}</b><small>${r.you ? 'From you' : 'Shared'}</small></button><span style="${ui.dye(r.category)}color:var(--dye)">${r.category}</span><span class="end tn">${r.used}</span>${i ? ui.ib('close', 'Remove rule for ' + r.name, { say: 'Rule forgotten', cls: 'rm' }) : ui.ib('close', 'Remove rule for ' + r.name, { open: 'dlg-forget-rule' })}</div>`).join('')}
        <div class="mt24">${linkedAdd('w')}</div>`,
      mount(el) { linkedPickRule(el); el.querySelectorAll('.rm').forEach(b => b.addEventListener('click', () => b.closest('.ln').remove())); } },
    { name: 'One sentence', note: 'Each rule said plainly, one at a time.', cls: 'fixed',
      html: () => `${ui.top('Categories and rules')}<div data-one-rule class="col" style="flex:1;min-height:0"></div>`,
      mount(el) {
        const spot = el.querySelector('[data-one-rule]'); let at = 0;
        const paint = () => {
          const r = LINKED_RULES[at]; linkedRule = r;
          spot.innerHTML = `<div class="col" style="flex:1;justify-content:center;${ui.dye(r.category)}">${linkedRuleTile(r).replace('class="tile', 'class="tile lg')}<p class="say xl mt24">Money to ${r.name} is <span style="color:var(--dye)">${r.category}</span>.</p><p class="p mt16">${linkedFrom(r)}. Used ${r.used} ${r.used === 1 ? 'time' : 'times'} in December.</p></div>
            <div class="fx g8">${ui.btn('Change', { flex: 1, open: 'rule-edit' })}${at ? ui.btn('Forget', { flex: 1, say: 'Rule forgotten', cls: 'bad' }) : ui.btn('Forget', { flex: 1, open: 'dlg-forget-rule', cls: 'bad' })}</div>
            <div class="fx bt mt12">${ui.ib('back', 'Previous rule', { cls: 'prev' })}<span class="s tn">${at + 1} of ${LINKED_RULES.length}</span>${ui.ib('next', 'Next rule', { cls: 'nxt' })}</div><div class="mid">${ui.btn('Add a rule', { kind: 'text', cls: 'add', open: 'rule-edit' })}</div>`;
          const move = d => { at = (at + d + LINKED_RULES.length) % LINKED_RULES.length; paint(); };
          spot.querySelector('.prev').onclick = () => move(-1); spot.querySelector('.nxt').onclick = () => move(1);
          spot.querySelector('.add').addEventListener('click', () => { linkedRule = null; });
        };
        paint();
      } },
  ],
});

/* ---------- change one rule ---------- */
const linkedRuleHead = () => linkedRule ? `Move ${linkedRule.name} to` : 'Add a rule';
const linkedNewName = () => linkedRule ? '' : `<div style="margin-bottom:20px">${ui.field('Payee name or UPI ID', { hint: 'ramesh@upi' })}</div>`;
const linkedCat = () => linkedRule?.category || 'Food';
const linkedSaveRule = () => `${ui.btn('Save rule', { kind: 'full', wide: 1, close: 1, say: 'Rule saved' })}${linkedRule ? `<div class="mid mt4">${linkedRule === LINKED_RULES[0] ? ui.btn('Remove rule', { kind: 'text', open: 'dlg-forget-rule', cls: 'bad' }) : ui.btn('Remove rule', { kind: 'text', close: 1, say: 'Rule forgotten', cls: 'bad' })}</div>` : ''}`;
const linkedNewCat = () => ui.btn('New category', { kind: 'text', icon: 'plus', open: 'category-new' });
sheet('rule-edit', {
  title: 'Change rule', group: 'Linked, rules and recurring', over: 'rules',
  alts: [
    { name: 'Chips', note: 'Every category at once, one tap.', get head() { return linkedRuleHead(); },
      html: () => `${linkedNewName()}${ui.chips(CATEGORIES.map(c => ui.chip(c, { dye: c, on: c === linkedCat(), one: 'rcat' })))}<div class="mt8">${linkedNewCat()}</div><div class="mt16">${linkedSaveRule()}</div>` },
    { name: 'Colour preview', note: 'The sentence on silk shows the rule before you save.', tall: true, get head() { return linkedRuleHead(); },
      css: `${linkedSilkCss} .lsilk { height: 160px; } .grid { display: grid; grid-template-columns: repeat(5, 1fr); gap: 12px 4px; margin-top: 20px; } .grid button { display: flex; flex-direction: column; align-items: center; gap: 6px; min-width: 0; text-align: center; font-size: 12px; color: var(--soft); } .grid button > span:last-child { max-width: 100%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; } .grid [aria-pressed=true] { color: var(--ink); font-weight: 600; } .grid [aria-pressed=true] .tile { background: var(--ink); color: var(--page); }`,
      html: () => `${linkedNewName()}<div data-preview></div><div class="grid">${CATEGORIES.map(c => `<button aria-pressed="${c === linkedCat()}" data-one="rcat" data-cat="${c}">${ui.cat(c)}<span>${c === 'Entertainment' ? 'Fun' : c === 'Subscriptions' ? 'Subs' : c}</span></button>`).join('')}</div><div class="mt8">${linkedNewCat()}</div><div class="mt12">${linkedSaveRule()}</div>`,
      mount(el) { const spot = el.querySelector('[data-preview]'), show = c => { spot.innerHTML = linkedSilk(c, `<div class="grow"><p class="say m">${linkedRule ? linkedRule.name : 'This payee'} is ${c}</p></div>`); Silk.soon(); }; el.querySelectorAll('[data-cat]').forEach(b => b.addEventListener('click', () => show(b.dataset.cat))); show(linkedCat()); } },
    { name: 'Ledger list', note: 'Categories in rows with what each holds this month.', tall: true, get head() { return linkedRuleHead(); },
      css: `.ln { display: flex; align-items: center; gap: 14px; width: 100%; min-height: 48px; border-bottom: 1px solid var(--line); text-align: left; font-size: 15px; }`,
      html: () => `${linkedNewName()}${linkedRule ? `<p class="s">${linkedFrom(linkedRule)} · used ${linkedRule.used} ${linkedRule.used === 1 ? 'time' : 'times'} this month</p>` : ''}<div class="mt8">${CATEGORIES.map(c => `<div class="ln">${ui.check(c === linkedCat(), c, { radio: 'rcat' })}<span class="f1">${c}</span><span class="soft tn">${money(spentOn(c))}</span></div>`).join('')}</div><div class="mt8">${linkedNewCat()}</div><div class="mt12">${linkedSaveRule()}</div>` },
    { name: 'Swipe picker', note: 'One large category at a time; swipe to change.', get head() { return linkedRuleHead(); },
      css: `.pick { width: 160px; height: 200px; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 16px; border-radius: var(--r-card); border: 1px solid var(--line); text-align: center; color: var(--soft); } .pick[aria-pressed=true] { background: var(--dye2); color: #140a04; border-color: transparent; } .pick svg.i { width: 56px; height: 56px; stroke-width: 1.2; }`,
      html: () => `${linkedNewName()}<div class="x">${CATEGORIES.map(c => `<button class="pick" style="${ui.dye(c)}" aria-pressed="${c === linkedCat()}" data-one="rcat">${ui.icon(CATEGORY_ICONS[c])}<b class="say m">${c === 'Subscriptions' ? 'Subs' : c === 'Entertainment' ? 'Fun' : c}</b></button>`).join('')}</div><div class="mid mt8">${linkedNewCat()}</div><div class="mt12">${linkedSaveRule()}</div>`,
      mount(el) { const x = el.querySelector('.x'), on = x.querySelector('[aria-pressed=true]'); requestAnimationFrame(() => { x.scrollLeft = on.offsetLeft - x.offsetLeft - (x.clientWidth - on.clientWidth) / 2; }); } },
  ],
});

/* ---------- recurring ---------- */
const linkedNot = new Set(); // payees the user said do not repeat
const linkedSubs = () => RECURRING.filter(r => !linkedNot.has(r.name));
const linkedMonthly = () => linkedSubs().reduce((t, r) => t + r.amount, 0);
const linkedDays = r => DAYS - TODAY + parseInt(r.next);
const linkedRecTile = (r, cls = '') => r.logo ? ui.tile({ logo: r.logo, name: r.name }, cls) : ui.cat(r.category, cls);
const linkedRecName = r => r.name.replace('Rent, ', 'Rent · ');
let linkedSub = 'Netflix';
const linkedRecGo = r => `data-sub="${r.name}" data-go="recurring-item"`;
const linkedPickSub = el => el.querySelectorAll('[data-sub]').forEach(b => b.addEventListener('click', () => { linkedSub = b.dataset.sub; }));
const linkedRecRow = (r, sub) => `<button class="row" ${linkedRecGo(r)}>${linkedRecTile(r)}<span class="mm"><b>${linkedRecName(r)}</b><small>${sub || 'Next ' + r.next}</small></span><strong>${r.about ? '<small style="display:inline">about </small>' : ''}${money(r.amount)}</strong></button>`;
const linkedFound = () => `${linkedSubs().length} payments that repeat`;
screen('recurring', {
  title: 'Recurring', group: 'Linked, rules and recurring', from: 'insights',
  alts: [
    { name: 'Coming up', note: 'The monthly total, then what renews in date order.',
      html: () => `${ui.top('Recurring')}<p class="soft mt8">Every month</p><p class="num n74 mt8">${money(linkedMonthly())}</p><p class="soft mt8">${linkedFound()}</p>
        ${linkedSubs().map(r => `<div style="border-top:1px solid var(--line);margin-top:8px;padding-top:12px"><p class="s">${r.next} · in ${linkedDays(r)} days</p>${linkedRecRow(r, r.category)}</div>`).join('')}`,
      mount: linkedPickSub },
    { name: 'Next one first', note: 'The nearest payment sits on silk with a reminder.',
      css: `${linkedSilkCss} .lsilk { margin: 4px -8px 0; height: 320px; }`,
      html: () => { const [a, ...rest] = linkedSubs(); return `${ui.top('Recurring')}${linkedSilk(a.category, `<div class="fx bt g12"><b class="b">${linkedRecName(a)}</b><span class="b">${a.next}</span></div><div class="grow"><p class="num n74">${money(a.amount)}</p><p class="mt8">in ${linkedDays(a)} days</p><div class="fx g8 mt16">${ui.btn('Remind me', { kind: 'full', flex: 1, say: 'Reminder set for the day before' })}<button class="btn line" ${linkedRecGo(a)}>Details</button></div></div>`)}
        ${ui.sec('After that')}${rest.map(r => linkedRecRow(r)).join('')}<div class="card mt24"><p class="soft">Every month</p><p class="mt8">${ui.num(linkedMonthly(), 'n44')}</p><p class="s mt8">${money(linkedMonthly() * 12)} a year</p></div>`; },
      mount: linkedPickSub },
    { name: 'Yearly view', note: 'A table with monthly, yearly and share of each.',
      css: `.ln { display: grid; grid-template-columns: minmax(0, 1fr) 78px 84px; gap: 8px; align-items: center; width: 100%; min-height: 60px; border-bottom: 1px solid var(--line); font-size: 15px; font-feature-settings: 'tnum'; text-align: left; } .ln > :not(:first-child) { text-align: right; } .ln > :first-child { min-width: 0; } .ln b, .ln small { display: block; overflow: hidden; white-space: nowrap; text-overflow: ellipsis; } .ln small { font-size: 12px; color: var(--soft); } .hd { min-height: 32px; border-bottom: 1.5px solid var(--ink); font-size: 13px; color: var(--soft); } .tot { border-bottom: 1.5px solid var(--ink); font-weight: 500; } .ln .mt { margin-top: 6px; }`,
      html: () => `${ui.top('Recurring')}<p class="s">${linkedFound()}</p><div class="ln hd mt12"><span>Payee, next date</span><span>Month</span><span>Year</span></div>
        ${[...linkedSubs()].sort((a, b) => b.amount - a.amount).map(r => `<button class="ln" ${linkedRecGo(r)}><span><b class="b">${linkedRecName(r)}</b><small>${r.next}${r.about ? ' · amount varies' : ''}</small>${ui.meter(r.amount / linkedMonthly(), r.category)}</span><span>${money(r.amount)}</span><span class="soft">${money(r.amount * 12)}</span></button>`).join('')}
        <div class="ln tot"><span>Total</span><span>${money(linkedMonthly())}</span><span>${money(linkedMonthly() * 12)}</span></div>`,
      mount: linkedPickSub },
    { name: 'Countdown', note: 'One renewal per screen, swipe sideways to the next.', cls: 'fixed',
      css: `.x { flex: 1; min-height: 0; margin-top: 8px; scroll-snap-type: x mandatory; } .sl { width: calc(100% - 28px); display: flex; flex-direction: column; justify-content: space-between; padding: 24px; border-radius: var(--r-card); border: 1px solid var(--line); text-align: left; }`,
      html: () => `${ui.top('Recurring')}<div class="x">${linkedSubs().map(r => `<button class="sl" style="${ui.dye(r.category)}" ${linkedRecGo(r)}><span class="fx g12">${linkedRecTile(r)}<b class="b">${linkedRecName(r)}</b></span><span style="display:block"><span class="num" style="display:block;font-size:168px;color:var(--dye)">${linkedDays(r)}</span><span class="say m" style="display:block">days, on ${r.next}</span></span><span style="display:block"><span class="num n44">${money(r.amount)}</span><span class="s" style="display:block;margin-top:8px">${r.about ? 'About this much, it varies' : 'Every month'}</span></span></button>`).join('')}</div>
        <div class="fx bt mt16" style="min-height:44px"><span class="soft">Every month, ${linkedSubs().length} payments</span><b class="b tn">${money(linkedMonthly())}</b></div>`,
      mount: linkedPickSub },
  ],
});

/* ---------- one of them ---------- */
const LINKED_HIST = { Netflix: [49900, 49900, 49900, 64900, 64900, 64900], BESCOM: [98200, 114600, 132800, 118300, 121500, 126400] };
const linkedItem = () => {
  const r = RECURRING.find(x => x.name === linkedSub), a = LINKED_HIST[r.name] || Array(6).fill(r.amount), day = parseInt(r.next);
  // The month of each charge: a day still ahead in December was last paid in November.
  const months = (day > TODAY ? ['Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov'] : ['Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']);
  const hist = a.map((amount, i) => ({ amount, month: months[i], when: `${day} ${months[i]}` }));
  const change = r.name === 'Netflix' ? `Up ${money(15000)} since October, from ${money(49900)}` : r.about ? 'The amount changes each month' : 'Same amount for 6 months';
  return { ...r, hist, change, short: r.name.startsWith('Rent') ? 'Rent' : r.name, year: hist.reduce((t, h) => t + h.amount, 0) };
};
const linkedRemind = r => `<div class="fx bt g16" style="min-height:64px;border-block:1px solid var(--line)"><span><b class="b">Remind me</b><br><span class="s">The day before, ${parseInt(r.next) === 1 ? '31 Dec' : parseInt(r.next) - 1 + ' Jan'}</span></span>${ui.toggle(false, 'Remind me', { say: 'Reminder updated' })}</div>`;
const linkedDrop = (r, o = {}) => ui.btn('Not recurring', { kind: 'text', go: 'recurring', say: r.short + ' removed from recurring', cls: 'drop', ...o });
const linkedDropper = el => el.querySelectorAll('.drop').forEach(b => b.addEventListener('click', () => linkedNot.add(linkedSub)));
const linkedBars = r => ui.bars(r.hist.map(h => ({ label: h.month, value: h.amount, dye: r.category })), 5, { h: 140 });
screen('recurring-item', {
  title: 'Recurring payment', group: 'Linked, rules and recurring', from: 'recurring',
  alts: [
    { name: 'At a glance', note: 'Amount, next date, six months of history, two actions.',
      html: () => { const r = linkedItem(); return `${ui.top(linkedRecName(r))}<div class="fx g12 mt8">${linkedRecTile(r)}<span><b class="b">Every month</b><br><span class="s">${r.category}</span></span></div><p class="num n74 mt24">${money(r.amount)}</p><p class="soft mt8">Next ${r.next}, in ${linkedDays(r)} days</p><p class="mt24">${r.change}</p><div class="mt16">${linkedBars(r)}</div><div class="mt24">${linkedRemind(r)}</div><div class="mt16">${ui.btn('See these payments', { wide: 1, go: 'transactions' })}</div><div class="mid mt8">${linkedDrop(r)}</div>`; },
      mount: linkedDropper },
    { name: 'Price watch', note: 'Leads with the next date, then puts old and new price side by side.',
      css: `${linkedSilkCss} .lsilk { margin: 4px -8px 0; height: 290px; } .then { display: grid; grid-template-columns: 1fr 1fr; border-block: 1px solid var(--line); margin-top: 24px; } .then > div { padding: 20px 0; } .then > div + div { border-left: 1px solid var(--line); padding-left: 20px; }`,
      html: () => { const r = linkedItem(); return `${ui.top(linkedRecName(r))}${linkedSilk(r.category, `<p class="b">Next charge, ${r.next}</p><div class="grow"><p class="num" style="font-size:112px">${linkedDays(r)}</p><p class="say m mt4">days to go</p><p class="mt12">${money(r.amount)}${r.about ? ' or so' : ''}</p></div>`)}
        <div class="then"><div><p class="s">${r.hist[0].month}</p><p class="num n32 mt8">${money(r.hist[0].amount)}</p></div><div><p class="s">Now</p><p class="num n32 mt8">${money(r.amount)}</p></div></div><p class="p mt12">${r.change}.</p>
        <div class="mt24">${linkedRemind(r)}</div><div class="mt16">${ui.btn('See these payments', { wide: 1, go: 'transactions' })}</div><div class="mid mt8">${linkedDrop(r)}</div>`; },
      mount: linkedDropper },
    { name: 'Statement', note: 'Every charge and fact in ruled lines.',
      css: `.ln { display: grid; grid-template-columns: 1fr auto 72px; gap: 12px; align-items: center; min-height: 44px; border-bottom: 1px solid var(--line); font-size: 15px; font-feature-settings: 'tnum'; } .ln > :last-child { text-align: right; font-size: 13px; color: var(--soft); }`,
      html: () => { const r = linkedItem(); return `${ui.top(linkedRecName(r))}${ui.fact('Every month', money(r.amount))}${ui.fact('Next', `${r.next}, in ${linkedDays(r)} days`)}${ui.fact('Last 6 months', money(r.year))}${ui.fact('Category', r.category, { go: 'category-manage' })}
        ${ui.sec('Charges', { label: 'In payments', go: 'transactions' })}${[...r.hist].reverse().map((h, i, all) => { const d = all[i + 1] ? h.amount - all[i + 1].amount : 0; return `<div class="ln"><span>${h.when}</span><b class="b">${money(h.amount)}</b><span>${d ? (d > 0 ? '+' : '−') + money(Math.abs(d)) : 'same'}</span></div>`; }).join('')}
        <div class="mt24">${linkedRemind(r)}</div><div class="mid mt12">${linkedDrop(r)}</div>`; },
      mount: linkedDropper },
    { name: 'One figure', note: 'Just the price and a reminder; history is one tap away.', cls: 'fixed',
      css: `[data-panel] { flex: 1; min-height: 0; flex-direction: column; justify-content: center; } [data-panel]:not([hidden]) { display: flex; }`,
      html: () => { const r = linkedItem(); return `${ui.top(linkedRecName(r))}${ui.tabs([{ label: 'Next', show: 'next' }, { label: 'History', show: 'hist' }])}
        ${ui.panel('next', `<div class="mid col" style="align-items:center">${linkedRecTile(r, 'lg')}<p class="num mt24" style="font-size:96px">${money(r.amount)}</p><p class="say m mt12">on ${r.next}</p><p class="p mt16">${r.change}</p></div>`, true)}
        ${ui.panel('hist', `${linkedBars(r)}<div class="mt24">${ui.fact('Last 6 months', money(r.year))}${ui.fact('Payments', 'See all', { go: 'transactions' })}</div>`)}
        ${ui.btn('Remind me the day before', { kind: 'full', wide: 1, say: 'Reminder set for the day before' })}<div class="mid mt8">${linkedDrop(r)}</div>`; },
      mount: linkedDropper },
  ],
});
