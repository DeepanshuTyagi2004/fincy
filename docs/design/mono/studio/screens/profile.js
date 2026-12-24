// Profile and settings.
const profileG = { group: 'Profile and settings' };
const profileScreen = (id, title, alts, from = 'settings') => screen(id, { title, ...profileG, from, alts });
const PROFILE_SAVED = RECEIVED - SPENT;
const PROFILE_KEPT = Math.round(PROFILE_SAVED / RECEIVED * 100);
const PROFILE_MARKS = [['30 days tracked', 1], ['90 days tracked', 1], ['100 payments', 1], ['First rule', 1], ['500 payments', 0], ['Invite 3 friends', 0]];
const PROFILE_DONE = PROFILE_MARKS.filter(m => m[1]).length;
const PROFILE_BAL = BANKS.reduce((t, b) => t + (b.balance || 0), 0);

/* ---------- shared bits ---------- */
/** A bare silk panel. Words on it are always the dark ink. */
const profileSilk = (cat, inner, cls = '') => `<section class="psilk ${cls}" style="${ui.dye(cat)}">${ui.silk(cat)}<div>${inner}</div></section>`;
const profileSilkCss = `.psilk { position: relative; overflow: hidden; border-radius: var(--r-card); margin-inline: -8px; flex: none; background: var(--dye2); color: #140a04; --ink: #140a04; --soft: #140a04; --page: var(--dye2); --line: #140a0444; --faint: #140a0466; } .psilk > canvas { position: absolute; inset: 0; } .psilk > div { position: relative; padding: 20px; display: flex; flex-direction: column; } .psilk .btn.full { background: #140a04; border-color: #140a04; color: var(--dye2); }`;
const profileCol = `display: flex; flex-direction: column; min-height: 100%; > * { flex: none; }`;
/** A label and a control on one ruled line. */
const profileLine = (title, sub, end, attrs = '') => `<div class="pl" ${attrs}><span class="f1"><b class="b">${title}</b>${sub ? `<small class="s">${sub}</small>` : ''}</span>${end}</div>`;
const profileLineCss = `.pl { display: flex; align-items: center; gap: 16px; min-height: 72px; padding: 12px 0; border-bottom: 1px solid var(--line); } .pl small { display: block; }`;
/** A ledger line: whole row opens something, or holds a control. */
const profileLed = (label, value, o) => `<${o ? 'button' : 'div'} class="led"${o ? ui.to(o) : ''}><span>${label}</span><b>${value}</b></${o ? 'button' : 'div'}>`;
const profileLedCss = `.led { display: flex; justify-content: space-between; align-items: center; gap: 12px; width: 100%; min-height: 46px; border-bottom: 1px solid var(--line); font-size: 15px; } .led b { font-weight: 500; text-align: right; font-feature-settings: 'tnum'; min-width: 0; } .led > span { min-width: 0; } .lh { margin-top: 24px; padding-bottom: 6px; border-bottom: 1.5px solid var(--ink); font-size: 13px; color: var(--soft); display: flex; justify-content: space-between; }`;
const profileHead = (a, b = '') => `<div class="lh"><span>${a}</span><span>${b}</span></div>`;
const profileNav = (icon_, title, sub, o) => ui.row({ tile: ui.tile({ icon: icon_ }), title, sub, chevron: 1, ...o });

/* ---------- theme previews: --sheet-* is always the other theme ---------- */
const profileTheme = t => (t === 'paper') === isPaper() ? '--t-page:var(--page);--t-ink:var(--ink);' : '--t-page:var(--sheet-page);--t-ink:var(--sheet-ink);';
const profileMini = t => `<span class="mini" style="${profileTheme(t)}"><small>Spent in December</small><em class="num">${money(Math.round(SPENT / 100) * 100)}</em><i></i><i></i><i></i></span>`;
const profileMiniCss = `.mini { display: block; background: var(--t-page); color: var(--t-ink); border-radius: var(--r-tile); border: 1px solid var(--line); padding: 14px; } .mini small { display: block; font-size: 12px; opacity: .72; } .mini em { display: block; font-style: normal; font-size: 26px; margin: 4px 0 12px; } .mini i { display: block; height: 1px; margin-top: 11px; background: var(--t-ink); opacity: .22; }`;

/* ---------- profile ---------- */
const profileFace = (size = 72) => `<span class="tile face" style="width:${size}px;height:${size}px;border-radius:50%;font-size:${size / 2.4}px;font-weight:300;background:var(--ink);color:var(--page)">${ME.first[0]}</span>`;
const profileEditIb = () => ui.ib('edit', 'Edit profile', { go: 'profile-edit' });

profileScreen('profile', 'Profile', [
  { name: 'Open page', note: 'Your name and month first, then plain grouped rows.',
    css: `.who { display: flex; align-items: center; gap: 16px; margin-top: 12px; } .stats { display: grid; grid-template-columns: repeat(3, 1fr); margin-top: 24px; border-block: 1px solid var(--line); } .stats button { padding: 14px 0; min-width: 0; } .stats .s { display: block; margin-top: 6px; } .marks { display: flex; gap: 4px; margin-top: 10px; } .marks i { flex: 1; height: 4px; background: var(--line); border-radius: 2px; } .marks i.on { background: var(--ink); }`,
    html: () => `${ui.top('Profile', { actions: profileEditIb() })}
      <div class="who">${profileFace()}<div class="f1"><p class="say m">${ME.name}</p><p class="s mt4">${ME.phone}</p></div></div>
      <p class="p mt16">You kept a good share of what came in this month.</p>
      <div class="stats"><button data-go="trends">${`<span class="num n32">${PROFILE_KEPT}%</span>`}<span class="s">Saved so far</span></button><button data-go="transactions"><span class="num n32">${PAYMENTS.length}</span><span class="s">Payments in Dec</span></button><button data-go="year"><span class="num n32">${MONTHS.length}</span><span class="s">Months tracked</span></button></div>
      <button class="fx bt" style="width:100%;min-height:64px;border-bottom:1px solid var(--line)" data-go="set-plan"><span>Free plan</span><span class="go fx">See Premium</span></button>
      <button style="width:100%;min-height:56px;display:block;margin-top:24px" data-go="milestones"><span class="fx bt"><b class="b">Milestones</b><span class="s">${PROFILE_DONE} of ${PROFILE_MARKS.length}</span></span><span class="marks">${PROFILE_MARKS.map(m => `<i class="${m[1] ? 'on' : ''}"></i>`).join('')}</span></button>
      ${ui.sec('Your money')}${profileNav('bank', 'Banks', `${BANKS.length} accounts`, { go: 'banks' })}${profileNav('phone', 'Your UPI IDs', 'Spot self-transfers', { go: 'upi-ids' })}${profileNav('tag', 'Rules', 'How payments get sorted', { go: 'rules' })}${profileNav('repeat', 'Recurring payments', `${RECURRING.length} coming up`, { go: 'recurring' })}${profileNav('link', 'Linked payments', 'Money that cancels out', { go: 'linked' })}
      ${ui.sec('You')}${profileNav('calendar', 'Your year', 'Month by month', { go: 'year' })}${profileNav('gift', 'Invite friends', 'Split with them', { go: 'invite-friends' })}
      ${ui.sec('The app')}${profileNav('gear', 'Settings', 'Theme, lock, data', { go: 'settings' })}${profileNav('globe', 'Language', 'English', { go: 'language' })}${profileNav('help', 'Help', 'Questions and support', { go: 'help' })}
      <div class="mid mt24">${ui.btn('Sign out', { kind: 'text', open: 'dlg-sign-out' })}</div>` },
  { name: 'Member card', note: 'You are a card: plan, milestones and banks printed on it.',
    css: `${profileSilkCss} .mc { min-height: 232px; margin-top: 8px; } .mc > div { height: 232px; } .tiles { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; margin-top: 8px; margin-inline: -8px; } .tiles button { min-height: 104px; border-radius: var(--r-card); background: var(--raised); padding: 16px; display: flex; flex-direction: column; justify-content: space-between; gap: 14px; min-width: 0; } .tiles b { font-weight: 500; display: block; } .tiles small { display: block; font-size: 13px; color: var(--soft); }`,
    html: () => `${ui.top('Profile', { actions: profileEditIb() })}
      ${profileSilk('~Rent', `<div class="fx bt"><b class="b">Fincy</b><button class="tag b" style="border:1px solid #140a04;border-radius:20px;padding:4px 12px;font-size:13px" data-go="set-plan">Free plan</button></div><p class="say xl grow">${ME.name}</p><p class="mt8 tn">${ME.phone}</p><div class="fx bt mt16" style="border-top:1px solid var(--line);padding-top:10px;font-size:13px"><span>${MONTHS.length} months tracked</span><span>Steady saver</span></div>`, 'mc')}
      <div class="tiles">${[['bank', 'Banks', `${money(PROFILE_BAL)} held`, 'banks'], ['flag', 'Milestones', `${PROFILE_DONE} of ${PROFILE_MARKS.length} done`, 'milestones'], ['repeat', 'Recurring', `${money(add(RECURRING))} a month`, 'recurring'], ['tag', 'Rules', 'Sorting on its own', 'rules'], ['link', 'Linked', 'Money that cancels', 'linked'], ['gift', 'Invite friends', 'Split with them', 'invite-friends']].map(([i, t, s, go]) => `<button data-go="${go}">${ui.icon(i)}<span><b>${t}</b><small>${s}</small></span></button>`).join('')}</div>
      <div class="mt16">${ui.fact('Settings', ui.icon('next', 1), { go: 'settings' })}${ui.fact('Your year', ui.icon('next', 1), { go: 'year' })}${ui.fact('Your UPI IDs', ui.icon('next', 1), { go: 'upi-ids' })}${ui.fact('Language', 'English', { go: 'language' })}${ui.fact('Help', ui.icon('next', 1), { go: 'help' })}</div>
      <div class="mid mt16">${ui.btn('Sign out', { kind: 'text', open: 'dlg-sign-out' })}</div>` },
  { name: 'Account sheet', note: 'Every door and its current figure on one ruled page.',
    css: profileLedCss,
    html: () => `${ui.top('Profile', { actions: profileEditIb() })}
      <div class="fx g12 mt8">${profileFace(52)}<div class="f1"><b class="b">${ME.name}</b><p class="s">${ME.phone}</p></div>${ui.btn('Free plan', { small: 1, go: 'set-plan' })}</div>
      ${profileHead('Your money', 'December')}${profileLed('Banks', `${BANKS.length} · ${money(PROFILE_BAL)}`, { go: 'banks' })}${profileLed('UPI IDs', 'Manage', { go: 'upi-ids' })}${profileLed('Recurring payments', `${RECURRING.length} · ${money(add(RECURRING))}`, { go: 'recurring' })}${profileLed('Rules', 'Manage', { go: 'rules' })}${profileLed('Linked payments', 'Review', { go: 'linked' })}
      ${profileHead('Your record')}${profileLed('Saved so far', `${money(PROFILE_SAVED)} · ${PROFILE_KEPT}%`, { go: 'trends' })}${profileLed('Payments this month', PAYMENTS.length, { go: 'transactions' })}${profileLed('Months tracked', MONTHS.length, { go: 'year' })}${profileLed('Milestones', `${PROFILE_DONE} of ${PROFILE_MARKS.length}`, { go: 'milestones' })}${profileLed('Invite friends', 'Share a link', { go: 'invite-friends' })}
      ${profileHead('The app')}${profileLed('Settings', 'Theme, lock, data', { go: 'settings' })}${profileLed('Language', 'English', { go: 'language' })}${profileLed('Help', 'Questions and support', { go: 'help' })}${profileLed('Sign out', '', { open: 'dlg-sign-out' })}` },
  { name: 'Front door', note: 'Your face, one line about the month and four doors.',
    css: `${profileCol} .mid2 { margin: auto 0; text-align: center; display: grid; justify-items: center; gap: 12px; padding: 24px 0; } .doors button { display: flex; align-items: center; justify-content: space-between; width: 100%; min-height: 60px; border-top: 1px solid var(--line); font-size: 26px; font-weight: 300; letter-spacing: -.035em; } .doors small { font-size: 13px; letter-spacing: 0; color: var(--soft); }`,
    html: () => `${ui.top('Profile', { actions: ui.ib('gear', 'Settings', { go: 'settings' }) })}
      <div class="mid2"><button data-go="profile-edit" aria-label="Edit profile" style="border-radius:50%">${profileFace(128)}</button><p class="say">${ME.name}</p><p class="p">${money(PROFILE_SAVED)} kept this month.<br>Steady saver, on the Free plan.</p>${ui.btn('Edit profile', { small: 1, go: 'profile-edit' })}</div>
      <div class="doors grow"><button data-go="banks">Banks<small>${BANKS.length} accounts</small></button><button data-go="milestones">Milestones<small>${PROFILE_DONE} of ${PROFILE_MARKS.length}</small></button><button data-go="invite-friends">Invite friends<small>Share a link</small></button><button data-go="help">Help<small>Questions</small></button></div>
      <div class="x" style="margin-top:8px">${[['Rules', 'rules'], ['Recurring', 'recurring'], ['Linked', 'linked'], ['Your year', 'year'], ['UPI IDs', 'upi-ids'], ['Language', 'language'], ['Plan', 'set-plan']].map(([t, go]) => ui.btn(t, { small: 1, go })).join('')}${ui.btn('Sign out', { small: 1, open: 'dlg-sign-out' })}</div>` },
], 'home');

