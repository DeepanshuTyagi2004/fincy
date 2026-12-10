# Home order, Just paid window and month warning: design

Date: 2026-12-10. Decisions #154, #155, #156, #157, #158.

## Why

The owner wants Home to focus on recent money: the month calendar first, then today's payments, then Just paid for recent months only. Older uncategorised payments still need a way in, at the moment the user looks at that period. Otherwise its numbers are quietly incomplete.

## Goals

- **Home order (#154):** header, month total card, Add/Split row, then the month calendar, then Today's transactions, then Just paid, then the rest (links, Recent).
- **Just paid window (#155):** Just paid (the Home section and Full view) asks only about uncategorised payments from this IST month and the 2 months before it. Today's payments stay out until the next IST day (#146, unchanged). The window moves at IST month change.
- **Month warning (#156, #158):** one shared line, pinned under the screen header (it does not scroll away). It reads like "⚠ 14 payments in Nov 2026 not categorised · Categorise".
  - It shows only when the period the screen shows has at least one uncategorised payment.
  - It hides while loading, on error, and at zero.
- **Categorise (#157):** opens the Just paid Full view limited to that period. The line disappears by itself once the count reaches zero.

## Non-goals

- No change to how a card is answered, to the "every payment" rule scope, or to Today's section.
- No warning on Insights or Budgets (current month only, covered by Home).
- No warning on months a Free user cannot see.

## Anti-goals

- A warning that shows on a screen whose period has no uncategorised payment.
- A count that disagrees with the deck it opens.

## Definitions

- **Uncategorised payment:** exactly the Just paid card rule (`_isUncategorised` in `category_questions.dart`). That is: spend, `categorySource == none`, not excluded, not a clubbed member, not today (IST).
- **Period:** `({DateTime fromUtc, DateTime toUtc})`, half-open `[from, to)`, IST day bounds.
- **Count:** the sum of `CategoryQuestion.count` over the period's questions. It is the same query as the deck, so they cannot disagree.

## Approaches

- **A. Shared line plus an engine window (picked).**
  - `watchCategoryQuestions` takes an optional period.
  - One app provider family per period feeds three things: the line's count, the period Full view, and the Just paid window.
  - One `UncategorisedLine` widget is placed by each screen under its header.
- **B. Built into `FincyScreenHeader`.** Rejected: Insights, Budgets and Trends use other headers, and the header would start loading data.
- **C. A count in the month summary.** Rejected: it serves single-month screens only, so Compare, Habits and Trends would get no line.

## Where the line goes, and its period

| Screen | Period shown | Notes |
|---|---|---|
| Calendar | the month on show | none for months locked for Free (#122) |
| Transactions | the date filter's range, when it starts before this IST month (Last month, or a from/to range) | clipped to the Free window for Free users |
| Compare | the past side of the active tab (last month, same days last month, average3/6, last year, custom) | |
| Save more | the last complete IST month | |
| Habits | its window (2 months back to now) | |
| Trends | its 12 months | Premium only |

**Label:** one month reads "Nov 2026". A span reads "Sep–Nov 2026" (or "Nov 2025–Jan 2026" across years). A part-month or custom range uses the date span.

## Full view for a period

- **Route:** `Routes.justPaidIn(period)` builds `/just-paid?from=YYYY-MM-DD&to=YYYY-MM-DD` (IST dates, `to` exclusive).
- **Page:** `JustPaidPage` takes an optional period. With one, it watches the period's questions instead of the Home window, and its title names the period. Everything else is the same deck. Closing returns to the screen that opened it.

## Left to the builder

- Exact copy and tokens (UI_RULES).
- Where the shared period-label helper lives.
- Test structure.
