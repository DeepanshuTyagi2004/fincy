# Splits redesign: implementation plan

> For agentic workers: implement one task per agent (Sonnet), targeted tests only, in a git worktree fast-forwarded to `feat/splits-full`. Read the spec first: `docs/superpowers/specs/2026-12-12-splits-redesign-design.md`. Visual reference: `docs/design/splits/prototype.html`. Open it with the "Chosen" options, or read its markup for the screen.

**Goal:** the app's split screens match the owner's picks (#185) with unchanged behaviour.

## Global constraints

- `docs/UI_RULES.md` and `docs/CODING_RULES.md` apply.
- Use `FincyCard`, `FincyButton(kind: outline|secondary|destructive)`, `FincySegmented`, `showFincyBottomSheet`, tokens only, and `showFincySnack`.
- 48 dp targets; both themes; 320 dp width at 200% text without overflow.
- Every new user-visible string goes in `mobile/lib/l10n/app_en.arb`.
- Money is integer paise (`split_math.dart`), shown with `AmountText` (paise shown when not whole).
- Coverage stays 100% for touched files.
- Don't reformat `mobile/lib/platform/contract.g.dart`. Check `git diff --stat feat/splits-full -- mobile/lib/platform/contract.g.dart` is empty before each commit.
- Targeted tests:
  - mobile: `flutter test --timeout 60s <dirs>` and `flutter analyze --fatal-infos`;
  - backend: `npx vitest run <dirs>` and `npm run typecheck`.

## Waves

- Wave 1, in parallel: R1, R3, R4, R5.
- Wave 2: R2 (needs R1), R6 (needs R3's `orderByUsage`).

### R1: Overview breakdown (backend + app data layer)

- **Backend:**
  - `GET /v1/balances/breakdown`, per the spec's wire contract, in `backend/src/modules/splits/splits.service.ts` (`balanceBreakdown(em, userId)`) and `splits.routes.ts`.
  - The SQL groups the same sources as `balances()` by counterpart and by `group_id`, excluding deleted splits, and joins group names.
  - Tests in `backend/test/modules/splits/breakdown.test.ts`:
    - group plus one-to-one parts;
    - sign;
    - zero parts dropped;
    - deleted split excluded;
    - deleted group keeps its part;
    - sorted by |net|;
    - 401.
- **App:**
  - `BalanceBreakdown { userId, name, orbHue, netPaise, parts: List<BalancePart{groupId?, groupName?, netPaise}> }` in `splits_models.dart`.
  - `SplitsRepository.breakdown()` and `balanceBreakdownProvider` (FutureProvider) in `splits_repository.dart`, invalidated by `refreshSplits`.
  - Test file: `test/features/splits/splits_api_test.dart`.

### R2: Splits tab B (Groups / Overview)

- File: `mobile/lib/features/splits/splits_page.dart`, plus new `splits_overview.dart` if large.
- Keep the balances hero ("net with you" big, plus "Owed to you" and "You owe"), the invites card or banner, and the + action.
- Add `FincySegmented` with Groups / Overview; Groups is the default.
- Overview rows come from `balanceBreakdownProvider`, plus the phone-only pending people (one part, "Only on your phone", l10n). Tap opens the person page.
- Loading, error and empty states follow `UI_RULES` (#95: no stale values).
- Tests:
  - tabs switch;
  - overview rows and breakdown text;
  - pending person row;
  - tap opens the person;
  - empty states;
  - layout at 320 dp and 200% text.

### R3: Split drawer C: steps and the Who step

- Files:
  - `mobile/lib/features/splits/split_form.dart` (step state);
  - new `split_steps.dart` (step header: Who · How · Details with a progress line, and back);
  - new `split_who_step.dart` (Groups section: single select with search; People section: search, multi-select chips or rows with checks; choosing a group fills its members, all selected and deselectable; pending people marked; "Add person" opens the existing Add person sheet);
  - new `split_usage.dart`, which exposes `List<T> orderByUsage<T>(List<T> items, String Function(T) idOf, SplitUsage usage)`;
  - `split_snapshot.dart`: add a use count per id next to `lastUsedAt`, incremented by `markUsed`. The JSON stays backward compatible.
- Details step: amount, date row, note and photos rows (existing widgets), and the pinned Save split.
- The How step embeds `SplitHow` (R4 owns its inside; keep its constructor stable).
- The payment header shows on every step.
- Popup and sheet hosts both use the steps.
- Edit mode opens on Details, with Who and How reachable through the step header.
- Tests:
  - group pick fills members;
  - deselect one;
  - search filters both sections;
  - usage order;
  - pending person blocks with Invite;
  - Next disabled with nobody;
  - steps keep state going back;
  - edit opens Details;
  - popup host height cap.

### R4: How B with quick cards

- File: `mobile/lib/features/splits/split_how.dart` (split it into `split_how_quick.dart` if large).
- The constructor stays `SplitHow({total, people, plan, onDone, onBack})`.
- With exactly 2 people: a 2×2 grid of selectable `FincyCard`s (selected = `selected: true`) with titles and computed sub-lines.
- Below: "More ways" with:
  - payer orbs ("Who paid?");
  - text tabs: Equal, Exact ₹, Percent, Shares, Adjust;
  - per-person rows with an amount or value field and a lock toggle (locked rows keep their value; the unlocked ones rebalance the remainder using `apportion`);
  - a meter line above Done ("Adds up to ₹517.00", "₹12.00 left", "₹3.00 over" in error).
- Done is disabled until it adds up.
- Tests:
  - quick cards set the plan;
  - lock and rebalance in paise;
  - the meter states;
  - Done disabled;
  - the percent and shares paths;
  - existing `split_how_test` updated.

### R5: Invite to Fincy B and Split detail B

- Files: `mobile/lib/features/splits/invite_to_fincy_sheet.dart` and `split_detail_sheet.dart`.
- Invite B:
  - header (orb, name, number, "Not on Fincy yet");
  - four round outline channel tiles (SMS, WhatsApp, Email, Copy), with WhatsApp selected if available, else SMS;
  - an editable message `TextField`, prefilled;
  - primary outline "Send on {channel}" and a "More ways" text button that opens the share sheet;
  - Email is `mailto:{}?body=` with the body; Copy shows the "Message copied" snack.
- Detail B:
  - a receipt card (centred title and amount, a perforated divider with notches drawn by a `CustomPainter` or clipper, "Paid by", dotted-leader share lines, total);
  - a photo strip;
  - three round outline icon buttons with labels: Edit (teal), Share (white: `inviteSharerProvider` with a text summary), Delete (red, confirm);
  - a deleted split shows "Deleted by" and no actions.
- Tests: update the existing tests, and add new ones for the channels, send, Share and the receipt.

### R6: New group B with search; Group page A and Person page A alignment

- Files: `new_group_page.dart`, `group_page.dart`, `person_page.dart`.
- New group B:
  - a big avatar orb (tap to add a photo, uses `pickPhoto`) and an inline name field;
  - "Who's in?" with a search field and an orb grid of people (from `peopleProvider`, plus pending people), ordered by `orderByUsage` (R3), with a check each; pending people dimmed with "Invite";
  - "Contacts" and "Number" tiles (Add person flows);
  - one primary outline "Create and invite {n}", which reads "Create group" when n = 0, and opens the group after creating it.
- Group A alignment:
  - a compact members card as an orb grid, with pending dimmed and a dashed ring;
  - expense rows with "your share" on the right;
  - a bottom bar with Split a bill (primary) and Settle up (secondary).
- Person A alignment:
  - the name in the header and one big figure with a caption;
  - "Splits with {name}" with group tags ("Just you two" for one-to-one);
  - Settle up primary.
- Tests: update the existing tests and add new ones.

## Final

The controller merges, runs the full `npm test`, rebuilds the APK, then the whole-branch review (Opus) and finish.
