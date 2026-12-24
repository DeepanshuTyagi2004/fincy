// The kit: registry, colours, shared pieces. Screens are built only from this (see BRIEF.md).
const LOGO_DIR = new URL('../../../../mobile/assets/merchants/logos/full/', document.currentScript.src).href;
const esc = t => String(t).replace(/[&<>"]/g, c => `&#${c.charCodeAt(0)};`);
const root = document.documentElement;
const STILL = matchMedia('(prefers-reduced-motion: reduce)').matches || new URLSearchParams(location.search).has('still');

/* ---------- registry ---------- */
const ITEMS = [], BY_ID = {};
/** kind: component | screen | sheet | dialog | banner | snack | state | os. alts: four or more {name, note, css, html(ctx), mount(el, ctx), fresh: true for the newest round}. */
function define(item) {
  if (BY_ID[item.id]) throw new Error('Defined twice: ' + item.id);
  ITEMS.push(item); BY_ID[item.id] = item;
}
const screen = (id, spec) => define({ id, kind: 'screen', ...spec });
const sheet = (id, spec) => define({ id, kind: 'sheet', over: 'home', ...spec });
const component = (id, spec) => define({ id, kind: 'component', group: 'Parts', ...spec });

/* ---------- colours ---------- */
const PAPERS = [
  { name: 'Cream', note: 'Warm laid paper, brown-black ink.', page: '#f5eedf', ink: '#1d1812' },
  { name: 'Rice', note: 'Lighter and quieter, almost no yellow.', page: '#f4f1e8', ink: '#191816' },
  { name: 'Rose', note: 'Blushed letter paper, deep maroon-black ink.', page: '#f6e9e1', ink: '#25120f' },
  { name: 'Newsprint', note: 'Greyer stock, blue-black fountain ink.', page: '#ebe6d9', ink: '#151a2b' },
];
const INKS = [
  { name: 'Pure black', note: 'The first prototype. Turns pixels off on OLED.', page: '#000000', ink: '#ffffff' },
  { name: 'Soot', note: 'Warm black with cream text, the paper theme at night.', page: '#12100d', ink: '#f5ecda' },
  { name: 'Midnight ink', note: 'Blue-black with cool white text.', page: '#0b0e17', ink: '#eef0f7' },
  { name: 'Plum', note: 'Black with a drop of wine, soft ivory text.', page: '#150c12', ink: '#f8ebe6' },
];
const pig = (Food, Groceries, Transport, Shopping, Bills, Rent, Health, Entertainment, Subscriptions, Personal, hot) => ({ Food, Groceries, Transport, Shopping, Bills, Rent, Health, Entertainment, Subscriptions, Personal, Linked: Subscriptions, Balance: Shopping, hot });
const PIGMENTS = [
  { name: 'Ember', note: 'Fire to cobalt. The one you have seen.', set: pig(['#c92a06', '#ff9a5c'], ['#b84300', '#ffb02e'], ['#1f3dff', '#8fb4ff'], ['#c70f49', '#ff8fb0'], ['#8a5a00', '#ffd45e'], ['#8c1420', '#f0606a'], ['#b0144f', '#ffa1a1'], ['#8e14bb', '#f29bff'], ['#5b21e6', '#b79bff'], ['#3d3bd1', '#c7a6ff'], '#ff7a2f') },
  { name: 'Fresco', note: 'Earth pigments: ochre, brick, indigo, mulberry.', set: pig(['#a33f1f', '#e39a72'], ['#87600f', '#e2b65a'], ['#2f4a86', '#93acdc'], ['#93294a', '#dd8fa4'], ['#70601a', '#d3c06c'], ['#6e2222', '#cf7d70'], ['#9c3b4c', '#e8a3a0'], ['#6b3579', '#c69bd0'], ['#4a3f8c', '#a9a0dc'], ['#4d4a63', '#b3aec9'], '#d9793f') },
  { name: 'Orchid', note: 'Pinks, violets and one warm gold.', set: pig(['#b3123f', '#ff8b9e'], ['#94600a', '#f7c667'], ['#4038cc', '#a5a2ff'], ['#a80f73', '#ff8fd2'], ['#8a4a12', '#f3b184'], ['#6d1238', '#d9678f'], ['#c02455', '#ffb0bd'], ['#7a18a8', '#dc97ff'], ['#5426b8', '#bda0ff'], ['#7a3b86', '#e3b4ea'], '#ff7fa6') },
  { name: 'Citrus', note: 'Bright and sporty: orange, lemon, olive, blue.', set: pig(['#c43c00', '#ff8a3d'], ['#5f6b00', '#d3e04a'], ['#0a48d6', '#7fb0ff'], ['#cf1b3f', '#ff8488'], ['#7d6200', '#ffe14d'], ['#7a2a00', '#e88f55'], ['#b8285e', '#ffa3bf'], ['#7431c4', '#cda0ff'], ['#3a35c9', '#a9adff'], ['#6b4a2b', '#d9b48e'], '#ffc22e') },
];
// Silk on screens that are not about spending. The last option gives them category colours.
const PLAINS = [
  { name: 'Brass', note: 'Warm metal. Colour is left for spending.', set: ['#7a5a2c', '#d9bd8c'] }, { name: 'Smoke', note: 'Grey silk, the quietest one.', set: ['#5c5750', '#c9c3b8'] },
  { name: 'Clay', note: 'One earthy red for the whole app.', set: ['#8f3d22', '#e0a083'] }, { name: 'Many', note: 'Each screen takes a colour of its own.', set: null },
];
const NUMBERS = [
  { name: 'Light', note: 'Thin and tight. Calm at any size.', w: 300, t: '-.05em', h: 500 }, { name: 'Hairline', note: 'Thinner still, more air.', w: 200, t: '-.045em', h: 400 },
  { name: 'Regular', note: 'Steadier, easier at a glance.', w: 400, t: '-.05em', h: 500 }, { name: 'Bold', note: 'Loud and compact.', w: 650, t: '-.05em', h: 650 },
];
const CORNERS = [
  { name: 'Round', note: 'Pills and generous cards.', card: '28px', ctl: '24px', tile: '12px' }, { name: 'Soft', note: 'Gently eased, a little more formal.', card: '16px', ctl: '14px', tile: '10px' },
  { name: 'Cut', note: 'Square, like a printed ledger.', card: '0px', ctl: '0px', tile: '0px' }, { name: 'Stamp', note: 'Tight corners on small parts, big cards.', card: '20px', ctl: '6px', tile: '6px' },
];

/* ---------- choices ---------- */
const CHOICES = {}; // id: 1 to 4, or the key of a mix. Filled by the studio.
function pickOf(id) {
  const mine = CHOICES[id];
  if (mine && (typeof mine === 'number' || mixBy(mine))) return mine;
  const follows = BY_ID[id]?.follows;
  return follows ? pickOf(follows) : BY_ID[id]?.kind === 'component' ? 1 : CHOICES.direction || 1;
}
const isPaper = () => root.dataset.theme === 'paper';
let dyes = PIGMENTS[0].set, plain = PLAINS[0].set;
/** The two colours of a category. '~Food', Linked and Balance are not spending, so they take the plain silk. */
const dyeOf = c => { c = String(c || '').split(':')[0]; const key = c.replace('~', ''); return plain && (key !== c || key === 'Linked' || key === 'Balance') ? plain : dyes[key]; };
function applyLook(override = {}) {
  const of = id => override[id] || pickOf(id);
  for (const it of ITEMS) if (it.kind === 'component') root.setAttribute('data-' + it.id, of(it.id));
  const paper = valueBy('c-paper', of('c-paper')), ink = valueBy('c-ink', of('c-ink')), n = valueBy('c-numbers', of('c-numbers')), r = valueBy('c-corners', of('c-corners'));
  const [mine, other] = isPaper() ? [paper, ink] : [ink, paper];
  dyes = valueBy('c-pigment', of('c-pigment')).set; plain = valueBy('c-plain', of('c-plain')).set; mixCss();
  const set = { '--page': mine.page, '--ink': mine.ink, '--sheet-page': other.page, '--sheet-ink': other.ink, '--sheet-danger': isPaper() ? '#ff6a5c' : '#b3261e', '--hot': dyes.hot, '--num-w': n.w, '--num-t': n.t, '--head-w': n.h, '--r-card': r.card, '--r-ctl': r.ctl, '--r-tile': r.tile };
  for (const k in set) root.style.setProperty(k, set[k]);
}

/* ---------- icons ---------- */
const PATHS = {
  calc: 'M6 3.500h12v17H6zM9 7.500h6M9.500 12h.01M12 12h.01M14.500 12h.01M9.500 16h.01M12 16h.01M14.500 16h.01',
  home: 'M4 11l8-7 8 7v8a1 1 0 0 1-1 1h-4v-6H9v6H5a1 1 0 0 1-1-1z', chart: 'M5 20V10M12 20V4M19 20v-7', target: 'M12 3a9 9 0 1 0 9 9M12 8a4 4 0 1 0 4 4M12 12l8-8', users: 'M9 11a3.500 3.500 0 1 0 0-7 3.500 3.500 0 0 0 0 7zM3 20c0-3.500 2.500-6 6-6s6 2.500 6 6M16 4.500a3.500 3.500 0 0 1 0 6M18 14.500c2 .8 3 2.800 3 5.500',
  plus: 'M12 5v14M5 12h14', search: 'M11 4.500a6.500 6.500 0 1 0 0 13 6.500 6.500 0 0 0 0-13zM16 16l4 4', bell: 'M6 10a6 6 0 0 1 12 0c0 5 2 6 2 6H4s2-1 2-6zM10 19.500a2.200 2.200 0 0 0 4 0', calendar: 'M6.500 5.500h11A2.500 2.500 0 0 1 20 8v9.500a2.500 2.500 0 0 1-2.500 2.500h-11A2.500 2.500 0 0 1 4 17.500V8a2.500 2.500 0 0 1 2.500-2.500zM4 10h16M8.500 3.500v4M15.500 3.500v4',
  back: 'M15 5l-7 7 7 7', close: 'M6 6l12 12M18 6L6 18', next: 'M9 5l7 7-7 7', down: 'M5 9l7 7 7-7', up: 'M5 15l7-7 7 7', more: 'M5 12h.01M12 12h.01M19 12h.01', check: 'M5 12.500l4.500 4.500L19 7.500', split: 'M6 4v4c0 5 6 4 6 9v3M18 4v4c0 5-6 4-6 9M3.500 6.500L6 4l2.500 2.500M15.500 6.500L18 4l2.500 2.500', link: 'M10 14a4 4 0 0 0 5.700 0l3-3A4 4 0 0 0 13 5.300l-1 1M14 10a4 4 0 0 0-5.700 0l-3 3A4 4 0 0 0 11 18.700l1-1', swap: 'M7 4v16M3.500 7.500L7 4l3.500 3.500M17 20V4M13.500 16.500L17 20l3.500-3.500',
  edit: 'M4 20l1-4L16.500 4.500a2 2 0 0 1 3 3L8 19z', trash: 'M5 7h14M10 7V4.500h4V7M7 7l1 13h8l1-13', share: 'M12 15V4M8 7.500L12 4l4 3.500M5 12v8h14v-8', copy: 'M9 9h11v11H9zM5 15H4V4h11v1', lock: 'M6 11h12v9H6zM8.500 11V8a3.500 3.500 0 0 1 7 0v3', face: 'M4 8V5.500A1.500 1.500 0 0 1 5.500 4H8M16 4h2.500A1.500 1.500 0 0 1 20 5.500V8M20 16v2.500a1.500 1.500 0 0 1-1.500 1.500H16M8 20H5.500A1.500 1.500 0 0 1 4 18.500V16M9 9v1.500M15 9v1.500M9 15c1.800 1.500 4.200 1.500 6 0', finger: 'M7 18c-1-2-1-4-1-6a6 6 0 0 1 12 0c0 3 0 5-1 8M12 12c0 4 0 6-1.500 9M9 12a3 3 0 0 1 6 0c0 3.500 0 6-1 9',
  mail: 'M4 6h16v12H4zM4 7l8 6 8-6', message: 'M4 5h16v11H9l-5 4z', phone: 'M8 3h8a1 1 0 0 1 1 1v16a1 1 0 0 1-1 1H8a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1zM11 18h2', camera: 'M4 8h3.500L9 5.500h6L16.500 8H20v11H4zM12 10a3.500 3.500 0 1 0 0 7 3.500 3.500 0 0 0 0-7z', image: 'M4 5h16v14H4zM4 16l5-5 4 4 2.500-2.500L20 17M15.500 9h.01', wallet: 'M4 7h14a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2zM4 7a2 2 0 0 1 2-2.500h10V7M16 13.500h.01', card: 'M3 6h18v12H3zM3 10h18M7 14.500h4', bank: 'M4 9.500L12 4l8 5.500zM6 10v7M10 10v7M14 10v7M18 10v7M4 20h16',
  gear: 'M12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM12 3v3M12 18v3M3 12h3M18 12h3M5.600 5.600l2.100 2.100M16.300 16.300l2.100 2.100M5.600 18.400l2.100-2.100M16.300 7.700l2.100-2.100', help: 'M12 3.500a8.500 8.500 0 1 0 0 17 8.500 8.500 0 0 0 0-17zM9.800 9.500a2.300 2.300 0 1 1 3.200 2.100c-.7.4-1 .9-1 1.700M12 16.500h.01', info: 'M12 3.500a8.500 8.500 0 1 0 0 17 8.500 8.500 0 0 0 0-17zM12 11v5.500M12 7.800h.01', warn: 'M12 4l9 16H3zM12 10v4.500M12 17.300h.01', star: 'M12 4l2.400 5.200 5.600.7-4.100 3.900 1 5.700-4.900-2.800-4.900 2.800 1-5.700L4 9.900l5.600-.7z', gift: 'M4 9h16v4H4zM5.500 13v7h13v-7M12 9v11M12 9c-5 0-5-5-2.500-5S12 9 12 9s0-5 2.500-5S17 9 12 9z', flag: 'M6 21V4M6 5h12l-2.500 4L18 13H6',
  eye: 'M3 12c2.500-4.500 5.500-6.500 9-6.500s6.500 2 9 6.500c-2.500 4.500-5.500 6.500-9 6.500S5.500 16.500 3 12zM12 9.500a2.500 2.500 0 1 0 0 5 2.500 2.500 0 0 0 0-5z', eyeoff: 'M4 4l16 16M9.500 6A9 9 0 0 1 12 5.500c3.500 0 6.500 2 9 6.500a16 16 0 0 1-2.800 3.700M6 8c-1.100 1-2.100 2.400-3 4 2.500 4.500 5.500 6.500 9 6.500 1.300 0 2.500-.3 3.700-.8', filter: 'M4 7h16M7 12h10M10 17h4', download: 'M12 4v11M8 11.500l4 3.500 4-3.500M5 20h14', upload: 'M12 15V4M8 7.500L12 4l4 3.500M5 20h14', globe: 'M12 3.500a8.500 8.500 0 1 0 0 17 8.500 8.500 0 0 0 0-17zM3.500 12h17M12 3.500c3 2.500 3 14.500 0 17M12 3.500c-3 2.500-3 14.500 0 17', moon: 'M19 14.500A8 8 0 0 1 9.500 5 8 8 0 1 0 19 14.500z', sun: 'M12 8a4 4 0 1 0 0 8 4 4 0 0 0 0-8zM12 2.500v2M12 19.500v2M2.500 12h2M19.500 12h2M5.300 5.300l1.400 1.400M17.300 17.300l1.400 1.400M5.300 18.700l1.400-1.400M17.300 6.700l1.400-1.400', out: 'M10 4H5v16h5M14 8l4 4-4 4M18 12H9', order: 'M8 5v14M5 16l3 3 3-3M16 19V5M13 8l3-3 3 3', grip: 'M5 9h14M5 15h14',
  food: 'M7 4v6a2 2 0 0 0 2 2v8M5 4v5M9 4v5M17 20v-7h-2.500c0-5 1-8 2.500-9z', cart: 'M3.500 5H6l2 10h9.500l2-7H7M9 19.500h.01M16.500 19.500h.01', car: 'M4 16v-3.500L6 7.500h12l2 5V16zM4 12.500h16M7 16v2.500M17 16v2.500M7.500 14.300h.01M16.500 14.300h.01', bag: 'M5.500 8h13l1 12h-15zM9 10.500V7a3 3 0 0 1 6 0v3.500', bolt: 'M13 3L5.500 13.500H12L11 21l7.500-10.500H12z', key: 'M8 11a4 4 0 1 0 0 8 4 4 0 0 0 0-8zM11 12.500L20 4M16.500 7.500l2.500 2.500', heart: 'M12 20C5 15 3.500 11.500 3.500 9A4.300 4.300 0 0 1 12 7.500 4.300 4.300 0 0 1 20.500 9c0 2.500-1.500 6-8.500 11z', ticket: 'M4 7h16v3.500a1.500 1.500 0 0 0 0 3V17H4v-3.500a1.500 1.500 0 0 0 0-3zM14 7v2M14 11v2M14 15v2', repeat: 'M5 11V9.500A2.500 2.500 0 0 1 7.500 7H19M16 4l3 3-3 3M19 13v1.500a2.500 2.500 0 0 1-2.500 2.500H5M8 20l-3-3 3-3', person: 'M12 4a4 4 0 1 0 0 8 4 4 0 0 0 0-8zM5 20.500c0-4 3-6.500 7-6.500s7 2.500 7 6.500', income: 'M12 4v13M7 12.500l5 4.500 5-4.500M5 20h14',
  scan: 'M4 8V4h4M16 4h4v4M20 16v4h-4M8 20H4v-4M4 12h16', flash: 'M13 3L6 13h5l-1 8 8-11h-5.500z', clock: 'M12 3.500a8.500 8.500 0 1 0 0 17 8.500 8.500 0 0 0 0-17zM12 7.500V12l3 2', note: 'M5 4h14v16H5zM8.500 9h7M8.500 13h7M8.500 17h4', refresh: 'M19 12a7 7 0 1 1-2-5M19 4v4h-4', offline: 'M4 4l16 16M8.500 15.500a5 5 0 0 1 7 0M5.500 12.300a9 9 0 0 1 3.800-2.300M14 9.800a9 9 0 0 1 4.500 2.500M12 19h.01', backspace: 'M9 6h11v12H9l-5-6zM12.500 10l4 4M16.500 10l-4 4', file: 'M6 3h8l4 4v14H6zM14 3v4h4', send: 'M20 4L4 11l6 3 3 6zM10 14L20 4', tag: 'M4 4h8l8 8-8 8-8-8zM8 8h.01', palette: 'M12 3.500a8.500 8.500 0 1 0 0 17c2 0 2-1.500 1.300-2.500-.8-1.200 0-2.500 1.700-2.500h2.500c1.800 0 3-1.300 3-3.300 0-5-4-8.700-8.500-8.700zM7.500 12h.01M9.500 8h.01M14.500 8h.01', shield: 'M12 3l8 3v6c0 5-3.500 7.500-8 9-4.500-1.500-8-4-8-9V6z',
};
for (const k in PATHS) PATHS[k] = PATHS[k].replace(/(\.\d)00/g, '$1');
const icon = (name, small) => { if (!PATHS[name]) console.error('No icon: ' + name); return `<svg class="i${small ? ' s' : ''}" viewBox="0 0 24 24" aria-hidden="true"><path d="${PATHS[name] || ''}"/></svg>`; };

/* ---------- money ---------- */
const STATE = { hide: false };
function money(paise, { exact = false } = {}) {
  if (STATE.hide) return '₹••••';
  const a = Math.abs(paise), part = String(a % 100).padStart(2, '0');
  return '₹' + Math.floor(a / 100).toLocaleString('en-IN') + (exact ? `<small>.${part}</small>` : a % 100 ? '.' + part : '');
}
/** For chart labels: ₹940, ₹8.2k, ₹1.4L. */
const shortMoney = p => { const r = Math.round(p / 100), cut = n => String(Math.round(n * 10) / 10); return STATE.hide ? '₹••' : '₹' + (r >= 99950 ? cut(r / 1e5) + 'L' : r >= 1000 ? cut(r / 1000) + 'k' : r); };
const signed = p => (p.kind === 'received' ? '+' : '−') + money(p.amount);

/* ---------- pieces. Every one returns an HTML string ---------- */
/** Link attributes: { go, open, back, close, say, act }. */
const to = (o = {}) => (o.go ? ` data-go="${o.go}"` : '') + (o.open ? ` data-open="${o.open}"` : '') + (o.back ? ' data-back' : '') + (o.close ? ' data-close' : '') + (o.say ? ` data-say="${esc(o.say)}"` : '') + (o.act ? ` data-act="${o.act}"` : '');
/** CSS variables for a category colour: --dye reads on the page, --dye1 is deep, --dye2 is bright. */
const dye = c => { const [a, b] = dyeOf(c) || [isPaper() ? '#555' : '#bbb', '#bbb']; return `--dye:${isPaper() ? a : b};--dye1:${a};--dye2:${b};--dye-ink:${isPaper() ? '#fff' : '#140a04'};`; };
const ui = {
  icon, money, signed, dye, to,
  /** Big money. size: n74 n60 n44 n32 n24. */
  num: (paise, size = 'n60', { exact = false, sign = '' } = {}) => `<span class="num ${size}">${sign}${money(paise, { exact })}</span>`,
  /** kind: full (one per view) | line | text | bad. */
  btn: (label, o = {}) => `<button class="btn ${o.kind || 'line'} ${o.wide ? 'w' : ''} ${o.flex ? 'f' : ''} ${o.small ? 'sm' : ''} ${o.cls || ''}"${to(o)}${o.off ? ' disabled' : ''}>${o.icon ? icon(o.icon, 1) : ''}${label}</button>`,
  ib: (name, label, o = {}) => `<button class="ib ${o.cls || ''}" aria-label="${label}"${to(o)}>${icon(name)}${o.badge ? `<span class="bg">${o.badge}</span>` : ''}</button>`,
  toggle: (on, label, o = {}) => `<button class="tg" role="switch" aria-checked="${!!on}" aria-label="${label}"${to(o)}><i></i><b>Off</b><b>On</b></button>`,
  check: (on, label, o = {}) => `<button class="ck" role="${o.radio ? 'radio' : 'checkbox'}" aria-checked="${!!on}" aria-label="${label}"${o.radio ? ` data-radio="${o.radio}"` : ''}>${icon('check')}</button>`,
  /** items: strings, or {label, show: 'panel-name'} to switch [data-panel]. */
  seg: (items, on = 0, o = {}) => `<div class="${o.tabs ? 'tabs' : 'seg'} ${o.wide ? 'w' : ''}" role="group">${items.map((x, i) => `<button aria-pressed="${i === on}"${x.show ? ` data-show="${x.show}"` : ''}${to(x)}>${x.label || x}</button>`).join('')}</div>`,
  tabs: (items, on = 0) => ui.seg(items, on, { tabs: true }),
  /** One panel of a seg or tabs. Only the first is visible at the start. */
  panel: (name, html, on = false) => `<div data-panel="${name}"${on ? '' : ' hidden'}>${html}</div>`,
  chip: (label, o = {}) => `<button class="chip" aria-pressed="${!!o.on}"${o.dye ? ` style="${dye(o.dye)}"` : ''}${o.one ? ` data-one="${o.one}"` : ''}${to(o)}><em></em>${o.icon ? icon(o.icon, 1) : ''}${label}</button>`,
  chips: inner => `<div class="chips">${Array.isArray(inner) ? inner.join('') : inner}</div>`,
  field: (label, o = {}) => `<label class="fd"><span>${label}</span><input type="${o.type || 'text'}" value="${esc(o.value || '')}" placeholder="${esc(o.hint || '')}" ${o.mode ? `inputmode="${o.mode}"` : ''}></label>${o.error ? `<p class="err mt8">${o.error}</p>` : ''}`,
  find: hint => `<label class="find">${icon('search')}<input type="search" placeholder="${hint}" aria-label="${hint}"></label>`,
  /** Payment, person or category tile. */
  tile: (p, cls = '') => p.logo ? `<span class="tile ${cls} ${p.logo.endsWith('.svg') ? 'fit' : ''}"><img src="${LOGO_DIR}${p.logo}" alt=""></span>` : p.icon ? `<span class="tile ${cls} ${p.dye ? 'dyed' : ''}"${p.dye ? ` style="${dye(p.dye)}"` : ''}>${icon(p.icon)}</span>` : `<span class="tile ${cls}" aria-hidden="true">${esc(p.name[0])}</span>`,
  cat: (category, cls = '') => ui.tile({ icon: CATEGORY_ICONS[category] || 'tag', dye: category }, cls),
  face: (who, cls = '') => ui.tile({ name: (PEOPLE[who] || { name: who }).name }, 'face ' + cls),
  faces: ids => `<span class="faces">${ids.map(id => ui.face(id)).join('')}</span>`,
  /** Generic row: tile (html), title, sub, end, endSub, chevron, plus link attributes. */
  row: o => `<${o.still ? 'div' : 'button'} class="row"${to(o)}>${o.tile || ''}<span class="mm"><b>${o.title}</b>${o.sub ? `<small>${o.sub}</small>` : ''}</span>${o.end != null ? `<strong>${o.end}${o.endSub ? `<small>${o.endSub}</small>` : ''}</strong>` : ''}${o.after || ''}${o.chevron ? icon('next', 1) : ''}</${o.still ? 'div' : 'button'}>`,
  /** The row of one payment of PAYMENTS. */
  pay: p => ui.row({ tile: ui.tile(p), title: esc(p.name), sub: `${p.category || 'Not sorted yet'} · ${p.time}`, end: signed(p), go: p.kind === 'received' ? 'txn-received' : p.category ? 'txn' : 'txn-unsorted' }),
  /** Label left, value right. */
  fact: (label, value, o = {}) => `<${o.go || o.open || o.say ? 'button' : 'div'} class="fx bt g16" style="width:100%;min-height:54px;border-top:1px solid var(--line)"${to(o)}><span class="soft">${label}</span><span class="b end">${value}</span></${o.go || o.open || o.say ? 'button' : 'div'}>`,
  sec: (title, end = '') => `<div class="sec"><h2>${title}</h2>${typeof end === 'string' ? (end ? `<span>${end}</span>` : '') : `<button class="go"${to(end)}>${end.label}</button>`}</div>`,
  /** Page top. root: true for the four tabs (no back arrow). actions: html of ui.ib. */
  top: (title, o = {}) => `<header class="top ${o.root ? 'rt' : ''}">${o.root ? '' : `<button class="ib bk" aria-label="Back" data-back><span class="lf">${icon('back')}</span><span class="up">${icon('close')}</span></button>`}<h1>${title}</h1><div class="ac">${o.actions || ''}</div></header>`,
  /** value 0 to 1. */
  meter: (value, category) => `<span class="mt" role="img" aria-label="${Math.round(value * 100)} percent" style="--v:${Math.min(1, value)};${category ? dye(category) : ''}"><i></i></span>`,
  /** Digits. With ui.amount() on the same view it is also a calculator, if the owner picked that number pad. open: show the signs at once. */
  keypad: (o = {}) => `<div class="kpw${o.open ? ' open' : ''}"><div class="kp">${['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', 'x'].map(k => `<button data-key="${k}"${k === 'x' ? ' aria-label="Delete"' : ''}>${k === 'x' ? icon('backspace') : k}</button>`).join('')}</div><button class="cal" data-calc aria-label="Calculator" aria-expanded="${!!o.open}">${icon('calc')}</button><div class="ops">${[['÷', 'Divide'], ['×', 'Multiply'], ['−', 'Subtract'], ['+', 'Add']].map(([k, n], i) => `<button data-key="${k}" style="--i:${i}" aria-label="${n}">${k}</button>`).join('')}</div></div>`,
  /** Amount typed on ui.keypad(). Put one on the same view. */
  amount: (rupees = '0', size = 'n74', tape = '') => `<span class="amw"><span class="tape tn" aria-live="polite">${tape}</span><span class="num ${size}" data-amount>₹${rupees}</span></span>`,
  steps: (n, of) => `<div class="steps" aria-label="Step ${n} of ${of}">${Array.from({ length: of }, (_, i) => `<i class="${i < n ? 'on' : ''}"></i>`).join('')}<span>${n}<u> of ${of}</u></span></div>`,
  hint: t => `<span class="hint">${t}</span>`,
  /** values: [{label, value, dye}]. */
  bars: (values, on = values.length - 1, o = {}) => { const top = Math.max(...values.map(v => v.value)) || 1, line = smoothLine(values.map((v, i) => [(i + .5) / values.length * 100, 100 - v.value / top * 100])), last = (values.length - .5) / values.length * 100;
    return `<div class="bars" style="height:${o.h || 120}px;${values[0].dye ? dye(values[0].dye) : ''}"><svg viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true"><path class="ar" d="${line}L${last} 100L${100 - last} 100Z"/><path class="ln" d="${line}"/></svg>${values.map((v, i) => `<button aria-pressed="${i === on}" data-one="bars" style="--v:${v.value / top};${v.dye ? dye(v.dye) : ''}" aria-label="${v.label}, ${money(v.value)}"><i><canvas data-silk="${v.dye || '~Food'}" data-ground="none"></canvas><b>${shortMoney(v.value)}</b></i>${v.label}</button>`).join('')}</div>`; },
  /** December grid. o.open is the sheet a day opens. */
  month: (o = {}) => { const top = Math.max(...Array.from({ length: TODAY }, (_, i) => dayTotal(i + 1))); return `<div class="month">${DAY_NAMES.map(w => `<span>${w}</span>`).join('')}${'<b></b>'.repeat(FIRST_WEEKDAY)}${Array.from({ length: DAYS }, (_, i) => { const d = i + 1, t = dayTotal(d), big = spentRows.filter(p => p.day === d).sort((a, b) => b.amount - a.amount)[0]; return `<button ${d > TODAY && !o.future ? 'disabled' : ''} class="${d === TODAY ? 'now' : ''}" ${o.pick === d ? 'aria-pressed="true"' : ''} style="--v:${Math.sqrt(t / top)};${big?.category ? dye(big.category) : ''}"${to(o)}>${d}${t && !o.plain ? `<small>${STATE.hide ? '••' : t >= 1e5 ? (t / 1e5).toFixed(1).replace('.0', '') + 'k' : Math.round(t / 100)}</small><i></i>` : ''}</button>`; }).join('')}</div>`; },
  /** The inverted card that asks. category sets the silk. */
  ask: (category, inner, style = '') => `<article class="ask" style="${dye(category)}${style}"><canvas data-silk="${category}"></canvas>${inner}</article>`,
  /** Bare silk that fills its parent. ground: 'page' fades into the page, 'none' covers all. */
  silk: (category, ground = 'none') => `<canvas class="silk" data-silk="${category}" data-ground="${ground}"></canvas>`,
  /** The month wave. id only if you drive it from mount(). */
  wave: (o = {}) => `<canvas data-wave="${o.mode || 'spent'}" style="width:calc(100% + 40px);margin:0 -20px;height:${o.h || 132}px;touch-action:pan-y"></canvas>`,
  wait: text => `<div class="wait" role="status"><div class="wv">${Array.from({ length: 22 }, (_, i) => `<i style="animation-delay:${-(i * 37 % 13) / 10}s"></i>`).join('')}</div><div class="sk"><i></i><i></i><i></i></div><div class="sb"><canvas data-silk="~Subscriptions" data-ground="none"></canvas></div><p class="p">${text}</p></div>`,
  badge: n => `<span class="bg">${n}</span>`,
  swipeRow: (row, acts) => `<div class="swipe" style="--n:${acts.length}"><div class="acts">${acts.map(a => `<button${to(a)}>${icon(a.icon)}${a.label}</button>`).join('')}</div>${row}</div>`,
  /** Bottom bar that stays put. Leave 110px of space under the content. */
  foot: inner => `<div class="foot">${inner}</div>`,
};

/* ---------- silk: one GL context per page, copied to every canvas ---------- */
const Silk = (() => {
  const src = document.createElement('canvas'), gl = src.getContext('webgl', { antialias: false, preserveDrawingBuffer: true });
  const rgb = hex => [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16) / 255);
  if (!gl) return { run() {}, soon() {} };
  const prog = gl.createProgram();
  for (const [type, code] of [[gl.VERTEX_SHADER, 'attribute vec2 p; void main(){ gl_Position = vec4(p, 0., 1.); }'], [gl.FRAGMENT_SHADER, `precision highp float;
    uniform vec2 size; uniform float t, dark, open, flow, h[8]; uniform vec3 deep, warm, ground;
    float grain(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
    float shape(float x){ // the spending curve, drifting a little
      x = clamp(x + .012 * sin(t * .3 + x * 6.), 0., 1.) * 7.; float v = 0., w = 0.;
      for (int i = 0; i < 8; i++) { float d = x - float(i), k = exp(-d * d * 1.1); v += h[i] * k; w += k; } return v / w; }
    vec3 flowing(vec2 uv){ // four ways for cloth to follow that curve. Very quiet: a tint in the card, gone before the words
      float x = uv.x, y = uv.y, c = shape(x) - .5, s = t * .6, a = 0., tone = .5;
      if (flow < 1.5) { // ribbon
        float d = (y - .75 - .15 * c - .02 * sin(x * 4. + s * .5)) / (.15 + .04 * sin(x * 3. - s * .3 + 1.));
        tone = .5 + .45 * sin(d * 1.6 + x * 4.5 - s * .4 + c * 2.); a = smoothstep(1.1, .1, abs(d)) * (.8 + .2 * sin(d * 2.4 - x * 3. + s * .3));
      } else if (flow < 2.5) { // drape
        float f = .5 + .5 * sin(x * 13. + .8 * sin(y * 2.6 + s * .35 + x * 2.) + c * 2.), g = .5 + .5 * sin(x * 5. - s * .25);
        tone = .2 + .4 * f + .3 * g; a = smoothstep(.5 - .2 * c, 1.02 - .2 * c, y) * (.62 + .38 * f);
      } else if (flow < 3.5) { // veils
        for (float i = 0.; i < 3.; i++) {
          float d = .92 - i * .1 + (.2 - i * .05) * c + .022 * sin(x * (3. + i) + s * (.3 + i * .1) + i * 2.) - y, body = smoothstep(-.012, .03, d) * exp(-max(d, 0.) * 7.);
          a += body * .5; tone += body * (i - 1.) * .4; }
      } else { // strands
        for (float i = 0.; i < 9.; i++) {
          float k = i / 8. - .5, d = y - .76 - .16 * c - k * mix(.12, .27, .5 + .5 * sin(x * 2.6 + s * .22 + 1.2)) - .01 * sin(x * 6. + s * .5 + i * .7);
          a += exp(-d * d * 9000.) * (.5 + .2 * sin(i * 1.7 + x * 3. - s * .4)) + exp(-d * d * 700.) * .1; }
        tone = .5 + .4 * sin(x * 3. + y * 5. + s * .2); }
      a = clamp(a, 0., 1.) * mix(.35, 1., smoothstep(0., .7, x)) * smoothstep(.44, .64, y) * mix(.34, .36, dark);
      return mix(ground, mix(deep, warm, clamp(tone, 0., 1.)), a); }
    void main(){
      if (flow > .5) { gl_FragColor = vec4(flowing(gl_FragCoord.xy / size) + (grain(gl_FragCoord.xy) - .5) * .014, 1.); return; }
      vec2 uv = gl_FragCoord.xy / size, p = uv * vec2(size.x / size.y, 1.) * mix(1.9, 1.3, open);
      for (float i = 1.; i < 5.; i++) { p.x += .55 / i * sin(i * 1.7 * p.y + t * .32 + i * 1.3); p.y += .45 / i * cos(i * 1.4 * p.x + t * .24 + i * .7); }
      float fold = pow(.5 + .5 * sin(p.x * 2.1 + p.y * 1.6), 1.7), turn = .5 + .5 * sin(p.x * 1.3 - p.y * 1.1 + 1.);
      float where = smoothstep(.5, .92, uv.y + uv.x * .22 - .06) * mix(smoothstep(-.25, .6, uv.x), smoothstep(.1, .85, uv.x), dark);
      vec3 cloth = mix(deep, warm, turn) + pow(fold, 5.) * vec3(.2, .15, .16);
      vec3 v = mix(mix(ground, cloth, clamp(where * (.55 + fold * .9), 0., 1.)), mix(deep, warm, clamp(turn * .75 + fold * .5, 0., 1.)) + pow(fold, 5.) * .16, open);
      gl_FragColor = vec4(v + (grain(gl_FragCoord.xy) - .5) * .03, 1.);
    }`]]) {
    const part = gl.createShader(type); gl.shaderSource(part, code); gl.compileShader(part); gl.attachShader(prog, part);
  }
  gl.linkProgram(prog); gl.useProgram(prog);
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
  gl.enableVertexAttribArray(0); gl.bindAttribLocation(prog, 0, 'p'); gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
  const at = Object.fromEntries(['size', 't', 'dark', 'open', 'flow', 'h', 'deep', 'warm', 'ground'].map(n => [n, gl.getUniformLocation(prog, n)]));
  const paint = (c, time) => {
    const w = Math.round(c.clientWidth * 1.25), h = Math.round(c.clientHeight * 1.25);
    if (!w || !h) return;
    if (src.width !== w || src.height !== h) { src.width = w; src.height = h; }
    if (c.width !== w || c.height !== h) { c.width = w; c.height = h; }
    gl.viewport(0, 0, w, h);
    const css = getComputedStyle(c), style = c.parentElement.classList.contains('ask') ? askSilk(c) : '';
    let [a, b] = (dyeOf(c.dataset.silk) || dyes.Food).map(rgb);
    const open = c.dataset.ground === 'none' || style === '2' || style === '4';
    const under = rgb(toHex(css.getPropertyValue(c.dataset.ground === 'page' ? '--page' : '--ink')));
    if (style === '2') { a = b; b = b.map(v => v + (1 - v) * .55); } // all bright, so dark words stay readable
    gl.uniform2f(at.size, w, h); gl.uniform1f(at.t, 14 + time / 1000); gl.uniform1f(at.open, open ? 1 : 0);
    const flow = style === '9' ? askLook(c.dataset.silk) : style > 4 ? style - 4 : 0; gl.uniform1f(at.flow, flow); if (flow) gl.uniform1fv(at.h, askShape(c.dataset.silk.split(':').pop()));
    gl.uniform1f(at.dark, under[0] + under[1] + under[2] < 1.2 ? 1 : 0);
    gl.uniform3f(at.deep, ...a); gl.uniform3f(at.warm, ...b); gl.uniform3f(at.ground, ...under);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
    c.getContext('2d').drawImage(src, 0, 0);
  };
  const toHex = v => { v = v.trim(); return /^#[0-9a-f]{6}$/i.test(v) ? v : '#888888'; };
  const all = time => { for (const c of document.querySelectorAll('canvas[data-silk]')) paint(c, time); };
  let last = 0;
  const loop = now => { if (now - last > 32) { last = now; all(now); } requestAnimationFrame(loop); };
  return { run() { STILL ? all(0) : requestAnimationFrame(loop); }, soon() { requestAnimationFrame(() => all(STILL ? 0 : performance.now())); } };
})();
