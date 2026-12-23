// Start: the first run, from the welcome to Home, and the lock.
const startBase = `.sp { min-height: 100%; display: flex; flex-direction: column; } .sp > * { flex: none; } .sp > .push { margin-top: auto; padding-top: 20px; } .sp > .fill { flex: 1; } .stack { display: flex; flex-direction: column; gap: 8px; }
  .hl { border-top: 1px solid var(--line); } .hl > * { border-bottom: 1px solid var(--line); }
  .onsilk { position: relative; overflow: hidden; border-radius: var(--r-card); color: #140a04; --ink: #140a04; --soft: #140a04; --faint: #140a0466; --line: #140a0433; isolation: isolate; } .onsilk > canvas.silk { position: absolute; inset: 0; z-index: -1; }`;
/** One alternative. body is the page; foot sits at the bottom. */
const startAlt = (name, note, body, foot = '', more = {}) => ({ name, note, ...more, css: startBase + (more.css || ''), html: () => `<div class="sp">${body()}${foot ? `<div class="push stack">${typeof foot === 'function' ? foot() : foot}</div>` : ''}</div>` });
const startScreen = (id, title, from, alts) => screen(id, { title, group: 'Start', from, alts });
const startMain = (label, o) => ui.btn(label, { kind: 'full', wide: 1, ...o });
const startQuiet = (label, o) => ui.btn(label, { kind: 'text', wide: 1, ...o });
const startHead = (title, body, cls = '') => `<h1 class="say ${cls}">${title}</h1>${body ? `<p class="p mt12">${body}</p>` : ''}`;
const startSilk = (category, inner, style = '', cls = '') => `<div class="onsilk ${cls}" style="${ui.dye(category)}background:var(--dye2);${style}">${ui.silk(category)}${inner}</div>`;
const startLine = (icon, title, sub, end = '') => `<div class="fx g16" style="min-height:64px;padding:10px 0">${ui.icon(icon)}<div class="f1"><p class="b">${title}</p>${sub ? `<p class="s">${sub}</p>` : ''}</div>${end}</div>`;
const startCells = (heads, rows) => `<table class="tb"><thead><tr>${heads.map(h => `<th>${h}</th>`).join('')}</tr></thead><tbody>${rows.map(r => `<tr>${r.map(c => `<td>${c}</td>`).join('')}</tr>`).join('')}</tbody></table>`;
const startTable = `.tb { width: 100%; border-collapse: collapse; font-size: 15px; } .tb th { text-align: left; font-weight: 400; font-size: 13px; color: var(--soft); padding: 0 0 8px; border-bottom: 1px solid var(--ink); } .tb td { padding: 11px 0; border-bottom: 1px solid var(--line); vertical-align: top; } .tb td + td, .tb th + th { text-align: right; padding-left: 12px; } .tb .no { color: var(--soft); }`;
const startMark = (yes, a = 'Read', b = 'Skipped') => yes ? `<span class="b">${a}</span>` : `<span class="no">${b}</span>`;
const startSms = 'HDFC: Rs 486 debited from a/c ••4821 to VPA swiggy@icici.';
const startShop = name => spentRows.find(p => p.name === name);
const startUnsorted = spentRows.filter(p => !p.category).length;

/* ---------- the graph scene behind welcome, sign in and the code ---------- */
/** What was spent on each day so far, in one category or in all. */
const startDaySums = category => Array.from({ length: TODAY }, (_, i) => add(spentRows.filter(p => p.day === i + 1 && (!category || p.category === category))));
/** December drawing itself in silk: hills, a line for each day, and the running total up to `day`.
 *  The total draws on from `from`, so each step of the first run carries on where the last one stopped.
 *  The line runs from `low` to `high`, in percent down the box. The words go after it, inside startSilk(). */
function startScene(day, from, { low, high, now = true }) {
  const totals = startDaySums(), most = Math.max(...totals), heights = totals.map(v => (v / most) ** .45), x = d => (d - .5) / DAYS * 100;
  const sums = Array.from({ length: day }, (_, i) => add(spentRows.filter(p => p.day <= i + 1))), y = v => low - (v - sums[0]) / (SPENT - sums[0]) * (low - high);
  const line = smoothLine(sums.map((v, i) => [x(i + 1), y(v)]));
  const hill = n => smoothLine(Array.from({ length: 7 }, (_, i) => [i / 6 * 100, 82 - n * 4 - (heights[(n * 7 + i * 3) % TODAY] || .2) * (46 - n * 9)]));
  const days = Array.from({ length: DAYS }, (_, i) => `M${x(i + 1).toFixed(2)} 100V${(i < day ? 96 - heights[i] * 30 : 96).toFixed(1)}`).join('');
  const svg = (cls, inner, more = '') => `<svg class="${cls}" viewBox="0 0 100 100" preserveAspectRatio="none" ${more}>${inner}</svg>`;
  const mark = (d, cls) => `<span class="${cls} tn" style="left:${x(d)}%;top:${y(sums[d - 1])}%">${money(add(spentRows.filter(p => p.day === d)))}</span>`;
  return `<span class="wash"></span><div class="scene" aria-hidden="true" style="--from:${(100 - x(from)).toFixed(1)}%">
    ${svg('back', [0, 1, 2].map(n => `<path class="hill" d="${hill(n)}L100 100L0 100Z"/>`).join('') + `<path class="days" d="${days}"/>`)}
    ${svg('rise', `<path class="area" d="${line}L${x(day).toFixed(2)} 100L${x(1).toFixed(2)} 100Z"/><path class="total" d="${line}"/>`)}
    ${(day < 12 ? [3] : [3, day - 5]).map(d => mark(d, 'faint')).join('')}
    <i class="end" style="left:${x(day)}%;top:${y(sums[day - 1])}%"></i>${now ? `<span class="now tn ${x(day) < 45 ? 'right' : ''}" style="left:${x(day)}%;top:${y(sums[day - 1])}%">${money(sums[day - 1])}</span>` : ''}</div>`;
}
const startSceneCss = `.wash, .scene { position: absolute; inset: 0; z-index: -1; pointer-events: none; } .wash { background: color-mix(in srgb, var(--dye2) 50%, transparent); }
  .scene svg { position: absolute; inset: 0; width: 100%; height: 100%; overflow: visible; } .scene path { vector-effect: non-scaling-stroke; fill: none; }
  .scene .hill { fill: #140a04; opacity: .07; } .scene .days { stroke: #140a04; stroke-width: 2px; opacity: .2; } .scene .area { fill: #140a04; opacity: .08; } .scene .total { stroke: #140a04; stroke-width: 2px; stroke-linecap: round; opacity: .7; }
  .scene .rise { animation: startDraw 1.6s .2s backwards cubic-bezier(.45,0,.2,1); } @keyframes startDraw { from { clip-path: inset(-10% var(--from) -10% 0); } }
  .scene .end { position: absolute; width: 4px; height: 20px; border-radius: 2px; background: #140a04; translate: -50% -50%; animation: startFade .4s 1.6s backwards; }
  .scene .now, .scene .faint { position: absolute; font-size: 13px; line-height: 16px; white-space: nowrap; } .scene .now { font-weight: 600; translate: -100% -170%; animation: startFade .4s 1.6s backwards; } .scene .now.right { translate: -20% -170%; } .scene .faint { translate: 0 6px; opacity: .6; }
  @keyframes startFade { from { opacity: 0; } }`;
/** The month so far as one hairline, from the left edge to the right. */
const startHair = () => { const sums = Array.from({ length: TODAY }, (_, i) => add(spentRows.filter(p => p.day <= i + 1))); return smoothLine(sums.map((v, i) => [i / (TODAY - 1) * 100, 92 - v / SPENT * 80])); };
const startUpTo = day => spentRows.filter(p => p.day <= day);
/** Rupees as rolling digits, a comma at a time. */
const startRoll = paise => Math.floor(paise / 100).toLocaleString('en-IN').split(',').map(g => ui.odo(g, 'n60')).join('<span class="num n60">,</span>');
/** The last payments of the first nine days that have a logo: they land on the cover one by one. */
const startLanding = () => startUpTo(9).filter(p => p.logo).slice(-4);