/* ---------- edit profile ---------- */
const profileSave = o => ui.btn('Save', { kind: 'full', wide: 1, back: 1, say: 'Profile saved', ...o });
const profileFields = () => `${ui.field('Name', { value: ME.name })}<div class="mt24">${ui.field('Email (optional)', { value: ME.email, type: 'email' })}</div>`;
profileScreen('profile-edit', 'Edit profile', [
  { name: 'Two fields', note: 'Name and email, with your number shown as fixed.',
    html: () => `${ui.top('Edit profile')}<div class="mt24">${profileFields()}</div><div class="mt24">${ui.fact('Phone', ME.phone)}</div><p class="s mt8">You sign in with this number, so it cannot be changed here.</p>${ui.foot(profileSave())}` },
  { name: 'Friends see', note: 'A live card shows how friends see you as you type.',
    css: `.pv { font-size: 34px; margin-top: 18px; overflow-wrap: anywhere; }`,
    html: () => `${ui.top('Edit profile')}<div class="mt8">${ui.ask('~Personal', `<span class="s" style="color:inherit;display:block;max-width:11em">How friends see you in a split</span><div class="fx g12" style="padding-top:38px"><span class="tile face" data-init style="border-radius:50%;background:var(--ask-ink);color:var(--ask)">${ME.first[0]}</span><span>${money(110000)} with you</span></div><p class="say pv" data-pv>${ME.name}</p>`)}</div><div class="mt24">${profileFields()}</div><p class="s mt16">Signed in as ${ME.phone}.</p>${ui.foot(profileSave())}`,
    mount(el) { const i = el.querySelector('input'); i.oninput = () => { const v = i.value.trim(); el.querySelector('[data-pv]').textContent = v || 'Your name'; el.querySelector('[data-init]').textContent = v[0]?.toUpperCase() || '?'; }; } },
  { name: 'Record card', note: 'Your details as a ruled record, edited in place.',
    css: `${profileLedCss} .led input { flex: 1; min-width: 0; height: 44px; text-align: right; font-weight: 500; outline: 0; text-overflow: ellipsis; } .led:focus-within { border-color: var(--ink); }`,
    html: () => `${ui.top('Edit profile')}${profileHead('You')}<label class="led"><span>Name</span><input value="${ME.name}"></label><label class="led"><span>Email</span><input type="email" value="${ME.email}"></label>
      ${profileHead('Fixed')}${profileLed('Phone', ME.phone)}${profileLed('Signed in with', 'Code by SMS')}
      ${profileHead('Linked to you')}${profileLed('Gmail', 'Linked', { go: 'set-email' })}${profileLed('UPI IDs', 'Manage', { go: 'upi-ids' })}<div class="mt36">${profileSave()}</div>` },
  { name: 'Just your name', note: 'One large question; email waits one tap behind.',
    css: `${profileCol} .nm { width: 100%; font-size: 44px; font-weight: 300; letter-spacing: -.05em; outline: 0; border-bottom: 1.5px solid var(--ink); padding: 8px 0; }`,
    html: () => `${ui.top('Edit profile')}<div style="margin:auto 0;padding:24px 0"><div data-panel="name"><p class="soft">What should friends call you?</p><input class="nm mt12" aria-label="Name" value="${ME.name}"></div><div data-panel="mail" hidden><p class="soft">Email, if you like</p><input class="nm mt12" aria-label="Email" type="email" value="${ME.email}" style="font-size:26px"></div></div>
      <div class="grow">${ui.seg([{ label: 'Name', show: 'name' }, { label: 'Email', show: 'mail' }], 0, { wide: 1 })}<div class="mt16">${profileSave()}</div></div>` },
], 'profile');

