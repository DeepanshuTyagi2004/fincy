// Draws every alternative of the given screen files (default: all) in both themes and checks it.
// Usage: node audit.mjs [file ...] [--no-shots] [--part 1/3] [--only id,id] [--mix]   --mix puts three items on each sheet, paper only.   Needs a hidden Chrome on port 9477.
import { rmSync, writeFileSync, readFileSync, mkdirSync, statSync } from 'node:fs'; import { tmpdir } from 'node:os'; import { join, dirname } from 'node:path'; import { fileURLToPath, pathToFileURL } from 'node:url';
const here = dirname(fileURLToPath(import.meta.url)), argv = process.argv.slice(2), opt = n => { const i = argv.indexOf('--' + n); return i < 0 ? null : argv.splice(i, 2)[1]; }, part = opt('part'), only = opt('only')?.split(','), files = argv.filter(a => !a.startsWith('--')), shots = !process.argv.includes('--no-shots'), manifest = JSON.parse(readFileSync(join(here, 'manifest.json')));
const out = join(tmpdir(), 'fincy-shots-' + (files.join('-') || 'all') + (part ? '-' + part.replace('/', 'of') : '')); rmSync(out, { recursive: true, force: true }); mkdirSync(out, { recursive: true });
const nap = ms => new Promise(r => setTimeout(r, ms)), port = process.env.AUDIT_PORT || 9477, open = [];
// At most three audits draw at once, so a busy machine stays usable. A slot left by a crash expires after 4 minutes.
const slot = await (async () => { for (;;) { for (let i = 0; i < 3; i++) { const s = join(tmpdir(), 'fincy-audit-slot-' + i); try { mkdirSync(s); return s; } catch { try { if (Date.now() - statSync(s).mtimeMs > 240000) rmSync(s, { recursive: true, force: true }); } catch { /* someone else freed it */ } } } await nap(700); } })();
try { await fetch(`http://127.0.0.1:${port}/json/version`); } catch { console.error(`No browser on port ${port}. Start one:\n"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --remote-debugging-port=${port} --user-data-dir=/tmp/fincy-audit --hide-scrollbars --allow-file-access-from-files`); rmSync(slot, { recursive: true, force: true }); process.exit(2); }
async function tab(url, w = 390, h = 844) {
  const t = await (await fetch(`http://127.0.0.1:${port}/json/new?about:blank`, { method: 'PUT' })).json(), ws = (open.push(t.id), new WebSocket(t.webSocketDebuggerUrl)), wait = new Map(), errors = []; let id = 0;
  await new Promise(r => { ws.onopen = r; });
  ws.onmessage = m => { const d = JSON.parse(m.data); if (d.id) { wait.get(d.id)(d); wait.delete(d.id); } else if (d.method === 'Runtime.exceptionThrown') errors.push(d.params.exceptionDetails.exception?.description?.split('\n')[0]); else if (d.method === 'Runtime.consoleAPICalled' && d.params.type === 'error') errors.push(d.params.args.map(a => a.value).join(' ')); };
  const send = (method, params = {}) => new Promise(r => { wait.set(++id, r); ws.send(JSON.stringify({ id, method, params })); });
  const run = async expression => { const r = await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true }); if (r.result.exceptionDetails) errors.push(r.result.exceptionDetails.exception?.description?.split('\n').slice(0, 2).join(' ')); return r.result.result?.value; };
  await send('Runtime.enable'); await send('Page.enable'); await send('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: 1, mobile: false }); await send('Page.navigate', { url }); for (let i = 0; i < 100 && url !== 'about:blank'; i++) { await nap(150); if (await run('document.readyState === "complete" && typeof ITEMS === "object" && !!document.querySelector("#stage .screen")')) break; } errors.length = 0;
  return { send, run, errors, shot: async scale => (await send('Page.captureScreenshot', { format: 'jpeg', quality: 80, clip: { x: 0, y: 0, width: w, height: h, scale } })).result.data };
}
const LOOK = `(() => { const bad = [], seen = new Set(), add = t => { if (!seen.has(t)) { seen.add(t); bad.push(t); } };
  const name = e => (e.getAttribute('aria-label') || e.textContent || e.tagName).trim().slice(0, 28);
  const views = [...document.querySelectorAll('[data-view]')].filter(v => v.dataset.view.startsWith(want + '-') || v.dataset.view === want);
  if (!views.length) add('did not draw');
  for (const v of views) {
    if (!v.textContent.trim() && !v.querySelector('canvas')) { if (v === views[0]) add('empty'); continue; }
    const text = v.innerHTML; if (/undefined|NaN|\\[object/.test(v.textContent)) add('shows undefined, NaN or [object]');
    const box = v.closest('.app').getBoundingClientRect();
    if (v.matches('.screen, .inside, .dlg') && v.scrollWidth > v.clientWidth + 1) add('scrolls sideways by ' + (v.scrollWidth - v.clientWidth));
    for (const e of v.querySelectorAll('*')) {
      const r = e.getBoundingClientRect(); if (!r.width || !r.height) continue; const s = getComputedStyle(e);
      if (e.matches('button, a, input') && !e.disabled && !e.closest('.month, .bars, .chips, .fd, .find') && !e.matches('.tg, .ck, .tag') && (r.height < 43 || r.width < 36)) add('small target ' + Math.round(r.width) + 'x' + Math.round(r.height) + ': ' + name(e));
      const own = [...e.childNodes].some(n => n.nodeType === 3 && n.textContent.trim());
      if (own && parseFloat(s.fontSize) < 11.9 && s.color !== 'rgba(0, 0, 0, 0)') add('text under 12px: ' + name(e));
      if (own && r.right > box.right + 1 && !e.closest('.x, .chips, .swipe') && s.position !== 'absolute') add('runs off the right: ' + name(e));
      if (own && e.scrollWidth > e.clientWidth + 2 && s.overflow === 'hidden' && s.textOverflow !== 'ellipsis' && s.display !== 'inline') add('text cut: ' + name(e));
      for (const k of ['go', 'open']) if (e.dataset[k] && !BY_ID[e.dataset[k]] && !PLANNED.includes(e.dataset[k])) add('unknown id ' + e.dataset[k]);
      if (BY_ID[want].kind !== 'component' && e.matches('button') && !e.disabled && ![...e.attributes].some(a => /^data-|aria-pressed|aria-checked|aria-current/.test(a.name)) && !e.onclick && !e.closest('[data-act], .waits')) add('warn: does nothing? ' + name(e));
    }
  }
  return bad; })()`;
