# Splits redesign: build the owner's picks into the app

Date: 2026-12-12. Branch: `feat/splits-full`. Decisions: #184 (outline buttons), #185 (picks). Source designs: `docs/design/splits/prototype.html` (clickable, "Chosen" set) and the canvas linked in `docs/design/splits/README.md`. The prototype is the visual reference; the app keeps its own tokens and components (`docs/UI_RULES.md`).

## Intent

The owner reviewed every split screen as options and picked one per screen. Build the picks into the Flutter app so the app matches the chosen prototype screens, with the same behaviour the app already has.

## What changes (per screen)

1. **Splits tab (B, changed).**
   - Keep a balances hero: net with you, plus "Owed to you" and "You owe".
   - Keep the slim invites banner.
   - Below them, a `FincySegmented` with two tabs: **Groups** and **Overview**. There is no All tab and no People tab.
   - **Groups:** the group list (avatar, name, members, your balance in the group); empty state as today.
   - **Overview:**
     - One row per person, Fincy users and phone-only people alike, with the net between you ("Rohan owes you ₹820" / "You owe Priya ₹420").
     - Under each row, the breakdown by group and one-to-one ("Flat 302 · +₹560", "Just you two · −₹120").
     - Tapping a row opens that person's page.
     - Order: largest amount first.
   - The header + still opens the drawer for a manual split, and "New group" stays as today.
