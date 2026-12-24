// The studio: the list, four live alternatives of one item, and the prototype beside them.
const q$ = id => document.getElementById(id), KEY = 'fincy-studio', phone = q$('phone');
let saved = {}; try { saved = JSON.parse(localStorage.getItem(KEY)) || {}; } catch { /* a broken save starts fresh */ }
MIXES = Array.isArray(saved.mixes) ? saved.mixes.filter(m => BY_ID[m?.item]) : []; const waiting = list => list.filter(x => !(x.key in DRAWN) && BY_ID[x.item]); let ideas = waiting(Array.isArray(saved.ideas) ? saved.ideas : []);
Object.assign(CHOICES, saved.choices); root.dataset.theme = saved.theme || 'paper';
let current = BY_ID[location.hash.slice(1)] ? location.hash.slice(1) : BY_ID[saved.current] ? saved.current : 'home';
const GROUPS_IN_ORDER = [...new Set(ITEMS.map(i => i.group))];
const ORDERED = GROUPS_IN_ORDER.flatMap(g => ITEMS.filter(i => i.group === g));
const save = () => { try { localStorage.setItem(KEY, JSON.stringify({ choices: CHOICES, mixes: MIXES.filter(m => m.key !== 'draft'), ideas, theme: root.dataset.theme, current })); } catch { /* private window: choices last until it closes */ } };
const post = (frame, data) => frame.contentWindow.postMessage({ to: 'phone', theme: root.dataset.theme, choices: { ...CHOICES }, mixes: MIXES, ...data }, '*');
const live = view => post(phone, view ? { view } : {});