const jobs = [], results = []; let first;
try {
  const url = pathToFileURL(join(here, 'phone.html')).href + '?still';
  const N = 2; first = await tab(url);
  await first.run(`window.FILE_OF = {}`);
  const items = JSON.parse(await first.run(`JSON.stringify(ITEMS.map(i => ({ id: i.id, kind: i.kind, alts: i.alts?.map(a => a.name), css: i.alts?.map(a => a.css || ''), notes: i.alts?.map(a => a.note || '') })))`) || '[]');
  const src = Object.fromEntries((files.length ? files : ['parts', 'basics', ...Object.keys(manifest)]).map(f => [f, readFileSync(join(here, 'screens', f + '.js'), 'utf8')]));
  const PLANNED = Object.values(manifest).flat();
  const mine = files.length ? new Set(files.flatMap(f => manifest[f] || items.filter(i => src[f].includes(`'${i.id}'`) && (f === 'parts') === (i.kind === 'component')).map(i => i.id))) : null;
  let list = items.filter(i => (!mine || mine.has(i.id)) && (!only || only.includes(i.id))); if (part) { const [p, of] = part.split('/').map(Number); list = list.filter((_, i) => i % of === p - 1); }
  const fail = (id, t) => results.push(`${t.startsWith('warn') ? 'WARN' : 'FAIL'} ${id}: ${t.replace('warn: ', '')}`);
  for (const f in src) { for (const id of manifest[f] || []) if (!items.some(i => i.id === id)) fail(id, 'missing'); if (!['parts', 'basics'].includes(f)) { const hex = src[f].match(/#[0-9a-f]{6}\b|#[0-9a-f]{3}\b(?=[;"'` ])|rgba?\(/gi)?.filter(h => h.toLowerCase() !== '#140a04'); if (hex?.length) fail(f, 'raw colours: ' + [...new Set(hex)].join(' ')); } }
  for (const i of list) if (!(i.alts?.length >= 4)) fail(i.id, 'needs 4 alternatives'); else if (new Set(i.alts).size !== i.alts.length || i.notes.some(n => !n)) fail(i.id, 'names must differ and notes are required');
  for (const i of list) for (let n = 1; n <= i.alts.length; n++) for (const theme of ['paper', 'ink']) jobs.push({ id: i.id, n, theme });
  const cards = {};
  const worker = async (t, narrow) => {
    await t.run(`window.PLANNED = ${JSON.stringify(PLANNED)}`);
    for (let j; (j = (narrow || jobs).shift());) {
      t.errors.length = 0;
      const bad = await t.run(`window.want = ${JSON.stringify(j.id)}; dispatchEvent(new MessageEvent('message', { data: { to: 'phone', view: BY_ID[want].stands || want, alt: ${j.n}, theme: '${j.theme}', choices: BY_ID[want].stands ? { [want]: ${j.n} } : {} } })); if (BY_ID[want].stands) window.want = BY_ID[want].stands; new Promise(r => requestAnimationFrame(() => requestAnimationFrame(() => r(${LOOK.replaceAll('\n', ' ')}))))`);
      for (const b of [...t.errors, ...(bad || [])]) fail(`${j.id}-${j.n} ${j.theme}${narrow ? ' at 360' : ''}`, b);
      if (!shots || narrow) continue;
      await nap(30); (cards[j.id] ??= {})[`${j.theme}${j.n}`] = await t.shot(.62);
      if (j.theme === 'paper' && await t.run(`(() => { const s = document.querySelector('#tops .inside') || document.querySelector('.screen'), more = s.scrollHeight - s.clientHeight; if (more < 60) return false; s.scrollTop = more; Silk.soon(); return true; })()`)) { await nap(60); cards[j.id][`end${j.n}`] = await t.shot(.62); }
    }
  };
  const narrow = list.flatMap(i => i.alts.map((_, k) => ({ id: i.id, n: k + 1, theme: 'paper' }))), most = Math.max(4, ...list.map(i => i.alts.length)), every = Array.from({ length: most }, (_, k) => k + 1), wide = most * 254 + 24;
  const tabs = [first, ...await Promise.all(Array.from({ length: N - 1 }, () => tab(url)))], slim = await tab(url, 360, 740);
  await Promise.all([...tabs.map(t => worker(t)), worker(slim, narrow)]);
  if (shots) { const page = await tab('about:blank', wide, 1680); if (argv.includes('--mix')) { const ids = Object.keys(cards), mixed = {}; ids.forEach((id, i) => { for (const n of [1, 2, 3, 4]) (mixed['mix' + Math.floor(i / 3)] ??= {})[`${['paper', 'end', 'ink'][i % 3]}${n}`] = cards[id]['paper' + n]; }); for (const k of ids) delete cards[k]; Object.assign(cards, mixed); console.log('Order: ' + ids.join(' ')); } for (const id in cards) { const c = cards[id], rows = ['paper', 'end', 'ink'].filter(r => every.some(n => c[r + n])), h = rows.length * 548 + 10; await page.send('Emulation.setDeviceMetricsOverride', { width: wide, height: h, deviceScaleFactor: 1, mobile: false });
    await page.run(`document.body.style.cssText='margin:0;background:#888;display:grid;grid-template-columns:repeat(${most},242px);gap:12px;padding:8px'; document.body.innerHTML = ${JSON.stringify(rows.flatMap(r => every.map(n => c[r + n] ? `<img style="width:242px" src="data:image/jpeg;base64,${c[r + n]}">` : '<span></span>')).join(''))}; Promise.all([...document.images].map(i => i.decode()))`);
    writeFileSync(join(out, id + '.jpg'), Buffer.from((await page.send('Page.captureScreenshot', { format: 'jpeg', quality: 78, clip: { x: 0, y: 0, width: wide, height: h, scale: 1 } })).result.data, 'base64')); } }
  const merged = new Map(); for (const r of results) { const k = r.replace(/ (paper|ink)( at 360)?:/, ':'); merged.set(k, 1); }
  console.log([...merged.keys()].join('\n')); console.log(`${list.length} items, ${list.reduce((t, i) => t + i.alts.length, 0)} alternatives. ${[...merged.keys()].filter(k => k.startsWith('FAIL')).length} failures. Contact sheets (rows: paper, paper scrolled to the end, ink): ${out}`);
} finally { rmSync(slot, { recursive: true, force: true }); for (const id of open) await fetch(`http://127.0.0.1:${port}/json/close/${id}`); }
process.exit(0);
