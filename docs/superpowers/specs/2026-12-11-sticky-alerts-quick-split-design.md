# Sticky payment notifications and the quick split popup

Date: 2026-12-11. Branch: `feat/sticky-alerts-quick-split`. Decisions: #167, #168, #169, #170, #171.

## Intent

Two owner requests about the payment notifications (#143, #162):

1. **Sticky notifications, swipe means yes.** A payment notification should stay until it is answered. It keeps two buttons, Split and Change category, and swiping it away accepts Fincy's suggested category.
2. **A quick split popup.** Split on a notification today opens the full in-app split page inside the translucent popup (`payment_popup.dart:246`, no sheet surface: the wallpaper and the launcher dock show through, owner screenshot 2026-12-11). It first shows "Loading splits" while three backend calls run. The owner wants a minimal sheet, close to the original "Split with whom" design (`docs/design/fincy-theme/screens/dark-10-split-who.png`) and the app's look. It must open at once and still offer everything Splitwise offers.

## Goals

- Android 14+ (API 34): payment notifications are ongoing, have Split and Change category, and a user swipe applies the suggested category with the Yes rules (#162b).
- Android 13 and older: unchanged (already ongoing on every version, `AlertLayout.kt:26`; three buttons, Yes first).
- The split popup draws its full form on the first frame after the ledger opens, from a saved copy of the split data, and refreshes that copy quietly from the backend (#167). No "Loading splits" text anywhere in the popup.
- Split types (#168): a split amount that may differ from the payment, split equally (with who is in), exact amounts, percentages, shares, adjustments (+/-), "you are owed the full amount", "they are owed the full amount" (they paid, you owe it all), and another person paying.
- The in-app split page offers the same split types (one form, one set of rules: owner's cross-screen consistency rule).

## Non-goals

- Multiple payers (needs a backend schema change; later).
- Itemised splits, receipts, currencies, recurring splits.
- iOS notification changes (iOS payment alerts are unchanged; the iOS popup gets the new sheet through the shared Dart code).
- Contacts search in the sheet (contacts wait on #43 and the legal check, `SECURITY.md:300`).
- Backend changes beyond #171. The API already takes a total, any participant as payer, and per-person paise that must sum to the total (`splits.service.ts:203-217`).

## Anti-goals

- A swipe that writes a category the user did not see: a timeout, a lock-screen action, or an app-side cancel must never accept.
- A popup that looks like a full screen, or shows the phone's wallpaper or dock through the form.
- A saved copy that is silently wrong: a save against stale people must fail with a clear message, never save to the wrong people.
- Storing money amounts or phone numbers of Fincy users in the saved copy.

## Part 1: sticky notifications, swipe = yes

### Behaviour

| Android | Ongoing | Buttons | Swipe |
|---|---|---|---|
| 14+ (API 34) | yes | Split, Change category | applies the suggested category (Yes rules); with no suggestion: dismissed, nothing written |
| 13 and older | yes (as today) | Yes {category}, Split, Change category (as today) | not possible (the OS blocks it) |

On Android 14+ the OS lets the user swipe an ongoing notification away, but not from the lock screen and not with "Clear all". That matches what the owner wants: Clear all leaves the notifications, and the swipe needs an unlocked phone (the same guarantee `setAuthenticationRequired` gives the Yes button today).

### Build

- `AlertLayout.layout(batch, nowMillis, swipeAccepts: Boolean)` stays pure. `swipeAccepts` is `Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE`, decided in `AlertPoster`. When true, a child's actions are Split and Change only, and the child carries `dismissAccept: String?` (the suggested category, or null). When false, actions are as today and `dismissAccept` is null.
- `AlertActions.dismiss(context, txnId, category, clearAtMillis)`: a broadcast to `AlertAcceptReceiver` with a new extra `EXTRA_VIA = "swipe"` and `EXTRA_CLEAR_AT`. Request codes move from `txnId*4+slot` to `txnId*5+slot`, slot 4 = dismiss (today slots 0-3 are all used, `AlertActions.kt:48`).
- `AlertPoster.build` calls `setDeleteIntent` only when `dismissAccept != null`. The group summary never gets a delete intent.
- `AlertAcceptReceiver.onReceive`, for `EXTRA_VIA = "swipe"`, before the existing path:
  - ignore when `KeyguardManager.isDeviceLocked` (defence in depth; the OS should not allow it);
  - ignore when `now >= clearAt - 60 s` (a timeout at IST midnight must never accept, whether or not the OS sends the delete intent on timeout);
  - then the same path as Yes: `AcceptQueue.add`, `cancel` (removes the summary when no child is left), `kickReadAndWait`. Dart applies it through `alert_accepts.dart` with the same re-check (a payment answered meanwhile is skipped).
- App-side cancels (`cancel`, `cancelAll`, `markCleared`) do not send the delete intent (Android sends it only for user dismissals), so a sync never accepts anything.

### The group swipe (#170)

Android 14+ lets the user swipe the collapsed group (the summary) away, and the app cannot block it. It must never confirm anything. The owner picked the guard:

- A child swipe is not queued at once: the receiver records it in a small pending-swipe store (txnId, category, time) and `SwipeSettleWorker` judges it `SWIPE_HOLD_MS = 500` (#172; was 1500) plus 200 ms later (not inside the receiver: Android delivers the broadcasts one at a time, see `COMMON_FOOTSHOTS.md`).
- Two or more child swipes within the hold window are a group dismissal (a group swipe sends every child's delete intent at once; if the OS sends none, nothing is confirmed either): every pending swipe in the window is dropped (nothing queued). Those payments are not re-posted; they stay unsorted in Home's Today deck (#146).
- A group with exactly one payment: a group swipe there is a single swipe, so it is yes. The summary has no delete intent.
- Two deliberate single swipes within 0.5 s count as a group dismissal: nothing is confirmed. Safe failure.
- The owner checks the result on their phone (Android 16) after the build.

### Tests

Kotlin unit tests: the pending-swipe decision as a pure function (`SwipeJudge.decide(pending, groupDeleteAt, now)` → accept ids / drop ids / repost) covering child-then-group, group-then-child, two children, one-child group, a lone child; `AlertLayoutTest` (14+: two actions and `dismissAccept`; 13: three actions and no `dismissAccept`; no suggestion: no `dismissAccept`); the receiver's swipe guard as a pure function (`shouldAcceptSwipe(locked, now, clearAt)`); request codes unique for slots 0-4 across neighbouring ids.

## Part 2: the quick split popup

### Look (approach A, owner picked)

One `FincyBottomSheet` surface over the scrim, at most `PopupTokens.maxHeightFraction` of the screen, sized to its content. Main view:

```
╭──────────────────────────────────╮
│              ───                 │
│ Split ₹1,200 ✎ · Diya Gupta   ✕  │
│ slice · Card · Today, 1:07 pm    │
│ Groups                           │
│ (✓ Flat 302) (Goa trip)          │
│ People                           │
│ (◉ Aditya) (◉ Rohan) (+ Add)     │
│ [ Paid by you · split equally › ]│
│──────────────────────────────────│
│ 3 people · ₹400 each [Save split]│
╰──────────────────────────────────╯
```

- Header: "Split {amount} · {payee}", the payment's source line under it, a close button. The amount has an edit affordance (✎): tapping it turns it into an amount field (default: the payment amount; any positive amount).
- No note field in the popup: the note is the payee label (as today, `_splitArgs`).
- Groups and People chips as today (`FilterChip`, `PersonOrb`). "+ Add" opens the existing inline name and phone fields.
- The "how" line: one tappable row stating the current choice in words ("Paid by you · split equally", "Paid by Aditya · by percentages", "You are owed the full amount"). It opens the How to split step.
- Pinned bottom: a one-line summary ("3 people · ₹400 each", or "You get back ₹800" for unequal types, or the mismatch in error colour) and "Save split".

How to split step (same sheet, back arrow returns to the main view):

```
‹  How to split
Paid by  (You) (Aditya) (Rohan)
[ = ][ ₹ ][ % ][ Shares ][ ± ]
☑ ◉ You      ₹400
☑ ◉ Aditya   ₹400
☐ ◉ Rohan     —
₹0 left                    [Done]
(You're owed the full amount) (Aditya is owed the full amount)
```

- Paid by: You and every picked person on Fincy. People not on Fincy cannot pay (their debts live only on this phone and are always to or from you).
- Type tabs (`FincySegmented` style, icons with semantics labels): Equally (a checkbox per person: who is in), Exact (₹ field per person), Percent (% field per person), Shares (whole-number field per person), Adjust (± ₹ field per person; the rest is split equally).
- Live status line: "₹X left" / "X% left" / "₹X over" in error colour; Done is enabled only when the split adds up.
- Presets, shown only when exactly one other person is in the split (as Splitwise does): "You're owed the full amount" (you paid, their share is the total) and "{name} is owed the full amount" (they paid, your share is the total; only when that person is on Fincy).

### Split rules (pure, `split_math.dart`)

Every type turns into one list of paise per person that sums exactly to the split total, then into the existing request (`payerUserId`, `shares`).

- Equally among the ticked people: `equalShares` (exists; the extra paise go to the first people, the payer first).
- Exact: as typed; must sum to the total.
- Percent: basis points per person, must sum to 100.00%; paise by largest remainder so the sum is exact.
- Shares: whole numbers ≥ 0, at least one > 0; paise by largest remainder.
- Adjust (Splitwise model): every picked person is in the equal part. Each share = (total minus the sum of adjustments) split equally, plus that person's adjustment. The 0 floor applies to each final share; any share below 0 blocks Done.
- People with a 0 share stay out of the request (the server accepts 0, but a 0 row adds nothing).
- Your own share is 0 and someone else paid (#171): allowed when a group is picked (backend change below). Outside a group Done is blocked with "Pick a group to add a split you're not part of".
- A group is picked: every participant and the payer must be in that group (`splits.service.ts:211-213`), so the People chips and the Paid by choices are that group's members (from `groupMembers`), plus people not on Fincy already in that group, as today.
- Payer is not you: the request's `payerUserId` is that person; your share is what you owe them. Then no person not on Fincy may have a share (their entries are always relative to you); the step says so and blocks Done.
- People not on Fincy with a share, payer you: local `PendingEntry` as today; `sent` excludes them as today (`split_form.dart:228-230`).

### Snappy open (#167)

Three changes, each removing a wait:

1. **Saved copy of the split data.** `SplitSnapshot { meId, groups[{id, name, memberCount}], people[{userId, name, orbHue}], groupMembers{groupId: [{userId, name, orbHue}]} }`, no money and no phone numbers, capped at 200 people and 50 groups. Stored as one JSON blob per user in the KeyStore under `split_snapshot_<userId>`, listed in the index so the explicit sign-out and user-switch wipe remove it (with pending people, `local_data.dart:_wipe`). Written whenever `meIdProvider`, `groupsProvider`, `balancesProvider` or `groupDetailProvider` resolve, in the app and in the popup. The split form reads `fresh ?? snapshot`: with a snapshot the form shows at once; the fresh values replace it when they land (chips may change; a picked person who disappeared is dropped from the picks).
2. **No first-ever wait either.** With no snapshot and the network still loading, the form still shows: groups and Fincy people show as three placeholder chips (`FincyCard` tone, no text loader), pending people show at once. A network error keeps today's device-only path (`splitsDeviceOnlyPeople`).
3. **Shell before the ledger.** The popup's launch args gain the amount in paise and the payee title (`[txnId, action, paise, payee]`, the same text the notification already shows). `runPopupEntry` shows the sheet with its header and placeholder chips before `openContainer` finishes, then fills it in. The `_Stage.opening` "Loading splits" panel goes. With the app lock on, the unlock prompt appears over the shell; the shell shows only what the notification already shows.

Stale copy at save time: a server `invalid_members` or `not_connected` answer refreshes the split data and shows "People changed. Check and save again." Nothing is saved to the wrong people.

### Backend change (#171)

`validateParticipants` (`splits.service.ts:203-217`): the `not_a_participant` check moves into the non-group branch. In the group branch the creator must still be a group member (`requireMember`) and every participant must be a member. Balances already work per payer and share rows, so a creator with no row is simply not in that split's balances. The group's expense list shows who added it (`createdBy`) if it does not already. Vitest: a group split by a non-participant member succeeds; the same outside a group fails with `not_a_participant`; a non-member creator still fails. The 100% coverage gate stays.

### In-app split page

Keeps its amount and note fields. Its Equally/Custom segmented control is replaced by the same "how" row and How to split step (as a `FincyBottomSheet` over the page). The old Custom mode is the Exact tab.

### Tests

- `split_math_test.dart`: every type, rounding, sums, zero rows, adjust floor, percent and shares largest remainder, 1 paise totals.
- `split_snapshot_test.dart`: read, write, cap, wipe, corrupt blob reads as empty.
- `split_form_test.dart`: popup host shows the sheet, header, no amount or note fields, form from snapshot with no network, fresh replaces snapshot, every type through to the request body, payer not you, pending people blocked when payer is not you, presets, stale save message; page host gets the same how row.
- `payment_popup_test.dart` / `popup_main_test.dart`: no "Loading splits" text at any stage, shell from args, bad args still close.
- Text scale 1.5 and a 320 dp wide screen (UI_RULES §5).

## Docs to update in the same change

`ARCHITECTURE.md` (alerts and popup, split snapshot), `SECURITY.md` (snapshot storage and wipe, swipe accept and the lock), `UI_RULES.md` §4f (split sheet), `TESTING_CHECKLIST.md` and `REVIEW_CHECKLIST.md` (swipe accept, split types), `COMMON_FOOTSHOTS.md` (request code slots, delete intent on timeout), `docs/superpowers/specs/2026-12-10-payment-alerts-design.md` (sticky line superseded by #169), `STATUS.md`.

## Calls made by Claude (owner can override)

- Android 13 and older keep the Yes button (no swipe possible there).
- The group summary has no delete intent.
- Payer choices exclude people not on Fincy; when someone else pays, people not on Fincy cannot be in the split.
- Presets only for two-person splits, like Splitwise.
- The split amount can be any positive amount, not capped at the payment.
- The saved copy lives in the KeyStore like pending people, without money or phone numbers.
- The shell shows the notification's own text before the app-lock prompt.

- A swipe on a payment with no suggested category just dismisses it (no delete intent); it stays unsorted and reachable in Home's Today deck (#146).
- A split of part of a payment marks the payment handled as a split, as a full split does today (`split_form.dart:279`).
- A picked group limits people and payer to its members; Adjust follows Splitwise (above).

## Left to the builder

Widget structure inside `SplitForm` (one form, two hosts), the exact keys, the placeholder chip look within `UI_RULES.md` tokens, l10n strings (English first, as the other strings are).
