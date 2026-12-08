# Readable rows, week graph and original SMS — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Transactions read at a glance (type colours, brand tiles, no "Unknown payee"), the Home week graph is readable, and each transaction can show its original SMS live.

**Spec:** `docs/DECISIONS.md` #100, #101, #102 (and #6, #39, #95). Mockups: `docs/design/home/week-graph-a.html`, `docs/design/home/transactions-colour-coded.html`.

## Global Constraints

- No message text is stored (#6); the SMS view reads the inbox live by the stored inbox id and received time (#59 identity).
- Logos are bundled assets only, never fetched (Play SMS-data rule). No logo files are added by this plan; the slot exists and falls back to the initial on the brand colour.
- Colours: tokens in `fincy_colors.dart` for both themes; each type colour meets WCAG 4.5:1 for text on its background in dark and light; spend and received differ by label and amount colour, not hue alone.
- Coverage 100% (app, engine), analyze clean, contract check clean, Gradle unit tests pass. No device/emulator/app launch. `shellTest` for widget tests.
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Task 1 (now): payee labels, brand colours, original SMS

- Engine: `LedgerEntry.displayPayee` (or an equivalent pure helper used by every row) per #102: counterparty if known; else for a paired self-transfer "From/To your {bank} account ••{last4}" using the pair's other side; else for a card bill "{bank or card issuer} credit card bill"; else "{method} payment · {bank}". Tests for each case, including Hindi-free plain English copy coming from the app's l10n (the engine returns a structured label kind + fields; the app formats it with l10n strings).
- `mobile/assets/parser/merchants.json`: add `color` (hex, the brand's primary colour) to merchants where it is well known; bump the merchants version; engine `Merchant.color` (nullable) exposed on `LedgerEntry` (e.g. `merchantColor`). Add `logoAsset` resolution: `assets/merchants/logos/<merchant-id>.png` if bundled (none yet; resolve via a generated or hand-kept set so a missing file is never requested).
- Pigeon: `readSmsBody(int inboxId, int receivedAtMillis)` → `SmsBodyMsg { String? body; String? sender; bool found }`. Android reads `Telephony.Sms` by `_id` and checks the date matches (±1 s) so a reused `_id` never shows the wrong message; needs `READ_SMS` (already held); returns `found=false` without permission or when missing. iOS returns not found. Kotlin unit test for the id+date check. Regenerate the contract.
- Transaction screen: "View original SMS" (Android only, hidden for manual and non-SMS entries) opening a sheet with sender, received time and the body (selectable text, monospace-free, `UI_RULES` sheet); "This message is no longer in your inbox" when not found; a short note "Read from your phone just now. Fincy doesn't keep a copy."
- Docs: `ARCHITECTURE.md` (Pigeon method, payee label rules, merchant colours), `SECURITY.md`/`GOOGLE_PLAY_COMPLIANCE.md` one line each (SMS body read on demand for display only, never stored or sent).

## Task 2 (after the #95 wave-2 work on Home lands): colour-coded rows and week graph A

- One shared transaction row widget used by Home Recent, the transactions list, top spends and search: type colour tokens (spend neutral, received teal, self-transfer blue-violet, card bill amber, check-this orange dashed), tile = logo asset → brand-colour initial → neutral cycled colour (stable per payee via a hash), type label coloured, amount coloured by type with sign/arrow (received "+", transfer "↔").
- Home week graph per #100 / mockup A, gated on `settledProvider`, with the "Reading your messages" state; amounts and average from the engine's week spend.
- Tests: each row type in dark and light (contrast asserted against the token pairs), tile fallback order, week graph labels/average/today/future days.
- Docs: `UI_RULES.md` (type colours and row anatomy), `ARCHITECTURE.md` §2.
