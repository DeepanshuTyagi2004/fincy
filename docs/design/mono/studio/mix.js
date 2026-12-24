// Mixes: alternatives the owner builds from parts of the others. Loaded by the studio and by the phone.
// A look mix (components): {key, item, name, facets: {part name: option number}}.
// A page mix (everything drawn from HTML): {key, item, name, base: option number, ops: [{do, at, k, atName, kName}]}.
// Parts of a page are named by where they stand in their own option: "3.1.0" is option 3, second block, first child.
let MIXES = [];
const mixBy = key => (typeof key === 'string' ? MIXES.find(m => m.key === key) : null);
const mixesOf = id => MIXES.filter(m => m.item === id && m.key !== 'draft');
const mixAlt = (item, m) => ({ ...item.alts[m.base - 1], name: m.name, note: mixNote(m), mix: m, n: m.base });
/** The alternative behind a choice: a number, or the key of a mix (of the item or of the family it follows). */
function altBy(item, choice) {
  const m = mixBy(choice);
  if (m?.ops) return mixAlt(item, m);
  const n = item.alts[choice - 1] ? +choice : 1;
  return { ...item.alts[n - 1], n };
}
const DOING = { swap: o => `${o.atName} swapped for ${o.kName}`, above: o => `${o.kName} above ${o.atName}`, below: o => `${o.kName} below ${o.atName}`, up: o => `${o.atName} moved up`, down: o => `${o.atName} moved down`, drop: o => `${o.atName} removed` };
function mixNote(m) {
  const alts = BY_ID[m.item].alts;
  if (m.facets) return Object.entries(m.facets).map(([part, n]) => `${part}: ${alts[n - 1].name}`).join('. ') + '.';
  const own = o => o.k ? ` (from ${alts[o.k.split('.')[0] - 1].name})` : '';
  return `Starts from ${alts[m.base - 1].name}. ${m.ops.map(o => DOING[o.do](o) + own(o)).join('. ')}.`.replace(/\.\.$/, '.');
}

