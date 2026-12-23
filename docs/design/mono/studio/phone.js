// The phone: draws one item over another, moves between them and runs the shared behaviour.
const app = document.getElementById('app'), stage = document.getElementById('stage'), tops = document.getElementById('tops');
const params = new URLSearchParams(location.search), PREVIEW = params.has('still');
if (PREVIEW) document.body.classList.add('still');
let trail = ['home'], over = [], forced = null, lastNote = 0, picking = false; // forced: {id, alt} for a preview
const altOf = id => (forced?.id === id ? forced.alt : pickOf(id)), altFor = item => altBy(item, altOf(item.id));
const isPage = item => ['screen', 'state', 'os', 'component'].includes(item.kind);
const styled = new Set();
function useCss(key, css) {
  if (!css || styled.has(key)) return;
  styled.add(key);
  const s = document.createElement('style'); s.textContent = `[data-view="${key}"] {\n${css}\n}`; document.head.append(s);
}
const ctx = () => ({ ui, go, open, close: closeTop, back, say, still: PREVIEW });

function fill(el, item) {
  if (item.kind === 'component') { el.dataset.view = item.id; useCss(item.id, item.css); el.innerHTML = item.specimen(ui); return { mount: item.mount }; }
  const alt = altFor(item), key = `${item.id}-${alt.n}`;
  el.dataset.view = key; useCss(key, alt.css);
  el.innerHTML = alt.html(ctx());
  alt.tops = [...el.children];
  return alt;
}
function dress(el, item, alt) {
  wire(el, alt);
  if (alt.mix) { const lost = applyMix(el, item, alt.mix, alt.tops, wire, picking && forced?.id === item.id); if (lost.length && picking && !PREVIEW) console.warn('Mix parts not found: ' + lost.join(', ')); }
  else if (picking && forced?.id === item.id && alt.tops) nameParts(allTops(el, alt.tops), alt.n);
}
function wire(el, alt) {
  for (const k of el.querySelectorAll('.kpw')) if (!el.querySelector('[data-amount]')) k.querySelectorAll('.cal, .ops').forEach(x => x.remove()); // a PIN pad does not add up
  for (const c of el.querySelectorAll('.curve')) wireCurve(c);
  for (const c of el.querySelectorAll('canvas[data-wave]')) {
    let mode = c.dataset.wave;
    c.api = wave(c, day => { c.api.set({ mode, picked: day }); c.dispatchEvent(new CustomEvent('day', { detail: day })); }, mode);
    c.setMode = m => { mode = m; c.api.set({ mode, picked: null }); };
    c.pick = day => c.api.set({ mode, picked: day });
  }
  alt.mount?.(el, ctx());
}
function nav(active) {
  const tabs = [['Home', 'home', 'home'], ['Insights', 'insights', 'chart'], ['Budgets', 'budgets', 'target'], ['Splits', 'splits', 'users']];
  if (typeof budgetsOrder !== 'undefined') tabs.sort((a, b) => budgetsOrder.indexOf(a[0]) - budgetsOrder.indexOf(b[0]));
  return `<nav class="nav" aria-label="Main">${tabs.map(([label, id, i]) => `<button data-go="${id}" ${label === active ? 'aria-current="page"' : ''} aria-label="${label}">${icon(i)}<span>${label}</span></button>`).join('')}<button class="plus" data-open="chooser" aria-label="Add or split">${icon('plus')}</button></nav>`;
}
function drawPage(moving) {
  const item = BY_ID[trail.at(-1)] || BY_ID.home, layer = document.createElement('div');
  layer.className = 'layer';
  const cls = (item.kind === 'component' ? '' : altFor(item).cls) || item.cls || '';
  const page = document.createElement('div');
  page.className = `screen ${item.tab ? 'tabbed' : ''} ${cls} ${moving && !PREVIEW ? 'enter' : ''}`;
  layer.append(page);
  const alt = fill(page, item);
  if (!/full/.test(cls)) layer.insertAdjacentHTML('beforeend', '<div class="veil"></div>');
  if (item.tab) layer.insertAdjacentHTML('beforeend', nav(item.tab));
  stage.replaceChildren(layer);
  // A foot pins to the phone, not to the scrolling page.
  for (const f of page.querySelectorAll(':scope > .foot')) { const holder = document.createElement('div'); holder.dataset.view = page.dataset.view; holder.append(f); layer.append(holder); page.style.paddingBottom = '130px'; }
  dress(page, item, alt);
}
function drawTops() {
  app.querySelector('.datebox')?.remove();
  tops.replaceChildren();
  for (const id of over) {
    const item = BY_ID[id], box = document.createElement('div');
    if (item.kind === 'banner') {
      const host = stage.querySelector('.screen'), head = host.querySelector(':scope > header, :scope > * > header');
      const alt = fill(box, item);
      head ? head.after(box) : host.prepend(box);
      dress(box, item, alt); continue;
    }
    if (item.kind === 'sheet') {
      const alt = altFor(item);
      tops.insertAdjacentHTML('beforeend', '<div class="scrim" data-close></div>');
      const s = document.createElement('div');
      s.className = 'sheet' + (item.tall || alt.tall ? ' tall' : ''); s.setAttribute('role', 'dialog'); s.setAttribute('aria-modal', 'true'); s.setAttribute('aria-label', item.title); s.tabIndex = -1;
      const title = alt.head ?? item.head ?? item.title;
      s.innerHTML = `<div class="grab"><h2>${title}</h2><button class="ib" data-close aria-label="Close">${icon('close')}</button></div>`;
      box.className = 'inside'; s.append(box); tops.append(s);
      dress(box, item, fill(box, item)); if (!PREVIEW) s.focus({ preventScroll: true });
    } else {
      if (item.kind === 'dialog') tops.insertAdjacentHTML('beforeend', '<div class="scrim" data-close></div>');
      box.className = item.kind === 'dialog' ? 'dlg' : 'free';
      tops.append(box);
      dress(box, item, fill(box, item));
      if (item.kind === 'snack' && !PREVIEW) lastNote = setTimeout(() => { over = over.filter(x => x !== id); drawTops(); }, 4200);
    }
  }
  const modal = over.some(id => BY_ID[id].kind !== 'snack' && BY_ID[id].kind !== 'banner');
  stage.inert = modal;
}
function draw(moving) {
  applyLook(forced && BY_ID[forced.id]?.kind === 'component' ? { [forced.id]: forced.alt } : {});
  const keep = moving ? 0 : stage.querySelector('.screen')?.scrollTop || 0, inner = moving ? 0 : tops.querySelector('.inside')?.scrollTop || 0;
  drawPage(moving); drawTops(); if (inner && tops.querySelector('.inside')) tops.querySelector('.inside').scrollTop = inner; Silk.soon();
  stage.querySelector('.screen').scrollTop = keep;
}
const tell = () => { if (parent !== window && !PREVIEW) parent.postMessage({ from: 'phone', at: over.at(-1) || trail.at(-1) }, '*'); };

