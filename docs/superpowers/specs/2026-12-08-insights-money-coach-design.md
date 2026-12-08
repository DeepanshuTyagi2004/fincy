# Insights as a money coach — design

**Date:** 2026-12-08 · **Decisions:** #95 (never show wrong data), #96 (patterns design A), #97 (free/Premium split), #98 (approved screens) · **Mockups:** `docs/design/insights/` (`insights-home.html`, `compare.html`, `save-more.html`, `your-habits.html`) and `docs/design/patterns/option-a-compact-list.html`. All numbers and names in the mockups are samples.

## Intent

Insights today shows where the month's money went (dot pies) and the month total. The owner wants it to help people spend less and save more: show where money goes, what the user's habits are, how this month compares with the same days of last month and other periods, and concrete changes with a rupee figure. The current Insights home is liked and stays; new screens hang off it through entry points in the same dot-matrix style.

## Goals

1. Insights home keeps its current layout and gains, under the Spending overview amount: a pace pill (vs the same days of last month, month-end forecast), "Top spends this month" (rows like Home's recent list, tappable to the transaction or payee), and three entry points: Save more card, Compare tile, Your habits tile.
2. Compare screen: periods, filters, two dot rings around the change %, day-by-day dot columns, category dot meters.
3. Save more screen: the amount a month the user could keep, savings-rate gauge, tips with a rupee figure and the payments behind each.
4. Your habits screen: weekday-by-hour heatmap with the peak, after-salary-day split, patterns, habit tiles.
5. "Your patterns" on Insights home: at most 5 rows (design A) plus View all, which opens a full patterns page.

## Non-goals and anti-goals

- No AI or server-side analysis. Every figure is computed on the phone from the ledger (#95, `PROJECT_OVERVIEW.md` privacy principle). Nothing new is uploaded.
- No tip without its evidence: each tip can show the payments it is based on. A tip the user marks "Not for me" does not come back for that same reason.
- Never a figure while the ledger is not settled (#95): every new number uses `settledProvider` and shows "Reading your messages" until it is true.
- No guilt copy. Plain, neutral wording ("You could keep …", not "You wasted …").

## Free and Premium (#66, #97)

| Free | Premium |
|---|---|
| Month so far vs the same days of last month; this month vs last month | vs 3- or 6-month average, vs the same month last year, custom ranges |
| Top spends this month, biggest changes | — |
| Top 3 Save more tips, the total a month figure, savings-rate gauge | The full tip list (shown blurred with an unlock) |
| Your habits heatmap, after-salary split, patterns, habit tiles | — |
| Compare filters on free periods | The same filters on Premium periods |

Free history stays 3 months (#66): periods that need older data are Premium.

## Data (engine, pure Dart, on the phone)

New read-only engine queries, all over effective classes (transfers, card bills and exclusions are not spend):

- `periodSummary(range, {filters})` → spend, income, count, by-category, by-day; filters: categories, payee kind (person or shop), bank/account, method, weekday/weekend, time-of-day bands.
- `compare(rangeA, rangeB, {filters})` → both summaries plus deltas per category.
- `topSpends(range, {limit})` → by payee or merchant (sum and count), with the latest transaction id for navigation.
- `spendHeatmap(range)` → 7 × 12 two-hour bands of spend.
- `salaryCycles()` → salary-like credits (recurring large credit from the same payer, roughly monthly) and spend per week after each; empty when none is found.
- `savingsTips(now)` → ranked list of tips, each with id, kind, monthly saving (paise), evidence transaction ids and the figures for its text. Tip rules (first set): frequent food delivery; many small payments under ₹100; recurring payment (subscription) still active; weekend spend vs weekday; category above its 3-month average; first week after salary; cabs vs metro where both exist; late-night orders; card bill paid late (when the SMS says so). A rule fires only with enough data (at least 4 weeks of history and a stated minimum of transactions); otherwise no tip.
- Savings rate = (income − spend) ÷ income for the last complete month; "could reach" adds the tips' monthly savings. Hidden when income is unknown or zero.

"Same days of last month": day 1 to today's day number in the previous month, clamped to that month's length; the pace forecast = spend so far ÷ days elapsed × days in month, shown only after day 3.

## App

- Insights home (`insights_page.dart`): additions per Goals 1 and 5; existing sections unchanged.
- New routes: `/insights/compare`, `/insights/save`, `/insights/habits`, `/insights/patterns`.
- Visual language: the mockups; dot-matrix digits reuse `DotDigits`, rings reuse the dot-ring painting already used by the pies; tokens only (`UI_RULES.md`), both themes.
- Premium gates use the existing `premium_gate.dart` patterns (blurred teaser + unlock).
- Every number: loading, not-settled, empty (too little data, with a reason) and error states.

## Left to the builder

Exact thresholds for each tip rule (record them in code with a comment and in `ARCHITECTURE.md`), the payee-kind heuristic until the person-or-shop classifier exists (use merchant directory hit = shop, else person), widget structure, and copy within the mockups' wording.
