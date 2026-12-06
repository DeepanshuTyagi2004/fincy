# Fincy theme: dark and light (draft)

Fincy's own visual direction, in both themes, for owner review. Created on 2026-12-05; motion, glass and dot matrix added the same day.

- `prototype.html`: the clickable prototype with every animation. Open it in a browser (it loads `fonts/`). Published copy: https://claude.ai/artifact/PTtc3ncvGziCoCwSh9meGm (private to the owner until shared).
- `MOTION.md`: the motion tokens, transitions, fluted glass and dot-matrix rules.
- `fincy-dark.png`, `fincy-light.png`: the first ten screens per theme on one board; `fincy-dark-new.png`, `fincy-light-new.png`: screens 11-34 (`board-new.html`).
- `screens/`: each screen on its own at 2x (`dark-01-home.png` … `light-34-help.png`, 68 files).
- `pixdiff.py`: compares two folders of stills pixel by pixel (needs a Python with a working Pillow; `/usr/bin/python3` here). Used for the legacy-avatar proof below.
- `board.html`, `board-new.html`, `render.sh`: re-render the stills and boards with headless Chrome after a change to `prototype.html` (`prototype.html#still-dark-home` shows one still).
- `selftest.js`, `selftest.sh`: DOM self-test of the prototype in headless Chrome (`prototype.html#selftest`). It runs under reduced motion, so it cannot see CSS transitions or stacking (z-index); check those in the stills.
- `fonts/`: Geist (SIL Open Font License 1.1, `fonts/OFL.txt`).

These are design files, not app code. The app gets its values from the tokens in `mobile/lib/app/theme/` (`UI_RULES.md` §2) once they are agreed.

## Where it comes from