/** Every alternative of an item: the drawn ones, then the owner's mixes. choice is what CHOICES stores. */
const altsOf = item => [...item.alts.map((a, i) => ({ choice: i + 1, name: a.name, note: a.note || '', fresh: a.fresh })), ...mixesOf(item.id).map(m => ({ choice: m.key, name: m.name, note: mixNote(m), mix: m }))];
const chosenAlt = id => altsOf(BY_ID[id]).find(a => a.choice === pickOf(id)) || (mixBy(pickOf(id)) ? { choice: pickOf(id), name: mixBy(pickOf(id)).name } : altsOf(BY_ID[id])[0]);
const shots = [], ready = new Set();
function shotAt(i) {
  if (shots[i]) return shots[i];
  const card = document.createElement('div'), b = document.createElement('button'), acts = document.createElement('div');
  card.className = 'card2'; acts.className = 'acts';
  b.className = 'opt'; b.innerHTML = `<span class="shot"><iframe src="studio/phone.html?still" title="" tabindex="-1" aria-hidden="true"></iframe></span><span><strong></strong><em></em><small></small></span>`;
  b.onclick = () => { if (!draft) choose(card.choice); };
  b.addEventListener('wheel', e => { e.preventDefault(); b.querySelector('iframe').contentWindow.postMessage({ to: 'phone', scroll: e.deltaY }, '*'); }, { passive: false });
  card.append(b, acts); card.frame = b.querySelector('iframe'); q$('four').insertBefore(card, q$('four').querySelector('.waits2')); return shots[i] = card;
}
function paintShot(i) {
  const item = BY_ID[current], card = shots[i];
  if (!card || card.hidden || !ready.has(card.frame.contentWindow)) return;
  post(card.frame, { view: item.stands || current, alt: card.choice, theme: item.theme || root.dataset.theme, pick: draft?.m.ops ? { sel: null } : null });
}
const paintShots = () => shots.forEach((_, i) => paintShot(i));
function paint() {
  const item = BY_ID[current], now = pickOf(current), alts = altsOf(item);
  q$('title').textContent = item.title;
  q$('about').textContent = item.kind === 'component' ? `${item.group}. Your pick changes every screen.` : `${item.group}${item.follows ? `. Follows your pick for "${BY_ID[item.follows].title}" until you pick here.` : ''}`;
  alts.forEach((a, i) => {
    const card = shotAt(i), b = card.firstChild; card.hidden = false; card.choice = a.choice;
    b.setAttribute('aria-pressed', a.choice === now); b.querySelector('strong').textContent = a.name; b.querySelector('em').textContent = a.choice === now ? 'In use' : a.mix ? 'Your mix' : a.fresh ? 'New' : ''; b.querySelector('small').textContent = a.note;
    card.lastChild.replaceChildren(...(a.mix && !draft ? [link('Edit mix', () => startMix(a.mix)), link('Delete mix', () => dropMix(a.mix))] : []));
  });
  shots.forEach((c, i) => { c.hidden = i >= alts.length || (draft?.m.ops && !!alts[i]?.mix); });
  q$('four').querySelectorAll('.waits2').forEach(e => e.remove());
  if (!draft) for (const idea of ideas.filter(x => x.item === current)) {
    const card = document.createElement('div'); card.className = 'card2 waits2'; card.innerHTML = `<div class="note"><p>${esc(idea.text)}</p><span>Your idea. Not drawn yet.</span></div><div class="acts"></div>`;
    card.lastChild.append(link('Edit idea', () => writeIdea(idea)), link('Delete idea', () => { const was = ideas; ideas = ideas.filter(x => x !== idea); paint(); tip('Idea deleted', () => { ideas = was; paint(); }); })); q$('four').append(card);
  }
  for (const r of q$('list').querySelectorAll('button')) { const on = r.dataset.id === current; on ? r.setAttribute('aria-current', 'true') : r.removeAttribute('aria-current'); const id = r.dataset.id, waits = ideas.filter(x => x.item === id).length; r.lastChild.textContent = CHOICES[id] ? chosenAlt(id).name : waits ? (waits > 1 ? `${waits} ideas` : 'Idea') : ''; }
  q$('count').textContent = `${Object.keys(CHOICES).filter(k => BY_ID[k]).length} of ${ITEMS.length} picked${ideas.length ? `, ${ideas.length} ${ideas.length === 1 ? 'idea' : 'ideas'} saved` : ''}`;
  q$('theme').textContent = root.dataset.theme === 'paper' ? 'Switch to ink' : 'Switch to paper';
  [...q$('all').querySelectorAll('button')].forEach((b, i) => b.setAttribute('aria-pressed', (CHOICES.direction || 1) === i + 1));
  save();
}
const link = (label, run) => { const b = document.createElement('button'); b.textContent = label; b.onclick = run; return b; };
/** Shows the current item on the phone. A component is shown on a page that uses it. */
function showLive() { const item = BY_ID[current]; item.stands ? live(item.stands) : item.spot ? post(phone, { spot: item.spot }) : live(current); }
function look(id, { quiet } = {}) {
  if (!BY_ID[id]) return;
  if (draft && id !== current) endMix(true);
  q$('tip').hidden = true; current = id; history.replaceState(null, '', '#' + id); paint(); paintShots();
  q$('list').querySelector('[aria-current]')?.scrollIntoView({ block: 'nearest' });
  if (!quiet) { const item = BY_ID[id]; if (item.theme && item.theme !== root.dataset.theme) return setMode(item.theme); showLive(); }
}
function choose(choice) {
  if (!altsOf(BY_ID[current]).some(a => a.choice === choice)) return;
  CHOICES[current] = choice;
  const item = BY_ID[current];
  if (item.theme && item.theme !== root.dataset.theme) return setMode(item.theme);
  paint(); showLive();
}

