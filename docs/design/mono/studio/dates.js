// One date picker for the whole app: any month of any year, one day or a range. Loaded after more.js.
// A day is a number: 1 is 1 December 2026, 0 is 30 November, so the sample payments keep their day numbers.
const DATE_MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const dateAt = n => new Date(Date.UTC(2026, 11, n)), dateNo = (y, m, d) => Math.round((Date.UTC(y, m, d) - Date.UTC(2026, 11, 1)) / 864e5) + 1;
const dateShort = n => { const d = dateAt(n), y = d.getUTCFullYear(); return `${d.getUTCDate()} ${DATE_MONTHS[d.getUTCMonth()].slice(0, 3)}${y === 2026 ? '' : ` ${y}`}`; };
const dateName = n => (n === TODAY ? 'Today' : n === TODAY - 1 ? 'Yesterday' : `${DAY_NAMES[(dateAt(n).getUTCDay() + 6) % 7]} ${dateShort(n)}`);
const dateSpan = (a, b) => { if (b == null || a === b) return dateName(a); const x = dateAt(a), y = dateAt(b); return x.getUTCMonth() === y.getUTCMonth() && x.getUTCFullYear() === y.getUTCFullYear() ? `${x.getUTCDate()} to ${dateShort(b)}` : `${dateShort(a)} to ${dateShort(b)}`; };

/** The calendar itself, drawn into host. o: {from, to, range, max: last day allowed (today), onChange(from, to)}. Without range, to stays empty. */
function dateGrid(host, o) {
  let from = o.from, to = o.range ? o.to : null, ending = false, jump = false;
  const max = o.max ?? TODAY, last = dateAt(max), start = dateAt((o.range ? to : from) ?? Math.min(TODAY, max)); let y = start.getUTCFullYear(), m = start.getUTCMonth();
  const arrow = (dir, name, off) => `<button data-dstep="${dir}" aria-label="${name}"${off ? ' disabled' : ''}>${icon(dir < 0 ? 'back' : 'next')}</button>`;
  const paint = () => {
    const end = y * 12 + m >= last.getUTCFullYear() * 12 + last.getUTCMonth(), lead = (new Date(Date.UTC(y, m, 1)).getUTCDay() + 6) % 7, count = new Date(Date.UTC(y, m + 1, 0)).getUTCDate();
    const day = d => { const n = dateNo(y, m, d), edge = n === from || n === to; return `<button data-dday="${n}" class="${n === TODAY ? 'today ' : ''}${edge ? 'on' : to != null && n > from && n < to ? 'in' : ''}" aria-pressed="${edge}" aria-label="${dateName(n)}"${n > max ? ' disabled' : ''}>${d}</button>`; };
    host.innerHTML = `<div class="dnav">${arrow(-1, jump ? 'Year before' : 'Month before', y <= 2000 && (jump || !m))}<button class="dttl" data-djump aria-expanded="${jump}" aria-label="${jump ? 'Back to the days' : 'Choose month and year'}">${jump ? y : `${DATE_MONTHS[m]} ${y}`}${icon(jump ? 'up' : 'down', 1)}</button>${arrow(1, jump ? 'Year after' : 'Month after', jump ? y >= last.getUTCFullYear() : end)}</div>`
      + (jump ? `<div class="dms">${DATE_MONTHS.map((t, i) => `<button data-dmonth="${i}" aria-pressed="${i === m}"${dateNo(y, i, 1) > max ? ' disabled' : ''}>${t.slice(0, 3)}</button>`).join('')}</div>`
        : `<div class="dgr">${DAY_NAMES.map(w => `<span>${w}</span>`).join('')}${'<b></b>'.repeat(lead)}${Array.from({ length: count }, (_, i) => day(i + 1)).join('')}${'<b></b>'.repeat(42 - lead - count)}</div>`);
  };
  host.classList.add('dcal');
  host.onclick = e => {
    const b = e.target.closest('button'); if (!b) return; e.stopPropagation(); const d = b.dataset;
    if (d.dstep) { if (jump) y += +d.dstep; else { const t = new Date(Date.UTC(y, m + +d.dstep, 1)); y = t.getUTCFullYear(); m = t.getUTCMonth(); } }
    else if ('djump' in d) jump = !jump;
    else if (d.dmonth) { m = +d.dmonth; jump = false; }
    else { const n = +d.dday; if (!o.range) from = n; else if (!ending) { from = n; to = null; ending = true; } else { [from, to] = n < from ? [n, from] : [from, n]; ending = false; } o.onChange?.(from, to); }
    if (jump && dateNo(y, m, 1) > max) m = last.getUTCMonth();
    paint();
  };
  paint();
  return { set(a, b) { from = a; to = o.range ? b : null; ending = false; const t = dateAt(to ?? from); y = t.getUTCFullYear(); m = t.getUTCMonth(); jump = false; paint(); o.onChange?.(from, to); } };
}