/* ---------- settings hub ---------- */
const profileHideTg = () => ui.toggle(STATE.hide, 'Hide amounts', { act: 'hide' });
profileScreen('settings', 'Settings', [
  { name: 'Plain list', note: 'Every setting in one calm list, grouped by what it does.',
    css: profileLineCss,
    html: () => `${ui.top('Settings')}
      ${ui.sec('Look')}${profileNav('palette', 'Appearance', isPaper() ? 'Paper' : 'Ink', { go: 'set-appearance' })}${profileNav('order', 'Tab order', 'Home, Insights, Budgets, Splits', { go: 'tab-order' })}
      ${ui.sec('Alerts and safety')}${profileNav('message', 'Payment alerts', 'New messages and app notifications', { go: 'set-alerts' })}${profileNav('bell', 'Notifications', 'What lands in your inbox', { go: 'set-notifications' })}${profileNav('lock', 'Security', 'App lock and PIN', { go: 'set-security' })}${profileNav('shield', 'Data and privacy', 'What is read, what stays', { go: 'set-privacy' })}
      ${ui.sec('Your data')}${profileNav('mail', 'Email', 'Gmail linked', { go: 'set-email' })}${profileNav('tag', 'Categories', 'Add, rename, remove', { go: 'category-manage' })}${profileNav('file', 'Messages, statements, export', 'Read again or start over', { go: 'set-data' })}${profileNav('plus', 'Add a payment', 'Cash or anything Fincy missed', { go: 'add' })}
      ${ui.sec('Account')}${profileNav('star', 'Plan', 'Free', { go: 'set-plan' })}${profileNav('info', 'About', 'Version 1.0.0', { go: 'set-about' })}${profileNav('out', 'Sign out', '', { open: 'dlg-sign-out' })}${profileNav('trash', 'Delete account', '', { go: 'set-delete' })}` },
  { name: 'Control panel', note: 'Flip the common switches here; the rest sit in tiles.',
    css: `.tiles { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; margin-inline: -8px; } .tl { min-height: 128px; min-width: 0; border-radius: var(--r-card); background: var(--raised); padding: 16px; display: flex; flex-direction: column; align-items: flex-start; justify-content: space-between; gap: 12px; } .tl b { font-weight: 500; display: block; } .tl small { display: block; font-size: 13px; color: var(--soft); } .tl.on { background: var(--ink); color: var(--page); --soft: color-mix(in srgb, var(--page) 76%, var(--ink)); }`,
    html: () => `${ui.top('Settings')}<div class="tiles mt8">
      <button class="tl ${isPaper() ? 'on' : ''}" data-act="paper">${ui.icon('sun')}<span><b>Paper</b><small>${isPaper() ? 'On' : 'Tap to use'}</small></span></button>
      <button class="tl ${isPaper() ? '' : 'on'}" data-act="ink">${ui.icon('moon')}<span><b>Ink</b><small>${isPaper() ? 'Tap to use' : 'On'}</small></span></button>
      <button class="tl ${STATE.hide ? 'on' : ''}" data-act="hide">${ui.icon(STATE.hide ? 'eyeoff' : 'eye')}<span><b>Hide amounts</b><small>${STATE.hide ? 'On' : 'Off'}</small></span></button>
      <button class="tl" data-go="set-security">${ui.icon('lock')}<span><b>App lock</b><small>On, after 1 minute</small></span></button></div>
      <div class="mt24">${[['Payment alerts', 'Off', 'set-alerts'], ['Notifications', '2 on', 'set-notifications'], ['Data and privacy', 'On this phone', 'set-privacy'], ['Email', 'Gmail linked', 'set-email'], ['Categories', `${CATEGORIES.length}`, 'category-manage'], ['Your data', 'Read, import, export', 'set-data'], ['Tab order', 'Home first', 'tab-order'], ['Add a payment', 'Cash and misses', 'add'], ['Plan', 'Free', 'set-plan'], ['About', '1.0.0', 'set-about']].map(([a, b, go]) => ui.fact(a, b, { go })).join('')}</div>
      <div class="fx bt mt24">${ui.btn('Sign out', { small: 1, open: 'dlg-sign-out' })}${ui.btn('Delete account', { kind: 'bad', small: 1, go: 'set-delete' })}</div>` },
  { name: 'Settings register', note: 'A dense table of every setting with its value.',
    css: profileLedCss,
    html: () => `${ui.top('Settings')}${ui.find('Find a setting')}
      ${[['Look', [['Theme', isPaper() ? 'Paper' : 'Ink', 'set-appearance'], ['Hide amounts', STATE.hide ? 'On' : 'Off', 'set-appearance'], ['Tab order', 'Home first', 'tab-order']]],
        ['Alerts', [['New bank messages', 'Off', 'set-alerts'], ['App notifications', 'Off', 'set-alerts'], ['Inbox notices', '2 of 3 on', 'set-notifications']]],
        ['Safety', [['App lock', 'On', 'set-security'], ['Lock after', '1 minute', 'set-security'], ['Usage stats', 'Off', 'set-privacy']]],
        ['Data', [['Gmail', 'Linked', 'set-email'], ['Categories', CATEGORIES.length, 'category-manage'], ['Read messages again', 'Run', 'set-data'], ['Export', 'CSV or PDF', 'set-export']]],
        ['Account', [['Plan', 'Free', 'set-plan'], ['About', '1.0.0', 'set-about'], ['Delete account', '', 'set-delete']]]].map(([h, rows]) => `${profileHead(h)}${rows.map(([a, b, go]) => `<button class="led row" style="min-height:46px" data-go="${go}"><span>${a}</span><b>${b}</b></button>`).join('')}`).join('')}
      ${profileHead('Session')}<button class="led row" style="min-height:46px" data-open="dlg-sign-out"><span>Sign out</span></button>` },
  { name: 'Big chapters', note: 'Five large words; each one opens its own settings.',
    css: `${profileCol} .ch { display: block; width: 100%; padding: 18px 0; border-bottom: 1px solid var(--line); } .ch b { display: block; font-size: 34px; font-weight: 300; letter-spacing: -.05em; line-height: 1.1; } .ch small { font-size: 13px; color: var(--soft); } [data-panel] .row { min-height: 72px; }`,
    html: () => {
      const chapters = [['look', 'Look', 'Theme, amounts, tabs', [['palette', 'Appearance', 'set-appearance'], ['order', 'Tab order', 'tab-order']]],
        ['alerts', 'Alerts', 'Messages and notices', [['message', 'Payment alerts', 'set-alerts'], ['bell', 'Notifications', 'set-notifications'], ['wallet', 'Inbox', 'inbox']]],
        ['safety', 'Safety', 'Lock and privacy', [['lock', 'Security', 'set-security'], ['shield', 'Data and privacy', 'set-privacy']]],
        ['data', 'Data', 'Email, import, export', [['mail', 'Email', 'set-email'], ['file', 'Your data', 'set-data'], ['tag', 'Categories', 'category-manage'], ['download', 'Export', 'set-export']]],
        ['account', 'Account', 'Plan, about, sign out', [['star', 'Plan', 'set-plan'], ['info', 'About', 'set-about'], ['trash', 'Delete account', 'set-delete']]]];
      return `${ui.top('Settings')}<div data-menu class="mt8">${chapters.map(([id, t, s]) => `<button class="ch" data-ch="${id}"><b>${t}</b><small>${s}</small></button>`).join('')}</div>
      ${chapters.map(([id, t, , rows]) => `<div data-sub="${id}" hidden><button class="go mt8" data-ch="">All settings</button><p class="say xl mt8">${t}</p><div class="mt24">${rows.map(([i, a, go]) => profileNav(i, a, '', { go })).join('')}${id === 'account' ? profileNav('out', 'Sign out', '', { open: 'dlg-sign-out' }) : ''}</div></div>`).join('')}`;
    },
    mount(el) { el.querySelectorAll('[data-ch]').forEach(b => b.onclick = () => { el.querySelector('[data-menu]').hidden = !!b.dataset.ch; el.querySelectorAll('[data-sub]').forEach(s => s.hidden = s.dataset.sub !== b.dataset.ch); }); } },
], 'profile');

/* ---------- appearance ---------- */
const profileThemeBtns = () => ui.seg([{ label: 'Paper', act: 'paper' }, { label: 'Ink', act: 'ink' }], isPaper() ? 0 : 1, { wide: 1 });
const profileTabs = () => ui.fact('Tab order', 'Home first', { go: 'tab-order' });
profileScreen('set-appearance', 'Appearance', [
  { name: 'Two sheets', note: 'Both themes drawn side by side; tap the one you want.',
    css: `${profileMiniCss} ${profileLineCss} .two { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; } .two button { min-width: 0; } .two b { display: flex; justify-content: space-between; align-items: center; min-height: 44px; font-weight: 500; } .two [aria-current] .mini { border: 2px solid var(--ink); padding: 13px; }`,
    html: () => `${ui.top('Appearance')}<div class="two mt8">${[['paper', 'Paper'], ['ink', 'Ink']].map(([t, n]) => { const on = (t === 'paper') === isPaper(); return `<button data-act="${t}" ${on ? 'aria-current="true"' : ''}>${profileMini(t)}<b>${n}${on ? ui.icon('check', 1) : ''}</b></button>`; }).join('')}</div>
      <div class="mt16">${profileLine('Match the phone', 'Switches with light and dark mode', ui.toggle(false, 'Match the phone'))}${profileLine('Hide amounts', 'Shows ₹•••• until you tap a total', profileHideTg())}</div>${profileTabs()}` },
  { name: 'Live preview', note: 'A real slice of Home changes above the switches.',
    css: profileLineCss,
    html: () => `${ui.top('Appearance')}<div class="mt8">${ui.ask('Food', `<span style="font-size:13px">Today</span><p class="num n60" style="padding-top:28px">${money(dayTotal(TODAY))}</p><div class="fx bt mt16" style="font-size:15px"><span>Swiggy, 1:12 pm</span><span class="tn">−${money(24300)}</span></div><div class="fx bt mt8" style="font-size:15px"><span>Uber, 5:30 pm</span><span class="tn">−${money(23700)}</span></div>`)}</div>
      <div class="mt24">${profileThemeBtns()}</div><div class="mt16">${profileLine('Hide amounts', 'Try it: the card above hides too', profileHideTg())}</div>${profileTabs()}` },
  { name: 'Swatch ledger', note: 'Theme, privacy and tabs as ruled lines, all at once.',
    css: `${profileLedCss} .sw { width: 28px; height: 28px; border-radius: var(--r-tile); background: var(--t-page); border: 1px solid var(--faint); color: var(--t-ink); display: grid; place-items: center; font-size: 13px; } .led .ck { pointer-events: none; }`,
    html: () => `${ui.top('Appearance')}${profileHead('Theme')}${[['paper', 'Paper', 'Cream, brown-black ink'], ['ink', 'Ink', 'Near black, for night']].map(([t, n, s]) => { const on = (t === 'paper') === isPaper(); return `<button class="led" style="min-height:64px;justify-content:flex-start" data-act="${t}" aria-label="${n}${on ? ', chosen' : ''}"><i class="sw" style="${profileTheme(t)}">Aa</i><span class="f1">${n}<br><span class="s">${s}</span></span>${on ? ui.icon('check', 1) : ''}</button>`; }).join('')}
      ${profileHead('Amounts')}<div class="led" style="min-height:60px"><span>Hide amounts</span>${profileHideTg()}</div>${profileLed('Total now reads', money(SPENT))}
      ${profileHead('Tabs, in order', 'First opens the app')}${['Home', 'Insights', 'Budgets', 'Splits'].map((t, i) => profileLed(t, i ? '' : 'Opens first', { go: 'tab-order' })).join('')}` },
  { name: 'Full phone', note: 'The whole screen is the preview; swipe nothing, just pick.',
    css: `${profileCol} .big { margin: auto 0; text-align: center; padding: 24px 0; }`,
    html: () => `${ui.top('Appearance', { actions: ui.ib(STATE.hide ? 'eyeoff' : 'eye', STATE.hide ? 'Show amounts' : 'Hide amounts', { act: 'hide' }) })}
      <div class="big"><p class="soft">${isPaper() ? 'Paper: cream and brown-black' : 'Ink: near black, for night'}</p><p class="num mt16" style="font-size:72px">${money(Math.round(SPENT / 100) * 100)}</p><p class="p mt12">${STATE.hide ? 'Amounts are hidden' : 'Spent in December'}</p></div>
      <div class="grow">${profileThemeBtns()}<div class="mt16">${profileTabs()}</div></div>` },
]);