/* ---------- welcome ---------- */
const startTerms = () => `<p class="s mid" style="margin-bottom:-14px">By continuing you agree to the</p><div class="fx" style="justify-content:center;gap:4px"><button class="go s" data-go="set-about">Terms</button><span class="s">and</span><button class="go s" data-go="set-about">Privacy Policy</button></div>`;
startScreen('welcome', 'Welcome', 'home', [
  startAlt('The month', 'Your month draws itself as a wave under one plain promise.',
    () => `<p class="b" style="font-size:20px;letter-spacing:-.03em;margin-top:12px">Fincy</p><h1 class="say big">Your bank already writes it all down.</h1><p class="p mt16" style="font-size:17px;max-width:320px">Fincy reads those messages on your phone and turns them into a picture of your money.</p>
      <div class="fill" style="display:flex;flex-direction:column;justify-content:center;min-height:200px"><div class="month-lines" role="img" aria-label="Every payment of December, one line each">${spentRows.filter(p => p.category !== 'Rent').map((p, i) => `<i style="height:${Math.round(14 + 190 * Math.sqrt(p.amount / 249800))}px;animation-delay:${i * 22}ms"></i>`).join('')}</div><div class="fx bt s mt16"><span>1 December</span><span>Today</span></div></div>`,
    () => startMain('Continue', { go: 'signin' }), { css: `.big { font-size: 52px; line-height: .98; letter-spacing: -.05em; margin-top: 40px; } .month-lines { display: flex; align-items: center; justify-content: space-between; height: 210px; } .month-lines i { width: 2px; background: var(--ink); border-radius: 1px; animation: startGrow .5s both cubic-bezier(.2,.8,.2,1); } @keyframes startGrow { from { transform: scaleY(0); } }` }),
  { name: 'Silk cover', note: 'A full cover of moving colour, like opening a new notebook.', cls: 'full',
    css: `height: 100%; .cover { height: 100%; display: flex; flex-direction: column; } .art { flex: 1; min-height: 0; position: relative; color: #140a04; padding: 76px 24px 28px; display: flex; flex-direction: column; justify-content: space-between; isolation: isolate; } .art > canvas { position: absolute; inset: 0; z-index: -1; } .name { font-size: 112px; font-weight: 300; letter-spacing: -.05em; line-height: .8; margin-left: -6px; } .under { padding: 24px 20px 34px; }`,
    html: () => `<div class="cover"><div class="art" style="${ui.dye('~Food')}background:var(--dye2)">${ui.silk('~Food')}<p class="say" style="font-size:40px;max-width:300px">Know where your money goes.</p><p class="name">Fincy</p></div><div class="under"><p class="p" style="margin-bottom:20px">Fincy reads your bank messages and sorts every payment. Your messages stay on your phone.</p>${startMain('Continue', { go: 'signin' })}</div></div>` },
  startAlt('In and out', 'Shows the whole trick at once: one bank message, one clean entry.',
    () => `<div class="mt16">${startHead('One message in. One line out.', '', 'xl')}</div>
      <p class="s mt36">Your bank sends</p><div class="sms mt8"><p class="fx bt s"><span>HDFCBK</span><span>8:42 pm</span></p><p class="mt8">${startSms}</p></div>
      <p class="s mt24">Fincy writes</p><div class="hl mt8">${ui.fact('Paid to', 'Swiggy')}${ui.fact('Amount', money(48600))}${ui.fact('Category', 'Food')}${ui.fact('From', 'HDFC ••4821')}</div>
      <p class="p mt16">Read on your phone. The message text never leaves it.</p>`,
    () => startMain('Continue', { go: 'signin' }), { css: `.sms { border: 1px dashed var(--faint); padding: 14px 16px; font-size: 15px; } .hl > * { min-height: 46px !important; border-top: 0 !important; } .say.xl { font-size: 44px; }` }),
  startAlt('One number', 'A single huge amount, with the message it came from underneath.',
    () => `<div class="fill" style="display:flex;flex-direction:column;justify-content:center;align-items:center;text-align:center;min-height:460px">
        <p class="msg">HDFC: <mark>Rs 486</mark> debited from a/c ••4821 to VPA <mark>swiggy</mark>@icici.</p>
        <span class="drop" aria-hidden="true"></span>
        <p class="num huge">${money(48600)}</p><div class="fx g12 mt16">${ui.tile(startShop('Swiggy'))}<span class="b" style="font-size:20px">Swiggy, food</span></div></div>
      <h1 class="say mid" style="font-size:30px">Every payment, noted for you.</h1><p class="p mid mt8">Your messages stay on your phone.</p>`,
    () => startMain('Continue', { go: 'signin' }), { css: `.msg { font-size: 17px; color: var(--soft); max-width: 300px; } mark { background: none; color: var(--ink); border-bottom: 2px solid var(--ink); } .drop { width: 1px; height: 56px; background: var(--faint); margin: 20px 0 28px; } .huge { font-size: 116px; letter-spacing: -.05em; } .huge { animation: startIn .9s .3s both cubic-bezier(.2,.8,.2,1); } @keyframes startIn { from { opacity: 0; transform: translateY(-28px) scale(.8); } }` }),
  { name: 'Adding up', note: 'Payments land on the cover one by one and the month’s total counts them in.', cls: 'full',
    css: startBase + startSceneCss + `height: 100%; .cover { min-height: 100%; display: flex; flex-direction: column; } .art { flex: 1; display: flex; flex-direction: column; padding: 68px 20px 14px; } .art h1 { font-size: 46px; line-height: 1; letter-spacing: -.05em; }
      .total { display: flex; align-items: baseline; margin-top: 2px; } .total .num { font-weight: 300; } .land { margin-top: 12px; border-top: 1px solid var(--line); } .land > div { display: flex; align-items: center; gap: 12px; min-height: 52px; border-bottom: 1px solid var(--line); animation: startLand .45s backwards cubic-bezier(.2,.8,.2,1); } @keyframes startLand { from { opacity: 0; transform: translateY(-14px); } }
      .graph { position: relative; flex: 1; min-height: 120px; } .graph .scene { z-index: 0; inset: 0 -20px -14px; } .under { padding: 20px 20px 30px; }`,
    html: () => { const rows = startLanding(), total = add(startUpTo(9));
      const scene = startScene(9, 1, { low: 70, high: 8, now: false }).replace('<span class="wash"></span>', '');
      return `<div class="cover">${startSilk('~Food', `<span class="wash"></span><p class="b" style="font-size:20px;letter-spacing:-.03em">Fincy</p><h1 class="say mt16">Your spending adds itself up.</h1>
        <p class="mt24 s">Spent by 9 December</p><p class="total" data-total aria-label="${money(total)}">${STATE.hide ? `<span class="num n60">${money(total)}</span>` : `<span class="num n60">₹</span>${startRoll(total)}`}</p>
        <div class="land">${rows.map((p, i) => `<div style="animation-delay:${.5 + i * .6}s">${ui.tile(p)}<span class="f1"><b class="b">${p.name}</b></span><span class="b tn">${money(p.amount)}</span></div>`).join('')}</div>
        <div class="graph">${scene}</div>`, 'border-radius:0', 'art')}
        <div class="under"><p class="p" style="margin-bottom:16px">Fincy reads your bank messages on this phone. It asks only when unsure, and splits bills with friends. Your messages never leave the phone.</p>${startMain('Continue', { go: 'signin' })}</div></div>`; },
    mount(el) {
      if (STILL || STATE.hide) return;
      const out = el.querySelector('[data-total]'), rows = startLanding();
      let sum = add(startUpTo(9)) - add(rows);
      const show = () => Math.floor(sum / 100).toLocaleString('en-IN').split(',').forEach((g, i) => setOdo(out.querySelectorAll('.odo')[i], g));
      show();
      rows.forEach((p, i) => setTimeout(() => { sum += p.amount; if (out.isConnected) show(); }, 650 + i * 600));
    } },
  { name: 'One text', note: 'Follows one real message as it becomes a sorted payment and then a split.',
    css: startBase + `.say.big { font-size: 42px; line-height: 1.02; letter-spacing: -.05em; margin-top: 20px; } .flow { margin-top: 24px; } .flow > * { animation: startStep .5s backwards cubic-bezier(.2,.8,.2,1); } .flow > :nth-child(2) { animation-delay: .25s; } .flow > :nth-child(3) { animation-delay: .5s; } .flow > :nth-child(4) { animation-delay: .9s; } .flow > :nth-child(5) { animation-delay: 1.15s; } @keyframes startStep { from { opacity: 0; transform: translateY(12px); } }
      .sms { border: 1px solid var(--faint); border-radius: var(--r-tile) var(--r-tile) var(--r-tile) 2px; padding: 12px 14px; font-size: 15px; } .link { display: flex; align-items: center; gap: 10px; height: 36px; padding-left: 22px; } .link::before { content: ''; width: 1px; height: 100%; background: var(--faint); }
      .sorted { padding: 16px; } .wash { position: absolute; z-index: -1; inset: 0; background: color-mix(in srgb, var(--dye2) 55%, transparent); } .days { display: flex; align-items: end; justify-content: space-between; height: 44px; margin-top: 14px; border-bottom: 1px solid var(--line); } .days i { width: 3px; background: #140a04; opacity: .34; } .days i.on { opacity: 1; width: 5px; }`,
    html: () => { const p = spentRows.find(r => r.day === 19 && r.name === 'Swiggy'), food = startDaySums('Food'), top = Math.max(...food), each = p.amount / 3;
      return `<div class="sp"><p class="b mt8" style="font-size:20px;letter-spacing:-.03em">Fincy</p><h1 class="say big">Your bank texts you. Fincy keeps count.</h1>
        <div class="flow"><div class="sms"><p class="fx bt s"><span>HDFCBK</span><span>19 Dec, ${p.time}</span></p><p class="mt4">${STATE.hide ? 'Rs ••••' : 'Rs ' + p.amount / 100} debited from a/c ••4821 to VPA swiggy@icici.</p></div>
          <p class="link s">Read and sorted on your phone</p>
          ${startSilk('Food', `<span class="wash"></span><div class="fx g12">${ui.tile(p)}<div class="f1"><p class="b">${p.name}</p><p class="s">Food</p></div><p class="num n32">${money(p.amount)}</p></div><div class="days" role="img" aria-label="Food spending, day by day in December">${food.map((v, i) => `<i class="${i + 1 === p.day ? 'on' : ''}" style="height:${v ? Math.round(6 + 36 * Math.sqrt(v / top)) : 2}px"></i>`).join('')}</div><div class="fx bt s mt8"><span>Food in December</span><span class="tn">${money(spentOn('Food'))}</span></div>`, '', 'sorted')}
          <p class="link s">Split it, if friends were there</p>
          <div class="fx g12">${ui.faces(['riya', 'dev'])}<p class="f1">You, Riya and Dev</p><p class="b tn">${money(each)} each</p></div></div>
        <div class="push"><p class="p mid" style="margin-bottom:16px">It asks only when unsure. Your messages never leave the phone.</p>${startMain('Continue', { go: 'signin' })}</div></div>`; } },
]);

/* ---------- sign in ---------- */
const startOthers = (cls = '') => `<div class="stack ${cls}">${ui.btn('One-tap login', { wide: 1, icon: 'phone', go: 'name' })}${ui.btn('Continue with Google', { wide: 1, icon: 'globe', go: 'name' })}${ui.btn('Continue with Apple', { wide: 1, icon: 'lock', go: 'name' })}</div>`;
const startInvite = () => `<button class="go s" data-invite>Have an invite code?</button><div data-code hidden>${ui.field('Invite code', { hint: '8 letters or numbers' })}</div>`;
const startWireInvite = el => { const b = el.querySelector('[data-invite]'); if (b) b.onclick = () => { b.hidden = true; el.querySelector('[data-code]').hidden = false; }; };
const startMethod = (icon, title, sub) => ui.row({ tile: ui.tile({ icon }), title, sub, chevron: 1, go: 'name' });
startScreen('signin', 'Sign in', 'welcome', [
  startAlt('Number first', 'Mobile number up top, the other ways one line below.',
    () => `<div class="mt36">${startHead('Know where your money goes.', 'Split it without the maths.')}</div><div class="mt36">${ui.field('Mobile number', { hint: '10 digits', mode: 'numeric', type: 'tel' })}</div><div class="mt16">${startMain('Get OTP', { go: 'otp' })}</div>
      <p class="s mid mt16">or</p><div class="mt8">${startOthers()}</div><div class="mid mt8">${startInvite()}</div>`,
    startTerms, { mount: startWireInvite }),
  startAlt('Silk welcome', 'A coloured panel greets you; the ways in sit in a row below.',
    () => `${startSilk('~Personal', `<div style="position:absolute;inset:auto 24px 24px"><p class="say xl">Split it without the maths.</p></div>`, 'height:300px;margin:0 -8px')}
      <div class="mt24">${ui.field('Mobile number', { hint: '10 digits', mode: 'numeric', type: 'tel' })}</div><div class="mt16">${startMain('Get OTP', { go: 'otp' })}</div>
      <div class="fx g8 mt12">${[['phone', 'One-tap'], ['globe', 'Google'], ['lock', 'Apple']].map(([i, t]) => ui.btn(t, { flex: 1, small: 1, icon: i, go: 'name' })).join('')}</div><div class="mid mt8">${startInvite()}</div>`,
    startTerms, { mount: startWireInvite }),
  startAlt('All ways', 'Every way in as a row, so the fastest one is a single tap.',
    () => `<div class="mt16">${startHead('Sign in', 'Pick one. Use the same one next time.')}</div>
      <div class="hl mt24">${startMethod('flash', 'One-tap login', 'With Truecaller, no code to type')}${startMethod('globe', 'Continue with Google', 'Your Google account')}${startMethod('lock', 'Continue with Apple', 'Your Apple ID')}</div>
      <p class="s mt24">Or a code by SMS</p><div class="fx g8 mt8" style="align-items:flex-end"><div class="f1">${ui.field('Mobile number', { hint: '10 digits', mode: 'numeric', type: 'tel' })}</div>${ui.btn('Get OTP', { kind: 'full', go: 'otp' })}</div><div class="mt12">${startInvite()}</div>`,
    startTerms, { mount: startWireInvite }),
  startAlt('Big digits', 'Only your number, typed large on the keypad.',
    () => `<p class="s mt16">Know where your money goes.</p><h1 class="say mt8">Your mobile number</h1>
      <div class="fill" style="display:grid;place-content:center;min-height:150px;text-align:center"><p class="num digits" data-num>00000 00000</p><p class="s mt12" data-hint>Enter a 10-digit mobile number.</p></div>
      ${ui.keypad()}<div class="mt8">${startMain('Get OTP', { go: 'otp' })}</div><div class="fx" style="justify-content:center;gap:16px">${[['Google', 'name'], ['Apple', 'name'], ['One-tap', 'name']].map(([t, g]) => `<button class="go s" data-go="${g}">${t}</button>`).join('')}</div>${startTerms()}`,
    '', { css: `.digits { font-size: 48px; color: var(--faint); } .digits.on { color: var(--ink); } .kp button { height: 52px; } [data-key="."] { visibility: hidden; }`,
      mount(el) { let v = ''; const out = el.querySelector('[data-num]'), hint = el.querySelector('[data-hint]');
        el.querySelectorAll('[data-key]').forEach(b => b.onclick = () => { v = b.dataset.key === 'x' ? v.slice(0, -1) : (v + b.dataset.key).replace(/\D/g, '').slice(0, 10); const shown = v.padEnd(10, '0'); out.textContent = shown.slice(0, 5) + ' ' + shown.slice(5); out.classList.toggle('on', v.length > 0); hint.textContent = v.length === 10 ? 'We send a 6-digit code.' : 'Enter a 10-digit mobile number.'; }); } }),
  startAlt('Month so far', 'The silk fills with your month as you go from the welcome to the code.',
    () => `${startSilk('~Food', `${startScene(16, 9, { low: 50, high: 13 })}<div style="position:absolute;inset:auto 24px 22px"><p class="say xl">Split it without the maths.</p></div>`, 'height:308px;margin:0 -8px')}
      <div class="mt24">${ui.field('Mobile number', { hint: '10 digits', mode: 'numeric', type: 'tel' })}</div><div class="mt16">${startMain('Get OTP', { go: 'otp' })}</div>
      <div class="fx g8 mt12">${[['phone', 'One-tap'], ['globe', 'Google'], ['lock', 'Apple']].map(([i, t]) => ui.btn(t, { flex: 1, small: 1, icon: i, go: 'name' })).join('')}</div><div class="mid mt8">${startInvite()}</div>`,
    startTerms, { mount: startWireInvite, css: startSceneCss }),
  { ...startAlt('Quiet silk', 'The same page on plain paper. One faint fold of silk and a hairline of your month, nothing else.',
    () => `<div class="hush" style="${ui.dye('~Food')}" aria-hidden="true">${ui.silk('~Food')}<svg viewBox="0 0 100 100" preserveAspectRatio="none"><path d="${startHair()}"/></svg></div>
      <h1 class="say xl" style="padding-top:176px">Split it without the maths.</h1>
      <div class="mt36">${ui.field('Mobile number', { hint: '10 digits', mode: 'numeric', type: 'tel' })}</div><div class="mt16">${startMain('Get OTP', { go: 'otp' })}</div>
      <div class="fx g8 mt12">${[['phone', 'One-tap'], ['globe', 'Google'], ['lock', 'Apple']].map(([i, t]) => ui.btn(t, { flex: 1, small: 1, icon: i, go: 'name' })).join('')}</div><div class="mid mt8">${startInvite()}</div>`,
    startTerms, { mount: startWireInvite, css: `.sp { position: relative; } .hush { position: absolute; inset: -60px -20px auto; height: 400px; pointer-events: none; opacity: .3; -webkit-mask: linear-gradient(var(--ink) 25%, transparent); mask: linear-gradient(var(--ink) 25%, transparent); } .hush canvas { position: absolute; inset: 0; } .hush svg { position: absolute; inset: 90px 0 60px; width: 100%; height: 250px; } .hush path { fill: none; stroke: var(--ink); stroke-width: 1px; vector-effect: non-scaling-stroke; } .sp > :not(.hush) { position: relative; }` }), fresh: true },
]);

