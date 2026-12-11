# Sticky Payment Notifications and Quick Split Popup Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Payment notifications on Android 14+ keep Split and Change category and turn a single swipe into "yes" (group swipes guarded), and the Split button opens a small sheet that draws at once from a saved copy and supports Splitwise split types.

**Architecture:** Kotlin alerts get a delete intent per child, judged by a pure `SwipeJudge` after a 1.5 s hold. Dart gets pure split math (`split_math.dart`, `split_request.dart`), a KeyStore-backed `SplitSnapshot`, a `splitDataProvider` that serves fresh-or-saved data, a How to split step, and a compact popup layout of the one `SplitForm`. The popup launch args carry amount and payee so a shell sheet shows before the ledger opens. Backend: one rule moves in `validateParticipants`.

**Tech Stack:** Flutter (Riverpod, Material), Kotlin (Android NotificationCompat, BroadcastReceiver), Pigeon 27.3.0, Node/Express 5 + MikroORM + Vitest.

**Spec:** `docs/superpowers/specs/2026-12-11-sticky-alerts-quick-split-design.md` (decisions #167-#171 in `docs/DECISIONS.md`).

## Global Constraints

- Read `docs/CODING_RULES.md`, `docs/UI_RULES.md` (UI tasks), `docs/SECURITY.md` (Tasks 1, 3, 5, 9) and `docs/COMMON_FOOTSHOTS.md` before coding.
- Coverage gates stay at 100%: app (`mobile/`), engine, backend. Every new line is covered.
- `flutter analyze --fatal-infos` clean; `npm --prefix backend run typecheck` clean.
- Branch on `Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE`, never a bare 34.
- Money is integer paise everywhere; percentages are basis points (10000 = 100%).
- New user-facing strings go in `mobile/lib/l10n/app_en.arb` (then `flutter gen-l10n`), English copy exactly as written in this plan.
- Design tokens only (`Space`, `Opacities`, `FincyDurations`, `context.fincyColors`); no raw numbers for spacing or colours.
- `SWIPE_HOLD_MS = 1500`; clear-at guard margin `60_000` ms; snapshot caps 200 people, 50 groups.
- The saved copy never holds money amounts or phone numbers.
- Do not launch an emulator, device or the app (`CLAUDE.md`). Run only the task's own test files; the controller runs full suites.
- Regenerate the Pigeon contract with `cd mobile && dart run tool/gen_contract.dart` after any edit to `mobile/pigeons/platform_contract.dart`; commit the three generated files.

## Review Focus

1. **Large text and small phones:** at text scale 1.5 on a 320 dp wide screen, the sheet scrolls, and Save split stays visible above the keyboard while an amount field is focused. Test in Task 8.
2. **Amount edited after a non-equal type is set:** the How row and the status line recompute against the new total. Exact values over the new total show "₹X over" and block Save; they are not silently rescaled. Test in Task 7.
3. **Saved copy names a person the server no longer accepts:** a save answered `invalid_members` or `not_connected` shows "People changed. Check and save again.", refreshes the split data, and writes no local `PendingEntry`. Test in Task 8.
4. **A swipe delete intent fires at or after the clear time, or on a locked phone:** nothing is queued. Test in Task 3.
5. **A popup intent from before the upgrade** (two args, no amount or payee): the popup still opens, with a shell that has no header text. Test in Task 9.

---

### Task 1: Backend: group splits by a member who is not in the split (#171)

**Files:**
- Modify: `backend/src/modules/splits/splits.service.ts:203-217` (`validateParticipants`)
- Modify: `mobile/lib/features/splits/splits_models.dart` (`Expense` gains `createdBy`)
- Modify: the group detail expense row (find it via `GroupDetail.expenses` usage in `mobile/lib/features/splits/`)
- Test: `backend/test/modules/splits/splits.test.ts`, the group page test under `mobile/test/features/splits/` (`group_person_test.dart`)

**Interfaces:**
- Produces: server accepts `POST /v1/splits` with `groupId` where the caller is neither payer nor share holder; `Expense.createdBy: String` on mobile.

- [ ] **Step 1: Write failing backend tests** in `splits.test.ts`:
  - `group split added by a member outside the split succeeds`: A creates group {A, B, C}; A posts `{groupId, paise: 1000, payerUserId: B, shares: [{B, 500}, {C, 500}]}` → 201; group balances show C owes B 500, A has no balance row from it.
  - `non-group split by a non-participant still fails`: same body without `groupId`, all connected → 400 `not_a_participant`.
  - `group split by a non-member still fails`: D not in the group → 403/404 as `requireMember` answers today (assert the existing status and code).
- [ ] **Step 2: Run** `npm --prefix backend test -- test/modules/splits/splits.test.ts` (Postgres via Docker must be up). Expected: the first test FAILS with 400 `not_a_participant`.
- [ ] **Step 3: Implement.** Move `if (!participants.includes(userId)) throw new HttpError(400, 'not_a_participant');` into the `input.groupId === undefined` branch, before `existingUserIds`. Group branch unchanged otherwise.
- [ ] **Step 4: Run** the same command. Expected: PASS; then `npm --prefix backend run test:coverage` (or the repo's coverage script, see `backend/package.json`) shows 100%.
- [ ] **Step 5: Mobile "Added by".** `Expense.fromJson` reads `createdBy` (the server already returns it, `splits.service.ts:148`). In the group page expense row, when `createdBy` is neither the payer nor in `shares`, the subtitle appends `l10n.splitsAddedBy(name)` = `"Added by {name}"` (name from the group's members; omit if unknown). Test in `group_person_test.dart`: `expense added by a non-participant shows Added by`.
- [ ] **Step 6: Run** `cd mobile && flutter test test/features/splits/group_person_test.dart`. Expected: PASS.
- [ ] **Step 7: Docs.** `docs/ARCHITECTURE.md` splits section: one line on #171. `docs/SECURITY.md` splits section: the non-group rule remains and why.
- [ ] **Step 8: Commit** `feat(splits): let a group member add a split they are not part of (#171)`.

### Task 2: Android: Split and Change only on 14+, delete intents, request codes

**Files:**
- Modify: `mobile/android/app/src/main/kotlin/com/fincy/fincy/alerts/AlertLayout.kt`
- Modify: `mobile/android/app/src/main/kotlin/com/fincy/fincy/alerts/AlertActions.kt`
- Modify: `mobile/android/app/src/main/kotlin/com/fincy/fincy/alerts/AlertPoster.kt:32-47, 77-122`
- Test: `mobile/android/app/src/test/kotlin/com/fincy/fincy/AlertLayoutTest.kt`, new `AlertActionsTest.kt` (pure request-code test)

**Interfaces:**
- Produces:
  - `AlertLayout.layout(batch: AlertBatchMsg, nowMillis: Long, swipeAccepts: Boolean): AlertLayout`
  - `AlertSpec` new fields: `dismissAccept: String? = null`, `clearAtMillis: Long = 0L`
  - `AlertActions.requestCode(txnId: Long, slot: Int): Int` = `(txnId * 5 + slot).toInt()`; slots: 0 body, 1 split, 2 change, 3 accept, 4 swipe.
  - `AlertActions.swipe(context, txnId: Long, category: String, clearAtMillis: Long): PendingIntent` (broadcast to `AlertAcceptReceiver`, extras `EXTRA_TXN_ID`, `EXTRA_CATEGORY`, `EXTRA_VIA = "via"` = `VIA_SWIPE = "swipe"`, `EXTRA_CLEAR_AT = "clearAt"`)

- [ ] **Step 1: Failing tests** in `AlertLayoutTest`:
  - `onFourteenAChildHasSplitAndChangeAndASwipeAccept`: alert with acceptLabel/acceptCategory "food", `swipeAccepts = true` → actions `[split, change]`, `dismissAccept == "food"`, `clearAtMillis == batch.clearAtMillis`.
  - `onFourteenNoSuggestionMeansNoSwipeAccept`: no acceptCategory → `dismissAccept == null`.
  - `belowFourteenKeepsYesFirstAndNoSwipe`: `swipeAccepts = false` → `[accept, split, change]`, `dismissAccept == null`.
  - `theSummaryNeverCarriesASwipeAccept` (both values of `swipeAccepts`).
  - Existing tests: pass `swipeAccepts = false` where they call `layout`.
  - `AlertActionsTest.requestCodesNeverCollide`: for ids 1..50 and slots 0..4 all codes distinct.
- [ ] **Step 2: Run** `cd mobile/android && ./gradlew :app:testDebugUnitTest --tests 'com.fincy.fincy.AlertLayoutTest' --tests 'com.fincy.fincy.AlertActionsTest'`. Expected: FAIL (compile errors on the new parameter and fields).
- [ ] **Step 3: Implement** `layout(..., swipeAccepts)`, the new spec fields, `requestCode`, `swipe`. `AlertPoster.post` passes `Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE`. `build` calls `setDeleteIntent(AlertActions.swipe(...))` when `dismissAccept != null`; the summary gets no delete intent.
- [ ] **Step 4: Run** the same command. Expected: PASS.
- [ ] **Step 5: Commit** `feat(alerts): Split and Change only on Android 14+, swipe delete intents (#169)`.

### Task 3: Android: the swipe receiver and the group guard (#169, #170)

**Files:**
- Create: `mobile/android/app/src/main/kotlin/com/fincy/fincy/alerts/SwipeJudge.kt` (pure)
- Create: `mobile/android/app/src/main/kotlin/com/fincy/fincy/alerts/PendingSwipes.kt` (SharedPreferences store, same pattern as `AcceptQueue`, own prefs file `fincy_alert_swipes`, one lock)
- Modify: `mobile/android/app/src/main/kotlin/com/fincy/fincy/alerts/AlertAcceptReceiver.kt`
- Test: new `SwipeJudgeTest.kt`, `PendingSwipesTest.kt`

**Interfaces:**
- Consumes: Task 2 extras and constants.
- Produces:
  - `data class Swipe(val txnId: Long, val category: String, val atMillis: Long)`
  - `object SwipeJudge { const val SWIPE_HOLD_MS = 1500L; fun accepts(locked: Boolean, now: Long, clearAt: Long): Boolean; fun decide(all: List<Swipe>, now: Long): Verdict }`
  - `data class Verdict(val accept: List<Swipe>, val drop: List<Swipe>)`: only mature swipes (`atMillis <= now - SWIPE_HOLD_MS`) appear in it; younger ones are left for their own receiver.
  - `PendingSwipes.of(context)`: `add(swipe: Swipe)`; `settle(now: Long): Verdict` (under the store's lock: read all, `SwipeJudge.decide(all, now)`, remove every swipe in the verdict and any swipe older than `now - 2 * SWIPE_HOLD_MS`, return the verdict).

- [ ] **Step 1: Failing tests** in `SwipeJudgeTest` (`H = SWIPE_HOLD_MS`):
  - `acceptsOnlyUnlockedBeforeClearTimeMinusAMinute`: `accepts(false, clearAt - 60_001, clearAt)` true; `accepts(false, clearAt - 60_000, clearAt)` false; `accepts(true, 0, clearAt)` false.
  - `aLoneMatureSwipeIsAccepted`: swipe at t, `now = t + H` → accept it.
  - `aYoungSwipeIsLeftAlone`: swipe at t, `now = t + H - 1` → empty verdict.
  - `twoSwipesInsideTheHoldAreBothDropped` (a group swipe): swipes at t and t + 1000, `now = t + 1000 + H` → drop both.
  - `twoSwipesFurtherApartAreBothAccepted`: t and t + H + 100 → accept both.
  - `threeSwipesInARowAreAllDropped`: t, t + 10, t + 20.
  - `PendingSwipesTest`: `add` then `settle` round trip; `settle` twice never returns the same swipe; old leftovers are pruned.
- [ ] **Step 2: Run** `cd mobile/android && ./gradlew :app:testDebugUnitTest --tests 'com.fincy.fincy.SwipeJudgeTest' --tests 'com.fincy.fincy.PendingSwipesTest'`. Expected: FAIL (classes missing).
- [ ] **Step 3: Implement.** `decide`: a mature swipe is dropped when any other swipe in `all` lies within `SWIPE_HOLD_MS` of it (either side); otherwise accepted. A one-payment group swipe is a single swipe, so it is accepted (#170). Receiver, `EXTRA_VIA == VIA_SWIPE`: if `!SwipeJudge.accepts(KeyguardManager.isDeviceLocked, now, clearAt)` return; else `PendingSwipes.add`, then inside `goAsync` sleep `SWIPE_HOLD_MS`, `settle(now)`, and for each accepted swipe run the existing Yes path (`AcceptQueue.add`, `cancel`, `kickReadAndWait`). Dropped swipes need nothing else: they stay unsorted in Today (#170). A broadcast without `EXTRA_VIA` is the existing Yes button: unchanged.
- [ ] **Step 4: Run** the same command plus `--tests 'com.fincy.fincy.AcceptQueueTest'`. Expected: PASS.
- [ ] **Step 5: Docs.** `docs/COMMON_FOOTSHOTS.md`: request-code slots (`txnId*5+slot`), a group swipe sends every child's delete intent, the clear-time guard. `docs/SECURITY.md` near `:288`: the swipe writes only while unlocked (OS rule plus `isDeviceLocked` check). `docs/TESTING_CHECKLIST.md` and `docs/REVIEW_CHECKLIST.md`: swipe = yes on 14+, group swipe confirms nothing, Android 13 keeps Yes. `docs/superpowers/specs/2026-12-10-payment-alerts-design.md:99-102`: one line "Superseded by #169 and #170".
- [ ] **Step 6: Commit** `feat(alerts): a single swipe says yes, a group swipe confirms nothing (#169, #170)`.

### Task 4: Split math for every split type

**Files:**
- Modify: `mobile/lib/features/splits/split_math.dart`
- Create: `mobile/lib/features/splits/split_plan.dart`
- Test: `mobile/test/features/splits/split_math_test.dart` (create if missing; else add)

**Interfaces:**
- Produces:
  - `enum SplitType { equal, exact, percent, shares, adjust }`
  - `class SplitPlan { const SplitPlan({this.type = SplitType.equal, this.payerId = 'me', this.out = const {}, this.inputs = const {}}); final SplitType type; final String payerId; final Set<String> out; final Map<String, int> inputs; SplitPlan copyWith(...) }`. `out` = ids ticked off in Equally. `inputs`: exact → paise, percent → basis points, shares → weight, adjust → signed paise.
  - `List<int> apportion(int total, List<int> weights)`: largest remainder, ties to the earlier index; sums exactly to `total`; all-zero weights → all zero.
  - `class SplitCalc { final List<int>? shares; final int left; final SplitUnit unit; final bool negative; }`, `enum SplitUnit { paise, basisPoints, none }`. `shares` non-null only when the split adds up and no share is negative. `left` = target − sum in `unit` (positive: left, negative: over).
  - `SplitCalc computeSplit({required int total, required List<String> ids, required SplitPlan plan})`: `ids[0] == 'me'`.

- [ ] **Step 1: Failing tests** (exact values):
  - equal 1000 among me, a, b → `[334, 333, 333]`; with `out: {'b'}` → `[500, 500, 0]`; all out → `shares == null`.
  - exact `{me: 300, a: 700}` of 1000 → `[300, 700]`; `{me: 300, a: 600}` → `shares null, left 100, unit paise`; `{me: 300, a: 800}` → `left -100`.
  - percent `{me: 3333, a: 3333, b: 3334}` of 100 → `[33, 33, 34]` (sum 100); `{me: 5000, a: 4000}` → `left 1000, unit basisPoints`.
  - shares `{me: 1, a: 2}` of 1000 → `[333, 667]`; all zero → `shares null, unit none`.
  - adjust `{a: 200}` of 1000 among me, a → `[400, 600]`; `{a: -700}` of 1000 among me, a → `negative true, shares null`.
  - `apportion(1, [1, 1, 1]) == [1, 0, 0]`; `apportion(0, [1, 2]) == [0, 0]`.
- [ ] **Step 2: Run** `cd mobile && flutter test test/features/splits/split_math_test.dart`. Expected: FAIL (undefined names).
- [ ] **Step 3: Implement** in `split_math.dart` (`apportion`, `computeSplit`) and `split_plan.dart` (types). Equal uses `equalShares` over the ticked ids, with zeros for `out`.
- [ ] **Step 4: Run** the same command. Expected: PASS, 100% of the new lines covered (`flutter test --coverage` on the file).
- [ ] **Step 5: Commit** `feat(splits): split math for equal, exact, percent, shares and adjust (#168)`.

### Task 5: The request builder and its rules

**Files:**
- Create: `mobile/lib/features/splits/split_request.dart`
- Test: `mobile/test/features/splits/split_request_test.dart`

**Interfaces:**
- Consumes: `SplitPlan`, `computeSplit` (Task 4); `SplitRequest`, `Share` (`splits_repository.dart`, `splits_models.dart`); `PendingEntry`, `pendingIdPrefix` (`pending_people.dart`).
- Produces:
  - `enum SplitBlock { notAddingUp, pendingNeedsYouAsPayer, zeroShareNeedsGroup, nobody }`
  - `class SplitDraft { final SplitRequest? server; final List<PendingEntry> local; final SplitBlock? block; }`
  - `SplitDraft buildSplitDraft({required int total, required List<String> ids, required List<int>? shares, required String payerId, required String? meUserId, required String? groupId, required String? note, required DateTime at})`

- [ ] **Step 1: Failing tests:**
  - payer me, Fincy a and pending p (`'p-1'`), shares `[400, 300, 300]` → server `paise 700`, `payerUserId meUserId`, shares `[{me 400}, {a 300}]`; local `[PendingEntry(p-1, 300)]`.
  - zero rows dropped: shares `[500, 500, 0]` → server shares exclude the 0 row.
  - payer a, includes a pending person with a share → `block pendingNeedsYouAsPayer`, `server null`.
  - payer a, my share 0, `groupId null` → `block zeroShareNeedsGroup`.
  - payer a, my share 0, `groupId 'g1'` → server with `payerUserId a`, no me row.
  - shares null → `block notAddingUp`; ids only `['me']` → `block nobody`.
  - every pending, payer me → `server null`, `local` filled, `block null` (all-local split, as today).
- [ ] **Step 2: Run** `cd mobile && flutter test test/features/splits/split_request_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** `buildSplitDraft`. `'me'` maps to `meUserId`; `meUserId == null` (device-only) allows only all-pending splits, same as today.
- [ ] **Step 4: Run** the same command. Expected: PASS.
- [ ] **Step 5: Commit** `feat(splits): build split requests for any payer and type (#168, #171)`.

### Task 6: The saved copy of the split data (#167)

**Files:**
- Create: `mobile/lib/features/splits/split_snapshot.dart`
- Modify: `mobile/lib/app/local_data.dart:102` and `mobile/lib/app/auth/auth_state.dart:65` and `mobile/lib/app/engine_container.dart:74` (wipe it next to `wipePendingPeople`)
- Modify: `mobile/lib/features/splits/split_form.dart:318-385` (data source)
- Test: `mobile/test/features/splits/split_snapshot_test.dart`, `mobile/test/features/splits/split_form_test.dart`

**Interfaces:**
- Consumes: `KeyStore` (`keyStoreProvider`), `pendingOwnerProvider`, `meIdProvider`, `groupsProvider`, `balancesProvider`, `groupDetailProvider`.
- Produces:
  - `class SplitSnapshot { final String meId; final List<Group> groups; final List<Member> people; final Map<String, List<Member>> groupMembers; Map<String, Object?> toJson(); factory SplitSnapshot.fromJson(Map<String, Object?>) }` (caps 200 people, 50 groups on write)
  - `class SplitSnapshotStore { SplitSnapshotStore(KeyStore keys, String owner); Future<SplitSnapshot?> read(); Future<void> write(SplitSnapshot s); }` key `split_snapshot_<owner>`, index key `split_snapshot_index`
  - `Future<void> wipeSplitSnapshots(KeyStore keys)`
  - `class SplitData { final String? meId; final List<Group> groups; final List<Member> people; final Map<String, List<Member>> groupMembers; final bool fresh; final Object? error; }`
  - `final splitDataProvider = Provider<AsyncValue<SplitData>>` : fresh values when all of me/groups/balances have values; else the snapshot (`fresh: false`); else `AsyncLoading`. When fresh values land it writes the snapshot (people from balances, `groupMembers` merged from any resolved `groupDetailProvider`). `error` carries the server error when fresh failed.
  - `final splitSnapshotProvider = FutureProvider<SplitSnapshot?>`

- [ ] **Step 1: Failing tests:**
  - `split_snapshot_test.dart`: round trip; corrupt bytes read as null; caps (250 people in → 200 stored); `wipeSplitSnapshots` empties every indexed key; no `netPaise` or phone in the stored JSON (assert the encoded string has no `netPaise` and no `phone` key).
  - `split_form_test.dart`: `popup form shows from the saved copy with the network hanging` (fake repository whose futures never complete, snapshot with a group and a person → chips visible, no `splitsLoading` text); `fresh data replaces the saved copy` (snapshot person "Old", fresh "New" → shows "New"); `a picked person missing from fresh data is unpicked`; `no copy and network hanging shows three placeholder chips and pending people` (key `split-chip-placeholder`).
- [ ] **Step 2: Run** `cd mobile && flutter test test/features/splits/split_snapshot_test.dart test/features/splits/split_form_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** the store (same JSON-in-KeyStore pattern as `PendingStore`, `pending_people.dart:101-182`), `splitDataProvider`, and switch `SplitForm.build` to `splitDataProvider`: never `LoadingState` for server data; placeholder chips (`FincyCard` tone, 3 of them, key `split-chip-placeholder`) when `AsyncLoading`; a group picked uses `groupMembers[groupId]` while `groupDetailProvider` loads. Pending-people loading keeps its current path (local, fast). Wire `wipeSplitSnapshots` at the three wipe sites.
- [ ] **Step 4: Run** the same command. Expected: PASS.
- [ ] **Step 5: Docs.** `docs/SECURITY.md` storage section: what the saved copy holds, where, and that both wipes remove it. `docs/ARCHITECTURE.md` splits: the saved copy and `splitDataProvider`.
- [ ] **Step 6: Commit** `feat(splits): draw the split form from a saved copy, refresh quietly (#167)`.

### Task 7: The How to split step

**Files:**
- Create: `mobile/lib/features/splits/split_how.dart`
- Modify: `mobile/lib/l10n/app_en.arb`
- Test: `mobile/test/features/splits/split_how_test.dart`

**Interfaces:**
- Consumes: `SplitPlan`, `SplitType`, `computeSplit`, `SplitCalc` (Task 4); `PersonOrb`, `FincySegmented`, `FincyButton`, `AmountText`.
- Produces:
  - `class SplitHowPerson { final String id; final String name; final int? hue; final bool onFincy; }`
  - `class SplitHow extends StatefulWidget { const SplitHow({required int total, required List<SplitHowPerson> people /* people[0] is you */, required SplitPlan plan, required ValueChanged<SplitPlan> onDone, required VoidCallback onBack}); }`
  - `String splitHowSummary(AppLocalizations l10n, SplitPlan plan, List<SplitHowPerson> people)`: the "how" row text.
- Copy (arb keys → English): `splitHowTitle` "How to split"; `splitPaidBy` "Paid by"; `splitHowYouEqually` "Paid by you · split equally"; `splitHowSummary` "Paid by {payer} · {type}"; type words `splitTypeEqually` "split equally", `splitTypeExact` "by exact amounts", `splitTypePercent` "by percentages", `splitTypeShares` "by shares", `splitTypeAdjust` "with adjustments"; tab semantics `splitTabEqually` "Equally", `splitTabExact` "Exact amounts", `splitTabPercent` "Percentages", `splitTabShares` "Shares", `splitTabAdjust` "Adjustments"; `splitLeftPaise` "{amount} left"; `splitOverPaise` "{amount} over"; `splitLeftPercent` "{percent}% left"; `splitOverPercent` "{percent}% over"; `splitNeedShare` "Give at least one person a share"; `splitBelowZero` "A share can't go below ₹0"; `splitPresetYouOwed` "You're owed the full amount"; `splitPresetTheyOwed` "{name} is owed the full amount"; `splitPayerNotOnFincy` "People not on Fincy can only be in splits you paid"; `splitDone` "Done".

- [ ] **Step 1: Failing tests:**
  - tabs switch type; Equally checkboxes toggle `out`; Exact fields update the status line ("₹100 left", "₹100 over") and Done is disabled until it adds up; Percent status in %; Shares needs one > 0; Adjust below zero shows `splitBelowZero`.
  - Paid by lists you and Fincy people only; picking a Fincy payer with a pending person in the split shows `splitPayerNotOnFincy` and disables Done.
  - presets show only with exactly one other person; `splitPresetYouOwed` → `onDone(SplitPlan(type: exact, payerId: 'me', inputs: {'me': 0, other: total}))`; `splitPresetTheyOwed` (other on Fincy) → `payerId: other, inputs: {'me': total, other: 0}`.
  - Review Focus 2: `a lower total turns exact inputs into over`: pump with exact `{me: 600, a: 600}` and `total: 1000` → "₹200 over", Done disabled.
  - `splitHowSummary` texts for each type and payer.
- [ ] **Step 2: Run** `cd mobile && flutter gen-l10n && flutter test test/features/splits/split_how_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** `SplitHow`. Inputs parse with `parsePaise` (exact, adjust with a leading `-` allowed), percent as up to two decimals to basis points, shares as whole numbers. Field per person sits in the `OrbRow` trailing slot as today's custom mode does.
- [ ] **Step 4: Run** the same command. Expected: PASS.
- [ ] **Step 5: Commit** `feat(splits): How to split step with every split type (#168)`.

### Task 8: SplitForm: compact popup sheet and the how row on the page

**Files:**
- Modify: `mobile/lib/features/splits/split_form.dart` (`_form`, `_save`, `_shares`, `_resetCustom`, the Equally/Custom `FincySegmented`)
- Modify: `mobile/lib/features/alerts/payment_popup.dart:245-264`
- Modify: `mobile/lib/l10n/app_en.arb`
- Test: `mobile/test/features/splits/split_form_test.dart`, `mobile/test/features/splits/new_split_test.dart`, `mobile/test/features/alerts/payment_popup_test.dart`

**Interfaces:**
- Consumes: Tasks 4-7.
- Produces: `SplitNewArgs` gains `String? payee` and `String? sourceLine` (popup header); `SplitForm` popup host renders inside `FincyBottomSheet`; `SplitPopupHeader` widget (private is fine).
- Copy: `splitPopupTitle` "Split {amount} · {payee}"; `splitEditAmount` "Edit amount" (semantics of ✎); `splitEachLine` "{count} people · {amount} each"; `splitGetBackLine` "You get back {amount}"; `splitOweLine` "You owe {amount}"; `splitNotInSplitLine` "You're not in this split"; `splitPeopleChanged` "People changed. Check and save again."; `splitPickGroupToSkipYou` "Pick a group to add a split you're not part of"; `splitsClose` "Close".

- [ ] **Step 1: Failing tests:**
  - popup host: one `FincyBottomSheet`; header "Split ₹1,200 · Diya Gupta" and the source line; no amount `TextField` and no note field until ✎ is tapped (then an amount field with the payment amount); close button calls `onDone(SplitResult.cancelled)`; Groups and People chips; the how row reads "Paid by you · split equally" and opens `SplitHow` inside the same sheet; back returns with the plan kept.
  - pinned line: equal → "3 people · ₹400 each"; exact with you as payer → "You get back ₹800"; someone else paid → "You owe ₹400"; your share 0 in a group → "You're not in this split".
  - save sends the `buildSplitDraft` request for: percent, payer a with a group, my share 0 in a group; my share 0 without a group shows `splitPickGroupToSkipYou` and sends nothing.
  - Review Focus 3: `a stale person makes save say people changed`: repository throws `ApiException(400, code: 'invalid_members')` → `splitPeopleChanged` shown, `refreshSplits` ran (fresh providers re-read), `pendingPeopleProvider` gained no entries. Same for `ApiException(403, code: 'not_connected')`.
  - Review Focus 1: `popup at text scale 1.5 on 320 dp keeps Save visible with the keyboard up` (set `MediaQuery` textScaler 1.5, size 320×640, viewInsets bottom 300, tap ✎ → `find.text('Save split')` hit-testable).
  - page host (`new_split_test.dart`): amount and note fields stay; the Equally/Custom control is gone; the how row opens `SplitHow` in a `FincyBottomSheet`; an exact split saves as the old custom mode did.
  - `payment_popup_test.dart`: Split passes `payee` and `sourceLine` from the payment; still closes on cancel and saves through `_saved`.
- [ ] **Step 2: Run** `cd mobile && flutter gen-l10n && flutter test test/features/splits/split_form_test.dart test/features/splits/new_split_test.dart test/features/alerts/payment_popup_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement.** Replace `_isCustom`, `_custom`, `_resetCustom`, `_shares` with one `SplitPlan _plan` and `computeSplit`; `_save` uses `buildSplitDraft` and maps each `SplitBlock` to its message; keep the 402/409 paths. Popup host: wrap in `FincyBottomSheet` (as `_Panel` does for Change), `PinnedBody` actions become the sheet's pinned bottom, max height `PopupTokens.maxHeightFraction`. Changing the people or group resets `_plan.inputs` and `out` for ids no longer present, never the type.
- [ ] **Step 4: Run** the same command. Expected: PASS.
- [ ] **Step 5: Docs.** `docs/UI_RULES.md` §4f: the split sheet (header, how row, pinned line, no loader text). `docs/REVIEW_CHECKLIST.md`/`TESTING_CHECKLIST.md`: every split type, payer not you, group-only zero share.
- [ ] **Step 6: Commit** `feat(splits): compact split sheet in the popup, split types on the page (#168)`.

### Task 9: Popup shell before the ledger opens (#167)

**Files:**
- Modify: `mobile/pigeons/platform_contract.dart:113-153` (`PaymentAlertMsg` gains `int amountPaise`, `String payee`), then regenerate
- Modify: `mobile/lib/features/alerts/alert_text.dart:41-55` (fill them)
- Modify: `mobile/android/app/src/main/kotlin/com/fincy/fincy/alerts/AlertLayout.kt` (`AlertSpec.amountPaise: Long = 0L`, `payee: String = ""`), `AlertActions.kt` (popup extras `EXTRA_PAISE = "paise"`, `EXTRA_PAYEE = "payee"`), `popup/PopupRequest.kt`, `popup/PopupActivity.kt:32-40`
- Modify: `mobile/lib/app/popup_main.dart`, `mobile/lib/app/popup_launch.dart`, `mobile/lib/features/alerts/payment_popup.dart` (`_Stage.opening`)
- Test: `mobile/test/app/popup_main_test.dart`, `mobile/test/app/popup_launch_test.dart`, `mobile/test/features/alerts/payment_popup_test.dart`, `mobile/test/features/alerts/alert_text_test.dart`, `mobile/android/app/src/test/kotlin/com/fincy/fincy/PopupRequestTest.kt`, `mobile/test/platform/contract_check_test.dart`

**Interfaces:**
- Produces:
  - `PopupRequest.from(txnId: Long, action: String?, paise: Long, payee: String?)`; `entrypointArgs()` = `[txnId, action]` when `paise <= 0 || payee.isNullOrBlank()`, else `[txnId, action, paise, payee]`.
  - `PopupLaunch` gains `int? paise`, `String? payee`; `parsePopupArgs` accepts 2 or 4 args (4th may contain any text; a non-numeric or ≤ 0 paise → treat as 2-arg).
  - `PopupShell` widget (in `payment_popup.dart`): scrim + `FincyBottomSheet` with `splitPopupTitle` when paise and payee are known (else no title), three placeholder chips, a disabled Save split. Used by `runPopupEntry` before `open()` returns and by `PaymentPopup` for `_Stage.opening` (split action). Change action's opening stage shows the same sheet with the category title skeleton, no text loader.

- [ ] **Step 1: Failing tests:**
  - `alert_text_test.dart`: `PaymentAlertMsg.amountPaise` and `payee` match the payment.
  - `PopupRequestTest`: four-arg form; blank payee → two args; `paise 0` → two args.
  - `popup_launch_test.dart`/`popup_main_test.dart`: `parsePopupArgs(['7', 'split', '120000', 'Diya Gupta'])` → paise 120000, payee "Diya Gupta"; Review Focus 5: `['7', 'split']` → paise null, opens with a shell without a title; `runPopupEntry` calls `show` with the shell before `open` completes (use a `Completer` for `open`); a failing `open` still closes.
  - `payment_popup_test.dart`: no `splitsLoading` text at any stage for split or change (unlock pending, payment loading).
- [ ] **Step 2: Run** `cd mobile && dart run tool/gen_contract.dart && flutter test test/app/popup_main_test.dart test/app/popup_launch_test.dart test/features/alerts/payment_popup_test.dart test/features/alerts/alert_text_test.dart test/platform/contract_check_test.dart` and `cd android && ./gradlew :app:testDebugUnitTest --tests 'com.fincy.fincy.PopupRequestTest' --tests 'com.fincy.fincy.AlertLayoutTest'`. Expected: FAIL.
- [ ] **Step 3: Implement.** `runPopupEntry`: parse args, `show(PopupShellApp(launch))` immediately (theme from the platform brightness until the container is ready), then `open()`, then `show` the real `PopupApp` (same `MaterialApp` look, so no visible jump). `AlertPoster.build` passes `amountPaise` and `payee` into `AlertActions.popup`.
- [ ] **Step 4: Run** the same commands. Expected: PASS.
- [ ] **Step 5: Docs.** `docs/ARCHITECTURE.md` popup section: args `[txnId, action, paise, payee]` and the shell. `docs/SECURITY.md`: the shell shows only the notification's own text before the app-lock prompt; extras go only to the non-exported `PopupActivity`.
- [ ] **Step 6: Commit** `feat(popup): show the split sheet before the ledger opens (#167)`.

### Task 10: Full checks and status

**Files:**
- Modify: `docs/STATUS.md`

- [ ] **Step 1: Run** from the root: `npm run analyze`, `npm run typecheck`, `npm test`, then `cd mobile && flutter test --coverage` with the repo's coverage gate script and `cd mobile/android && ./gradlew :app:testDebugUnitTest`. Expected: all green, coverage 100% for app, engine and backend.
- [ ] **Step 2: Update `docs/STATUS.md`:** Last updated, Built (this branch), Next up, Waiting on owner: "Check on the phone (Android 16): single swipe confirms; group swipe confirms nothing; Android 13 device keeps Yes"; session log entry for 2026-12-11.
- [ ] **Step 3: Commit** `docs: status for sticky notifications and quick split`.
