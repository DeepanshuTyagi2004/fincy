# Fincy motion and surface system (draft)

How Fincy moves, and the two surface styles it adds on top of the colour tokens: fluted glass and dot matrix. `prototype.html` in this folder shows every item here working. Draft for owner review, 2026-12-05; living layer added 2026-12-06 (§9).

## 1. Principles

- **Motion explains, it does not decorate.** Every move says where something came from or went: a row grows into its detail, a sheet rises from the bottom, a saved split shrinks into the island.
- **Fast in, calm out.** Entrances use the emphasized curve (quick start, long settle). Exits are shorter and accelerate away.
- **One overshoot family.** Only small indicators (nav pill, tab pill, segment, island, FAB) overshoot slightly. Screens and sheets never bounce.
- **Reduced motion is a first-class mode.** When the system asks for less motion (`MediaQuery.disableAnimations`, `UI_RULES.md` §5), every transition below becomes a fade of 150 ms or less, numbers appear at their final value, and ambient animation stops.

## 2. Tokens

| Token | Value | Use |
|---|---|---|
| `duration.xs` | 120 ms | Press feedback (scale to 0.96) |
| `duration.s` | 200 ms | Colour and selection changes |
| `duration.m` | 320 ms | Scrim fade, small fades |
| `duration.l` | 480 ms | Page push, entrances |
| `curve.standard` | cubic-bezier(.2, 0, 0, 1) | Default |
| `curve.emphasized` | cubic-bezier(.05, .7, .1, 1) | Entrances, push, container transform |
| `curve.accelerate` | cubic-bezier(.3, 0, .8, .15) | Exits |
| `curve.spring` | cubic-bezier(.32, .72, 0, 1) | Bottom sheets |
| `curve.overshoot` | cubic-bezier(.34, 1.56, .64, 1) | Indicators, island, FAB, dots |
| `stagger.item` | 45 ms | Delay between entering items on a screen |
| `stagger.dot` | 7 ms | Delay between lit dots in a dot-matrix chart |

## 3. Transitions

| Moment | What moves | Timing |
|---|---|---|
| Tab change | Fade-through: old screen fades and shrinks to 0.985, new screen fades in from 1.015; nav indicator slides to the tab | 90 ms out (accelerate), 240 ms in (emphasized); indicator 520 ms overshoot |
| Page push (Split the bill) | New page slides in from the right; old page moves 28% left and dims to 55%; nav drops away | 480 ms emphasized; back 300 ms accelerate. Back gestures stay native (`UI_RULES.md` §1) |
| Container transform (row to Transaction) | The tapped row's box grows to full screen, then the detail fades in; back shrinks it into the same row | 500 ms emphasized; back 420 ms |
| + chooser | Scrim fades in; the solid card rises from the FAB with overshoot, then its bottom row (Split, Add expense) 40 ms later. Tapping a tab closes it | 520 ms overshoot, 40 ms apart; close reversed, 200 ms accelerate |
| Sheet step change (Split a payment) | Shared axis: old content slides 30 px and fades out, new content slides in 30 px and fades in; back reverses the direction | 120 ms accelerate out, 300 ms emphasized in |
| Sheet height | The sheet animates to the height of the new step | 300 ms emphasized |
| Sheet (Categorise, Add expense) | Sheet rises with the spring curve; scrim fades in; FAB turns into a close (45° turn) | 560 ms spring; close 300 ms accelerate |
| Screen entrance | Items fade up 16 px in reading order, one `stagger.item` apart; Insights pies scale in from 0.6 with the overshoot curve, 60 ms apart (largest first), then each ring's lit dots pop in clockwise, `stagger.dot` apart | 360 ms fade, 600 ms move |
| Category pick (Insights) | Picking a pie crossfades its fill, share text and lit dots to teal and the old one back (200 ms), the picked pie lifts to 1.04 with the overshoot curve (260 ms) and the detail row crossfades (200 ms); none of it in reduced motion; Spent / Received rebuilds the cluster and replays only its entrance | 200 ms standard |
| Numbers | Amounts count up from 0 (or from the old value) with an exponential ease out, always landing on the exact value | 700–1000 ms |
| Island confirmation | The Dynamic Island area widens into a black pill with a teal check and a two-line message, then shrinks back | 520 ms overshoot, held 2.8 s |
| Save (Split) | Button narrows to a circle, the check draws itself, then the island confirms and the page pops | 380 ms, check 360 ms |
| New row | A saved row opens its height from 0 and flashes the teal soft colour once | 420 ms, flash 1.4 s |

## 4. Fluted glass

The home hero and the Split bill card sit on a slow abstract sculpture (teal sphere, graphite sphere, a turning ring) seen through **reeded glass**: vertical flutes, each magnifying its slice 1.75× sideways, with a light edge and a shadow edge per flute. Frosted glass panels (blur about 22 px, 1 px light border, top highlight) carry the text on top.

