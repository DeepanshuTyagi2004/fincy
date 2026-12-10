# Home order, Just paid window and month warning: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Reorder Home, limit Just paid to this and the 2 previous IST months, and add a shared "uncategorised payments" line to every screen that shows a past period. The line opens a period-limited Full view.

**Architecture:**
- The engine's `watchCategoryQuestions` gains an optional period filter.
- An app provider family keyed by period serves three things: the Just paid window, the line's count and the period Full view.
- One `UncategorisedLine` widget sits pinned under each screen's header.

**Tech Stack:** Flutter, Riverpod, GoRouter, the pure-Dart `fincy_engine` (Drift), l10n ARB.

**Spec:** `docs/superpowers/specs/2026-12-10-month-warning-design.md` (decisions #154-#158).

## Global Constraints

- **Coverage:** 100% line coverage for `mobile/lib` and the engine package.
- **Style:** no raw numbers or colours in UI code; tokens only (UI_RULES, raw-style test).
- **Strings:** every user string in `app_en.arb`. Never `dart format` generated files (`*.g.dart`, `l10n/gen`).
- **IST:** all month and day bounds are IST (`istMonthStartUtc`, `istMonthRangeUtc`, `istDaysFrom`). A period is `({DateTime fromUtc, DateTime toUtc})`, half-open.
- **Uncategorised rule:** exactly the Just paid card rule, `_isUncategorised` in `category_questions.dart`. Do not fork it.
- **Agents:** run only their own test files, one `flutter test` process at a time. No emulator, device or app. No subagents. The controller runs the full suite once at the end.
- **Commits:** end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Branch `feat/home-order-month-warning`.

## Review Focus

1. **IST month change while the app is open:** the Just paid window moves, with no stale cards from the dropped month.
2. **Free user:** the line never counts or opens payments outside the Free window, and there is no line on locked Calendar months.
3. **Count matches deck:** the line's count equals the number of payments the period deck covers, including the "every payment" rule answers that clear several payments at once.
4. **The line at zero:** hidden, and it disappears live when the last card of the period is answered in the Full view and the user comes back.
5. **Across years:** a period label and the route params across a year end ("Nov 2025–Jan 2026"; `from=2025-11-01&to=2026-02-01`).

---

### Task 1: Engine period filter, Just paid window, Home order

**Files:**
- Modify: `mobile/packages/fincy_engine/lib/src/classify/category_questions.dart`, `mobile/packages/fincy_engine/lib/src/engine.dart` (`watchCategoryQuestions` ~863-900).
- Modify: `mobile/lib/features/sorting/sorting_providers.dart`, `mobile/lib/features/home/home_page.dart` (~422-452).
- Test: the engine tests for category questions and the engine; `mobile/test/features/sorting/` providers; `mobile/test/features/home/home_page_test.dart`.

**Interfaces:**
- Produces:
  - `typedef Period = ({DateTime fromUtc, DateTime toUtc})`, exported by the engine.
  - `Stream<List<CategoryQuestion>> watchCategoryQuestions({DateTime Function()? now, Period? period})`.
  - `buildCategoryQuestions(..., Period? period)`: it keeps only entries with `fromUtc <= occurredAt < toUtc` before grouping. The learning profile still uses all history.
  - App: `periodQuestionsProvider` (StreamProvider.autoDispose.family<List<CategoryQuestion>, Period>), with the same settled pattern as `categoryQuestionsProvider`.
  - App: `uncategorisedCountProvider` (Provider.autoDispose.family<AsyncValue<int>, Period>), the sum of `count`.
  - App: `justPaidPeriod(DateTime nowUtc) -> Period`: from `istMonthStartUtc(nowUtc, monthsBack: 2)` to the start of next IST month.
- `categoryQuestionsProvider` now watches `justPaidPeriod(now)` and is invalidated at the next IST midnight (reuse the Today midnight timer pattern in `today_providers.dart`).

- [ ] Engine test: entries on 31 Aug 23:59 IST, 1 Sep 00:00 IST and 30 Nov, with period Sep 1 to Dec 1 IST. Only the last two are counted. A payee with payments both in and out of the period gets a question whose `count`/`txnIds` hold only in-period payments.
- [ ] Engine test: `period: null` keeps today's behaviour, so existing tests pass unchanged.
- [ ] Implement the engine filter. Run the engine tests.
- [ ] App test: on 10 Dec 2026, `justPaidPeriod` = [1 Oct 2026 00:00 IST, 1 Jan 2027 00:00 IST). On 15 Jan 2027 it starts 1 Nov 2026.
- [ ] App test: Just paid shows no card for a payment dated 30 Sep 2026 when now is 10 Dec 2026.
- [ ] App test: Home section order is month calendar, Today, Just paid, then the rest (by vertical position of each section key).
- [ ] Implement the providers and the Home order. Run the touched tests. Commit.

### Task 2: Period Full view, route and the shared line

**Files:**
- Modify: `mobile/lib/app/routes.dart`, `mobile/lib/app/router.dart` (~273-277), `mobile/lib/features/sorting/just_paid_page.dart`.
- Create: `mobile/lib/features/sorting/uncategorised_line.dart`, plus a period-label helper in `mobile/lib/app/format.dart` (or next to the line).
- Modify: `mobile/lib/l10n/app_en.arb`.
- Test: `mobile/test/features/sorting/uncategorised_line_test.dart`, `just_paid_page_test.dart`, router tests.

**Interfaces:**
- Consumes: Task 1 `Period`, `periodQuestionsProvider` and `uncategorisedCountProvider`.
- Produces:
  - `Routes.justPaidIn(Period p) -> String`: `/just-paid?from=YYYY-MM-DD&to=YYYY-MM-DD`, IST dates, `to` exclusive.
  - The router parses these. A bad or missing date falls back to the Home window.
  - `JustPaidPage({String? questionKey, Period? period})`: with a period, it watches `periodQuestionsProvider(period)` and its title names the period.
  - `UncategorisedLine({required Period period})`: renders nothing while loading, on error or at 0. Otherwise it shows a warning icon, "N payments in {label} not categorised", and a "Categorise" action that pushes `Routes.justPaidIn(period)`. It is one line, wrapping on large text.
  - `String periodLabel(AppLocalizations l10n, Period p)`:
    - a whole single IST month gives "Nov 2026";
    - whole months in one year give "Sep–Nov 2026";
    - whole months across years give "Nov 2025–Jan 2026";
    - anything else gives a date span such as "3–20 Nov 2026".

- [ ] Label tests for the four shapes above, including across a year end.
- [ ] Route test: the round trip of `justPaidIn` gives the same period, including Nov 2025 to Feb 2026. A bad `from` opens the Home window.
- [ ] Line tests:
  - hidden at 0, while loading and on error;
  - at count 1 the singular copy, at count 14 the plural;
  - tapping Categorise pushes the route;
  - the line hides live when the count drops to 0.
- [ ] Full view test: with a period, only that period's cards show, and the title names the period.
- [ ] Implement. Run the touched tests. Commit.

### Task 3a: Place the line on Calendar, Transactions and Save more

**Files:**
- Modify: `mobile/lib/features/calendar/calendar_page.dart` (header ~110-143), `mobile/lib/features/transactions/transactions_page.dart` (header :105, filter :58, `freeHistoryStartUtc` in `transaction_filter.dart`), and the Save more page (header :46; period from `lastCompleteIstMonth`).
- Test: each page's test file.

**Interfaces:**
- Consumes: Task 2 `UncategorisedLine(period:)`.
- **Placement:** directly under the screen header, outside the scroll view, so it stays put.

- [ ] Calendar:
  - shows the line for the month on show when it has an uncategorised payment;
  - none when there are none;
  - none on a month locked for Free;
  - swiping months updates the line.
- [ ] Transactions:
  - the line for "Last month", and for a from/to range starting before this IST month;
  - none for any, week, or this month;
  - for Free, the period is clipped to the Free window.
- [ ] Save more: the line for the last complete IST month.
- [ ] Implement. Run the touched tests. Commit.

### Task 3b: Place the line on Compare, Habits and Trends

**Files:**
- Modify: `mobile/lib/features/insights/compare_page.dart` (header :193, tabs :41-43; past-side periods from `compare_periods.dart` ~107-118), the Habits page (header :40; window from `insights_providers.dart` ~164-167), and `trends_page.dart` (header :51; 12 months from `premium/trends_data.dart` ~17-26).
- Test: each page's test file.

**Interfaces:**
- Consumes: Task 2 `UncategorisedLine(period:)`.
- **Placement:** directly under the screen header, outside the scroll view.

- [ ] Compare: the line covers the past side of the active tab, changes when the tab or custom range changes, and is hidden at 0.
- [ ] Habits: the line covers its window.
- [ ] Trends: the line covers its 12 months.
- [ ] Implement. Run the touched tests. Commit.

### Task 4: Docs

- [ ] ARCHITECTURE.md: the period filter, the providers, the route and the shared line.
- [ ] UI_RULES.md: the Home order, and where the line goes.
- [ ] STATUS.md: the session log entry.