/* ---------- code ---------- */
const startCode = (value = '4829') => `<label class="otp"><input inputmode="numeric" maxlength="6" aria-label="6-digit code" value="${value}">${Array.from({ length: 6 }, (_, i) => `<span>${value[i] || ''}</span>`).join('')}</label>`;
const startCodeCss = `.otp { position: relative; display: grid; grid-template-columns: repeat(6, 1fr); gap: 8px; } .otp input { position: absolute; inset: 0; width: 100%; opacity: 0; font-size: 16px; } .otp span { height: 64px; display: grid; place-items: center; font-size: 32px; font-weight: 300; border-bottom: 1.5px solid var(--faint); font-feature-settings: 'tnum'; } .otp span:not(:empty) { border-color: var(--ink); }`;
const startWireCode = el => { const i = el.querySelector('.otp input'); if (i) i.oninput = () => el.querySelectorAll('.otp span').forEach((s, n) => s.textContent = i.value[n] || ''); };
const startSent = () => `Sent to ${ME.phone}`;
const startResend = () => `<div class="fx bt"><button class="go s" data-back>Change number</button><span class="s tn">Resend code in 0:24</span></div>`;
startScreen('otp', 'Enter the code', 'signin', [
  startAlt('Six lines', 'Six large places; the code fills itself from the SMS.',
    () => `${ui.top('')}<div class="mt16">${startHead('Enter the code', startSent())}</div><div class="mt36">${startCode()}</div><p class="p mt16 fx g8">${ui.icon('message', 1)}Reading the code from SMS</p><div class="mt24">${startResend()}</div>`,
    () => startMain('Verify', { go: 'name' }), { css: startCodeCss, mount: startWireCode }),
  startAlt('Silk code', 'The code lands in one coloured card.',
    () => `${ui.top('')}${startSilk('~Transport', `<div style="padding:24px 20px;display:flex;flex-direction:column;min-height:330px"><h1 class="say">Enter the code</h1><p class="mt8">${startSent()}</p><div class="pad">${startCode()}</div></div>`, 'margin:8px -8px 0')}
      <p class="p mt24">Fincy is reading the code from your SMS. You can also type it.</p><div class="mt16">${startResend()}</div>`,
    () => startMain('Verify', { go: 'name' }), { css: startCodeCss + `.pad { margin-top: auto; border-radius: var(--r-tile); padding: 6px 12px 12px; background: #140a04; } .pad .otp span { color: var(--dye2); border-color: color-mix(in srgb, var(--dye2) 45%, #140a04); }`, mount: startWireCode }),
  startAlt('Receipt', 'What was sent, where and until when, with the keypad in reach.',
    () => `${ui.top('Enter the code')}<div class="hl mt16">${ui.fact('Sent to', ME.phone)}${ui.fact('Code', '<span class="tn code" data-code>4 8 2 9 · ·</span>')}${ui.fact('Filled from SMS', 'Reading')}${ui.fact('Resend code in', '<span class="tn">0:24</span>')}${ui.fact('Wrong number?', 'Change number', { go: 'signin' })}</div>
      <div class="fill" style="min-height:16px"></div>${ui.keypad()}`,
    () => startMain('Verify', { go: 'name' }), { css: `.hl > * { border-top: 0 !important; } .code { font-size: 22px; } [data-key="."] { visibility: hidden; }`,
      mount(el) { let v = '4829'; el.querySelectorAll('[data-key]').forEach(b => b.onclick = () => { v = b.dataset.key === 'x' ? v.slice(0, -1) : (v + b.dataset.key).replace(/\D/g, '').slice(0, 6); el.querySelector('[data-code]').textContent = [...v.padEnd(6, '·')].join(' '); }); } }),
  startAlt('Giant code', 'The digits are the page. Nothing else to read.',
    () => `${ui.top('')}<div class="fill" style="display:flex;flex-direction:column;justify-content:center;align-items:center;text-align:center;min-height:250px"><p class="soft">Code sent to ${ME.phone}</p><div class="big num" data-code aria-label="Code so far 4829"><span>482</span><span>9<u>00</u></span></div><p class="s">Reading the code from SMS</p></div>
      ${ui.keypad()}`,
    () => `${startMain('Verify', { go: 'name' })}${startResend()}`, { css: `.big { font-size: 132px; line-height: .92; letter-spacing: -.05em; margin: 16px 0; display: grid; } .kp button { height: 52px; } [data-key="."] { visibility: hidden; } .big u { text-decoration: none; color: var(--line); }`,
      mount(el) { let v = '4829'; el.querySelectorAll('[data-key]').forEach(b => b.onclick = () => { v = b.dataset.key === 'x' ? v.slice(0, -1) : (v + b.dataset.key).replace(/\D/g, '').slice(0, 6); el.querySelectorAll('[data-code] span').forEach((n, i) => { const got = v.slice(i * 3, i * 3 + 3); n.innerHTML = got + `<u>${'0'.repeat(3 - got.length)}</u>`; }); }); } }),
  startAlt('Up to today', 'The code sits under your month, drawn all the way to today.',
    () => `${ui.top('')}${startSilk('~Food', `${startScene(TODAY, 16, { low: 62, high: 35 })}<div style="padding:24px 20px;display:flex;flex-direction:column;min-height:390px"><h1 class="say">Enter the code</h1><p class="mt8">${startSent()}</p><div class="pad">${startCode()}</div></div>`, 'margin:8px -8px 0')}
      <p class="p mt24">Fincy is reading the code from your SMS. You can also type it.</p><div class="mt16">${startResend()}</div>`,
    () => startMain('Verify', { go: 'name' }), { css: startCodeCss + startSceneCss + `.pad { margin-top: auto; border-radius: var(--r-tile); padding: 6px 12px 12px; background: #140a04; } .pad .otp span { color: var(--dye2); border-color: color-mix(in srgb, var(--dye2) 45%, #140a04); }`, mount: startWireCode }),
]);

/* ---------- confirm it is you ---------- */
const startOut = () => ui.btn('Sign out', { kind: 'text', wide: 1, open: 'dlg-sign-out' });
startScreen('reverify', 'Confirm it is you', 'profile', [
  startAlt('Plain ask', 'Type the number on your account and get a code.',
    () => `${ui.top('')}<div class="mt16">${startHead('Confirm it is you', 'Type the mobile number on your Fincy account. We send it a code to confirm it is you.')}</div><div class="mt36">${ui.field('Mobile number', { hint: '10 digits', mode: 'numeric', type: 'tel' })}</div><p class="s mt12">Your account number is ${ME.phone}.</p>`,
    () => startMain('Send code', { go: 'otp' }) + startOut()),
  startAlt('Silk check', 'Your account number, large on a coloured card.',
    () => `${ui.top('')}${startSilk('~Rent', `<div style="padding:24px 20px;min-height:280px;display:flex;flex-direction:column;justify-content:space-between">${ui.icon('shield')}<div><h1 class="say">Confirm it is you</h1><p class="mt12">Your account number is</p><p class="num n32 mt8">${ME.phone}</p></div></div>`, 'margin:8px -8px 0')}
      <div class="mt24">${ui.field('Type it in full', { hint: '10 digits', mode: 'numeric', type: 'tel' })}</div>`,
    () => startMain('Send code', { go: 'otp' }) + startOut()),
  startAlt('Account slip', 'Who is signed in, listed, so you know which number to type.',
    () => `${ui.top('Confirm it is you')}<div class="hl mt16">${ui.fact('Name', ME.name)}${ui.fact('Number', ME.phone)}${ui.fact('Email', ME.email)}${ui.fact('Data on this phone', 'Kept')}</div><p class="p mt16">We send the number a code. Nothing changes until it is confirmed.</p><div class="mt24">${ui.field('Mobile number', { hint: '10 digits', mode: 'numeric', type: 'tel' })}</div>`,
    () => startMain('Send code', { go: 'otp' }) + startOut(), { css: `.hl > * { border-top: 0 !important; }` }),
  startAlt('Keypad', 'The number typed large, no fields.',
    () => `${ui.top('')}<h1 class="say mid mt8">Confirm it is you</h1><p class="p mid mt8">Type the number that ends in ${ME.phone.slice(-4)}.</p><div class="fill" style="display:grid;place-content:center;min-height:130px"><p class="num digits" data-num>00000 00000</p></div>${ui.keypad()}`,
    () => startMain('Send code', { go: 'otp' }) + startOut(), { css: `.digits { font-size: 48px; color: var(--faint); } .digits.on { color: var(--ink); } .kp button { height: 54px; } [data-key="."] { visibility: hidden; }`,
      mount(el) { let v = ''; const out = el.querySelector('[data-num]'); el.querySelectorAll('[data-key]').forEach(b => b.onclick = () => { v = b.dataset.key === 'x' ? v.slice(0, -1) : (v + b.dataset.key).replace(/\D/g, '').slice(0, 10); const s = v.padEnd(10, '0'); out.textContent = s.slice(0, 5) + ' ' + s.slice(5); out.classList.toggle('on', v.length > 0); }); } }),
]);