- The sculpture drifts on 12–26 s loops. It stops under reduced motion.
- Glass panels: `glass` fill (white 6% dark / white 82% light, with a 1 px black 6% border and a layered shadow), `glass-line` border, inner top highlight.
- **Performance budget:** at most two live blur layers on screen (the floating nav and one card or sheet). On Android devices that cannot keep 60 fps, replace blur with the solid `surface` colour at 90% opacity. The fluted art can be one fragment shader or a pre-rendered image; it does not need to be live.
- **Ink panel (light theme):** the dark fluted sculpture sits on an ink panel (`#121214`) on the Split bill card; Home has no dark band in light (#49): the light sculpture runs full-bleed behind the greeting and hero, and the status bar text stays dark. Light text inside the ink panel. At most one ink panel per screen.
- Text on glass must keep 4.5:1 against the darkest or lightest point behind it; the hero panel uses a stronger tint (`hero-glass`) for that.

## 5. Dot matrix

Fincy's data layer. Numbers and charts are drawn as dots on a faint dot grid, like an LED display.

- **Grid:** dots 6–7 px wide on a 10–14 px pitch. Unlit dots use `dm-off` (white 7% / black 5%).
- **Lit dots:** `dm-on` by default (`text-2` in dark, `#A3A3AA` in light), `text` for emphasis, teal only for the selected or current item (today, this month, the chosen category).
- **Uses:** this-week chart (Home), category minis and the spending total (Insights), the budget gauge and progress rows (Budgets), the merchant month strip (Transaction), the amount display (Add expense), the splash logo.
- **Digits:** a 5×7 dot font for 0–9, comma and full stop, drawn by Fincy. The ₹ sign stays in Geist next to the dots.
- **Motion:** lit dots pop in from 20% scale with the overshoot curve, 7 ms apart, starting about 240 ms after their card. New digits on the Add display pop as they are typed.
- **Accessibility:** a dot chart is decoration over a real value. Each one has a screen-reader label with the number it shows, and the exact amount is also printed in Geist nearby.

## 6. Splash

The dot-matrix "fincy" wordmark gathers from scattered dots (about 1 s), the teal dot pops in, then the splash fades as Home enters (about 2.3 s in all). Under reduced motion it shows still for 0.5 s.

## 7. Not decided yet

- Haptics per interaction (press, save, sheet snap).
- Whether the hero sculpture reacts to scroll or device tilt.
- Exact Flutter building blocks (for example a container-transform helper package): to be chosen when the first screen is built, per `CODING_RULES.md`.

## 8. Orbs, flow layer, countdown and paywall (2026-12-06)

- **Orb states:** calm (slow flow, gentle breathing), pay (swells to 1.08 for about 0.9 s with a brighter pulse, then back to calm), over (faster, busier flow, more petals), payday (brighter, faster, one swell). Changing state eases speed, energy and petal count over about 400 ms; it never snaps. Reduced motion: a fixed frame per seed, no flow, breathing or swell.
- **Flow layer** (sign-in, OTP, swipes, SMS, import, lock): full-screen, no nav. Screens move with the shared-axis transition of §3 "Sheet step change", at screen scale (old out 120 ms accelerate, new in 300 ms emphasized, 30 px shift, back reverses). Leaving the flow fades Home in with its normal entrance.
- **Countdown** (splits 4 and 5 of the day): a dot-matrix 10 to 0 that ticks once a second; "Save in 10 s" enables at 0. It still ticks in reduced motion, because the wait is the feature, not decoration.
- **Paywall:** the two plan cards (Yearly ₹799 · Save 33%, Monthly ₹99) sit above the feature list so both prices show without scrolling; the action bar ("Start 7-day free trial", Restore purchases) is sticky at the bottom while the page scrolls. Purchase success: island confirmation "Premium is on", the orb swells like a payment and returns to calm, the profile line reads "Premium is on."

## 9. Living layer (2026-12-06, #71)

One shared money state drives every screen. All of it stops under reduced motion, with the Living switch off and in `-static` stills.

- **Pulse to ambient:** a payment pulse (orb pay swell) settles into an ambient glow behind the screens, tinted by the orb hue. Ambient alpha is the effective alpha: layer opacity times the gradient centre alpha (.5). Layer opacity (`--astr`): calm .2, over .3, pay .4, payday and premium .55; the swell peaks at `--apk` .6. Light multiplies the layer by `--ts` .5. So the effective ceiling is .30 in dark and .15 in light at the swell peak (.6 x .5, then x .5 in light), and .10 (calm) to .275 (payday) in dark at rest. Dawn and dusk only swap the gradient colour (teal, or the user hue) at the same .5 centre alpha.
- **Ripple:** one payment event updates the screens in a fixed order, 120 ms apart: island toast, Home hero and new row, week chart, Insights, Budgets, notifications, All transactions, orb pay swell. Reduced motion applies every step at once.
- **Flights:** a shared orb flies from its place on one screen to the matching place on the next (Home avatar to Profile and back, person orb to Person, profile orb to the paywall), 480 ms with `curve.emphasized`. Reduced motion: 150 ms fade, no flight. An interrupted flight (back, tab switch) leaves no clone and the target is visible.
- **Auto theme and greeting:** Auto is light from 06:00 to 18:00 and dark otherwise, on the IST hour. A theme picked by hand is never overridden. Greeting: 05 to 11 "Good morning", 12 to 16 "Good afternoon", otherwise "Good evening". The side-panel Time control sets the hour.
- **Dawn and dusk tint:** around the Auto switch the ambient light shifts toward the orb hue and teal, at the same .5 centre alpha, so the caps above hold.
- **Twinkle:** one or two unlit dots on visible dot charts light for 600 ms at intervals.
- **Parallax:** the sculpture shifts against the scroll by at most 12 px.
- **Full screens (#75):** the split-limit countdown and block, settle up and new budget are full screens, not sheets. Settle up and new budget use the push slide; the countdown and block gates fade in.
