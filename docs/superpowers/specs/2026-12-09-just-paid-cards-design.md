# Just paid cards: design

**Date:** 2026-12-09 · **Status:** for owner approval · **Branch:** `feat/just-paid-cards`
**Decisions:** #135 (sort by payee), #137 (option F with Full view and flip), #138 (card details), #139 (every uncategorised payment gets a card), #140 (one Fincy snackbar with actions). #136 is partly superseded by #139.
**Prototype (the look to match):** `docs/design/categorize/just-paid-full-view.html`. Earlier options: `sort-prototypes.html`, `ask-when-it-matters.html` in the same folder.

## 1. Why

Many payments end up with no category: small shops, unknown UPI IDs and people. Today they sit in "Other" and the user has to open each one to fix it. The owner wants a fast way to sort them: a stack of cards on Home that asks "Food?", answered with one tap or one swipe, and a full-screen view to go through many at once. Once answered, the user's rules and patterns get better, and Fincy learns more about the user (#139).

## 2. Goals, non-goals, anti-goals

**Goals**

- Every uncategorised spend payment, old or new, reaches the user as a card until it is answered.
- One answer sorts every payment to that payee, past and future, unless the user picks "Just this payment" (#135).
- A card shows Fincy's guess when there is one, so most answers are one tap (Yes) or one swipe.
- Any category, including a new one, is reachable from the card without leaving Home.
- Every answer can be undone from the snackbar.
- One Fincy-styled snackbar for the whole app, with an optional action (#140).

**Non-goals**

- No change to how payments are classified when a source exists (merchant list, rules, transfer, scan, pattern, shop-word keyword). Those are not asked about.
- No server or shared registry. Everything stays on the phone.
- No change to the transaction rows in Recent or the Transactions list.
- No notifications or prompts outside the app.

**Anti-goals (a failure even if it works)**

- A card that asks about a payment Fincy already sorted.
- A guess shown as if it were certain. A guess is always a question and always says why.
- A stack that reshuffles while the user is answering.
- Any data leaving the phone.

## 3. Constraints

- `docs/CODING_RULES.md` and `docs/UI_RULES.md` in full: design tokens only (no raw numbers, colours or font sizes in `lib/features` and `lib/widgets`, enforced by `test/app/no_raw_style_test.dart`), every box a `FincyCard`, all text through l10n, light and dark themes, 320 dp width and 200% text, reduced motion, 48 dp touch targets, screen-reader labels.
- 100% line coverage gates on the app and the engine.
- Totals follow the settled snapshot (#115): the new provider waits for `untilSettled(ref)` and the section renders with `whenKept`.
- Tests run on the development machine only: unit and widget tests, no emulator or device (`CODING_RULES.md` §4).

## 4. Approaches

**The screen (decided by the owner).** Twelve prototypes were tried (A to L, then D-then-A and the "ask when it matters" flow). The owner chose F, the "Just paid" card stack on Home, with a Full view and a flipping card (#137, #138).

**Where the question list comes from (Claude's call).**

1. *Engine builds the questions* (chosen): a new `watchCategoryQuestions()` stream on `FincyEngine` groups uncategorised payments by payee, adds the guess and the likely categories, and applies the "later" order. Pure Dart, fully unit-tested, one source of truth that later features (Insights, notifications) can reuse.
2. *App derives them from `ledgerProvider`*: less engine work, but the guess logic and payee grouping would live in widgets, be harder to test, and drift from the rule keys the engine uses.
3. *A persisted queue table*: the engine keeps a table of open questions. Rejected: it duplicates what classification already knows and has to be kept in step on every reclassify.

**The flip (Claude's call).** A small `FlipCard` widget around the card, with the swipe turned off while the back shows. `SwipeDeck` has no flip and stays a swipe-only widget.

## 5. Design

### 5.1 Engine (`mobile/packages/fincy_engine`)

**What gets a card.** A payment is *uncategorised* when, after classification, it is in `LedgerClass.spend`, its `categorySource` is `none`, and it is not excluded and not a member of a clubbed linked group. Credits, transfers, card bills, `needsReview` rows and anything sorted by a source are never asked about. All dates count, including the history import (#139).

**One question per payee.** Uncategorised payments are grouped by the rule key the classifier already uses (`payeeKeyOf`: UPI ID first, then the cleaned payee name, normalised like `normalizeRulePattern`). A payment with no payee and no UPI ID is its own question and can only be answered "Just this payment".

**`CategoryQuestion`** (new public type):

| Field | Meaning |
|---|---|
| `key` | Stable id: the payee key, or `txn:<id>` for a payment with no payee |
| `rulePattern` | The pattern to pass to `upsertRule`; null when there is no payee |
| `txnIds` | The payee's uncategorised payments, newest first |
| `shown` | The `LedgerEntry` of the newest one (the card shows it) |
| `count`, `totalPaise` | How many payments and their total |
| `guess` | A category key, or null |
| `guessReason` | `shopWord`, `person` or `none` |
| `likely` | Four category keys for the chips (see below) |
| `snoozed` | Whether "Later" put it at the back |

**The guess** (new, in `src/classify/guess.dart`; a guess never sets a category):

1. *Guess-only shop words.* A word list wider than the auto-sorting `keywordCategory` (which only covers health, fuel, food and groceries). For example: KIRANA, STORE, MART, GENERAL, PROVISION → groceries; CAFE, DHABA, SWEETS, BAKERY, TIFFIN, RESTAURANT, HOTEL → food; MEDICAL, CHEMIST, PHARMA, CLINIC, HOSPITAL, DENTAL → health; FUELS, PETROL, FILLING → fuel; TRADERS, ENTERPRISES, GARMENTS, FASHION, ELECTRONICS, MOBILE → shopping; SALON, PARLOUR → other; AUTO, CAB, TRAVELS → transport. `guessReason` is `shopWord`. The card says why, e.g. "Name has 'Kirana'".
2. *Looks like a person.* The payee name is two or three alphabetic words with no shop word, or the UPI ID's local part is a 10-digit phone number. Guess `personal_transfer`, reason `person`, "Looks like a person".
3. Otherwise no guess (`none`). The card asks "What was it?" without Yes.

**The likely categories** (four chip keys): the guess first, then (since 2026-12-10, ranked per payment, see ARCHITECTURE.md "Category questions") categories scored from the user's similar past choices and spend pattern, custom categories included, then `food`, `groceries`, `shopping`, `other` to fill. No repeats.

**Order** (owner, #142). Questions not snoozed come first, in two bands: (1) payees with an uncategorised payment in the last 7 days (IST), newest payment first; (2) all other payees, biggest total of uncategorised payments first, then newest. Snoozed questions follow, oldest snooze first. A snooze ends when the payee gets a newer uncategorised payment than the snooze time, so a new payment brings its card back to the front.

**New API on `FincyEngine`**

- `Stream<List<CategoryQuestion>> watchCategoryQuestions()`: follows the ledger like `watchLedger()`.
- `Future<void> snoozeQuestion(String key)`: "Later".
- `Future<void> clearCategory(int txnId)`: removes the user's `category` decision for one payment and reclassifies; used to undo "Just this payment". (Undo of "Always" uses the existing `removeRule(pattern)`.)
- Existing calls do the answering: `upsertRule(pattern, category)` for "Always for {payee}", `setCategory(txnId, category)` for "Just this payment". Both already reclassify, so answered payments drop out of the stream.

**Schema v11.** New table `question_snoozes (key TEXT PRIMARY KEY, snoozed_at INTEGER NOT NULL)` with a v10 → v11 migration and its test. `wipe()` clears it.

### 5.2 App (`mobile/lib`)

**Provider.** `categoryQuestionsProvider` (in a new `features/sorting/`), a stream provider over `watchCategoryQuestions()` that waits for `untilSettled(ref)`. Empty during the first read (`firstReadProvider`).

**Home: "Just paid" section** (`JustPaidSection`). It sits after the Add · swap · Split row and before the month calendar, with `Space.s24` above it. Hidden when there are no questions.

- `SectionHeader`: "Just paid" (`titleLarge`), then on the right "{n} left" (`bodySmall`, `text3`) and a text action "Full view" with an `open_in_full` icon in the accent colour, opening `/just-paid`.
- A `SwipeDeck` of question cards: one `FincyCard` on top with two thinner edges peeking below (the linked deck look), a hint under it, "Swipe right for yes, left for later", shown while two or more are left.
- **Card front:** `TxnTile` (54 dp, with the bundled logo or initial), the payee label, a second line "{bank} · {method} · {time or day}" plus " · {n} payments" when the payee has more than one, and the amount (`AmountText`, spend). A hairline. Then the guess block: a 40 dp lit accent circle with the category icon, a small uppercase tag "Fincy's guess · {reason}" and "{Category}?" (`headlineSmall`, 20/600). Beside it on the right, two pills: **Change** (lit) and **✓ Yes** (accent outline, accent text). They are 36 dp tall with a 48 dp touch target. With no guess: the tag reads "No guess yet", the question reads "What was it?", and only one pill shows, "Pick a category", which flips the card.
- **Swipe** (`SwipeDeck`, existing thresholds and tilt): right = Yes, left = Later (`snoozeQuestion`). The uncovered space shows the guessed category's icon and name in the accent colour with "Every {payee} payment" or "Just this payment" under it on the right swipe, and "Later · Back of the stack" on the left swipe. With no guess, a right swipe springs back with "Pick a category first". `SwipeDeck` needs: per-item right label and icon (`rightLabelOf`, `rightIconOf`), an accent tone for the right preview (today it is the linked silver), and `canSwipe` returning false while a card is flipped.
- **Change** flips the card (`FlipCard`: a 3D turn around the vertical axis; under reduced motion, a cross-fade). The **compact back**:
  - A 48 dp back button, "What was {payee}?" (`titleLarge`) and "−₹389 · Today, 1:12 pm".
  - A search field (lit, radius 16, `search_rounded`), hint "Search or create a category".
  - The four likely categories as chips, two per row: lit, 44 dp high, icon and name. The guess uses the selected (lit teal) style. Tapping a chip answers.
  - Two pills: **+ New category** (opens the editor) and **··· More** (opens the sheet below).
  - A switch row "Use for every {payee} payment", on by default, hidden when there is no payee.
  - Typing in search replaces the chips with up to three matching categories, then a "Create '{text}'" chip when nothing matches exactly. It opens the editor with the name filled in.
  - The back button flips back without changing anything.
- **More** opens the category sheet, extended for everyone (the transaction detail page gets the same improvements): the title "Choose a category", a line "For {payee} · −₹389 · {date}", a new search field, "Always for {payee} / Just this payment", the list of every category with radios and the guess marked "Fincy's guess", and "New category" last. It returns the existing `CategoryChoice`. The scope picked here also updates the card's switch.
- **New category** opens `showCategoryEditor` with a new optional `initialName`. Saving creates the category and answers the card with it.

**Answering** (same on Home and in Full view):

- "Always for {payee}" → `upsertRule(rulePattern, category)`. "Just this payment" (or no payee) → `setCategory(shown.id, category)`.
- The card flies off to the right, and the next one comes up.
- Snackbar: "{payee} is {Category}. Every {payee} payment from now on." or "This {payee} payment is {Category}.", with **Undo**. Undo runs `removeRule(pattern)` or `clearCategory(txnId)`. A category the user just made is kept.

**Full view** (`/just-paid`, `Routes.justPaid`, `JustPaidPage`):

- `FincyScaffold`. Top bar only: a 48 dp round close button, a progress line (`surface3` track, accent fill with its glow; answered ÷ the count when the page opened) and "{n} left" (`labelMedium`, `text2`).
- The deck is a snapshot taken when the page opens, so answers never reshuffle it (as in the linked review). New questions that arrive meanwhile wait until the page is reopened.
- **Card front** (one tall `FincyCard`; the upper part scrolls when the text is large):
  - Centred: a 72 dp `TxnTile`, the payee (`titleLarge`) and the hero amount with dimmed paise.
  - Detail rows: When; Paid from as "{bank} ••{last4} · {method}"; Source (the shortened source label, e.g. "Bank SMS").
  - "View original SMS" (Android, when an SMS source is found; reuses `sourceSmsProvider` and `showOriginalSmsSheet`).
  - "{payee} this month · ₹X · N payments".
  - Pinned at the bottom: the guess block, then a centred row of two 48 dp pills, **Change** and **✓ Yes**, equal width.
- **Card back** (Change): the full picker inside the card: back button and title, search, "Always / Just this payment" with its note, every category as list rows with radios, and New category.
- A hint under the deck. When the last card is answered: "All caught up", "{n} payments sorted. Fincy will sort new payments to these payees the same way.", and a primary "Back to Home".
- Shared parts to pull out of `transaction_page.dart` into public widgets: the hero (tile, payee, amount), `_DetailRow`, `_ViewOriginalSms`, `_PayeeMonth`. The detail page then uses the same widgets.

**Snackbar** (#140). `showFincySnack(messenger, message, {String? actionLabel, VoidCallback? onAction})`:

- Floating, lifted as today (`ShellTokens.snackLift`, capped at 15% of the screen).
- A lit card: `surface2` to `surface` gradient, hairline ring, top-edge light, radius `Radii.small`, and a soft shadow so it reads above content.
- Text: `bodyMedium`, `text` colour, at most 3 lines. The action is an accent text button with a 48 dp target.
- Shown for 4 s, or 6 s when it has an action. Screen readers announce it as today.
- Every `showSnackBar` / `SnackBar(` in `lib/` goes through this helper: 10 calls already do, and 6 files do not (`app/app.dart`, `features/profile/settings_extra_pages.dart`, `list_pages.dart`, `profile_frame.dart`, `email_section.dart`, `features/splits/invite_page.dart`). A test fails if `SnackBar(` appears outside `fincy_snack.dart`.

### 5.3 Strings (new l10n keys, English)

"Just paid", "{n} left", "Full view", "Fincy's guess · {reason}", "No guess yet", "What was it?", "{category}?", "Yes", "Change", "Pick a category", "Pick a category first", "Later", "Back of the stack", "Every {payee} payment", "Just this payment" (exists), "Use for every {payee} payment", "What was {payee}?", "Search or create a category", "Create “{name}”", "New category" (exists), "More", "Choose a category" (exists), "For {payee} · {amount} · {date}", "Fincy's guess" (row marker), "Name has “{word}”", "Looks like a person", "{payee} is {category}. Every {payee} payment from now on.", "This {payee} payment is {category}.", "Undo", "Swipe right for yes, left for later", "All caught up", "{n} payments sorted. Fincy will sort new payments to these payees the same way.", "Back to Home", "{payee} this month · {amount} · {n} payments", screen-reader labels for the close button, the progress line ("{answered} of {total} sorted") and the deck actions.

### 5.4 Docs to update with the build

- `UI_RULES.md`: a new §4e "Just paid cards and Full view", plus the snackbar rule.
- `ARCHITECTURE.md`: the new engine API, `CategoryQuestion`, the guess step and schema v11.
- `STATUS.md`, plus `REVIEW_CHECKLIST.md` and `TESTING_CHECKLIST.md`: a new "category questions" area.
- `COMMON_FOOTSHOTS.md`: always use `payeeKeyOf` for the question key, never `spendGroupKey`. They differ: `spendGroupKey` prefers the merchant and the name, and does not collapse spaces.

## 6. Testing

**Engine** (unit tests, 100% coverage):
- Only source-none spend rows become questions; credits, transfers, excluded rows and clubbed members never do.
- Grouping by `payeeKeyOf`; a payment with no payee is its own question.
- Each guess path: shop word, person name, phone-number UPI, none.
- The likely categories, including custom ones and the fill.
- Order: the 7-day band newest first, then the rest by total, snoozed after, and a snooze ending when a new payment arrives.
- A rule and `setCategory` remove questions; `clearCategory` brings one back.
- The v10 → v11 migration, and `wipe()`.

**App** (widget tests with `pumpFincy` and `shell_harness`, 100% coverage):
- The section hides when empty and during the first read.
- The header count and Full view link.
- Yes with each scope calls the right engine method.
- Right and left swipes; the blocked right swipe with no guess.
- Flip and back. Under reduced motion, the cross-fade.
- Search with matches and with Create, which opens the editor pre-filled.
- The More sheet with search and the guess marker.
- Undo for "Always" and for "Just this payment".
- The Full view: progress, snapshot, done state, close.
- The original SMS row only on Android with a source.
- The snackbar's look and action, and the no-raw-SnackBar test.
- Every screen at 320 dp, 200% text, the light theme, a long payee name and a ₹99,99,99,999 amount.


## 7a. Settled after the builder check

Answered by the code:

- **Personal transfer as a guess is only a label.** A user category or a user rule wins before the transfer mark (`classifier.dart:244-248`). A spend payment put under `personal_transfer` stays `LedgerClass.spend`, stays in totals, and counts in the "most used" chips. Yes on a person guess does not make a transfer.
- **The rule matches what the question grouped.** `rulePattern` is the question key: the normalised UPI ID when the payee has one, else the normalised payee name. Rules match exactly on the normalised pattern, UPI ID first and then name (`rules.dart:45-47`), in the same order as `payeeKeyOf`. One side effect: a name rule also sorts payments that carry a UPI ID and the same name, which are a separate question. Those questions disappear too, which is the wanted result. The plan starts with a test that pins this down.
- **Snackbars.** Two of the six direct calls use a custom duration (`app/app.dart` 10 s, `email_section.dart`). `showFincySnack` gets an optional `duration`; everything else is a message plus an optional action.

Claude's calls (the owner can override):

- **Leaving a payee alone for good** is the answer "Other". It becomes a rule like any answer and the card goes away. There is no separate dismissed state, so schema v11 only adds `question_snoozes`.
- **"Just this payment" on a payee with several payments** answers that one payment. The payee stays a question with one payment fewer, and its next card shows the next newest payment. The card's second line already says "· {n} payments", so this is visible.
- **"Later" in the same session.** Home follows the live list, so a snoozed card goes to the back and comes round again after the others. Full view works on its snapshot: "Later" moves the card to the end of the snapshot. The progress line counts cards answered out of the cards in the snapshot. A "Just this payment" answer counts as one card. The payee's remaining payments come back the next time Full view opens.
- **Back to Home** pops when Full view was pushed from Home, and goes to `/` otherwise.
- **Flip state** is not kept across rotation or resume. The card shows its front again.

## 7. Left to the builder

- The exact guess word list and the person-name rule details, kept in one tested place.
- Token names for the new sizes (pill height, guess circle, flip duration), added to the theme files.
- Whether `FlipCard` lives in `lib/widgets/` (likely) and how `SwipeDeck` gets the per-item preview without breaking the linked review.

## 8. Owner answers

- The order above: the last 7 days first, then the biggest totals (#142).
- The section keeps the title "Just paid", even though it also holds old payments from the import (#142).