/* ---------- name ---------- */
const startNameFoot = () => startMain('Continue', { go: 'swipes' }) + startQuiet('Skip for now', { go: 'swipes' });
const startNameField = () => ui.field('Your name', { value: ME.name });
/** Writes the typed name into every [data-name] and its first letter into [data-letter]. */
const startWireName = el => { const i = el.querySelector('input'); i.addEventListener('input', () => { const v = i.value.trim(); el.querySelectorAll('[data-name]').forEach(n => n.textContent = v || 'Your name'); el.querySelectorAll('[data-first]').forEach(n => n.textContent = v.split(' ')[0] || 'You'); el.querySelectorAll('[data-letter]').forEach(n => n.textContent = (v[0] || '?').toUpperCase()); }); };
startScreen('name', 'Your name', 'otp', [
  startAlt('One question', 'One field, one line of why.',
    () => `${ui.steps(1, 7)}<div class="mt36">${startHead('What should we call you?', 'This is how friends see you in splits.')}</div><div class="mt36">${startNameField()}</div>`, startNameFoot),
  startAlt('Name card', 'See your card the way friends will, as you type.',
    () => `${ui.steps(1, 7)}<h1 class="say m mt24">What should we call you?</h1>${startSilk('~Health', `<div style="padding:20px;min-height:232px;display:flex;flex-direction:column;justify-content:space-between"><p>Friends see</p><p class="say xl" data-name style="overflow-wrap:anywhere">${ME.name}</p></div>`, 'margin:16px -8px 0')}
      <div class="mt24">${startNameField()}</div>`, startNameFoot, { mount: startWireName }),
  startAlt('In a split', 'Shows exactly where the name turns up: in a shared bill.',
    () => `${ui.steps(1, 7)}<div class="mt24">${startHead('What should we call you?', '')}</div><div class="mt16">${startNameField()}</div>
      ${ui.sec('How friends see you')}<div class="hl">${ui.row({ still: 1, tile: `<span class="tile face ink" data-letter>A</span>`, title: '<span data-name>' + ME.name + '</span>', sub: 'Paid for beach shack dinner', end: money(440000) })}${['riya', 'dev', 'meera'].map(p => ui.row({ still: 1, tile: ui.face(p), title: PEOPLE[p].name, sub: 'owes <span data-first>' + ME.first + '</span>', end: money(110000) })).join('')}</div>`,
    startNameFoot, { mount: startWireName }),
  startAlt('Huge name', 'Your name fills the page as you type it.',
    () => `${ui.steps(1, 7)}<div class="fill big" style="display:flex;flex-direction:column;justify-content:center;min-height:300px"><span class="tile face lg ink" data-letter style="margin-bottom:28px">A</span><p class="say m soft" style="margin-bottom:16px">What should we call you?</p>${startNameField()}<p class="s mt12">This is how friends see you in splits.</p></div>`,
    startNameFoot, { css: `.big .fd > span { position: absolute; opacity: 0; } .big .fd input { font-size: 44px !important; font-weight: 300; letter-spacing: -.05em; height: 64px !important; text-align: left !important; }`, mount: startWireName }),
]);

/* ---------- swipe practice ---------- */
const startPractice = [
  { p: startShop('Ramesh Kumar'), cat: 'Groceries', body: 'Yesterday, 9:42 pm. Your last 4 payments to Ramesh were groceries.' },
  { p: startShop('Imran Khan'), cat: 'Transport', body: 'Yesterday, 6:12 pm. Evening payments this size are usually an auto ride.' },
  { p: startShop('Sunrise Tuition'), cat: 'Personal', body: '21 Dec. A first payment to this name.' },
];
const startAsk = q => `${money(q.p.amount)} for ${q.cat.toLowerCase()}?`;
/** Makes el follow the finger. A drag past 90px, or the returned function, sends it away: way 1 is yes, -1 later. */
function startDrag(el, { move, done }) {
  let from = null, gone = false;
  const put = x => { el.style.transform = x ? `translateX(${x}px) rotate(${x / 40}deg)` : ''; move?.(Math.max(-1, Math.min(1, x / 90))); };
  const leave = way => { if (gone) return; gone = true; el.style.transition = 'transform .28s ease-in, opacity .28s'; el.style.transform = `translateX(${way * 460}px) rotate(${way * 9}deg)`; el.style.opacity = 0; setTimeout(() => done(way), STILL ? 0 : 260); };
  el.style.touchAction = 'pan-y';
  el.onpointerdown = e => { if (!e.target.closest('button')) { from = e.clientX; el.setPointerCapture(e.pointerId); el.style.transition = 'none'; } };
  el.onpointermove = e => { if (from !== null) put(e.clientX - from); };
  el.onpointerup = el.onpointercancel = e => { if (from === null) return; const x = e.clientX - from; from = null; el.style.transition = 'transform .3s'; if (Math.abs(x) > 90) return leave(Math.sign(x)); put(0); };
  return leave;
}
/** A practice deck: draws card n into [data-deck]; the [data-yes] and [data-later] buttons answer it too. */
function startDeck(el, card, move) {
  const spot = el.querySelector('[data-deck]'), count = [0, 0];
  let n = 0;
  const paint = () => {
    const q = startPractice[n];
    spot.innerHTML = q ? card(q, n) : `<div class="end-card"><p class="say">That is all there is to it.</p><p class="p mt12">${count[0]} yes, ${count[1]} left for later. These were practice cards.</p><button class="btn line mt24" data-again>Practise again</button></div>`;
    move?.(0);
    const tally = el.querySelector('[data-tally]');
    if (tally) tally.textContent = `${count[0]} yes, ${count[1]} later`;
    const top = spot.querySelector('[data-card]');
    const leave = top && startDrag(top, { move, done: way => { count[way > 0 ? 0 : 1]++; n++; paint(); } });
    const yes = el.querySelector('[data-yes]'), later = el.querySelector('[data-later]');
    if (yes) { yes.onclick = () => leave?.(1); later.onclick = () => leave?.(-1); yes.disabled = later.disabled = !q; }
    const again = spot.querySelector('[data-again]');
    if (again) again.onclick = () => { n = 0; count[0] = count[1] = 0; paint(); };
    Silk.soon();
  };
  paint();
}
const startYesNo = () => `<div class="fx g8"><button class="btn line f" data-later>${ui.icon('back', 1)}Later</button><button class="btn line f" data-yes>Yes${ui.icon('next', 1)}</button></div>`;
const startSwipeFoot = () => startMain('Next', { go: 'sms-access' });
const startSwipeHead = () => `${ui.steps(2, 7)}<div class="mt24">${startHead('Swipe right for yes, left for later.', 'When Fincy is not sure, it asks. Try it on this card.')}</div>`;
startScreen('swipes', 'Learn to swipe', 'name', [
  startAlt('Practice card', 'A real question card to throw right or left.',
    () => `${startSwipeHead()}<div data-deck class="deck"></div><div class="mt16">${startYesNo()}</div>`, startSwipeFoot,
    { css: `.deck { margin: 24px -8px 0; min-height: 250px; display: grid; } .end-card { align-self: center; padding: 0 8px; }`,
      mount(el) { startDeck(el, q => `<div data-card>${ui.ask(askColour(q.p.name, q.cat), `<b class="b">${q.p.name}</b><h2 class="say" style="margin-top:72px">${startAsk(q)}</h2><p class="p mt12">${q.body}</p>`, 'height:100%')}</div>`); } }),
  startAlt('Two sides', 'The side you drag towards lights up with its answer.',
    () => `${startSwipeHead()}<div class="stage mt24"><div class="side" data-side="later">${ui.icon('clock')}Later</div><div class="side r" data-side="yes">${ui.icon('check')}Yes</div><div data-deck class="deck"></div></div><div class="mt16">${startYesNo()}</div>`,
    startSwipeFoot, { css: `.stage { position: relative; margin-inline: -20px; height: 280px; } .side { position: absolute; top: 0; bottom: 0; left: 0; width: 50%; display: flex; flex-direction: column; justify-content: center; align-items: start; gap: 8px; padding: 0 16px; font-size: 16px; opacity: .35; } .side.r { left: auto; right: 0; align-items: end; } .deck { position: absolute; inset: 0 72px; display: grid; } .deck > [data-card] { display: flex; flex-direction: column; } .deck .onsilk { flex: 1; padding: 18px 16px; display: flex; flex-direction: column; justify-content: space-between; } .end-card { align-self: center; position: relative; background: var(--page); margin: 0 -52px; padding: 12px; text-align: center; }`,
      mount(el) { startDeck(el, q => `<div data-card>${startSilk(q.cat, `<b class="b">${q.p.name}</b><div><p class="num n44">${money(q.p.amount)}</p><p class="say m mt8">for ${q.cat.toLowerCase()}?</p></div><p class="s">${q.p.time}</p>`)}</div>`, x => { el.querySelector('[data-side="later"]').style.opacity = .35 + Math.max(0, -x) * .65; el.querySelector('[data-side="yes"]').style.opacity = .35 + Math.max(0, x) * .65; }); } }),
  startAlt('Three rows', 'Practise on a short list; each row swipes on its own.',
    () => `${ui.steps(2, 7)}<div class="mt24">${startHead('Swipe right for yes, left for later.', 'Drag a row, or use its two buttons.')}</div><div class="fx bt mt24 s"><span>Practice questions</span><span class="tn" data-tally>0 yes, 0 later</span></div>
      <p class="s mt4">Yes sorts the payment. Later keeps the question in your inbox.</p><div class="list mt8">${startPractice.map((q, i) => `<div class="slot" data-slot="${i}"><span class="under">Yes</span><span class="under">Later</span><div class="it" data-card><div class="fx g12">${ui.cat(q.cat)}<div class="f1"><p class="b">${q.p.name}</p><p class="s">${startAsk(q)}</p></div><button class="ib" data-way="-1" aria-label="Later">${ui.icon('clock')}</button><button class="ib" data-way="1" aria-label="Yes">${ui.icon('check')}</button></div></div></div>`).join('')}</div>`,
    startSwipeFoot, { css: `.list { margin-inline: -20px; border-top: 1px solid var(--line); } .slot { position: relative; border-bottom: 1px solid var(--line); overflow: hidden; } .under { position: absolute; inset: 0; display: flex; align-items: center; padding: 0 20px; font-weight: 500; background: var(--press); } .under + .under { justify-content: flex-end; background: var(--raised); } .it { position: relative; background: var(--page); padding: 14px 8px 14px 20px; } .slot.done .under { display: none; } .answered { min-height: 76px; display: flex; align-items: center; justify-content: space-between; padding: 0 20px; color: var(--soft); }`,
      mount(el) {
        const count = [0, 0];
        el.querySelectorAll('[data-slot]').forEach(slot => {
          const q = startPractice[slot.dataset.slot], it = slot.querySelector('.it'), [y, l] = slot.querySelectorAll('.under');
          const leave = startDrag(it, { move: x => { y.style.visibility = x > 0 ? '' : 'hidden'; l.style.visibility = x < 0 ? '' : 'hidden'; }, done: way => { count[way > 0 ? 0 : 1]++; slot.classList.add('done'); slot.innerHTML = `<div class="answered"><span>${q.p.name}</span><span class="b">${way > 0 ? q.cat : 'Later'}</span></div>`; el.querySelector('[data-tally]').textContent = `${count[0]} yes, ${count[1]} later`; } });
          slot.querySelectorAll('[data-way]').forEach(b => b.onclick = () => leave(+b.dataset.way));
        });
      } }),
  startAlt('Whole card', 'One card as big as the phone, and nothing else to learn.',
    () => `${ui.steps(2, 7)}<div data-deck class="deck fill"></div><p class="mid b mt16">Swipe right for yes, left for later</p><div class="fx bt mt8"><button class="btn text" data-later>${ui.icon('back', 1)}Later</button><button class="btn text" data-yes>Yes${ui.icon('next', 1)}</button></div>`,
    startSwipeFoot, { css: `.deck { display: flex; flex-direction: column; min-height: 420px; margin: 16px -8px 0; } .deck > [data-card], .deck > .end-card { flex: 1; display: flex; flex-direction: column; } .deck .ask { flex: 1; padding: 24px; } .end-card { justify-content: center; padding: 0 8px; } .end-card .btn { align-self: start; }`,
      mount(el) { startDeck(el, (q, n) => `<div data-card>${ui.ask(askColour(q.p.name, q.cat), `<p class="fx bt b"><span>${q.p.name}</span><span>${n + 1} of ${startPractice.length}</span></p><div class="grow"><p class="num" style="font-size:96px">${money(q.p.amount)}</p><p class="say mt12">for ${q.cat.toLowerCase()}?</p><p class="p mt16">${q.body}</p></div>`)}</div>`); } }),
]);

