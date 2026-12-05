# Split Entry and Light Theme Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add an always-available + chooser and a 3-step split sheet to the Fincy design prototype, and rework the light theme (card depth, ink-panel anchor, softer dots), with stills, boards and docs updated.

**Architecture:** Everything lives in the single-file prototype `docs/design/fincy-theme/prototype.html` (CSS tokens in `:root`, screen HTML as template strings, one delegated click handler on `#phone`, state object `S`). A new DOM self-test (`selftest.js`, loaded only from `prototype.html#selftest`) runs in headless Chrome under reduced motion and gives every task a red/green cycle. Headless Chrome advances timers under `--virtual-time-budget` but never finishes WAAPI animations, so the self-test always runs in reduced-motion mode; every new animated path therefore needs a reduced-motion branch that completes without WAAPI `onfinish`.

**Tech Stack:** Plain HTML, CSS and JavaScript (no build, no dependencies), headless Google Chrome for the self-test and stills.

**Spec:** `docs/superpowers/specs/2026-12-05-split-entry-and-light-mode-design.md`. Decisions `docs/DECISIONS.md` #41–#44. Read `docs/design/fincy-theme/MOTION.md` (motion tokens and rules) before Task 2.

## Global Constraints

- Design files only. Do not touch `mobile/` or `backend/`.
- Dark theme must not change visually. After Task 6, `screens/dark-01-home.png` … `dark-08-add.png` re-rendered must look the same as at tag `checkpoint-1`.
- Money in split state is integer paise. Display with the new `rsText(paise)` helper: Indian grouping, `₹810` when whole, `₹97.20` otherwise; minus is U+2212 where a sign is shown.
- Motion values from `MOTION.md` §2: emphasized `cubic-bezier(.05,.7,.1,1)`, accelerate `cubic-bezier(.3,0,.8,.15)`, overshoot `var(--e-bounce)`, spring `var(--e-spring)`. Step change: content 30 px + fade, 300 ms emphasized in; out 120 ms accelerate; sheet height 300 ms emphasized. Chooser rows: 520 ms overshoot, 40 ms apart; close in reverse, 200 ms accelerate.
- Every new transition has a reduced-motion path (`html.reduce`): a fade of 150 ms or less, or an instant change, completing without WAAPI `onfinish`.
- Sample data only, synthetic Indian names and obviously fake numbers (`+91 98765 0xxxx`). No real people or brands beyond the merchants already in the prototype (Swiggy, BESCOM, Airtel, Acme Labs) plus Blue Tokai, Uber, DMart.
- Copy is fixed where this plan quotes it in "double quotes". Sentence case, no exclamation marks.
- The repo is public: never add files from `docs/design/inspiration/`.
- Commit after each task on the current branch with a `docs(design):` message and the trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. A typed amount that does not divide evenly (₹1,000 among 3) → each person gets ₹333.33 and the payer's share takes the extra paisa (₹333.34); totals always equal the bill (Task 5 test `equal remainder goes to you`).
2. The contacts permission prompt must never appear before the user taps "Allow contacts", including when step 2 opens with a payment (Task 4 test `no contacts prompt on open`).
3. Tapping + while a sheet is open closes the sheet instead of stacking the chooser on it (Task 2 test `plus closes an open sheet`).
4. Save with nothing valid (no people, unbalanced exact shares, new group with empty name) is disabled, not silently saved (Task 4 `swiggy starts empty`, Task 5 `exact must add up`, `new group needs a name`).
5. A phone number typed with spaces, `+91` or a leading `0` is accepted when it has 10 digits; anything else shows the error (Task 4 test `phone number fallback`).

---

### Task 1: Self-test harness

**Files:**
- Create: `docs/design/fincy-theme/selftest.js`
- Create: `docs/design/fincy-theme/selftest.sh` (executable)
- Modify: `docs/design/fincy-theme/prototype.html` (start block at the end of the script, `reset()`)