/* ---------- notifications ---------- */
const PROFILE_NOTES = [['wallet', 'Payments', 'Money in and out, as Fincy reads it', 'Blinkit took ₹387', 1], ['repeat', 'Your patterns', 'A routine Fincy wants you to confirm', 'Rapido most mornings. Is it your commute?', 1], ['users', 'Split updates', 'Invites, new splits and settlements', 'Dev added Airport cab: you owe ₹480', 0]];
const profileNoteTg = n => ui.toggle(n[4], n[1], n[4] ? {} : { open: 'dlg-push' });
const profilePhoneNote = 'Lock screen alerts follow your phone settings.';
profileScreen('set-notifications', 'Notifications', [
  { name: 'Three switches', note: 'Three plain switches and one line about the lock screen.',
    css: profileLineCss,
    html: () => `${ui.top('Notifications')}<p class="p mt8">Choose which notices Fincy puts in your inbox.</p><div class="mt16">${PROFILE_NOTES.map(n => profileLine(n[1], n[2], profileNoteTg(n))).join('')}</div><p class="s mt16">${profilePhoneNote}</p>${ui.sec('Instant')}${profileNav('message', 'Payment alerts', 'A notification for each payment', { go: 'set-alerts' })}` },
  { name: 'See the notice', note: 'Each switch shows the notice it would send you.',
    css: `.nt { border-radius: var(--r-card); background: var(--raised); padding: 16px 16px 8px; margin: 8px -8px 0; } .nt .say { font-size: 22px; letter-spacing: -.03em; min-height: 50px; } .nt > div.fx { border-top: 1px solid var(--line); margin-top: 12px; min-height: 60px; }`,
    html: () => `${ui.top('Notifications')}${PROFILE_NOTES.map((n, i) => `<section class="nt" style="${ui.dye(['Groceries', 'Transport', 'Subscriptions'][i])}"><p class="s fx g8">${ui.icon(n[0], 1)}${n[1]}<span style="margin-left:auto">${['9:04 am', 'Mon', '18 Dec'][i]}</span></p><p class="say mt12">${i === 0 ? `Blinkit took ${money(38700)}` : i === 1 ? n[3] : `Dev added Airport cab: you owe ${money(48000)}`}</p><div class="fx bt g16"><span class="s">${n[2]}</span>${profileNoteTg(n)}</div></section>`).join('')}<p class="s mt16">${profilePhoneNote}</p>` },
  { name: 'Notice table', note: 'What, when and on or off in one table.',
    css: `.tr { display: grid; grid-template-columns: 1fr 76px 52px; gap: 12px; align-items: center; min-height: 68px; border-bottom: 1px solid var(--line); font-size: 15px; } .tr small { display: block; font-size: 13px; color: var(--soft); } .th { min-height: 32px; border-bottom: 1.5px solid var(--ink); color: var(--soft); font-size: 13px; }`,
    html: () => `${ui.top('Notifications')}<div class="tr th mt8"><span>Notice</span><span>How often</span><span>Inbox</span></div>${PROFILE_NOTES.map((n, i) => `<div class="tr"><span><b class="b">${n[1]}</b><small>${n[2]}</small></span><span class="s">${['Each time', 'Now and then', 'Each time'][i]}</span>${profileNoteTg(n)}</div>`).join('')}<p class="s mt16">${profilePhoneNote}</p><div class="mt16">${ui.fact('Alerts for each payment', 'Set up', { go: 'set-alerts' })}${ui.fact('Unread in your inbox', '2', { go: 'inbox' })}</div>` },
  { name: 'One by one', note: 'One notice per screen, yes or not now.',
    css: `${profileCol} .big { margin: auto 0; padding: 24px 0; }`,
    html: () => `${ui.top('Notifications')}${ui.steps(1, 3)}<div class="big" data-q></div><div class="grow"><div data-acts>${ui.btn('Tell me', { kind: 'full', wide: 1, cls: 'yes' })}<div class="mt8 mid">${ui.btn('Not for this', { kind: 'text', cls: 'no' })}</div></div></div>`,
    mount(el, { back, say }) {
      let at = 0;
      const paint = () => {
        const n = PROFILE_NOTES[at];
        el.querySelector('[data-q]').innerHTML = `${ui.tile({ icon: n[0] })}<p class="say xl mt24">${['Each payment?', 'New patterns?', 'Split updates?'][at]}</p><p class="p mt16">${n[2]}. In your inbox.</p>`;
        el.querySelector('.steps').outerHTML = ui.steps(at + 1, 3);
      };
      el.querySelectorAll('.yes, .no').forEach(b => b.onclick = () => { if (++at < 3) return paint(); back(); say('Notifications saved'); });
      paint();
    } },
]);

/* ---------- payment alerts ---------- */
const profileSmsTg = () => ui.toggle(false, 'Read new bank messages', { open: 'dlg-alerts-sms' });
const profileAppTg = () => ui.toggle(false, 'Read payment app notifications', { open: 'dlg-alerts-access' });
const profileAlertNote = () => `<div class="an"><p class="s fx bt"><span>Fincy</span><span>now</span></p><p class="b mt4">${money(38700)} at Blinkit</p><p class="s">Groceries, HDFC ••4821</p><div class="fx g8 mt12">${ui.btn('Split', { small: 1, flex: 1, open: 'popup-split' })}${ui.btn('Change', { small: 1, flex: 1, open: 'popup-category' })}</div></div>`;
const profileAlertNoteCss = `.an { border: 1px solid var(--faint); border-radius: var(--r-card); padding: 16px; }`;
profileScreen('set-alerts', 'Payment alerts', [
  { name: 'Two sources', note: 'Messages and app notifications, each with its own switch.',
    css: `${profileLineCss} ${profileAlertNoteCss}`,
    html: () => `${ui.top('Payment alerts')}<p class="p mt8">A notification for each payment, with Split and Change.</p><div class="mt16">${profileLine('New bank messages', 'Needs SMS permission', profileSmsTg())}${profileLine('Payment app notifications', 'For banks that never send an SMS', profileAppTg())}</div>${ui.sec('What you get')}<div class="mt8">${profileAlertNote()}</div><p class="s mt16">The message text never leaves this phone.</p>` },
  { name: 'Within seconds', note: 'Shows the alert first, then asks to turn it on.',
    css: `${profileSilkCss} ${profileLineCss} .psilk .an { margin-top: 24px; border-radius: 22px; padding: 16px; background: var(--dye2); } .psilk .an .btn { border-color: #140a0466; }`,
    html: () => `${ui.top('Payment alerts')}${profileSilk('~Groceries', `<p class="say">Know the moment you pay</p><p class="mt8" style="font-size:15px">Split it or change its category right from the alert.</p>${profileAlertNote()}`)}<div class="mt16">${profileLine('New bank messages', 'Off', profileSmsTg())}${profileLine('Payment app notifications', 'Off', profileAppTg())}</div><p class="s mt12">The message text never leaves this phone.</p>${ui.foot(ui.btn('Turn on alerts', { kind: 'full', wide: 1, open: 'dlg-alerts-sms' }))}` },
  { name: 'Source table', note: 'What each source catches and what it needs.',
    css: `${profileLedCss}`,
    html: () => `${ui.top('Payment alerts')}${profileHead('Bank messages', 'Off')}${profileLed('Catches', 'Most banks and cards')}${profileLed('Needs', 'SMS permission')}${profileLed('Reads', 'Bank and card senders')}<div class="led" style="min-height:60px"><span>Read new messages</span>${profileSmsTg()}</div>
      ${profileHead('App notifications', 'Off')}${profileLed('Catches', 'Banks with no SMS')}${profileLed('Needs', 'Notification access')}${profileLed('Reads', 'Payment apps only')}<div class="led" style="min-height:60px"><span>Read notifications</span>${profileAppTg()}</div>
      ${profileHead('Every alert has')}${profileLed('Split', 'Try it', { open: 'popup-split' })}${profileLed('Change category', 'Try it', { open: 'popup-category' })}<p class="s mt16">The message text never leaves this phone.</p>` },
  { name: 'One permission', note: 'Asks for messages first, notifications after, one at a time.',
    css: `${profileCol} > [data-panel] { margin: auto 0; } .big { text-align: center; display: grid; justify-items: center; gap: 16px; padding: 24px 0; }`,
    html: () => `${ui.top('Payment alerts')}${ui.seg([{ label: 'Messages', show: 'sms' }, { label: 'Notifications', show: 'app' }], 0, { wide: 1 })}
      ${ui.panel('sms', `<div class="big">${ui.tile({ icon: 'message' })}<p class="say xl">See each payment in seconds</p><p class="p">Fincy reads bank messages as they arrive. The message text never leaves this phone.</p></div>`, true)}${ui.panel('app', `<div class="big">${ui.tile({ icon: 'bell' })}<p class="say xl">Some banks only notify</p><p class="p">Fincy reads those notifications and ignores the rest.</p></div>`)}
      <div class="grow">${ui.panel('sms', ui.btn('Read new messages', { kind: 'full', wide: 1, open: 'dlg-alerts-sms' }), true)}${ui.panel('app', ui.btn('Allow notification access', { kind: 'full', wide: 1, open: 'dlg-alerts-access' }))}<div class="mid mt8">${ui.btn('Not now', { kind: 'text', back: 1 })}</div></div>` },
]);

