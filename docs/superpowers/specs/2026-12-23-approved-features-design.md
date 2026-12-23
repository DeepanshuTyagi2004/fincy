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