/** Show an item from outside: its page underneath, itself on top. */
function show(id) {
  const item = BY_ID[id]; if (!item) return;
  over = [];
  if (isPage(item)) trail = [...(item.tab ? [] : [BY_ID[item.from] ? item.from : 'home']), id];
  else { const host = BY_ID[item.over] && isPage(BY_ID[item.over]) ? item.over : 'home'; trail = host === 'home' ? ['home'] : ['home', host]; over = [id]; }
  draw(true);
}
function go(id) {
  const item = BY_ID[id];
  if (!item) return say('That screen is missing: ' + id);
  if (!isPage(item)) return open(id);
  over = [];
  trail = item.tab ? [id] : [...trail.filter(x => x !== id), id];
  draw(true); stage.querySelector('.screen').scrollTop = 0; tell();
}
let waited = false; // "Wait first": the first new split in this session goes through the countdown
function open(id) {
  if (id === 'split-payment' && !waited && altBy(BY_ID['split-wait'], pickOf('split-wait')).name === 'Wait first') { waited = true; return go('split-wait'); }
  const item = BY_ID[id];
  if (!item) return say('That sheet is missing: ' + id);
  if (isPage(item)) return go(id);
  clearTimeout(lastNote);
  if (item.kind === 'dialog') over = over.filter(x => BY_ID[x].kind === 'sheet' || BY_ID[x].kind === 'banner');
  else over = over.filter(x => BY_ID[x].kind === 'banner');
  over.push(id);
  if (item.kind === 'banner') drawPage();
  drawTops(); Silk.soon(); tell();
}
function closeTop() { if (!over.length) return false; const gone = BY_ID[over.pop()]; if (gone.kind === 'banner') drawPage(); drawTops(); Silk.soon(); tell(); return true; }
function back() { if (closeTop()) return; if (trail.length > 1) trail.pop(); else trail = ['home']; draw(true); tell(); }
let noteTimer = 0;
function say(text, action) {
  document.querySelector('#tops .said')?.remove();
  const box = document.createElement('div');
  box.className = 'free said'; box.innerHTML = snackHtml(altBy(BY_ID['c-snack'], pickOf('c-snack')).n, text, action ? action.label : '');
  if (action) box.querySelector('button').onclick = () => { box.remove(); action.run(); };
  tops.append(box); clearTimeout(noteTimer); noteTimer = setTimeout(() => box.remove(), action ? 4500 : 2400);
}

