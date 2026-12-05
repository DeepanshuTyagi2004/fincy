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