/* ---------- data and privacy ---------- */
const PROFILE_READ = [['message', 'Bank and card SMS', 'Amount, shop, time, account'], ['mail', 'Bank alert emails', 'Only from bank senders'], ['bell', 'Payment notifications', 'Only payment apps']];
const PROFILE_STAYS = ['Your messages and emails', 'Your payments and categories', 'Your bank balances', 'Your budgets and rules'];
const profileUsage = () => ui.toggle(false, 'Share usage stats');
const profilePolicy = () => ui.btn('Privacy policy', { kind: 'text', say: 'Opens in your browser' });
const profileUsageSub = 'Which screens you open. Never amounts or names.';
const profileShared = 'Splits, with their notes and photos, are kept on our server so everyone in them can see them.';
profileScreen('set-privacy', 'Data and privacy', [
  { name: 'Read and keep', note: 'What is read, what stays, what is shared, in words.',
    css: profileLineCss,
    html: () => `${ui.top('Data and privacy')}<p class="say mt8">Your money stays on this phone</p>${ui.sec('What is read')}${PROFILE_READ.map(([i, t, s]) => ui.row({ still: 1, tile: ui.tile({ icon: i }), title: t, sub: s })).join('')}${ui.sec('What never leaves')}<p class="p">Messages, emails, payments, balances, budgets and rules.</p>${ui.sec('What is shared')}<p class="p">${profileShared}</p><div class="mt24">${profileLine('Share usage stats', profileUsageSub, profileUsage())}</div><div class="mt8">${profilePolicy()}</div>` },
  { name: 'Locked in', note: 'One panel states the promise; details follow quietly.',
    css: `${profileSilkCss} ${profileLineCss} .psilk li { list-style: none; display: flex; gap: 10px; align-items: center; min-height: 40px; border-top: 1px solid var(--line); font-size: 15px; } .psilk ul { padding: 0; margin-top: 24px; }`,
    html: () => `${ui.top('Data and privacy')}${profileSilk('~Subscriptions', `${ui.icon('lock')}<p class="say xl" style="margin-top:40px">Never leaves your phone</p><ul>${PROFILE_STAYS.map(t => `<li>${ui.icon('check', 1)}${t}</li>`).join('')}</ul>`)}
      <div class="mt16">${profileLine('What is read', 'Bank SMS, bank emails and payment notifications', '')}${profileLine('What is shared', profileShared, '')}${profileLine('Share usage stats', profileUsageSub, profileUsage())}</div><div class="mt8">${profilePolicy()}</div>` },
  { name: 'Data map', note: 'Each kind of data and where it lives, as a table.',
    css: `.tr { display: grid; grid-template-columns: 1fr 64px 64px; gap: 8px; align-items: center; min-height: 46px; border-bottom: 1px solid var(--line); font-size: 15px; } .tr > :not(:first-child) { justify-self: center; } .tr .no { color: var(--faint); } .th { min-height: 32px; border-bottom: 1.5px solid var(--ink); color: var(--soft); font-size: 13px; } ${profileLineCss}`,
    html: () => `${ui.top('Data and privacy')}<div class="tr th mt8"><span>Data</span><span>Phone</span><span>Server</span></div>${[['SMS and emails', 1, 0], ['Payments', 1, 0], ['Categories and rules', 1, 0], ['Bank balances', 1, 0], ['Budgets', 1, 0], ['Name and phone number', 1, 1], ['Splits and settlements', 1, 1], ['Split notes and photos', 1, 1]].map(([t, a, b]) => `<div class="tr"><span>${t}</span>${[a, b].map(v => v ? `<span aria-label="Yes">${ui.icon('check', 1)}</span>` : '<span class="no" aria-label="No">–</span>').join('')}</div>`).join('')}
      <p class="s mt12">Read from: bank and card SMS, bank alert emails, payment app notifications.</p><div class="mt12">${profileLine('Share usage stats', profileUsageSub, profileUsage())}</div><div class="mt8">${profilePolicy()}</div>` },
  { name: 'Three cards', note: 'Swipe through read, keep and share, one at a time.',
    css: `${profileCol} .x { margin-top: auto; margin-bottom: auto; padding-block: 16px; } .x > section { width: 300px; min-height: 380px; border-radius: var(--r-card); background: var(--raised); padding: 24px; display: flex; flex-direction: column; } .x li { list-style: none; min-height: 40px; display: flex; align-items: center; border-top: 1px solid var(--line); font-size: 15px; } .x ul { padding: 0; margin-top: auto; } ${profileLineCss}`,
    html: () => `${ui.top('Data and privacy')}<div class="x">${[['Fincy reads', 'Only what banks send you.', PROFILE_READ.map(r => r[1])], ['It stays here', 'None of this is uploaded.', PROFILE_STAYS.map(t => t.replace('Your ', '')).map(t => t[0].toUpperCase() + t.slice(1))], ['Only splits travel', 'So friends in them can see them.', ['Split amounts', 'Notes and photos', 'Settlements']]].map(([h, p, l]) => `<section><p class="say xl">${h}</p><p class="p mt12">${p}</p><ul>${l.map(t => `<li>${t}</li>`).join('')}</ul></section>`).join('')}</div>
      <div class="grow">${profileLine('Share usage stats', profileUsageSub, profileUsage())}<div class="mid mt8">${profilePolicy()}</div></div>` },
]);

/* ---------- security ---------- */
const profileLockTg = () => ui.toggle(true, 'App lock');
const profileAfter = () => ui.seg(['At once', '1 min', '5 min'], 1, { wide: 1 });
const profilePinDots = n => Array.from({ length: 4 }, (_, i) => `<i class="${i < n ? 'on' : ''}"></i>`).join('');
const profilePinCss = `.pin { display: flex; gap: 20px; justify-content: center; margin: 20px 0; } .pin i { width: 36px; height: 2px; background: var(--faint); } .pin i.on { height: 6px; margin-top: -2px; background: var(--ink); }`;
/** A new PIN, typed twice. */
function profilePin(el, done) {
  const title = el.querySelector('[data-ptitle]'), dots = el.querySelector('.pin');
  let typed = '', first = '';
  el.querySelectorAll('.kp [data-key]').forEach(b => {
    if (b.dataset.key === '.') b.style.visibility = 'hidden';
    b.onclick = () => {
      typed = b.dataset.key === 'x' ? typed.slice(0, -1) : (typed + b.dataset.key).slice(0, 4);
      dots.innerHTML = profilePinDots(typed.length);
      if (typed.length < 4) return;
      const was = typed; typed = ''; dots.innerHTML = profilePinDots(0);
      if (!first) { first = was; title.textContent = 'Type it once more'; return; }
      if (was !== first) { first = ''; title.textContent = 'Those did not match. New PIN'; return; }
      first = ''; title.textContent = 'New PIN'; done();
    };
  });
}
const profilePinPad = () => `<p class="mid b" data-ptitle aria-live="polite">New PIN</p><div class="pin">${profilePinDots(0)}</div>${ui.keypad()}`;
profileScreen('set-security', 'Security', [
  { name: 'Lock settings', note: 'Lock, delay and PIN as three plain lines.',
    css: profileLineCss,
    html: () => `${ui.top('Security')}<div class="mt8">${profileLine('App lock', 'Asks for your face, finger or PIN', profileLockTg())}</div>${ui.sec('Lock after')}${profileAfter()}<p class="s mt8">How long Fincy can sit in the background first.</p><div class="mt24">${profileLine('Unlock with face or finger', 'Uses what your phone already knows', ui.toggle(true, 'Face or finger unlock'))}</div>${profileNav('key', 'Change PIN', 'Four digits, used when face fails', { go: 'lock' })}${ui.sec('Also private')}${profileLine('Hide amounts', 'Shows ₹•••• until you tap', profileHideTg())}` },
  { name: 'Big lock', note: 'A large lock that opens or shuts with one tap.',
    css: `${profileSilkCss} ${profileLineCss} .psilk > div { min-height: 300px; align-items: center; text-align: center; justify-content: center; gap: 16px; } .psilk svg.i { width: 64px; height: 64px; stroke-width: 1; }`,
    html: () => `${ui.top('Security')}${profileSilk('~Personal', `<span data-ic>${ui.icon('lock')}</span><p class="say" data-say-lock>Fincy is locked behind you</p>${ui.btn('Turn lock off', { kind: 'full', small: 1, cls: 'lk' })}`)}<div class="mt24"><p class="s">Lock after</p><div class="mt8">${profileAfter()}</div></div><div class="mt16">${profileNav('key', 'Change PIN', 'Four digits', { go: 'lock' })}</div>`,
    mount(el, { say }) { const b = el.querySelector('.lk'); let on = true; b.onclick = () => { on = !on; el.querySelector('[data-say-lock]').textContent = on ? 'Fincy is locked behind you' : 'Anyone with your phone can look'; b.textContent = on ? 'Turn lock off' : 'Lock Fincy'; el.querySelector('[data-ic]').style.opacity = on ? 1 : .3; say(on ? 'App lock is on' : 'App lock is off'); }; } },
  { name: 'Keys and timing', note: 'Every way in, and when it locks, ticked in a table.',
    css: profileLedCss,
    html: () => `${ui.top('Security')}${profileHead('Lock')}<div class="led" style="min-height:58px"><span>App lock</span>${profileLockTg()}</div>${profileHead('Ways in')}${profileLed('Face or finger', 'On')}${profileLed('PIN, four digits', 'Change', { go: 'lock' })}${profileLed('Phone passcode', 'Not used')}
      ${profileHead('Lock after', 'In the background')}${['At once', '1 minute', '5 minutes', '15 minutes'].map((t, i) => `<div class="led" style="min-height:52px"><span>${t}</span>${ui.check(i === 1, t, { radio: 'after' })}</div>`).join('')}
      ${profileHead('Hidden from view')}<div class="led" style="min-height:58px"><span>Hide amounts</span>${profileHideTg()}</div>${profileLed('App switcher preview', 'Always covered', { go: 'privacy-cover' })}` },
  { name: 'Set a PIN', note: 'The keypad leads: type a new PIN right here.',
    css: `${profileCol} ${profilePinCss} ${profileLineCss} [data-panel] { margin-top: auto; }`,
    html: () => `${ui.top('Security')}<div class="mt8">${profileLine('App lock', '', profileLockTg())}</div><div class="mt16"></div>${ui.seg([{ label: 'PIN', show: 'pin' }, { label: 'Lock after', show: 'after' }], 0, { wide: 1 })}
      ${ui.panel('pin', `<div style="padding-top:24px">${profilePinPad()}</div>`, true)}${ui.panel('after', `<p class="say mid">Lock after</p><div class="mt24">${profileAfter()}</div><p class="p mid mt16">In the background this long, Fincy asks again.</p>`)}`,
    mount(el, { say }) { profilePin(el, () => say('PIN saved')); } },
]);

