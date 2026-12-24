// Families that share four designs. Pick one for the whole family under Parts, or for a single item on its own page.
const snackHtml = (n, text, action = '') => {
  const act = action ? `<button class="go" data-close style="min-height:44px;margin:-10px 0">${action}</button>` : '';
  return [
    `<div class="note" style="position:absolute;left:50%;bottom:104px;translate:-50% 0;max-width:calc(100% - 32px);background:var(--ink);color:var(--page);border-radius:24px;padding:12px 18px;font-size:15px;font-weight:500;display:flex;align-items:center;gap:16px;width:max-content;animation:enter .3s">${text}${act}</div>`,
    `<div class="note" style="position:absolute;inset:auto 0 0;background:var(--ink);color:var(--page);padding:18px 20px 34px;font-size:16px;display:flex;align-items:center;justify-content:space-between;gap:16px;animation:rise .3s">${text}${act}</div>`,
    `<div class="note top" style="position:absolute;top:10px;left:50%;translate:-50% 0;max-width:calc(100% - 28px);width:max-content;background:#000;color:#fff;border-radius:26px;padding:14px 20px;font-size:15px;font-weight:500;display:flex;align-items:center;gap:16px;z-index:70;animation:drop .35s cubic-bezier(.2,1.2,.3,1)">${text}${act}</div>`,
    `<div class="note" style="position:absolute;inset:auto 16px 104px;background:var(--page);color:var(--ink);border:1px solid var(--ink);border-radius:var(--r-tile);padding:13px 16px;font-size:15px;display:flex;align-items:center;justify-content:space-between;gap:16px;overflow:hidden;animation:enter .3s">${text}${act}<i style="position:absolute;left:0;bottom:0;height:3px;width:60%;background:var(--hot)"></i></div>`,
  ][n - 1];
};
const words = o => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, typeof v === 'function' ? v() : v]));
const NAMES = {
  dialog: [['Card', 'Quiet card in the middle.'], ['Silk foot', 'Rises from the bottom in the opposite colour.'], ['Takeover', 'Fills the phone. Nothing else to look at.'], ['Slip', 'Small slip with stacked answers.']],
  banner: [['Line', 'Plain text between two hairlines.'], ['Silk', 'A small asking card.'], ['Soft', 'Tinted card with an icon.'], ['Strip', 'Full-width strip of colour.']],
  state: [['Words', 'Type at the foot of the page.'], ['Silk card', 'One coloured card says it.'], ['Centred', 'Icon, words, button.'], ['Poster', 'One huge sentence.']],
  snack: [['Pill', 'Floats above the bar.'], ['Bar', 'Fills the bottom edge.'], ['Island', 'Drops from the camera cut-out.'], ['Slip', 'Outlined, with the time left.']],
};
const four = (family, build) => NAMES[family].map(([name, note], i) => ({ name, note, ...build(i + 1) }));

