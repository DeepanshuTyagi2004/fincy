# Same payment link: design

Approved by the owner on 2026-12-23. Items marked "Claude's call" were decided in autonomous mode.

## Why

Fincy joins the SMS, email and notification of one payment by itself. When that misses, one payment is in the ledger twice and counts twice. The user needs a way to say "these are the same payment", and to take it back.

## Goals

- From a payment's page, the user links another payment as a copy of it. The payment then counts once, everywhere.
- The link can be undone; both payments are then as they were.
- The link survives re-reads, rescans and new parser bundles. A later message about the payment joins it.

Non-goals: copies with different amounts or directions; Fincy suggesting duplicates. Anti-goal: a wrong tap that loses a real payment.

## Approaches

1. **Reversible link (chosen):** the copy stays stored, hidden, with what is needed to undo.
2. Merge and delete the copy: simpler, but a wrong tap cannot be undone.
3. "Not a payment" on the copy: no new code, but the copy stays visible and later messages can still make duplicates.

## Behaviour

- More › **Same as another payment** opens a sheet of payments with the same amount and direction within 7 days, nearest first. Each row opens its payment (#130); its link button picks it.
- Kept is the opened payment, except (first rule that separates them wins): the one with a split, settle-up or clubbed group; the one that is not "not a payment"; the one a message made (over a hand-added entry).
- When both have a split, settle-up or clubbed group, nothing changes and Fincy says to remove one first.
- The kept payment keeps its own values. Blanks (payee, UPI ID, reference, account, credit hint, category, note, self-transfer mark) come from the copy. It shows the sources of both.
- Linking confirms the payment is real: a kept payment waiting in review counts, unless both were "not a payment".
- The copy leaves every list, count, total, budget, insight, export, balance check and alert. An old link or alert to the copy opens the kept payment.
- Snack: "Linked. Counted once." with Undo. More › **Not the same payment** on the kept payment brings back every copy.
- A payment read three times: each extra copy can be linked. A kept payment with copies can itself become a copy; undo restores that too.
- The cash part of a split (#203) can be neither.

## Mechanism (Claude's call)

- One `user_decisions` row on the copy, kind `samePayment`, value JSON: `{"kept": id, "events": [ids], "filled": {column: value}, "decisions": {kind: value}}`. No schema change.
- Linking moves the copy's `txn_events` to the kept row, so sources, re-reads, statement matching and balance checks work unchanged. The blanks filled and the decisions copied are written on the kept row and recorded.
- Undo moves back the recorded events still on the kept row, and clears a filled value or copied decision only while it is unchanged.
- The copy has no `txn_classification` row and is skipped by every reader of `transactions`.