/* ---------- SMS access ---------- */
const startStays = 'The text of your messages never leaves your phone. Transaction details, never message text, may later leave it for sync and backup. A category for a UPI ID is shared only if you opt in.';
const startAlerts = 'While payment alerts are on, Fincy reads new bank SMS in the background to notify you.';
const startSmsFoot = () => startMain('Allow SMS access', { go: 'banks-step', say: 'SMS access allowed' }) + startQuiet('Not now', { go: 'banks-step' });
const startInbox = [['HDFCBK', 'Rs 486 debited from a/c ••4821 to swiggy@icici', 1], ['slice', 'Rs 1,299 received in your account ••0937', 1], ['AX-OTPSMS', '482913 is your one-time password', 0], ['Mum', 'Reached home? Call me', 0], ['OFFERS', 'Flat 50% off this weekend only', 0]];
startScreen('sms-access', 'SMS access', 'swipes', [
  startAlt('Plain words', 'What is read, what is not and where it stays, in three short blocks.',
    () => `${ui.steps(3, 7)}<div class="mt24">${startHead('Read bank messages on this phone', '')}</div>
      <div class="hl mt24">${startLine('check', 'Reads', 'Bank and payment SMS, to track your spending')}${startLine('close', 'Never reads', 'Personal messages and one-time passwords (OTPs)')}${startLine('lock', 'Stays on this phone', 'The text of your messages never leaves it')}</div>
      <p class="s mt16">Transaction details, never message text, may later leave your phone for sync and backup. A category for a UPI ID is shared only if you opt in. ${startAlerts}</p>`,
    startSmsFoot),
  startAlt('The promise', 'Leads with the one thing that matters: the words stay with you.',
    () => `${ui.steps(3, 7)}${startSilk('~Subscriptions', `<div style="padding:22px;min-height:250px;display:flex;flex-direction:column;justify-content:space-between">${ui.icon('shield')}<h1 class="say xl">Your messages stay on this phone.</h1></div>`, 'margin:16px -8px 0')}
      <p class="mt24">Fincy reads bank and payment SMS to track your spending. It ignores personal messages and one-time passwords (OTPs).</p><p class="s mt12">${startStays} ${startAlerts}</p>`,
    startSmsFoot),
  startAlt('Read or not', 'A table of message types, each marked read or skipped.',
    () => `${ui.steps(3, 7)}<div class="mt16">${startHead('Read bank messages on this phone', '', 'm')}</div>
      <div class="mt16">${startCells(['Message', 'Fincy'], [['Bank debit and credit alerts', startMark(1)], ['UPI and card payments', startMark(1)], ['One-time passwords', startMark(0)], ['Personal messages', startMark(0)]])}</div>
      <div class="mt24">${startCells(['What leaves your phone', ''], [['Message text', '<span class="b">Never</span>'], ['Transaction details', 'Later, for sync and backup'], ['Category for a UPI ID', 'Only if you opt in']])}</div>
      <p class="s mt16">${startAlerts}</p>`,
    startSmsFoot, { css: startTable + `.tb td + td { max-width: 170px; }` }),
  startAlt('Your inbox', 'Sorts a sample inbox in front of you: what is read lights up.',
    () => `${ui.steps(3, 7)}<div class="mt24">${startHead('Only the bank ones', 'A sample inbox. Fincy opens what is bright.')}</div>
      <div class="box mt24">${startInbox.map(([from, text, read]) => `<div class="m ${read ? '' : 'off'}"><p class="fx bt"><b class="b">${from}</b><span class="s">${read ? 'Read' : 'Skipped'}</span></p><p class="s one">${text}</p></div>`).join('')}</div>
      <details class="mt8"><summary>Where does it go?</summary><p class="s">${startStays} ${startAlerts}</p></details>`,
    startSmsFoot, { css: `.m { padding: 11px 14px; border: 1px solid var(--ink); border-radius: var(--r-tile); margin-bottom: 6px; } .m.off { border: 1px dashed var(--line); color: var(--soft); } .one { overflow: hidden; white-space: nowrap; text-overflow: ellipsis; } .m.off .one { color: var(--soft); } summary { min-height: 44px; display: flex; align-items: center; text-decoration: underline; text-underline-offset: 5px; text-decoration-color: var(--faint); cursor: pointer; }` }),
]);

/* ---------- banks ---------- */
const startFound = BANKS.map(b => ({ name: b.name, end: b.end, sub: `${b.kind} ••${b.end}` }));
const startOtherBanks = [['Banks', ['State Bank of India', 'Axis Bank', 'Kotak Mahindra Bank', 'Bank of India', 'Punjab National Bank', 'IDFC FIRST Bank']], ['Small finance banks', ['AU Small Finance Bank', 'Equitas Small Finance Bank']], ['Payments banks', ['Airtel Payments Bank', 'India Post Payments Bank']]];
const startBankRow = (name, sub, on) => ui.row({ still: 1, tile: ui.tile({ name }), title: name, sub, after: ui.check(on, name) });
const startRequest = () => `<button class="go s" data-ask>My bank isn't listed</button><div data-req hidden><div class="mt8">${ui.field('Bank name')}</div><div class="mt12">${ui.btn('Send request', { wide: 1, cls: 'send' })}</div></div><p class="p mt8" data-thanks hidden>Thanks. We'll add your bank soon.</p>`;
const startWireRequest = el => { const ask = el.querySelector('[data-ask]'); if (!ask) return; const box = el.querySelector('[data-req]'); ask.onclick = () => { ask.hidden = true; box.hidden = false; }; el.querySelector('.send').onclick = () => { box.hidden = true; el.querySelector('[data-thanks]').hidden = false; }; };
const startBankFoot = () => startMain('Continue', { go: 'email-link' });
startScreen('banks-step', 'Your banks', 'sms-access', [
  startAlt('Tick yours', 'Banks found on your phone come ticked; search for the rest.',
    () => `${ui.steps(4, 7)}<div class="mt24">${startHead('Make sure your bank is listed', 'Fincy reads messages from these.')}</div><div class="mt16">${ui.find('Search banks')}</div>
      ${ui.sec('Found on your phone')}${startFound.map(b => startBankRow(b.name, b.sub, true)).join('')}
      ${ui.sec('Also supported')}${startOtherBanks[0][1].map(n => startBankRow(n, 'Bank', false)).join('')}<div class="mt16">${startRequest()}</div><p class="s mt8">We saw messages from 2 senders we can't read yet.</p><div class="mt16">${startBankFoot()}</div>`,
    '', { mount: startWireRequest }),
  startAlt('Found three', 'Your three banks named large; others one tap each.',
    () => `${ui.steps(4, 7)}${startSilk('~Shopping', `<div style="padding:20px 20px 8px"><p>Found on your phone</p>${startFound.map(b => `<div class="fx bt bk"><span class="say m">${b.name}</span><span class="tn">••${b.end}</span></div>`).join('')}</div>`, 'margin:16px -8px 0')}
      <h2 class="mt24">Bank somewhere else too?</h2><div class="mt12">${ui.chips([...startOtherBanks[0][1].slice(0, 5), 'AU Small Finance'].map(n => ui.chip(n.replace(' Mahindra Bank', '').replace(' Bank', ''))))}</div><div class="mt12">${startRequest()}</div>`,
    startBankFoot, { css: `.bk { padding: 14px 0; border-top: 1px solid var(--line); }`, mount: startWireRequest }),
  startAlt('Full register', 'Every supported bank in one ruled list, grouped by kind.',
    () => `${ui.steps(4, 7)}<div class="mt16">${startHead('Supported banks', '', 'm')}</div><p class="s mt8">3 found on your phone, 2 senders we can't read yet.</p>
      ${[['On your phone', startFound.map(b => b.name), true], ...startOtherBanks.map(g => [...g, false])].map(([head, names, on]) => `<p class="hd">${head}</p>${names.map(n => `<div class="ln"><span class="f1">${n}</span>${ui.check(on, n)}</div>`).join('')}`).join('')}<div class="mt16">${startRequest()}</div>`,
    startBankFoot, { css: `.hd { font-size: 13px; color: var(--soft); border-bottom: 1px solid var(--ink); padding: 20px 0 6px; } .ln { display: flex; align-items: center; gap: 12px; min-height: 46px; border-bottom: 1px solid var(--line); font-size: 15px; }`, mount: startWireRequest }),
  startAlt('One by one', 'Confirms each bank found, one question at a time.',
    () => `${ui.steps(4, 7)}<div class="fill one" data-one style="min-height:420px"></div>`,
    () => startQuiet('Continue', { go: 'email-link' }), { css: `.one { display: flex; flex-direction: column; justify-content: center; text-align: center; align-items: center; } .one .btn { width: 100%; } .dots { font-size: 13px; color: var(--soft); }`,
      mount(el, { go }) { let n = 0; const yes = []; const spot = el.querySelector('[data-one]');
        const paint = () => { const b = startFound[n];
          spot.innerHTML = b ? `<p class="dots">${n + 1} of ${startFound.length} found on your phone</p><div class="tile lg" style="margin:28px 0 20px">${b.name[0]}</div><h1 class="say xl">${b.name}</h1><p class="p mt12">${b.sub}</p><p class="say m mt36">Is this yours?</p><div class="stack mt24" style="width:100%"><button class="btn full w" data-ans="1">Yes, it is mine</button><button class="btn line w" data-ans="0">No, leave it out</button></div>`
            : `<h1 class="say xl">${yes.length} ${yes.length === 1 ? 'bank' : 'banks'}</h1><p class="p mt12">${yes.join(', ') || 'None picked'}</p><p class="s mt16">We saw messages from 2 senders we can't read yet.</p><div class="stack mt24" style="width:100%"><button class="btn full w" data-done>Continue</button></div>`;
          spot.querySelectorAll('[data-ans]').forEach(x => x.onclick = () => { if (+x.dataset.ans) yes.push(b.name); n++; paint(); });
          const done = spot.querySelector('[data-done]'); if (done) done.onclick = () => go('email-link');
          el.querySelector('.push').hidden = !b; };
        paint(); } }),
]);

/* ---------- email ---------- */
const startMailFoot = () => startMain('Link Gmail', { go: 'notif-access', say: 'Gmail linked' }) + startQuiet('Not now', { go: 'notif-access' });
const startMailNote = 'You can unlink Gmail any time in Settings. Google will ask for read-only access to your mail next.';
startScreen('email-link', 'Link Gmail', 'banks-step', [
  startAlt('Two lines', 'What is read and where it stays. Skip it if you like.',
    () => `${ui.steps(5, 7)}<div class="mt24">${startHead('Read bank emails on this phone', 'Optional. For banks that only email.')}</div>
      <div class="hl mt24">${startLine('mail', 'Reads', 'Only bank and card alert emails, found by the sender address. Your other mail is never opened.')}${startLine('lock', 'Stays here', 'Processed on this phone. Only transaction details are kept; the email text never leaves it.')}</div><p class="s mt16">${startMailNote}</p>`,
    startMailFoot),
  startAlt('Mail card', 'A sample alert email on colour, so you know what it picks up.',
    () => `${ui.steps(5, 7)}${startSilk('~Transport', `<div style="padding:20px;min-height:250px;display:flex;flex-direction:column;justify-content:space-between"><p class="fx bt"><b class="b">alerts@icicibank.com</b>${ui.icon('mail')}</p><div><p class="num n44">${money(129900)}</p><p class="say m mt8">spent on card ••7710 at Amazon</p></div></div>`, 'margin:16px -8px 0')}
      <h1 class="say mt24">Some banks only email.</h1><p class="p mt12">Fincy opens only bank and card alerts, on this phone. The email text never leaves it.</p><p class="s mt12">${startMailNote}</p>`,
    startMailFoot),
  startAlt('Who emails', 'Shows which of your banks you would miss without it.',
    () => `${ui.steps(5, 7)}<div class="mt16">${startHead('Read bank emails on this phone', '', 'm')}</div>
      <div class="mt24">${startCells(['Your account', 'Alerts come by'], [['HDFC Bank ••4821', 'SMS'], ['slice ••0937', 'SMS'], ['ICICI card ••7710', '<span class="b">Email</span>']])}</div>
      <div class="mt24">${startCells(['With Gmail linked', ''], [['Bank and card alerts', startMark(1)], ['All your other mail', startMark(0, '', 'Never opened')], ['Email text', 'Stays on this phone'], ['Transaction details', 'Kept']])}</div><p class="s mt16">${startMailNote}</p>`,
    startMailFoot, { css: startTable }),
  startAlt('Envelope', 'One big picture: an email goes in, a payment comes out.',
    () => `${ui.steps(5, 7)}<div class="fill" style="display:flex;flex-direction:column;justify-content:center;text-align:center;min-height:400px">
        <div class="env"><p class="s">From alerts@icicibank.com</p><p class="b mt8">Transaction alert for card ••7710</p></div><span class="drop" aria-hidden="true"></span>
        <p class="num" style="font-size:84px">${money(129900)}</p><p class="p mt8">Amazon, shopping</p><h1 class="say m mt36">Catch the payments that only email</h1><p class="s mt12">Only bank alerts are read, on this phone. ${startMailNote}</p></div>`,
    startMailFoot, { css: `.env { border: 1px solid var(--faint); border-radius: var(--r-tile); padding: 16px; text-align: left; } .drop { width: 1px; height: 40px; background: var(--faint); margin: 12px auto 20px; }` }),
]);

