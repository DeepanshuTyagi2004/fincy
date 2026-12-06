// DOM self-test for prototype.html#selftest. Run with selftest.sh (headless Chrome).
// Classic script, loaded after the prototype script: it only sees window.__fincy.
(() => {
  const $ = (s) => document.querySelector(s);
  const $$ = (s) => [...document.querySelectorAll(s)];
  const wait = (ms) => new Promise((r) => setTimeout(r, ms));
  const text = (s) => $(s).textContent.trim();
  const click = (s) => {
    const el = $(s);
    if (!el) throw new Error('missing element: ' + s);
    el.click();
  };
  const ok = (cond, msg) => { if (!cond) throw new Error(msg || 'assertion failed'); };

  const TESTS = [];
  const check = (name, fn) => TESTS.push({ name, fn });

  const setMotionFull = () => { // drops html.reduce and returns a function that puts it back; call that in a finally
    const h = document.documentElement, had = h.classList.contains('reduce');
    h.classList.remove('reduce');
    return () => { if (had) h.classList.add('reduce'); };
  };
  // ---- checks (later tasks append below) ----
  check('tab change shows insights', async () => {
    click('[data-go="insights"]'); await wait(50);
    ok($('[data-s="insights"]').classList.contains('show'), 'insights not shown');
    ok(!$('[data-s="home"]').classList.contains('show'), 'home still shown');
  });
  check('home Add opens add sheet and saves', async () => {
    click('[data-s="home"] [data-act="add"]'); await wait(50);
    ok($('#sh-add').classList.contains('on'), 'add sheet not open');
    for (const k of ['4', '8', '6']) click(`[data-key="${k}"]`);
    click('[data-act="save-add"]'); await wait(500);
    ok(!$('#sh-add').classList.contains('on'), 'sheet still open');
    ok(text('#tb') === 'Added ₹486', 'toast: ' + text('#tb'));
  });
  check('split page save raises get-back total', async () => {
    click('[data-s="home"] [data-act="split"]'); await wait(50);
    click('[data-act="save-split"]'); await wait(1600);
    ok($('#owed').dataset.count === '4050', 'owed ' + $('#owed').dataset.count);
  });
  check('plus opens chooser with 3 newest payments', async () => {
    click('#fab'); await wait(50);
    ok($('#chooser').classList.contains('on'), 'chooser closed');
    ok($('#scrim').classList.contains('on') && $('#fab').classList.contains('open'), 'scrim or fab');
    ok($('#fab').getAttribute('aria-label') === 'Close', 'fab label');
    const ids = $$('#chooser .paychip').map((b) => b.dataset.pay);
    ok(ids.join() === 'swiggy,bescom,rajesh', 'chips ' + ids);
  });
  check('scrim and fab close chooser', async () => {
    click('#fab'); await wait(50); click('#scrim'); await wait(50);
    ok(!$('#chooser').classList.contains('on') && !$('#fab').classList.contains('open'), 'scrim close');
    click('#fab'); await wait(50); click('#fab'); await wait(50);
    ok(!$('#chooser').classList.contains('on'), 'fab close');
  });
  check('add expense pill opens add sheet', async () => {
    click('#fab'); await wait(50); click('[data-act="add-new"]'); await wait(50);
    ok($('#sh-add').classList.contains('on') && !$('#chooser').classList.contains('on'), 'state');
  });
  check('plus closes an open sheet', async () => {
    click('[data-s="home"] [data-act="add"]'); await wait(50); click('#fab'); await wait(50);
    ok(!$('#sh-add').classList.contains('on') && !$('#chooser').classList.contains('on'), 'state');
  });
  check('chooser opens on every tab', async () => {
    for (const t of ['insights', 'budgets', 'splits', 'home']) {
      click(`[data-go="${t}"]`); await wait(50); click('#fab'); await wait(50);
      ok($('#chooser').classList.contains('on'), 'closed on ' + t); click('#scrim'); await wait(50);
    }
  });
  const openFromChooser = async (sel) => { click('#fab'); await wait(50); click(sel); await wait(50); };
  check('split pill opens step 1 with found payments', async () => {
    await openFromChooser('[data-act="split-new"]');
    ok($('#sh-new-split').classList.contains('on') && $('#sh-new-split').dataset.step === '1', 'step');
    ok($$('#sh-new-split .payrow').length === 6, 'rows');
    ok(text('.payrow[data-pay="bescom"]').includes('Usually with Flat 302'), 'hint');
    ok($('[data-act="sp-back"]').hidden, 'back button shown on step 1');
  });
  check('chip opens step 2 with that payment', async () => {
    await openFromChooser('.paychip[data-pay="bescom"]');
    ok($('#sh-new-split').dataset.step === '2', 'step');
    ok(text('#spTitle') === 'Split ₹3,240 · BESCOM electricity', text('#spTitle'));
  });
  check('row to step 2 and back to step 1', async () => {
    await openFromChooser('[data-act="split-new"]');
    click('.payrow[data-pay="uber"]'); await wait(50);
    ok($('#sh-new-split').dataset.step === '2' && text('#spTitle') === 'Split ₹380 · Uber', 'forward');
    click('[data-act="sp-back"]'); await wait(50);
    ok($('#sh-new-split').dataset.step === '1', 'back');
  });
  check('typed amount with note', async () => {
    await openFromChooser('[data-act="split-new"]');
    click('[data-act="sp-type"]'); await wait(50);
    ok($('[data-act="sp-amount-next"]').disabled, 'Next not disabled while amount empty');
    for (const k of ['0', '1', '0', '0', '0']) click(`[data-spkey="${k}"]`);
    $('#spNote').value = 'Dinner'; click('[data-act="sp-amount-next"]'); await wait(50);
    ok(text('#spTitle') === 'Split ₹1,000 · Dinner', text('#spTitle'));
  });
  check('row tap inside open sheet animates the step change', async () => {
    await openFromChooser('[data-act="split-new"]');
    const html = document.documentElement;
    html.classList.remove('reduce');
    try {
      click('.payrow[data-pay="uber"]');
      ok($('#sh-new-split').dataset.step === '2', 'step must be 2 at once');
      ok($('#sh-new-split').getAnimations({ subtree: true }).length > 0, 'row tap did not animate the step change');
    } finally { html.classList.add('reduce'); }
  });
  check('typed entry after back starts clean', async () => {
    await openFromChooser('[data-act="split-new"]');
    click('.payrow[data-pay="uber"]'); await wait(50);
    click('[data-act="sp-back"]'); await wait(50);
    click('[data-act="sp-type"]'); await wait(50);
    ok($('[data-act="sp-amount-next"]').disabled, 'typed entry kept the earlier payment amount');
    for (const k of ['5', '0']) click(`[data-spkey="${k}"]`);
    $('#spNote').value = ''; click('[data-act="sp-amount-next"]'); await wait(50);
    ok(text('#spTitle') === 'Split ₹50 · Cash', 'title: ' + text('#spTitle'));
  });
  check('nav tab closes an open chooser', async () => {
    click('#fab'); await wait(50);
    click('[data-go="insights"]'); await wait(50);
    ok(!$('#chooser').classList.contains('on'), 'chooser stayed open after nav tab tap');
  });
  const openPay = (id) => openFromChooser(`.paychip[data-pay="${id}"]`);
  const on = (sel) => $(sel).classList.contains('on');
  check('bescom preselects Flat 302', async () => {
    await openPay('bescom');
    ok(on('.grp[data-grp="flat"]') && ['rohan', 'priya', 'kabir'].every((p) => on(`.person[data-person="${p}"]`)), 'selection');
    ok(text('#spSum') === '4 people · ₹810 each', text('#spSum'));
    ok(!$('[data-act="sp-save"]').disabled, 'save disabled');
  });
  check('swiggy starts empty', async () => {
    await openPay('swiggy');
    ok(text('#spSum') === 'Pick people to split with', text('#spSum'));
    ok($('[data-act="sp-save"]').disabled && $('[data-act="sp-adjust"]').disabled, 'buttons enabled');
  });
  check('people without a group offer save as group', async () => {
    await openPay('swiggy'); click('.person[data-person="rohan"]'); click('.person[data-person="priya"]'); await wait(50);
    ok(text('#spSum') === '3 people · ₹162 each', text('#spSum'));
    ok(!$('#spSaveGroup').hidden, 'save-as-group hidden');
  });
  check('editing people clears the group', async () => {
    await openPay('bescom'); click('.person[data-person="dev"]'); await wait(50);
    ok(!on('.grp[data-grp="flat"]') && text('#spSum') === '5 people · ₹648 each', text('#spSum'));
  });
  check('group chip selects members, paise shown', async () => {
    await openPay('swiggy'); click('.grp[data-grp="goa"]'); await wait(50);
    ok(text('#spSum') === '5 people · ₹97.20 each', text('#spSum'));
  });
  check('search by name and by phone digits', async () => {
    await openPay('swiggy');
    const s = $('#spSearch'); s.value = 'pri'; s.dispatchEvent(new Event('input')); await wait(50);
    const shown = $$('.person').filter((b) => !b.hidden).map((b) => b.dataset.person);
    ok(shown.join() === 'priya', 'name: ' + shown);
    s.value = '01001'; s.dispatchEvent(new Event('input')); await wait(50);
    ok($$('.person').filter((b) => !b.hidden).map((b) => b.dataset.person).join() === 'rohan', 'phone');
  });
  check('no contacts prompt on open', async () => {
    await openPay('bescom'); ok($('#sysPrompt').hidden, 'prompt shown before tap');
  });
  check('contacts allowed', async () => {
    await openPay('swiggy'); click('[data-act="sp-allow"]'); await wait(50);
    ok(!$('#sysPrompt').hidden, 'prompt hidden'); click('[data-act="sys-allow"]'); await wait(50);
    ok($$('.contact').length === 5 && text('#spContacts').includes('Not on Fincy yet · invite by SMS'), 'contacts');
    click('.contact'); await wait(50); ok(text('#spSum').startsWith('2 people'), text('#spSum'));
  });
  check('home avatar is my orb', async () => {
    const o = $('[data-s="home"] .hdr .av .orb');
    ok(o && o.dataset.orb === 'me', 'no orb in home avatar');
  });
  check('split page people and group stacks are orbs', async () => {
    ok($$('[data-s="split"] .prow .av .orb').length === 4, 'prow orbs');
    ok($$('#groups .stack .orb').length >= 3, 'stack orbs');
  });
  check('contacts and share rows show orbs with the same hue per person', async () => {
    await openPay('swiggy'); click('[data-act="sp-allow"]'); await wait(50); click('[data-act="sys-allow"]'); await wait(50);
    const orbs = $$('#sh-new-split .contact .orb');
    ok(orbs.length === 5 && $$('#sh-new-split .person .orb').length >= 5, 'no orbs in split sheet');
    const hue = window.__fincy.orbHue;
    ok(orbs.every((o) => hue(o.dataset.orb) === hue(o.dataset.orb) && o.classList.contains('css') === !window.__fincy.Orbs.gl), 'orb hue or mount state');
    ok(new Set(orbs.map((o) => o.dataset.orb)).size === 5, 'contact orb ids not distinct');
    ok(window.__fincy.Orbs.contexts <= 1, 'more than one WebGL context');
  });
  check('phone number fallback', async () => {
    await openPay('swiggy'); click('[data-act="sp-allow"]'); await wait(50); click('[data-act="sys-deny"]'); await wait(50);
    const p = $('#spPhone'); p.value = '12345'; click('[data-act="sp-add-phone"]'); await wait(50);
    ok(text('#spPhoneErr') === 'Enter a 10-digit mobile number', 'error');
    p.value = '+91 98765 43210'; click('[data-act="sp-add-phone"]'); await wait(50);
    ok(text('#sh-new-split').includes('+91 98765 43210') && text('#spSum').startsWith('2 people'), 'added');
    p.value = '0 98765 43211'; click('[data-act="sp-add-phone"]'); await wait(50);
    ok(text('#spPhoneErr') === '' && text('#sh-new-split').includes('+91 98765 43211') && text('#spSum').startsWith('3 people'), 'leading 0 and spaces in a phone number are accepted');
  });
  check('new group button', async () => {
    await openPay('bescom'); click('[data-act="sp-newgroup"]'); await wait(50);
    ok(!on('.grp[data-grp="flat"]') && $('[data-act="sp-savegroup"]').getAttribute('aria-pressed') === 'true' && !$('#spGroupName').hidden, 'state');
  });
  const setShares = async (vals) => { for (const [w, v] of Object.entries(vals)) { const i = $(`[data-share="${w}"]`); i.value = v; i.dispatchEvent(new Event('input')); } await wait(50); };
  check('adjust shares shows equal rows', async () => {
    await openPay('bescom'); click('[data-act="sp-adjust"]'); await wait(50);
    ok($('#sh-new-split').dataset.step === '3' && $$('.sharerow').length === 4, 'rows');
    ok($$('.sharerow').every((r) => r.textContent.includes('₹810')), 'amounts');
  });
  check('exact must add up', async () => {
    await openPay('bescom'); click('[data-act="sp-adjust"]'); click('[data-spmode="ex"]'); await wait(50);
    await setShares({ me: 1000, rohan: 1000, priya: 1000, kabir: 240 });
    ok(text('#spLeft') === 'Adds up' && !$('[data-act="sp-save"]').disabled, 'balanced');
    await setShares({ kabir: 200 }); ok(text('#spLeft') === '₹40 left to assign' && $('[data-act="sp-save"]').disabled, text('#spLeft'));
    await setShares({ kabir: 300 }); ok(text('#spLeft') === '₹60 over', text('#spLeft'));
  });
  check('percent must reach 100', async () => {
    await openPay('bescom'); click('[data-act="sp-adjust"]'); click('[data-spmode="pc"]'); await wait(50);
    await setShares({ me: 25, rohan: 25, priya: 25, kabir: 20 });
    ok(text('#spLeft') === '5% left' && $('[data-act="sp-save"]').disabled, text('#spLeft'));
  });
  check('equal remainder goes to you', async () => {
    await openFromChooser('[data-act="split-new"]'); click('[data-act="sp-type"]');
    for (const k of ['1', '0', '0', '0']) click(`[data-spkey="${k}"]`);
    click('[data-act="sp-amount-next"]'); click('.person[data-person="rohan"]'); click('.person[data-person="priya"]');
    click('[data-act="sp-adjust"]'); await wait(50);
    ok(text('.sharerow[data-who="me"]').includes('₹333.34') && text('.sharerow[data-who="rohan"]').includes('₹333.33'), 'shares');
  });
  check('save from step 2', async () => {
    await openPay('bescom'); click('[data-act="sp-save"]'); await wait(1600);
    ok(!$('#sh-new-split').classList.contains('on'), 'sheet open');
    ok(text('#tb') === 'Split saved in Flat 302' && text('#ts') === 'Rohan, Priya +1 owe you ₹810', text('#tb') + ' / ' + text('#ts'));
    ok($('#owed').dataset.count === '4050' && $('#sugg').style.display === 'none', 'totals');
  });
  check('save as a new group', async () => {
    await openPay('swiggy'); click('.person[data-person="rohan"]'); click('.person[data-person="priya"]');
    click('[data-act="sp-savegroup"]'); await wait(50);
    ok($('[data-act="sp-save"]').disabled, 'new group needs a name');
    $('#spGroupName').value = 'Movie night'; $('#spGroupName').dispatchEvent(new Event('input'));
    click('[data-act="sp-save"]'); await wait(1600);
    ok(text('#tb') === 'Split saved in Movie night' && text('#ts') === 'Rohan and Priya owe you ₹162', text('#ts'));
    ok(text('#groups').includes('Movie night'), 'group row');
  });
  check('paid by someone else', async () => {
    await openPay('swiggy'); click('.person[data-person="rohan"]'); click('.person[data-person="priya"]');
    click('[data-act="sp-adjust"]'); click('[data-paid="rohan"]'); click('[data-act="sp-save"]'); await wait(1600);
    ok(text('#ts') === 'You owe Rohan ₹162' && $('#owe').dataset.count === '512', text('#ts'));
  });
  check('typed number of a known person selects them', async () => {
    await openPay('swiggy'); click('[data-act="sp-allow"]'); await wait(50); click('[data-act="sys-deny"]'); await wait(50);
    $('#spPhone').value = '98765 01001'; click('[data-act="sp-add-phone"]'); await wait(50);
    ok(on('.person[data-person="rohan"]') && !$('.person[data-person^="ph"]') && text('#spSum').startsWith('2 people'), text('#spSum'));
    $('#spPhone').value = '12345'; click('[data-act="sp-add-phone"]'); await wait(50);
    ok(text('#spPhoneErr') !== '', 'error shown');
    $('#spPhone').dispatchEvent(new Event('input')); ok(text('#spPhoneErr') === '', 'error not cleared on edit');
  });
  check('back from step 3 keeps payer when saving', async () => {
    await openPay('swiggy'); click('.person[data-person="rohan"]'); click('.person[data-person="priya"]');
    click('[data-act="sp-adjust"]'); click('[data-paid="rohan"]'); click('[data-act="sp-back"]'); await wait(50);
    ok(text('#spSum') === 'Paid by Rohan · 3 people · ₹162 each', text('#spSum'));
    click('[data-act="sp-save"]'); await wait(1600);
    ok(text('#ts') === 'You owe Rohan ₹162' && $('#owe').dataset.count === '512' && $('#owed').dataset.count === '1620', text('#ts'));
  });
  check('back from step 3 keeps exact shares', async () => {
    await openPay('swiggy'); click('.person[data-person="rohan"]'); click('.person[data-person="priya"]');
    click('[data-act="sp-adjust"]'); click('[data-spmode="ex"]'); await wait(50);
    await setShares({ me: 100, rohan: 200, priya: 186 });
    click('[data-act="sp-back"]'); await wait(50);
    ok(text('#spSum') === '3 people · custom shares', text('#spSum'));
    click('[data-act="sp-save"]'); await wait(1600);
    ok(text('#ts') === 'Rohan and Priya owe you ₹386 in all', text('#ts'));
  });
  check('equal remainder goes to the payer', async () => {
    await openFromChooser('[data-act="split-new"]'); click('[data-act="sp-type"]');
    for (const k of ['1', '0', '0', '0']) click(`[data-spkey="${k}"]`);
    click('[data-act="sp-amount-next"]'); click('.person[data-person="rohan"]'); click('.person[data-person="priya"]');
    click('[data-act="sp-adjust"]'); click('[data-paid="rohan"]'); await wait(50);
    ok(text('.sharerow[data-who="rohan"]').includes('₹333.34') && text('.sharerow[data-who="me"]').includes('₹333.33'), 'shares');
  });
  check('negative share is invalid', async () => {
    await openPay('bescom'); click('[data-act="sp-adjust"]'); click('[data-spmode="ex"]'); await wait(50);
    await setShares({ me: 1700, rohan: 1000, priya: 1000, kabir: -460 });
    ok(text('#spLeft') === "Shares can't be negative" && $('[data-act="sp-save"]').disabled, text('#spLeft'));
  });
  check('new session during save window is clean', async () => {
    await openPay('bescom'); click('[data-act="sp-save"]'); await wait(700);
    click('.payrow[data-pay="uber"]'); await wait(900);
    ok($('#sh-new-split').classList.contains('on') && $('#sh-new-split').dataset.step === '2', 'sheet closed on new session');
    ok(!$('[data-act="sp-save"]').classList.contains('done'), 'save still morphed');
  });
  check('closing mid-save still commits the split', async () => {
    await openPay('bescom'); click('[data-act="sp-save"]'); await wait(60); click('#scrim'); await wait(1600);
    ok(!$('#sh-new-split').classList.contains('on'), 'sheet open');
    ok($('#owed').dataset.count === '4050' && text('#tb') === 'Split saved in Flat 302', $('#owed').dataset.count + ' / ' + text('#tb'));
    ok($('#sugg').style.display === 'none', 'sugg');
  });
  const cssVar = (el, v) => getComputedStyle(el).getPropertyValue(v).trim();
  check('light tokens and ink scope', async () => {
    document.documentElement.dataset.theme = 'light'; await wait(50);
    ok(cssVar(document.documentElement, '--bg') === '#EFEFEC', 'bg ' + cssVar(document.documentElement, '--bg'));
    ok(cssVar(document.documentElement, '--dm-on') === '#A3A3AA', 'dm-on');
    ok(cssVar($('.hero-wrap'), '--text') === '#111113', 'hero on light tokens ' + cssVar($('.hero-wrap'), '--text'));
    ok(getComputedStyle($('.art-wrap')).display !== 'none' && $('[data-s="home"] .art-wrap'), 'art-wrap hidden in light');
    ok($$('[data-s="home"] .ink').length === 0 && !$('.home-band') && !$('.hero-art'), 'no ink on Home');
    ok($$('[data-s="split"] .ink').length === 1, 'one ink on Split');
    ok(getComputedStyle($('.hero')).backgroundColor === 'rgba(255, 255, 255, 0.66)', 'light hero glass ' + getComputedStyle($('.hero')).backgroundColor);
    ok(getComputedStyle($('.status')).color === 'rgb(17, 17, 19)', 'status on home ' + getComputedStyle($('.status')).color);
    click('[data-go="insights"]'); await wait(50);
    ok(getComputedStyle($('.status')).color === 'rgb(17, 17, 19)', 'status on insights ' + getComputedStyle($('.status')).color);
    click('[data-go="home"]'); await wait(50);
    ok(getComputedStyle($('.status')).color === 'rgb(17, 17, 19)', 'status back on home');
    document.documentElement.dataset.theme = 'dark';
  });
  check('dark home unchanged structure', async () => {
    ok(getComputedStyle($('.art-wrap')).display !== 'none' && !$('.hero-art'), 'dark');
    ok($$('[data-s="home"] .ink').length === 0 && !$('.home-band'), 'dark home structure');
  });
  check('changing people resets custom shares and keeps the payer', async () => {
    await openPay('swiggy'); click('.person[data-person="rohan"]'); click('.person[data-person="priya"]');
    click('[data-act="sp-adjust"]'); click('[data-spmode="ex"]'); click('[data-paid="rohan"]'); click('[data-act="sp-back"]'); await wait(50);
    click('.person[data-person="priya"]'); await wait(50);
    ok(text('#spSum') === 'Paid by Rohan · 2 people · ₹243 each', text('#spSum'));
    ok(!$('[data-act="sp-save"]').disabled, 'save disabled');
    click('[data-act="sp-adjust"]'); click('[data-spmode="ex"]'); click('[data-act="sp-back"]'); await wait(50);
    click('.person[data-person="rohan"]'); await wait(50);
    ok(!text('#spSum').includes('custom') && !text('#spSum').includes('Paid by'), text('#spSum'));
  });
  check('split page adds to the running total', async () => {
    await openPay('swiggy'); click('.person[data-person="rohan"]'); click('.person[data-person="priya"]');
    click('[data-act="sp-save"]'); await wait(1600);
    ok($('#owed').dataset.count === '1944', 'after swiggy ' + $('#owed').dataset.count);
    click('[data-s="home"] [data-act="split"]'); await wait(50);
    click('[data-act="save-split"]'); await wait(1600);
    ok($('#owed').dataset.count === '4374' && text('#owed') === '+₹4,374', $('#owed').dataset.count + ' / ' + text('#owed'));
  });
  check('totals with paise render the same after save and after a tab change', async () => {
    await openFromChooser('[data-act="split-new"]'); click('[data-act="sp-type"]');
    for (const k of ['1', '0', '0', '0']) click(`[data-spkey="${k}"]`);
    click('[data-act="sp-amount-next"]'); click('.person[data-person="rohan"]'); click('.person[data-person="priya"]');
    click('[data-act="sp-save"]'); await wait(1600);
    ok(text('#owed') === '+₹2,286.66', 'after save: ' + text('#owed'));
    click('[data-go="splits"]'); await wait(50);
    ok(text('#owed') === '+₹2,286.66' && $('#owed').dataset.paise === '1', 'after tab: ' + text('#owed'));
    click('[data-go="home"]'); await wait(50); click('[data-go="splits"]'); await wait(50);
    ok(text('#owed') === '+₹2,286.66', 'after second tab: ' + text('#owed'));
  });
  check('a split payment is not offered again', async () => {
    await openPay('bescom'); click('[data-act="sp-save"]'); await wait(1600);
    click('#fab'); await wait(50);
    const chips = $$('#chooser .paychip').map((b) => b.dataset.pay).join();
    ok(chips === 'swiggy,rajesh,bluetokai', 'chips ' + chips);
    click('[data-act="split-new"]'); await wait(50);
    const r = $('.payrow[data-pay="bescom"]');
    ok(r.disabled && r.textContent.includes('Split · Flat 302'), 'row: ' + r.textContent);
    click('.payrow[data-pay="bescom"]'); await wait(50);
    ok($('#sh-new-split').dataset.step === '1', 'split row opened step 2');
  });
  check('chooser actions sit inside the card', async () => {
    ok($$('#chooser .ch-card [data-act="split-new"], #chooser .ch-card [data-act="add-new"]').length === 2, 'actions outside the card');
  });
  check('nav stays lifted until the scrim has faded', async () => {
    click('#fab'); await wait(50); click('#scrim'); await wait(100);
    ok($('#nav').classList.contains('lift'), 'lift dropped too early');
    await wait(400);
    ok(!$('#nav').classList.contains('lift'), 'lift never dropped');
    click('#fab'); await wait(50); click('#scrim'); await wait(100); click('#fab'); await wait(400);
    ok($('#nav').classList.contains('lift'), 'lift dropped while the chooser is open');
  });
  check('search finds people outside the top five', async () => {
    await openPay('swiggy');
    const s = $('#spSearch'); s.value = 'sana'; s.dispatchEvent(new Event('input')); await wait(50);
    ok($$('.person').filter((b) => !b.hidden).map((b) => b.dataset.person).join() === 'sana', 'sana');
    ok($('#spNone').hidden, 'none shown');
    s.value = 'zzzz'; s.dispatchEvent(new Event('input')); await wait(50);
    ok(!$('#spNone').hidden && text('#spNone') === 'No one found · try a phone number', 'no message');
    s.value = 'vik'; s.dispatchEvent(new Event('input')); await wait(50);
    click('.person[data-person="vikram"]'); s.value = ''; s.dispatchEvent(new Event('input')); await wait(50);
    click('.person[data-person="vikram"]'); await wait(50);
    ok($('.person[data-person="vikram"]') && !on('.person[data-person="vikram"]'), 'mis-tap cannot be undone');
  });
  check('step 2 says why Save is off', async () => {
    await openPay('bescom'); click('[data-act="sp-adjust"]'); click('[data-spmode="ex"]'); await wait(50);
    await setShares({ kabir: 200 }); click('[data-act="sp-back"]'); await wait(50);
    ok($('[data-act="sp-save"]').disabled && text('#spSum') === "Shares don't add up · adjust shares", text('#spSum'));
  });
  check('tapping the current mode keeps typed shares', async () => {
    await openPay('bescom'); click('[data-act="sp-adjust"]'); click('[data-spmode="ex"]'); await wait(50);
    await setShares({ kabir: 200 }); click('[data-spmode="ex"]'); await wait(50);
    ok($('[data-share="kabir"]').value === '200', 'shares wiped: ' + $('[data-share="kabir"]').value);
  });
  check('paid by someone else with a zero share', async () => {
    await openPay('swiggy'); click('.person[data-person="rohan"]'); click('.person[data-person="priya"]');
    click('[data-act="sp-adjust"]'); click('[data-spmode="ex"]'); await wait(50);
    await setShares({ me: 0, rohan: 243, priya: 243 }); click('[data-paid="rohan"]'); click('[data-act="sp-save"]'); await wait(1600);
    ok(text('#ts') === 'Nothing for you to pay' && $('#owe').dataset.count === '350', text('#ts') + ' / ' + $('#owe').dataset.count);
  });
  // ---- insights dot pies ----
  const openInsights = async () => { click('[data-go="insights"]'); await wait(50); };
  const ring = (p) => { // ring dots of one pie, in pie-local px around its centre
    const r = +p.dataset.r, dots = [...p.querySelectorAll('.dots circle')].map((c) => ({ d: Math.hypot(+c.getAttribute('cx') - (r + 1), +c.getAttribute('cy') - (r + 1)), lit: c.classList.contains('lit') }));
    return { r, dots, rows: [7, 12.5].map((off) => dots.filter((c) => Math.abs(c.d - (r + off)) < 1.5)) };
  };
  check('spent shows six pies, a month total, and the food ring is lit to 28% in two rows outside the circle', async () => {
    await openInsights();
    const pies = $$('#pies .pie');
    ok(pies.length === 6, 'pies ' + pies.length);
    ok($('#pies').getAttribute('role') === 'group' && $('#pies').getAttribute('aria-label') === 'Spending by category', 'group label');
    ok(text('#dcard .pdh .cap') === 'Spent in December' && text('#dcard .pdh .v') === '₹42,380' && text('#dcard .pdh > .cap') === '6 categories', text('#dcard .pdh'));
    const g = ring(pies[0]);
    ok(g.dots.every((c) => c.d > g.r), 'every ring dot sits outside the circle');
    ok(g.rows[0].length > 20 && g.rows[1].length > g.rows[0].length && g.rows[0].length + g.rows[1].length === g.dots.length, 'two rows ' + g.rows.map((x) => x.length));
    g.rows.forEach((row, k) => { const lit = row.filter((c) => c.lit).length; ok(Math.abs(lit - row.length * 0.28) <= 1, `row ${k} lit ${lit} of ${row.length}`); });
    ok(text('#catRead .m b') === 'Food & dining' && text('#catRead .x b') === '₹11,866', text('#catRead'));
    ok(text('#catRead .m span') === '28% of December' && text('#catRead .pchg') === '↑ 12% vs Nov', text('#catRead'));
    ok(pies[0].classList.contains('on') && $$('#pies .pie.on').length === 1, 'largest selected');
  });
  check('pies and their rings do not overlap, stay in the card, are centred and sized by share (spent and received)', async () => {
    await openInsights();
    for (const set of ['spent', 'received']) {
      if (set === 'received') { click('#itabs [data-tab="received"]'); await wait(50); }
      const g = $$('#pies .pie').map((p) => ({ x: +p.dataset.cx, y: +p.dataset.cy, r: +p.dataset.r }));
      for (let i = 0; i < g.length; i++) for (let j = i + 1; j < g.length; j++) {
        const d = Math.hypot(g[i].x - g[j].x, g[i].y - g[j].y);
        ok(d >= g[i].r + g[j].r + 20, `${set} pies ${i} and ${j} too close: ${d.toFixed(1)} < ${(g[i].r + g[j].r + 20).toFixed(1)}`);
      }
      ok(g.every((c) => c.x - c.r - 15 >= -0.5 && c.y - c.r - 15 >= -0.5 && c.x + c.r + 15 <= 318.5 && c.y + c.r + 15 <= 306.5), set + ' circles and rings inside the box');
      ok(g.every((c) => c.r >= 28) && g[0].r > g[1].r && g[1].r >= g[2].r, set + ' sizes follow share, minimum 28');
      const l = Math.min(...g.map((c) => c.x - c.r)), rt = 318 - Math.max(...g.map((c) => c.x + c.r)), t = Math.min(...g.map((c) => c.y - c.r)), bt = 306 - Math.max(...g.map((c) => c.y + c.r));
      ok(Math.abs(l - rt) <= 4 && Math.abs(t - bt) <= 4, `${set} cluster centred: ${l.toFixed(1)}/${rt.toFixed(1)} ${t.toFixed(1)}/${bt.toFixed(1)}`);
    }
  });
  check('every pie has at least one lit dot, dots outside, lit to share (received too)', async () => {
    await openInsights(); click('#itabs [data-tab="received"]'); await wait(50);
    ok(text('#dcard .pdh .cap') === 'Received in December' && text('#dcard .pdh .v') === '₹85,000', text('#dcard .pdh'));
    const shares = [88, 4, 3, 2, 2, 1];
    $$('#pies .pie').forEach((p, i) => {
      const g = ring(p);
      ok(g.dots.filter((c) => c.lit).length >= 1, 'pie ' + i + ' has a lit dot');
      ok(g.dots.every((c) => c.d > g.r), 'pie ' + i + ' dots outside');
      g.rows.forEach((row) => ok(Math.abs(row.filter((c) => c.lit).length - row.length * shares[i] / 100) <= 1, `pie ${i} lit to share`));
    });
  });
  check('selected pie has teal lit dots and no border; other lit dots are ink', async () => {
    await openInsights(); click('.pie[data-cat="1"]'); await wait(50);
    const fill = (i, sel) => getComputedStyle($('.pie[data-cat="' + i + '"] .dots circle' + sel)).fill;
    ok(fill(1, '.lit') !== fill(0, '.lit'), 'selected dots differ from ink dots');
    ok(fill(0, '.lit') !== fill(0, ':not(.lit)'), 'lit differs from unlit');
    ok(getComputedStyle($('.pie[data-cat="1"]')).borderTopColor === 'rgba(0, 0, 0, 0)', 'selected has no visible border');
  });
  check('rent pie selects rent and only one pie is on', async () => {
    await openInsights(); click('.pie[data-cat="1"]'); await wait(50);
    ok(text('#catRead .m b') === 'Rent' && text('#catRead .x b') === '₹10,171', text('#catRead'));
    ok(text('#catRead .m span') === '24% of December' && text('#catRead .pchg') === '→ 0% vs Nov', text('#catRead'));
    ok($('.pie[data-cat="1"]').classList.contains('on') && $$('#pies .pie.on').length === 1, 'only rent on');
  });
  check('received has six pies and selects salary; back to spent restores food', async () => {
    await openInsights(); click('#itabs [data-tab="received"]'); await wait(50);
    ok($$('#pies .pie').length === 6, 'pies');
    ok(text('#catRead .m b') === 'Salary' && text('#catRead .x b') === '₹74,800' && text('#catRead .m span') === '88% of December', text('#catRead'));
    ok($('.pie[data-cat="0"]').classList.contains('on') && +$('.pie[data-cat="0"]').dataset.r > 55, 'salary big and on');
    click('#itabs [data-tab="spent"]'); await wait(50);
    ok($$('#pies .pie').length === 6 && text('#catRead .m b') === 'Food & dining' && text('#dcard .pdh .v') === '₹42,380', 'back to spent');
  });
  check('pies are described for screen readers', async () => {
    await openInsights();
    ok($('.pie[data-cat="0"]').getAttribute('aria-label') === 'Food & dining, 28%, ₹11,866', $('.pie[data-cat="0"]').getAttribute('aria-label'));
    ok($$('#pies .pie').every((p) => p.tagName === 'BUTTON'), 'buttons');
  });
  check('reduced motion: the pies have no running animation', async () => {
    ok(document.documentElement.classList.contains('reduce'), 'reduce on');
    await openInsights(); click('.pie[data-cat="1"]'); await wait(50);
    const all = [$('#pies'), ...$$('#pies *')];
    ok(all.every((n) => n.getAnimations().length === 0), 'running animations');
    ok($$('#pies .pie').every((p) => getComputedStyle(p).animationName === 'none' && getComputedStyle(p).opacity === '1'), 'pies visible at once');
    ok($$('#pies .dots circle.lit').every((c) => getComputedStyle(c).animationName === 'none' && getComputedStyle(c).opacity === '1'), 'dots visible at once');
  });
  check('old split page does not add BESCOM again after the new flow', async () => {
    await openFromChooser('.paychip[data-pay="bescom"]');
    click('[data-act="sp-save"]'); await wait(1600);
    const after = $('#owed').dataset.count;
    click('[data-s="home"] [data-act="split"]'); await wait(50);
    click('[data-act="save-split"]'); await wait(1600);
    ok($('#owed').dataset.count === after, 'owed ' + after + ' -> ' + $('#owed').dataset.count);
  });
  check('old split page records BESCOM as split', async () => {
    click('[data-s="home"] [data-act="split"]'); await wait(50);
    click('[data-act="save-split"]'); await wait(1600);
    ok($('#owed').dataset.count === '4050', 'owed ' + $('#owed').dataset.count);
    ok($('#sugg').style.display === 'none', 'sugg hidden');
    click('#fab'); await wait(50);
    ok(!$('.paychip[data-pay="bescom"]'), 'bescom still offered');
  });
  check('orb hue is stable and seeded', async () => {
    const { orbHue } = window.__fincy;
    ok(orbHue('rohan') === orbHue('rohan'), 'unstable');
    ok(orbHue('me') === 'violet', 'me not violet');
    ok(orbHue('guest') === 'pearl', 'guest not pearl');
    ok(new Set(['rohan', 'priya', 'kabir', 'meera', 'dev', 'sana', 'tanvi', 'vikram'].map(orbHue)).size >= 4, 'hues not spread');
  });
  check('orb markup has canvas and glass skin', async () => {
    const box = document.createElement('div'); box.innerHTML = window.__fincy.orb('rohan', 40, { label: 'Rohan Mehta' });
    const o = box.querySelector('.orb');
    ok(o && o.querySelector('canvas') && o.querySelector('.skin'), 'parts');
    ok(o.getAttribute('aria-label') === 'Rohan Mehta' && o.style.getPropertyValue('--s') === '40px', 'label/size');
  });
  check('one webgl context for many orbs', async () => {
    const box = document.createElement('div');
    box.innerHTML = Array.from({ length: 24 }, (_, i) => window.__fincy.orb('p' + i, 32)).join('');
    document.querySelector('#phone').appendChild(box); window.__fincy.Orbs.mount(box); await wait(50);
    ok(window.__fincy.Orbs.gl === true, 'webgl unavailable');
    ok(window.__fincy.Orbs.contexts === 1, 'contexts ' + window.__fincy.Orbs.contexts);
    box.remove();
  });
  check('reduced motion stops the orb loop', async () => {
    ok(window.__fincy.Orbs.gl === true, 'webgl unavailable');
    ok(!window.__fincy.Orbs.running, 'loop running under reduced motion');
  });
  check('orb state pay pings then settles', async () => {
    const box = document.createElement('div'); box.innerHTML = window.__fincy.orb('me', 40);
    document.querySelector('#phone').appendChild(box); window.__fincy.Orbs.mount(box);
    window.__fincy.Orbs.setState('pay'); ok(box.querySelector('.orb').classList.contains('ping'), 'no ping');
    await wait(1000); ok(!box.querySelector('.orb').classList.contains('ping'), 'ping stuck');
    ok(window.__fincy.S.orb === 'calm', 'S.orb ' + window.__fincy.S.orb); box.remove();
  });
  check('orb state change during a ping clears it', async () => {
    const box = document.createElement('div'); box.innerHTML = window.__fincy.orb('me', 40);
    document.querySelector('#phone').appendChild(box); window.__fincy.Orbs.mount(box);
    window.__fincy.Orbs.setState('pay'); window.__fincy.Orbs.setState('over');
    ok(!box.querySelector('.orb').classList.contains('ping'), 'ping not cleared');
    await wait(1000); ok(!box.querySelector('.orb').classList.contains('ping'), 'ping stuck');
    ok(window.__fincy.S.orb === 'over', 'S.orb ' + window.__fincy.S.orb);
    window.__fincy.Orbs.setState('calm'); box.remove();
  });
  check('orb falls back to the css sphere without webgl', async () => {
    const box = document.createElement('div'); box.innerHTML = window.__fincy.orb('priya', 40);
    document.querySelector('#phone').appendChild(box);
    window.__fincy.Orbs.fallback = true; window.__fincy.Orbs.mount(box); window.__fincy.Orbs.fallback = false;
    const o = box.querySelector('.orb');
    ok(o.classList.contains('css') && o.style.getPropertyValue('--mid'), 'no css fallback'); box.remove();
  });
  check('start as new user opens sign-in in the flow', async () => {
    window.__fincy.startAs('new'); await wait(1200);
    ok(!$('#flow').hidden && $('[data-f="signin"]').classList.contains('show'), 'no sign-in');
  });
  check('flow exit lands on home', async () => {
    window.__fincy.startAs('new'); await wait(1200); window.__fincy.flowExit(); await wait(200);
    ok($('#flow').hidden && $('[data-s="home"]').classList.contains('show'), 'not home');
  });
  check('reset restores signed-in premium defaults', async () => {
    const F = window.__fincy; F.setPlan('free'); F.setPlatform('ios'); F.S.splitsToday = 5; F.S.truecaller = false; F.Orbs.setState('over'); F.startAs('new'); await wait(1200);
    F.reset(); await wait(50);
    ok(F.S.plan === 'premium' && F.S.platform === 'android' && F.S.splitsToday === 0 && F.S.truecaller === true && F.S.orb === 'calm', 'state');
    ok($('#flow').hidden && $('[data-s="home"]').classList.contains('show'), 'screen');
  });
  check('side panel plan control switches plan', async () => {
    click('#planSeg [data-plan="free"]'); ok(window.__fincy.S.plan === 'free', 'plan');
  });
  // ---- first run: sign-in to Home ----
  const toSignin = async () => { window.__fincy.startAs('new'); await wait(1200); };
  const shown = (f) => document.querySelector(`[data-f="${f}"]`).classList.contains('show');
  const toSms = async () => { await toSignin(); click('[data-act="google"]'); await wait(100); click('[data-act="swipe-skip"]'); await wait(100); };
  check('truecaller path skips otp and name', async () => {
    await toSignin(); click('[data-act="tc-start"]'); await wait(50); click('[data-act="tc-ok"]'); await wait(100);
    ok(shown('swipes'), 'not on swipes');
    ok(window.__fincy.S.user.via === 'truecaller' && window.__fincy.S.user.name === 'Aarav Sharma', 'user');
  });
  check('truecaller hidden when not installed', async () => {
    window.__fincy.S.truecaller = false; await toSignin();
    const b = document.querySelector('[data-f="signin"] [data-act="tc-start"]');
    ok(!b || b.hidden, 'tc shown');
  });
  check('phone path: hint, otp autofill, name, swipes', async () => {
    await toSignin(); click('[data-act="phone-field"]'); await wait(50); click('[data-act="hint-pick"]'); await wait(50);
    click('[data-act="otp-get"]'); await wait(1500);
    ok(shown('name'), 'not on name');
    const inp = document.querySelector('[data-f="name"] input'); inp.value = 'Aarav'; inp.dispatchEvent(new Event('input', { bubbles: true }));
    click('[data-act="name-next"]'); await wait(100);
    ok(shown('swipes'), 'not on swipes');
    ok(window.__fincy.S.user.via === 'phone' && window.__fincy.S.user.name === 'Aarav', 'user');
  });
  check('wrong otp shows an error and stays', async () => {
    window.__fincy.S.failNext = 'otp'; await toSignin(); click('[data-act="phone-field"]'); await wait(50); click('[data-act="hint-pick"]'); await wait(50);
    click('[data-act="otp-get"]'); await wait(1500);
    const err = document.querySelector('#otpErr');
    ok(shown('otp') && !err.hidden && /didn't match/.test(err.textContent), 'no error');
    ok(window.__fincy.S.failNext === '', 'failNext not consumed');
  });
  check('apple only on ios', async () => {
    await toSignin(); ok(!document.querySelector('[data-f="signin"] [data-act="apple"]:not([hidden])'), 'apple on android');
    window.__fincy.setPlatform('ios'); ok(document.querySelector('[data-f="signin"] [data-act="apple"]:not([hidden])'), 'no apple on ios');
  });
  check('android sms allow then notifications then import to home', async () => {
    await toSms(); click('[data-act="sms-allow"]'); await wait(100);
    click('#sysPrompt [data-act="sys-allow"]'); await wait(100);
    ok(shown('notif'), 'not on notif');
    click('[data-act="notif-allow"]'); await wait(1300);
    click('[data-act="import-done"]'); await wait(200);
    ok(document.querySelector('#flow').hidden && document.querySelector('[data-s="home"]').classList.contains('show'), 'not home');
  });
  check('sms denied offers continue without sms', async () => {
    await toSms(); click('[data-act="sms-deny"]'); await wait(100);
    ok(shown('smsdenied') && document.querySelector('[data-act="sms-skip"]'), 'no denied screen');
  });
  check('system prompt deny also lands on the denied screen', async () => {
    await toSms(); click('[data-act="sms-allow"]'); await wait(100);
    ok(/SMS/.test(document.querySelector('#sysPrompt').textContent), 'prompt is not about SMS');
    click('#sysPrompt [data-act="sys-deny"]'); await wait(100);
    ok(shown('smsdenied') && document.querySelector('#sysPrompt').hidden, 'state');
  });
  check('ios sms step is shortcuts setup', async () => {
    window.__fincy.setPlatform('ios'); await toSms();
    ok(shown('shortcuts'), 'no shortcuts');
  });
  check('import failure offers retry', async () => {
    window.__fincy.S.failNext = 'import'; await toSms(); click('[data-act="sms-allow"]'); await wait(100); click('#sysPrompt [data-act="sys-allow"]'); await wait(100); click('[data-act="notif-allow"]'); await wait(1300);
    ok(shown('importfail') && document.querySelector('[data-act="import-retry"]'), 'no retry');
  });
  check('otp resend keeps one countdown and manual entry does not stop it', async () => {
    window.__fincy.S.failNext = 'otp'; await toSignin(); click('[data-act="phone-field"]'); await wait(50); click('[data-act="hint-pick"]'); await wait(50);
    click('[data-act="otp-get"]'); await wait(400);
    const rs = document.querySelector('#otpResend'), otp = document.querySelector('[data-f="otp"]');
    const resend = () => { const b = document.createElement('button'); b.dataset.act = 'otp-resend'; otp.appendChild(b); b.click(); b.remove(); };
    window.__fincy.S.failNext = 'otp'; resend(); await wait(200); window.__fincy.S.failNext = 'otp'; resend(); await wait(1100);
    ok(rs.textContent === 'Resend code in 0:29', 'countdown: ' + rs.textContent);
    const before = +rs.textContent.slice(-2);
    const inp = document.querySelector('#otpIn'); inp.value = '1'; inp.dispatchEvent(new Event('input', { bubbles: true })); await wait(1100);
    ok(/^Resend code in 0:\d\d$/.test(rs.textContent) && +rs.textContent.slice(-2) < before, 'frozen after typing: ' + rs.textContent);
  });
  check('flowBack returns from otp to signin', async () => {
    await toSignin(); click('[data-act="phone-field"]'); await wait(50); click('[data-act="hint-pick"]'); await wait(50);
    click('[data-act="otp-get"]'); await wait(50); ok(shown('otp'), 'not on otp');
    click('[data-f="otp"] [data-act="otp-change"]'); await wait(100);
    ok(shown('signin') && !shown('otp'), 'not back on signin');
  });
  check('startAs keeps review toggles', async () => {
    const F = window.__fincy; F.setPlan('free'); F.S.truecaller = false; F.setPlatform('ios'); await toSignin();
    ok(F.S.plan === 'free' && F.S.platform === 'ios' && F.S.truecaller === false, 'toggles reset');
  });
  check('returning user unlocks with pin', async () => {
    window.__fincy.startAs('returning'); await wait(1200);
    ok(document.querySelector('[data-f="lock"]').classList.contains('show'), 'no lock');
    click('[data-act="unlock-pin"]'); for (const d of '1234') { click(`[data-pin="${d}"]`); await wait(20); } await wait(300);
    ok(document.querySelector('#flow').hidden && document.querySelector('[data-s="home"]').classList.contains('show'), 'not home');
  });
  check('home avatar opens profile with my orb and mood', async () => {
    click('[data-act="profile"]'); await wait(100);
    ok(document.querySelector('[data-s="profile"]').classList.contains('show'), 'no profile');
    ok(document.querySelector('[data-s="profile"] .orb[data-orb="me"]'), 'no orb');
    window.__fincy.Orbs.setState('over'); await wait(50);
    ok(document.querySelector('#moodLine').textContent.includes('over budget'), 'mood');
  });
  check('plan badge follows plan', async () => {
    click('[data-act="profile"]'); await wait(100); ok(document.querySelector('#planBadge').textContent.trim() === 'Premium · renews 6 Jan', 'premium');
    window.__fincy.setPlan('free'); ok(document.querySelector('#planBadge').textContent.trim() === 'Free', 'free');
  });
  check('edit profile changes my orb colour everywhere', async () => {
    click('[data-act="profile"]'); await wait(100); click('[data-act="edit-profile"]'); await wait(100);
    click('[data-act="hue-pick"][data-hue="emerald"]'); click('[data-act="save-profile"]'); await wait(200);
    ok(window.__fincy.orbHue('me') === 'emerald', 'hue not saved');
  });
  check('avatar tap with chooser open closes it and opens profile once', async () => {
    click('#fab'); await wait(50); click('[data-act="profile"]'); await wait(150);
    ok(!window.__fincy.S.chooser && document.querySelectorAll('[data-s="profile"].show').length === 1 && window.__fincy.S.stack.length === 1, 'overlay or stack wrong');
  });
  // ---- settings, sub-pages, statement import, sign out, delete account (Task 6) ----
  const toSettings = async () => { click('[data-act="profile"]'); await wait(100); click('[data-act="open-settings"]'); await wait(100); };
  check('settings opens from profile and theme pick applies', async () => {
    await toSettings(); ok(document.querySelector('[data-s="settings"]').classList.contains('show'), 'no settings');
    click('[data-act="set-theme"][data-theme-pick="light"]'); ok(document.documentElement.dataset.theme === 'light', 'theme');
  });
  check('shared category suggestions are off by default and toggle', async () => {
    await toSettings(); click('[data-act="open-setprivacy"]'); await wait(100);
    ok(window.__fincy.S.settings.shareCats === false, 'not opt-in');
    click('[data-act="toggle"][data-key="share-cats"]'); ok(window.__fincy.S.settings.shareCats === true, 'toggle');
  });
  check('sign out returns to sign-in', async () => {
    await toSettings(); click('[data-act="sign-out"]'); await wait(100); click('[data-act="sign-out-ok"]'); await wait(1300);
    ok(document.querySelector('[data-f="signin"]').classList.contains('show'), 'not sign-in');
  });
  check('delete account needs DELETE typed', async () => {
    await toSettings(); click('[data-act="open-delete"]'); await wait(100);
    const btn = document.querySelector('[data-act="delete-ok"]'); ok(btn.disabled, 'enabled before typing');
    const f = document.querySelector('[data-s="delete"] input'); f.value = 'DELETE'; f.dispatchEvent(new Event('input', { bubbles: true }));
    ok(!btn.disabled, 'still disabled');
  });
  check('statement import shows result counts', async () => {
    await toSettings(); click('[data-act="open-setprivacy"]'); await wait(100); click('[data-act="open-stmt"]'); await wait(100);
    click('[data-act="stmt-pick"]'); click('[data-act="stmt-import"]'); await wait(1500);
    ok(/payments/i.test(document.querySelector('[data-s="stmt"]').textContent), 'no result');
  });
  check('wrong PIN message clears when the next attempt starts', async () => {
    window.__fincy.startAs('returning'); await wait(1200);
    click('[data-act="unlock-pin"]'); for (const d of '1111') { click(`[data-pin="${d}"]`); await wait(20); }
    ok(/wrong/i.test(text('#pinMsg')), 'no wrong message'); await wait(400);
    click('[data-pin="2"]'); ok(!/wrong/i.test(text('#pinMsg')), 'wrong message stays');
  });
  check('search opens all transactions and filters', async () => {
    click('[data-act="search"]'); await wait(100);
    ok(document.querySelector('[data-s="alltx"]').classList.contains('show'), 'no alltx');
    const n0 = document.querySelectorAll('[data-s="alltx"] .tx').length;
    const s = document.querySelector('#txSearch'); s.value = 'swiggy'; s.dispatchEvent(new Event('input', { bubbles: true })); await wait(50);
    const rows = [...document.querySelectorAll('[data-s="alltx"] .tx')];
    ok(rows.length > 0 && rows.length < n0 && rows.every((r) => /swiggy/i.test(r.textContent)), 'filter');
  });
  check('search with no match shows the empty state', async () => {
    click('[data-act="search"]'); await wait(100);
    const s = document.querySelector('#txSearch'); s.value = 'zzzz'; s.dispatchEvent(new Event('input', { bubbles: true })); await wait(50);
    ok(!document.querySelector('[data-s="alltx"] .tx') && /no payments/i.test(document.querySelector('[data-s="alltx"]').textContent), 'no empty state');
  });
  check('free plan hides history older than 3 months behind a lock', async () => {
    window.__fincy.setPlan('free'); click('[data-act="alltx"]'); await wait(100);
    ok(!document.querySelector('#txLock').hidden, 'lock hidden on free');
    ok(!document.querySelector('[data-s="alltx"] [data-month="2026-08"]'), 'old month shown');
    window.__fincy.setPlan('premium'); click('[data-act="back"]'); await wait(100); click('[data-act="alltx"]'); await wait(100);
    ok(document.querySelector('#txLock').hidden, 'lock visible on premium');
  });
  check('bell opens inbox; categorise item opens the categorise sheet', async () => {
    click('[data-act="inbox"]'); await wait(100);
    ok(document.querySelector('[data-s="inbox"]').classList.contains('show'), 'no inbox');
    click('[data-act="notif-open"][data-kind="categorise"]'); await wait(100);
    ok(window.__fincy.S.sheet === 'cat', 'no cat sheet');
  });
  check('mark all read clears unread', async () => {
    click('[data-act="inbox"]'); await wait(100); click('[data-act="mark-read"]');
    ok(!document.querySelector('[data-s="inbox"] .unread'), 'still unread');
  });
  check('group row opens group detail with member orbs', async () => {
    click('[data-go="splits"]'); await wait(100); click('[data-act="open-group"][data-id="flat"]'); await wait(100);
    ok(document.querySelector('[data-s="group"]').classList.contains('show'), 'no group');
    ok(document.querySelectorAll('[data-s="group"] .orb').length >= 3, 'no member orbs');
  });
  check('person balance and settle by record', async () => {
    click('[data-go="splits"]'); await wait(100); click('[data-act="open-group"][data-id="flat"]'); await wait(100);
    click('[data-act="open-person"][data-id="rohan"]'); await wait(100);
    ok(/Rohan owes you ₹1,240/.test(document.querySelector('[data-s="person"]').textContent), 'balance text');
    click('[data-act="settle"]'); await wait(100); click('[data-act="settle-record"]'); await wait(300);
    ok(/settled/i.test(document.querySelector('[data-s="person"]').textContent), 'not settled');
  });
  check('transaction more and change category reach the categorise sheet', async () => {
    click('#tx-swiggy .tx'); await wait(700);
    click('[data-act="tx-more"]'); await wait(100); ok(window.__fincy.S.sheet === 'more', 'more sheet');
    click('[data-act="more-cat"]'); await wait(400); ok(window.__fincy.S.sheet === 'cat', 'more to category');
    click('[data-act="close"]'); await wait(400);
    click('[data-act="tx-cat"]'); await wait(100); ok(window.__fincy.S.sheet === 'cat', 'change category');
  });
  const openRohan = async () => { click('[data-go="splits"]'); await wait(100); click('[data-act="open-group"][data-id="flat"]'); await wait(100); click('[data-act="open-person"][data-id="rohan"]'); await wait(100); };
  check('partial settle leaves the rest and the toast matches', async () => {
    await openRohan(); click('[data-act="settle"]'); await wait(100);
    ok(document.querySelector('#stUpi').hidden, 'UPI offered when they owe you');
    const a = $('#stAmt'); a.value = '500'; a.dispatchEvent(new Event('input', { bubbles: true }));
    click('[data-act="settle-record"]'); await wait(300);
    ok(/Rohan owes you ₹740/.test(document.querySelector('[data-s="person"]').textContent), 'rest: ' + document.querySelector('[data-s="person"]').textContent);
    ok(!/are settled up/.test(document.querySelector('[data-s="person"]').textContent), 'settled too early');
    ok(/₹500/.test($('#tb').nextSibling.textContent) , 'toast amount: ' + $('#ts').textContent);
  });
  check('settle amount above the balance is clamped', async () => {
    await openRohan(); click('[data-act="settle"]'); await wait(100);
    const a = $('#stAmt'); a.value = '99999'; a.dispatchEvent(new Event('input', { bubbles: true }));
    ok(/₹1,240 to Rohan/.test($('#stAsk').textContent), 'ask: ' + $('#stAsk').textContent);
    click('[data-act="settle-record"]'); await wait(300);
    ok(/settled up/i.test(document.querySelector('[data-s="person"]').textContent), 'not settled');
    ok(/₹1,240/.test($('#ts').textContent), 'toast: ' + $('#ts').textContent);
  });
  check('new group without an amount saves only the group', async () => {
    click('[data-go="splits"]'); await wait(100); click('[aria-label="New group"]'); await wait(300);
    ok(window.__fincy.S.sheet === 'new-split', 'no split sheet');
    click('.person[data-person="rohan"]');
    const g = $('#spGroupName'); g.value = 'Trip'; g.dispatchEvent(new Event('input', { bubbles: true }));
    click('[data-act="sp-save"]'); await wait(1500);
    ok($('#groups [data-new]'), 'no group row');
    ok($('#owed').dataset.pc === '162000', 'totals moved');
    ok(!/₹0/.test($('#ts').textContent) && /Trip/.test($('#ts').textContent), 'toast: ' + $('#ts').textContent);
  });
  // ---- Task 9: paywall, teasers, gating, trends, recurring, new budget ----
  check('premium: insights view all opens trends', async () => {
    click('[data-go="insights"]'); await wait(100); click('[data-act="trends"]'); await wait(100);
    ok(document.querySelector('[data-s="trends"]').classList.contains('show') && !document.querySelector('[data-s="trends"] .locked'), 'trends');
  });
  check('free: budgets category row opens the paywall without changing budgets', async () => {
    window.__fincy.setPlan('free'); click('[data-go="budgets"]'); await wait(100);
    const before = document.querySelector('[data-s="budgets"]').innerHTML;
    click('[data-s="budgets"] .brow'); await wait(100);
    ok(document.querySelector('[data-s="paywall"]').classList.contains('show'), 'no paywall');
    ok(document.querySelector('[data-s="budgets"]').innerHTML === before, 'budgets changed');
  });
  check('free: new budget allows overall, locks category', async () => {
    window.__fincy.setPlan('free'); click('[data-go="budgets"]'); await wait(100); click('[data-act="budget-new"]'); await wait(100);
    ok(document.querySelector('[data-s="newbudget"]').classList.contains('show'), 'no full-screen new budget page');
    click('[data-act="budget-kind"][data-kind="category"]'); await wait(100);
    ok(document.querySelector('[data-s="paywall"]').classList.contains('show'), 'category not locked');
  });
  check('buying unlocks a locked teaser', async () => {
    window.__fincy.setPlan('free'); click('[data-go="insights"]'); await wait(100); click('[data-act="trends"]'); await wait(100);
    click('[data-act="paywall"]'); await wait(100);
    ok(/₹799/.test(document.querySelector('[data-s="paywall"]').textContent) && /₹99/.test(document.querySelector('[data-s="paywall"]').textContent), 'prices');
    click('[data-act="buy"]'); await wait(400);
    ok(window.__fincy.S.plan === 'premium' && window.__fincy.S.orb === 'premium', 'not premium');
    ok(!document.querySelector('[data-s="trends"] .locked:not([hidden])'), 'teaser still locked after buying');
  });
  check('buy swells the orb, says Premium is on, then returns to calm', async () => {
    const F = window.__fincy; F.setPlan('free'); click('[data-act="profile"]'); await wait(100);
    F.setPlan('premium'); F.Orbs.setState('premium');
    ok(text('#moodLine') === 'Premium is on.', 'mood ' + text('#moodLine'));
    await wait(1000);
    ok(F.S.orb === 'calm' && !/Payday|Premium/.test(text('#moodLine')), 'not calm ' + F.S.orb + ' ' + text('#moodLine'));
    F.Orbs.setState('payday'); ok(/₹85,000/.test(text('#moodLine')), 'payday ' + text('#moodLine')); F.Orbs.setState('calm');
  });
  check('paywall shows both prices without scrolling', async () => {
    document.querySelector('#phone').scrollTop = 0; // an earlier focus() can scroll the overflow-hidden phone; this check measures the paywall itself
    window.__fincy.setPlan('free'); click('[data-act="profile"]'); await wait(100); click('[data-act="manage-sub"]'); await wait(900);
    const pr = document.querySelector('[data-s="paywall"]').getBoundingClientRect(), bar = document.querySelector('.pwbar').getBoundingClientRect();
    for (const o of document.querySelectorAll('[data-s="paywall"] .opt')) {
      const r = o.getBoundingClientRect();
      ok(r.top > pr.top && r.bottom <= bar.top, 'plan card below the fold: ' + [r.top, r.bottom, pr.top, bar.top].map(Math.round));
    }
  });
  check('free: recurring shows locked teaser', async () => {
    window.__fincy.setPlan('free'); click('[data-act="profile"]'); await wait(100); click('[data-act="open-recurring"]'); await wait(100);
    ok(document.querySelector('[data-s="recurring"] .locked'), 'no lock');
  });
  check('switching to Free drops a month filter that has no rows', async () => {
    click('[data-act="alltx"]'); await wait(100);
    click('[data-act="filter"][data-filter="2026-07"]'); await wait(50);
    ok(document.querySelector('[data-s="alltx"] [data-month="2026-07"]'), 'filter not applied');
    window.__fincy.setPlan('free'); await wait(50);
    ok(document.querySelectorAll('[data-s="alltx"] .tx').length > 0 && !/No payments/.test(document.querySelector('#txList').textContent), 'list empty after plan change');
    ok(!document.querySelector('[data-act="filter"][data-filter="2026-07"]'), 'stale chip');
  });

  // ---- Task 10: daily split limit ----
  const saveOneSplit = async () => {
    click('#fab'); await wait(50); click('[data-act="split-new"]'); await wait(50); click('[data-act="sp-type"]');
    for (const k of ['1', '0', '0', '0']) click(`[data-spkey="${k}"]`);
    click('[data-act="sp-amount-next"]'); click('.person[data-person="rohan"]'); click('.person[data-person="priya"]'); await wait(50);
    click('[data-act="sp-save"]');
  };
  check('free: splits 1-3 save without waiting', async () => {
    window.__fincy.setPlan('free');
    for (let i = 0; i < 3; i++) { await saveOneSplit(); await wait(1500); }
    ok(window.__fincy.S.splitsToday === 3 && !document.querySelector('#ov-countdown:not([hidden])'), 'count or overlay ' + window.__fincy.S.splitsToday);
  });
  check('free: split 4 waits for the countdown, then saves', async () => {
    const F = window.__fincy; F.setPlan('free'); F.S.splitsToday = 3; F.S.countdownSecs = 1;
    await saveOneSplit(); await wait(50);
    ok(document.querySelector('#ov-countdown:not([hidden])') && document.querySelector('[data-act="save-after"]').disabled, 'no countdown');
    ok(F.S.splitsToday === 3, 'counted too early');
    await wait(1200); click('[data-act="save-after"]'); await wait(1500);
    ok(F.S.splitsToday === 4 && document.querySelector('#ov-countdown').hidden, 'not saved ' + F.S.splitsToday);
  });
  check('free: split 6 is blocked and not saved', async () => {
    const F = window.__fincy; F.setPlan('free'); F.S.splitsToday = 5;
    await saveOneSplit(); await wait(50);
    ok(document.querySelector('#ov-block:not([hidden])') && F.S.splitsToday === 5, 'not blocked');
  });
  check('block: not now keeps the draft open', async () => {
    const F = window.__fincy; F.setPlan('free'); F.S.splitsToday = 5;
    await saveOneSplit(); await wait(50); const people = F.S.sp.people.size;
    click('[data-act="block-not-now"]'); await wait(100);
    ok(F.S.sheet === 'new-split' && F.S.sp.people.size === people && people > 0 && document.querySelector('#ov-block').hidden, 'draft lost');
  });
  check('block: back from paywall returns with the draft', async () => {
    const F = window.__fincy; F.setPlan('free'); F.S.splitsToday = 5;
    await saveOneSplit(); await wait(50); const people = F.S.sp.people.size;
    click('[data-act="go-unlimited"]'); await wait(100); click('[data-s="paywall"] [data-act="back"]'); await wait(400);
    ok(F.S.sheet === 'new-split' && F.S.sp.people.size === people && people > 0, 'draft lost after paywall');
  });
  check('double tap during countdown saves once', async () => {
    const F = window.__fincy; F.setPlan('free'); F.S.splitsToday = 3; F.S.countdownSecs = 1;
    await saveOneSplit(); click('[data-act="sp-save"]'); await wait(1200);
    click('[data-act="save-after"]'); click('[data-act="save-after"]'); await wait(1500);
    ok(F.S.splitsToday === 4, 'count ' + F.S.splitsToday);
  });
  check('premium never counts toward the limit gate', async () => {
    const F = window.__fincy; F.S.splitsToday = 9; await saveOneSplit(); await wait(1500);
    ok(F.S.splitsToday === 10, 'premium save not counted ' + F.S.splitsToday);
    ok(!document.querySelector('#ov-block:not([hidden])') && !document.querySelector('#ov-countdown:not([hidden])'), 'gated on premium');
  });
  check('group-only save is not a split: no gate, count unchanged', async () => {
    const F = window.__fincy; F.setPlan('free'); F.S.splitsToday = 5;
    click('[data-go="splits"]'); await wait(100); click('[aria-label="New group"]'); await wait(300);
    click('.person[data-person="rohan"]');
    const g = $('#spGroupName'); g.value = 'Trip'; g.dispatchEvent(new Event('input', { bubbles: true }));
    click('[data-act="sp-save"]'); await wait(1500);
    ok(!document.querySelector('#ov-block:not([hidden])') && !document.querySelector('#ov-countdown:not([hidden])'), 'gated');
    ok($('#groups [data-new]') && F.S.splitsToday === 5, 'group ' + !!$('#groups [data-new]') + ' count ' + F.S.splitsToday);
  });
  check('group detail Add expense opens the split sheet with the group chosen', async () => {
    const F = window.__fincy;
    click('[data-go="splits"]'); await wait(100); click('[data-act="open-group"][data-id="goa"]'); await wait(100);
    click('[data-s="group"] [data-act="group-add"]'); await wait(300);
    ok(F.S.sheet === 'new-split' && F.S.sp.group === 'goa', 'sheet ' + F.S.sheet + ' group ' + F.S.sp.group);
    ok(!$('#sh-add').classList.contains('on'), 'cash sheet opened');
    ok(F.S.sp.people.size === 4, 'members ' + F.S.sp.people.size);
  });
  check('settling updates the Splits totals and the group row', async () => {
    const F = window.__fincy;
    click('[data-go="splits"]'); await wait(100); click('[data-act="open-group"][data-id="flat"]'); await wait(100);
    click('[data-act="open-person"][data-id="rohan"]'); await wait(100);
    click('[data-act="settle"]'); await wait(100); click('[data-act="settle-record"]'); await wait(300);
    ok($('#owed').dataset.pc === '38000', 'owed ' + $('#owed').dataset.pc);
    ok(/₹380/.test($('#groups [data-id="flat"] .amt').textContent), 'row ' + $('#groups [data-id="flat"]').textContent);
    click('[data-act="back"]'); await wait(400); click('[data-act="back"]'); await wait(400);
    click('[data-act="open-group"][data-id="goa"]'); await wait(100); click('[data-act="open-person"][data-id="meera"]'); await wait(100);
    click('[data-act="settle"]'); await wait(100); click('[data-act="settle-record"]'); await wait(300);
    ok($('#owe').dataset.pc === '0', 'owe ' + $('#owe').dataset.pc);
    ok(/Settled/.test($('#groups [data-id="goa"]').textContent), 'goa row ' + $('#groups [data-id="goa"]').textContent);
  });
  check('reset restores the Splits totals and group rows after a settle', async () => {
    ok($('#owed').dataset.pc === '162000' && $('#owe').dataset.pc === '35000', 'totals ' + $('#owed').dataset.pc + ' ' + $('#owe').dataset.pc);
    ok(/\+₹1,620/.test($('#groups [data-id="flat"] .amt').textContent) && /−₹350/.test($('#groups [data-id="goa"] .amt').textContent), 'rows');
  });
  check('going Premium closes a countdown or block overlay', async () => {
    const F = window.__fincy; F.setPlan('free'); F.S.splitsToday = 5;
    await saveOneSplit(); await wait(50);
    ok(document.querySelector('#ov-block:not([hidden])'), 'no block');
    F.setPlan('premium'); await wait(50);
    ok(document.querySelector('#ov-block').hidden && !F.S.gate, 'overlay stays up on Premium');
  });
  check('home avatar orb paints the css orb colour without webgl', async () => {
    const F = window.__fincy, av = $('[data-s="home"] .hdr .av'), o = av.querySelector('.orb');
    delete o.dataset.m; F.Orbs.fallback = true; F.Orbs.mount(av); F.Orbs.fallback = false;
    const bg = getComputedStyle(o).backgroundImage;
    o.classList.remove('css'); delete o.dataset.m; F.Orbs.mount(av);
    ok(/gradient/.test(bg), 'background-image: ' + bg);
  });
  check('rings renders rings, nodes, centre and satellites', async () => {
    const b = document.createElement('div'); b.innerHTML = __fincy.rings(240, { rings: 3, center: '<b id="rc">x</b>', sats: [{ angle: 30, ring: 2, html: '<i class="t1"></i>' }] });
    ok(b.querySelectorAll('.rg-ring').length === 3 && b.querySelectorAll('.rg-node').length === 3 && b.querySelector('#rc') && b.querySelector('.t1'), 'parts');
  });
  check('dot arc lights the right count', async () => {
    const b = document.createElement('div'); b.innerHTML = __fincy.dotArc(24, 9, { radius: 60, teal: 3 });
    ok(b.querySelectorAll('.darc i').length === 24 && b.querySelectorAll('.darc i.on').length === 9 && b.querySelectorAll('.darc i.tl').length === 3, 'arc');
  });
  check('rings use theme variables (light readable)', async () => {
    document.documentElement.dataset.theme = 'light'; const b = document.createElement('div'); b.innerHTML = __fincy.rings(120, { center: '' }); document.querySelector('#phone').appendChild(b);
    const c = getComputedStyle(b.querySelector('.rg-ring')).borderTopColor; b.remove();
    ok(c && c !== 'rgba(255, 255, 255, 0.12)', 'ring colour not themed: ' + c);
  });
  check('reduced motion stops ring spin', async () => {
    const b = document.createElement('div'); b.innerHTML = __fincy.rings(120, { center: '' }); document.querySelector('#phone').appendChild(b);
    const a = getComputedStyle(b.querySelector('.rg-ring')).animationName; b.remove(); ok(a === 'none', a);
  });
  // ---- Task 3: Orbit profile scroll, Rings settings ----
  check('profile is the orbit scroll', async () => {
    click('[data-act="profile"]'); await wait(100); const p = document.querySelector('[data-s="profile"]');
    ok(p.querySelector('.rg') && p.querySelectorAll('.sat').length >= 4, 'orbit');
    ok(/Steady saver/.test(p.textContent) && /you both get 1 month of Premium/.test(p.textContent) && /renews 6 Jan/.test(p.textContent), 'copy');
    for (const a of ['open-year', 'open-milestones', 'open-rules', 'open-invite', 'open-upi', 'open-language', 'open-help']) ok(p.querySelector(`[data-act="${a}"]`), 'missing ' + a);
  });
  check('profile rows to screens that do not exist yet do nothing', async () => {
    click('[data-act="profile"]'); await wait(100); const n = window.__fincy.S.stack.length;
    click('[data-act="open-year"]'); await wait(50);
    ok(window.__fincy.S.stack.length === n || document.querySelector('[data-s="year"]'), 'stack changed without a year screen');
  });
  check('settings in Rings with Auto theme option', async () => {
    click('[data-act="profile"]'); await wait(100); click('[data-act="open-settings"]'); await wait(100);
    ok(document.querySelector('[data-s="settings"] [data-theme-pick="auto"]'), 'no Auto');
    ok(document.querySelector('[data-s="settings"] .rg'), 'no rings');
  });
  // Task 8: ambient light, twinkle, parallax, Living switch
  check('ambient follows the pulse', async () => {
    const F = window.__fincy, restore = setMotionFull();
    try {
      await wait(50); ok(F.Living.running, 'living not running with motion on');
      F.Orbs.setState('over'); await wait(500);
      ok($('#amb').dataset.pulse === 'over', 'pulse attr ' + $('#amb').dataset.pulse);
      ok(getComputedStyle($('#amb')).opacity > 0, 'ambient layer invisible');
      ok(getComputedStyle($('#amb')).backdropFilter === 'none' && getComputedStyle($('#amb i')).filter === 'none', 'ambient adds a blur layer');
    } finally { restore(); }
  });
  check('twinkle lights unlit dots then clears them', async () => {
    const F = window.__fincy, restore = setMotionFull();
    try {
      await wait(50); const n = F.Living.twinkle(); ok(n >= 1 && n <= 2, 'twinkled ' + n);
      ok($$('#phone .tw').length === n, 'tw count');
      await wait(750); ok($$('#phone .tw').length === 0, 'tw not cleared');
    } finally { restore(); }
  });
  check('living off stops everything', async () => {
    const F = window.__fincy, restore = setMotionFull();
    try {
      await wait(50); ok(F.Living.running, 'not running to begin with');
      F.setLiving(false); await wait(50); ok(!F.Living.running, 'still running');
      ok(!$('#amb').classList.contains('on'), 'ambient still on');
      ok($('#livingSeg [data-living="off"]').getAttribute('aria-pressed') === 'true', 'switch not pressed');
      F.setLiving(true); await wait(50); ok(F.Living.running, 'did not restart');
    } finally { restore(); }
  });
  check('reduced motion stops ambient', async () => { ok(!window.__fincy.Living.running, 'running under reduce'); });
  // ---- Task 6: premium screens in Rings ----
  check('premium screens are in Rings', async () => {
    window.__fincy.setPlan('free'); window.__fincy.S.splitsToday = 3;
    ok(document.querySelector('#ov-countdown .darc') && document.querySelector('#ov-block .rg'), 'gates');
    click('[data-act="profile"]'); await wait(100); click('[data-act="paywall"]'); await wait(100);
    ok(document.querySelector('[data-s="paywall"] .rg'), 'paywall');
  });
  check('ambient peak alpha stays under the text-safe cap', async () => {
    const F = window.__fincy, h = document.documentElement, restore = setMotionFull();
    try {
      for (const [theme, cap] of [['dark', .30], ['light', .15]]) {
        h.dataset.theme = theme; F.Orbs.setState('payday'); await wait(500);
        const cs = getComputedStyle($('#amb')), ts = +cs.getPropertyValue('--ts'), peak = Math.max(+cs.opacity, +cs.getPropertyValue('--apk') * ts);
        for (const i of $$('#amb i')) {
          const m = getComputedStyle(i).backgroundImage.match(/rgba?\(([^)]*)\)/), parts = m ? m[1].split(',') : [], al = parts.length > 3 ? +parts[3] : 1;
          ok(al * peak <= cap + 1e-6, theme + ' effective alpha ' + (al * peak).toFixed(3) + ' over ' + cap);
        }
      }
    } finally { h.dataset.theme = 'dark'; restore(); }
  });
  check('living off drops the dot transition scope', async () => {
    const F = window.__fincy, restore = setMotionFull();
    try {
      await wait(50); ok($('#phone').classList.contains('living-on'), 'living-on missing while running');
      F.setLiving(false); await wait(50); ok(!$('#phone').classList.contains('living-on'), 'living-on left behind');
    } finally { restore(); }
  });
  check('a screen change clears the parallax shift', async () => {
    const F = window.__fincy, restore = setMotionFull();
    try {
      await wait(50); const art = $('[data-s="home"] .art-wrap'); art.style.transform = 'translateY(9px)';
      click('[data-go="insights"]'); await wait(100); ok(art.style.transform === '', 'transform left: ' + art.style.transform);
    } finally { restore(); }
  });
  check('premium trends and recurring render Rings', async () => {
    window.__fincy.setPlan('premium'); click('[data-go="insights"]'); await wait(100); click('[data-act="trends"]'); await wait(100);
    ok(document.querySelector('#trBody .rg') && /4,12,380/.test(document.querySelector('#trBody .rg').textContent), 'trends');
    click('[data-s="trends"] [data-act="back"]'); await wait(400); click('[data-act="profile"]'); await wait(100); click('[data-act="open-recurring"]'); await wait(100);
    ok(document.querySelectorAll('#rcBody .rg .sat').length === 5, 'recurring');
  });
  // Task 5: money and splits screens in Rings
  check('money screens are in Rings', async () => {
    click('[data-act="search"]'); await wait(100); ok(document.querySelector('[data-s="alltx"] .rg'), 'alltx');
    window.__fincy.reset(); click('[data-act="inbox"]'); await wait(100); ok(document.querySelector('[data-s="inbox"] .rg'), 'inbox');
    window.__fincy.reset(); click('[data-go="splits"]'); await wait(100); click('[data-act="open-group"][data-id="flat"]'); await wait(100);
    ok(document.querySelector('[data-s="group"] .rg .orb'), 'group');
    click('[data-act="open-person"][data-id="rohan"]'); await wait(100); ok(document.querySelector('[data-s="person"] .rg .orb'), 'person');
    click('[data-act="settle"]'); await wait(150); ok(document.querySelector('[data-s="settle"].show .rg .orb'), 'settle');
    window.__fincy.reset();
  });
  // Task 2: first-run screens in Rings
  check('first-run screens are in Rings', async () => {
    for (const f of ['signin','otp','swipes','sms','import','lock']) ok(document.querySelector(`[data-f="${f}"] .rg`), 'no rings on ' + f);
    ok(document.querySelector('[data-f="otp"] .darc') && document.querySelector('[data-f="import"] .dm'), 'otp arc or import digits');
  });
  // Task 7: money model and payment ripple
  check('simulate payment ripples across screens', async () => {
    const F = window.__fincy; const homeRows = document.querySelectorAll('[data-s="home"] .tx').length;
    click('[data-act="inbox"]'); await wait(100); const unread = document.querySelectorAll('[data-s="inbox"] .unread').length; F.reset(); await wait(50);
    const r = F.simulatePayment(); await wait(1200);
    ok(r.merchant === 'Swiggy' && r.paise === 48600, 'first seed');
    ok(document.querySelectorAll('[data-s="home"] .tx').length === homeRows + 1, 'home recent row not added');
    ok(/₹6,726/.test(document.querySelector('[data-s="home"]').textContent), 'week total updated'); // 6,240 + 486
    click('[data-act="inbox"]'); await wait(100); ok(document.querySelectorAll('[data-s="inbox"] .unread').length === unread + 1, 'no new notification');
    window.__fincy.reset(); F.simulatePayment(); await wait(1200); click('[data-act="search"]'); await wait(100);
    ok(/Swiggy/.test(document.querySelector('[data-s="alltx"] .tx').textContent) && document.querySelectorAll('[data-s="alltx"] .tx').length > 0, 'alltx');
  });
  check('simulate payment cycles and reset restores literals', async () => {
    const F = window.__fincy; const a = F.simulatePayment(), b = F.simulatePayment(), c = F.simulatePayment(), d = F.simulatePayment();
    ok([a,b,c,d].map((x) => x.merchant).join() === 'Swiggy,Uber,BigBasket,Swiggy', 'cycle');
    F.reset(); await wait(50); ok(/₹6,240 spent/.test(document.querySelector('[data-s="home"]').textContent), 'not restored');
  });
  check('simulate payment keeps figures and ids right over many runs', async () => {
    const F = window.__fincy; let sum = 0; const rows0 = document.querySelectorAll('[data-s="home"] #recent .tx').length;
    for (let i = 0; i < 9; i++) sum += F.simulatePayment().paise;
    ok(F.MONEY.monthSpent === 4238050 + sum && F.MONEY.week.reduce((a, b) => a + b, 0) === 624000 + sum, 'model sums');
    ok(F.MONEY.budgets.Overall.used === 2138000 + sum, 'overall budget');
    const ids = F.txIds(), nids = F.notifIds(); ok(new Set(ids).size === ids.length && new Set(nids).size === nids.length && ids.some((x) => x.startsWith('tx-sim-')), 'duplicate ids');
    ok(document.querySelectorAll('[data-s="home"] #recent .tx').length === rows0 + 9, 'home rows');
    F.reset(); await wait(50);
    const t = (s) => document.querySelector(s).textContent;
    ok(/₹42,380\.50/.test(t('#heroNum')) && /₹40,000/.test(t('[data-s="budgets"] .gauge .lbl')) && /₹3,724 a day/.test(t('[data-s="budgets"]')), 'hero or budgets');
    ok(/₹42,380/.test(t('#dcard .pdh .v')) && /28%/.test(t('[data-s="insights"] .gc.mini')) && document.querySelectorAll('[data-s="home"] #recent .tx').length === rows0, 'insights or home rows');
    ok(/₹8,420 of ₹10,000/.test(t('[data-s="budgets"] .brow')) && !F.MONEY.recent.length, 'budget row');
  });
  // ---- Task 9: clock, Auto theme, greeting ----
  check('auto theme follows the clock', async () => {
    const F = window.__fincy; F.setThemePick('auto'); F.setNow(9); ok(document.documentElement.dataset.theme === 'light', '9h'); F.setNow(21); ok(document.documentElement.dataset.theme === 'dark', '21h');
  });
  check('greeting follows the hour', async () => {
    const F = window.__fincy; F.setNow(9); ok(document.querySelector('#greet').textContent === 'Good morning', 'am'); F.setNow(14); ok(document.querySelector('#greet').textContent === 'Good afternoon', 'pm'); F.setNow(19); ok(document.querySelector('#greet').textContent === 'Good evening', 'eve');
    F.setNow(3); ok(document.querySelector('#greet').textContent === 'Good evening', 'night');
  });
  check('manual theme ignores the clock', async () => {
    const F = window.__fincy; F.setThemePick('dark'); F.setNow(9); ok(document.documentElement.dataset.theme === 'dark', 'changed');
    ok(document.querySelector('#greet').textContent === 'Good morning', 'greeting still follows');
  });
  check('dawn and dusk tint the ambient layer; reset restores the clock', async () => {
    const F = window.__fincy, amb = document.querySelector('#amb');
    F.setNow(6); ok(amb.classList.contains('dawn') && !amb.classList.contains('dusk'), 'dawn'); F.setNow(18); ok(amb.classList.contains('dusk') && !amb.classList.contains('dawn'), 'dusk'); F.setNow(12); ok(!amb.classList.contains('dawn') && !amb.classList.contains('dusk'), 'noon');
    F.setNow(null); ok(F.nowHour() >= 0 && F.nowHour() <= 23, 'live hour'); F.setNow(9); F.reset(); ok(F.S.now === null, 'now reset'); ok(F.S.themePick === 'dark', 'pick reset');
  });
  // Task 4: seven new profile pages
  const toProfile = async () => { click('[data-act="profile"]'); await wait(100); };
  check('each new profile page opens from profile', async () => {
    for (const [a, s] of [['open-year','year'],['open-milestones','milestones'],['open-rules','rules'],['open-invite','invite'],['open-upi','upi'],['open-language','language'],['open-help','help']]) {
      window.__fincy.reset(); await toProfile(); click(`[data-act="${a}"]`); await wait(100);
      ok(document.querySelector(`[data-s="${s}"]`).classList.contains('show') && document.querySelector(`[data-s="${s}"] .rg`), s);
    }
  });
  check('removing a rule drops it and reset restores', async () => {
    await toProfile(); click('[data-act="open-rules"]'); await wait(100);
    const n = document.querySelectorAll('[data-s="rules"] [data-rule]').length; click('[data-s="rules"] [data-act="rule-remove"]'); await wait(50);
    ok(document.querySelectorAll('[data-s="rules"] [data-rule]').length === n - 1, 'not removed');
    window.__fincy.reset(); await toProfile(); click('[data-act="open-rules"]'); await wait(100);
    ok(document.querySelectorAll('[data-s="rules"] [data-rule]').length === n, 'not restored');
  });
  check('editing a rule changes its category through the Categorise sheet', async () => {
    window.__fincy.reset(); await toProfile(); click('[data-act="open-rules"]'); await wait(100);
    click('[data-s="rules"] [data-act="rule-edit"]'); await wait(100);
    ok($('#sh-cat').classList.contains('on'), 'sheet not open');
    click('#sh-cat [data-opt="2"]'); click('#catSave'); await wait(100);
    ok(text('[data-s="rules"] [data-rule] .cat') === 'Rent', 'category ' + text('[data-s="rules"] [data-rule] .cat'));
  });
  check('language changes only the preview', async () => {
    window.__fincy.reset(); await toProfile(); click('[data-act="open-language"]'); await wait(100);
    const before = document.querySelector('[data-s="home"]').innerHTML;
    click('[data-act="lang-pick"][data-lang="hi"]'); ok(window.__fincy.S.lang === 'hi' && !/^[\x00-\x7F]*$/.test(document.querySelector('#langPreview').textContent), 'preview');
    ok(document.querySelector('[data-s="home"]').innerHTML === before, 'app copy changed');
  });
  check('help FAQ expands', async () => {
    window.__fincy.reset(); await toProfile(); click('[data-act="open-help"]'); await wait(100);
    click('[data-act="faq"]'); ok(document.querySelector('[data-s="help"] .faq.open'), 'not open');
    click('[data-act="faq"]'); ok(!document.querySelector('[data-s="help"] .faq.open'), 'not closed');
  });
  check('invite buttons toast and UPI make primary moves the badge', async () => {
    window.__fincy.reset(); await toProfile(); click('[data-act="open-invite"]'); await wait(100);
    click('[data-act="invite-copy"]'); ok(text('#tb') === 'Code copied', text('#tb'));
    click('[data-act="invite-share"]'); ok(/share/i.test(text('#tb')), text('#tb'));
    window.__fincy.reset(); await toProfile(); click('[data-act="open-upi"]'); await wait(100);
    click('[data-act="upi-primary"]'); ok(window.__fincy.S.upiPrimary === 'aarav.s@ybl', window.__fincy.S.upiPrimary);
    ok(document.querySelectorAll('[data-s="upi"] .up-k .pill').length === 1, 'one primary badge');
  });
  check('dawn and dusk keep the ambient peak caps', async () => {
    const F = window.__fincy, h = document.documentElement, restore = setMotionFull();
    try {
      for (const hr of [6, 18]) for (const [theme, cap] of [['dark', .30], ['light', .15]]) {
        F.setNow(hr); h.dataset.theme = theme; F.Orbs.setState('payday'); await wait(500);
        const cs = getComputedStyle($('#amb')), ts = +cs.getPropertyValue('--ts'), peak = Math.max(+cs.opacity, +cs.getPropertyValue('--apk') * ts);
        for (const i of $$('#amb i')) {
          const m = getComputedStyle(i).backgroundImage.match(/rgba?\(([^)]*)\)/), parts = m ? m[1].split(',') : [], al = parts.length > 3 ? +parts[3] : 1;
          ok(al * peak <= cap + 1e-6, hr + 'h ' + theme + ' effective alpha ' + (al * peak).toFixed(3) + ' over ' + cap);
        }
      }
    } finally { F.setNow(null); h.dataset.theme = 'dark'; restore(); }
  });
  // Task 10: shared-element flights
  check('avatar flies into profile and leaves no clone', async () => {
    const restore = setMotionFull();
    try {
      click('[data-act="profile"]'); await wait(700);
      ok(!document.querySelector('.flylayer *') && document.querySelector('[data-s="profile"] .rg .orb').style.visibility !== 'hidden', 'clone or hidden target');
    } finally { restore(); }
  });
  check('flight clone exists mid-flight', async () => {
    const restore = setMotionFull();
    try {
      click('[data-act="profile"]'); await wait(150);
      ok(document.querySelector('.flylayer .orb') && document.querySelector('[data-s="profile"] .rg .orb[data-orb="me"]').style.visibility === 'hidden', 'no clone mid-flight');
    } finally { restore(); }
  });
  check('back mid-flight leaves no clone', async () => {
    const restore = setMotionFull();
    try {
      click('[data-act="profile"]'); await wait(120); click('[data-s="profile"] [data-act="back"]'); await wait(100);
      document.getAnimations().forEach((a) => { try { a.finish(); } catch (e) { /* infinite animations */ } }); await wait(800);
      ok(!document.querySelector('.flylayer *') && document.querySelector('[data-s="home"]').classList.contains('show'), 'stuck');
      ok(!document.querySelector('[data-s="profile"]').classList.contains('show'), 'profile still shown');
      ok(document.querySelector('.hdr .av .orb').style.visibility !== 'hidden', 'home avatar hidden');
    } finally { restore(); }
  });
  check('reduced motion flight leaves no clone and shows target', async () => {
    click('[data-act="profile"]'); await wait(300);
    ok(!document.querySelector('.flylayer *') && document.querySelector('[data-s="profile"] .rg .orb').style.visibility !== 'hidden', 'clone or hidden');
  });
  check('paywall flight ends clean', async () => {
    const restore = setMotionFull();
    try {
      click('[data-act="profile"]'); await wait(700); click('[data-s="profile"] [data-act="paywall"]'); await wait(700);
      ok(!document.querySelector('.flylayer *') && document.querySelector('[data-s="paywall"] .rg .rg-c .orb').style.visibility !== 'hidden', 'paywall flight');
    } finally { restore(); }
  });
  check('person flight ends clean', async () => {
    const restore = setMotionFull();
    try {
      click('[data-go="splits"]'); await wait(100); click('[data-act="open-person"][data-id="rohan"]'); await wait(700);
      ok(!document.querySelector('.flylayer *') && document.querySelector('[data-s="person"] .rg .rg-c .orb').style.visibility !== 'hidden', 'person flight');
    } finally { restore(); }
  });
  check('repainted orbs on rules and UPI pages are mounted', async () => {
    window.__fincy.reset(); await toProfile(); click('[data-act="open-upi"]'); await wait(100);
    click('[data-act="upi-primary"]'); await wait(50);
    const un = (sel) => $$(sel + ' .orb').filter((o) => !o.dataset.m).length;
    ok($$('[data-s="upi"] .orb').length > 0 && un('[data-s="upi"]') === 0, 'upi orb unmounted');
    window.__fincy.reset(); await toProfile(); click('[data-act="open-rules"]'); await wait(100);
    click('[data-s="rules"] [data-act="rule-remove"]'); await wait(50);
    ok($$('[data-s="rules"] .orb').length > 0 && un('[data-s="rules"]') === 0, 'rules orb unmounted');
    click('[data-s="rules"] [data-act="rule-edit"]'); await wait(100);
    ok(window.__fincy.S.ruleEdit != null, 'edit not set');
    click('#sh-cat [data-act="close"]'); await wait(50);
    ok(window.__fincy.S.ruleEdit == null, 'ruleEdit not cleared on dismiss');
  });
  check('reset repaints the clock and theme at once', async () => {
    const F = window.__fincy; F.setThemePick('light'); F.reset(); F.setNow(9);
    ok(document.querySelector('#greet').textContent === 'Good morning', 'greeting without waiting');
    F.setNow(14); F.setThemePick('auto'); F.reset(); ok(document.documentElement.dataset.theme === 'dark' && F.S.themePick === 'dark', 'reset applies the pick');
    ok(F.S.now === null, 'clock back to live');
  });
  // Final fix G3
  check('over budget shows over, never a negative rupee', async () => {
    const F = window.__fincy; F.reset(); await wait(50);
    for (let i = 0; i < 30; i++) F.simulatePayment();
    const t = document.querySelector('[data-s="budgets"]').textContent;
    ok(/over/i.test(t) && !/₹-|₹−/.test(t), 'over text: ' + t.slice(0, 120));
    F.reset(); await wait(50);
  });
  check('cash add does not shift the simulate cycle and reset removes its row', async () => {
    const F = window.__fincy; F.reset(); await wait(50); const rows0 = document.querySelectorAll('[data-s="home"] #recent .tx').length;
    click('[data-s="home"] [data-act="add"]'); await wait(50); for (const k of ['1', '2']) click(`[data-key="${k}"]`);
    click('[data-act="save-add"]'); await wait(500);
    const box = document.querySelector('#recent'); ok(box.querySelectorAll('[data-sim]').length >= 1, 'cash row tagged');
    ok(F.simulatePayment().merchant === 'Swiggy', 'first simulate is Swiggy');
    F.reset(); await wait(50);
    ok(document.querySelectorAll('[data-s="home"] #recent .tx').length === rows0 && !box.querySelector('[data-sim]'), 'tagged rows removed');
  });
  // ---- end of checks ----

  (async () => {
    const lines = [];
    let pass = 0, fail = 0;
    for (const t of TESTS) {
      try {
        window.__fincy.reset();
        await wait(0);
        await t.fn();
        pass++; lines.push('PASS ' + t.name);
      } catch (e) {
        fail++; lines.push('FAIL ' + t.name + ': ' + (e && e.message || e));
      }
    }
    lines.push(`DONE ${pass} passed ${fail} failed`);
    const pre = document.createElement('pre');
    pre.id = 'selftest-out';
    pre.textContent = lines.join('\n');
    document.body.appendChild(pre);
  })();
})();