**Interfaces:**
- Produces: `prototype.html#selftest` sets reduced motion, shows Home without the splash, exposes `window.__fincy = { S, reset }`, then loads `selftest.js`.
- Produces in `selftest.js`: `wait(ms)`, `click(sel)`, `$(sel)`, `$$(sel)` (array), `text(sel)` (trimmed `textContent`), with `click` throwing when the element is missing, `ok(cond, msg)`, `check(name, fn)`, and a `TESTS` list run in order with `__fincy.reset()` before each. Later tasks append `check(...)` calls to the marked section.
- Output contract: a `<pre id="selftest-out">` appended to `body`, one line per test (`PASS name` or `FAIL name: message`), last line `DONE <p> passed <f> failed`.
- `selftest.sh` prints those lines and exits 0 only when a `DONE` line exists and no line starts with `FAIL`. Chrome path overridable with `CHROME=`; same default as `render.sh`; flags `--headless=new --disable-gpu --virtual-time-budget=60000 --dump-dom`.

- [ ] **Step 1: Write `selftest.js` with three baseline checks** (pass on today's prototype once the hook exists)

```js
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
```

- [ ] **Step 2: Write `selftest.sh`; run it; expect FAIL** (no hook yet, so no `DONE` line; exit 1)

Run: `docs/design/fincy-theme/selftest.sh; echo "exit $?"` — Expected: `exit 1`.

- [ ] **Step 3: Add the `#selftest` hook in `prototype.html`**

In the start block, before the `else` (splash) branch: when `location.hash === '#selftest'`, call `setMotion('reduce')`, show Home (`scr('home').classList.add('show'); enter(scr('home'))`), set `window.__fincy = { S, reset }`, and append `<script src="selftest.js">`. Make `reset()` also clear the island (`#isl` loses `wide`) and restore `#sugg` display, so checks start clean.

- [ ] **Step 4: Run; expect `DONE 3 passed 0 failed`, exit 0**

- [ ] **Step 5: Commit** (`docs(design): prototype self-test harness`)

---

### Task 2: The + chooser

**Files:**
- Modify: `docs/design/fincy-theme/prototype.html`
- Modify: `docs/design/fincy-theme/selftest.js`

**Interfaces:**
- Consumes: `openSheet(name)`, `closeSheet()`, `toast()`, `ic()`, `inr()`, scrim `#scrim`.
- Produces:
  - `const PAY = [...]` (shared with Tasks 3–5), newest first. Each item `{ id, name, paise, when, time, icon, group? , hint? }`:
    `swiggy` Swiggy 48600 "Today" "9:42 PM" food · `bescom` BESCOM electricity 324000 "Today" "4:05 PM" zap, group `flat`, hint "Usually with Flat 302" · `rajesh` rajesh.k@okhdfcbank 120000 "Today" "1:15 PM" send · `bluetokai` Blue Tokai Coffee 64000 "Yesterday" "10:20 AM" food · `uber` Uber 38000 "3 Dec" "8:05 PM" car · `dmart` DMart 215600 "2 Dec" "6:40 PM" cart, group `flat`, hint "Usually with Flat 302".
  - `const rsText = (paise) => string` in the money section (rules in Global Constraints).
  - `S.chooser: boolean`; `openChooser()`, `closeChooser()`.
  - DOM: `#chooser` (`role="dialog"`, `aria-label="New"`) holding a glass card titled "Split a recent payment" with the first 3 `PAY` items as `button.paychip[data-pay=<id>]` ("Swiggy ₹486 · 9:42 PM"), and below it two pills: `button[data-act="split-new"]` ("÷ Split", `divide` icon) and `button[data-act="add-new"]` ("+ Add expense").
  - The FAB becomes `data-act="plus"` with `aria-label="New"`; while the chooser or a sheet is open its label is "Close". The Home "Add" button keeps `data-act="add"`.
  - In this task, `split-new` and `.paychip` only close the chooser; Task 3 wires them to the split sheet.

Behaviour: `plus` → if a sheet is open, `closeSheet()`; else toggle the chooser. Open: scrim on, FAB `.open` (the existing 45° turn), nav gets class `lift` (z-index above the scrim, 47) so × stays tappable, chooser rows spring up from the FAB (card, then pills 40 ms later). Close (scrim, ×, or choosing an item): reverse order, accelerate. `add-new` closes the chooser and opens the Add expense sheet. Position the chooser above the nav (`bottom` about 112 px, side padding 16 px); it must not overlap the nav. `reset()` closes it.

- [ ] **Step 1: Append failing checks to `selftest.js`**

```js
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
```

- [ ] **Step 2: Run `selftest.sh`; expect the 5 new checks FAIL**
- [ ] **Step 3: Implement `PAY`, `rsText`, chooser HTML/CSS, `openChooser`/`closeChooser`, the `plus` and `add-new` actions, nav `lift`, reduced-motion path, `reset()` update**
- [ ] **Step 4: Run; expect all PASS** (8 checks)
- [ ] **Step 5: Commit** (`docs(design): + chooser with recent payments`)

---

### Task 3: Split sheet shell, step 1 and step navigation

**Files:**
- Modify: `docs/design/fincy-theme/prototype.html`
- Modify: `docs/design/fincy-theme/selftest.js`

**Interfaces:**
- Consumes: `PAY`, `rsText`, `closeChooser`, `openSheet`, `closeSheet`, `dmText`.
- Produces:
  - Sheet `#sh-new-split` (`role="dialog"`, `aria-label="Split a payment"`), opened with `openSheet('new-split')`; attribute `data-step="1|2|3"` always reflects the current step.
  - `S.sp = { step, pay, paise, note, group, people: Set, saveGroup, groupName, mode: 'eq', shares: {}, paidBy: 'me' }` and `openSplit(payId?: string)` (resets `S.sp`; step 2 with that payment, else step 1), `goStep(n: 1|2|3)` (direction from old vs new step).
  - Header: back `button[data-act="sp-back"]` (hidden on step 1), three step dots `.spdots i` (current one `.on`), close `button[data-act="close"]`.
  - Step 1 pane: title "What are you splitting?", caption "Found in the last 7 days", one `button.payrow[data-pay=<id>]` per `PAY` item (icon tile, name, "when · time", amount; the hint line under the name when present), then a quieter `button[data-act="sp-type"]` "Type an amount instead".
  - Typed-amount mode inside step 1 (replaces the list, back arrow returns to the list): dot-matrix display `#spAmt` (same look as `#dmAmt`), note field `input#spNote` placeholder "What was it for? (optional)", keypad `button[data-spkey]` (same keys and limits as Add: no leading 0, max 6 digits, `del`), and `button[data-act="sp-amount-next"]` "Next", disabled while the amount is empty.
  - Step 2 in this task: only the title `#spTitle` = "Split ₹3,240 · BESCOM electricity", or for a typed amount "Split ₹1,000 · " + note, or "Cash" when the note is empty. Task 4 fills the rest.
  - Wiring: `.paychip` and `.payrow` → `openSplit(id)` (chooser closes first); `split-new` → `openSplit()`.

Step transition and height animation per Global Constraints; under reduced motion the pane swaps instantly. The sheet's max height is 790 px; panes scroll inside if needed and the footer (Task 4) never scrolls away.

- [ ] **Step 1: Append failing checks**

```js
const openFromChooser = async (sel) => { click('#fab'); await wait(50); click(sel); await wait(50); };
check('split pill opens step 1 with found payments', async () => {
  await openFromChooser('[data-act="split-new"]');
  ok($('#sh-new-split').classList.contains('on') && $('#sh-new-split').dataset.step === '1', 'step');
  ok($$('#sh-new-split .payrow').length === 6, 'rows');
  ok(text('.payrow[data-pay="bescom"]').includes('Usually with Flat 302'), 'hint');
  ok($('[data-act="sp-back"]').hidden, 'back visible on step 1');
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
  ok($('[data-act="sp-amount-next"]').disabled, 'next enabled when empty');
  for (const k of ['0', '1', '0', '0', '0']) click(`[data-spkey="${k}"]`);
  $('#spNote').value = 'Dinner'; click('[data-act="sp-amount-next"]'); await wait(50);
  ok(text('#spTitle') === 'Split ₹1,000 · Dinner', text('#spTitle'));
});
```

- [ ] **Step 2: Run; expect the 4 new checks FAIL**
- [ ] **Step 3: Implement the sheet, `S.sp`, `openSplit`, `goStep`, step 1 list and typed-amount mode, wiring, step and height animation with reduced-motion path**
- [ ] **Step 4: Run; expect all PASS** (12 checks)
- [ ] **Step 5: Commit** (`docs(design): split sheet step 1 and step navigation`)

---

### Task 4: Step 2, split with whom

**Files:**
- Modify: `docs/design/fincy-theme/prototype.html`
- Modify: `docs/design/fincy-theme/selftest.js`

**Interfaces:**
- Consumes: `S.sp`, `openSplit`, `goStep`, `rsText`, `PAY[].group`.
- Produces:
  - `const PEOPLE` (recent people, first five shown in the People row in this order): `rohan` Rohan Mehta · `priya` Priya Nair · `kabir` Kabir Shah (not on Fincy) · `meera` Meera Iyer · `dev` Dev Malhotra; also in groups only: `sana` Sana Khan, `tanvi` Tanvi Rao, `vikram` Vikram Joshi. Each has `phone` and `onFincy`: phones `+91 98765 01001` (rohan) to `+91 98765 01008` (vikram) in the order listed; all on Fincy except Kabir.
  - `const GROUPS = { flat: { name: 'Flat 302', members: ['rohan','priya','kabir'] }, goa: { name: 'Goa trip', members: ['meera','sana','tanvi','dev'] }, office: { name: 'Office lunch', members: ['dev','vikram'] } }` (matches the Splits tab head counts, the user included).
  - `const CONTACTS`: Ananya Gupta, Arjun Reddy (not on Fincy), Ishaan Kapoor, Neha Singh (not on Fincy), Zoya Ahmed; same shape as `PEOPLE`, phones `+91 98765 02001` to `02005` in order. Picking a contact adds it to `PEOPLE` for the session.
  - `S.contacts: 'ask' | 'allowed' | 'denied'` (lives outside `S.sp`, persists across sheet opens; `reset()` sets `'ask'`).
  - DOM in step 2: search `input#spSearch` (placeholder "Search name or phone number"); "Groups" row of `button.grp[data-grp=<id>]` plus `button[data-act="sp-newgroup"]` "+ New group"; "People" row of `button.person[data-person=<id>]` (avatar initial + first name); contacts area `#spContacts`; save-as-group row `#spSaveGroup` (toggle `button[data-act="sp-savegroup"]` with `aria-pressed`, name field `input#spGroupName` placeholder "Group name", shown when on); footer `#spFoot` with `#spSum`, `button[data-act="sp-save"]` "Save split" and `button[data-act="sp-adjust"]` "Adjust shares ›".
  - Stand-in system prompt `#sysPrompt` (OS-style alert above the sheet: "Allow Fincy to access your contacts?", body "Fincy uses names and numbers to find people to split with. They stay on this phone.", buttons `[data-act="sys-deny"]` "Don't allow" and `[data-act="sys-allow"]` "Allow").
  - `function splitCount(): number` = `S.sp.people.size + 1`; `function eachPaise(): number` = `Math.floor(S.sp.paise / splitCount())`. Task 5 uses both.

Rules:
- On entering step 2 with a payment that has `group`, that group is selected and its members are in `people`.
- Tapping a group selects it (only one) and sets `people` to its members; tapping it again clears both.
- Tapping a person toggles them; if a group was selected, the group is deselected and `people` keeps the edited set.
- `#spSum`: no people → "Pick people to split with", and Save and Adjust are `disabled`; otherwise "{n} people · {rsText(each)} each".
- Search filters people, groups and (when allowed) contacts by case-insensitive name, or by digits contained in the phone number when the query has 2+ digits.
- Contacts card when `ask`: "Find anyone in your contacts. Fincy reads names and numbers only on this phone." with `button[data-act="sp-allow"]` "Allow contacts". The system prompt shows only after that tap. `allowed`: `button.contact[data-contact=<id>]` rows under a "From contacts" label; not-on-Fincy rows show "Not on Fincy yet · invite by SMS"; tapping adds and selects the person. `denied`: card becomes "Type a phone number" with `input#spPhone` (`inputmode="tel"`) and `button[data-act="sp-add-phone"]` "Add". Normalise by stripping spaces, a leading `+91` and a leading `0`; exactly 10 digits adds and selects a person named "+91 NNNNN NNNNN" (not on Fincy); otherwise `#spPhoneErr` shows "Enter a 10-digit mobile number".
- `#spSaveGroup` is visible only when 2+ people are picked and no group is selected. "+ New group" deselects any group, turns the toggle on and focuses the name field.

- [ ] **Step 1: Append failing checks**

```js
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
check('phone number fallback', async () => {
  await openPay('swiggy'); click('[data-act="sp-allow"]'); await wait(50); click('[data-act="sys-deny"]'); await wait(50);
  const p = $('#spPhone'); p.value = '12345'; click('[data-act="sp-add-phone"]'); await wait(50);
  ok(text('#spPhoneErr') === 'Enter a 10-digit mobile number', 'error');
  p.value = '+91 98765 43210'; click('[data-act="sp-add-phone"]'); await wait(50);
  ok(text('#sh-new-split').includes('+91 98765 43210') && text('#spSum').startsWith('2 people'), 'added');
});
check('new group button', async () => {
  await openPay('bescom'); click('[data-act="sp-newgroup"]'); await wait(50);
  ok(!on('.grp[data-grp="flat"]') && $('[data-act="sp-savegroup"]').getAttribute('aria-pressed') === 'true' && !$('#spGroupName').hidden, 'state');
});
```

- [ ] **Step 2: Run; expect the 10 new checks FAIL**
- [ ] **Step 3: Implement data, step 2 UI, rules, stand-in system prompt, `splitCount`/`eachPaise`**
- [ ] **Step 4: Run; expect all PASS** (22 checks)
- [ ] **Step 5: Commit** (`docs(design): split step 2 with groups, people and contacts`)

---

### Task 5: Step 3 and saving a split

**Files:**
- Modify: `docs/design/fincy-theme/prototype.html` (also add `id="owe"` with `data-count="350"` to the Splits tab "You owe" figure, and `id="groups"` to its groups card)
- Modify: `docs/design/fincy-theme/selftest.js`

**Interfaces:**
- Consumes: `S.sp`, `splitCount`, `eachPaise`, `GROUPS`, `PEOPLE`, `goStep`, `toast`, `countTo`, `closeSheet`.
- Produces:
  - Step 3 pane: title "How to split"; segmented `#spMode` with `button[data-spmode="eq|ex|pc"]` "Equally" / "Exact" / "Percent" (same look as `.seg`); one `.sharerow[data-who="me|<id>"]` per participant ("You" first); in Equally the amount is text, in Exact and Percent an `input[data-share=<who>]` (`inputmode="decimal"`); `#spLeft`; "Paid by" chips `button[data-paid="me|<id>"]` ("You" selected by default); Save `button[data-act="sp-save"]` in the footer (same footer as step 2, so one Save).
  - `function sharesPaise(): Record<who, number>`: Equally → everyone `eachPaise()`, payer-side remainder: the share of `me` gets `S.sp.paise − eachPaise() × (n − 1)`; Exact → parsed rupee inputs to paise; Percent → `round(paise × pct / 100)` with the rounding difference added to `me`.
  - `#spLeft`: "Adds up" when Exact sums to the bill or Percent sums to 100; else "{rsText(diff)} left to assign" / "{rsText(diff)} over" (Percent: "{x}% left" / "{x}% over"). Save is disabled unless it adds up.
  - Save (from step 2 or 3): the button narrows to a circle and the check draws (reuse the `.save.done` look, scoped to this sheet; reduced motion: instant); after 520 ms the island shows, after 1100 ms the sheet closes.
    - Title: "Split saved in {group name}" when a group is selected or saved as new, else "Split saved".
    - Subtitle, paid by you: owed-to-you people's first names, "A owes you X" / "A and B owe you X" / "A, B +N owe you X"; X is `rsText(each)` when every share is equal, else "{rsText(total owed)} in all".
    - Subtitle, paid by someone else: "You owe {first name} {rsText(my share)}".
    - Totals: paid by you → `#owed` `data-count` += owed total in rupees; paid by someone else → `#owe` `data-count` += my share. If the Splits tab is visible, count up from the old value.
    - A new group appends a row to `#groups` (avatar stack of initials, name, "{n} people") with the existing flash, and is added to `GROUPS`.
    - Splitting `bescom` hides `#sugg`.
  - New-group validation: toggle on and empty name → Save disabled and `#spGroupName` placeholder reads "Name the group".

- [ ] **Step 1: Append failing checks**

```js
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
```

`reset()` must restore `#owed`/`#owe` counts (1620/350), remove appended group rows and drop session-added groups and people, so checks stay independent.

- [ ] **Step 2: Run; expect the 7 new checks FAIL**
- [ ] **Step 3: Implement step 3, `sharesPaise`, validation, save sequence, totals, group row, `reset()` additions**
- [ ] **Step 4: Run; expect all PASS** (29 checks)
- [ ] **Step 5: Commit** (`docs(design): split step 3 and save`)

---

### Task 6: Light theme

**Files:**
- Modify: `docs/design/fincy-theme/prototype.html`
- Modify: `docs/design/fincy-theme/selftest.js`

**Interfaces:**
- Consumes: none from Tasks 2–5 (it can be built in parallel, but runs after them so the new sheet is styled too).
- Produces: light tokens, `--ink`, `--nav-shadow`, the `.ink` scope, and the Home `.hero-wrap` structure.

Changes (light only unless stated):
- `:root[data-theme=light]`: `--bg:#EFEFEC`; `--glass:rgba(255,255,255,.82)`; `--glass-line:rgba(0,0,0,.06)`; `--glass-shadow:0 1px 2px rgba(17,17,19,.05),0 10px 28px rgba(17,17,19,.07)`; `--dm-on:#A3A3AA`; `--dm-off:rgba(0,0,0,.05)`; `--ink:#121214`; `--nav-shadow:0 2px 6px rgba(17,17,19,.06),0 16px 40px rgba(17,17,19,.12)`. Dark gets `--nav-shadow:0 16px 40px rgba(0,0,0,.25)` (today's value) and `.nav` uses it.
- Ink scope: change the dark token selector from `:root{` to `:root,:root[data-theme=light] .ink{` so any `.ink` element inside light renders with dark tokens. Light `.ink` blocks get `background:var(--ink)`, radius 32, the light card shadow, `color:var(--text)`.
- Home: wrap the hero as `<div class="hero-wrap ink" data-in><div class="hero-art">${fluted(350, 236, 16)}</div><div class="hero">…</div></div>`; move the hero's `margin-top:26px` and `data-in` to the wrapper. Dark: `.hero-art{display:none}` and the wrapper adds nothing, so dark Home is unchanged. Light: `.art-wrap` hidden; wrapper is an ink panel (padding 14 px, `overflow:hidden`, `position:relative`), `.hero-art` fills it behind the `.hero`, which keeps its dark glass from the ink scope.
- Split page: add `ink` to the `.card-art` element.
- At most one ink panel per screen (Home: hero; Split the bill: bill card; nowhere else).
- Contrast (computed for this plan, keep these values): light `text-3` on `bg` 4.65, on cards 5.23, on `surface-2` 4.57; teal on `bg` 5.00; dark `text-3` on ink 5.19.

- [ ] **Step 1: Append failing checks**

```js
const cssVar = (el, v) => getComputedStyle(el).getPropertyValue(v).trim();
check('light tokens and ink scope', async () => {
  document.documentElement.dataset.theme = 'light'; await wait(50);
  ok(cssVar(document.documentElement, '--bg') === '#EFEFEC', 'bg ' + cssVar(document.documentElement, '--bg'));
  ok(cssVar(document.documentElement, '--dm-on') === '#A3A3AA', 'dm-on');
  ok(cssVar($('.hero-wrap'), '--text') === '#F4F4F5', 'ink not dark inside');
  ok(getComputedStyle($('.art-wrap')).display === 'none', 'art-wrap shown in light');
  ok($$('[data-s="home"] .ink').length === 1 && $$('[data-s="split"] .ink').length === 1, 'one ink per screen');
  document.documentElement.dataset.theme = 'dark';
});
check('dark home unchanged structure', async () => {
  ok(getComputedStyle($('.hero-art')).display === 'none' && getComputedStyle($('.art-wrap')).display !== 'none', 'dark');
});
```

- [ ] **Step 2: Run; expect the 2 new checks FAIL**
- [ ] **Step 3: Implement the token, ink, Home and Split card changes**
- [ ] **Step 4: Run; expect all PASS** (31 checks). Token values are compared as written, so write them in upper case exactly as above.
- [ ] **Step 5: Visual check:** render `#still-dark-home`, `#still-light-home`, `#still-light-split` with the `render.sh` `shot` flags to the scratchpad and look at them. Dark Home matches `screens/dark-01-home.png`; light Home has the ink hero with the teal sculpture, white cards with visible edges and lighter dots.
- [ ] **Step 6: Commit** (`docs(design): light theme with ink anchor and card depth`)

---

### Task 7: Stills, boards and docs

**Files:**
- Modify: `docs/design/fincy-theme/prototype.html` (still views, side panel "Try this")
- Modify: `docs/design/fincy-theme/render.sh`, `board.html`
- Modify: `docs/design/fincy-theme/MOTION.md`, `README.md`
- Regenerate: `screens/*.png` (20), `fincy-dark.png`, `fincy-light.png`

**Interfaces:**
- Consumes: `openChooser`, `openSplit` (Tasks 2–3).
- Produces: still views `chooser` (Home with the chooser open) and `who` (Home with `openSplit('bescom')` at step 2, Flat 302 selected), opened without animation.

- [ ] **Step 1: Add the two still views** to the `#still-<theme>-<view>` handler.
- [ ] **Step 2: `render.sh`:** add `chooser who` / `09-chooser 10-split-who` to the view lists; board size `1896x3120` (three rows of four). **`board.html`:** add `['09-chooser', 'New: chooser']`, `['10-split-who', 'Split with whom']`; light swatches Background `#EFEFEC` and a seventh swatch `Ink` `#121214`.
- [ ] **Step 3: Run `render.sh`** and open both boards. Expected: 10 phones per board, nothing clipped at the bottom, light board shows ink heroes. If the board clips, raise the height and note it.
- [ ] **Step 4: Run `selftest.sh`; expect `DONE 31 passed 0 failed`** (stills must not break the test run).
- [ ] **Step 5: Docs.**
  - `MOTION.md` §3 add rows: "+ chooser" (scrim; card and pills rise from the FAB with overshoot, 520 ms, 40 ms apart; close reversed, 200 ms accelerate), "Sheet step change" (shared axis: 30 px plus fade, 300 ms emphasized in, 120 ms accelerate out; back reverses direction), "Sheet height" (animates to the new step's height, 300 ms emphasized). §4 light glass value becomes white 82% with a 1 px black 6% border; add the ink panel rule. §5 unlit dots black 5% in light, lit `#A3A3AA`.
  - `README.md`: colour table (light `bg` `#EFEFEC`, new `ink` row, glass and dots note), contrast line (light lowest: `text-3` on `surface-2` 4.57, on `bg` 4.65), screens 9 and 10, file list adds `selftest.js` / `selftest.sh`, "Still open" adds the contacts permission compliance note (DECISIONS #43).
  - Side panel "Try this": replace the `+` line with "**+** opens the chooser: tap a recent payment to split it in two more taps."
- [ ] **Step 6: Commit** (`docs(design): stills, boards and docs for split entry and light theme`)

---

### After the tasks (controller, main thread)

- Republish the artifact `b5ea30d8-9bb2-4bbe-8a2d-1f6a1b8f6066` (base version `1796485071-1f7d`) with `index.html` = `prototype.html` and `fonts/Geist-Variable.woff2`. `selftest.js` is not published; the `#selftest` hook is harmless without it.
- Update `docs/STATUS.md` (session log, Built, Waiting on owner) per `CLAUDE.md`.
