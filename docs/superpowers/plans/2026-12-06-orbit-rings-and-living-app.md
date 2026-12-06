# Orbit · Rings and Living App Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Restyle the 16 new prototype screens to Orbit · Rings, add the full Orbit profile with 7 new pages, and make the whole prototype feel alive and connected.

**Architecture:** Everything stays in `docs/design/fincy-theme/prototype.html` (templates as JS strings in `#phone`, one click delegate, state `S`, orb engine, flow layer, `openScreen`/`push`/`back`). Shared Rings primitives render every orbit; a small money model plus a pulse drive the living layer; flights hook into navigation. The 23 approved mockups in `docs/design/fincy-theme/rings-reference/*.dc.html` are the visual reference (they use a different template format: port the composition, not the syntax).

**Tech Stack:** Plain HTML/CSS/JS, the existing WebGL orb engine, headless Chrome self-test and stills, Python 3 + Pillow (`/usr/bin/python3`) for `pixdiff.py`.

**Spec:** `docs/superpowers/specs/2026-12-06-orbit-rings-and-living-app-design.md` (read in full, including §9 calls). Decisions #71-#74 in `docs/DECISIONS.md`.

## Global Constraints

- The 10 existing screens keep their layout and components; only motion, light, links and text values from the money model may change (#71).
- Colour beyond teal only in orbs and orb-tinted light; teal keeps its #39 roles; spent plain with `−`, received teal with `+`.
- Every new or restyled screen works in dark and light (light: same composition, light tokens) and in reduced motion (no ambient motion; functional countdowns still tick).
- At most two live blur layers on screen; one WebGL context for orbs.
- Existing `data-act` hooks, element ids and still names stay. An existing check may be edited only where the restyle changes DOM shape but not behaviour; name each edited check in the commit message.
- Simulate payment cycles: Swiggy −₹486 (Food & dining), Uber −₹212 (Transport), BigBasket −₹1,140 (Groceries); with no simulated payment every figure equals today's literal.
- Clock `S.now` (IST hour 0-23, `null` = real time): theme Auto = light 06:00-18:00, dark otherwise; greeting: 5-11 "Good morning", 12-16 "Good afternoon", otherwise "Good evening" (keeps today's text at night).
- Referral copy "Invite friends, you both get 1 month of Premium" (#72); personality pill "Steady saver" (#73); profile pills "Premium · renews 6 Jan".
- Self-test: `bash docs/design/fincy-theme/selftest.sh` → `DONE <n> passed 0 failed` (n grows; currently 131). Layout proof: `OUT=/tmp/legacy SUFFIX=-legacyav-static STILLS_ONLY=1 bash docs/design/fincy-theme/render.sh` then `/usr/bin/python3 docs/design/fincy-theme/pixdiff.py docs/design/fincy-theme/.baseline /tmp/legacy` — compare only the first 20 files (existing screens); run under CPU raster as `.baseline` requires (see README "Legacy-avatar proof").
- Branch `feat/prototype-living-app`; commits end with a blank line then `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No emulator or device.

## Review Focus

1. **Simulate payment repeated many times** (cycling past the 3 seeds): figures keep adding correctly, rows don't duplicate ids, `reset()` restores every literal. Test in Task 7.
2. **Flight interrupted** (back pressed or tab switched mid-flight, or reduced motion): no clone left in the DOM, target visible. Test in Task 10.
3. **Theme set by hand while Auto clock changes** (side-panel Time moved while Theme = Dark): theme stays Dark; greeting still follows. Test in Task 9.
4. **Living off** (side panel) or **still mode**: no ambient animation, twinkle timer or parallax listener running, stills identical across runs. Test in Task 8.
5. **Light theme on Rings screens**: rings, dot arcs and glass readable (text ≥4.5:1 tokens only, no hard-coded dark colours). Test in Task 1 (computed colours come from CSS variables) and manual review per task.

---

### Task 1: Rings primitives and the static still switch

**Files:** Modify `docs/design/fincy-theme/prototype.html` (CSS block; JS helpers after the orb engine ~line 820; still start block), `docs/design/fincy-theme/selftest.js`.

**Interfaces — Produces:**
- `rings(size: number, opts?: { rings?: 2|3, center: string, sats?: {angle:number, ring:number, html:string}[], cls?: string }): string` — markup: `.rg` box (size×size) with dashed `.rg-ring` circles (slow rotate class `.rg-spin`, off under `.reduce` and `.still`), one `.rg-node` teal dot per ring, the centre slot and absolutely placed satellites.
- `sat(content: string, label: string, value?: string): string` — glass pill `.sat` (orb or glyph + label + value; value teal when it starts with `+`).
- `dotArc(n: number, lit: number, opts?: { radius:number, teal?:number }): string` — `.darc` ring of `n` dots, first `lit` lit, first `teal` of those teal.
- `dotDigits(text: string, opts?): string` — wrapper over existing `dmText` for 5×7 digits.
- Still hash part `static` (`#still-dark-home-legacyav-static` or `#still-dark-home-static`): sets `S.living = false` before render (used by Task 8; until then a no-op flag).
- `__fincy` gains `{ rings, dotArc }`.

- [ ] **Step 1: Failing checks**

```js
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
```

- [ ] **Step 2:** Run self-test → the 4 new checks FAIL, others pass.
- [ ] **Step 3:** Implement the helpers and CSS (ring colour from a new `--ring` token: dark `rgba(255,255,255,.12)`, light `rgba(0,0,0,.10)`; nodes teal), the `static` hash part, and the `__fincy` exports.
- [ ] **Step 4:** Self-test all pass; legacy proof (Global Constraints) identical for the 20 existing stills.
- [ ] **Step 5:** Commit `feat(prototype): Rings primitives and static still switch`.

---

### Task 2: First-run screens in Rings

**Files:** Modify `prototype.html` (flow templates `signin otp name swipes sms shortcuts notif import smsdenied importfail lock`), `selftest.js` (only DOM-shape edits allowed by Global Constraints).

**Interfaces — Consumes:** Task 1 helpers. **Produces:** nothing new; all existing hooks (`tc-start`, `phone-field`, `otp-get`, `sms-allow`, `import-done`, `unlock-pin`, `data-pin`…) and ids (`#otpResend`, `#otpErr`…) keep working.

Reference files: `rings-reference/{signin,otp,swipes,sms,import,lock}-a-orbit.dc.html`. Name, shortcuts, notif, smsdenied, importfail have no reference: give them the same Rings language (centre object + rings + glass rows).

- [ ] **Step 1: Failing check**

```js
check('first-run screens are in Rings', async () => {
  for (const f of ['signin','otp','swipes','sms','import','lock']) ok(document.querySelector(`[data-f="${f}"] .rg`), 'no rings on ' + f);
  ok(document.querySelector('[data-f="otp"] .darc') && document.querySelector('[data-f="import"] .dm'), 'otp arc or import digits');
});
```
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Restyle the templates to match the references in composition and content (§9 Fidelity), both themes.
- [ ] **Step 4:** Self-test all pass; legacy proof identical; render `signin otp swipes sms import lock` stills dark and light into the scratchpad and open two to check they match the reference.
- [ ] **Step 5:** Commit `feat(prototype): first-run screens in Orbit · Rings`.

---

### Task 3: Orbit profile scroll and Settings in Rings

**Files:** Modify `prototype.html` (`profile`, `settings` and its sub-pages, `banks`, `editprofile` headers), `selftest.js`.

**Interfaces — Consumes:** Task 1; existing `#moodLine`, `#planBadge`, `open-banks`, `open-settings`, `open-recurring`, `edit-profile`, `paywall` hooks. **Produces:** profile row hooks for Task 4: `open-year`, `open-milestones`, `open-rules`, `open-invite`, `open-upi`, `open-language`, `open-help` (each handled by Task 4; until then they may call `openScreen` on a not-yet-existing screen and do nothing). `#personality` pill.

Profile order (spec §4): orbit hero (`rings` with Rohan +₹1,240, Meera −₹350, HDFC ••4821, ICICI ••0937 on the rings, user orb centre 108 px), name "Aarav Sharma", `#moodLine`, pills `#planBadge` "Premium · renews 6 Jan" (Free: "Free") and `#personality` "Steady saver"; This month tiles (savings rate 34% with dot bar, 19-day streak, 23 splits settled ₹14,800 back, 7 mo 412 payments); Your year in dots card (`open-year`); Milestones row (`open-milestones`); Your circle card (net +₹1,270, 8 people · 3 groups) and invite card (`open-invite`); Money & accounts rows (Bank accounts 2, My UPI IDs 3, Recurring payments 5, Categories & rules 12 learned, Budgets & goals, Import a statement, Export data); Preferences (Notifications, Privacy & app lock, Appearance, Language, SMS & data sources); Fincy (Premium, What's new, Help & FAQ, Send feedback, Rate Fincy, Legal); Sign out; "Fincy 0.1.0 · Made in India".

- [ ] **Step 1: Failing checks**

```js
check('profile is the orbit scroll', async () => {
  click('[data-act="profile"]'); await wait(100); const p = document.querySelector('[data-s="profile"]');
  ok(p.querySelector('.rg') && p.querySelectorAll('.sat').length >= 4, 'orbit');
  ok(/Steady saver/.test(p.textContent) && /you both get 1 month of Premium/.test(p.textContent) && /renews 6 Jan/.test(p.textContent), 'copy');
  for (const a of ['open-year','open-milestones','open-rules','open-invite','open-upi','open-language','open-help']) ok(p.querySelector(`[data-act="${a}"]`), 'missing ' + a);
});
check('settings in Rings with Auto theme option', async () => {
  click('[data-act="profile"]'); await wait(100); click('[data-act="open-settings"]'); await wait(100);
  ok(document.querySelector('[data-s="settings"] [data-theme-pick="auto"]'), 'no Auto');
});
```
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Build (Auto option only renders here; Task 9 makes it work — until then picking it behaves like System).
- [ ] **Step 4:** Self-test all pass; legacy proof identical.
- [ ] **Step 5:** Commit `feat(prototype): Orbit profile scroll and Rings settings`.

---

### Task 4: The 7 new profile pages

**Files:** Modify `prototype.html`, `selftest.js`.

**Interfaces — Consumes:** Task 3 hooks, Task 1 helpers, `openScreen`, `openSheet('cat')`, `toast`. **Produces:** pushed screens `data-s`: `year`, `milestones`, `rules`, `invite`, `upi`, `language`, `help`; stills registered in `STILLS` with the same names; `S.lang` (default `'en'`), `S.upiPrimary` (default `'aarav@okhdfcbank'`), `RULES` array (reset restores).

Content: spec §4 and the references `rings-reference/{year,milestones,rules,invite,upi,language,help}-a-orbit.dc.html`. Behaviour: rules row → `openSheet('cat')` to change, "Remove" deletes the row; invite Share link / Copy code → toast; upi "Make primary"; language select changes only `#langPreview`; help FAQ rows expand/collapse.

- [ ] **Step 1: Failing checks**

```js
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
check('language changes only the preview', async () => {
  await toProfile(); click('[data-act="open-language"]'); await wait(100);
  click('[data-act="lang-pick"][data-lang="hi"]'); ok(window.__fincy.S.lang === 'hi' && !/^[\x00-\x7F]*$/.test(document.querySelector('#langPreview').textContent), 'preview');
});
check('help FAQ expands', async () => {
  await toProfile(); click('[data-act="open-help"]'); await wait(100);
  click('[data-act="faq"]'); ok(document.querySelector('[data-s="help"] .faq.open'), 'not open');
});
```
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Build the pages (data-attributes `data-rule`, `rule-remove`, `lang-pick` + `data-lang`, `#langPreview`, `faq` + `.faq.open`, `upi-primary`, `invite-share`, `invite-copy`).
- [ ] **Step 4:** Self-test all pass; legacy proof identical.
- [ ] **Step 5:** Commit `feat(prototype): seven new profile pages in Rings`.

---

### Task 5: Money and splits screens in Rings

**Files:** Modify `prototype.html` (`alltx`, `inbox`, `group`, `person`, `#sh-settle`, `#sh-more` look), `selftest.js`.

**Interfaces — Consumes:** Task 1; all existing hooks and ids (`#txSearch`, `#txLock`, `data-filter`, `notif-open`, `mark-read`, `open-group`, `open-person`, `group-add`, `settle*`). Reference: `rings-reference/{alltx,inbox,group,person,settle}-a-orbit.dc.html`.

- [ ] **Step 1: Failing check**

```js
check('money screens are in Rings', async () => {
  click('[data-act="search"]'); await wait(100); ok(document.querySelector('[data-s="alltx"] .rg'), 'alltx');
  window.__fincy.reset(); click('[data-act="inbox"]'); await wait(100); ok(document.querySelector('[data-s="inbox"] .rg'), 'inbox');
  window.__fincy.reset(); click('[data-go="splits"]'); await wait(100); click('[data-act="open-group"][data-id="flat"]'); await wait(100);
  ok(document.querySelector('[data-s="group"] .rg .orb'), 'group');
});
```
- [ ] **Step 2:** Run → FAIL. **Step 3:** Restyle. **Step 4:** Self-test all pass; legacy proof identical. **Step 5:** Commit `feat(prototype): money and splits screens in Orbit · Rings`.

---

### Task 6: Premium screens in Rings

**Files:** Modify `prototype.html` (`#ov-countdown`, `#ov-block`, `paywall`, `lockedCard`, `trends`, `recurring`, `#sh-budget` look), `selftest.js`.

**Interfaces — Consumes:** Task 1; hooks `go-unlimited`, `save-after`, `block-not-now`, `plan-pick`, `buy`, `restore`, `paywall`; ids `#txLock`; prices stay above the fold (existing check). Reference: `rings-reference/{splitlimit,paywall,trends}-a-orbit.dc.html` (block: same language as countdown).

- [ ] **Step 1: Failing check**

```js
check('premium screens are in Rings', async () => {
  window.__fincy.setPlan('free'); window.__fincy.S.splitsToday = 3;
  ok(document.querySelector('#ov-countdown .darc') && document.querySelector('#ov-block .rg'), 'gates');
  click('[data-act="profile"]'); await wait(100); click('[data-act="paywall"]'); await wait(100);
  ok(document.querySelector('[data-s="paywall"] .rg'), 'paywall');
});
```
- [ ] **Step 2-5:** As Task 5; commit `feat(prototype): premium screens in Orbit · Rings`.

---

### Task 7: Money model and the payment ripple

**Files:** Modify `prototype.html` (new `// ---------- money model ----------` section; Home hero/week/recent, Insights pie amounts, Budgets gauge text, Notifications, All transactions read from it), `selftest.js`.

**Interfaces — Produces:**
- `MONEY` (seeded so every figure equals today's literal): `{ monthSpent: paise, week: [paise×7], cats: {name: paise}, budgets: {name: {limit, used}}, recent: [...], }` and `moneyReset()` (called from `reset()`).
- `simulatePayment(): { merchant, paise, cat }` — cycles the 3 seeds (Global Constraints), updates `MONEY`, `TX_HISTORY` (new id each time), `NOTIFS`, then runs the ripple in this order with `stagger` 120 ms (instant under reduced motion): island → Home recent new row → week dot for today → Insights category amount/share → budget gauge → bell dot + new Notifications item → All transactions row → `Orbs.setState('pay')`. Off-screen screens update data only.
- `#simPay` calls it; existing payment-saving paths (Add expense save) call the same ripple for their payment.

- [ ] **Step 1: Failing checks**

```js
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
```
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement; replace literals in the touched elements with values from `MONEY` formatted by existing `inr`/`rsText` (markup and classes unchanged). **Step 4:** Self-test all pass; legacy proof identical (seed = literals). **Step 5:** Commit `feat(prototype): money model and payment ripple across screens`.

---

### Task 8: Ambient light, twinkle, parallax, Living switch

**Files:** Modify `prototype.html` (one `#amb` layer behind screens inside `#phone`; side panel `#livingSeg` On/Off), `selftest.js`.

**Interfaces — Consumes:** `S.orb`, `Orbs` state changes, `HUES[orbHue('me')]`. **Produces:** `S.living` (default `true`; `false` in still `static` mode), `setLiving(on: boolean)`, `Living.running: boolean` (ambient animation or twinkle timer or parallax listener active).

Pulse → ambient: calm low strength, slow drift; over stronger, faster; payday/premium bright swell then back; pay one pulse. Field = user hue + teal radial gradients, lower strength in light theme. Fluted sculpture drift duration follows the pulse. Twinkle: every 2.5-4 s light 1-2 unlit dots in visible dot charts for 600 ms. Parallax: sculpture translates up to 12 px with screen scroll. All stop when `S.living` is false, under `.reduce`, or `.still`. The ambient layer must not add a live blur layer (use pre-blurred gradients, no `backdrop-filter`).

- [ ] **Step 1: Failing checks**

```js
check('ambient follows the pulse', async () => {
  const F = window.__fincy; setMotionFull(); // helper: remove html.reduce for this check, restore after (see existing check that turns reduce off)
  F.Orbs.setState('over'); await wait(500); ok(document.querySelector('#amb').dataset.pulse === 'over', 'pulse attr');
});
check('living off stops everything', async () => {
  const F = window.__fincy; F.setLiving(false); await wait(50); ok(!F.Living.running, 'still running');
});
check('reduced motion stops ambient', async () => { ok(!window.__fincy.Living.running, 'running under reduce'); });
```
(Implement `setMotionFull` in selftest.js the way the existing motion check toggles `reduce`; restore in a `finally`.)
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement; `reset()` restores `S.living = true`. **Step 4:** Self-test all pass; legacy proof with `-static` identical. **Step 5:** Commit `feat(prototype): ambient light, twinkle and parallax driven by the pulse`.

---

### Task 9: Clock, Auto theme and greeting

**Files:** Modify `prototype.html` (Settings Auto option from Task 3, side panel `#timeSeg` Morning 9 / Afternoon 14 / Evening 19 / Night 23 / Live), `selftest.js`.

**Interfaces — Produces:** `S.now: number|null`, `S.themePick` gains `'auto'`, `setNow(h: number|null)`, `nowHour(): number` (IST), `greeting(h): string`, ambient dawn (5-7) / dusk (17-19) tint class on `#amb`. Home greeting element gets id `#greet` (text only; layout unchanged).

- [ ] **Step 1: Failing checks**

```js
check('auto theme follows the clock', async () => {
  const F = window.__fincy; F.setThemePick('auto'); F.setNow(9); ok(document.documentElement.dataset.theme === 'light', '9h'); F.setNow(21); ok(document.documentElement.dataset.theme === 'dark', '21h');
});
check('greeting follows the hour', async () => {
  const F = window.__fincy; F.setNow(9); ok(document.querySelector('#greet').textContent === 'Good morning', 'am'); F.setNow(14); ok(document.querySelector('#greet').textContent === 'Good afternoon', 'pm'); F.setNow(19); ok(document.querySelector('#greet').textContent === 'Good evening', 'eve');
});
check('manual theme ignores the clock', async () => {
  const F = window.__fincy; F.setThemePick('dark'); F.setNow(9); ok(document.documentElement.dataset.theme === 'dark', 'changed');
});
```
(`__fincy` gains `setNow`, `setThemePick`; `setThemePick(p)` is what Settings and the side panel call.)
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement; stills keep `S.now = 19` so existing stills keep "Good evening". `reset()` restores `S.now = null` and theme pick. **Step 4:** Self-test all pass; legacy proof identical. **Step 5:** Commit `feat(prototype): Auto theme, clock and time-of-day greeting`.

---

### Task 10: Shared-element flights

**Files:** Modify `prototype.html` (`push`, `back`, `openScreen` accept `{ flyFrom }`), `selftest.js`.

**Interfaces — Produces:** `fly(fromEl: Element, toEl: Element, opts?): Promise<void>` (FLIP clone in a `.flylayer`, 480 ms emphasized; reduced motion: 150 ms fade, no clone travel); `push(name, { flyFrom?: Element, flyTo?: string /* selector in target */ })`; `back()` flies the reverse when the push recorded one. Flights: `profile` (Home `.hdr .av .orb` → `[data-s="profile"] .rg .orb[data-orb="me"]`), `person` (row orb → person hero orb), `paywall` (profile hero orb → paywall centre orb).

- [ ] **Step 1: Failing checks**

```js
check('avatar flies into profile and leaves no clone', async () => {
  setMotionFull(); click('[data-act="profile"]'); await wait(700);
  ok(!document.querySelector('.flylayer *') && document.querySelector('[data-s="profile"] .rg .orb').style.visibility !== 'hidden', 'clone or hidden target');
});
check('back mid-flight leaves no clone', async () => {
  setMotionFull(); click('[data-act="profile"]'); await wait(120); click('[data-s="profile"] [data-act="back"]'); await wait(800);
  ok(!document.querySelector('.flylayer *') && document.querySelector('[data-s="home"]').classList.contains('show'), 'stuck');
});
```
- [ ] **Step 2:** Run → FAIL. **Step 3:** Implement; `reset()` clears the fly layer. **Step 4:** Self-test all pass; legacy proof identical. **Step 5:** Commit `feat(prototype): shared-element flights between screens`.

---

### Task 11: Stills, boards, docs

**Files:** Modify `render.sh` (views/names add `year milestones rules invite upi language help` as `28-year 29-milestones 30-rules 31-invite 32-upi 33-language 34-help`), `board-new.html` (add 28-34), `README.md`, `MOTION.md`, `docs/STATUS.md`; re-render all stills and boards.

- [ ] **Step 1:** Render: `bash docs/design/fincy-theme/render.sh` → 68 PNGs (34 per theme). Open three new ones (dark profile, light signin, dark year) to check.
- [ ] **Step 2:** Self-test all pass; legacy proof (`-legacyav-static`, first 20) identical.
- [ ] **Step 3:** Docs per spec §7 (README: Rings primitives, profile scroll, new pages, living layer, side-panel Time/Living/Simulate, stills 28-34, `-static`; MOTION.md: pulse → ambient, ripple order and stagger, flights, Auto theme and greeting hours, twinkle; STATUS.md: Built, Next up, Waiting on owner, session log 2026-12-06).
- [ ] **Step 4:** Commit `docs(prototype): Rings stills 1-34, living-app docs`.
- [ ] **Step 5 (controller):** republish the private prototype artifact.
