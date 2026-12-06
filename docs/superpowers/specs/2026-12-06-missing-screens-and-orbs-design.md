# Missing screens and living orbs in the prototype — design

**Date:** 2026-12-06
**Decisions:** #63 (sign-in first), #64 (sign-in methods), #65 and #66 (free tier, split limit, premium list, gradual paywall), #68 (living glass orbs), #69 (existing screens keep their design)
**File:** `docs/design/fincy-theme/prototype.html`, extended in place
**Orb reference:** `docs/design/fincy-theme/orb-study.html` (the owner-approved mockup, option B2; its card click handler is a leftover and does nothing)

## 1. Intent

The clickable prototype has 10 screens: the four tabs, transaction detail, split the bill and four sheets. It has no way in (no sign-in or first run), no profile or settings, and nothing for premium. The owner wants the whole app clickable, standard screens and Fincy's own, so the prototype can serve as the reference for building the app.

The owner also wants the app to feel personal and alive. People are shown as living glass orbs: the glass sphere from the owner's InterviewIQ app with a flowing interior like the ElevenLabs UI Orb. Each person gets their own hue, and the orb reacts to their money.

## 2. Goals, non-goals, anti-goals

**Goals**

- Every screen in §5 is reachable by clicking, in dark and light, with the current motion system.
- A first-run flow (sign-in, swipes, permissions, import) and a returning-user flow (app lock).
- The gradual paywall (#65, #66) works in the prototype: split counter, countdown, block, locked teasers, paywall, purchase success.
- One shared orb component used on new screens and in place of letter avatars on existing screens.
- Self-test, stills and boards cover the new screens; the existing 61 checks still pass.

**Non-goals**

- Building these screens in the Flutter app. That is a later milestone with its own design.
- Real sign-in, OTP, Truecaller, payments or permissions. All are simulated.
- Final prices. The paywall shows placeholder prices (§5.6).
- Empty, loading and error variants of the 10 existing screens. They would add designs to existing screens (#69). States are designed on new screens only (§5.8).

**Anti-goals** (failure even if it works)

- Any change to the design of the 10 existing screens: layout, components, type, spacing or motion (#69). Only letter avatars and person markers become orbs, and dead controls get wired.
- New screens that look like a different app. They use only the existing tokens, classes, glass, dot matrix and transitions.
- Orbs that make the prototype stutter or break the headless self-test and stills.

## 3. Constraints

- **Existing screens (#69).** The current markup and CSS of the 10 screens stay as they are, except: (a) avatar elements render an orb instead of an initial (§4.4); (b) dead controls get handlers (§6.1). Proof: §7.3.
- **Same design language.** Reuse `.gc`, `.gb`, `.pill`, `.btn .pr/.sc`, `.chip`, `.seg`, `.tabs`, `.opt`, `.sheet`, `.drow`, `.tx`, `txRow`, `ic()`, `inr()`, `dmText`, `dmBars`, `dmArc`, `dmRow`, `fluted()`, `amb()`, `enter()`, `push()`, `back()`, `openSheet()` and the island confirmation. A new class is allowed only when no existing one fits, and must be built from the existing tokens.
- **Colour.** Teal keeps its #39 roles. Orbs are the only place other hues appear (#68). Spent and received follow the existing rules (minus sign plain, plus sign teal).
- **Both themes** and **reduced motion** for every new screen (MOTION.md §1: transitions become fades of 150 ms or less, ambient motion stops, numbers land at their final value).
- **One file.** Everything lives in `prototype.html`; the self-test stays in `selftest.js`.
- **Money and time.** Amounts as integer paise through `inr()`/`rsText()`; dates in IST; Indian grouping.
- **No real third-party assets.** Truecaller, Google and Apple buttons use plain text and a generic glyph (no copied logos). The app will follow each provider's brand guidelines when it is built.
- **Play and privacy.** The SMS screen keeps the prominent-disclosure wording the app already uses (milestone 1). Truecaller needs its Play compliance check before it ships (#64); the prototype only shows the flow.

## 4. The orb

### 4.1 Look

From `orb-study.html`, option B2:

- **Interior:** a fragment shader. Domain-warped noise in two hue tones (highlight colour and middle colour) over a body tinted from deep to middle colour, petals that rotate slowly around the centre and fade out near it (no pinch), depth shading and a soft rim.
- **Skin:** the InterviewIQ glass on top, as CSS: a white highlight at 30% / 22%, an inset shade at the bottom, an inner top light, a 0.5 px light ring and a coloured drop shadow (middle colour at 60%). All sizes scale with the orb size (`--s`).
- **Halo:** a soft radial glow in the person's colour behind large orbs (profile, sign-in, paywall).

### 4.2 Hues and seeding

Eight hues from the InterviewIQ palette, each a (highlight, middle, deep) triple:

| Key | Highlight | Middle | Deep |
|---|---|---|---|
| azure | `#BFE0FF` | `#4F8CFF` | `#2230C8` |
| violet | `#E4CCFF` | `#9A6BFF` | `#5B2BC0` |
| rose | `#FFC6D9` | `#FF5C8A` | `#B3205E` |
| amber | `#FFE0A8` | `#FFA43D` | `#D2541B` |
| emerald | `#C2F5D8` | `#34D399` | `#0B8A63` |
| cyan | `#BDF1FF` | `#38BDF8` | `#0E7FB0` |
| fuchsia | `#F5C6FF` | `#D946EF` | `#8E1FA3` |
| pearl | `#FFFFFF` | `#D9D6D0` | `#8E8A83` |

A stable id (the person's phone number in the prototype data) hashes to a hue and a flow seed, so the same person always gets the same orb everywhere. The user can change their own hue in Edit profile (§5.3); the flow seed stays. The sample user Aarav is violet. Before sign-in (sign-in screen, swipes), the orb is pearl.

### 4.3 States (the orb is alive)

| State | When | Motion |
|---|---|---|
| calm | Default; month under budget | Slow flow, gentle breathing |
| pay | A payment arrives (simulated) | Swells to 1.08 for about 0.9 s with a brighter pulse, then back to calm |
| over | Any budget over its limit | Faster, busier flow, more petals |
| payday | Salary received | Brighter, faster, one swell |

State changes ease (no snap): speed, energy and petal count interpolate over about 400 ms. The profile shows a one-line mood under the name that matches the state ("Calm month. You're ₹6,120 under budget."). A side-panel control (§6.3) switches states for review.

### 4.4 Where orbs appear

- **New screens:** sign-in, name, swipes, profile, edit profile, settings header, app lock, paywall, countdown, block, group detail, person balance, notifications (person items).
- **Existing screens, avatar elements only (#69):** Home header `.av` (46 px, the conic ring is replaced by the orb), split page `.prow .av` (40 px), contacts `.contact .av` (36 px), split sheet `.pv` chips and share rows, and the `.stack` group stacks (32 px, overlapping as today). The element's size, position and spacing stay identical. Each orb has the person's name as its accessible label where the initial was the only identity; otherwise it is `aria-hidden`.

### 4.5 Engineering rules

- **One WebGL context.** Browsers cap live WebGL contexts (about 16 in Chrome). One hidden renderer draws each orb's frame and copies it into that orb's own 2D canvas. Only orbs on the visible screen or sheet update each frame; hidden ones keep their last frame.
- **Fallback.** No WebGL: the orb renders as the InterviewIQ CSS sphere (static gradients from §4.1's skin plus the hue triple), with the same breathing and swell done in CSS.
- **Reduced motion and stills.** The flow stops on a fixed frame (fixed time value per seed), no breathing or swell. Stills and the self-test therefore render the same pixels every run.
- **Headless Chrome.** `render.sh` and `selftest.sh` must get working WebGL (for example by enabling SwiftShader) or fall back to the CSS orb deterministically. Either is acceptable; the stills must not show blank orbs.
- **API (suggested shape, builder's call):** `orb(id, size, {state, halo})` returns markup; a registry starts and stops rendering when screens show and hide.

## 5. Screens

New screens use pushed pages (`push`), sheets (`openSheet`) or a new full-screen **flow layer** for the first-run steps (§6.2). "Entry" says how each is reached.

### 5.1 First run (sign-in first, #63)

The existing splash plays first, unchanged. In first-run mode it hands over to the flow layer instead of Home.

1. **Sign in.** Pearl orb with halo on the fluted sculpture; dot-matrix "fincy" wordmark; one-line promise. Primary: "Continue with Truecaller" (shown when Truecaller is "installed", a side-panel toggle). Below: phone field with +91; "or"; "Continue with Google"; on iOS "Sign in with Apple". Terms and Privacy links.
2. **Truecaller consent sheet.** A plain sheet: "Share your name and number with Fincy?", the name and masked number, Continue. Continue goes straight to step 5 (or 4 if no name). No OTP.
3. **Phone number hint (Android).** Tapping the phone field shows a system-style sheet offering the SIM number; picking it fills the field. Then **Get OTP**.
4. **OTP.** Six digit cells in the dot-matrix font that fill themselves one by one ("Reading the code from SMS"), then continue on their own. Resend timer (30 s), "Change number". An "Enter it yourself" path focuses the cells.
5. **Your name.** Shown only when Truecaller or Google gave no name. As the user types, a pearl orb takes on their hue (the orb "is born"), then continue.
6. **Swipes ×3.** Swipeable cards with page dots, Skip and Next: (1) "Tracks itself" (dot-matrix SMS turning into a row), (2) "Splits without typing" (orbs of friends joining), (3) "Private by design: read on your phone" (orb behind glass). Final button "Get started".
7. **SMS access.** Android: the existing prominent disclosure, then the existing `#sysPrompt`. iOS: Shortcuts setup in 3 steps (iOS 27+, #34) with a "How it works" link.
8. **Notifications.** Why Fincy asks (split prompts, unusual spending), Allow / Not now (Android 13+ and iOS).
9. **Import.** Dot-matrix counters for messages read, payments found and banks detected, counting up; "You're set" with the user's orb in the pay state, then Home.

**Failure states in this flow:** OTP wrong (cells shake once, error text), OTP expired (resend), SMS permission denied (screen explaining what still works, "Open settings", "Continue without SMS"), import failed (retry). iOS without Shortcuts set up: "Set up later".

### 5.2 Returning user

**App lock.** User's orb (calm), "Unlock Fincy", a biometric prompt style card, "Use PIN instead" with a 4-digit dot-matrix PIN pad. Success: orb swells once, Home enters.

### 5.3 Profile and settings

- **Profile** (Home avatar, pushed). Large orb with halo and mood line; name, phone; plan badge (Free or Premium). Three stat tiles in dot-matrix digits: months tracked, payments, splits. Cards: Bank accounts (count), Premium upsell (Free only), Settings. Buttons: Edit profile.
- **Edit profile.** Name, optional email, "Orb colour" (eight hue swatches as small orbs, the selected one ringed in teal), Save with the island confirmation.
- **Bank accounts.** Detected accounts with bank icon, masked number, payments this month.
- **Settings** (sections as `.drow` lists on glass cards):
  - Appearance: Theme (System / Dark / Light, `.seg`).
  - Security: App lock (toggle), Hide amounts on Home (toggle, demo only).
  - Notifications: sub-page with toggles (split prompts, unusual spending, budget alerts, weekly summary).
  - Data and privacy: sub-page with SMS access status (granted / missing, with fix), shared category suggestions opt-in (#20, opt-in per principle 5), Export data (premium, locked for Free), Delete my data on this phone.
  - Categories: Manage categories sub-page (list, reorder, rename; custom categories locked for Free).
  - Plan: Manage subscription / Go Premium, Restore purchases.
  - Help and feedback, Privacy policy, Terms, Open-source licences, About (version).
  - Sign out (confirmation sheet), Delete account (§5.7).

### 5.4 Search and notifications

- **All transactions** (Home search and the "See all" link). Search field, filter chips (month, category, bank, Spent / Received), rows grouped by day using `txRow`. For Free users, after 3 months of history the list ends in the locked teaser (§5.6). Empty search result state.
- **Notifications** (Home bell). Items: "Categorise this payment" (opens the existing Categorise sheet), "Split this?" (opens the existing split sheet), unusual spending, budget alert, payday. Read and unread, "Mark all read", empty state.

### 5.5 Fincy-specific

- **Recurring and subscriptions** (premium; from Profile and from Insights "View all"). Free users see the locked teaser.
- **Trends** (premium; Insights "View all"). Year view in dot bars, cash flow in and out. Free: locked teaser.
- **Group detail** (tapping a group on Splits). Members' orbs, group balance, expenses list, Add expense, Settle up.
- **Person balance** (tapping a person). Their orb, net balance ("Rohan owes you ₹1,240"), shared history, **Settle up**.
- **Settle up sheet.** Amount (editable), "Pay with UPI app" (simulated app chooser, then a return state "Did the payment go through?"), "Record a payment I already made".
- **Statement import** (Settings > Data, and the import failure path). Pick PDF, password field for protected statements, progress, result counts.
- **New budget sheet** (the Budgets "+" control). Overall budget for Free; per-category and savings goals locked for Free (#66).

### 5.6 Premium and paywall (#65, #66)

- **Split counter.** Each saved split today counts (existing split page Save and split sheet Save). Splits 1–3 save as now.
- **Countdown (splits 4 and 5).** Before saving: a full-screen card with the user's orb and a dot-matrix 10 to 0 countdown, "Free plan: 3 splits a day without waiting", a "Go unlimited" primary button and "Save in 10 s" which enables at 0. Then the existing save animation runs.
- **Block (split 6+).** "You've used today's free splits", the user's orb in a quiet state, "Go unlimited" and "Not now". The split is not saved; "Not now" returns to the sheet with the draft kept.
- **Locked teaser.** A reusable glass card: the real content blurred (dot charts behind frosted glass), a lock, a one-line benefit, "Unlock with Premium". Used on new screens only (Trends, Recurring, history beyond 3 months, Export, custom categories, per-category budgets).
- **Paywall** (pushed from any upsell). Orb with halo; "Fincy Premium"; the feature list from #66; plan cards Yearly (selected, "Save 33%") and Monthly; "Start 7-day free trial"; Restore purchases; Terms. Placeholder prices ₹99 a month and ₹799 a year, marked as placeholders in the README until the owner sets them.
- **Premium on existing screens (owner, after the builder check).** The side panel's Plan starts on Premium, so the existing screens show as they are today. In Free mode the existing screens still look exactly the same (#69), but their premium features are gated by behaviour: tapping a premium item opens the paywall instead of acting. Gated items on existing screens: the per-category budget rows and the savings goal on Budgets, and Insights "View all" into Trends. (Insights today shows only this month with Overview / Spent / Received, all free under #66.) Everything #66 lists as free keeps working. New entry points (Budgets "+" for category budgets and goals, Trends, Recurring, history beyond 3 months, Export, custom categories) show the locked teaser.
- **Purchase success.** Island confirmation "Premium is on", the orb plays payday, plan badge switches to Premium, locked teasers open.

### 5.7 Account endings

- **Sign out** sheet: what stays on the phone, Sign out / Cancel.
- **Delete account** page: what is deleted (account, splits, shared suggestions), what stays (nothing on the server; the phone ledger is wiped too), a typed confirmation ("DELETE"), then a final screen and return to sign-in.

### 5.8 States on new screens

Each new list has its empty state (All transactions search, Notifications, Recurring, Bank accounts, Group with no expenses). The first-run flow carries the failure states in §5.1. Loading uses dot-matrix shimmer in the existing style.

## 6. Prototype mechanics

### 6.1 Wiring existing controls (no design change)

| Control (existing) | Opens |
|---|---|
| Home avatar `.av` | Profile |
| Home search | All transactions (search focused) |
| Home bell | Notifications |
| Home "See all" | All transactions |
| Insights "View all" | Trends (premium) |
| Budgets "+" | New budget sheet |
| Splits "New group" | The existing split sheet's new-group step |
| Splits group rows, person rows | Group detail, Person balance |
| Transaction "More" | A small sheet: Change category, Split, Hide |
| Transaction "Change category" | The existing Categorise sheet |

Each needs a `data-*` hook added to the click delegate selector list (`prototype.html` around line 1383). The Home avatar is a `span`; it may become a `button` with identical styling, or get a hook on the span (builder's call, as long as the pixels do not change).

### 6.2 Flow layer

A full-screen layer above the shell for the first-run and lock screens: no nav, horizontal shared-axis transitions (MOTION.md §3 "Sheet step change", at screen scale), back on a back button. Leaving the flow fades the shell's Home in with its normal entrance.

### 6.3 Side panel

New review controls, under the existing ones: **Start as** (New user / Returning / Signed in, default Signed in so the page still opens on Home as today), **Platform** (Android / iOS), **Truecaller installed** (on / off), **Plan** (Free / Premium), **Splits today** (shows the count, with Reset), **Orb state** (calm / pay / over / payday), and a "Simulate payment" button (orb pay state plus a new row on Home through the existing new-row animation, if that does not alter Home's design).

### 6.4 Stills and routes

- Existing still routes and the 10 existing still images keep their names and order.
- New stills are appended (11 onward) to the `#still-<theme>-<view>` whitelist, `render.sh` and `board.html`. Candidates: sign-in, OTP, swipes (1), SMS access, import, app lock, profile, settings, all transactions, notifications, group detail, person balance, settle up, countdown, block, paywall, locked teaser (on Trends). The builder may add more.
- Boards: keep the existing two boards; add a second board per theme for the new screens if one board gets too tall.

## 7. Verification

### 7.1 Self-test

All 61 existing checks pass unchanged. New checks cover at least: each wired control opens its screen; the first-run path from sign-in to Home for Truecaller, phone + OTP and Google; returning path through app lock; split 4 shows the countdown and saves only after it ends (the self-test may shorten the countdown through a test hook); split 6 shows the block and does not save; purchase success unlocks a teaser; theme switch on a new screen; each person shows the same orb hue on every screen; reduced motion leaves no orb animation running.

### 7.2 Manual

Click every flow in Chrome in both themes and both motion modes with no console errors (as in earlier sessions).

### 7.3 Existing screens unchanged

Render the 10 existing stills before and after. With orbs replaced by the old initials through a debug switch (for example `#still-dark-home-legacyav`), the before and after images must be pixel-identical. With orbs on, the only differing pixels are inside the avatar elements.

## 8. Docs to update with the change

- `docs/design/fincy-theme/README.md`: screens list, orb section, placeholder prices, open items.
- `docs/design/fincy-theme/MOTION.md`: orb motion and states, flow layer transition, countdown.
- `docs/STATUS.md`: built, next, waiting on owner (prices, Truecaller compliance).
- Republish the private artifact copy of the prototype (README link).

## 9. Approaches considered

| Approach | Trade-off | Outcome |
|---|---|---|
| Extend `prototype.html` in place | One clickable flow; reuses tokens, classes, transitions, self-test and stills; the file grows to roughly 3,500 lines | **Chosen by the owner** |
| A second prototype file for the new screens | Clicks from Home to Profile cross files; theme CSS duplicated and drifting | Rejected |
| Split the prototype into modules first | A refactor that touches every existing screen, against #69 | Rejected |

## 10. Calls made after the builder check

Settled by Claude (not the owner); flag any that are wrong.

- **Stills and WebGL.** Stills use the shader at a fixed time if two headless renders of the same still are pixel-identical; otherwise stills force the CSS orb through a flag. The §7.3 proof does not depend on this, because it compares with the legacy-avatar switch.
- **Home avatar.** The 46 px box stays the same size and position; the conic ring is removed and the orb fills the box.
- **Existing checks.** `selftest.js` asserts no avatar initials (checked 2026-12-06), so the 61 checks can stay unchanged.
- **Sample data.** Existing people and groups get phone-number ids in the prototype data (no visible change). New screens get their own sample data: at least 6 months of older history for All transactions and the 3-month teaser, two detected bank accounts, stat tiles, and six notification items. Data shown on the existing screens does not change.
- **Split counter.** In memory only: a reload or Reset sets it to 0. "Not now" on the block keeps the same split sheet open with its draft.
- **Stills.** All 17 candidates in §6.4 are required, in that order, numbered from 11.
- **Reduced-motion orb frame.** A hand-picked frame per seed that shows clear petals (not a blank or pinched frame).

## 11. Left to the builder

- Exact markup, class names for new pieces, and the orb module's shape (§4.5 gives a suggestion).
- Copy wording beyond the lines given here, in Fincy's tone (`UI_RULES.md` §4).
- Swipe illustrations, as long as they use the dot matrix, fluted glass and orbs.
- Which extra stills to add beyond §6.4.
- How the self-test shortens the countdown.