/* ---------- payment notifications ---------- */
const startNotifFoot = () => startMain('Allow notification access', { go: 'notif-permission', say: 'Notification access allowed' }) + startQuiet('Not now', { go: 'notif-permission' });
const startNotifNever = 'It ignores all other apps, your chats and one-time passwords (OTPs). It does not read SMS this way.';
const startNotifStays = 'The text of notifications never leaves your phone. You can switch this off any time in Android settings.';
const startNotifGmail = 'When the Gmail app shows a new email, Fincy checks your linked Gmail for bank emails. It does not read the Gmail notification itself.';
const startNote = 'Android opens a settings screen. Switch Fincy on there, then come back.';
const startToast = (app, text, time = 'now') => `<div class="toast"><p class="fx bt s"><span>${app}</span><span>${time}</span></p><p class="b mt4">${text}</p></div>`;
const startToastCss = `.toast { background: #140a04; color: var(--dye2); border-radius: 18px; padding: 12px 16px; } .toast + .toast { margin-top: 8px; } .toast .s { color: var(--dye2); }`;
startScreen('notif-access', 'Payment notifications', 'email-link', [
  startAlt('Reads, never', 'The two lists side by side in plain words.',
    () => `${ui.steps(6, 7)}<div class="mt24">${startHead('Read payment notifications', 'Optional. Catches payments that send no SMS.')}</div>
      <div class="hl mt24">${startLine('check', 'Reads', 'Payment, bank and shopping apps such as Google Pay, PhonePe, Paytm and Amazon')}${startLine('close', 'Never reads', startNotifNever)}</div>
      <p class="s mt16">${startNotifStays} ${startNotifGmail}</p><p class="s mt12">${startNote}</p>`,
    startNotifFoot),
  startAlt('What it catches', 'Sample payment alerts on colour show the gap it fills.',
    () => `${ui.steps(6, 7)}${startSilk('~Groceries', `<div style="padding:16px 14px">${startToast('Google Pay', `You paid ${money(24300)} to Swiggy`)}${startToast('PhonePe', `${money(9300)} sent to Rapido`, '8:51 am')}${startToast('Paytm', `Paid ${money(38700)} at Blinkit`, '11:04 am')}</div>`, 'margin:16px -8px 0')}
      <h1 class="say mt24">Catch payments with no SMS.</h1><p class="p mt12">Only payment, bank and shopping apps. ${startNotifNever}</p><p class="s mt12">${startNotifStays} ${startNotifGmail} ${startNote}</p>`,
    startNotifFoot, { css: startToastCss }),
  startAlt('App by app', 'A table of your apps, read or skipped.',
    () => `${ui.steps(6, 7)}<div class="mt16">${startHead('Read payment notifications', '', 'm')}</div>
      <div class="mt16">${startCells(['App', 'Fincy'], [['Google Pay', startMark(1)], ['PhonePe', startMark(1)], ['Paytm', startMark(1)], ['Amazon and bank apps', startMark(1)], ['Gmail', 'Sync cue only'], ['WhatsApp and chats', startMark(0)], ['One-time passwords', startMark(0)], ['Every other app', startMark(0)]])}</div>
      <p class="s mt16">${startNotifStays} ${startNotifGmail} ${startNote}</p>`,
    startNotifFoot, { css: startTable }),
  startAlt('The switch', 'Rehearses the Android settings screen you are about to see.',
    () => `${ui.steps(6, 7)}<div class="mt24">${startHead('One switch in Android settings', startNote)}</div>
      <div class="mock mt24"><p class="s">Settings, notification access</p>${[['Fincy', true], ['Smart watch', false], ['Car display', false]].map(([n, me]) => `<div class="fx bt ln ${me ? 'me' : ''}"><span class="fx g12">${ui.tile({ name: n }, me ? 'ink' : '')}<span class="b">${n}</span></span>${ui.toggle(false, n)}</div>`).join('')}</div>
      <p class="mt16 b">Reads payment, bank and shopping apps only.</p><p class="s mt8">${startNotifNever} ${startNotifStays} ${startNotifGmail}</p>`,
    startNotifFoot, { css: `.mock { border: 1px solid var(--faint); border-radius: var(--r-card); padding: 16px 16px 8px; } .ln { min-height: 62px; border-bottom: 1px solid var(--line); opacity: .45; } .ln:last-child { border: 0; } .ln.me { opacity: 1; }` }),
]);

/* ---------- permission to notify ---------- */
const startNudges = [['split', 'Split prompts', 'When a payment looks like one you share.'], ['warn', 'Unusual spending', 'A heads up before a bill surprises you.'], ['bell', 'Payments', 'Money in and out, as Fincy reads it.']];
const startAllowFoot = () => startMain('Allow notifications', { go: 'import-reading', say: 'Notifications allowed' }) + startQuiet('Not now', { go: 'import-reading' });
const startLater = 'You choose which, any time in Settings.';
startScreen('notif-permission', 'Notifications', 'notif-access', [
  startAlt('Three nudges', 'The three kinds of notice, listed.',
    () => `${ui.steps(7, 7)}<div class="mt24">${startHead('Stay in the loop', 'Fincy can nudge you at the right moment. ' + startLater)}</div><div class="hl mt24">${startNudges.map(n => startLine(...n)).join('')}</div>`,
    startAllowFoot),
  startAlt('Samples', 'Real-looking notices on colour, so you know what you are saying yes to.',
    () => `${ui.steps(7, 7)}${startSilk('~Entertainment', `<div style="padding:16px 14px">${startToast('Fincy, split', `Dinner was ${money(440000)}. Split it with Goa trip?`)}${startToast('Fincy, unusual', `BESCOM ${money(126400)} is due around 8 Jan`, '2 h')}${startToast('Fincy, payment', `${money(23700)} paid to Uber`, '5:30 pm')}</div>`, 'margin:16px -8px 0')}
      <h1 class="say mt24">Stay in the loop</h1><p class="p mt12">Only when there is something to do. ${startLater}</p>`,
    startAllowFoot, { css: startToastCss }),
  startAlt('Pick now', 'Switch each kind on or off before allowing.',
    () => `${ui.steps(7, 7)}<div class="mt24">${startHead('Stay in the loop', 'Pick what Fincy may tell you about.')}</div>
      <div class="hl mt24">${[...startNudges, ['users', 'Split updates', 'Invites, new splits and settlements.'], ['repeat', 'Your patterns', 'A routine to confirm.']].map(([i, t, s], n) => startLine(i, t, s, ui.toggle(n < 4, t))).join('')}</div>`,
    startAllowFoot),
  startAlt('Lock screen', 'One notice at a time, shown as it would arrive.',
    () => `${ui.steps(7, 7)}<div class="fill" style="display:flex;flex-direction:column;justify-content:center;text-align:center;min-height:420px"><p class="num" style="font-size:92px">9:41</p><p class="soft mt8">Wednesday, 23 December</p><div class="slot mt36" data-slot></div><div class="mt16">${ui.seg(['Split', 'Unusual', 'Payment'])}</div><h1 class="say m mt24">Stay in the loop</h1><p class="s mt8">${startLater}</p></div>`,
    startAllowFoot, { css: `.slot { text-align: left; min-height: 92px; } .toast { background: var(--press); border-radius: 18px; padding: 12px 16px; } .seg { justify-content: center; }`,
      mount(el) { const list = [() => startToast('Fincy', `Dinner was ${money(440000)}. Split it with Goa trip?`), () => startToast('Fincy', `BESCOM ${money(126400)} is due around 8 Jan`), () => startToast('Fincy', `${money(23700)} paid to Uber`)], slot = el.querySelector('[data-slot]');
        const paint = i => slot.innerHTML = list[i](); el.querySelectorAll('.seg button').forEach((b, i) => b.onclick = () => paint(i)); paint(0); } }),
]);

/* ---------- iPhone: Shortcuts ---------- */
const startSteps = [
  ['Add the shortcut', 'Tap Add to Shortcuts, then Add Shortcut.', 'Add to Shortcuts', 'Opening Shortcuts'],
  ['Turn it on', 'Tap Open Automation and switch the automation on.', 'Open Automation', 'Opening Shortcuts'],
  ['Allow it once', 'Tap Allow the first time it runs.', '', ''],
];
const startShortFoot = () => startMain('I have set it up', { go: 'notif-permission', say: 'Shortcut ready' }) + startQuiet('Set up later', { go: 'notif-permission' });
const startShortBody = 'iPhone has no SMS access, so a Shortcut hands each bank message to Fincy.';
const startMock = i => [
  `<div class="sh"><p class="s">Shortcuts</p><p class="b mt8">Send bank SMS to Fincy</p><p class="key mt12">Add Shortcut</p></div>`,
  `<div class="sh"><p class="s">Automation</p><div class="fx bt mt8"><span class="b">When I get a message</span><span class="sw" aria-hidden="true"></span></div><p class="s mt4">Run Send bank SMS to Fincy</p></div>`,
  `<div class="sh mid"><p class="b">Allow "Send bank SMS to Fincy" to share with Fincy?</p><div class="fx g8 mt12"><p class="key f1 off">Don't Allow</p><p class="key f1">Allow</p></div></div>`,
][i];
const startMockCss = `.sh { border: 1px solid var(--faint); border-radius: 20px; padding: 16px; } .key { background: var(--ink); color: var(--page); border-radius: 12px; padding: 10px; text-align: center; font-weight: 500; font-size: 15px; } .key.off { background: var(--press); color: var(--ink); } .sw { width: 46px; height: 28px; border-radius: 14px; background: var(--ink); position: relative; flex: none; } .sw::after { content: ''; position: absolute; width: 22px; height: 22px; border-radius: 50%; background: var(--page); right: 3px; top: 3px; }`;
startScreen('shortcuts', 'iPhone setup', 'welcome', [
  startAlt('Three steps', 'A short checklist; tick each step as you go.',
    () => `${ui.top('')}${startHead('Set up Shortcuts', startShortBody + ' Three steps.')}<div class="hl mt24">${startSteps.map(([t, s, act, said]) => `<div class="st"><div class="fx g16" style="align-items:flex-start">${ui.check(false, t)}<div class="f1"><p class="b">${t}</p><p class="s mt4">${s}</p>${act ? `<div class="mt12">${ui.btn(act, { small: 1, say: said })}</div>` : ''}</div></div></div>`).join('')}</div>`,
    startShortFoot, { css: `.st { padding: 18px 0; }` }),
  startAlt('Current step', 'The step you are on is lit; the rest wait below.',
    () => `${ui.top('Set up Shortcuts')}<div data-flow></div>`, startShortFoot,
    { css: `.wait-st { display: flex; justify-content: space-between; align-items: center; width: 100%; min-height: 56px; border-bottom: 1px solid var(--line); }`,
      mount(el, { say }) { let n = 0; const spot = el.querySelector('[data-flow]');
        const paint = () => { const [t, s, act, said] = startSteps[n];
          spot.innerHTML = `${startSilk('~Personal', `<div style="padding:22px;min-height:290px;display:flex;flex-direction:column"><p>Step ${n + 1} of 3</p><h2 class="say xl" style="margin-top:auto;padding-top:32px">${t}</h2><p class="mt12" style="font-size:17px">${s}</p><div class="fx g8 mt24">${act ? `<button class="btn f act" style="background:#140a04;color:var(--dye2);border-color:#140a04">${act}</button>` : ''}${n < 2 ? '<button class="btn line f nx" style="border-color:#140a0466">Done, next</button>' : ''}</div></div>`, 'margin:12px -8px 0')}
            <div class="mt16">${startSteps.map((x, i) => i === n ? '' : `<button class="wait-st" data-n="${i}"><span class="${i < n ? 'soft' : ''}">${x[0]}</span><span class="s">${i < n ? 'Done' : 'Next'}</span></button>`).join('')}</div>`;
          const a = spot.querySelector('.act'); if (a) a.onclick = () => say(said);
          const nx = spot.querySelector('.nx'); if (nx) nx.onclick = () => { n++; paint(); };
          spot.querySelectorAll('[data-n]').forEach(b => b.onclick = () => { n = +b.dataset.n; paint(); });
          Silk.soon(); };
        paint(); } }),
  startAlt('With pictures', 'All three steps at once, each with what the iPhone shows.',
    () => `${ui.top('')}${startHead('Set up Shortcuts', startShortBody, 'm')}${startSteps.map(([t, s, act, said], i) => `<div class="blk"><div class="fx bt g12"><h2>${t}</h2>${act ? `<button class="go s" data-say="${said}">${act}</button>` : ''}</div><p class="s mt4" style="margin-bottom:12px">${s}</p>${startMock(i)}</div>`).join('')}`,
    startShortFoot, { css: startMockCss + `.blk { border-top: 1px solid var(--line); margin-top: 24px; padding-top: 16px; }` }),
  startAlt('Screen by screen', 'One picture and one instruction at a time.',
    () => `${ui.top('')}<div data-flow class="fill" style="display:flex;flex-direction:column;min-height:520px"></div>`, () => startQuiet('Set up later', { go: 'notif-permission' }),
    { css: startMockCss + `.pic { margin: auto 0; } .pic .sh { padding: 22px; }`,
      mount(el, { go, say }) { let n = 0; const spot = el.querySelector('[data-flow]');
        const paint = () => { const [t, s, act, said] = startSteps[n];
          spot.innerHTML = `${ui.steps(n + 1, 3)}<div class="pic">${startMock(n)}</div><h1 class="say xl">${t}</h1><p class="p mt12" style="font-size:17px;min-height:48px">${s}</p><div class="stack mt24">${act ? `<button class="btn line w act">${act}</button>` : ''}<button class="btn full w nx">${n < 2 ? 'Next step' : 'I have set it up'}</button></div>`;
          const a = spot.querySelector('.act'); if (a) a.onclick = () => say(said);
          spot.querySelector('.nx').onclick = () => { if (n < 2) { n++; paint(); } else go('notif-permission'); }; };
        paint(); } }),
]);