/* ---------- looks ---------- */
const BOX = /^(border-radius|width|height|min-|max-|padding|margin|inset|top|right|bottom|left|gap|column-gap|row-gap|flex|display|grid|align|justify|place|order|position|overflow)/;
const TYPE = /^(font|letter|line-height|text|white-space)/;
/** Parts of each component: [name, test on the selector, test on the property]. The first that fits owns the rule. */
const LOOK_PARTS = {
  nav: [['Plus button', /\.plus(?!\))/], ['Selected tab', /aria-current/], ['Bar and labels']],
  button: [['Text buttons', /\.text(?!\))/], ['Arrow and lettering', /::after/], ['Arrow and lettering', null, TYPE], ['Shape and size', null, BOX], ['Colour and outline']],
  iconbtn: [['Outline', null, /^border$/], ['Fill', null, /^background/], ['Shape']],
  toggle: [['Words', / b(:|$)/], ['Knob', / i$/], ['Track']],
  segment: [['Chosen option', /aria-pressed/], ['Options', / button/], ['Track']],
  tabs: [['Lettering', null, TYPE], ['Chosen tab', /aria-pressed/], ['Bar']],
  chip: [['Colour mark', / em$/], ['When chosen', /aria-pressed/], ['Shape', null, BOX], ['Outline and fill']],
  field: [['Label', /> span/], ['Text', / input/], ['Frame']],
  search: [['Icon', / svg/], ['Text', / input/], ['Frame']],
  row: [['Picture size', /\.tile/], ['Words', /\.mm/], ['Height', null, /^min-height/], ['Separation']],
  tile: [['Logo colour', / img/], ['Shape', null, /^border-radius/], ['Frame']],
  section: [['Title', / h2$/], ['Total', /> span/], ['Line and spacing']],
  topbar: [['Title', / h1$/], ['Back button', /\.(lf|up)$/], ['Line', null, /^(border|padding|margin-inline)/], ['Placing']],
  sheet: [['Handle', /\.grab/], ['Shape', null, /^(border-radius|inset|max-height|padding)/], ['Colours']],
  check: [['Tick', / svg/], ['Shape', null, /^border-radius/], ['Colour and ring']],
  meter: [['Pattern', null, /mask/], ['Shape', null, /^(height|border-radius|inset)/], ['Colour and frame']],
  keypad: [['Calculator', /\.kpw|\.tape/], ['Lettering', null, TYPE], ['Colour and lines', null, /^(border|border-(right|bottom|top)|background)$/], ['Shape and spacing']],
  badge: [['Colour', null, /^(background|color|box-shadow)$/], ['Shape and place']],
  steps: [['Count', / span/], ['Dashes']],
  hint: [['Pointer', /::after/], ['Bubble']],
  bars: [['Value and line', /svg|canvas| b$|::before|::after/], ['Pattern', null, /mask/], ['Shape', null, /^(width|border-radius)$/], ['Colour']],
  month: [['Colour marks', / i$/], ['Amounts', / small$/], ['Days']],
  swipe: [['Icons', / svg/], ['Lettering', null, TYPE], ['Shape', null, BOX], ['Colour']],
  loading: [['Moving lines', /\.wv/], ['Page shapes', /\.sk/], ['Colour band', /\.sb/]],
  ask: [['Buttons and count', /\.(btn|tag)/], ['Card and silk']],
};
/** Looks that are values, not rules: [name, key in the option]. */
const VALUE_PARTS = {
  'c-paper': [() => PAPERS, [['Page', 'page'], ['Ink', 'ink']]], 'c-ink': [() => INKS, [['Page', 'page'], ['Text', 'ink']]],
  'c-pigment': [() => PIGMENTS, [...Object.keys(CATEGORY_ICONS).map(c => [c, c]), ['Attention', 'hot']]],
  'c-plain': [() => PLAINS, [['Dark side', 0], ['Light side', 1]]],
  'c-numbers': [() => NUMBERS, [['Weight of numbers', 'w'], ['Letter spacing', 't'], ['Weight of headings', 'h']]],
  'c-corners': [() => CORNERS, [['Cards', 'card'], ['Buttons', 'ctl'], ['Pictures', 'tile']]],
};
const lookParts = id => VALUE_PARTS[id] ? VALUE_PARTS[id][1].map(p => p[0]) : [...new Set((LOOK_PARTS[id.slice(2)] || []).map(p => p[0]))];
/** One of the lists in kit.js (papers, inks, ...) for a choice, or its mixed version. */
function valueBy(id, choice) {
  const [list, parts] = VALUE_PARTS[id], m = mixBy(choice), all = list();
  if (!m) return all[choice - 1] || all[0];
  const nested = id === 'c-pigment' || id === 'c-plain', from = n => (nested ? all[n - 1].set || all[0].set : all[n - 1]), out = id === 'c-plain' ? [] : { ...from(1) };
  for (const [name, key] of parts) out[key] = from(m.facets[name])[key];
  if (id === 'c-pigment') { out.Linked = out.Subscriptions; out.Balance = out.Shopping; }
  return nested ? { set: out } : out;
}
const splitTop = (text, mark) => { const out = []; let deep = 0, quote = '', from = 0; for (let i = 0; i < text.length; i++) { const c = text[i]; if (quote) { if (c === quote) quote = ''; } else if (c === '"' || c === "'") quote = c; else if ('(['.includes(c)) deep++; else if (')]'.includes(c)) deep--; else if (c === mark && !deep) { out.push(text.slice(from, i)); from = i + 1; } } out.push(text.slice(from)); return out.map(x => x.trim()).filter(Boolean); };
let partRules = null;
/** Rules for [data-c-x='<mix key>'], copied from the options its parts come from. */
function mixCss() {
  partRules ||= [...PART_CSS.replace(/\/\*.*?\*\//g, '').matchAll(/([^{}]+)\{([^{}]*)\}/g)].flatMap(([, heads, body]) => splitTop(heads, ',').map(head => ({ head, body: splitTop(body, ';').map(d => [d.slice(0, d.indexOf(':')).trim(), d]) })));
  let css = '';
  for (const m of MIXES) {
    const name = m.item.slice(2), parts = LOOK_PARTS[name]; if (!m.facets || !parts) continue;
    for (const { head, body } of partRules) {
      const n = +head.match(`\\[data-c-${name}='(\\d)'\\]`)?.[1]; if (!n) continue;
      const mine = body.filter(([prop]) => m.facets[parts.find(([, where, what]) => (!where || where.test(head)) && (!what || what.test(prop)))[0]] === n);
      if (mine.length) css += `${head.replace(`[data-c-${name}='${n}']`, `[data-c-${name}='${m.key}']`)} { ${mine.map(d => d[1]).join('; ')} }\n`;
    }
  }
  let tag = document.getElementById('mix-css');
  if (!tag) { tag = document.createElement('style'); tag.id = 'mix-css'; document.head.append(tag); }
  if (tag.textContent !== css) tag.textContent = css;
}
/** Which silk the asking card draws, for the code that paints it. */
const askSilk = el => { const v = (el?.closest('[data-c-ask]') || root).getAttribute('data-c-ask'); return String(mixBy(v)?.facets['Card and silk'] || v); };

/* ---------- pages ---------- */
const PartKeys = new WeakMap();
/** Keys of the first level. The page header is "h", so pages with and without one count the rest alike. */
const topKeys = (tops, n) => { let i = 0; return tops.map(e => [e, `${n}.${e.matches('header.top') ? 'h' : i++}`]); };
/** Names every element of a drawn option. tops: its first-level elements, noted before anything moves. */
function nameParts(tops, n) { const walk = (e, key) => { PartKeys.set(e, key); [...e.children].forEach((c, i) => walk(c, `${key}.${i}`)); }; topKeys(tops, n).forEach(([e, key]) => walk(e, key)); }
const PASS = ['--ink', '--soft', '--line', '--faint', '--page', '--press', '--raised', '--ask', '--ask-ink', '--ask-soft', '--ask-line'];
const HANDLERS = ['onclick', 'oninput', 'onchange', 'onpointerdown', 'onpointermove', 'onpointerup', 'onpointercancel', 'onkeydown', 'onsubmit'];
const allTops = (el, tops) => [...tops, ...[...el.children].filter(c => !tops.includes(c))]; // some pages only draw themselves once wired
/** Applies a mix to el, which already shows the base option. draw(host, alt) wires one drawn option. keep: leave the names on, for choosing parts. Returns the names it could not find. */
function applyMix(el, item, m, tops, draw, keep) {
  tops = allTops(el, tops); nameParts(tops, m.base);
  const roots = new Map([[String(m.base), { host: el, tops, heard: [], shells: [] }]]), missing = [];
  const grave = document.createElement('div'); grave.hidden = true;
  for (const n of new Set(m.ops.filter(o => o.k).map(o => o.k.split('.')[0]))) {
    if (roots.has(n)) continue;
    const alt = item.alts[n - 1]; if (!alt) continue;
    const host = document.createElement('div'), one = { host, heard: [], shells: [] };
    host.dataset.view = `${item.id}-${n}`; host.style.cssText = 'position:absolute;inset:0;overflow:hidden;visibility:hidden;pointer-events:none;z-index:-1';
    useCss(host.dataset.view, alt.css); host.innerHTML = alt.html(ctx()); one.tops = [...host.children];
    // Parts leave the host, but the code of their option still looks for them and listens through it.
    const listen = host.addEventListener.bind(host), one_ = host.querySelector.bind(host), all_ = host.querySelectorAll.bind(host);
    host.addEventListener = (...a) => { one.heard.push(a); listen(...a); };
    host.querySelector = q => one_(q) || one.shells.map(s => s.querySelector(q)).find(Boolean) || null;
    host.querySelectorAll = q => [...all_(q), ...one.shells.flatMap(s => [...s.querySelectorAll(q)])];
    el.append(host); draw(host, alt); one.tops = allTops(host, one.tops); nameParts(one.tops, n); roots.set(n, one);
  }
  const byKey = new Map(); for (const { tops: t } of roots.values()) for (const top of t) for (const e of [top, ...top.querySelectorAll('*')]) if (PartKeys.has(e)) byKey.set(PartKeys.get(e), e);
  const nameOf = e => PartKeys.get(e) ?? keyOf.get(e), shellOf = new Map(), unit = e => shellOf.get(e) || e;
  /** Wraps a part in see-through copies of what was around it, so its own styles still apply, with the colours of its new place. */
  const lift = (part, place) => {
    const from = roots.get(nameOf(part).split('.')[0]), now = getComputedStyle(place), was = getComputedStyle(part);
    if (was.position === 'absolute' && !part.matches('.foot')) part.style.cssText += ';position:relative;inset:auto';
    let shell = shellOf.get(part), inner;
    if (!shell) {
      shell = document.createElement('div'); shell.dataset.view = `${item.id}-${nameOf(part).split('.')[0]}`; inner = shell;
      const around = []; for (let e = part.parentElement; e && !e.dataset.view; e = e.parentElement) around.unshift(e);
      for (const e of around) { const copy = document.createElement('div'); copy.className = e.className; copy.classList.remove('ask', 'card', 'ink', 'foot', 'x'); copy.style.cssText = e.style.cssText; copy.style.setProperty('display', 'contents', 'important'); inner.append(copy); inner = copy; }
      shell.style.display = 'contents'; inner.append(part); shell.inner = inner; shellOf.set(part, shell); from.shells.push(shell);
      for (const a of from.heard) shell.addEventListener(...a);
      if (from.host !== el) for (const h of HANDLERS) if (from.host[h]) shell[h] = from.host[h];
    }
    for (const p of PASS) shell.inner.style.setProperty(p, now.getPropertyValue(p)); shell.inner.style.color = now.color;
    return shell;
  };
  const apply = o => {
    const at = byKey.get(o.at), part = o.k ? byKey.get(o.k) : null;
    if (!at || (o.k && !part) || part?.contains(at)) { missing.push(!at ? o.atName : o.kName); return; }
    const spot = unit(at);
    if (o.do === 'drop') grave.append(spot);
    else if (o.do === 'up' || o.do === 'down') { const next = o.do === 'up' ? spot.previousElementSibling : spot.nextElementSibling; if (next && !next.matches('[data-view][style*="visibility"], canvas.silk')) o.do === 'up' ? next.before(spot) : next.after(spot); }
    else if (o.do === 'swap' && at.matches('.foot') && !part.matches('.foot')) { const shell = lift(part, at); grave.append(...at.childNodes); at.append(shell); }
    else {
      const shell = lift(part, spot.parentElement);
      if (part.matches('.foot') && !(o.do === 'swap' && at.matches('.foot'))) part.classList.add('loose');
      if (o.do === 'swap') { spot.replaceWith(shell); grave.append(spot); } else o.do === 'above' ? spot.before(shell) : spot.after(shell);
    }
  };
  m.ops.forEach(apply);
  for (const [, r] of roots) if (r.host !== el) { r.host.style.cssText = 'display:none'; }
  el.append(grave);
  // Pages redraw pieces of themselves as you use them. When that happens, the mix is applied to the new piece too.
  const keyOf = new WeakMap(); for (const [k, e] of byKey) keyOf.set(e, k); for (const [n, r] of roots) keyOf.set(r.host, n);
  const seen = records => {
    for (const c of new Set(records.filter(r => r.addedNodes.length || r.removedNodes.length).map(r => r.target))) {
      const key = keyOf.get(c); if (!key) continue;
      const under = k => k?.startsWith(key + '.'), before = m.ops.filter(o => under(o.k)).map(o => [o, byKey.get(o.k)]);
      if (!m.ops.some(o => under(o.at) || under(o.k))) continue;
      const walk = (e, k) => { byKey.set(k, e); keyOf.set(e, k); PartKeys.set(e, k); [...e.children].forEach((x, i) => walk(x, `${k}.${i}`)); };
      for (const k of [...byKey.keys()]) if (under(k)) byKey.delete(k);
      const kids = [...c.children].filter(x => x !== grave && !x.dataset.view); (key.includes('.') ? kids.map((x, i) => [x, `${key}.${i}`]) : topKeys(kids, key)).forEach(([x, k]) => walk(x, k));
      for (const [o, old] of before) {
        const spot = shellOf.get(old), fresh = byKey.get(o.k); if (!spot) continue;
        if (fresh === old) continue;
        const from = roots.get(o.k.split('.')[0]); from.shells = from.shells.filter(s => s !== spot);
        fresh && spot.parentElement ? spot.replaceWith(lift(fresh, spot.parentElement)) : spot.remove();
      }
      m.ops.filter(o => under(o.at)).forEach(apply);
      if (!keep) for (const e of byKey.values()) PartKeys.delete(e);
      Silk.soon();
    }
    watch.takeRecords();
  };
  const watch = new MutationObserver(seen); for (const r of roots.values()) watch.observe(r.host, { childList: true, subtree: true });
  if (!keep) for (const e of byKey.values()) PartKeys.delete(e); // names are only for the page being mixed
  return missing;
}

/* ---------- choosing a part by tapping it ---------- */
function partName(e) {
  const words = (e.getAttribute('aria-label') || e.innerText || '').trim().replace(/\s+/g, ' '), short = words.length > 26 ? words.slice(0, 25).trim() + '…' : words, has = q => e.matches(q) || e.querySelector(`:scope ${q}`);
  const kind = e.matches('canvas[data-wave]') ? 'Wave graph' : e.matches('canvas') ? 'Silk' : e.matches('header') ? 'Page header' : e.matches('.foot') ? 'Bottom buttons' : e.matches('.ask') ? 'Asking card' : e.matches('.month') ? 'Calendar' : e.matches('.bars') ? 'Bar chart' : e.matches('.kp') ? 'Number pad' : e.matches('.seg, .tabs') ? 'Tabs' : e.matches('.chips') ? 'Chips' : e.matches('.row') ? 'Row' : e.matches('.tile') ? 'Picture' : e.matches('button, a') ? 'Button' : e.matches('.num') ? 'Amount' : e.matches('h1, h2, .say') ? 'Title' : e.matches('p, small, b, strong, span') ? 'Text' : has('canvas[data-wave]') ? 'Graph block' : has('.row') ? 'List' : has('.btn') && !has('p') ? 'Buttons' : 'Block';
  return short && !/^(Wave graph|Silk|Calendar|Bar chart|Number pad|List)$/.test(kind) ? `${kind} “${short}”` : kind;
}
/** The part under a tap and every bigger part around it: [{k, name, el}]. */
function partsAt(target) {
  const chain = [], start = target.closest('button, a, canvas, .row, .num, h1, h2, p, label') || target, size = e => e.getBoundingClientRect();
  for (let e = start; e && !e.matches('.screen, .inside, .dlg, .free, .layer, #stage'); e = e.parentElement) {
    if (!PartKeys.has(e)) continue;
    const a = size(e), b = chain.length ? size(chain.at(-1).el) : null;
    if (a.width < 4 || (b && Math.abs(a.width - b.width) < 3 && Math.abs(a.height - b.height) < 3)) continue;
    chain.push({ k: PartKeys.get(e), name: partName(e), el: e });
  }
  return chain;
}
