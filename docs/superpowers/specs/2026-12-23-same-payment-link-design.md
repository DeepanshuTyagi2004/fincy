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
- The kept payment keeps its own values. Blanks (payee, UPI ID, reference, account, credit hint, category, note, self-transfer mark) come from the copy, and so does the bank when the kept one names none (typed in, or a payment app). Bank and account are one pair: no account is taken from another bank's reading, and no bank from a reading with another account. It shows the sources of both.
- Linking confirms the payment is real: a kept payment waiting in review counts, unless both were "not a payment".
- The copy leaves every list, count, total, budget, insight, export, balance check and alert. An old link or alert to the copy opens the kept payment.
- Snack: "Linked. Counted once." with Undo. More › **Not the same payment** on the kept payment brings back every copy.
- A payment read three times: each extra copy can be linked. A kept payment with copies can itself become a copy; undo restores that too.
- Deleting the email payments (Gmail unlink) deletes for good a copy whose messages are all emails; its messages stay on the kept payment, unless that one was typed in and has no other copy with messages. A typed entry is never deleted by it.
- The cash part of a split (#203) can be neither.

## Mechanism (Claude's call)

- One `user_decisions` row on the copy, kind `samePayment`, value JSON: `{"kept": id, "events": [ids], "filled": {column: [before, written]}, "decisions": {kind: value}}`, plus when they apply `"lifted"` (the "not a payment" linking removed) and `"typed": true` (the kept row was typed in: by its events it no longer looks so; the mark goes with the link). No schema change.
- Each link has its own `decidedAt` second (stepping back while another has it): undo tells the decisions a link copied by it.
- The first message on the kept row that says a credit hint becomes the value before of the link that filled one, so undo leaves it: messages store no hint.
- Linking moves the copy's `txn_events` to the kept row, so sources, re-reads, statement matching and balance checks work unchanged. The blanks filled, the bank among them, and the decisions copied are written on the kept row and recorded.
- `events` holds only the messages that came to the copy itself. Those of its own copies stay in their links, so each message is in one link at most, and one in no link came to the row it is on. What a copy brought is its own `events` and those of every copy under it.
- Undo moves back what the copy brought, and clears a copied decision only while it is unchanged. A filled value that is unchanged stays when a copy still linked or a message on the kept row says the same; else the row takes what one of those has instead (the bank judged before the account, which has to fit it and comes from the same reading when that one names it); else the value before returns. The link that backs a value takes over the record, so its own undo puts the value before back. The payments above the kept row are judged the same way, as they may have the value from it.
- A typed row has no messages of its own, so one that joined it belongs to its copies. On undo it stays while another copy that brought messages is linked; else it goes with the undone copy if that one brought messages; else it stays. So a hand-added copy never receives one, and the last undo of a copy with messages leaves the typed row empty. The same holds up a chain, when the typed row is itself a copy. The copy it goes to fills its blanks and its bank from it, as at ingest: when all its own messages leave the bank open, it takes the bank and the account of the message together.
- A later message joins a kept payment by any reading of it. Ingest judges the payment shown under each account its readings name and each payee its messages name. What one reading leaves blank the others fill, so a blank is never why another real payment joins, and the label of a typed entry is no payee. The time is that of the kept row, a copy or an SMS of it, whichever is nearest. When no reading joins the message but one says to hold it beside the payment, it is held. The companion and generic SMS checks and the re-read of a guess do the same.
- A message or statement line that joins a typed row only fills its blanks, never its label, time or method; the bank of an open alert counts as a blank. What it fills is recorded in the link of a copy that has messages, so undo restores the typed row. A credit hint the message says is kept there too (`"hint"`, since messages store none), and goes to the copy that takes the message, as does an alert held beside the typed row. On any other kept row, a message that joined by a copy's account does not mix its bank or account with the row's own.
- A `twin:<id>` that names a copy means the payment that copy counts as, and nothing when that is the row itself.
- The email delete judges a copy by its own `events` and what would join it on undo. All emails: the copy goes, its own copies move up to the payment above, and its emails stay there, or go too when that is a typed row with no message-bearing copy left. An email copy that a later SMS or notification depends on (it joined the typed row) stays linked. What the copy filled on a typed row is then judged as on undo; any other row keeps the emails and what they say. Category, note and the lifted "not a payment" stay: they are the user's own answers for this payment. Typed entries under a deleted email payment are unlinked and then linked to each other, so they stay one payment (two that both carry a split stay apart).
- Undoing all links of a payment is one transaction, direct copies first.
- The copy has no `txn_classification` row and is skipped by every reader of `transactions`. Statement matching reads its day: a line may carry the kept payment's day or a copy's. It judges the account the same way: the kept row and every copy under it are read by their own bank, account and messages, each message that came to the kept row later is read by the bank and account it names, and one on the statement's account is enough. What a link filled does not count as a row's own, and readings that fit each other are read as one account with the evidence of all, so a typed entry or a payment app's notification with no bank never makes the payment fit another bank's statement. The bank of a bank app's alert with no account is open (#226) and gives way to the bank of a reading that is sure.