/* ---------- reading ---------- */
const startMessages = 1284, startFoundAll = PAYMENTS.length;
/** Counts up in [data-n] (messages read) and [data-f] (payments found), then calls done. No target is shown. */
function startCount(el, tick) {
  let step = STILL ? 26 : 1;
  const paint = () => {
    const read = Math.round(startMessages * step / 40), found = Math.round(startFoundAll * step / 40);
    el.querySelectorAll('[data-n]').forEach(n => n.textContent = read.toLocaleString('en-IN'));
    el.querySelectorAll('[data-f]').forEach(n => n.textContent = found);
    tick?.(found, step === 40);
  };
  paint();
  if (STILL) return;
  const id = setInterval(() => { if (!el.isConnected || step >= 40) return clearInterval(id); step++; paint(); }, 160);
}
const startReadFoot = () => `${startMain('See what was found', { go: 'import-done' })}${startQuiet('Continue to Home', { go: 'home' })}`;
const startHint = 'You can leave this screen. The import keeps running while Fincy is open.';
const startCounter = { mount(el) { startCount(el); } };
startScreen('import-reading', 'Reading your messages', 'notif-permission', [
  startAlt('Reading wave', 'The wave breathes while the counts climb.',
    () => `<div class="mt36">${startHead('Reading your messages', '')}</div><div class="fill" style="display:flex;flex-direction:column;justify-content:center;min-height:330px">${ui.wait('')}<p class="num n74 mt24" data-n></p><p class="p mt8">messages read</p><p class="say m mt24"><span data-f></span> payments found</p></div><p class="p">${startHint}</p>`,
    startReadFoot, { ...startCounter, css: `.wait { align-items: stretch; } .wait .wv { justify-content: space-between; height: 80px; }` }),
  startAlt('Silk counter', 'A big count on moving colour.',
    () => `${startSilk('~Food', `<div style="padding:24px 20px;min-height:460px;display:flex;flex-direction:column;justify-content:space-between"><h1 class="say">Reading your messages</h1><div><p class="num" data-f style="font-size:140px"></p><p class="say m">payments found</p><p class="mt16"><span data-n></span> messages read</p></div></div>`, 'margin:0 -8px')}<p class="p mt24">${startHint}</p>`,
    startReadFoot, startCounter),
  startAlt('As they come', 'Payments appear line by line as they are found.',
    () => `<div class="mt16">${startHead('Reading your messages', '', 'm')}</div><div class="two mt24"><div><p class="num n44" data-n></p><p class="s mt4">messages read</p></div><div><p class="num n44" data-f></p><p class="s mt4">payments found</p></div></div><div class="log mt16" data-log></div><p class="s mt12">${startHint}</p>`,
    startReadFoot, { css: `.two { display: grid; grid-template-columns: 1fr 1fr; border-block: 1px solid var(--ink); padding: 16px 0; } .log { overflow: hidden; height: 290px; -webkit-mask: linear-gradient(var(--ink) 70%, transparent); mask: linear-gradient(var(--ink) 70%, transparent); } .log .row { border-bottom: 1px solid var(--line); min-height: 56px; }`,
      mount(el) { const rows = [...spentRows].reverse(), log = el.querySelector('[data-log]'); startCount(el, found => { log.innerHTML = rows.slice(Math.max(0, rows.length - found)).slice(0, 6).map(p => ui.row({ still: 1, tile: ui.tile(p, 'xs'), title: p.name, sub: `${p.day} Dec`, end: money(p.amount) })).join(''); }); } }),
  startAlt('Latest find', 'One huge count and the payment just found.',
    () => `<p class="soft mid mt24">Reading your messages</p><div class="fill" style="display:flex;flex-direction:column;justify-content:center;align-items:center;text-align:center;min-height:440px"><p class="num" data-f style="font-size:180px;letter-spacing:-.05em"></p><p class="say m">payments found</p><p class="p mt8"><span data-n></span> messages read</p><div class="last mt36" data-last></div></div><p class="s mid">${startHint}</p>`,
    startReadFoot, { css: `.last { display: flex; align-items: center; gap: 12px; border: 1px solid var(--line); border-radius: var(--r-card); padding: 10px 20px 10px 10px; text-align: left; }`,
      mount(el) { const rows = [...spentRows].reverse(); startCount(el, found => { const p = rows[Math.max(0, rows.length - found)]; el.querySelector('[data-last]').innerHTML = `${ui.tile(p)}<span><b class="b">${p.name}</b><br><span class="s">${money(p.amount)}, ${p.day} Dec</span></span>`; }); } }),
]);

/* ---------- reading finished ---------- */
const startDoneFoot = () => startMain('Continue to Home', { go: 'home' });
const startToSort = () => ui.row({ tile: ui.tile({ icon: 'help' }), title: `${startUnsorted} to sort`, sub: 'Payments Fincy wants you to name', chevron: 1, go: 'just-paid' });
const startUnread = () => ui.row({ tile: ui.tile({ icon: 'bank' }), title: '2 senders could not be read', sub: 'Ask for your bank', chevron: 1, go: 'banks-step' });
startScreen('import-done', 'What was found', 'import-reading', [
  startAlt('Your December', 'Lands you on the month itself, then what was found.',
    () => `<div class="mt36">${startHead('You\'re all set', 'Your payments are ready. Welcome to Fincy.')}</div><p class="s mt36">Spent in December</p><p class="mt8">${ui.num(SPENT, 'n60', { exact: true })}</p><div class="mt16">${ui.wave({ h: 140 })}</div>
      <div class="hl mt24">${ui.fact('Payments found', PAYMENTS.length)}${ui.fact('Bank accounts', BANKS.length)}${ui.fact('Messages read', startMessages.toLocaleString('en-IN'))}${ui.fact('To sort', startUnsorted, { go: 'just-paid' })}</div>`,
    startDoneFoot, { css: `.hl > * { border-top: 0 !important; }` }),
  startAlt('Big reveal', 'A coloured card celebrates the count.',
    () => `${startSilk('~Entertainment', `<div style="padding:24px 20px;min-height:400px;display:flex;flex-direction:column;justify-content:space-between"><h1 class="say">You're all set</h1><div><p class="num" style="font-size:150px;letter-spacing:-.05em">${PAYMENTS.length}</p><p class="say m">payments, from ${BANKS.length} accounts</p></div></div>`, 'margin:0 -8px')}<div class="mt16">${startToSort()}${startUnread()}</div>`,
    startDoneFoot),
  startAlt('The ledger', 'Accounts, categories and leftovers on one sheet.',
    () => `<div class="mt16">${startHead('You\'re all set', `${PAYMENTS.length} payments from ${startMessages.toLocaleString('en-IN')} messages.`, 'm')}</div>
      <div class="mt24">${startCells(['Account', 'Balance'], BANKS.map(b => [`${b.name} ••${b.end}`, b.balance == null ? '<span class="soft">Card</span>' : money(b.balance)]))}</div>
      <div class="mt24">${startCells(['December', 'Spent'], [...BY_CATEGORY.filter(c => c.category).slice(0, 3).map(c => [c.category, money(c.amount)]), ['All spending', `<b class="b">${money(SPENT)}</b>`], ['Received', money(RECEIVED)]])}</div>
      <div class="mt12">${startToSort()}${startUnread()}</div>`,
    startDoneFoot, { css: startTable + `.tb td { padding: 9px 0; }` }),
  startAlt('Three cards', 'Swipe through what was found, one fact at a time.',
    () => { const top = BY_CATEGORY.find(c => c.category); return `<div class="mt24">${startHead('You\'re all set', 'Swipe to see what was found.')}</div><div class="fill" style="display:flex;align-items:center;min-height:380px"><div class="x f1">${[
      ['payments found', PAYMENTS.length, `from ${startMessages.toLocaleString('en-IN')} messages`], ['spent in December', money(Math.round(SPENT / 100) * 100), `across ${BANKS.length} accounts`], [`on ${top.category.toLowerCase()}, your biggest`, money(Math.round(top.amount / 100) * 100), `${top.count} ${top.count === 1 ? 'payment' : 'payments'}`],
    ].map(([what, v, sub]) => `<div class="pg"><p class="num" style="font-size:${String(v).length > 4 ? 56 : 120}px">${v}</p><p class="say m mt8">${what}</p><p class="p mt12">${sub}</p></div>`).join('')}</div></div>${startToSort()}`; },
    startDoneFoot, { css: `.pg { width: 280px; height: 320px; border: 1px solid var(--faint); border-radius: var(--r-card); padding: 24px; display: flex; flex-direction: column; justify-content: flex-end; }` }),
]);

