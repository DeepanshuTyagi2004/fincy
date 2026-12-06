# Orbit · Rings redesign and the living app — design

**Date:** 2026-12-06
**Decisions:** #71 (living app on every screen), #72 (referral reward), #73 (money personality), #74 (Orbit · Rings for all new screens)
**File:** `docs/design/fincy-theme/prototype.html`, extended in place (as in `2026-12-06-missing-screens-and-orbs-design.md`)
**Visual reference:** `docs/design/fincy-theme/rings-reference/<screen>-a-orbit.dc.html` (23 owner-approved mockups, the "Orbit · Rings" column of https://claude.ai/artifact/8mkRk3bq7LoctKdDiiqBtQ)

## 1. Intent

The owner found the new screens too minimal. They picked "Orbit · Rings" for all of them and for the new profile pages, and want the whole app to feel alive and connected: one state of your money visible everywhere, one event rippling across screens, things travelling between screens, light that follows the time of day.

## 2. Goals, non-goals, anti-goals

**Goals**
- The 16 new screens are restyled to Rings, matching the reference mockups, with their current behaviour, hooks and data.
- The profile becomes the full Orbit scroll, with 7 new pages: Your year, Milestones, Categories & rules, Invite friends, My UPI IDs, Language, Help & What's new.
- The living app (§5) runs on every screen, existing ones included (#71).
- Self-test grows to cover all of it; existing behaviour checks keep passing.

**Non-goals**
- Flutter app work. Real referrals, real languages (Language only switches a preview line), real time-zone logic beyond IST.
- New features on the 10 existing screens beyond motion, light and links (#71 keeps their layout and components).

**Anti-goals**
- Changing the layout or components of the 10 existing screens.
- Colour beyond teal outside orbs and orb-tinted light (#71, #68).
- Motion that stutters: at most two live blur layers on screen (MOTION.md §4); one WebGL context (orb engine).
- Anything that still moves under reduced motion (except functional countdowns, as today).

## 3. Constraints

- Everything stays in `prototype.html`, `selftest.js`, `render.sh`, `board-new.html` and docs; existing tokens, helpers, orb engine and flow layer are reused.
- Every new or restyled screen works in dark and light (the reference is dark only: light uses the existing light tokens; rings and glass use the light glass and dot tokens).
- Existing `data-act` hooks, element ids and still names stay, so existing checks and stills keep working. A check may be updated only where the restyle changes DOM shape but not behaviour; say which in the commit.
- Proof that existing screens keep their layout: with the living layer switched off (`living=off` still suffix, §6) and legacy avatars, the 10 existing stills match `.baseline` as today (CPU raster).

## 4. Rings, applied

Shared pieces (one implementation each, reused by every screen):
- **`rings(size, opts)`**: centre slot plus 2–3 dashed concentric rings, slow rotation (`@keyframes`, off under reduced motion), one travelling teal node per ring; options for ring count and satellites.
- **Satellite chips**: glass pills holding an orb or a bank/category glyph plus a label and amount, positioned on a ring by angle.
- **Dot arcs**: progress, counts and countdowns as an arc of round dots around the centre (lit `text-2`, teal for the current part).
- **5×7 dot digits** for counters (import, OTP, split-limit count), using the existing `dmText`.
- **Glass rows** below the orbit for lists (existing `.drow`, `.gc`).

Screen by screen: follow the matching reference file for composition and content; keep the prototype's live data and handlers. Profile follows the full scroll order: orbit hero (friends' orbs and banks on the rings), name, mood line, pills "Premium · renews 6 Jan" and the money personality (#73), This month tiles, Your year in dots, Milestones, Your circle and the invite card (#72), Money & accounts, Preferences, Fincy, Sign out, version.

New pages (pushed screens, Rings style, content as in the references): `year`, `milestones`, `rules` (edit a rule: change its category via the existing Categorise sheet; remove), `invite` (Share link and Copy code toast; "2 joined · 2 free months earned"), `upi` (mark primary), `language` (select one; preview line changes; app copy stays English), `help` (What's new card plus FAQ rows that expand). Profile rows open them through `openScreen`.

## 5. The living app

One **pulse** drives everything. `S.orb` (calm, pay, over, payday, premium) is the pulse; `Orbs.setState` already eases it.

1. **Ambient light.** A soft glow layer behind every screen (one radial field, orb-tinted: the user's hue plus teal), its strength and drift speed set by the pulse: calm low and slow, over stronger and faster, payday bright for a moment. The fluted sculpture's drift speed follows it too. Light theme: same field at lower strength.
2. **One event ripples everywhere.** `simulatePayment()` (side panel button, and the existing paths that save a payment) adds a payment to the shared data and then, in sequence: island confirmation; the new row on Home recent (existing new-row animation); today's dot in the week chart lights; the category's Insights dot pops; the matching budget gauge ticks; the bell gets its dot and Notifications a new item; All transactions shows the row; the orb pulses. Screens not on display update their data so they show it when opened.
3. **Shared-element flights.** One `fly(fromEl, toEl)` helper (FLIP: snapshot rect, animate a clone, reveal the target) used for: Home avatar orb into the Profile hero orb (and back), a person's orb from Splits or Group into the Person page, a category icon from a transaction row into its Insights pie, the user's orb into the paywall and lock screens. Reduced motion: a 150 ms fade.
4. **Time of day.** Theme gains **Auto** (Settings > Appearance): light from 06:00 to 18:00 IST, dark otherwise, with a short dawn and dusk tint on the ambient light. The Home greeting follows the hour ("Good morning / afternoon / evening"). A side-panel control picks the time (Morning, Afternoon, Evening, Night) for review.
5. **Ambient motion.** Dot charts twinkle one or two unlit dots every few seconds; the sculpture shifts slightly with scroll (parallax); amounts count up when a screen enters (existing). All off under reduced motion and in stills.

Side panel: add **Time** and keep **Simulate payment**; add a **Living** on/off switch for review.

## 6. Verification

- **Self-test:** all current checks pass (updated only where §3 allows). New checks at least: each new page opens from Profile; Rings pieces render on each restyled screen; `simulatePayment()` updates Home recent, the week chart, Insights, Budgets, Notifications and All transactions, and the orb state; `fly()` leaves exactly one target and no clone behind; Auto theme picks light at 09:00 and dark at 21:00 and the greeting follows; Living off stops the ambient layer and twinkle; reduced motion leaves no running ambient animation; referral and personality appear on Profile.
- **Stills:** the 17 new-screen stills are re-rendered in Rings; 7 new stills for the new pages (28-34). New stills freeze the living layer at calm.
- **Layout proof:** `#still-<theme>-<view>-legacyav-static` (living off) matches `.baseline` for the 10 existing screens, as today.
- **Manual:** click through in Chrome, both themes, both motion modes, no console errors.

## 7. Docs

README (Rings, living layer, new pages, stills 28-34, review controls), MOTION.md (pulse, ambient light, ripple order, flights, time of day, twinkle), STATUS.md, and republish the private prototype artifact.

## 8. Approaches considered

| Approach | Outcome |
|---|---|
| Extend `prototype.html` in place, porting the Rings reference markup into its templates | **Chosen** (same reasons as the previous milestone: one clickable flow, shared tokens and tests) |
| Embed the canvas mockups as-is | Rejected: static, no data or handlers, no light theme |

## 9. Calls made after the builder check

Settled by Claude, not the owner; flag any that are wrong.

- **Ripple data.** A small shared model (this month's spend, this week's days, category totals, budget used, notifications, transactions) feeds the figures the ripple touches. Headline figures update too: Home "Spent in December" and the week total and highest day, the Insights category amount and share, the budget left. Elements keep their markup; only their text and dots change. With no simulated payment the numbers equal today's literals, so stills and the layout proof are unchanged.
- **Simulate payment** cycles through three fixed payments: Swiggy −₹486 (Food), Uber −₹212 (Transport), BigBasket −₹1,140 (Groceries). `reset()` restores the seed.
- **Clock.** One injectable clock `S.now` (IST hour). The side-panel Time control sets it; with no override it reads the real IST time. The greeting and the dawn/dusk tint always follow it; the theme follows it only when Theme is Auto. Auto is a fourth option beside System, Dark and Light. The self-test sets `S.now` to 9 and 21.
- **Screens and stills.** The 16 restyled screens are the 16 rows of the reference canvas (Profile included). Their 17 stills are 11-27 as today, with 25 (block) restyled like the countdown. New pages get stills 28-34: year, milestones, rules, invite, upi, language, help.
- **Fidelity.** Match the references in composition and content, not pixel by pixel. Light theme uses the same composition with the light tokens.
- **Flights.** Navigation owns them: `push(name, { flyFrom })` snapshots the source rect, shows the target screen, hides the target element, flies a clone into place, then reveals it. Flights: Home avatar orb to Profile hero (and back on `back()`), a person's orb from Splits or Group to Person, the user's orb into the paywall. The category-icon-to-Insights flight is dropped (it crosses tabs with no single tap that leads there).

## 10. Left to the builder

Exact ring sizes and angles per screen; FAQ and What's new copy; how the ambient layer is layered under existing glass within the two-blur budget; the twinkle schedule.
