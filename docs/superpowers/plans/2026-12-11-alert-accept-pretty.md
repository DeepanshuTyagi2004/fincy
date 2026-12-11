# Payment notifications: stay dismissed, Yes button, new look (Implementation Plan)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** A payment notification the user swiped away never comes back; each payment notification gets a third button that accepts the suggested category without opening the app; the notifications look polished.

**Architecture:** Native (`android/.../alerts/`) draws what Dart sends in `AlertBatchMsg`. The Yes button is a broadcast to a non-exported receiver. The receiver cancels the notification at once, stores `(txnId, category)` in a small native queue (SharedPreferences, no text), and kicks the background read (`Schedules.kickRead`). Every leased catch-up on the Dart side (`CatchUp._leasedNow`) first takes the queue over Pigeon and applies each answer with the deck's rules, then syncs alerts as it does today.

**Tech stack:** Flutter/Riverpod, Pigeon (`mobile/pigeons/platform_contract.dart`), Kotlin, NotificationCompat.

**Spec (short design):** owner request on 2026-12-11: "the dismissed notification by the user should not come back, and give a 3rd button in notification. so that user can accept the suggested category. and if possible make the notification prettier it is too simple right now". Root cause of the first item, seen on the owner's phone (Android 16): Fincy had a group summary (`id=-1`, `GROUP_SUMMARY`) posted with no children. `AndroidAlertPort.post` rebuilds the summary on every sync, even when the batch has no new child and the user dismissed every child. Children are already posted once (`notifiedAt`). The details below are Claude's calls (autonomous mode), recorded as decision #162.

## Global Constraints