/* ---------- mix and match ---------- */
let draft = null; // {m: the mix being built, parts: [{k, name}] around the last tap, at: which of them, from: 'mix' or 'option', how, undo: []}
const newKey = letter => letter + Date.now().toString(36) + Math.random().toString(36).slice(2, 5);
function startMix(m) {
  const item = BY_ID[current], now = pickOf(current), start = typeof now === 'number' ? now : mixBy(now)?.base || 1;
  const fresh = item.kind === 'component' && !item.stands ? { facets: Object.fromEntries(lookParts(item.id).map(p => [p, start])) } : { base: start, ops: [] };
  draft = { m: { ...(m ? structuredClone(m) : { item: current, name: '', ...fresh }), key: 'draft' }, edits: m?.key, parts: [], at: 0, from: 'mix', how: 'swap', undo: [] };
  MIXES = [...MIXES.filter(x => x.key !== 'draft'), draft.m];
  q$('mixer').innerHTML = ''; document.body.classList.add('mixing'); q$('tools').hidden = true; q$('mixer').hidden = false; paint(); paintShots(); drawMixer(); showDraft();
}
function endMix(warn) {
  const was = draft, id = current, changed = was.undo.length; draft = null; MIXES = MIXES.filter(m => m.key !== 'draft');
  document.body.classList.remove('mixing'); q$('tools').hidden = false; q$('mixer').hidden = true; paint(); paintShots();
  if (warn && changed) tip('Mix closed without saving', () => { look(id); const m = { ...was.m, key: was.edits }; startMix(m); draft.undo = was.undo; draft.edits = was.edits; });
}
function showDraft() {
  const item = BY_ID[current];
  if (draft.m.facets) post(phone, { choices: { ...CHOICES, [current]: 'draft' }, spot: item.spot });
  else post(phone, { view: item.stands || current, alt: 'draft', pick: { sel: draft.from === 'mix' ? draft.parts[draft.at]?.k : draft.target } });
}
const remember = () => draft.undo.push(structuredClone({ m: draft.m, target: draft.target, targetName: draft.targetName }));
function setDraft(m) { draft.m = m; MIXES = [...MIXES.filter(x => x.key !== 'draft'), m]; }
function drawMixer() {
  const box = q$('mixer'), { m } = draft, item = BY_ID[current], names = item.alts.map(a => a.name), typed = box.querySelector('input')?.value ?? m.name;
  const set = (label, now, act) => `<span class="set" role="group" aria-label="${label}">${names.map((n, i) => m.facets && item.id === 'c-plain' && i === 3 ? '' : `<button data-${act}="${i + 1}" aria-pressed="${now === i + 1}">${n}</button>`).join('')}</span>`;
  const end = `<div class="line"><span>Name</span><input id="mixName" value="${esc(typed)}" placeholder="My ${item.title.toLowerCase()}" aria-label="Name of your mix"><button class="b full" data-do="save">Save mix</button><button class="b" data-do="undo" ${draft.undo.length ? '' : 'disabled'}>Undo</button><button class="b" data-do="cancel">Cancel</button></div>`;
  if (m.facets) { box.innerHTML = `<p class="say">Choose where each part comes from. The phone shows the result.</p><div class="looks">${Object.keys(m.facets).map(p => `<span>${p}</span><div data-part="${p}">${set(p, m.facets[p], 'n')}</div>`).join('')}</div>${end}`; return; }
  const part = draft.parts[draft.at], mine = draft.from === 'mix' && part;
  const says = !draft.target ? 'Tap a part on the phone at the right.' : draft.from === 'option' ? `Added ${part.name}. Tap another part on the phone to go on.` : `${part.name} is selected. Now tap a part in any option below.`;
  box.innerHTML = `<p class="say" role="status">${esc(says)}</p><div class="line"><span>Start from</span>${set('Start from', m.base, 'base')}</div>
    <div class="line"><span>Next tap</span><span class="set" role="group" aria-label="What the next tap does">${[['swap', 'Swaps it'], ['above', 'Goes above it'], ['below', 'Goes below it']].map(([k, t]) => `<button data-how="${k}" aria-pressed="${draft.how === k}">${t}</button>`).join('')}</span></div>
    <div class="line"><span>Selected</span><button class="b" data-do="bigger" ${draft.at < draft.parts.length - 1 ? '' : 'disabled'}>Bigger part</button><button class="b" data-do="smaller" ${draft.at > 0 ? '' : 'disabled'}>Smaller part</button><button class="b" data-do="up" ${mine ? '' : 'disabled'}>Move up</button><button class="b" data-do="down" ${mine ? '' : 'disabled'}>Move down</button><button class="b" data-do="drop" ${mine ? '' : 'disabled'}>Remove</button></div>${end}`;
}
function useParts(parts, from) {
  if (!draft?.m.ops) return;
  if (from === 'mix') { Object.assign(draft, { parts, at: 0, from, target: parts[0].k, targetName: parts[0].name }); drawMixer(); return; }
  if (!draft.target) return tip('First tap the part you want to change on the phone at the right');
  if (draft.from === 'option') return tip('Tap a part of your mix on the phone first, then pick the next one');
  remember(); Object.assign(draft, { parts, at: 0, from });
  draft.m.ops.push({ do: draft.how, at: draft.target, atName: draft.targetName, k: parts[0].k, kName: parts[0].name });
  drawMixer(); showDraft();
}
q$('mixer').onclick = e => {
  const b = e.target.closest('button'); if (!b || !draft) return; const d = b.dataset, { m } = draft;
  if (d.n) { remember(); m.facets[b.closest('[data-part]').dataset.part] = +d.n; }
  if (d.base && +d.base !== m.base) { remember(); m.base = +d.base; m.ops = []; Object.assign(draft, { parts: [], at: 0, target: null, from: 'mix' }); }
  if (d.how) draft.how = d.how;
  const now = draft.parts[draft.at];
  if (d.do === 'bigger' || d.do === 'smaller') {
    draft.at += d.do === 'bigger' ? 1 : -1; const p = draft.parts[draft.at];
    if (draft.from === 'mix') { draft.target = p.k; draft.targetName = p.name; } else Object.assign(m.ops.at(-1), { k: p.k, kName: p.name });
  }
  if (['up', 'down', 'drop'].includes(d.do)) { remember(); m.ops.push({ do: d.do, at: now.k, atName: now.name }); if (d.do === 'drop') Object.assign(draft, { parts: [], at: 0, target: null }); }
  if (d.do === 'undo') { const was = draft.undo.pop(); setDraft(was.m); Object.assign(draft, { target: null, parts: [], at: 0, from: 'mix' }); }
  if (d.do === 'cancel') { endMix(true); return showLive(); }
  if (d.do === 'save') return saveMix();
  const part = b.closest('[data-part]')?.dataset.part, same = part ? `[data-part="${part}"] [data-n="${d.n}"]` : d.base ? `[data-base="${d.base}"]` : d.how ? `[data-how="${d.how}"]` : `[data-do="${d.do}"]`;
  drawMixer(); q$('mixer').querySelector(same)?.focus(); showDraft();
};
function saveMix() {
  const { m, edits } = draft, item = BY_ID[current];
  if (m.ops && !m.ops.length) return tip('Change at least one part first');
  if (m.facets && new Set(Object.values(m.facets)).size === 1) return tip('Take at least one part from another option first');
  const used = mixesOf(current).filter(x => x.key !== edits).map(x => x.name); let name = q$('mixName').value.trim() || `My ${item.title.toLowerCase()}`; for (let i = 2, first = name; used.includes(name); i++) name = `${first} ${i}`;
  const done = { ...m, key: edits || newKey('m'), name }; endMix();
  MIXES = edits ? MIXES.map(x => (x.key === edits ? done : x)) : [...MIXES, done];
  choose(done.key); paintShots(); shots.find(c => c.choice === done.key)?.scrollIntoView({ block: 'nearest', behavior: 'smooth' }); tip(`${name} is saved and in use`);
}
function dropMix(m) { const was = MIXES, used = Object.keys(CHOICES).filter(k => CHOICES[k] === m.key); MIXES = MIXES.filter(x => x !== m); used.forEach(k => delete CHOICES[k]); look(current); tip(`${m.name} deleted`, () => { MIXES = was; used.forEach(k => { CHOICES[k] = m.key; }); look(current); }); }
q$('mix').onclick = () => startMix();

