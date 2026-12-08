# Insights money coach — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Insights keeps its home and gains top spends, a pace pill, three entry points and capped patterns, plus four new screens (Compare, Save more, Your habits, All patterns), all computed on the phone.

**Architecture:** Two engine modules add read-only queries over effective classes (period summaries with filters, comparisons, top spends, heatmap; salary cycles, savings tips with dismissals in schema v6). The app adds providers over them, gated on `settledProvider` (#95), and four routes under `/insights/`. Visuals follow the mockups; dot digits and rings reuse existing widgets.

**Tech Stack:** Dart engine (Drift), Flutter, Riverpod 3, GoRouter, gen-l10n.

**Spec:** `docs/superpowers/specs/2026-12-08-insights-money-coach-design.md` (read the "Settled after the builder check" section). Decisions #66, #95-#99. Mockups: `docs/design/insights/*.html`, `docs/design/patterns/option-a-compact-list.html`.

## Global Constraints

- Every figure on the phone only; nothing uploaded. Effective classes only (transfers, card bills, exclusions are never spend).
- Every new number: loading, not settled ("Reading your messages", `settledProvider`), empty with a reason, and error states; never `?? 0` drawn as data.
- Free vs Premium exactly as the spec's table and #99; Premium uses the existing `premium_gate.dart` teaser pattern.
- Time: transaction `occurredAt`, IST. Money: `Paise`. Tokens only (`UI_RULES.md`), both themes, large text.
- Coverage 100% (app and engine); `npm run analyze` clean; contract check clean. No device/emulator/app launch. Widget tests use `shellTest` and the existing harnesses.
- Copy is neutral and plain ("You could keep …").
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. A month with self-transfers and card bills: none of them shows in top spends, compare totals, heatmap or tips.
2. First days of a month (day 1-3): "same days of last month" uses day 1..N, no pace forecast before day 4; 31st vs a 30-day previous month clamps.
3. A user with under 4 weeks of data or no salary: tips and the after-salary card show their empty reasons, not zeros.
4. A free user on Save more: 3 open tips, the rest blurred with count and total; the headline counts all (#99).
5. Dismissing a tip removes it now and after restart; it never returns.

---

## Wave 1 (parallel): engine

### Task 1: Period queries

**Files:** create `mobile/packages/fincy_engine/lib/src/insights/period.dart` (+ `filters.dart` if long), export from `lib/fincy_engine.dart`, tests `test/insights_period_test.dart`.

**Produces (on `FincyEngine`):**
- `class InsightFilters { Set<String>? categories; PayeeKind? payeeKind; String? bank; String? accountLast4; PaymentMethod? method; DayKind? dayKind; DayPart? dayPart; }` with `enum PayeeKind { person, shop }` (shop = merchant directory hit, else person), `enum DayKind { weekday, weekend }`, `enum DayPart { morning, afternoon, evening, night }` (06-12, 12-18, 18-24, 00-06 IST).
- `Future<PeriodSummary> periodSummary(DateTime fromUtc, DateTime toUtc, {InsightFilters? filters})` → `spend`, `income`, `count`, `byCategory: Map<String, Paise>`, `byDay: List<Paise>` (one per IST day in range), `settled`.
- `Future<Comparison> compare(range a, range b, {filters})` → both summaries plus per-category deltas.
- `Future<List<TopSpend>> topSpends(DateTime fromUtc, DateTime toUtc, {int limit = 5})` → `payee`, `merchantName?`, `category`, `total`, `count`, `latestTxnId`.
- `Future<List<List<Paise>>> spendHeatmap(DateTime fromUtc, DateTime toUtc)` → 7 rows (Mon..Sun) × 12 two-hour bands from 06:00 IST.
- Helper `({DateTime fromUtc, DateTime toUtc}) sameDaysLastMonth(DateTime nowUtc)` (day 1..today's day in the previous IST month, clamped).

- [ ] Failing tests first: transfers and card bills excluded everywhere; each filter; IST day and band edges (05:59/06:00, 23:59); clamp 31 → 30/28/29; topSpends groups by merchant then payee and orders by total; settled flag mirrors `isSettled`.
- [ ] Implement; engine coverage 100%; analyze clean.
- [ ] Commit `feat(engine): period summaries, compare, top spends, heatmap (#98)`.

### Task 2: Salary cycles, savings tips, dismissals

**Files:** create `lib/src/insights/salary.dart`, `lib/src/insights/tips.dart`; `lib/src/store/tables.dart` (`TipDismissals`), `lib/src/store/database.dart` (schema v6, migration, dump `drift_schemas/fincy/drift_schema_v6.json` + generated `schema_v6.dart` helper), exports, tests `test/insights_tips_test.dart`, `test/migration_test.dart` (v5→v6).

**Produces:**
- `Future<List<SalaryCycle>> salaryCycles()` → per cycle: `payer`, `creditedAt`, `amount`, `weekSpend: List<Paise>` (4 weeks after). Rule from the spec (≥2 credits, 25-35 days apart, ±20% of median, median ≥ ₹10,000).
- `Future<SavingsReport> savingsTips(DateTime nowUtc)` → `tips: List<SavingsTip>` ordered by `monthlySaving` desc (each: `id` = `kind:subject`, `kind`, `subject`, `monthlySaving`, `evidenceTxnIds`, `facts: Map<String, int>`), `totalMonthly` (sum of all), `savingsRate` and `couldReach` (null when income is 0), `settled`. Kinds (first set): `foodDelivery`, `smallPayments`, `subscription`, `weekendSpend`, `categoryAboveAverage`, `afterSalaryWeek`, `cabsVsMetro`, `lateNight`. Each rule needs ≥4 weeks of history and its own minimum count (constants with a comment each); a rule without enough data yields no tip.
- `Future<void> dismissTip(String id)`; dismissed ids are filtered out by `savingsTips`, permanently.
- Schema v6: `tip_dismissals(id TEXT PRIMARY KEY, dismissed_at)`; migration v5→v6 creates it.

- [ ] Failing tests first: each rule fires on a synthetic month and stays silent below its threshold; transfers never count; totals and rate maths; dismissal persists across reopen; v5→v6 migration test.
- [ ] Implement; engine coverage 100%; analyze clean.
- [ ] Commit `feat(engine): salary cycles, savings tips, tip dismissals (schema v6) (#97, #99)`.

## Wave 2 (parallel, after Wave 1 and the #95 wave-2 work are merged): app

All app tasks add providers in `mobile/lib/features/insights/insights_providers.dart` (create it in Task 3; others append) and their route in `mobile/lib/app/router.dart` + `routes.dart`.

### Task 3: Insights home additions and All patterns

**Files:** `lib/features/insights/insights_page.dart`, new `top_spends.dart`, `entry_tiles.dart`, `insights_providers.dart`, `patterns_section.dart` (cap 5 + View all), new `all_patterns_page.dart`, routes, ARB, tests.

- Pace pill and "Top spends this month" under the Spending overview amount (mockup `insights-home.html`); rows reuse Home's recent-row widget; tap per the spec (one → transaction, several → transactions list filtered to that payee).
- Entry tiles: Save more card (`totalMonthly`, savings ring), Compare tile (change % vs same days last month), Your habits tile (mini heatmap, count of patterns needing an answer). Each navigates to its route; each shows its not-settled/empty state.
- Patterns: at most 5 rows across groups (questions first) + View all → `/insights/patterns` (full grouped list, same widgets).
- Tests for each state, navigation, cap and View all.
- Commit `feat(insights): top spends, pace, entry tiles, all patterns (#98)`.

### Task 4: Compare screen

**Files:** new `lib/features/insights/compare_page.dart` (+ small widgets), providers, route `/insights/compare`, ARB, tests. Mockup `compare.html`.
- Glass tabs: Month so far, Full month, More (Premium periods: 3/6-month average, same month last year, custom → locked teaser for free). Filter chips (sheet per filter). Two dot rings + dot-digit change %, day-by-day dot columns, category dot meters (tap → transactions list filtered to that category and period).
- Tests: free vs Premium periods, each filter applied, not-settled and empty states.
- Commit `feat(insights): compare screen (#98)`.

### Task 5: Save more screen

**Files:** new `lib/features/insights/save_more_page.dart`, providers, route `/insights/save`, ARB, tests. Mockup `save-more.html`.
- Hero (`totalMonthly`, dot digits), savings gauge (`savingsRate` → `couldReach`, hidden when null), top 3 tips open (See the payments → transactions list of `evidenceTxnIds`; Not for me → `dismissTip`), the rest blurred with count and combined amount behind the Premium unlock (#99); Premium users see all open.
- Tests: free vs Premium, dismissal, empty reason (not enough data), not settled.
- Commit `feat(insights): save more screen (#97, #99)`.

### Task 6: Your habits screen

**Files:** new `lib/features/insights/habits_page.dart`, providers, route `/insights/habits`, ARB, tests. Mockup `your-habits.html`.
- Heatmap (last 3 months, peak callout with the top category in that band), after-salary card (`salaryCycles`, dot-digit share of week 1; empty copy from the spec), patterns (capped list + View all), habit tiles from existing insight patterns and simple stats (typical payment = median, share to people).
- Tests: heatmap levels, no salary, not settled.
- Commit `feat(insights): your habits screen (#98)`.

## Finish

Docs (`ARCHITECTURE.md` §2/§8 new engine queries, schema v6, routes; `STATUS.md`; `REVIEW_CHECKLIST.md` "insights figures" item), full `npm test`, final whole-branch review on Opus, release APK on the phone.