2. **Entry points:** unchanged (Home owed chip, Add/Split, + chooser, invites banner, swipe-to-split A, transaction "Your share" card).
3. **Split drawer (C, changed): three steps, Who → How → Details,** with a step header and a progress line.
   - **Who** has two sections.
     - **Groups:** single choice, search field, ordered by usage.
     - **People:** search field, ordered by usage.
     - Choosing a group fills People with that group's current members, all selected; each can be deselected.
     - Choosing no group lets the user pick people freely, from people they split with plus "Add person" (the Add person A sheet).
     - Pending (not on Fincy) people show "Not on Fincy yet", and picking one shows the needs-to-join line with Invite (#177).
     - Next is enabled when at least one other person is picked.
   - **How:** How B plus the quick-choice cards (below).
   - **Details:** amount (prefilled, editable), date, note, photos (max 4), then Save split.
   - The payment header ("Split ₹517 · Blinkit" and the meta line) shows on every step. Back goes to the previous step; closing keeps today's behaviour.
   - The same drawer is used in-app and in the notification popup (host popup keeps its compact height cap).
4. **How (B + quick cards).**
   - With exactly 2 people in the split, four 2×2 selectable cards sit at the top:
     - You paid, split equally / Rohan owes ₹258.50
     - You are owed the full amount / Rohan owes ₹517
     - Rohan paid, split equally / You owe ₹258.50
     - Rohan is owed the full amount / You owe ₹517
   - A selected card has a teal ring and glow and a teal sub-line. The sub-lines are computed from the real total, in paise.
   - Below them, "More ways": How B, which is:
     - payer orbs ("Who paid?");
     - small text tabs: Equal, Exact ₹, Percent, Shares, Adjust;
     - per-person rows with an amount field and a lock (locked rows keep their value; the rest rebalance);
     - a meter above Done: "Adds up to ₹517.00 ✓" or "₹12.00 left", in error colour when over.
   - The math stays `split_math.dart` (integer paise, largest remainder).
5. **Add person: A** (today's sheet, already refined). **Invite to Fincy: B.**
   - Header: person, number, "Not on Fincy yet".
   - Four round outline channel tiles: SMS, WhatsApp, Email, Copy. WhatsApp is selected by default if installed, else SMS.
   - An editable message box, prefilled.
   - One primary outline "Send on {channel}", and a "More ways" text button that opens the share sheet.
   - Email uses `mailto:` with the body; Copy copies and shows the snackbar.
6. **Group page: A** (today's, refined by U7). Align with the board:
   - the orbit hero with the avatar in the centre;
   - "You get back"/"You owe" with per-person chips;
   - a compact members card (orb grid; "Invited, waiting" dimmed with a dashed ring);
   - expense rows with "your share" on the right;
   - a bottom bar with "Split a bill" (primary) and "Settle up" (secondary).
7. **New group: B with search.**
   - One screen:
     - a big avatar orb (tap to add a photo);
     - an inline name input;
     - "Who's in?" with a search field over an orb grid of people the user splits with, ordered by usage, each with a check;
     - non-Fincy people dimmed with "Invite";
     - tiles for "Contacts" and "Number" (the Add person flows).
   - One primary outline "Create and invite {n}"; it reads "Create group" when n = 0.
8. **Invites inbox:** as designed and as built (accept or reject cards, "Waiting for them" with Cancel).
9. **Person page: A.**
   - One big figure with a caption ("Rohan owes you"); the name is in the header.
   - "Splits with Rohan", with a group tag on each row ("Flat 302", "Just you two").
   - Primary outline "Settle up".
   - Non-Fincy people keep the Invite to Fincy action.
10. **Split detail: B (receipt).**
    - A receipt card: centred title and amount, a perforated divider with side notches, a "Paid by" line, dotted-leader share lines, and a total.
    - A photo strip.
    - Three round outline icon buttons with labels: Edit (teal), Share (white: shares a text summary via the share sheet), Delete (red, confirm).
    - A deleted split shows "Deleted by {name}" and no actions.

## Data needed

- **Overview breakdown:** a new backend endpoint, `GET /v1/balances/breakdown` (below).
- **Phone-only people:** come from the device-only pending store, as today. They have one part, "Only on your phone".
- **Usage order:** the split snapshot (#167) gains a use count per group or person id, next to `lastUsedAt` (Task 6). Sort by count desc, then lastUsedAt desc, then name. The count is incremented on every saved split for the group and for each person.

### Wire contract (new)

```
GET /v1/balances/breakdown -> [{ userId, name, orbHue, netPaise,
                                 parts: [{ groupId: string|null, groupName: string|null, netPaise }] }]
```

- Sign: positive means they owe the caller.
- Zero nets and zero parts are dropped.
- People are sorted by |netPaise| desc.
- A part with `groupId: null` is one-to-one splits and settlements.
- Deleted accounts are kept, as in `/v1/balances` (the debt is real and the totals must agree). Groups that were deleted keep their parts, named by their last name, because the debts are still real.
- Requires auth. There is no rate limit beyond the global one.

## Non-goals

- No change to split rules, money math, push or invites.
- Light theme follows tokens; it is not separately designed.

## Constraints

- Follow `docs/UI_RULES.md`: FincyCard lit surfaces, tokens only, 48 dp targets, both themes, 320 dp and 200% text.
- Outline buttons (#184).
- All existing tests are kept or updated for the new structure.
- Coverage stays 100% (app, engine, backend).
- Never reformat `mobile/lib/platform/contract.g.dart`.

## Addendum: settle with a payment (#187)

Wire contract (backend and app agree exactly):

```
POST   /v1/settlements   body + occurredOn?: "YYYY-MM-DD" (IST day, default today, not future, >= 2000-01-01), note?: string <= 200
                         -> 201 SettlementDto
GET    /v1/settlements?groupId=|withUserId=&before=&limit=  -> { items: SettlementDto[], nextBefore: string|null }
                         (newest first by occurredOn, createdAt, id; limit default 20, max 50; one of groupId/withUserId required;
                          groupId requires current membership; withUserId lists settlements between caller and that user, any group)
DELETE /v1/settlements/:id  -> 204 (recorder or counterpart; 404 otherwise); balances, summary and breakdown exclude deleted
SettlementDto = { id, groupId|null, fromUserId (who paid), toUserId (who received), withUserId (the other party from the
                  caller's view, null when the caller is not a party), direction: "paid"|"received"|null (FROM THE CALLER'S VIEW,
                  null when the caller is not a party), paise, occurredOn: "YYYY-MM-DD", note|null, createdBy, createdAt, deleted: bool }
GET ?groupId= lists every settlement in the group (all current members see them, like group expenses); ?withUserId= lists
only settlements between the caller and that user.
Push: settlement deleted -> kind "settlement" to the counterpart, body "{actor} removed a ₹{amount} settle-up".
```

App and engine:
- The settle page has "Pick a payment": suggested payments (UPI or bank payments whose counterparty or UPI ID matches the person's name, or any payment in the right direction in the last 30 days, the best matches first), plus search across all payments. Picking one prefills the date and the amount = min(payment amount, open balance with that person); the user can change the amount (1 paisa up to the payment's amount) to use only part of the payment (#188).
- After a successful POST, `engine.setSettlementLink(txnId, settlementId: id, settled: Paise)` stores a UserDecision `settlementLink` with value `<paise>:<settlementId>` (one per payment; 0 < paise <= payment amount). For a linked credit only `settled` is excluded from income (the effective amount drops by it; the rest stays income); a linked debit stays spend. `clearSettlementLink(txnId)` and `txnForSettlement(settlementId)` mirror the split-share API.
- Payments that are already linked, or already split, are not offered.
- Group and person histories list settlements beside splits, ordered by date. A settlement row opens a settlement detail sheet (receipt style like Split detail B) showing who paid whom, the amount, the date, the note and, on this phone, the linked payment (tap to open it). It has Delete (with confirm; clears the link).