/* ---------- email ---------- */
const PROFILE_SENDERS = ['alerts@hdfcbank.net', 'credit_cards@icicibank.com', 'noreply@slice.bank.in'];
const profileRead = '23 Dec, 9:12 am';
const profileSync = o => ui.btn('Sync now', { say: 'Reading bank emails', ...o });
const profileUnlink = () => ui.btn('Unlink Gmail', { kind: 'bad', small: 1, open: 'dlg-unlink-gmail' });
const profileAddSender = () => `<div class="fx g12 mt16"><div class="f1">${ui.field('Add a bank sender', { hint: 'alerts@yourbank.com', type: 'email' })}</div>${ui.btn('Add', { small: 1, cls: 'addS' })}</div>`;
function profileSenders(el, { say }) {
  const b = el.querySelector('.addS'); if (!b) return;
  b.onclick = () => { const i = el.querySelector('input[type=email]'); if (!/^\S+@\S+\.\S+$/.test(i.value.trim())) return say('Enter an address like alerts@yourbank.com'); say(`Added ${i.value.trim()}`); i.value = ''; };
}
profileScreen('set-email', 'Email', [
  { name: 'Linked mail', note: 'Status, sync and the senders Fincy reads.',
    html: () => `${ui.top('Email')}<p class="say m mt8">${ME.email}</p><p class="s mt8">Linked. Last read ${profileRead}.</p><div class="mt16">${profileSync({ wide: 1 })}</div>${ui.sec('Bank senders')}<p class="s">Fincy reads mail from these and the banks it already knows.</p><div class="mt8">${PROFILE_SENDERS.map(s => ui.row({ tile: ui.tile({ icon: 'bank' }), title: s, still: 1 })).join('')}</div>${profileAddSender()}<p class="p mt24">Only transaction details are kept. The email text never leaves this phone.</p><div class="mt16">${profileUnlink()}</div>`,
    mount: profileSenders },
  { name: 'Last read', note: 'When your mail was last read leads the page.',
    css: `${profileSilkCss} ${profileLineCss} .psilk > div { min-height: 280px; }`,
    html: () => `${ui.top('Email')}${profileSilk('~Transport', `<p class="fx g8">${ui.icon('mail', 1)}Gmail linked</p><p style="margin-top:44px">Last read</p><p class="say xl mt8">Today, 9:12 am</p><p class="mt8" style="font-size:15px;overflow-wrap:anywhere">${ME.email}</p><div class="mt24">${profileSync({ kind: 'full', wide: 1 })}</div>`)}
      <div class="mt16">${profileLine('Only bank alert emails', 'Found by sender address. Your other mail is never opened.', '')}${profileLine('Stays on this phone', 'The email text never leaves it.', '')}</div>${ui.sec('Bank senders')}${PROFILE_SENDERS.map(s => ui.row({ still: 1, title: s })).join('')}${profileAddSender()}<div class="mt24">${profileUnlink()}</div>`,
    mount: profileSenders },
  { name: 'Mail log', note: 'Account, sync history and senders as a register.',
    css: profileLedCss,
    html: () => `${ui.top('Email')}${profileHead('Account', 'Linked')}${profileLed('Gmail', ME.email)}${profileLed('Access', 'Read only')}${profileLed('Last read', profileRead)}<div class="mt12">${profileSync({ wide: 1 })}</div>
      ${profileHead('Senders read', `${PROFILE_SENDERS.length} added`)}${PROFILE_SENDERS.map(s => `<div class="led"><span style="overflow:hidden;text-overflow:ellipsis">${s}</span>${ui.ib('close', 'Remove ' + s, { say: 'Sender removed', cls: 'rm' })}</div>`).join('')}${profileAddSender()}
      ${profileHead('Privacy')}${profileLed('Other mail', 'Never opened')}${profileLed('Email text', 'Stays on phone')}<div class="mt16">${profileUnlink()}</div>`,
    mount(el, c) { profileSenders(el, c); el.querySelectorAll('.rm').forEach(b => b.addEventListener('click', () => b.closest('.led').remove())); } },
  { name: 'One button', note: 'A big time since last read and a sync button.',
    css: `${profileCol} .big { margin: auto 0; text-align: center; padding: 24px 0; }`,
    html: () => `${ui.top('Email')}<div class="big"><p class="soft">Bank emails read</p><p class="num mt12" style="font-size:96px">29<span style="font-size:32px;letter-spacing:-.02em"> min</span></p><p class="soft">ago</p><p class="p mt24">${ME.email}</p></div>
      <div class="grow">${profileSync({ kind: 'full', wide: 1 })}<div class="mt16">${ui.fact('Bank senders', `${PROFILE_SENDERS.length} added`, { go: 'email-link' })}${ui.fact('What is read', 'Bank alerts only', { go: 'set-privacy' })}</div><div class="mid mt16">${profileUnlink()}</div></div>` },
]);

/* ---------- your data ---------- */
const profileAgain = o => ui.btn('Read messages again', { say: 'Reading your past SMS again', ...o });
const PROFILE_DATA = [['refresh', 'Read messages again', 'SMS, linked email and notifications', { say: 'Reading your past SMS again' }], ['file', 'Import a statement', 'PDF from your bank', { go: 'statement-import' }], ['download', 'Export data', 'CSV or PDF', { go: 'set-export' }]];
const profileOver = () => ui.btn('Start over', { kind: 'bad', small: 1, open: 'dlg-start-fresh' });
const profileOverSub = 'Erases what is on this phone, then reads your messages again.';
profileScreen('set-data', 'Your data', [
  { name: 'Four actions', note: 'Read, import, export and, well below, start over.',
    html: () => `${ui.top('Your data')}<div class="mt8">${PROFILE_DATA.map(([i, t, s, o]) => ui.row({ tile: ui.tile({ icon: i }), title: t, sub: s, chevron: 1, ...o })).join('')}</div><div class="mt36" style="border-top:1px solid var(--line);padding-top:16px"><p class="p">${profileOverSub}</p><div class="mt12">${profileOver()}</div></div>` },
  { name: 'Missing something', note: 'Starts from the problem: a payment is missing.',
    html: () => `${ui.top('Your data')}<div class="mt8">${ui.ask('Balance', `<p class="say" style="padding-top:56px">A payment missing?</p><p class="p mt8">Fincy reads every message once more and adds what it finds. Nothing is doubled.</p><div class="mt16">${profileAgain({ kind: 'full', wide: 1 })}</div>`)}</div>
      ${ui.sec('Bring in or take out')}${profileNav('file', 'Import a statement', 'For months your messages miss', { go: 'statement-import' })}${profileNav('download', 'Export data', 'CSV or PDF', { go: 'set-export' })}${profileNav('plus', 'Add by hand', 'Cash and the rest', { go: 'add' })}${ui.sec('Start over')}<p class="p">${profileOverSub}</p><div class="mt12">${profileOver()}</div>` },
  { name: 'Data ledger', note: 'What you hold on this phone, and what you can do.',
    css: profileLedCss,
    html: () => `${ui.top('Your data')}${profileHead('On this phone', 'December')}${profileLed('Spent payments', spentRows.length, { go: 'transactions' })}${profileLed('Money received', gotRows.length, { go: 'insights-received' })}${profileLed('Bank accounts', BANKS.length, { go: 'banks' })}${profileLed('Splits', SPLITS.length, { go: 'splits' })}${profileLed('Months of history', MONTHS.length, { go: 'year' })}
      ${profileHead('Bring in')}${profileLed('Read messages again', 'Run', { say: 'Reading your past SMS again' })}${profileLed('Import a statement', 'Choose PDF', { go: 'statement-import' })}
      ${profileHead('Take out')}${profileLed('Export', 'CSV or PDF', { go: 'set-export' })}
      ${profileHead('Erase')}<button class="led" data-open="dlg-start-fresh" style="color:var(--danger)"><span>Start over</span><b>Erase this phone</b></button><p class="s mt8">${profileOverSub}</p>` },
  { name: 'What to do', note: 'Pick one job; only that one is explained.',
    css: `${profileCol} > [data-panel] { margin: auto 0; } .big { padding: 24px 0; }`,
    html: () => {
      const jobs = [['read', 'Read', 'Read your messages again', 'SMS on this phone, linked email and notifications. Adds what was missed.', profileAgain({ kind: 'full', wide: 1 })],
        ['import', 'Import', 'Bring in a statement', 'A PDF from your bank fills the months your messages do not reach.', ui.btn('Choose a statement', { kind: 'full', wide: 1, go: 'statement-import' })],
        ['export', 'Export', 'Take your ledger with you', 'As a CSV for a spreadsheet, or a PDF to read and print.', ui.btn('Choose what to export', { kind: 'full', wide: 1, go: 'set-export' })],
        ['over', 'Start over', 'Erase and read fresh', profileOverSub, ui.btn('Start over', { kind: 'bad', wide: 1, open: 'dlg-start-fresh' })]];
      return `${ui.top('Your data')}${ui.seg(jobs.map(j => ({ label: j[1], show: j[0] })), 0, { wide: 1 })}${jobs.map((j, i) => ui.panel(j[0], `<div class="big"><p class="say xl">${j[2]}</p><p class="p mt16">${j[3]}</p></div>`, !i)).join('')}<div class="grow">${jobs.map((j, i) => ui.panel(j[0], j[4], !i)).join('')}</div>`;
    } },
]);

