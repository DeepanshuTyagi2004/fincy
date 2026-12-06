# Fincy — Code Review Checklist

Use this list for every change. Not every item applies to every change. Skip the ones that clearly do not apply, and do not skip the privacy section.

## Correctness
- [ ] The change does what it claims to do, and edge cases are handled (empty, null, malformed input).
- [ ] Money is handled as integer paise. No `double` arithmetic on amounts.
- [ ] Timestamps are stored in UTC, and timezone conversion happens only at display time.
- [ ] Debit and credit direction is never guessed. Unknown stays unknown.
- [ ] Missing transaction fields are left empty, not invented.
- [ ] No financial event is silently discarded. Rejected or unknown events are recorded with a reason.

## Privacy and security
- [ ] Raw SMS or notification text is not logged, sent to analytics or crash reports, or uploaded.
- [ ] OTPs, PINs, passwords and auth secrets are never parsed into storage or transmitted.
- [ ] Account and card numbers are masked wherever they are stored or displayed.
- [ ] No secrets or API keys are in code or config committed to git.
- [ ] Any new data collected or sent is necessary and covered by an existing consent, or the consent docs are updated.
- [ ] Data deletion and export still cover any new tables or fields.
- [ ] Real personal SMS are not used as fixtures. Fixtures are synthetic only.
- [ ] A new table has a `DataLifecycle` policy (the registry test fails otherwise).
- [ ] No Kotlin type that holds message text is a `data class`. Pigeon DTOs carrying text are built only in `ContractHost.kt`.
- [ ] Nothing after `Parser.parse` accepts `RawText`. No new free-text field without a closed-construction type (like `CounterpartyName`).

## Payments, premium and security (`SECURITY.md`)
- [ ] Purchases, entitlements and refunds are decided on the backend only; no feature unlocks from a client-side flag or client-supplied price, product or state.
- [ ] Google purchases are verified server to server and acknowledged within 3 days; Apple transactions and notifications are verified to Apple's root; webhooks are authenticated, idempotent and re-read state from the store.
- [ ] On-phone premium extras need a valid, unexpired, device-bound entitlement token; free features, export and delete never depend on integrity checks.
- [ ] Every API query is scoped to the authenticated user in the data layer, with a cross-user access test; request schemas are strict.
- [ ] New endpoints have rate limits; errors and logs carry no tokens, OTPs, purchase tokens or message text.
- [ ] Tokens and keys live only in Keystore/Keychain or the secret manager; release builds keep obfuscation, R8 and `debuggable=false`.

## Ingestion and parsing
- [ ] New or changed templates have regression fixtures, both positive and negative.
- [ ] Parser rules are config or data driven, not one-off regexes scattered across files.
- [ ] Parser version is bumped when extraction behaviour changes.
- [ ] Deduplication does not merge distinct transactions that only share an amount and close timestamps.
- [ ] Refunds, reversals, failed and pending states are handled, not treated as normal debits.
- [ ] A template change bumps its `rev` (the bundle guard quarantines it otherwise) and adds synthetic fixtures.
- [ ] A credential-shape change has Dart and Kotlin gate-parity fixtures.
- [ ] Unknown direction never merges by proximity, only by a strong reference.
- [ ] Non-financial messages leave no row (counter only).

## Android and platform
- [ ] Platform channel contracts are typed and versioned, and both the Kotlin and Dart sides are updated. The contract changes only in `pigeons/platform_contract.dart`, and the generated output is regenerated (`dart run tool/gen_contract.dart --check` passes). `lib/platform/contract.g.dart` is never hand-edited or `dart format`ted.
- [ ] The BroadcastReceiver does minimal work and hands off to WorkManager.
- [ ] The app behaves correctly when permissions are denied, revoked or never granted.
- [ ] No Accessibility Service misuse, hidden APIs, or permission workarounds.
- [ ] No new manifest permissions without a stated justification (and a Play policy check for restricted ones).
- [ ] From the SMS group, only `READ_SMS` and `RECEIVE_SMS` are declared. No `QUERY_ALL_PACKAGES`; other apps are found through `<queries>`.
- [ ] The notification listener allowlist contains no SMS apps.
- [ ] A change in how SMS-derived data is used, shared or sent (new backend field, new SDK, registry change) is checked against `GOOGLE_PLAY_COMPLIANCE.md` §2.4, and the Permissions Declaration Form, Data safety form and privacy policy are updated if needed.
- [ ] No SMS-derived data (amounts, merchants, UPI IDs, categories) reaches analytics, crash reporting or ads SDKs.

## Architecture and code quality
- [ ] The code follows `CODING_RULES.md`: clean, simple, readable, no unrequested abstraction or dependency (ponytail).
- [ ] The feature works on both Android and iOS. Platform-specific code is limited to what the platform forces.
- [ ] Backend data access goes through MikroORM. MongoDB is used only with a logged decision.
- [ ] Business logic stays out of widgets, and parsing and classification are pure Dart.
- [ ] Business logic lives in `packages/fincy_engine`, never in `lib/`. A new public engine symbol is an explicit `show` diff in the barrel.
- [ ] Each table keeps one writer (ARCHITECTURE §9). The UI mutates only through `engine.apply`.
- [ ] No unnecessary abstraction, and no premature microservices or layers.
- [ ] Merchant and category logic lives in one place, not duplicated across files.
- [ ] DB schema changes include a Drift or backend migration, a new schema dump and migration test (`drift_dev make-migrations`), and regenerated `database.steps.dart`.
- [ ] Names, types and API contracts are explicit, with no `dynamic` where a type is known.

## UI
- [ ] No raw colours, font sizes or spacing numbers in `lib/features/` or `lib/widgets/`: everything comes from theme tokens (`UI_RULES.md` §2).
- [ ] Screens use `FincyScaffold` and shared components; no one-off restyling.
- [ ] Safe areas, keyboard, 200% text scale, 320 dp width, dark theme, long text and large amounts are handled, and widget tests cover them (`UI_RULES.md` §5-§6).
- [ ] Loading, empty, error, content and permission-missing states exist.
- [ ] Money uses the shared formatter (Indian grouping) and is never shown by colour alone. User-facing text comes from localisation files.

## Tests
- [ ] Tests are feature-level unit or integration tests, not bloated, and need no emulator or device (`CODING_RULES.md` §4). Coverage stays at 100%.
- [ ] Unit tests cover parsing, classification and reconciliation changes.
- [ ] Tests pass locally (`flutter test`, `dart test` in the engine, backend `npm test` and `npm run typecheck`), and `analyze --fatal-infos` is clean in both packages, including the architecture tests.
- [ ] See `TESTING_CHECKLIST.md` for what to test.

## Docs
- [ ] The relevant `docs/` files are updated (architecture decisions, new footshots, checklist changes).
