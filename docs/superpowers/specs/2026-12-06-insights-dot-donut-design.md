# Design: Insights dot donut

## Update 2026-12-06 (#47)

The single donut became a cluster of dot pies, one circle per category, sized by share (`DECISIONS.md` #47, supersedes #46). Circle radius is 12.5 * sqrt(share), minimum 30 px, packed without overlap (5 px gap) by a fixed-iteration relaxation: pull to centre, push apart, clamp, computed once per set. Each circle has the glass fill and a ring of dots just inside its edge, lit clockwise from 12 o'clock for its share (alternating `--cat-a` / `--cat-b`); the selected circle is accent-soft with teal dots. Inside: icon (radius 50 px and up), name, share, amount (radius 50 px and up); small circles use short names. Entrance: circles scale in 60 ms apart, then dots pop 7 ms apart; reduced motion shows everything at once. The readout under the chart is unchanged. 

Refined by #50 (owner picked option B, bold dot rings). Radius is 10.2 * sqrt(share), minimum 28 px, 24 px gap; k shrinks by 4% steps per set until the cluster plus ring margin (15 px) fits the 318 x 306 area (Received shrinks, Salary is 88%). The cluster's bounding box is centred. Dot rings now sit outside each circle: two rows at r+7 and r+12.5, dot radius 2.3, count per row round(2*pi*R / 7.13), lit clockwise from 12 o'clock for the share (at least 1), lit dots in ink (`--text`), unlit `--dm-off`, teal on the selected circle. The selected circle is `accent-soft`, no border, scale 1.04 with the overshoot curve, share text in accent. Icon only at radius 52 px and up; below that the short name ("Food") and no amount. The card header shows "Spent in December" or "Received in December", the total (Rs 42,380 / Rs 85,000) and "6 categories". The readout is a detail row: icon tile, name, "28% of December", amount, and a change tag "↑ 12% vs Nov" (arrow plus text, never colour alone); it crossfades 200 ms on pick (none in reduced motion). The text below describes the superseded donut.

Date: 2026-12-06. Scope: the Insights screen in the design prototype (`docs/design/fincy-theme/prototype.html`). Decision: `DECISIONS.md` #46. Reference mockup: option A on the owner's private comparison page ("Fincy Insights: four ways to show where the money went").

## Why

The glass category bubbles were hard to read: share was shown twice (size and a faint wedge), circle areas are hard to compare, amounts were missing, the categories did not add up to 100% (no Others), and tapping did nothing.

## Approaches

Owner compared four on the same data: dot donut, better bubbles, dot waffle, split bar with a ranked list. Chosen: **dot donut** (#46). It keeps the round look of the old bubbles and the dot-matrix style (#40, #45).

## Design

- **Ring:** one ring of dots, two concentric rows, one dot pair per 1% of the month, with one empty position between categories. Categories go clockwise from 12 o'clock in descending order of amount, Others always last.
- **Inks:** unselected categories alternate two greys (dark: `#DADADE` / `#7A7A82`; light: `#2E2E33` / `#A3A3AA`) so neighbours separate. The selected category is teal. Identity never relies on colour alone: chips and the readout name the category.
- **Centre:** the selected category's name, its amount in dot digits with a Geist ₹, and "28% of December".
- **Chips:** one chip per category under the ring ("Food & dining 28%"); the selected chip uses the selected fill. Tapping a chip or an arc selects that category.
- **Readout under the chart:** "Food & dining · ₹11,866" on the left, "28% · ↑ 12%" on the right (change vs last month, arrows ↑ ↓ →, never colour alone).
- **Spent / Received tabs:** the ring redraws for the other set; default selection is the largest category.
- **Motion:** dots pop in clockwise (`stagger.dot`) after the card enters; changing the selection crossfades the arc colours (200 ms) and the centre digits pop as on the Add display; switching Spent/Received re-lights the ring clockwise. Reduced motion: instant.
- **Accessibility:** the ring has a screen-reader label listing each category and share; the centre amount is also real text for screen readers.
- **Sample data (December, spent):** Food & dining ₹11,866 (28%, ↑ 12%), Rent ₹10,171 (24%, → 0%), Shopping ₹7,628 (18%, ↓ 8%), Travel ₹4,662 (11%, ↑ 31%), Others ₹4,239 (10%, ↑ 5%), Bills ₹3,814 (9%, ↓ 3%); total ₹42,380. Received uses the existing received set, completed to 100% with Others.

## Left to the builder

Ring size and dot radius to fit the 350 px card; Received sample amounts; chip wrapping.
