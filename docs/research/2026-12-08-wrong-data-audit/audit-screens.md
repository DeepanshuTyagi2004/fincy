# Audit: decision #95 (never show wrong data), mobile/lib, 2026-12-08

Paths relative to /Users/salescode/Desktop/project/Fincy/mobile/lib. Read-only; no code run.

## Backend surface (only these touch the network)
`/v1/me` (GET/PATCH), `/v1/referrals/me`, `/v1/entitlements` (+`/token`), `/v1/purchases/{apple,google}`, `/v1/groups*`, `/v1/balances`, `/v1/splits`(+`/ticket`), `/v1/settlements`, `/v1/bank-requests`, `/v1/auth/*`, `/v1/me/registry-opt-in`. Everything else (ledger, summary, budgets, patterns, trends, recurring, inbox, banks, rules, year, milestones body) is engine-on-device.

## Offline vs server-down today
- `app/api/api_client.dart:132-140`: any exception in `_once` (SocketException, timeout 20 s, TLS, anything) becomes `ApiException.network()` (status 0, `isNetwork`). Non-2xx becomes `ApiException(status, code)`. `_session()` read failure also maps to `network` (wrong: storage fault reported as offline). 401 after refresh throws `ApiException(401)`.
- `isNetwork` is read in only two places: `features/auth/sign_in_controller.dart:280` (sign-in message) and `features/splits/invites.dart:33` (`InviteFailure.offline`). Everywhere else (`ProfileNotifier`, `referralProvider`, splits providers, `EntitlementController`, `PurchaseController`, countdown) the error type is ignored.
- Shared UI: `widgets/states.dart` has `LoadingState`, `EmptyState`, `ErrorState`, `PermissionState`, `ButtonPair`. NO offline/unreachable component. `ErrorState` is generic (error icon + title/message/retry). Network copy exists only as per-feature strings: `splitsErrorMessage` and `profileLoadErrorMessage` both read "Check your connection and try again." and are shown for ANY error (server 500, 401, parse failure included). No connectivity probe anywhere.
- `app/premium/entitlement_controller.dart`: swallows all errors into cache fallback, never surfaces them.

## Table
Format: screen (file:line) | data | source | loading | error | offline | violation