The owner picked three references from `docs/design/INSPIRATION.md` and the direction "monochrome base plus one teal accent" (`DECISIONS.md` #39). Each reference contributes patterns, not styling:

| Reference | What Fincy takes |
|---|---|
| Nexux Lab (`dark/12`, lead) | Monochrome, near-black base; the home layout (greeting, glass balance panel over reeded glass, two pills and a round button, recent list); floating glass navigation; a dot donut for categories; thin-bar spending cards (drawn as dots here) |
| Ayesha Riaz (`dark/03`) | The teal accent; pill tabs (Overview / Spent / Received); week capsules with vertical day labels; tall rounded monthly bars; centre add button |
| Tino (`dark/02`) | Split-the-bill screen; savings goal with a striped progress bar; half-circle budget gauge; dimmed paise after the rupees |

What makes it Fincy's own: the dot-matrix data layer and digit font, a teal-and-graphite sculpture behind fluted glass instead of a photo, confirmations that grow out of the Dynamic Island, ₹ with Indian grouping and dimmed paise, and screens for Fincy's own features (bills found in SMS, splits with people not on Fincy yet, the shared UPI ID category suggestions).

## Colour tokens

Colour is grey everywhere except **Fincy Teal**, used only for: the primary button, the add button, the selected day or month in a chart, money received, progress toward a goal, and the chosen option. Spent money is plain text with a minus sign (`−₹486`), received money is teal with a plus sign, so colour is never the only signal.

| Token | Dark | Light | Use |
|---|---|---|---|
| `bg` | `#0B0B0C` | `#EFEFEC` | Page background |
| `surface` | `#151517` | `#FFFFFF` | Cards, sheets |
| `surface-2` | `#1E1E21` | `#EDEDEA` | Icon tiles, chips, secondary buttons |
| `surface-3` | `#2A2A2E` | `#E0E0DC` | Chart tracks, unselected bars, selected nav item |
| `line` | white 7% | black 6% | Borders and dividers |
| `text` | `#F4F4F5` | `#111113` | Primary text; also the selected tab or pill fill |
| `text-2` | `#A1A1AA` | `#5C5C64` | Labels, secondary text |
| `text-3` | `#86868F` | `#6A6A72` | Captions, dimmed paise |
| `accent` (Fincy Teal) | `#5CC8B2` | `#0A7363` | See above |
| `on-accent` | `#04211C` | `#FFFFFF` | Text and icons on teal |
| `error` | `#FF8A80` | `#B3261E` | Error text and icons (`FincyColors.error`, added in the app, 2026-12-06) |
| `accent-soft` | teal 14% | `#DDF0EB` | Teal chips ("Pick category", "Paid") |
| `ink` | n/a | `#121214` | Light theme only: dark scope behind the fluted sculpture on the Split bill card only (Home has no dark band in light, #49) |
| Glass and dots (light) | n/a | white 82% glass, 1 px black 6% border; unlit dots black 5%, lit `#A3A3AA` | Cards and the dot matrix |
| Hero card | dark radial gradient `#2C2C30` to `#111113` | same as dark | Main figure on Home and Split |

Contrast (WCAG): every text pair above is at least 4.5:1, checked on 2026-12-05. Lowest: light `text-3` on `surface-2` 4.57, on `bg` 4.65; dark `text-3` on `surface-2` 4.61; light teal on `accent-soft` 4.87.

## Type

- **Geist** (approved #53), bundled with the app as four static TTFs (400, 500, 600, 700) cut from the variable font, because Flutter did not apply weights from the variable file. It has the ₹ sign, a true minus sign (`−`) and tabular figures (`tnum`) for amounts.
- Sizes used in the mockups: hero amount 44 / 500; screen title 30 / 600; section 18 / 600; body 15 / 400–500; label 13 / 500; caption 12–12.5 / 400.

## Shape and spacing

- Radius: hero card 30; cards 26; icon tiles 14 (12 small); buttons and pills fully rounded.
- Spacing on the 4-point scale (`UI_RULES.md` §2). Screen side padding 20.
- Touch targets 44 to 54 in the mockups. The app uses at least 48 (`UI_RULES.md` §5).

## Screens

1. **Home**: greeting, spent this month on frosted glass over the fluted sculpture, Add / swap / Split, this week as a dot chart, recent payments.
2. **Insights**: Overview / Spent / Received, the month total in the card header, a centred cluster of pies sized by share (each wrapped by a two-row dot ring outside its edge, lit clockwise to its share in ink; icon, name, share and amount inside; the picked one in teal) with a detail row under it (icon, name, share, amount, change vs last month), then the month total in dot digits and two category cards with dot charts.
3. **Budgets**: dot-matrix gauge for what is left, per-category dot progress (over budget marked with an icon and "over"), a savings goal.
4. **Splits**: what you get back and owe, a bill found in SMS with a one-tap split, groups.
5. **Transaction**: opened from a row by container transform; details, source, this merchant this month.
6. **Split the bill**: pushed page; bill card on fluted glass, equal split, people's states, save.
7. **Categorise a UPI payment**: sheet with what other Fincy users chose for this UPI ID.
8. **Add expense**: sheet with the dot-matrix amount display, categories and keypad.
9. **New: chooser** (+ button): one solid card "Split a recent payment" with the next three unsplit payments, and "÷ Split" and "+ Add expense" as equal buttons in its bottom row.
10. **Split with whom**: step 2 of the split sheet (groups, people, search, contacts), Flat 302 selected.

11. **Sign in**: Truecaller one-tap, phone number, Google (Apple on iOS) (#63, #64). Pearl orb.
12. **Verify code**: OTP entry.
13. **Swipe tutorial**: first swipe lesson.
14. **SMS permission**: disclosure and allow.
15. **Import**: history import progress.
16. **App lock**: unlock screen with the user's orb.
17. **Profile**: orb with halo, mood line, plan badge.
18. **Settings**: header with orb and the settings list.
19. **All transactions**: search and filters.
20. **Notifications**: inbox with person items.
21. **Group**: group detail.
22. **Person balance**: what you owe or get back.
23. **Settle up**: pay in full or part.
24. **Split limit countdown**: splits 4 and 5 of the day, 10-second countdown (#65).
25. **Split limit reached**: split 6 onward, block screen.
26. **Fincy Premium**: paywall. Prices are placeholders: ₹99 a month, ₹799 a year, until the owner sets them.
27. **Trends, locked**: locked teaser on a premium screen.

28. **Year in review**: the year as one big figure inside rings.
29. **Milestones**: achievements as dot arcs.
30. **Category rules**: learned and shared rules, edit and remove.
31. **Invite friends**: "Invite friends, you both get 1 month of Premium" (#72).
32. **UPI IDs**: the user's UPI IDs, one primary.
33. **Language**: language picker.
34. **Help**: FAQ with one answer open.

Screens 11-34 and the 7 profile pages use the Orbit · Rings design (#74): a glowing centre object inside slowly turning dashed rings with a travelling teal node, glass chips and orbs on the rings, arcs of dots and 5x7 dot digits. Task flows are full screens, not sheets (#75): split-limit countdown and block, settle up, new budget. Sheets and popups stay only for confirmations (sign out, delete data, delete account), the transaction "More" list and system prompts (SMS, contacts, Truecaller consent, phone hint); the 10 existing screens keep their sheets.

Also in `STILLS` but not on a board: `editprofile`, `banks`, `newbudget`.

## Rings primitives

- `rings`: the turning dashed rings with the travelling teal node around a centre object.
- `sat`: a satellite (glass chip or orb) placed on a ring.
- `dotArc`: progress or count drawn as an arc of dots; `dotDigits`: 5x7 dot-matrix digits.
- `--rgline`: the CSS variable for the ring and arc line colour, a light-theme-safe token in both themes.

## Orbit profile

The profile is the full Orbit scroll: orb with halo and rings, name, "Steady saver" personality pill (#73), "Premium · renews 6 Jan" pill, invite card (#72) and the seven pages it opens (stills 28-34: Year in review, Milestones, Category rules, Invite friends, UPI IDs, Language, Help), plus Edit profile and Bank accounts. Every page works in dark and light and in reduced motion.

## Living layer (#71)

One shared money state drives the whole app. Details and timings in `MOTION.md` §9.

- **Pulse to ambient:** a payment pulse settles into an ambient glow on the screens; the tint is capped by effective alpha (layer opacity x gradient centre alpha .5). Layer `--astr`: calm .2, over .3, pay .4, payday and premium .55; swell peak `--apk` .6; light multiplies by `--ts` .5. Effective ceiling at the swell peak: .30 dark, .15 light.
- **Ripple:** one event (a payment) ripples across screens in a fixed order, 120 ms apart: island toast, Home hero and new row, week chart, Insights, Budgets, notifications, All transactions, orb pay swell.
- **Flights:** shared elements fly between screens (480 ms emphasized); reduced motion cross-fades in 150 ms. An interrupted flight leaves no clone.
- **Auto theme and greeting:** Auto is light 06:00-18:00, dark otherwise (IST). A hand-picked theme is never overridden. Greeting: 05-11 morning, 12-16 afternoon, else evening.
- **Dawn and dusk tint** swaps the gradient colour (teal, or the orb hue) at the same .5 centre alpha, so the caps hold; **twinkle** on dots; **parallax** of the sculpture, 12 px at most.
- **Living switch** (On/Off) turns all of it off: no ambient animation, twinkle timer or parallax listener runs. Stills use `-static`.

## Review controls (side panel)

Start as (New user / Returning / Signed in, default Signed in), Platform (Android / iOS), Truecaller installed, Plan (Free / Premium, default Premium so existing screens look as today, #70), Splits today (count and Reset), Orb state (Calm / Over / Payday), **Time** (Morning / Afternoon / Evening / Night / Live; sets the clock for Auto theme and the greeting), **Living** (On / Off) and **Simulate payment**, which cycles Swiggy −₹486 (Food & dining), Uber −₹212 (Transport) and BigBasket −₹1,140 (Groceries), updating every figure and rippling the event; with no simulated payment every figure is today's literal. Buying Premium plays the pay swell with the line "Premium is on." and returns to calm.


## Living glass orbs (#68, #69)

People are shown as orbs instead of letter avatars: a glass sphere skin (white highlight top left, deep pool low right, rim, coloured shadow) over a flowing two-tone interior drawn by a fragment shader, with a soft halo on large orbs (profile, sign-in, paywall).

- **Hues:** eight (azure, violet, rose, amber, emerald, cyan, fuchsia, pearl). A person's id (phone number) hashes to a hue and a flow seed, so they look the same everywhere. Aarav is violet; before sign-in the orb is pearl; the user can pick a hue in Edit profile.
- **States:** calm (default), pay (swells to 1.08 for about 0.9 s), over (faster, busier, when a budget is over), payday (brighter, one swell). They ease over about 400 ms. The profile shows a one-line mood. Details in `MOTION.md` §8.
- **Where:** the new screens above, plus avatar elements only on the existing screens (Home header, split rows, contacts, split chips and shares, group stacks). Size and position of those elements are unchanged (#69).
- **One WebGL context** draws every orb into its own 2D canvas; only orbs on the visible screen update. Without WebGL the orb is a CSS sphere (static gradients, CSS breathing and swell). `render.sh` runs headless Chrome with SwiftShader (`--use-angle=swiftshader --enable-unsafe-swiftshader`) by default, so the stills show the shader orb; SwiftShader renders pixel-identical across runs. `.baseline` is the original file rendered with CPU raster (`GPU=cpu`, `--disable-gpu`), not SwiftShader.
- **Reduced motion and stills:** a fixed frame, no breathing or swell, same pixels each run.

**Legacy-avatar proof.** Opening a still with the suffix `-legacyav` draws the old letter avatars. The 20 existing stills in that mode are compared with `.baseline`, the original file (commit 19647e5) rendered with CPU raster (`GPU=cpu`, `--disable-gpu`). The proof renders the `-legacyav-static` stills with `GPU=cpu` too, and all 20 are identical (`pixdiff.py` says `identical`), so the layout, components, type and spacing of the existing screens are unchanged. CPU raster is used because an earlier comparison under SwiftShader showed the light stills differing in one 11 px strip at the bottom edge (the blurred nav shadow), by at most 2 of 255 per channel; that was SwiftShader raster noise, not a design change.

To re-run: `GPU=cpu OUT=/tmp/legacy SUFFIX=-legacyav-static STILLS_ONLY=1 bash render.sh`, then `/usr/bin/python3 pixdiff.py .baseline /tmp/legacy`. The first 20 files must all say `identical`. The suffix `-static` turns the living layer off. `GPU=cpu` is only for this layout proof; normal renders use SwiftShader. Verified 2026-12-06: the 20 existing stills are identical (20/20).

## Still open

- Motion details still open: `MOTION.md` §7.
- Contacts permission: "Allow contacts" needs `GOOGLE_PLAY_COMPLIANCE.md` and the iOS privacy details to cover it before it ships (`DECISIONS.md` #43).
- Designed now: wrong-OTP and phone-number errors, contacts and SMS permission prompts and denied states, empty rows in Group and Person, locked Premium teasers, the split-limit countdown and block.
- Not designed yet: Recurring and Bank accounts empty states, OTP expired, the dot-matrix loading shimmer, a notifications empty state (unreachable in the prototype), text scale 200%, small screens (320 dp). `UI_RULES.md` §5 requires all of these before a screen ships.