/* ---------- reading stopped ---------- */
const startFailText = 'Something went wrong while reading your messages. What was saved is kept, and Fincy tries again next time you open it.';
const startFailFoot = () => startMain('Try again', { go: 'import-reading' }) + startQuiet('Continue to Home', { go: 'home' });
const startSaved = 31;
startScreen('import-failed', 'Reading stopped', 'import-reading', [
  startAlt('Plain note', 'Says what happened and that nothing is lost.',
    () => `<div class="fill" style="display:flex;flex-direction:column;justify-content:flex-end;min-height:420px">${ui.tile({ icon: 'warn' }, 'lg')}<div class="mt24">${startHead('Reading stopped', startFailText, 'xl')}</div><p class="mt24 b">${startSaved} payments saved so far</p></div>`,
    startFailFoot),
  startAlt('Kept safe', 'Leads with what is already saved, not with the error.',
    () => `${startSilk('~Groceries', `<div style="padding:24px 20px;min-height:340px;display:flex;flex-direction:column;justify-content:space-between"><p class="b">Saved so far</p><div><p class="num" style="font-size:150px;letter-spacing:-.05em">${startSaved}</p><p class="say m">payments, safe on this phone</p></div></div>`, 'margin:0 -8px')}<h1 class="say mt24">Reading stopped</h1><p class="p mt12">${startFailText}</p>`,
    startFailFoot),
  startAlt('Run log', 'What got done, where it stopped and when.',
    () => `<div class="mt16">${startHead('Reading stopped', 'Still couldn\'t read your messages? Try again.', 'm')}</div><div class="hl mt24">${ui.fact('Messages read', '862')}${ui.fact('Payments saved', startSaved)}${ui.fact('Stopped at', '9:41 am')}${ui.fact('Lost', 'Nothing')}${ui.fact('Next try', 'When you next open Fincy')}</div><p class="p mt16">${startFailText}</p>`,
    startFailFoot, { css: `.hl > * { border-top: 0 !important; }` }),
  startAlt('Broken line', 'The wave stops where the reading did.',
    () => `<div class="fill" style="display:flex;flex-direction:column;justify-content:center;text-align:center;min-height:460px"><div class="cut" aria-hidden="true">${Array.from({ length: 34 }, (_, i) => `<i style="height:${i < 19 ? 14 + (i * 29 % 46) : 4}px" class="${i < 19 ? '' : 'off'}"></i>`).join('')}</div><h1 class="say xl mt36">Reading stopped</h1><p class="p mt16">${startFailText}</p></div>`,
    startFailFoot, { css: `.cut { display: flex; align-items: center; justify-content: center; gap: 7px; height: 70px; } .cut i { width: 2px; background: var(--ink); } .cut i.off { background: var(--faint); }` }),
]);

/* ---------- nothing found ---------- */
const startNext = () => [['mail', 'Link Gmail', 'Bank alert emails can add your payments.', 'email-link'], ['bank', 'Ask for your bank', '2 senders could not be read.', 'banks-step'], ['plus', 'Add payments yourself', 'Cash and card, in a few taps.', 'add']];
const startNextRows = () => startNext().map(([icon, title, sub, go]) => ui.row({ tile: ui.tile({ icon }), title, sub, chevron: 1, go })).join('');
const startNoneText = 'Fincy did not find any bank payment messages it can read on this phone.';
const startHomeQuiet = () => startQuiet('Continue to Home', { go: 'home' });
startScreen('import-none', 'Nothing found', 'import-reading', [
  startAlt('What next', 'Three ways forward under one plain line.',
    () => `<div class="mt36">${startHead('No bank payments found', startNoneText)}</div>${ui.sec('What you can do next')}<div class="hl">${startNextRows()}</div>`,
    () => startMain('Continue to Home', { go: 'home' })),
  startAlt('Try email', 'Puts the likeliest fix first, large and coloured.',
    () => `${startSilk('~Transport', `<div style="padding:22px 20px;min-height:320px;display:flex;flex-direction:column;justify-content:space-between">${ui.icon('mail')}<div><h1 class="say">No bank payments found</h1><p class="mt12">Some banks only email. Link Gmail and Fincy reads their alerts.</p><button class="btn w mt24" style="background:#140a04;color:var(--dye2);border-color:#140a04" data-go="email-link">Link Gmail</button></div></div>`, 'margin:0 -8px')}
      <div class="mt16">${startNext().slice(1).map(([icon, title, sub, go]) => ui.row({ tile: ui.tile({ icon }), title, sub, chevron: 1, go })).join('')}</div>`,
    startHomeQuiet),
  startAlt('Empty register', 'Shows the empty ledger and what would fill it.',
    () => `<div class="mt16">${startHead('No bank payments found', startNoneText, 'm')}</div><div class="mt24">${startCells(['Looked for', 'Found'], [['Messages read', '212'], ['Bank payments', '0'], ['Senders not readable', '2']])}</div>
      <div class="mt24">${startCells(['Ways to fill it', ''], startNext().map(([, t, , go]) => [t, `<button class="go" data-go="${go}">Open</button>`]))}</div>`,
    () => startMain('Continue to Home', { go: 'home' }), { css: startTable + `.tb td { vertical-align: middle; }` }),
  startAlt('Big zero', 'One huge zero, then the ways forward.',
    () => `<div class="fill" style="display:flex;flex-direction:column;justify-content:center;text-align:center;min-height:300px"><p class="num" style="font-size:200px;color:var(--faint)">0</p><h1 class="say">No bank payments found</h1><p class="p mt12">${startNoneText}</p></div>`,
    () => ui.btn('Link Gmail', { kind: 'full', wide: 1, go: 'email-link' }) + ui.btn('Ask for your bank', { wide: 1, go: 'banks-step' }) + ui.btn('Add payments yourself', { wide: 1, go: 'add' }) + startHomeQuiet()),
]);

/* ---------- app lock ---------- */
/** Four PIN places and the keypad in el; the fourth digit unlocks. */
function startPin(el, go) {
  let v = '';
  const dots = () => el.querySelectorAll('.pin i').forEach((d, i) => d.classList.toggle('on', i < v.length));
  el.querySelectorAll('[data-key]').forEach(b => b.onclick = () => { v = b.dataset.key === 'x' ? v.slice(0, -1) : (v + b.dataset.key.replace('.', '')).slice(0, 4); dots(); if (v.length === 4) setTimeout(() => go('home'), 150); });
}
const startPinDots = '<div class="pin" role="img" aria-label="PIN, 4 digits"><i></i><i></i><i></i><i></i></div>';
const startPinCss = `.pin { display: flex; gap: 14px; justify-content: center; } .pin i { width: 34px; height: 3px; background: var(--faint); } .pin i.on { background: var(--ink); height: 5px; margin-top: -1px; } [data-key="."] { visibility: hidden; }`;
startScreen('lock', 'App lock', 'home', [
  { name: 'Welcome back', note: 'A quiet greeting; one button, or your PIN.', css: startBase + startPinCss + `.sp .kp button { height: 54px; }`,
    html: () => `<div class="sp"><div class="fill" style="display:flex;flex-direction:column;justify-content:center;min-height:380px">${ui.icon('lock')}<p class="say xl mt24">Welcome back</p><p class="p mt12">Unlock Fincy with your fingerprint, face or phone PIN.</p></div>
      <div class="push stack" data-a>${startMain('Unlock', { go: 'home' })}<button class="btn text w" data-pin>Use phone PIN instead</button></div><div data-b hidden>${startPinDots}<div class="mt16">${ui.keypad()}</div><button class="btn text w" data-bio>Use fingerprint or face</button></div></div>`,
    mount(el, { go }) { const a = el.querySelector('[data-a]'), b = el.querySelector('[data-b]'); el.querySelector('[data-pin]').onclick = () => { a.hidden = true; b.hidden = false; }; el.querySelector('[data-bio]').onclick = () => { a.hidden = false; b.hidden = true; }; startPin(el, go); } },
  startAlt('Touch silk', 'The whole coloured card is the unlock button.',
    () => `<button class="onsilk fill" data-go="home" style="${ui.dye('~Personal')}background:var(--dye2);margin:0 -8px;padding:28px 22px;display:flex;flex-direction:column;justify-content:space-between;text-align:left;min-height:520px">${ui.silk('~Personal')}<span class="say">Welcome back</span><span style="align-self:center">${ui.icon('finger')}</span><span class="say xl">Touch to unlock</span></button>`,
    () => startQuiet('Use phone PIN instead', { go: 'home' }), { css: `.onsilk svg.i { width: 112px; height: 112px; stroke-width: .7; }` }),
  { name: 'Status sheet', note: 'Says what is protected, with face, finger and PIN all in view.', css: startBase + startPinCss + startTable + `.sp .kp button { height: 52px; }`,
    html: () => `<div class="sp"><h1 class="say mt16">Unlock Fincy</h1><div class="mt16">${startCells(['Right now', ''], [['Status', '<span class="b">Locked</span>'], ['Your data', 'On this phone'], ['Amounts', 'Hidden']])}</div><div class="fill" style="min-height:24px"></div>${startPinDots}<div class="mt16">${ui.keypad()}</div><div class="fx g8 mt12">${ui.btn('Face ID', { flex: 1, icon: 'face', go: 'home' })}${ui.btn('Fingerprint', { flex: 1, icon: 'finger', go: 'home' })}</div></div>`,
    mount(el, { go }) { startPin(el, go); } },
  { name: 'Just the PIN', note: 'Large pad, four marks, nothing else.', css: startBase + startPinCss + `.sp .kp button { height: 72px; font-size: 38px; } .face { align-self: center; }`,
    html: () => `<div class="sp"><div class="fill" style="display:flex;flex-direction:column;justify-content:center;text-align:center;min-height:240px"><p class="say" style="margin-bottom:36px">Enter your PIN</p>${startPinDots}</div>${ui.keypad()}<div class="mid mt8">${ui.ib('face', 'Unlock with face', { go: 'home' })}${ui.ib('finger', 'Unlock with fingerprint', { go: 'home' })}</div></div>`,
    mount(el, { go }) { startPin(el, go); el.querySelector('.mid').style.cssText += 'display:flex;justify-content:center;gap:40px'; } },
]);

/* ---------- what the app switcher shows ---------- */
const startCover = (name, note, inner, css = '') => ({ name, note, cls: 'full', css: `height: 100%; .cover { width: 100%; height: 100%; display: flex; flex-direction: column; padding: 76px 24px 40px; text-align: left; } ${css}`, html: inner });
startScreen('privacy-cover', 'App switcher cover', 'home', [
  startCover('Nameplate', 'Just the name on paper; no amounts, no names.',
    () => `<button class="cover" data-go="lock" aria-label="Fincy is covered. Tap to unlock" style="justify-content:center;align-items:center;text-align:center"><span class="say" style="font-size:96px;letter-spacing:-.05em">Fincy</span><span class="p mt16">Amounts hidden</span></button>`),
  startCover('Silk cover', 'A sheet of colour in the app switcher, easy to spot.',
    () => `<button class="cover" data-go="lock" aria-label="Fincy is covered. Tap to unlock" style="${ui.dye('~Subscriptions')}background:var(--dye2);color:#140a04;position:relative;isolation:isolate;justify-content:flex-end">${ui.silk('~Subscriptions')}<span style="font-size:96px;font-weight:300;letter-spacing:-.05em;line-height:1">Fincy</span></button>`,
    `.cover > canvas { position: absolute; inset: 0; z-index: -1; }`),
  startCover('Blacked out', 'Looks like your ledger with every line struck through.',
    () => `<button class="cover" data-go="lock" aria-label="Fincy is covered. Tap to unlock"><span class="fx bt"><b class="b" style="font-size:20px">Fincy</b>${ui.icon('lock')}</span><span class="bar" style="width:62%;height:56px;margin:32px 0 24px"></span>${[58, 42, 66, 38, 52, 61, 45, 70, 40].map((w, i) => `<span class="ln"><i class="bar" style="width:${w}%"></i><i class="bar" style="width:${14 + i * 7 % 12}%"></i></span>`).join('')}</button>`,
    `.bar { display: block; height: 14px; background: var(--ink); } .ln { display: flex; justify-content: space-between; align-items: center; min-height: 58px; border-top: 1px solid var(--line); }`),
  startCover('One mark', 'A single huge lock: clear even as a tiny thumbnail.',
    () => `<button class="cover" data-go="lock" aria-label="Fincy is covered. Tap to unlock" style="justify-content:center;align-items:center">${ui.icon('lock')}<span class="say" style="margin-top:32px">Fincy</span></button>`,
    `.cover svg.i { width: 160px; height: 160px; stroke-width: .6; }`),
]);