/* ---------- export ---------- */
const profileFormat = () => ui.seg([{ label: 'CSV' }, { label: 'PDF' }], 0, { wide: 1 });
const profilePeriods = () => ui.chips([...['This month', 'Last month', 'All time'].map((t, i) => ui.chip(t, { on: !i, one: 'per' })), ui.chip('Dates', { one: 'per', open: 'date-range', icon: 'calendar' })]);
const profileGo = () => ui.btn('Export with Premium', { kind: 'full', wide: 1, open: 'paywall' });
const profileCsv = () => spentRows.slice(-5).reverse().map(p => [`${p.day} Dec`, p.name, money(p.amount)]);
profileScreen('set-export', 'Export', [
  { name: 'Two choices', note: 'Format, period, how many rows, then one button.',
    html: () => `${ui.top('Export data')}<p class="p mt8">Amounts are in rupees and dates in Indian time.</p>${ui.sec('Format')}${profileFormat()}<p class="s mt8">CSV opens in a spreadsheet. PDF is for reading and printing.</p>${ui.sec('Period')}${profilePeriods()}<div class="mt24">${ui.fact('Transactions this month', PAYMENTS.length, { go: 'transactions' })}</div><p class="s mt12">Export is on Premium.</p>${ui.foot(profileGo())}` },
  { name: 'The file', note: 'Shows the file you will get before you make it.',
    css: `.doc { margin: 8px 12px 0; border: 1px solid var(--faint); border-radius: var(--r-tile); padding: 16px; } .doc div { display: grid; grid-template-columns: 56px 1fr auto; gap: 8px; min-height: 34px; align-items: center; border-bottom: 1px solid var(--line); font-size: 13px; }`,
    html: () => `${ui.top('Export data')}${ui.ask('~Subscriptions', `<p style="font-size:13px">Your ledger, to keep</p><p class="say" style="padding-top:36px">${PAYMENTS.length} payments in December</p><p class="p mt8">Export is on Premium.</p>`)}<div class="doc"><div class="soft"><span>Date</span><span>Paid to</span><span>Amount</span></div>${profileCsv().slice(0, 3).map(r => `<div class="tn"><span>${r[0]}</span><span>${r[1]}</span><span>${r[2]}</span></div>`).join('')}<p class="s mt8">and ${PAYMENTS.length - 3} more</p></div><div class="mt24">${profileFormat()}</div><div class="mt16">${profilePeriods()}</div><div class="mt24">${profileGo()}</div>` },
  { name: 'Month picker', note: 'Tick the months you want; totals sit beside them.',
    css: `${profileLedCss} .led .tn { margin-left: auto; }`,
    html: () => `${ui.top('Export data')}<div class="mt8">${profileFormat()}</div>${profileHead('Month', 'Spent')}${[...MONTHS].reverse().map(([m, v], i) => `<div class="led" style="min-height:52px;justify-content:flex-start;gap:16px">${ui.check(!i, m + ' 2026')}<span>${m} 2026</span><b class="tn" style="margin-left:auto">${money(v)}</b></div>`).join('')}<div class="mt12">${ui.fact('Other dates', 'Choose', { open: 'date-range' })}</div><p class="s mt12">Export is on Premium.</p>${ui.foot(profileGo())}` },
  { name: 'Step by step', note: 'First the format, then the period, one screen each.',
    css: `${profileCol} > [data-s1], > [data-s2] { flex: 1; display: flex; flex-direction: column; } [data-s1] .say, [data-s2] .say { margin-top: auto !important; padding-top: 24px; } .opt { display: flex; align-items: center; justify-content: space-between; width: 100%; min-height: 88px; border-bottom: 1px solid var(--line); } .opt b { display: block; font-size: 34px; font-weight: 300; letter-spacing: -.05em; } .opt small { font-size: 13px; color: var(--soft); }`,
    html: () => `${ui.top('Export data')}<div data-s1>${ui.steps(1, 2)}<p class="say xl" style="margin:48px 0 24px">Which file?</p>${[['CSV', 'For a spreadsheet'], ['PDF', 'To read and print']].map(([a, b]) => `<button class="opt" data-f="${a}"><span><b>${a}</b><small>${b}</small></span>${ui.icon('next')}</button>`).join('')}</div>
      <div data-s2 hidden>${ui.steps(2, 2)}<p class="say xl" style="margin:48px 0 24px">How far back?</p>${[['This month', `${PAYMENTS.length} payments`], ['All time', `${MONTHS.length} months`]].map(([a, b]) => `<button class="opt" data-open="paywall"><span><b>${a}</b><small>${b}, on Premium</small></span>${ui.icon('next')}</button>`).join('')}<button class="opt" data-open="date-range"><span><b>Pick dates</b><small>From and to</small></span>${ui.icon('next')}</button><button class="go mt16" data-first>Change the file type (<span data-kind>CSV</span>)</button></div>`,
    mount(el) { const step = two => { el.querySelector('[data-s1]').hidden = two; el.querySelector('[data-s2]').hidden = !two; }; el.querySelectorAll('[data-f]').forEach(b => b.onclick = () => { el.querySelector('[data-kind]').textContent = b.dataset.f; step(true); }); el.querySelector('[data-first]').onclick = () => step(false); } },
]);

/* ---------- plan ---------- */
const PROFILE_PLAN = [['History', '3 months', 'All of it'], ['Splits', 'Limited', 'Unlimited'], ['Budgets', 'Overall', 'By category'], ['Trends and year view', '–', 'Yes'], ['Recurring detection', '–', 'Yes'], ['CSV export', '–', 'Yes']];
const profileUp = o => ui.btn('Upgrade to Premium', { kind: 'full', wide: 1, go: 'paywall', ...o });
const profileManage = () => `${ui.fact('Manage subscription', ui.icon('next', 1), { say: 'Opens the store page' })}${ui.fact('Restore purchases', ui.icon('next', 1), { say: 'No purchases found for this store account.' })}`;
/** Free against Premium, the same facts as the paywall and its comparison. */
function profilePlanPage(paid) {
  const yes = `<span role="img" aria-label="Included">${ui.icon('check', 1)}</span>`, no = '<span aria-label="Not included">−</span>';
  const rows = [['Home, payments and search', yes, yes], ['Automatic sorting', yes, yes], ['Insights, this and last month', yes, yes], ['One overall budget', yes, yes], ['History', '3 mo', 'All'], ['Trends and cash flow', no, yes], ['Year view', no, yes], ['Category budgets', no, yes], ['Recurring detection', no, yes], ['Data export', no, yes], ['Splits a day', '3 + 2', 'No limit']];
  const used = SPLITS.filter(s => s.day === TODAY && s.by === 'You').length;
  const use = (label, value) => `<div class="use"><span>${label}</span><b>${value}</b></div>`;
  const card = paid
    ? `<p class="b">Your plan</p><p class="say xl" style="margin-top:28px">Premium</p><p class="mt8" style="font-size:15px">Free trial until ${premiumENDS}, then ${money(premiumPRICE.y)} a year.</p><div class="mt16">${use('Splits today', `${used}, with no limit`)}${use('History', `All ${MONTHS.length} months`)}${use('Budgets', 'Any category')}</div>`
    : `<p class="b">Your plan</p><p class="say xl" style="margin-top:28px">Free</p><p class="mt8" style="font-size:15px">What you are using today.</p><div class="mt16">${use('Splits today', `${used} of 3`)}<div class="three" aria-hidden="true">${[0, 1, 2].map(i => `<i class="${i < used ? 'on' : ''}"></i>`).join('')}</div>${use('History', `3 of ${MONTHS.length} months`)}${use('Budgets', 'One overall')}</div>`;
  return `<div class="mt8">${profileSilk(paid ? '~Entertainment' : '~Rent', card)}</div>
    <div class="mt24"><div class="tr th"><span>What you get</span><span>${paid ? 'Free' : '<b class="b" style="color:var(--ink)">Yours</b>'}</span><span>${paid ? '<b class="b" style="color:var(--ink)">Yours</b>' : 'Premium'}</span></div>${rows.map(([t, a, b]) => `<div class="tr ${paid ? '' : 'mine'}"><span>${t}</span><span class="soft yours">${a}</span><span>${b}</span></div>`).join('')}</div>
    ${paid ? `<div class="mt24">${ui.btn('Manage subscription', { kind: 'full', wide: 1, say: 'Opens your store account' })}</div>`
      : `<div class="mt24">${profileUp()}</div><p class="s mid mt8">7 days free, then ${money(premiumPRICE.y)} a year or ${money(premiumPRICE.m)} a month.</p>`}
    <div class="mt12">${paid ? '' : ui.fact('Manage subscription', ui.icon('next', 1), { say: 'Opens your store account' })}${ui.fact('Restore purchases', ui.icon('next', 1), { say: paid ? 'Premium restored.' : 'No purchases found for this store account.' })}</div>`;
}
profileScreen('set-plan', 'Plan', [
  { name: 'Your plan', note: 'Says you are Free, and what Premium adds.',
    html: () => `${ui.top('Plan')}<p class="say xl mt16">Free</p><p class="p mt12">You are on the Free plan.</p>${ui.sec('Premium adds')}${['History beyond 3 months', 'Trends, cash flow and year view', 'Per-category budgets', 'Recurring and subscription detection', 'Unlimited splits'].map(t => `<div class="fx g12" style="min-height:48px;border-bottom:1px solid var(--line)">${ui.icon('check', 1)}<span>${t}</span></div>`).join('')}<div class="mt24">${profileUp()}</div><div class="mt16">${profileManage()}</div>` },
  { name: 'Premium door', note: 'Premium leads in colour, your plan sits below.',
    css: profileSilkCss + ` .psilk > div { min-height: 400px; }`,
    html: () => `${ui.top('Plan')}${profileSilk('~Entertainment', `<p>Fincy Premium</p><p class="say xl" style="margin-top:auto;padding-top:120px">See the whole story of your money</p><p class="mt12" style="font-size:15px">Every month, every category, and as many splits as you like.</p><div class="mt24">${profileUp({ kind: 'full' })}</div><p class="mt12 mid" style="font-size:13px">7 days free. Cancel anytime in your store account.</p>`)}<div class="mt24">${ui.fact('You are on', 'Free', { go: 'plan-compare' })}${profileManage()}</div>` },
  { name: 'Side by side', note: 'Free and Premium compared line by line.',
    css: `.tr { display: grid; grid-template-columns: 1fr 72px 88px; gap: 8px; align-items: center; min-height: 52px; border-bottom: 1px solid var(--line); font-size: 15px; } .tr > :not(:first-child) { text-align: right; } .th { min-height: 40px; border-bottom: 1.5px solid var(--ink); font-size: 13px; color: var(--soft); } .tr > :last-child { font-weight: 500; }`,
    html: () => `${ui.top('Plan')}<div class="tr th mt8"><span>What you get</span><span>Free, yours</span><span>Premium</span></div>${PROFILE_PLAN.map(([a, b, c]) => `<div class="tr"><span>${a}</span><span class="soft">${b}</span><span>${c}</span></div>`).join('')}<div class="mt24">${profileUp()}</div><div class="mt16">${profileManage()}</div>` },
  { name: 'One reason', note: 'One Premium reason at a time, swipe for the next.',
    css: `${profileCol} .x { margin-block: auto; padding-block: 24px; } .x > section { width: 310px; }`,
    html: () => `${ui.top('Plan')}<p class="soft">You are on Free. Swipe to see Premium.</p><div class="x">${[['All of it', 'History beyond 3 months, not just the latest.'], ['Trends', 'Cash flow and your year, month by month.'], ['Budgets', 'A limit for each category, not one for all.'], ['Repeats', 'Subscriptions found before they charge you.'], ['No limit', 'Split as often as you like.']].map(([a, b]) => `<section><p class="num" style="font-size:72px">${a}</p><p class="say m soft mt16">${b}</p></section>`).join('')}</div>
      <div class="grow">${profileUp()}<div class="fx bt mt8">${ui.btn('Restore purchases', { kind: 'text', say: 'No purchases found for this store account.' })}${ui.btn('Manage', { kind: 'text', say: 'Opens the store page' })}</div></div>` },
  { name: 'Card and table', note: 'Your plan and what you have used, on silk, then the whole comparison.',
    css: profileSilkCss + ` .psilk .use { display: flex; justify-content: space-between; gap: 12px; align-items: center; min-height: 44px; border-top: 1px solid var(--line); font-size: 15px; } .psilk .use b { font-weight: 500; text-align: right; font-feature-settings: 'tnum'; } .psilk .three { display: grid; grid-template-columns: repeat(3, 1fr); gap: 4px; margin: -4px 0 12px; } .psilk .three i { height: 4px; border-radius: 2px; background: var(--line); } .psilk .three i.on { background: var(--ink); }
      .tr { display: grid; grid-template-columns: minmax(0, 1fr) 56px 72px; gap: 8px; align-items: center; min-height: 44px; border-bottom: 1px solid var(--line); font-size: 15px; line-height: 1.25; } .tr > :not(:first-child) { display: flex; justify-content: flex-end; text-align: right; font-feature-settings: 'tnum'; } .tr > :nth-child(3) { font-weight: 500; } .th { min-height: 32px; border-color: var(--ink); font-size: 13px; color: var(--soft); } .th > :nth-child(3) { font-weight: 400; } .mine > .yours { color: var(--ink); font-weight: 500; }
      .demo { margin-top: 24px; border-top: 1px dashed var(--faint); padding-top: 8px; } .demo .seg { justify-content: center; gap: 32px; }`,
    html: () => `${ui.top('Plan')}${ui.panel('plan-free', profilePlanPage(false), true)}${ui.panel('plan-paid', profilePlanPage(true))}
      <div class="demo"><p class="s mid">Preview this page as</p>${ui.seg([{ label: 'Free', show: 'plan-free' }, { label: 'Premium member', show: 'plan-paid' }], 0)}</div>`,
    mount(el) { for (const b of el.querySelectorAll('[data-show]')) b.addEventListener('click', () => { el.scrollTop = 0; Silk.soon(); }); } },
]);