/** Slides the picker up over whatever is open. onPick(from, to) runs on Done; closing changes nothing. o: as dateGrid, plus {title}. */
function pickDate(o, onPick) {
  let from = o.from ?? TODAY, to = o.range ? o.to ?? null : null;
  const box = document.createElement('div'), back = document.activeElement; box.className = 'datebox';
  const presets = o.range ? (o.max > TODAY ? [] : [['Last 7 days', TODAY - 6, TODAY], ['This month', 1, TODAY], ['Last month', -29, 0]]) : [['Today', TODAY], ['Yesterday', TODAY - 1]];
  box.innerHTML = `<div class="scrim"></div><div class="sheet" role="dialog" aria-modal="true" aria-label="${o.title || 'Pick a date'}" tabindex="-1"><div class="grab"><h2>${o.title || (o.range ? 'Pick dates' : 'Pick a date')}</h2><button class="ib" data-dshut aria-label="Close">${icon('close')}</button></div>
    <div class="inside"><p class="say" data-dsay aria-live="polite"></p><div class="mt12" data-dhost></div>${presets.length ? `<div class="chips mt8">${presets.map(([t, a, b]) => `<button class="chip" data-dset="${a},${b ?? ''}"><em></em>${t}</button>`).join('')}</div>` : ''}<button class="btn full w mt16" data-dok>Done</button></div></div>`;
  app.append(box);
  const say = () => { box.querySelector('[data-dsay]').textContent = o.range && to == null ? `${dateShort(from)} to …` : dateSpan(from, to); for (const c of box.querySelectorAll('[data-dset]')) { const [a, b] = c.dataset.dset.split(','); c.setAttribute('aria-pressed', +a === from && (b === '' ? null : +b) === to); } };
  const grid = dateGrid(box.querySelector('[data-dhost]'), { ...o, from, to, onChange(a, b) { from = a; to = b; say(); } });
  const shut = () => { removeEventListener('keydown', esc_, true); box.remove(); back?.focus?.({ preventScroll: true }); }, esc_ = e => { if (!box.isConnected) return removeEventListener('keydown', esc_, true); if (e.key === 'Escape') { e.stopPropagation(); shut(); } };
  addEventListener('keydown', esc_, true);
  box.addEventListener('click', e => {
    e.stopPropagation(); const b = e.target.closest('button, .scrim'); if (!b) return;
    if (b.dataset.dset) { const [a, z] = b.dataset.dset.split(','); grid.set(+a, z === '' ? null : +z); }
    else if ('dok' in b.dataset) { shut(); onPick(from, o.range ? to ?? from : null); }
    else if ('dshut' in b.dataset || b.classList.contains('scrim')) shut();
  });
  say(); box.querySelector('.sheet').focus({ preventScroll: true });
}

/** A "Pick a date" chip for a row of date chips. It takes the day it was given and shows it. one: the group it belongs to. */
ui.dateChip = one => `<button class="chip" data-datechip data-one="${one}" aria-pressed="false" aria-haspopup="dialog"><em></em>${icon('calendar', 1)}<span>Pick a date</span></button>`;
document.addEventListener('click', e => {
  const c = e.target.closest?.('[data-datechip]'); if (!c || (typeof picking !== 'undefined' && picking)) return;
  e.stopPropagation();
  pickDate({ from: +c.dataset.day0 || TODAY }, n => {
    const row = [...c.closest('.x, .fx, .chips').querySelectorAll(`[data-one="${c.dataset.one}"]`)], same = n >= TODAY - 1 && row.find(b => b !== c && b.textContent.trim() === dateName(n));
    for (const b of row) b.setAttribute('aria-pressed', b === (same || c));
    c.dataset.day0 = n; c.querySelector('span').textContent = same ? 'Pick a date' : dateName(n);
    if (!same) c.scrollIntoView({ inline: 'nearest', block: 'nearest' });
  });
}, true);
