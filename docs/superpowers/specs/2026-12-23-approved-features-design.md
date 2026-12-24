# Approved features from the new design

Date: 2026-12-23. Branch: `feat/approved-features`. The owner said yes to each feature (decision #231). This covers what they do in the app as it looks today. The new look (#232) is separate and comes later, so each feature keeps its logic apart from its layout.

## A. Calculator in every amount field

**Goal:** the user can add up a bill without leaving Fincy.

- One shared piece: `AmountCalc` (pure Dart: keys in, sum text and paise out) and `showAmountCalculator(context, {initialPaise, maxPaise})`, a Fincy bottom sheet that returns paise, or null when closed.
- Keys: 0 to 9, `.`, backspace, `÷ × − +`. There is no `=` key: the total is always live. A sum line shows what was typed. Usual precedence (× and ÷ before + and −). Integer arithmetic only: values are paise, division rounds half up to a paisa. A trailing sign is ignored. Dividing by zero, a total of zero or less, or a total above the field's limit disables Done and says why.
- Every amount entry gets a calculator button with a label for screen readers: add expense and income keypad, split amount, per-person exact amounts in "How", settle-up amount, budget amount. Not for percent or shares.
- The returned value fills the field exactly as if it had been typed, so existing validation still applies.

Approaches: an inline keypad replacing the system keyboard everywhere (closest to the design, but a large layout change that the new look will redo); arithmetic typed into the field (the number keyboard has no signs on iOS); **a shared sheet behind a button** (chosen: one widget, no layout change, reused later).

## B. The 10 second wait comes before the split form

**Goal:** a free user learns about the wait or the limit before filling in a form, not after. Limits do not change (#65): splits 1 to 3 are free, 4 and 5 wait 10 seconds, 6 and later need Premium.

- Backend: `GET /v1/splits/allowance` answers `{ step: 'open' | 'wait' | 'limit', splitsToday }`, counted on the IST day with the same constants and Premium check as saving. Saving still enforces everything; this is only advice.
- App: a new split asks for the allowance first. `open` shows the form. `wait` shows the existing countdown, then the form, which keeps the ticket and sends it when saving. `limit` shows the existing limit page. Closing the wait closes the split. Editing never asks.
- If the answer does not come within 2 seconds, or fails, or the server is older and has no such route, the form opens and the wait appears on save, as today. The same fallback covers a refused ticket (a new day, another phone).
- Applies to the drawer, the full page and the payment popup.

Approach not taken: counting splits on the phone. It would be wrong with two devices and for splits saved offline.

## C. Settling with several payments and part cash

- One settle-up on the server, as today: one total, one `POST /v1/settlements`. The server never learns which payments were used (#187), so no backend change.
- On the phone, any number of payments can carry a link to that settle-up, each with the part used. One payment can serve several settle-ups while something of it is left. The decision value grows from `<paise>:<settlementId>` to a comma separated list of the same; old values read unchanged and no schema change is needed.
- Engine: `setSettlementLinks(settlementId, {txnId: paise})` writes all links in one transaction and rejects any part that is zero, negative or more than what is left. `payments for a settlement` returns all of them. `clearSettlementLinks(settlementId)` removes only that settle-up's parts.
- Cash and "not in Fincy" parts are only described in the note and count toward the total.
- More than is due: the user chooses to carry it on the balance, count only what is due, or say what the rest was for (goes into the note).
- Deleting a settle-up releases every linked payment, on this phone and on a push from the other person.

## D. Custom budgets

- New encrypted local table `custom_budgets`: id, name, amount in paise, period (`week` from Monday, `month`, `dates` with first and last IST day), categories (list), payees (list of payee keys), created. Schema version 16 with a migration, a schema snapshot and an upgrade test. Existing category and overall budgets keep their table.
- Spending counts exactly as budgets do today (effective spend, own share of splits, no transfers). A payment counts once if it matches any chosen category or payee.
- Premium, like category budgets. Dates may lie in the future. A past dated budget stays visible as finished.

## E. Photos

Already in the app: one photo per group and up to four per split. Only the screens change (cover photo or random silk; the pile). The silk colour of a group is picked at random when it is created and kept on that phone; without a stored colour it is derived from the id, so it never changes by itself.

## F. Bank request with a masked sample

- Off by default behind a build flag (`FINCY_BANK_SAMPLE`), until the privacy policy and the Data safety form say so. With the flag off nothing changes in what is sent.
- The user pastes (or types) one bank message into a field, sees exactly what will be sent, and must tick to include it. The app does not pick or read a message for them. Masking happens on the phone: every digit becomes `0`, links, emails and UPI IDs become placeholders, and words that are not on an allow list of banking words become `Xxxx`. A listed word that is also a name or surname (`will`, `bal`, `date`, `kotak`, ...) survives only in its banking sense and never right after to, from, by or dear; a month name survives only inside a date. A code or login message is refused, including one whose "do not share" warning is followed by digits. Nothing is stored on the phone.
- Backend: optional `sample` (at most 500 characters). No sender code is sent. The server refuses a sample with any digit other than 0, an `@` or a link (`http`, `www`, `://`, or a dot, also `。`, with no space before the next letter). Deleted with the account, and after 180 days.

## G. The Mono look

Source of truth: `docs/design/mono/picks/<id>.ink.jpg` and `.paper.jpg`, drawn from the owner's picks (`choices.txt`), with exact markup in `docs/design/mono/studio/screens/*.js`, sizes in `kit.css` and `parts-css.js`. Sample data there is not real; the app's own data, wording rules, states and logic stay. See the plan for how it is built.