/* ---------- ideas, and choices as text ---------- */
/** Opens the text dialog. done(text) returns an error to show, or nothing to close it. */
function askText({ title, help, yes, text = '', hint = '' }, done) {
  q$('askTitle').textContent = title; q$('askHelp').textContent = help; q$('askYes').textContent = yes; q$('askError').textContent = ''; Object.assign(q$('askText'), { value: text, placeholder: hint });
  q$('askYes').onclick = e => { const bad = done(q$('askText').value.trim()); if (bad) { e.preventDefault(); q$('askError').textContent = bad; } };
  q$('ask').showModal(); q$('askText').focus();
}
function writeIdea(idea) {
  const item = current;
  askText({ title: `Idea for ${BY_ID[item].title}`, help: 'Describe the option you want. It is saved here and goes along when you copy your choices, so Claude can draw it.', yes: 'Save idea', text: idea?.text, hint: 'For example: like Index, but with the graph at the top and one big button' }, text => {
    if (!text) return 'Write what you want first.';
    if (idea) idea.text = text; else ideas.push({ key: newKey('i'), item, text });
    paint(); if (!idea) q$('four').lastElementChild.scrollIntoView({ block: 'nearest' }); tip('Idea saved');
  });
}
q$('idea').onclick = () => writeIdea();
function choicesText() {
  const picked = ORDERED.filter(i => CHOICES[i.id]), mixes = MIXES.filter(m => m.key !== 'draft');
  return ['Fincy design choices', `Theme: ${root.dataset.theme}`, ...picked.map(i => { const c = CHOICES[i.id]; return `${i.id}: ${typeof c === 'string' ? 'mix ' + c : c} (${chosenAlt(i.id).name})`; }), `Everything else: option ${CHOICES.direction || 1}`,
    ...(mixes.length ? ['', 'My mixes', ...mixes.flatMap(m => [`- ${m.name}, for ${BY_ID[m.item].title}. ${mixNote(m)}`, 'mix-data ' + JSON.stringify(m)])] : []),
    ...(ideas.length ? ['', 'Ideas to draw', ...ideas.flatMap(x => [`- ${BY_ID[x.item]?.title || x.item}: ${x.text.replace(/\s+/g, ' ')}`, 'idea-data ' + JSON.stringify(x)])] : [])].join('\n');
}
/** Reads that text back. A picked option is found by its name first, so picks survive a change of order. */
function readChoices(text) {
  const out = { choices: {}, mixes: [], ideas: [], lost: [], theme: null, any: false };
  const json = l => { try { return JSON.parse(l.slice(l.indexOf('{'))); } catch { return null; } };
  const lines = text.split(/\r?\n/).map(l => l.trim().replace(/^[>*]\s*/, ''));
  for (const l of lines) {
    if (l.startsWith('mix-data ')) { const m = json(l), n = BY_ID[m?.item]?.alts.length, ok = m && /^m\w+$/.test(m.key) && n && typeof m.name === 'string' && (m.facets ? lookParts(m.item).every(p => m.facets[p] >= 1 && m.facets[p] <= n) : m.base >= 1 && m.base <= n && Array.isArray(m.ops) && m.ops.every(o => DOING[o.do] && typeof o.at === 'string')); ok ? out.mixes.push(m) : out.lost.push(m?.name || 'a mix'); out.any = true; }
    if (l.startsWith('idea-data ')) { const x = json(l); x?.key in DRAWN ? 0 : x && BY_ID[x.item] && typeof x.text === 'string' && x.key ? out.ideas.push(x) : out.lost.push('an idea'); out.any = true; }
  }
  for (const l of lines) {
    const theme = l.match(/^Theme: (paper|ink)$/i), rest = l.match(/^Everything else: option ([1-4])/i), pick = l.match(/^([a-z][\w-]*): (?:mix (m\w+)|(\d+))(?: \((.*)\))?$/);
    if (theme) out.theme = theme[1].toLowerCase(); else if (rest) { out.any = true; if (+rest[1] > 1) out.choices.direction = +rest[1]; }
    else if (pick) {
      out.any = true; const [, id, key, n, name] = pick, item = BY_ID[id];
      if (key) { [...out.mixes, ...MIXES].some(m => m.key === key) && item ? (out.choices[id] = key) : out.lost.push(name || id); continue; }
      const named = item ? item.alts.findIndex(a => a.name === name || a.was === name) + 1 : 0, choice = named || (item?.alts[n - 1] && !name ? +n : 0);
      choice ? (out.choices[id] = choice) : out.lost.push(`${id}${name ? ` (${name})` : ''}`);
    }
  }
  return out;
}
q$('paste').onclick = () => askText({ title: 'Paste your choices', help: 'Paste the text from "Copy my choices". It replaces your current picks. Mixes and ideas are added to yours.', yes: 'Use these choices', hint: 'Fincy design choices\nhome: 2 (Silk)\nc-nav: 3 (Classic)' }, text => {
  const got = readChoices(text); if (!got.any) return 'No choices found in this text. Copy it again from "Copy my choices".';
  if (draft) endMix();
  const was = { choices: { ...CHOICES }, mixes: MIXES, ideas, theme: root.dataset.theme }, merge = (mine, more) => [...mine.filter(x => !more.some(y => y.key === x.key)), ...more];
  const put = s => { for (const k in CHOICES) delete CHOICES[k]; MIXES = s.mixes; ideas = s.ideas; Object.assign(CHOICES, s.choices); root.dataset.theme = s.theme; look(current); };
  put({ choices: got.choices, mixes: merge(MIXES, got.mixes), ideas: waiting(merge(ideas, got.ideas)), theme: got.theme || root.dataset.theme });
  const n = Object.keys(got.choices).filter(k => k !== 'direction').length, count = (x, one, many) => (x ? `, ${x} ${x === 1 ? one : many}` : '');
  tip(`${n} ${n === 1 ? 'pick' : 'picks'}${count(got.mixes.length, 'mix', 'mixes')}${count(got.ideas.length, 'idea', 'ideas')} in use.${got.lost.length ? ` No longer here: ${got.lost.slice(0, 4).join(', ')}${got.lost.length > 4 ? ` and ${got.lost.length - 4} more` : ''}.` : ''}`, () => put(was), got.lost.length ? 12000 : 0);
});