const layerOf = el => el.closest('.inside, .dlg, .free') || stage;
app.addEventListener('click', e => {
  const t = e.target.closest('button, a, [data-close], [data-go], [data-open]');
  if (!t) return;
  const d = t.dataset, role = t.getAttribute('role');
  if (role === 'switch' || role === 'checkbox') t.setAttribute('aria-checked', t.getAttribute('aria-checked') !== 'true');
  if (role === 'radio') for (const r of layerOf(t).querySelectorAll(`[data-radio="${d.radio}"]`)) r.setAttribute('aria-checked', r === t);
  if (t.hasAttribute('aria-pressed')) {
    const set = t.closest('.seg, .tabs'), peers = set ? set.children : d.one ? layerOf(t).querySelectorAll(`[data-one="${d.one}"]`) : null;
    if (peers) for (const p of peers) p.setAttribute('aria-pressed', p === t); else t.setAttribute('aria-pressed', t.getAttribute('aria-pressed') !== 'true');
  }
  if (d.show) { const root_ = layerOf(t), mine = [...(t.closest('.seg, .tabs')?.children || [])].map(b => b.dataset.show); for (const p of root_.querySelectorAll('[data-panel]')) if (mine.includes(p.dataset.panel)) p.hidden = p.dataset.panel !== d.show; Silk.soon(); }
  if (d.key) { const a = layerOf(t).querySelector('[data-amount]'); if (a) calcKey(a, d.key); }
  if ('calc' in d) { const pad = t.parentElement, on = pad.classList.toggle('open'); t.setAttribute('aria-expanded', on); }
  if (d.act === 'hide') { STATE.hide = !STATE.hide; draw(); }
  if (d.act === 'theme') setTheme(isPaper() ? 'ink' : 'paper', true);
  if (d.act === 'paper' || d.act === 'ink') setTheme(d.act, true);
  if ('back' in d) return back();
  if ('close' in d && !d.go && !d.open) closeTop();
  if (d.go) go(d.go); else if (d.open) open(d.open);
  if (d.say) say(d.say);
});
app.addEventListener('input', e => {
  if (!e.target.closest('.find')) return;
  const q = e.target.value.trim().toLowerCase();
  for (const r of layerOf(e.target).querySelectorAll('.row')) r.hidden = !r.textContent.toLowerCase().includes(q);
});
addEventListener('keydown', e => { if (e.key === 'Escape') closeTop(); });

/* ---------- a component in action ---------- */
let spotTimer = 0;
const inSight = e => e.offsetParent !== null && e.getBoundingClientRect().width > 0;
/** Goes to the first page that uses a component now, else to an option of one that does, and outlines it. */
function spotlight({ sel, pages, demo }) {
  const find = () => [...app.querySelectorAll(sel)].filter(inSight);
  let found = [], used = null;
  const land = id => { show(id); if (demo) SPOT_DEMOS[demo](app); found = find(); used = id; return found.length; };
  forced = null;
  if (!pages.some(land)) for (const id of pages) { if ([1, 2, 3, 4].some(n => { forced = { id, alt: n }; return land(id); })) break; }
  if (!found.length) { forced = null; show(pages[0]); return; }
  found[0].scrollIntoView({ block: 'center' }); Silk.soon();
  for (const e of found.slice(0, 12)) e.classList.add('spot');
  clearTimeout(spotTimer); spotTimer = setTimeout(() => app.querySelectorAll('.spot').forEach(e => e.classList.remove('spot')), 1900);
  if (parent !== window) parent.postMessage({ from: 'phone', landed: used, alt: forced?.alt || null }, '*');
}

