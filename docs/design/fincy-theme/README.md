# Fincy theme: dark and light (draft)

Fincy's own visual direction, in both themes, for owner review. Created on 2026-12-05; motion, glass and dot matrix added the same day.

- `prototype.html`: the clickable prototype with every animation. Open it in a browser (it loads `fonts/`). Published copy: https://claude.ai/artifact/PTtc3ncvGziCoCwSh9meGm (private to the owner until shared).
- `MOTION.md`: the motion tokens, transitions, fluted glass and dot-matrix rules.
- `fincy-dark.png`, `fincy-light.png`: ten screens per theme on one board.
- `screens/`: each screen on its own at 2x (`dark-01-home.png` … `light-10-split-who.png`).
- `board.html`, `render.sh`: re-render the stills and boards with headless Chrome after a change to `prototype.html` (`prototype.html#still-dark-home` shows one still).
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

## Still open

- Motion details still open: `MOTION.md` §7.
- Contacts permission: "Allow contacts" needs `GOOGLE_PLAY_COMPLIANCE.md` and the iOS privacy details to cover it before it ships (`DECISIONS.md` #43).
- Not designed yet: loading, empty, error and permission-missing states; text scale 200%; small screens (320 dp). `UI_RULES.md` §5 requires all of these before a screen ships.