function setMode(theme) { root.dataset.theme = theme; paint(); paintShots(); draft ? showDraft() : BY_ID[current].kind === 'component' ? showLive() : live(); }
function list() {
  const find = q$('find').value.trim().toLowerCase(), fresh = q$('new').getAttribute('aria-pressed') === 'true';
  q$('useNew').hidden = !fresh;
  q$('list').innerHTML = GROUPS_IN_ORDER.map(g => { const rows = ITEMS.filter(i => i.group === g && (!fresh || i.alts.some(a => a.fresh)) && `${i.title} ${g}`.toLowerCase().includes(find)); return rows.length ? `<h2>${g}<span>${rows.length}</span></h2>${rows.map(i => `<button data-id="${i.id}"><span>${i.title}</span><b></b></button>`).join('')}` : ''; }).join('') || '<h2>Nothing matches</h2>';
  paint();
}
q$('list').onclick = e => { const b = e.target.closest('button'); if (b) look(b.dataset.id); };
q$('find').oninput = list;
const FRESH = ORDERED.filter(i => i.alts.some(a => a.fresh));
q$('new').textContent = `New, ${FRESH.length}`; q$('new').hidden = !FRESH.length;
q$('new').onclick = () => { const on = q$('new').getAttribute('aria-pressed') !== 'true'; q$('new').setAttribute('aria-pressed', on); list(); if (on && !BY_ID[current].alts.some(a => a.fresh)) look(FRESH[0].id); };
q$('useNew').onclick = () => { const was = { ...CHOICES }; for (const i of FRESH) CHOICES[i.id] = i.alts.findIndex(a => a.fresh) + 1; look(current); paintShots(); tip(`${FRESH.length} new options in use`, () => { for (const k in CHOICES) delete CHOICES[k]; Object.assign(CHOICES, was); look(current); }); };
const step = by => { const from = q$('new').getAttribute('aria-pressed') === 'true' ? FRESH : ORDERED, i = from.findIndex(x => x.id === current); look(from[(i + by + from.length) % from.length].id); };
q$('prev').onclick = () => step(-1); q$('next').onclick = () => step(1);
q$('theme').onclick = () => setMode(root.dataset.theme === 'paper' ? 'ink' : 'paper');
[...q$('all').querySelectorAll('button')].forEach((b, i) => { b.title = ['Open: hairlines and space', 'Silk: colour leads', 'Index: dense and exact', 'Stage: one thing at a time'][i]; b.onclick = () => { CHOICES.direction = i + 1; paint(); paintShots(); live(); tip(`Screens you have not picked yet now use option ${i + 1}`); }; });
let large = false;
q$('size').onclick = () => { large = !large; q$('size').textContent = large ? 'Smaller' : 'Larger'; fit(); };
q$('home').onclick = () => look('home'); q$('restart').onclick = () => look('welcome');
q$('reset').onclick = () => { const old = { ...CHOICES }; for (const k in CHOICES) delete CHOICES[k]; look(current); tip('Picks cleared', () => { Object.assign(CHOICES, old); look(current); }); };
q$('copy').onclick = async () => {
  const text = choicesText();
  try { await navigator.clipboard.writeText(text); } catch { const t = document.createElement('textarea'); t.value = text; document.body.append(t); t.select(); document.execCommand('copy'); t.remove(); }
  tip('Copied. Keep it to paste back here later, or give it to Claude.');
};
let tipTimer = 0;
function tip(text, undo, time) { const t = q$('tip'); t.textContent = text; if (undo) { const b = document.createElement('button'); b.textContent = 'Undo'; b.style.cssText = 'margin-left:14px;text-decoration:underline'; b.onclick = () => { undo(); t.hidden = true; }; t.append(b); } t.hidden = false; clearTimeout(tipTimer); tipTimer = setTimeout(() => { t.hidden = true; }, time || (undo ? 7000 : 4500)); }
addEventListener('keydown', e => { if (e.target.closest('input, textarea, dialog') || draft || e.metaKey || e.ctrlKey) return; if (/^[1-9]$/.test(e.key)) { const a = altsOf(BY_ID[current])[e.key - 1]; if (a) choose(a.choice); } if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); step(e.key === 'ArrowDown' ? 1 : -1); } });
addEventListener('message', ({ data, source }) => {
  if (data?.from !== 'phone') return;
  if (data.ready) { ready.add(source); if (source === phone.contentWindow) { draft ? showDraft() : showLive(); } else paintShot(shots.findIndex(c => c.frame.contentWindow === source)); return; }
  if (data.parts) return useParts(data.parts, source === phone.contentWindow ? 'mix' : 'option');
  if (data.landed) { if (data.alt && !draft) tip(`Shown on ${BY_ID[data.landed].title}, option ${data.alt}, because your pick there does not use it`); return; }
  if (data.theme) return setMode(data.theme);
  if (data.at && !draft && data.at !== current && source === phone.contentWindow) look(data.at, { quiet: true });
});
function fit() {
  document.body.style.setProperty('--k', Math.min(1, (innerHeight - 90) / 844, innerWidth < 900 ? (innerWidth - 32) / 390 : innerWidth * .28 / 390));
  const wide = q$('main').clientWidth - 48, cols = large || wide < 560 ? 2 : 4, w = (wide - (cols - 1) * 20) / cols;
  q$('four').style.cssText = `--cols:${cols};--w:${w}px;--s:${w / 390}`;
}
new ResizeObserver(fit).observe(q$('main')); addEventListener('resize', fit); fit(); fit();
list(); q$('list').querySelector('[aria-current]')?.scrollIntoView({ block: 'center' });
