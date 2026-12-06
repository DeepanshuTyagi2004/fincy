# Missing Screens and Living Orbs Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Extend the clickable prototype with sign-in, first run, app lock, profile, settings, search, notifications, split extras and the gradual paywall, and show people as living glass orbs, without changing the design of the 10 existing screens.

**Architecture:** Everything stays in `docs/design/fincy-theme/prototype.html` (templates as JS strings injected into `#phone`, one click delegate, state object `S`). A shared orb engine draws every orb with one hidden WebGL renderer copied into per-orb 2D canvases, with a CSS glass fallback. New first-run screens live in a new full-screen flow layer; other new screens are pushed pages (`push`) and sheets (`openSheet`). The DOM self-test (`selftest.js`) grows with each task; a pixel diff proves the existing stills are unchanged.

**Tech Stack:** Plain HTML, CSS and JavaScript (no build step, no libraries), WebGL 1 fragment shader, headless Chrome for self-test and stills, Python 3 with Pillow for the pixel diff.

**Spec:** `docs/superpowers/specs/2026-12-06-missing-screens-and-orbs-design.md` (read it in full before every task). Orb reference: `docs/design/fincy-theme/orb-study.html` (option B2 shader and glass skin). Decisions #63-#70 in `docs/DECISIONS.md`.

## Global Constraints