/* ---------- choosing parts for a mix ---------- */
let marked = null, chain = [];
function box(cls, e) {
  document.querySelector('.pickbox' + (cls ? '.' + cls : ':not(.over)'))?.remove();
  if (!e || !inSight(e)) return;
  const a = app.getBoundingClientRect(), r = e.getBoundingClientRect(), b = document.createElement('div');
  b.className = 'pickbox ' + cls; b.style.cssText = `left:${r.left - a.left - 3}px;top:${r.top - a.top - 3}px;width:${r.width + 6}px;height:${r.height + 6}px`; app.append(b);
}
const mark = () => box('', marked && [...app.querySelectorAll('*')].find(e => PartKeys.get(e) === marked && inSight(e)));
for (const type of ['click', 'pointerdown', 'pointermove', 'pointerup', 'input', 'keydown', 'focusin']) app.addEventListener(type, e => {
  if (!picking) return;
  e.stopImmediatePropagation(); if (type !== 'focusin' && type !== 'pointermove') e.preventDefault();
  if (type === 'pointermove') box('over', partsAt(e.target)[0]?.el);
  if (type !== 'click') return;
  chain = partsAt(e.target); if (!chain.length) return;
  marked = chain[0].k; box('over'); mark();
  parent.postMessage({ from: 'phone', parts: chain.map(({ k, name }) => ({ k, name })) }, '*');
}, true);
app.addEventListener('pointerleave', () => box('over'));
app.addEventListener('scroll', () => { if (picking) { box('over'); mark(); } }, true);
// Charts follow a finger that slides across them.
let bar = null;
app.addEventListener('pointerdown', e => { bar = e.target.closest('.bars'); });
app.addEventListener('pointermove', e => { if (!bar || !e.buttons) return; const b = document.elementFromPoint(e.clientX, bar.getBoundingClientRect().bottom - 10)?.closest('.bars > button'); if (b && bar.contains(b) && b.getAttribute('aria-pressed') !== 'true') b.click(); });
addEventListener('pointerup', () => { bar = null; });
// Short notes go away with a swipe, in any direction their place allows.
let flick = null;
app.addEventListener('pointerdown', e => { const n = e.target.closest('.note'); if (n && !e.target.closest('button')) { flick = { el: n, x: e.clientX, y: e.clientY, up: n.classList.contains('top') }; n.setPointerCapture(e.pointerId); clearTimeout(noteTimer); clearTimeout(lastNote); } });
const flickBy = e => { const x = e.clientX - flick.x, y = e.clientY - flick.y; return Math.abs(x) > Math.abs(y) ? [x, 0] : [0, flick.up ? Math.min(0, y) : Math.max(0, y)]; };
app.addEventListener('pointermove', e => { if (!flick) return; const [x, y] = flickBy(e); Object.assign(flick.el.style, { transition: 'none', transform: `translate(${x}px, ${y}px)`, opacity: 1 - Math.min(.7, Math.hypot(x, y) / 260) }); });
for (const end of ['pointerup', 'pointercancel']) app.addEventListener(end, e => {
  if (!flick) return; const { el } = flick, [x, y] = flickBy(e), far = Math.abs(x) > 70 || Math.abs(y) > 28; flick = null;
  const gone = () => { const said = el.closest('.said'); if (said) said.remove(); else { over = over.filter(id => BY_ID[id].kind !== 'snack'); drawTops(); } };
  el.style.transition = 'transform .2s ease-out, opacity .2s';
  if (far && end === 'pointerup') { el.style.transform = `translate(${Math.sign(x) * 420}px, ${Math.sign(y) * 200}px)`; el.style.opacity = 0; setTimeout(gone, 190); } else { el.style.transform = ''; el.style.opacity = ''; const said = el.closest('.said'); if (said) noteTimer = setTimeout(() => said.remove(), 2400); else lastNote = setTimeout(gone, 2400); }
});
let pull = null;
app.addEventListener('pointerdown', e => { const g = e.target.closest('.grab'); if (g && !e.target.closest('button')) { pull = { y: e.clientY, el: g.parentElement }; g.setPointerCapture(e.pointerId); } });
app.addEventListener('pointermove', e => { if (pull) pull.el.style.transform = `translateY(${Math.max(0, e.clientY - pull.y)}px)`; });
app.addEventListener('pointerup', e => { if (!pull) return; const by = e.clientY - pull.y; pull.el.style.transform = ''; pull = null; if (by > 110) closeTop(); });

function setTheme(theme, mine) { root.dataset.theme = theme; draw(); if (mine) parent.postMessage({ from: 'phone', theme }, '*'); }
addEventListener('message', ({ data }) => {
  if (data?.to !== 'phone') return;
  if (data.scroll) { (tops.querySelector('.inside') || stage.querySelector('.screen')).scrollBy(0, data.scroll); return; }
  if (data.mixes) MIXES = data.mixes;
  if (data.choices) { for (const k in CHOICES) delete CHOICES[k]; Object.assign(CHOICES, data.choices); }
  if (data.theme) root.dataset.theme = data.theme;
  forced = data.alt ? { id: data.view, alt: data.alt } : null;
  picking = !!data.pick; app.classList.toggle('picking', picking); marked = data.pick?.sel || null;
  if (data.spot) app.querySelectorAll('.pickbox').forEach(b => b.remove());
  if (data.spot) return spotlight(data.spot);
  data.view && !(picking && [...over, trail.at(-1)].includes(data.view)) ? show(data.view) : draw();
  if (picking) mark(); else app.querySelectorAll('.pickbox').forEach(b => b.remove());
});
root.dataset.theme = params.get('theme') || 'ink';
if (params.get('view')) { if (params.get('alt')) forced = { id: params.get('view'), alt: +params.get('alt') }; show(params.get('view')); } else draw(true);
Silk.run();
if (parent !== window) parent.postMessage({ from: 'phone', ready: true, preview: PREVIEW }, '*');