| Screen | Data | Source | Loading | Error | Offline | Violation |
|---|---|---|---|---|---|---|
| Home body (features/home/home_page.dart:99) | whole screen | engine `ledgerProvider` | LoadingState | ErrorState+retry | n/a | no |
| Home hero (home_page.dart:232-254, hero_card.dart) | month spend/income | engine `monthSummaryProvider` | neutral blank (null amount) | dash + retry | n/a | minor: `.value` keeps old summary during recompute after a ledger change, no marker (local, ms) |
| Home pill vs last month (home_page.dart:238-268) | % vs previous | engine | hidden | hidden | n/a | no |
| Home week card (app/providers.dart:55-69, week_card.dart) | per-day spend | engine ledger | `.value ?? const []` gives zeros | zeros | n/a | LOW: loading/error render as seven 0-days |
| Home recent / chooser (providers.dart:73) | newest 3 | engine | `?? []` | `?? []` | n/a | LOW: error looks like "no payments" |
| Home greeting name (app/user_name.dart:9) | name | `/v1/me` profile, fallback sign-in name | blank | blank | blank | no (cosmetic) |
| Insights categories (insights/insights_page.dart:112) | pies | engine ledger | LoadingState | ErrorState | n/a | no |
| Insights totals (insights_page.dart:182) | month totals | engine | LoadingState | ErrorState | n/a | no |
| Your patterns (insights/patterns_section.dart:34) | patterns | engine `patternsProvider` | LoadingState | ErrorState | n/a | no |
| Budgets (budgets/budgets_page.dart:101) | usage, limits | engine `budgetUsageProvider` | LoadingState | ErrorState | n/a | no; but category budgets locked by entitlement (see E1) |
| Transactions list (transactions/transactions_page.dart:96,153) | rows | engine ledger, filtered by `entitlementProvider` | LoadingState | ErrorState | n/a | YES E1: premium user shown truncated history |
| Transactions month card (transactions_page.dart:227,~232) | count, totals | engine `.value`; count filtered by premium cutoff | blank | blank | n/a | YES E1 (count) |
| Transaction detail (transaction/transaction_page.dart:37-77) | one txn | engine | LoadingState | ErrorState | n/a | no |
| Splits tab (splits/splits_page.dart:33-52,98-110) | getBack/owe, groups, people | `/v1/groups`, `/v1/balances` (providers splits_repository.dart:127-135) + device pending (`pendingPeopleProvider`) | LoadingState | ErrorState "Check your connection" for any error | same as error | YES S1, S2, S3 |
| Group page (splits/group_page.dart:35-61) | members, nets, expenses | `/v1/groups/:id`, `/v1/me` | LoadingState | ErrorState | same | generic error text only (S3) |
| Person / balance (splits/person_page.dart:29, person_view.dart:36-62) | net owed | balances (server) or device pending | LoadingState | ErrorState | same | S1 for device-pending people |
| Settle (splits/settle_page.dart:34-55) | prefilled amount | same as person | LoadingState | ErrorState | same | S1; `.when` default keeps old value during `invalidate` refresh (stale net prefilled into amount for ms) |
| New split (splits/new_split_page.dart:256-290) | people directory, groups | server + pending | LoadingState | ErrorState | blocks form | S4: local-only split (all pending people, saved with no server call, line ~214) is blocked offline |
| New group (new_group_page.dart:132-141) | people chips | `/v1/balances` | LoadingState | ErrorState | same | no |
| Countdown (splits/countdown_page.dart:55,116) | 10 s ticket | `/v1/splits/ticket` | LoadingState | ErrorState (any error) | same | no (honest), generic text |
| Split limit (splits/limit_page.dart) | "daily splits used up" | server 402 `split_limit` only | n/a | n/a | n/a | no: shown only on a real 402, never cached |
| Invite/join (splits/invites.dart:31-37) | invite code | `/v1/groups/..` | busy | typed failures incl. `offline` | OK | no (only correct network/server split in app) |
| Profile main (profile/profile_page.dart:41-70) | savings %, payments, months, banks, personality, milestones, plan pill | engine ledger + `/v1/me` + `/v1/referrals/me` + entitlement | LoadingState | ErrorState | ErrorState | YES P1, P2, P3 |
| Profile strips (profile/profile_strips.dart, ledger_insights.dart) | derived from ledger | engine | n/a | n/a | n/a | inherit P1 |
| Banks list (profile/list_pages.dart:30) | accounts seen | engine ledger | LoadingState | ErrorState | n/a | no |
| Language (list_pages.dart:223) | selected language | `/v1/me` | LoadingState | ErrorState | ErrorState | setting lives on server: acceptable, but unreachable offline |
| Referral / Invite (list_pages.dart:344) | code, earned | `/v1/referrals/me` | LoadingState | ErrorState | ErrorState | no (clean) |
| Rules (profile/data_pages.dart:112) | rule count | engine | LoadingState | ErrorState | n/a | no |
| Year (data_pages.dart:299-350) | under-budget days | engine ledger + budget | LoadingState x2 | ErrorState | n/a | no |
| Milestones (data_pages.dart:473-480) | progress, done | engine + `/v1/referrals/me` | none | none | none | YES M1 |
| Settings header (profile/settings_pages.dart:59-118) | name, phone, plan pill | `/v1/me`, entitlement | blank | "could not load" + retry | same | plan pill: E2 |
| Settings privacy/registry (settings_pages.dart:310-335) | registry opt-in switch | `/v1/me` | LoadingState | ErrorState | same | no |
| Settings export (settings_extra_pages.dart:318) | export | engine | LoadingState | ErrorState | n/a | no |
| Delete account (settings_pages.dart:738) | subscription note | entitlement | n/a | n/a | n/a | E2 (note hidden if Free default) |
| Paywall (premium/paywall_page.dart:46,143,202) | prices, plan state | store prices, fallback hardcoded (purchase_controller.dart:12-13), entitlement | fallback prices | `paywallError` generic | fallback prices + `paywallFallbackNote` | prices are marked with a note (ok); E2 for plan state |
| Trends (premium/trends_page.dart:35-90) | 12-month chart | engine, gated by entitlement | LoadingState | ErrorState | locked card when Free | E1 (gate, not data) |
| Recurring (premium/recurring_page.dart:35,76) | recurring list | engine, gated | LoadingState | ErrorState | locked card | E1 |
| Inbox / notifications (inbox/inbox_page.dart, inbox_store.dart) | items | device store, built from engine events | none | n/a | n/a | no |
| Supported banks (banks/supported_banks_page.dart:71-72) | found-on-phone ticks, unread senders | engine `seenBankIds`, `unreadSenderCount` | `?? {}` / `?? 0` | `?? {}` / `?? 0` | request sheet posts `/v1/bank-requests` | LOW: error hides "found on phone" ticks and the unread-sender card |
| My UPI IDs | not present in lib/ (grep: none) | - | - | - | - | n/a |
| Registry | only the opt-in switch (above); no registry screen | `/v1/me` | - | - | - | n/a |
| Scan to pay | removed (#92/#94) | - | - | - | - | n/a |
| Lock (lock/lock_page.dart, app_lock.dart) | no data; local flag | key store | n/a | n/a | n/a | no |

## Violations, ranked by likelihood a user sees wrong data

1. **E1/E2 Entitlement starts Free and only reaches the cache after the network fails.** `entitlement_controller.dart:41-44,56-85`: `build()` returns `Entitlement.free`; `refresh()` tries `/v1/me` first (20 s timeout, `api_client.dart:21`) and reads the cached token only in the catch path. A paying user on a slow/flaky/offline cold start sees Free for up to ~20 s: history truncated behind LockedCard (`transactions_page.dart:153-232`), month count reduced, Trends/Recurring/category budgets locked, "Free" pill (`settings_pages.dart:61`, `profile_page.dart:149`), paywall shows buy button. Fix: load the cached token synchronously (or in `build`) first; show a distinct "can't verify plan" state instead of Free; never gate on-device numbers on a network-derived flag without a marker. After grace expiry offline the same silent fail-closed happens with no "can't reach Fincy" message.
2. **P1 Whole Profile screen gated on `/v1/me`.** `profile_page.dart:41-45` `asyncFrame(profileProvider)`: savings %, payments, months, banks, personality, milestones are engine-computed, yet an offline user gets only ErrorState. On-device numbers depend on the backend (direct violation of the rule). Fix: render on-device sections regardless; only the name/phone/orb need `/v1/me`.
3. **S1 On-device pending balances wait on the backend.** `pending_people.dart:189,237`: `pendingPeopleProvider` awaits `meIdProvider` (`GET /v1/me`) to key the local store. Offline, people not on Fincy and their nets are unreadable/unwritable, and settling a pending person fails. Fix: cache the user id locally.
4. **S2 Splits tab hides on-device amounts behind server errors and mixes sources.** `splits_page.dart:44-52,98-110`: groups/balances error replaces the whole tab including device-only pending balances; `pending.value ?? const PendingState()` silently drops local nets when pending is loading/errored, so the "get back / you owe" summary is understated with no marker; server and device nets are summed into one figure.
5. **M1 Milestones/Profile treat missing referral data as 0.** `data_pages.dart:473` and `profile_page.dart:58`: `referralProvider.value?.joined ?? 0` makes the "invite" milestone look not-done/not-started offline, loading, or on error. Fix: mark that milestone "unknown", or skip it.
6. **S4 Local-only split blocked offline.** `new_split_page.dart:256-290` waits for me/groups/balances before the form shows, though a split among pending people never calls the server (~line 214).
7. **S3/N1 Network vs server error not distinguished.** `splitsErrorMessage` and `profileLoadErrorMessage` say "Check your connection" for 500s, 401s, malformed JSON. `_session()` storage failure is reported as network (`api_client.dart:97-102`). Only invites and sign-in use `isNetwork`.
8. **W1 Zero/empty fallbacks on local providers (low, local DB).** `weekSpendProvider` (providers.dart:55-69), `recentDebitsProvider` (73-80), `overallBudgetProvider` default 0 (profile_providers.dart:~115), profile `ledgerProvider.value ?? []` (profile_page.dart:52), milestones page (data_pages.dart:476-479), supported banks (supported_banks_page.dart:71-72). While loading or on error these draw as zero spend / no payments / no banks found rather than a loading or error marker.
9. **R1 Stale during refresh.** Riverpod `.when`/`.value` keeps the previous value while reloading: Settle/Person (`person_page.dart:29`, `settle_page.dart:34`) show the old net (and prefill the amount) after `invalidate`; Home summary `.value`. Brief; no "refreshing" marker.
10. **E3 Purchase/restore errors generic.** `purchase_controller.dart:135-139,190-205`: offline `/v1/me` failure shows `paywallError` "did not go through", not "no internet".

## Missing shared piece
No `OfflineState`/`UnreachableState` widget, no typed `Unreachable` vs `ServerError` mapping in a provider layer, no per-feature freshness marker ("updated at"). Suggest: add `ApiException.isUnreachable` use + one `UnreachableState` in `widgets/states.dart`, and route splits, profile identity, referral, entitlement through it.