- The 10 existing screens keep their design (layout, components, type, spacing, motion). Allowed in them: avatar elements render an orb; dead controls get `data-act` hooks. (#69, spec §3)
- New screens use only existing tokens and classes (`.gc .gb .pill .btn .pr .sc .chip .seg .tabs .opt .sheet .drow .tx`, `txRow`, `ic`, `inr`, `rsText`, `dmText`, `dmBars`, `dmArc`, `dmRow`, `fluted`, `amb`, `enter`, `push`, `back`, `openSheet`, `closeSheet`, island confirmation). A new class only when none fits, built from existing CSS variables. (spec §3)
- Colour beyond teal appears only in orbs; teal keeps its #39 roles; spent is plain with `−`, received is teal with `+`. (#68)
- Every new screen works in dark and light and in reduced motion (transitions become fades ≤150 ms, ambient motion stops, numbers land on their final value). (MOTION.md §1)
- Money through `inr()`/`rsText()` from integer paise, Indian grouping; dates in IST.
- No copied third-party logos: Truecaller, Google and Apple buttons use text and a generic glyph. (spec §3)
- Orb hues, exactly: azure `#BFE0FF #4F8CFF #2230C8`, violet `#E4CCFF #9A6BFF #5B2BC0`, rose `#FFC6D9 #FF5C8A #B3205E`, amber `#FFE0A8 #FFA43D #D2541B`, emerald `#C2F5D8 #34D399 #0B8A63`, cyan `#BDF1FF #38BDF8 #0E7FB0`, fuchsia `#F5C6FF #D946EF #8E1FA3`, pearl `#FFFFFF #D9D6D0 #8E8A83` (highlight, middle, deep). Aarav (`me`) is violet; before sign-in the orb is pearl. (spec §4.2)
- Placeholder prices ₹99 a month, ₹799 a year, "Save 33%" on yearly, 7-day free trial. (spec §5.6)
- Split limit: splits 1-3 save; splits 4 and 5 wait through a 10 s countdown; split 6+ is blocked. (#65)
- Prototype opens as today: Signed in, Premium, Home after the splash. (#70, spec §6.3)
- The existing 61 self-test checks stay unchanged and pass.
- Run checks with `bash docs/design/fincy-theme/selftest.sh` from the repo root; success prints `DONE <n> passed 0 failed` and exits 0. No emulator or device (CLAUDE.md).
- Commit per task on branch `feat/prototype-missing-screens`; messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **State leaking between self-test checks:** `reset()` must also reset plan, platform, Truecaller toggle, splits today, orb state, the flow layer, new pushed screens and new sheets. Expected: every check starts on Signed-in Premium Home. Test in Task 3.
2. **Double tap on Save while a countdown or save is running:** expected one saved split and the counter up by one. Test in Task 10.
3. **Back from the paywall reached from the block screen:** expected the split sheet is still open with its draft (people and amount kept). Test in Task 10.
4. **A wired control tapped while the chooser or a sheet is open:** expected the overlay closes first and the new screen opens once; no stacked duplicates. Test in Task 5.
5. **Many orbs on screen at once (split sheet with contacts, group stacks, profile):** expected one WebGL context in total, never one per orb. Test in Task 1.

---

### Task 1: Orb engine

**Files:**
- Modify: `docs/design/fincy-theme/prototype.html` (CSS block: orb and skin styles; JS: new `// ---------- orbs ----------` section after the dot-matrix helpers, around line 557; `#selftest` start block to expose the engine)
- Modify: `docs/design/fincy-theme/selftest.js` (append checks before `// ---- end of checks ----`)
- Modify: `.gitignore` (add `docs/design/fincy-theme/.baseline/`)
- Modify: `docs/design/fincy-theme/render.sh` (env vars only)

**Interfaces:**
- Produces:
  - `HUES: Record<string, [string, string, string]>` and `HUE_KEYS: string[]` (order as in Global Constraints).
  - `orbHue(id: string): string`: stable hash of `id` onto `HUE_KEYS`; `ORB_HUE[id]` overrides (set `ORB_HUE.me = 'violet'`; `ORB_HUE.guest = 'pearl'`).
  - `orbSeed(id: string): number`: stable float in [0, 100) from the same hash.
  - `orb(id: string, size: number, opts?: { halo?: boolean, label?: string }): string`: markup `<span class="orb" data-orb="${id}" style="--s:${size}px"><canvas></canvas><span class="skin"></span></span>`, wrapped in `<span class="orb-halo">` when `halo`; `role="img" aria-label` when `label`, else `aria-hidden="true"`.
  - `Orbs.mount(root: Element): void` (sets up every unmounted `.orb` in `root`), `Orbs.setState(s: 'calm'|'pay'|'over'|'payday'): void` (eases speed, energy and petals over ~400 ms; `pay` and `payday` add class `ping` to every orb for 900 ms), `Orbs.recolor(id: string): void` (re-reads `orbHue(id)` for every orb with that id), `Orbs.gl: boolean`, `Orbs.contexts: number` (WebGL contexts created, must stay ≤ 1), `Orbs.running: boolean` (rAF loop active).
  - `S.orb: 'calm'|'pay'|'over'|'payday'` (default `'calm'`).
  - `window.__fincy` gains `{ Orbs, orbHue, orb }`.

- [ ] **Step 1: Add render variables and render the baseline stills before any change**

In `render.sh` add env vars `OUT` (output dir for stills, default `screens`), `SUFFIX` (appended to every still hash, default empty) and `STILLS_ONLY=1` (skip the boards). Default behaviour must not change.
Run: `OUT=.baseline STILLS_ONLY=1 bash docs/design/fincy-theme/render.sh`
Expected: 20 PNGs in `docs/design/fincy-theme/.baseline/` (`dark-01-home.png` … `light-10-split-who.png`).

- [ ] **Step 2: Write the failing checks**

```js
check('orb hue is stable and seeded', async () => {
  const { orbHue } = window.__fincy;
  ok(orbHue('rohan') === orbHue('rohan'), 'unstable');
  ok(orbHue('me') === 'violet', 'me not violet');
  ok(orbHue('guest') === 'pearl', 'guest not pearl');
  ok(new Set(['rohan','priya','kabir','meera','dev','sana','tanvi','vikram'].map(orbHue)).size >= 4, 'hues not spread');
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
  ok(window.__fincy.Orbs.contexts <= 1, 'contexts ' + window.__fincy.Orbs.contexts);
  box.remove();
});
check('reduced motion stops the orb loop', async () => {
  ok(!window.__fincy.Orbs.running, 'loop running under reduced motion');
});
check('orb state pay pings then settles', async () => {
  const box = document.createElement('div'); box.innerHTML = window.__fincy.orb('me', 40);
  document.querySelector('#phone').appendChild(box); window.__fincy.Orbs.mount(box);
  window.__fincy.Orbs.setState('pay'); ok(box.querySelector('.orb').classList.contains('ping'), 'no ping');
  await wait(1000); ok(!box.querySelector('.orb').classList.contains('ping'), 'ping stuck'); box.remove();
});
```

- [ ] **Step 3: Run the self-test to verify the new checks fail**

Run: `bash docs/design/fincy-theme/selftest.sh`
Expected: exit 1; the five new checks FAIL (`window.__fincy.orbHue is not a function` or similar); the 61 existing checks PASS.

- [ ] **Step 4: Implement the orb engine in `prototype.html`**

Port the B2 shader and the glass skin CSS from `orb-study.html` (fragment shader `FS`, `.skin`, halo). One hidden WebGL canvas renders each visible orb at its pixel size (`size × min(2, devicePixelRatio)`) with its hue triple and seed, then `drawImage` into the orb's own 2D canvas. Render only orbs inside a shown `.scr`, an open sheet, the open chooser or the flow layer (Task 3); others keep their last frame. If `getContext('webgl')` fails, add class `css` to every orb and paint the InterviewIQ CSS sphere from `--hi --mid --lo` (gradients in the spec §4.1 / InterviewIQ `orbBackground`). Under `reduced()` or `still`, draw each orb once at time `orbSeed(id) * 0.37 + 3` (a frame with clear petals; adjust the constant if a seed looks pinched) and do not start the loop; `setMotion` must start or stop the loop. Expose `Orbs`, `orbHue`, `orb` on `window.__fincy` in the `#selftest` start block.

- [ ] **Step 5: Run the self-test to verify all checks pass**

Run: `bash docs/design/fincy-theme/selftest.sh`
Expected: `DONE 66 passed 0 failed`, exit 0.

- [ ] **Step 6: Commit**

```bash
git add .gitignore docs/design/fincy-theme/render.sh docs/design/fincy-theme/prototype.html docs/design/fincy-theme/selftest.js
git commit -m "feat(prototype): living glass orb engine with one shared WebGL renderer"
```

---

### Task 2: Orbs on existing screens, legacy-avatar switch and pixel proof

**Files:**
- Modify: `docs/design/fincy-theme/prototype.html` (Home header avatar ~587, split page `.prow .av` ~785-788, `.stack` spans ~736-738 and ~781 and the saved-group builder ~1340, contact rows ~1091, `spWho` chips ~1083, `spStep3` share rows ~1274, `mkPerson`/`PEOPLE`/`GROUPS` data ~827-833, still start block ~1525)
- Modify: `docs/design/fincy-theme/render.sh` (only if Step 7 needs a SwiftShader flag)
- Create: `docs/design/fincy-theme/pixdiff.py`
- Modify: `docs/design/fincy-theme/selftest.js`

**Interfaces:**
- Consumes: `orb(id, size, opts)`, `Orbs.mount(root)` from Task 1.
- Produces:
  - Every person record has a stable `id` used as the orb id; the user is `me`. Hard-coded people on the split page use the `PEOPLE` ids.
  - `legacyAv: boolean` from the still hash's 4th part (`#still-dark-home-legacyav`): when true, avatar elements render the old initials markup exactly as before.
  - `pixdiff.py A.png B.png [--box x,y,w,h ...]`: prints `identical` and exits 0 when no pixel differs outside the given boxes; otherwise prints the differing pixel count and bounding box and exits 1. With two directories, compares files of the same name.

- [ ] **Step 1: Write the failing checks**

```js
check('home avatar is my orb', async () => {
  const o = document.querySelector('[data-s="home"] .hdr .av .orb');
  ok(o && o.dataset.orb === 'me', 'no orb in home avatar');
});
check('split page people and group stacks are orbs', async () => {
  ok(document.querySelectorAll('[data-s="split"] .prow .av .orb').length === 4, 'prow orbs');
  ok(document.querySelectorAll('#groups .stack .orb').length >= 3, 'stack orbs');
});
check('contacts and share rows show orbs with the same hue per person', async () => {
  window.__fincy.S.contacts = 'allowed';
  click('#fab'); await wait(50); click('[data-act="split-pick"]'); await wait(50); // open the split sheet as existing checks do
  const ids = [...document.querySelectorAll('#sh-new-split .orb')].map((o) => o.dataset.orb);
  ok(ids.length > 0, 'no orbs in split sheet');
  const hue = (id) => window.__fincy.orbHue(id);
  ok(ids.every((id) => hue(id) === hue(id)), 'hue unstable');
});
```

(If `split-pick` is not the hook the existing checks use to open the split sheet, copy the opening steps from the existing "contacts allowed" check.)

- [ ] **Step 2: Run the self-test to verify they fail**

Run: `bash docs/design/fincy-theme/selftest.sh`
Expected: the three new checks FAIL; all others PASS.

- [ ] **Step 3: Replace avatar markup with orbs**

In each avatar element, put `orb(id, size, { label })` inside the existing element instead of the initial, at the element's current size (46, 40, 36, the `.pv` size, 32), keeping the element's box, margins and stacking. Home's conic ring is removed and the orb fills the 46 px box. Call `Orbs.mount` after every template render that creates orbs. When `legacyAv` is true, emit the old initials markup unchanged.

- [ ] **Step 4: Write `pixdiff.py`**

Use Pillow (`ImageChops.difference`, `getbbox`); boxes are in still pixels (2× scale).

- [ ] **Step 5: Run the self-test**

Run: `bash docs/design/fincy-theme/selftest.sh`
Expected: `DONE 69 passed 0 failed`.

- [ ] **Step 6: Prove the existing screens are unchanged**

Run: `OUT=/tmp/legacy SUFFIX=-legacyav STILLS_ONLY=1 bash docs/design/fincy-theme/render.sh && python3 docs/design/fincy-theme/pixdiff.py docs/design/fincy-theme/.baseline /tmp/legacy`
Expected: `identical` for all 20 files, exit 0.

Run: `OUT=/tmp/orbs STILLS_ONLY=1 bash docs/design/fincy-theme/render.sh && python3 docs/design/fincy-theme/pixdiff.py docs/design/fincy-theme/.baseline/dark-01-home.png /tmp/orbs/dark-01-home.png`
Expected: exit 1 with a bounding box inside the Home avatar (about x 40-132, y 120-212 at 2×). Repeat for `04-splits`, `06-split`, `10-split-who`: every bounding box lies inside avatar elements. Record the boxes in the commit message.

- [ ] **Step 7: Check orb stills are deterministic**

Render `OUT=/tmp/orbs2 STILLS_ONLY=1` again and run `pixdiff.py /tmp/orbs /tmp/orbs2`.
Expected: `identical`. If not, make stills force the CSS orb (`still` adds class `css` to every orb) and re-run until identical. If WebGL is unavailable headless, add `--enable-unsafe-swiftshader` to `render.sh` and `selftest.sh`, or accept the CSS fallback; blank orbs are a failure.

- [ ] **Step 8: Commit**

```bash
git add docs/design/fincy-theme/prototype.html docs/design/fincy-theme/selftest.js docs/design/fincy-theme/render.sh docs/design/fincy-theme/pixdiff.py
git commit -m "feat(prototype): orbs replace letter avatars; pixel proof via legacy-avatar stills"
```

---

### Task 3: Flow layer, side-panel controls, reset and still routes

**Files:**
- Modify: `docs/design/fincy-theme/prototype.html` (phone injection ~900-913, state `S` ~916, `reset()` ~1480, side panel `aside.side` ~395-425, controls ~1509-1521, start block ~1525-1549)
- Modify: `docs/design/fincy-theme/selftest.js`

**Interfaces:**
- Consumes: `Orbs.setState`, `Orbs.mount`.
- Produces:
  - `#flow` container above the shell and below sheets, holding `section.fs[data-f="<name>"]` screens; hidden when no flow is active.
  - `flowGo(name: string, dir?: 1 | -1): void` (shared-axis 30 px slide, 120 ms out accelerate, 300 ms in emphasized; fade ≤150 ms under reduced motion), `flowBack(): void`, `flowExit(): void` (hides `#flow`, shows Home with `enter`), `fs(name): Element`.
  - `startAs(mode: 'new' | 'returning' | 'signed'): void`: `new` plays the splash and then `flowGo('signin')`; `returning` plays the splash then `flowGo('lock')`; `signed` is today's behaviour.
  - `S.plan: 'premium' | 'free'` (default `'premium'`), `setPlan(p)`; `S.platform: 'android' | 'ios'` (default `'android'`), `setPlatform(p)`; `S.truecaller: boolean` (default `true`); `S.splitsToday: number` (default 0); `S.countdownSecs: number` (default 10).
  - `STILLS: Record<string, () => void>`: setup function per new still view; the start block calls `STILLS[v]` for views not in the existing set. Later tasks register their views here.
  - `#simPay` calls `Orbs.setState('pay')` (no change to Home's content); `#orbSeg` calls `Orbs.setState` with its value; `#splitsReset` sets `S.splitsToday = 0`.
  - Side panel controls, ids: `#startSeg` (`data-start="new|returning|signed"`), `#platformSeg` (`data-platform`), `#tcSeg` (`data-tc="on|off"`), `#planSeg` (`data-plan`), `#splitsToday` (count text) with `#splitsReset`, `#orbSeg` (`data-orb-state`), `#simPay`.
  - `window.__fincy` gains `{ startAs, flowGo, flowExit, setPlan, setPlatform }`; `reset()` restores every default above, closes the flow and any new sheet or overlay, and pops new pushed screens.

- [ ] **Step 1: Write the failing checks**

```js
check('start as new user opens sign-in in the flow', async () => {
  window.__fincy.startAs('new'); await wait(1200);
  ok(!document.querySelector('#flow').hidden && document.querySelector('[data-f="signin"]').classList.contains('show'), 'no sign-in');
});
check('flow exit lands on home', async () => {
  window.__fincy.startAs('new'); await wait(1200); window.__fincy.flowExit(); await wait(200);
  ok(document.querySelector('#flow').hidden && document.querySelector('[data-s="home"]').classList.contains('show'), 'not home');
});
check('reset restores signed-in premium defaults', async () => {
  const F = window.__fincy; F.setPlan('free'); F.setPlatform('ios'); F.S.splitsToday = 5; F.S.truecaller = false; F.Orbs.setState('over'); F.startAs('new'); await wait(1200);
  F.reset(); await wait(50);
  ok(F.S.plan === 'premium' && F.S.platform === 'android' && F.S.splitsToday === 0 && F.S.truecaller === true && F.S.orb === 'calm', 'state');
  ok(document.querySelector('#flow').hidden && document.querySelector('[data-s="home"]').classList.contains('show'), 'screen');
});
check('side panel plan control switches plan', async () => {
  click('#planSeg [data-plan="free"]'); ok(window.__fincy.S.plan === 'free', 'plan');
});
```

- [ ] **Step 2: Run the self-test to verify they fail**

Run: `bash docs/design/fincy-theme/selftest.sh`
Expected: the four new checks FAIL; all others PASS.

- [ ] **Step 3: Implement the flow layer, state, controls, reset and `STILLS` routing**

The `signin` and `lock` sections can be empty placeholders here (Tasks 4 and 5 fill them). Under reduced motion the splash hand-off keeps its current timing (0.8 s). The default page load must be identical to today.

- [ ] **Step 4: Run the self-test**

Run: `bash docs/design/fincy-theme/selftest.sh`
Expected: `DONE 73 passed 0 failed`.

- [ ] **Step 5: Re-run the legacy pixel proof**

Run the two commands from Task 2 Step 6 (legacy part).
Expected: `identical` for all 20.

- [ ] **Step 6: Commit**

```bash
git add docs/design/fincy-theme/prototype.html docs/design/fincy-theme/selftest.js
git commit -m "feat(prototype): flow layer, review controls, reset of new state, still routes"
```

---

### Task 4: First-run flow (sign-in to Home)

**Files:**
- Modify: `docs/design/fincy-theme/prototype.html`
- Modify: `docs/design/fincy-theme/selftest.js`

**Interfaces:**
- Consumes: `flowGo`, `flowBack`, `flowExit`, `S.platform`, `S.truecaller`, `orb`, `Orbs`, `STILLS`, existing `#sysPrompt`.
- Produces:
  - Flow screens `data-f`: `signin`, `otp`, `name`, `swipes`, `sms`, `shortcuts` (iOS), `notif`, `import`, `smsdenied`, `importfail`.
  - Sheets: `#sh-tc` (Truecaller consent), `#sh-hint` (SIM number hint), opened with `openSheet('tc')`, `openSheet('hint')`.
  - Hooks (`data-act`): `tc-start`, `tc-ok`, `phone-field`, `hint-pick`, `otp-get`, `otp-manual`, `otp-change`, `google`, `apple`, `name-next`, `swipe-next`, `swipe-skip`, `sms-allow`, `sms-deny`, `sms-open-settings`, `sms-skip`, `notif-allow`, `notif-skip`, `import-retry`, `import-done`.
  - `S.user: { name: string, phone: string, via: 'truecaller' | 'phone' | 'google' | 'apple' }` set on sign-in.
  - Test hooks: `S.otpCode` (default `'482913'`), `S.failNext: '' | 'otp' | 'import'` (makes the next OTP or import fail once).
  - Stills: `signin`, `otp`, `swipes`, `sms`, `import`.

Behaviour (spec §5.1): Truecaller button only when `S.truecaller`; Apple only when `S.platform === 'ios'`; the name step only when the provider gave no name (phone path and Apple always ask; Truecaller and Google give `Aarav Sharma`); the name step's orb goes from pearl to `orbHue('me')` as the first letter is typed; OTP cells fill one per 120 ms then auto-continue (instant under reduced motion), wrong code shakes once and shows the error, resend timer counts 30 s; swipes have three cards and page dots; `sms` on Android shows the existing disclosure then `#sysPrompt`, on iOS goes to `shortcuts` (3 steps); `smsdenied` offers Open settings and Continue without SMS; `import` counts up messages read, payments found and banks detected with `dmText`, then `import-done` calls `flowExit()` and plays `Orbs.setState('pay')`.

- [ ] **Step 1: Write the failing checks**

```js
const toSignin = async () => { window.__fincy.startAs('new'); await wait(1200); };
check('truecaller path skips otp and name', async () => {
  await toSignin(); click('[data-act="tc-start"]'); await wait(50); click('[data-act="tc-ok"]'); await wait(100);
  ok(document.querySelector('[data-f="swipes"]').classList.contains('show'), 'not on swipes');
  ok(window.__fincy.S.user.via === 'truecaller' && window.__fincy.S.user.name === 'Aarav Sharma', 'user');
});
check('truecaller hidden when not installed', async () => {
  window.__fincy.S.truecaller = false; await toSignin();
  ok(!document.querySelector('[data-f="signin"] [data-act="tc-start"]') || document.querySelector('[data-f="signin"] [data-act="tc-start"]').hidden, 'tc shown');
});
check('phone path: hint, otp autofill, name, swipes', async () => {
  await toSignin(); click('[data-act="phone-field"]'); await wait(50); click('[data-act="hint-pick"]'); await wait(50);
  click('[data-act="otp-get"]'); await wait(1500);
  ok(document.querySelector('[data-f="name"]').classList.contains('show'), 'not on name');
  const inp = document.querySelector('[data-f="name"] input'); inp.value = 'Aarav'; inp.dispatchEvent(new Event('input', { bubbles: true }));
  click('[data-act="name-next"]'); await wait(100);
  ok(document.querySelector('[data-f="swipes"]').classList.contains('show'), 'not on swipes');
});
check('wrong otp shows an error and stays', async () => {
  window.__fincy.S.failNext = 'otp'; await toSignin(); click('[data-act="phone-field"]'); await wait(50); click('[data-act="hint-pick"]'); await wait(50);
  click('[data-act="otp-get"]'); await wait(1500);
  ok(document.querySelector('[data-f="otp"]').classList.contains('show') && /code/i.test(document.querySelector('[data-f="otp"]').textContent), 'no error');
});
check('apple only on ios', async () => {
  await toSignin(); ok(!document.querySelector('[data-f="signin"] [data-act="apple"]:not([hidden])'), 'apple on android');
  window.__fincy.setPlatform('ios'); ok(document.querySelector('[data-f="signin"] [data-act="apple"]:not([hidden])'), 'no apple on ios');
});
check('android sms allow then notifications then import to home', async () => {
  await toSignin(); click('[data-act="google"]'); await wait(100);
  click('[data-act="swipe-skip"]'); await wait(100); click('[data-act="sms-allow"]'); await wait(100);
  click('#sysPrompt [data-act="allow"]'); await wait(100); // use the existing system prompt's allow hook
  click('[data-act="notif-allow"]'); await wait(100); await wait(1200);
  click('[data-act="import-done"]'); await wait(200);
  ok(document.querySelector('#flow').hidden && document.querySelector('[data-s="home"]').classList.contains('show'), 'not home');
});
check('sms denied offers continue without sms', async () => {
  await toSignin(); click('[data-act="google"]'); await wait(100); click('[data-act="swipe-skip"]'); await wait(100);
  click('[data-act="sms-deny"]'); await wait(100);
  ok(document.querySelector('[data-f="smsdenied"]').classList.contains('show') && document.querySelector('[data-act="sms-skip"]'), 'no denied screen');
});
check('ios sms step is shortcuts setup', async () => {
  window.__fincy.setPlatform('ios'); await toSignin(); click('[data-act="google"]'); await wait(100); click('[data-act="swipe-skip"]'); await wait(100);
  ok(document.querySelector('[data-f="shortcuts"]').classList.contains('show'), 'no shortcuts');
});
check('import failure offers retry', async () => {
  window.__fincy.S.failNext = 'import'; await toSignin(); click('[data-act="google"]'); await wait(100); click('[data-act="swipe-skip"]'); await wait(100);
  click('[data-act="sms-allow"]'); await wait(100); click('#sysPrompt [data-act="allow"]'); await wait(100); click('[data-act="notif-allow"]'); await wait(1300);
  ok(document.querySelector('[data-f="importfail"]').classList.contains('show') && document.querySelector('[data-act="import-retry"]'), 'no retry');
});
```

(Use the existing `#sysPrompt` allow and deny hooks; if their `data-act` names differ, use those names in these checks.)

- [ ] **Step 2: Run the self-test to verify they fail**

Run: `bash docs/design/fincy-theme/selftest.sh`
Expected: the nine new checks FAIL; all others PASS.

- [ ] **Step 3: Build the screens and sheets**

Follow spec §5.1 and the behaviour above. Sign-in uses the fluted sculpture (`fluted`), the dot-matrix wordmark (`dmText('fincy', …)`) and a pearl `orb('guest', 132, { halo: true })`. Register the five stills in `STILLS`.

- [ ] **Step 4: Run the self-test**

Run: `bash docs/design/fincy-theme/selftest.sh`
Expected: `DONE 82 passed 0 failed`.

- [ ] **Step 5: Click through in both themes and both motion modes**

Open `docs/design/fincy-theme/prototype.html` in Chrome, choose Start as New user, walk all paths (Truecaller, phone, Google, Apple on iOS, denied, failed import).
Expected: no console errors; every screen readable in light and dark.

- [ ] **Step 6: Commit**

```bash
git add docs/design/fincy-theme/prototype.html docs/design/fincy-theme/selftest.js
git commit -m "feat(prototype): sign-in first-run flow with Truecaller, phone OTP, Google and Apple"
```

---

### Task 5: App lock, profile, edit profile, bank accounts

**Files:**
- Modify: `docs/design/fincy-theme/prototype.html`
- Modify: `docs/design/fincy-theme/selftest.js`

**Interfaces:**
- Consumes: `flowGo('lock')`, `flowExit`, `push`, `back`, `orb`, `Orbs.setState`, `Orbs.recolor`, `ORB_HUE`, `S.plan`, `STILLS`.
- Produces:
  - Flow screen `data-f="lock"` with hooks `unlock-bio`, `unlock-pin`, PIN keys `data-pin="0-9"`; correct PIN `S.pin` default `'1234'`.
  - Pushed screens `data-s`: `profile`, `editprofile`, `banks`.
  - Hooks: `profile` (on the Home avatar element), `edit-profile`, `open-banks`, `open-settings` (target built in Task 6; until then it may push nothing), `save-profile`, `hue-pick` with `data-hue="<key>"`.
  - `#moodLine` on profile shows the mood copy for `S.orb` (calm "Calm month. You're ₹6,120 under budget.", pay "Swiggy −₹486 just came in.", over "Food is ₹1,240 over budget.", payday "Payday. ₹82,000 received.").
  - Plan badge `#planBadge` text `Free` or `Premium`.
  - Stills: `lock`, `profile`.

- [ ] **Step 1: Write the failing checks**

```js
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
  click('[data-act="profile"]'); await wait(100); ok(document.querySelector('#planBadge').textContent.trim() === 'Premium', 'premium');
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
```

- [ ] **Step 2: Run the self-test to verify they fail**

Run: `bash docs/design/fincy-theme/selftest.sh`
Expected: the five new checks FAIL; all others PASS.

- [ ] **Step 3: Build lock, profile, edit profile and bank accounts; wire the Home avatar**

Spec §5.2 and §5.3. Wiring rule for every new hook in this and later tasks: a wired control first closes an open chooser or sheet, ignores the tap if the same screen is already on top, then pushes. `reset()` must restore `ORB_HUE.me = 'violet'`, `S.pin`, and pop these screens. Register stills.

- [ ] **Step 4: Run the self-test and the legacy pixel proof**

Run: `bash docs/design/fincy-theme/selftest.sh` then the Task 2 Step 6 legacy commands.
Expected: `DONE 87 passed 0 failed`; `identical` for all 20.

- [ ] **Step 5: Commit**

```bash
git add docs/design/fincy-theme/prototype.html docs/design/fincy-theme/selftest.js
git commit -m "feat(prototype): app lock, profile with living orb, edit profile, bank accounts"
```

---

### Task 6: Settings, sub-pages, statement import, sign out and delete account

**Files:**
- Modify: `docs/design/fincy-theme/prototype.html`
- Modify: `docs/design/fincy-theme/selftest.js`

**Interfaces:**
- Consumes: `push`, `back`, `openSheet`, `setTheme`, `S.plan`, `startAs`, `requirePremium` (defined in Task 9; until then gated rows may push `paywall` directly once it exists, so build the gated rows' handlers to call `requirePremium('export')` and `requirePremium('customcats')` and add a temporary stub `requirePremium = () => true` that Task 9 replaces).
- Produces:
  - Pushed screens `data-s`: `settings`, `setnotif`, `setprivacy`, `setcats`, `stmt`, `delete`.
  - Sheet `#sh-signout` (`openSheet('signout')`).
  - Hooks: `open-settings`, `set-theme` with `data-theme-pick="system|dark|light"`, `toggle` with `data-key` (`applock`, `hideamounts`, `n-split`, `n-unusual`, `n-budget`, `n-weekly`, `share-cats`), `open-setnotif`, `open-setprivacy`, `open-setcats`, `open-stmt`, `export`, `custom-cat`, `sign-out`, `sign-out-ok`, `open-delete`, `delete-ok` (enabled only when the field reads `DELETE`), `stmt-pick`, `stmt-import`.
  - `S.settings: { applock: boolean, hideamounts: boolean, n: { split, unusual, budget, weekly: boolean }, shareCats: boolean }` (defaults: true, false, all true except weekly false, false).
  - Still: `settings`.

- [ ] **Step 1: Write the failing checks**

```js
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
```

- [ ] **Step 2: Run the self-test to verify they fail**

Run: `bash docs/design/fincy-theme/selftest.sh`
Expected: the five new checks FAIL; all others PASS.

- [ ] **Step 3: Build settings and its pages**

Spec §5.3 and §5.7. Sections as `.drow` lists on `.gc` cards. "Delete my data on this phone" uses a confirm sheet like sign out. Register the still. `reset()` restores `S.settings` and the theme set by checks (the existing reset already forces dark).

- [ ] **Step 4: Run the self-test**

Run: `bash docs/design/fincy-theme/selftest.sh`
Expected: `DONE 92 passed 0 failed`.

- [ ] **Step 5: Commit**

```bash
git add docs/design/fincy-theme/prototype.html docs/design/fincy-theme/selftest.js
git commit -m "feat(prototype): settings with notifications, privacy, categories, statement import, sign out, delete account"
```

---

### Task 7: All transactions, search and notifications

**Files:**
- Modify: `docs/design/fincy-theme/prototype.html`
- Modify: `docs/design/fincy-theme/selftest.js`

**Interfaces:**
- Consumes: `txRow`, `push`, `openSheet('cat')`, `openSplit(payId)`, `S.plan`, `requirePremium` (stub until Task 9).
- Produces:
  - Sample data `TX_HISTORY: { id: string, at: string /* ISO IST */, merchant: string, paise: number, dir: 'out' | 'in', cat: string, bank: string }[]` covering 2026-06-01 to 2026-12-06, at least 60 rows; `NOTIFS: { id, kind: 'categorise' | 'split' | 'unusual' | 'budget' | 'payday', title, body, at, read: boolean, payId?: string }[]`, six items, two read.
  - Pushed screens `data-s`: `alltx`, `inbox`.
  - Hooks on existing Home controls: `search` (search button), `inbox` (bell), `alltx` ("See all" link). Inside: `#txSearch` input, filter chips `data-filter="spent|received|<category>|<bank>|<YYYY-MM>"`, `mark-read`, `notif-open` with `data-id`.
  - Free plan: rows older than 3 months before 2026-12-06 (before 2026-09-06) are not listed; the list ends in a locked teaser (`.locked`, built in Task 9; until then a placeholder element with class `locked`).
  - Stills: `alltx`, `inbox`.

- [ ] **Step 1: Write the failing checks**

```js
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
  ok(document.querySelector('[data-s="alltx"] .locked'), 'no lock');
  ok(!document.querySelector('[data-s="alltx"] [data-month="2026-08"]'), 'old month shown');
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
```

- [ ] **Step 2: Run the self-test to verify they fail**

Run: `bash docs/design/fincy-theme/selftest.sh`
Expected: the five new checks FAIL; all others PASS.

- [ ] **Step 3: Build the screens, data and wiring**

Spec §5.4. Group rows by day under `data-month="YYYY-MM"` sections. Notification items carry `data-kind`. Opening a "split" item calls `openSplit` with its `payId`. Register stills. `reset()` restores `NOTIFS` read flags and clears the search.

- [ ] **Step 4: Run the self-test and the legacy pixel proof**

Expected: `DONE 97 passed 0 failed`; `identical` for all 20 (the Home hooks must not change pixels).

- [ ] **Step 5: Commit**

```bash
git add docs/design/fincy-theme/prototype.html docs/design/fincy-theme/selftest.js
git commit -m "feat(prototype): all transactions with search and filters, notifications inbox"
```

---

### Task 8: Group detail, person balance, settle up, transaction More

**Files:**
- Modify: `docs/design/fincy-theme/prototype.html`
- Modify: `docs/design/fincy-theme/selftest.js`

**Interfaces:**
- Consumes: `PEOPLE`, `GROUPS`, `orb`, `push`, `openSheet`, `openSheet('cat')`, island confirmation.
- Produces:
  - Pushed screens `data-s`: `group`, `person`.
  - Sheets: `#sh-settle` (`openSheet('settle')`), `#sh-more` (`openSheet('more')`).
  - Hooks on existing controls: `open-group` with `data-id` (group rows on Splits), `open-person` with `data-id` (person rows), `group-new` (Splits "New group": opens the split sheet at its new-group step), `tx-more` (Transaction "More"), `tx-cat` (Transaction "Change category"). Inside: `settle`, `settle-upi`, `settle-done` (answers "Did the payment go through?" yes), `settle-record`, `more-cat`, `more-split`, `more-hide`.
  - `BALANCES: Record<personId, number>` in paise, positive = they owe you (Rohan `124000`).
  - Stills: `group`, `person`, `settle`.

- [ ] **Step 1: Write the failing checks**

```js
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
  click('[data-act="detail"]'); await wait(700); // open a transaction the way existing checks do
  click('[data-act="tx-cat"]'); await wait(100); ok(window.__fincy.S.sheet === 'cat', 'change category');
});
```

(Open the transaction the same way the existing detail checks do; replace the first line if the hook differs.)

- [ ] **Step 2: Run the self-test to verify they fail**

Expected: the three new checks FAIL; all others PASS.

- [ ] **Step 3: Build the screens and wiring**

Spec §5.5. Hooks go on existing elements without changing their markup's look. `reset()` restores `BALANCES` and pops the screens. Register stills.

- [ ] **Step 4: Run the self-test and the legacy pixel proof**

Expected: `DONE 100 passed 0 failed`; `identical` for all 20.

- [ ] **Step 5: Commit**

```bash
git add docs/design/fincy-theme/prototype.html docs/design/fincy-theme/selftest.js
git commit -m "feat(prototype): group detail, person balance, settle up, transaction more"
```

---

### Task 9: Paywall, locked teaser, premium gating, Trends, Recurring, new budget

**Files:**
- Modify: `docs/design/fincy-theme/prototype.html`
- Modify: `docs/design/fincy-theme/selftest.js`

**Interfaces:**
- Consumes: `S.plan`, `setPlan`, `push`, `back`, `openSheet`, `Orbs.setState`, island confirmation, the `requirePremium` stub and `.locked` placeholders from Tasks 6-7.
- Produces:
  - `requirePremium(feature: string): boolean`: true on Premium; on Free pushes `paywall` (remembering `feature`) and returns false. Replaces the stub.
  - `lockedCard(title: string, benefit: string): string`: blurred glass teaser with `.locked`, a lock icon and a `data-act="paywall"` button "Unlock with Premium".
  - Pushed screens `data-s`: `paywall`, `trends`, `recurring`. Sheet `#sh-budget` (`openSheet('budget')`).
  - Hooks: `paywall`, `plan-pick` with `data-plan-pick="yearly|monthly"` (default yearly), `buy` (starts the trial: `setPlan('premium')`, island "Premium is on", `Orbs.setState('payday')`, then `back()`), `restore`, `trends` (on Insights "View all"), `open-recurring` (Profile card), `budget-new` (Budgets "+"), `budget-kind` with `data-kind="overall|category|goal"`.
  - Existing-screen gating (#70): on Free, tapping a Budgets category row or the savings goal calls `requirePremium('budgets')`; Insights "View all" calls `requirePremium('trends')` before pushing `trends`. On Premium those taps do what they do today (nothing, or `trends`).
  - Paywall copy: title "Fincy Premium"; features from #66; plan cards "Yearly ₹799 · Save 33%" and "Monthly ₹99"; button "Start 7-day free trial"; "Restore purchases"; Terms link.
  - Stills: `paywall`, `trendslocked` (Trends on Free showing the locked card).

- [ ] **Step 1: Write the failing checks**

```js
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
  ok(window.__fincy.S.sheet === 'budget', 'no sheet');
  click('[data-act="budget-kind"][data-kind="category"]'); await wait(100);
  ok(document.querySelector('[data-s="paywall"]').classList.contains('show'), 'category not locked');
});
check('buying unlocks a locked teaser', async () => {
  window.__fincy.setPlan('free'); click('[data-go="insights"]'); await wait(100); click('[data-act="trends"]'); await wait(100);
  click('[data-act="paywall"]'); await wait(100);
  ok(/₹799/.test(document.querySelector('[data-s="paywall"]').textContent) && /₹99/.test(document.querySelector('[data-s="paywall"]').textContent), 'prices');
  click('[data-act="buy"]'); await wait(400);
  ok(window.__fincy.S.plan === 'premium' && window.__fincy.S.orb === 'payday', 'not premium');
});
check('free: recurring shows locked teaser', async () => {
  window.__fincy.setPlan('free'); click('[data-act="profile"]'); await wait(100); click('[data-act="open-recurring"]'); await wait(100);
  ok(document.querySelector('[data-s="recurring"] .locked'), 'no lock');
});
```

- [ ] **Step 2: Run the self-test to verify they fail**

Expected: the five new checks FAIL; all others PASS.

- [ ] **Step 3: Build paywall, teaser, Trends, Recurring, budget sheet and gating**

Spec §5.5 and §5.6. Trends: year view in `dmBars`, cash flow in and out; Recurring: subscriptions list with next date. Replace the Task 6-7 placeholders with `lockedCard`. Gating handlers attach to existing elements by hook only (no markup or style change). Register stills.

- [ ] **Step 4: Run the self-test and the legacy pixel proof**

Expected: `DONE 105 passed 0 failed`; `identical` for all 20.

- [ ] **Step 5: Commit**

```bash
git add docs/design/fincy-theme/prototype.html docs/design/fincy-theme/selftest.js
git commit -m "feat(prototype): paywall, locked teasers, premium gating, trends, recurring, new budget"
```

---

### Task 10: Daily split limit: countdown and block

**Files:**
- Modify: `docs/design/fincy-theme/prototype.html` (`spSave()` ~1319 and the `save-split` handler ~1456)
- Modify: `docs/design/fincy-theme/selftest.js`

**Interfaces:**
- Consumes: `S.plan`, `S.splitsToday`, `S.countdownSecs`, `requirePremium`, `push('paywall')`, `orb`, `dmText`, `#splitsToday` side-panel text.
- Produces:
  - `gateSplit(save: () => void): void`: Premium calls `save()` and counts; Free with `S.splitsToday < 3` saves and counts; `3` or `4` shows `#ov-countdown` (orb, dot-matrix seconds from `S.countdownSecs` to 0, "Free plan: 3 splits a day without waiting", `data-act="go-unlimited"`, `data-act="save-after"` disabled until 0) and saves on `save-after`; `≥ 5` shows `#ov-block` ("You've used today's free splits", `go-unlimited`, `data-act="block-not-now"`) and does not save. `S.splitsToday` increments only when `save()` runs. A second call while an overlay or save is in progress is ignored.
  - `spSave()` and the `save-split` handler route through `gateSplit`. The existing save animations are unchanged.
  - `block-not-now` closes the overlay and leaves the split sheet open with its draft; `go-unlimited` pushes `paywall`, and `back()` from it returns to the overlay's origin with the sheet and draft intact.
  - The countdown keeps ticking under reduced motion (it is functional); only its pop animation is removed.
  - Stills: `countdown`, `block`.

- [ ] **Step 1: Write the failing checks**

```js
const saveOneSplit = async () => { /* open the split sheet with a payment and one person, then click [data-act="sp-save"], copying the existing save checks */ };
check('free: splits 1-3 save without waiting', async () => {
  window.__fincy.setPlan('free');
  for (let i = 0; i < 3; i++) { await saveOneSplit(); await wait(600); }
  ok(window.__fincy.S.splitsToday === 3 && !document.querySelector('#ov-countdown:not([hidden])'), 'count or overlay');
});
check('free: split 4 waits for the countdown, then saves', async () => {
  const F = window.__fincy; F.setPlan('free'); F.S.splitsToday = 3; F.S.countdownSecs = 1;
  await saveOneSplit(); await wait(50);
  ok(document.querySelector('#ov-countdown:not([hidden])') && document.querySelector('[data-act="save-after"]').disabled, 'no countdown');
  await wait(1200); click('[data-act="save-after"]'); await wait(600);
  ok(F.S.splitsToday === 4, 'not saved');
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
  ok(F.S.sheet === 'new-split' && F.S.sp.people.size === people && people > 0, 'draft lost');
});
check('block: back from paywall returns with the draft', async () => {
  const F = window.__fincy; F.setPlan('free'); F.S.splitsToday = 5;
  await saveOneSplit(); await wait(50); const people = F.S.sp.people.size;
  click('[data-act="go-unlimited"]'); await wait(100); click('[data-s="paywall"] [data-act="back"]'); await wait(400);
  ok(F.S.sheet === 'new-split' && F.S.sp.people.size === people, 'draft lost after paywall');
});
check('double tap during countdown saves once', async () => {
  const F = window.__fincy; F.setPlan('free'); F.S.splitsToday = 3; F.S.countdownSecs = 1;
  await saveOneSplit(); click('[data-act="sp-save"]'); await wait(1200);
  click('[data-act="save-after"]'); click('[data-act="save-after"]'); await wait(600);
  ok(F.S.splitsToday === 4, 'count ' + F.S.splitsToday);
});
check('premium never counts toward the limit gate', async () => {
  const F = window.__fincy; F.S.splitsToday = 9; await saveOneSplit(); await wait(50);
  ok(!document.querySelector('#ov-block:not([hidden])') && !document.querySelector('#ov-countdown:not([hidden])'), 'gated on premium');
});
```

(Fill `saveOneSplit` with the exact opening and save steps the existing split save checks use; it must leave the split sheet's draft in `S.sp` when the save is gated.)

- [ ] **Step 2: Run the self-test to verify they fail**

Expected: the seven new checks FAIL; all others PASS.

- [ ] **Step 3: Implement `gateSplit` and the two overlays**

Overlays sit above sheets, use the existing scrim and glass, and fade in (≤150 ms under reduced motion). `reset()` hides both overlays and clears any countdown timer. Update `#splitsToday` whenever the count changes. Register stills (countdown frozen at 7 s).

- [ ] **Step 4: Run the self-test and the legacy pixel proof**

Expected: `DONE 112 passed 0 failed`; `identical` for all 20.

- [ ] **Step 5: Commit**

```bash
git add docs/design/fincy-theme/prototype.html docs/design/fincy-theme/selftest.js
git commit -m "feat(prototype): daily split limit with 10-second countdown and block screen"
```

---

### Task 11: Stills, boards and docs

**Files:**
- Modify: `docs/design/fincy-theme/render.sh`, `docs/design/fincy-theme/board.html`
- Create: `docs/design/fincy-theme/board-new.html` (only if the new stills do not fit the existing board)
- Create: `docs/design/fincy-theme/screens/{dark,light}-{11..27}-*.png`; re-render `fincy-dark.png`, `fincy-light.png` (and `fincy-dark-new.png`, `fincy-light-new.png` if a second board is used)
- Modify: `docs/design/fincy-theme/README.md`, `docs/design/fincy-theme/MOTION.md`, `docs/STATUS.md`

**Interfaces:**
- Consumes: every `STILLS` view from Tasks 4-10: `signin otp swipes sms import lock profile settings alltx inbox group person settle countdown block paywall trendslocked`.
- Produces: still names `11-signin 12-otp 13-swipes 14-sms 15-import 16-lock 17-profile 18-settings 19-alltx 20-inbox 21-group 22-person 23-settle 24-countdown 25-block 26-paywall 27-trends-locked`.

- [ ] **Step 1: Add the 17 views and names to `render.sh` and the board(s)**

Existing 10 entries keep their order and names; new ones follow in the order above.

- [ ] **Step 2: Render**

Run: `bash docs/design/fincy-theme/render.sh`
Expected: `Rendered to …`; 54 PNGs in `screens/` (27 per theme); no blank orbs (open three stills to check).

- [ ] **Step 3: Final proofs**

Run: `bash docs/design/fincy-theme/selftest.sh`
Expected: `DONE 112 passed 0 failed`.
Run: the Task 2 Step 6 legacy commands.
Expected: `identical` for all 20.

- [ ] **Step 4: Update docs**

README: screens list 11-27, the orb section (look, hues, states, where it appears, one WebGL context, CSS fallback), placeholder prices, the side-panel review controls, `pixdiff.py` and the legacy-avatar proof. MOTION.md: orb states and easing (§4.3 of the spec), flow layer transition, countdown. STATUS.md: Built, Next up, Waiting on owner (real prices; Truecaller Play compliance check; owner review of the new screens), session log entry dated 2026-12-06.

- [ ] **Step 5: Commit**

```bash
git add docs/design/fincy-theme docs/STATUS.md
git commit -m "docs(prototype): stills and boards for the new screens; orb, motion and status docs"
```

- [ ] **Step 6: (Controller, main session) Republish the private artifact**

Republish `docs/design/fincy-theme/prototype.html` with its `fonts/` and `selftest.js` to the existing private artifact linked in the README, keeping its sharing unchanged.