- Coverage gates: 100% for `mobile/` and `packages/fincy_engine`. `no_raw_style_test`: tokens only. Every string goes in `lib/l10n/app_en.arb` (run `flutter gen-l10n`).
- Pigeon: edit `mobile/pigeons/platform_contract.dart`, then regenerate with the command in its header. Never hand-edit `contract.g.*` / `Contract.g.kt`.
- Privacy (#6, SECURITY.md): native code never logs or stores notification text. The accept queue stores only the txnId and the category key.
- The receiver is `android:exported="false"`. Its PendingIntent is `FLAG_IMMUTABLE`. Each (payment, button) pair gets its own request code.
- Yes applies exactly what the Home Today deck's right swipe applies with its default scope:
  - payment already sorted and the category equals `p.category` → `markHandled(id, HandledHow.yes)`;
  - else, when `p.question.rulePattern != null` → `upsertRule(pattern, category, handledTxnId: id)`;
  - else → `setCategory(id, category)`.
  Share the code with `answerToday`; do not copy it.
- Stale guard: an accept applies only while the payment is still one of today's unhandled payments (`engine.alertPlan(...).show`) and `todayAnswerOf(p) == category`. Otherwise drop it silently; the payment stays in the Today deck.
- Masked amounts (`maskAmountsProvider`) stay masked in every notification field.
- Verification is unit and widget tests only: no emulator (CODING_RULES §4).

## Review Focus

1. The user swipes away all of today's notifications, then a catch-up runs with no new payment: nothing is posted (no summary-only notification).
2. The user swipes away child A, then payment B arrives: only B (plus the summary) shows; A does not come back.
3. Yes is tapped while the app is open and unlocked, while it is locked, and while it is killed: the category lands, the Today deck updates, and the notification is gone at once.
4. Yes on a payment the user already handled in the app (stale): nothing is written and nothing crashes.
5. Yes is tapped twice quickly, or on two payments: each payment is applied once (queue dedup by txnId).

---

### Task 1: Dismissed stays dismissed + new look (native presentation)

**Files:**
- Modify: `mobile/pigeons/platform_contract.dart` (`PaymentAlertMsg`), regenerate.
- Modify: `android/.../alerts/AlertLayout.kt`, `AlertPoster.kt`.
- Create: `android/app/src/main/res/drawable/ic_stat_fincy.xml`, `res/values/alert_colors.xml`, `res/values-night/alert_colors.xml`.
- Modify: `mobile/lib/features/alerts/alert_text.dart`, `lib/l10n/app_en.arb`.
- Test: `android/app/src/test/kotlin/com/fincy/fincy/AlertLayoutTest.kt`, `mobile/test/features/alerts/alert_text_test.dart`.

**Interfaces (produces):**
- `PaymentAlertMsg` new fields:
  - `int occurredAtMillis`
  - `String subText` (the category label)
  - `String badgeLetter` (the payee's first letter, upper-case; `₹` when there is no payee)
  - `int badgeArgb` (the category colour for `Brightness.light` from `CategoryPalette`/`categoryColor`; the accent when there is none)
- `AlertLayout.shouldPostSummary(postingChildren: Int, activeChildren: Int): Boolean`. True when either count is > 0.

- [ ] Kotlin test `summaryPostsOnlyWithAChild`: `shouldPostSummary(0,0) == false`, `(1,0) == true`, `(0,2) == true`.
- [ ] `AndroidAlertPort.post`: count active TAG children (`manager.activeNotifications`, tag `pay`, id != SUMMARY_ID). Post the summary only when `shouldPostSummary(layout.children.size, active)`.
- [ ] Look, for every child:
  - small icon `ic_stat_fincy`: a white-on-transparent 24dp vector of the bright dots of `site/assets/fincy-logo.svg` (the `#F4F4F5` and `#5CC8B2` circles, scaled to the 24 viewport);
  - `setColor(fincy_alert_accent)`: `#0A7363` in `values`, `#5CC8B2` in `values-night`;
  - `setWhen(occurredAtMillis)` with `setShowWhen(true)`;
  - `setSubText(subText)`;
  - `setLargeIcon(bitmap)`: a 96px circle in `badgeArgb` with `badgeLetter` centred in white bold, drawn with Canvas;
  - `BigTextStyle` with the body.
  The summary uses the same small icon and colour. The public version uses the same small icon and colour.
- [ ] Dart `alert_text.dart`:
  - title `"{amount} to {payee}"` (new ARB `alertTitle`);
  - body: sorted → `alertSortedAs` "Sorted as {category}"; unsorted with a guess → `alertLooksLike` "Looks like {category}"; no guess → the existing `alertNotSorted`. The time leaves the body (it is in the header now).
  - Fill the four new fields.
  - Tests cover all three body variants, masked amounts, the badge letter for a payee and for no payee, and `occurredAtMillis`.
- [ ] Run `flutter test test/features/alerts/` and `cd android && ./gradlew :app:testDebugUnitTest --tests '*AlertLayoutTest*'`. Commit.

### Task 2: Yes button (accept the suggested category)

**Files:**
- Modify: `mobile/pigeons/platform_contract.dart`:
  - `PaymentAlertMsg` gets `String? acceptLabel` and `String? acceptCategory`;
  - new `class AlertAcceptMsg { int txnId; String category; }`;
  - HostApi gets `@async List<AlertAcceptMsg> takeAlertAccepts();`.
  Regenerate.
- Create: `android/.../alerts/AcceptQueue.kt`, a pure queue over a small `KeyValue` interface, in the same style as `NotificationQueue` and tested the same way.
- Create: `android/.../alerts/AlertAcceptReceiver.kt`.
- Modify: `AlertActions.kt`, `AlertLayout.kt`, `AlertPoster.kt`, `AndroidManifest.xml`, the Kotlin host implementation of HostApi.
- Modify: `mobile/lib/features/today/answer_today.dart` (extract the shared write), `mobile/lib/app/catch_up.dart`, `mobile/lib/features/alerts/alert_text.dart`, `lib/l10n/app_en.arb`.
- Test: `AlertLayoutTest.kt`, new `AcceptQueueTest.kt`, `test/app/catch_up_test.dart` (or a new `test/features/alerts/alert_accept_test.dart`), `alert_text_test.dart`, `test/features/today/...` (existing deck tests must stay green).

**Interfaces:**
- `ACTION_ACCEPT = "accept"`. With an accept, the child's actions are `[accept, split, change]` in that order; with none, `[split, change]`. Request codes use 4 slots: `txnId * 4 + slot`, with body 0, split 1, change 2, accept 3.
- `AcceptQueue`:
  - `add(txnId: Long, category: String)` replaces any earlier entry for the same txnId;
  - `takeAll(): List<Pair<Long,String>>` returns the entries and clears the queue.
- `AlertAcceptReceiver.onReceive`:
  - read the extras `txnId` and `category`;
  - ignore an id <= 0 or a blank category;
  - `AcceptQueue.add`;
  - cancel `TAG`/`txnId`, and cancel the summary when no child is left (reuse `AndroidAlertPort.cancel`);
  - `Schedules.kickRead(context)`.
- Dart `Future<void> writeTodayAnswer(FincyEngine engine, TodayPayment p, String category, {required bool always})`. It holds the three-way rule from Global Constraints and returns how the answer was written, so `answerToday` keeps its snack and undo. `answerToday` calls it.
- Dart `Future<bool> applyAlertAccepts(Ref ref)`:
  - `takeAlertAccepts()`, then `alertPlan(now)`;
  - for each accept: find `p` in `show`; skip it when it is missing or `todayAnswerOf(p) != category`;
  - otherwise `writeTodayAnswer(engine, p, category, always: p.question.rulePattern != null)`;
  - return true when anything was written.
  Call it at the start of `CatchUp._leasedNow` before `body()`, inside the try, wrapped so a failure never fails the read. When it wrote, make the existing "wrote" signal true, so the headless run calls `ledgerChangedElsewhere` (check `live_inbox.readBackground` for how "wrote" is computed).
- `alert_text.dart`: set `acceptCategory = todayAnswerOf(p)`, and `acceptLabel = alertYes(categoryLabel)` = "Yes, {category}". Both are null when `todayAnswerOf(p)` is null.

- [ ] Write failing tests:
  - `AcceptQueueTest`: add/take/dedup, take on empty;
  - `AlertLayoutTest`: the three actions in order with an accept, two without;
  - Dart: `applyAlertAccepts` applies a sorted yes (`markHandled` yes), applies a guess with a rule pattern (a rule plus handled), applies a guess without a pattern (`setCategory`), skips a stale one, skips a missing id, and a throwing host does not fail the catch-up;
  - `alert_text`: accept fields present or absent.
- [ ] Implement, regenerate Pigeon and l10n, run the targeted tests, commit.
- [ ] Docs in the same commit:
  - ARCHITECTURE (the alert accept path);
  - SECURITY / GOOGLE_PLAY_COMPLIANCE only if they list receivers or exported components;
  - TESTING_CHECKLIST: device check "Yes on a notification with the app killed".