/** {title, over, body, yes, no, danger, dye, extra, yesTo, said} */
function dialog(id, raw) {
  const make = n => { const o = words(raw);
  const yes = w => ui.btn(o.yes, { kind: 'full', wide: w, flex: !w, close: !o.yesTo, go: o.yesTo, say: o.said }), no = w => o.no ? ui.btn(o.no, { wide: w, flex: !w, close: true }) : '';
  const x = o.extra ? `<div class="mt16">${o.extra}</div>` : '';
  return [
    `<div class="card" style="width:100%;padding:24px"><h2 class="say m">${o.title}</h2><p class="p mt12">${o.body}</p>${x}<div class="fx g8 mt24">${no()}${yes()}</div></div>`,
    `<div style="position:absolute;inset:auto 8px 8px">${ui.ask(o.dye || (o.danger ? 'Rent' : 'Personal'), `<h2 class="say" style="margin-top:112px">${o.title}</h2><p class="p mt12">${o.body}</p>${x}<div class="fx g8 mt24">${yes()}${no()}</div>`)}</div>`,
    `<div style="position:absolute;inset:0;background:var(--page);padding:54px 20px 34px;display:flex;flex-direction:column"><div class="fx" style="justify-content:flex-end;margin-right:-12px">${ui.ib('close', 'Close', { close: true })}</div><h2 class="say xl grow">${o.title}</h2><p class="p mt16" style="font-size:16px">${o.body}</p>${x}<div class="col g8" style="margin-top:32px">${yes(1)}${no(1)}</div></div>`,
    `<div class="card" style="width:284px;padding:0;text-align:center"><div style="padding:24px 22px 20px"><h2 style="font-size:17px">${o.title}</h2><p class="s mt8" style="font-size:14px">${o.body}</p>${x}</div><button class="mid b" style="display:block;width:100%;min-height:52px;border-top:1px solid var(--line);${o.danger ? 'color:var(--danger)' : ''}"${to({ close: !o.yesTo, go: o.yesTo, say: o.said })}>${o.yes}</button>${o.no ? `<button class="mid" style="display:block;width:100%;min-height:52px;border-top:1px solid var(--line)" data-close>${o.no}</button>` : ''}</div>`,
  ][n - 1]; };
  define({ id, kind: 'dialog', group: raw.group, title: raw.name || raw.title, over: raw.over, follows: 'c-dialog', alts: four('dialog', n => ({ html: () => make(n) })) });
}
/** {name, over, text, detail, act, actTo, no, icon, dye} */
function banner(id, raw) {
  const make = n => { const o = words(raw);
  const act = cls => o.act ? `<button class="${cls || 'go b'}" style="min-height:44px"${to(o.actTo || { close: true })}>${o.act}</button>` : '', no = o.no ? `<button class="go soft" style="min-height:44px" data-close>${o.no}</button>` : '';
  return [
    `<div class="mt12" style="border-block:1px solid var(--line);padding:14px 0 4px"><p class="b">${o.text}</p>${o.detail ? `<p class="s mt4">${o.detail}</p>` : ''}<div class="fx g16">${act()}${no}</div></div>`,
    `<div class="mt12" style="margin-inline:-8px">${ui.ask(o.dye || 'Food', `<p class="b" style="font-size:18px;letter-spacing:-.02em;line-height:1.25;padding-top:26px;max-width:270px">${o.text}</p>${o.detail ? `<p class="s mt4">${o.detail}</p>` : ''}<div class="fx g8 mt12">${o.act ? ui.btn(o.act, { kind: 'full', small: true, ...(o.actTo || { close: true }) }) : ''}${o.no ? ui.btn(o.no, { small: true, close: true }) : ''}</div>`)}</div>`,
    `<div class="card mt12 fx g12" style="padding:14px 16px;align-items:flex-start;border-radius:20px">${ui.tile({ icon: o.icon || 'info', dye: o.dye || 'Food' })}<div class="f1"><p class="b" style="line-height:1.3">${o.text}</p>${o.detail ? `<p class="s mt4">${o.detail}</p>` : ''}<div class="fx g16" style="margin-bottom:-8px">${act()}${no}</div></div></div>`,
    `<div class="bleed mt8 fx bt g12" style="${ui.dye(o.dye || 'Food')}background:var(--dye2);color:#140a04;padding:6px 20px;min-height:56px;font-size:14px;line-height:1.25"><span class="b f1">${o.text}</span><span class="fx g12">${act('b go')}${o.no ? `<button aria-label="${o.no}" data-close style="min-width:36px;min-height:44px;display:grid;place-items:center">${icon('close', 1)}</button>` : ''}</span></div>`,
  ][n - 1]; };
  define({ id, kind: 'banner', group: raw.group, title: raw.name, over: raw.over || 'home', follows: 'c-banner', alts: four('banner', n => ({ html: () => make(n) })) });
}
const snack = (id, o) => define({ id, kind: 'snack', group: o.group, title: o.name || o.text, over: o.over || 'home', follows: 'c-snack', alts: four('snack', n => ({ html: () => snackHtml(n, o.text, o.act) })) });
/** Whole-page state: {name, title, body, icon, act, actTo, no, noTo, dye, wait, head, tab, from} */
function state(id, o) {
  const acts = w => `${o.act ? ui.btn(o.act, { kind: 'full', wide: w, ...(o.actTo || { go: 'home' }) }) : ''}${o.no ? ui.btn(o.no, { wide: w, kind: w ? 'line' : 'text', ...(o.noTo || { back: true }) }) : ''}`;
  const head = () => o.head ? ui.top(o.head, { root: !!o.tab }) : '';
  define({ id, kind: 'state', group: o.group || 'States', title: o.name || o.title, from: o.from, tab: o.tab, follows: 'c-state', alts: four('state', n => ({ cls: 'fixed', html: () => head() + [
    `<div class="grow">${o.wait ? ui.wait('') : `<div style="height:1px;background:repeating-linear-gradient(90deg,var(--faint) 0 1px,transparent 1px 4px);height:7px;margin-bottom:28px"></div>`}<h2 class="say">${o.title}</h2><p class="p mt12" style="max-width:310px">${o.body}</p><div class="fx g8 mt24" style="min-height:50px">${acts()}</div></div>`,
    `<div style="margin:auto -8px">${ui.ask(o.dye || 'Personal', `<div class="grow"><h2 class="say">${o.title}</h2><p class="p mt12">${o.body}</p><div class="fx fw g8 mt24">${acts()}</div></div>`, 'min-height:380px')}</div>`,
    `<div class="mid" style="margin:auto;display:grid;justify-items:center;max-width:290px">${o.wait ? `<div style="width:100px">${ui.wait('')}</div>` : ui.tile({ icon: o.icon || 'info', dye: o.dye || 'Personal' }, 'lg')}<h2 class="mt16">${o.title}</h2><p class="p mt8">${o.body}</p><div class="col g8 mt24">${acts()}</div></div>`,
    `<h2 class="say xl mt36" style="font-size:60px;letter-spacing:-.05em;line-height:.96">${o.title}</h2><div class="grow">${o.wait ? ui.wait('') : ''}<p class="p mt16" style="font-size:17px;color:var(--ink)">${o.body}</p><div class="col g8 mt24">${acts(1)}</div></div>`,
  ][n - 1] })) });
}