/* ---------- about ---------- */
const PROFILE_ABOUT = [['note', 'Terms of use', { go: 'terms' }], ['shield', 'Privacy policy', { say: 'Opens in your browser' }], ['file', 'Open-source licences', { say: 'Opens the licence list' }], ['help', 'Help', { go: 'help' }]];
const profileAboutRows = () => PROFILE_ABOUT.map(([i, t, o]) => ui.row({ tile: ui.tile({ icon: i }), title: t, chevron: 1, ...o })).join('');
profileScreen('set-about', 'About', [
  { name: 'Plain about', note: 'Version on top, the four links below.',
    html: () => `${ui.top('About')}<p class="say xl mt16">Fincy</p><p class="p mt12">Reads your bank messages on this phone and tells you where the money went.</p><div class="mt24">${ui.fact('Version', '1.0.0')}</div><div class="mt16">${profileAboutRows()}</div>` },
  { name: 'Imprint', note: 'The name large on colour, like a book cover.',
    css: profileSilkCss + ` .psilk > div { min-height: 340px; }`,
    html: () => `${ui.top('About')}${profileSilk('~Food', `<p>Made in India</p><p class="num" style="font-size:96px;margin-top:auto;padding-top:160px">Fincy</p><p class="mt12" style="font-size:15px">Your money, read on your phone. Version 1.0.0.</p>`)}<div class="mt16">${profileAboutRows()}</div>` },
  { name: 'Colophon', note: 'Build facts and legal pages as a ledger.',
    css: profileLedCss,
    html: () => `${ui.top('About')}${profileHead('This app')}${profileLed('Name', 'Fincy')}${profileLed('Version', '1.0.0')}${profileLed('Build', '1')}${profileLed('Language', 'English', { go: 'language' })}${profileHead('Read')}${PROFILE_ABOUT.map(([, t, o]) => profileLed(t, ui.icon('next', 1), o)).join('')}${profileHead('Promise')}<p class="p mt12">Fincy never makes a payment and never sees your UPI PIN.</p>` },
  { name: 'Version big', note: 'Just the version, huge, with links tucked below.',
    css: `${profileCol} .big { margin: auto 0; text-align: center; padding: 24px 0; }`,
    html: () => `${ui.top('About')}<div class="big"><p class="soft">Fincy</p><p class="num mt12" style="font-size:104px">1.0</p><p class="p mt16">Money, read on your phone.</p></div><div class="grow">${PROFILE_ABOUT.map(([, t, o]) => ui.fact(t, ui.icon('next', 1), o)).join('')}</div>` },
]);

/* ---------- delete account ---------- */
const PROFILE_GONE = ['Your account and sign-in', 'Your splits and their notes and photos', 'Your backup on our server', 'Payments, budgets and rules on this phone'];
const profileDel = o => ui.btn('Delete account', { kind: 'bad', open: 'dlg-delete-account', ...o });
const profileKeep = () => ui.btn('Keep my account', { kind: 'full', wide: 1, back: 1 });
const profileOwed = () => `${money(215000)} is still owed to you and you owe ${money(48000)}.`;
profileScreen('set-delete', 'Delete account', [
  { name: 'Clear list', note: 'What goes, what stays, and a nudge to settle first.',
    html: () => `${ui.top('Delete account')}<p class="say mt8">This cannot be undone</p>${ui.sec('Deleted for good')}${PROFILE_GONE.map(t => `<div class="fx g12" style="min-height:52px;border-bottom:1px solid var(--line)">${ui.icon('close', 1)}<span>${t}</span></div>`).join('')}<p class="p mt16">Friends keep their own copy of shared splits.</p><p class="p mt16">${profileOwed()}</p><div class="mt12">${ui.fact('Settle up first', 'Open splits', { go: 'splits' })}</div><div class="mt24">${profileDel({ wide: 1 })}</div>` },
  { name: 'Before you go', note: 'Leads with the money still open with friends.',
    html: () => `${ui.top('Delete account')}<div class="mt8">${ui.ask('Balance', `<p style="font-size:13px">Still open with friends</p><p class="num n60" style="padding-top:36px">${money(167000)}</p><p class="p mt8">${profileOwed()}</p><div class="mt16">${ui.btn('Settle up first', { kind: 'full', wide: 1, go: 'splits' })}</div>`)}</div>${ui.sec('Then this is deleted')}${PROFILE_GONE.map(t => `<p style="min-height:44px;display:flex;align-items:center;border-bottom:1px solid var(--line);font-size:15px">${t}</p>`).join('')}<p class="s mt12">Friends keep their own copy of shared splits.</p><div class="mt16">${ui.btn('Export my data', { wide: 1, go: 'set-export' })}</div><div class="mid mt8">${profileDel({ kind: 'bad' })}</div>` },
  { name: 'Loss ledger', note: 'Each thing, how much of it, and its fate.',
    css: `.tr { display: grid; grid-template-columns: 1fr 48px 76px; gap: 8px; align-items: center; min-height: 52px; border-bottom: 1px solid var(--line); font-size: 15px; } .tr > :not(:first-child) { text-align: right; } .th { min-height: 32px; border-bottom: 1.5px solid var(--ink); font-size: 13px; color: var(--soft); }`,
    html: () => `${ui.top('Delete account')}<div class="tr th mt8"><span>Yours</span><span>Count</span><span>Fate</span></div>${[['Payments this month', PAYMENTS.length], ['Bank accounts', BANKS.length], ['Budgets', BUDGETS.length], ['Splits', SPLITS.length], ['Groups', Object.keys(GROUPS).length]].map(([a, b]) => `<div class="tr"><span>${a}</span><span class="tn">${b}</span><span style="color:var(--danger)">Deleted</span></div>`).join('')}<div class="tr"><span>Friends’ copy of splits</span><span class="tn">${SPLITS.length}</span><span>Stays</span></div><p class="p mt16">${profileOwed()}</p><div class="mt12">${ui.fact('Settle up', 'Open splits', { go: 'splits' })}${ui.fact('Take a copy', 'Export', { go: 'set-export' })}</div><div class="mt24">${profileDel({ wide: 1 })}</div>` },
  { name: 'Type to delete', note: 'One warning, and you type the word to go on.',
    css: `${profileCol} .big { margin: auto 0; padding: 24px 0; } .word { width: 100%; font-size: 34px; font-weight: 300; letter-spacing: -.04em; outline: 0; border-bottom: 1.5px solid var(--ink); padding: 6px 0; } .word::placeholder { color: var(--faint); } .del:disabled { opacity: .42; }`,
    html: () => `${ui.top('Delete account')}<div class="big"><p class="say xl">Everything goes, for good</p><p class="p mt16">Account, splits, backup and what is on this phone. Friends keep their copy of shared splits.</p><p class="s" style="margin-top:40px">Type delete to go on</p><input class="word mt8" aria-label="Type delete" placeholder="delete" autocapitalize="off"></div><div class="grow">${profileKeep()}<div class="mid mt8">${profileDel({ kind: 'bad', off: 1, cls: 'del' })}</div></div>`,
    mount(el) { const i = el.querySelector('.word'), b = el.querySelector('.del'); i.oninput = () => { b.disabled = i.value.trim().toLowerCase() !== 'delete'; b.style.pointerEvents = ''; }; } },
]);
