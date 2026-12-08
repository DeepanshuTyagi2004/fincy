# Gmail, notifications, linked payments and ledger polish — design

Date: 2026-12-08. Branch `feat/gmail-and-ledger-polish`. Decisions #103-#108.

## Why

- Some banks send no SMS for small payments (for example under ₹500). Fincy misses them. Bank alert emails and UPI app notifications carry them (#103).
- Money that goes back and forth with one person (₹2,000 in, ₹600 out, ₹600 back) inflates monthly totals. The owner wants such chains flagged and, on the user's OK, counted as one net transaction (#105).
- The Home week graph distorts and is hard to read. The owner wants a month calendar instead, with a full-screen calendar to drill into a day, and every chart tappable (#106).
- Top spends in Insights are not colour-coded like other rows; "Your patterns" cards look poor; merchants have no logos (#107, #108).

## Goals

1. **Gmail source (both platforms).** Link Gmail with OAuth (`gmail.readonly`) in onboarding and Settings. Fetch only messages from bank senders (bundled list plus senders the user adds). Parse on the phone, keep only transaction facts, never store or upload email text. Unlink any time.
2. **Notification source (Android).** A `NotificationListenerService` reads allowlisted UPI and bank app notifications only (never SMS apps), queues gated payment ones on the phone and hands them to the engine on app open.
3. **One transaction per payment across SMS, email and notifications.** Same reference + amount + direction links (exists). New: without a reference, a single candidate with the same amount and direction, compatible bank and account, inside the channel window, merges.
4. **Linked payments.** Detect back-and-forth chains with one counterparty. Count them normally until the user decides; flag them; on "Club", count the net once; a clubbed entry has its own colour and opens to its member transactions; "Keep separate" is remembered.
5. **Month calendar.** Home card shows this month as a dot calendar lit by daily spend. Tap opens a full-screen month calendar (swipe months, tap a day to list that day's transactions).
6. **Every chart is tappable** and opens the most specific view (calendar, filtered transactions, budget, category).
7. **Top spends** rows use the same merchant tile and type colours as transaction rows.
8. **Your patterns** redesigned as cards in the app's dot-matrix style.
9. **Merchant logo library** bundled in the app.

## Non-goals

- Outlook, Yahoo or IMAP (later, behind the same email source interface).
- Google verification submission (owner, later). We build in Google's Testing mode.
- iOS notification reading (not possible).
- Background email sync (sync runs on app open and resume, like SMS catch-up).
- The info (i) button on every screen (later scope).
- Live SMS receiver.

## Anti-goals

- Any email text, subject or sender list leaving the phone, or reaching crash or analytics reports. That would break the privacy promise and pull in Google's CASA audit.
- Downloading non-bank emails.
- Clubbing transactions without the user's OK.
- A notification allowlist that includes SMS apps (Play policy).
- Totals that double-count a payment seen in two channels.

## Approaches considered

- **Email:** Gmail API over OAuth on the device (picked) vs IMAP with an app password (scary, full mailbox) vs forwarding to a Fincy address (mail reaches the server). Owner picked OAuth, Gmail only (#103).
- **Gmail client:** plain `http` calls to the Gmail REST API (picked; `http` is already a dependency) vs the `googleapis` package (large generated package for two endpoints).
- **Tokens:** short-lived access tokens from `google_sign_in`'s authorization client on each sync (picked; no refresh token, no server) vs a server-side token exchange (puts Gmail access on a server, triggers CASA).
- **Linked payments counting:** count normally and ask (owner's choice) vs auto-club.
- **Logos:** bundled Simple Icons SVGs (CC0) drawn as a glyph on the brand-colour tile (picked; no network, no third party learns merchants) vs a logo API at runtime (leaks merchant names).

## Design

### Engine (pure Dart, `fincy_engine`)

- **Channels.** New `Channel { sms, email, notification }`. `source_events` gains `channel` (default `sms`) and `externalId` (Gmail message id or notification key). Schema v7.
- **Ingest API.**
  - `Future<IngestReport> ingestEmails(List<IncomingEmail>)`: `IncomingEmail { messageId, from (address), subject: RawText, body: RawText (plain text), receivedAt (UTC) }`.
  - `Future<IngestReport> ingestNotifications(List<IncomingNotification>)`: `IncomingNotification { key, packageName, title: RawText, text: RawText, postedAt (UTC) }`.
  - Dedupe: `(channel, externalId)` unique; fingerprint fallback as for SMS.
- **Parsing.** Bundle v3 adds `emailSenders` per bank (exact addresses and domains) and `notificationApps` (package → app id, optional bank). Templates gain optional `channels` (default `["sms"]`). Email and notification text goes through the same template engine, then the generic "unsure" reader. Email bodies arrive as plain text (the app converts HTML). User-added senders live in a new table `email_senders(address PK, bankId?, addedAt)`; mail from them that no template reads goes through the generic reader and is marked unsure.
- **Cross-channel merge.** After reference matching, a non-SMS event with no reference match merges into an existing transaction when exactly one candidate has the same amount and direction, a compatible bank (equal or one unknown) and account (equal last 4 or one missing), inside the window (email 6 h, notification 15 min). Two or more candidates: no merge, new row marked unsure. SMS facts win; other channels fill empty fields. Detail rows show the sources ("SMS · Email").
- **Linked payments.** A group is 2-8 transactions with the same counterparty key (UPI id, else normalised payee), both directions present, each gap ≤ 72 h, whole span ≤ 7 days, none of them transfers or card bills. Tables `txn_groups(id, memberKey unique, status suggested|clubbed|separate, createdAt, decidedAt)` and `txn_group_members(groupId, txnId)`. `memberKey` is the sorted member ids; a new member creates a new suggestion, and "separate" is kept per member set. When clubbed, the net (credits minus debits) counts once: one anchor carries the net amount and direction (net 0 shows as "Settled · ₹0"), members leave totals. Every engine aggregate (month and period summaries, top spends, heatmap, budgets, compare, daily spend, patterns) uses the effective amount. API: `watchLinkSuggestions()`, `clubGroup(id)`, `keepSeparate(id)`, `unclub(id)`, `groupDetail(id)`.
- **Daily spend.** `Future<Map<DateTime, Paise>> dailySpend(DateTime fromUtc, DateTime toUtc)` keyed by IST day.

### App (Flutter)

- **Gmail.** `GmailLink` service: link (`GoogleSignIn.instance.authenticate()` then `authorizationClient.authorizeScopes([gmail.readonly])`), silent token on sync (`authorizationForScopes`), unlink (revoke the token, `disconnect()`, clear state; dialog option "Also remove transactions found only in email"). `GmailClient` over `http`: `messages.list` with `q = from:(…) after:<epoch>`, then `messages.get?format=full`, MIME walk, base64url decode, `text/plain` else HTML-to-text. Backfill the last 12 months newest first, then catch-up from the last sync minus 1 day on every open and resume. State (linked address, last sync) in secure storage. Errors: offline, revoked consent (shows "Reconnect Gmail"), quota (back off).
- **Onboarding.** New step `email` after `banks` on both platforms: disclosure screen (what is read, that only bank emails are fetched, everything stays on the phone, unlink any time) → Google consent. New step `notifAccess` (Android) after `email`: disclosure → system notification access settings.
- **Settings.** "Your data" gains **Email** (linked account, last sync, Sync now, bank senders list with add and remove, Unlink) and **Payment app notifications** (on or off, opens system settings).
- **Android listener.** `FincyNotificationListener` with allowlist (Google Pay, PhonePe, Paytm, BHIM, CRED, Amazon, slice and major bank apps), the same gate as SMS (rupee amount, not OTP), queue in app-private no-backup storage (minimal fields, capped, oldest dropped), Pigeon `notificationAccessState`, `openNotificationAccessSettings`, `drainNotifications(limit)`.
- **Linked payments UI.** Flagged rows show a "Linked?" chip; Home and Insights show a card "These look like one payment" listing members with **Club** and **Keep separate**. Clubbed entries use a new type colour (`linked`, magenta) and open a group page with the net and member rows and **Unclub**.
- **Month calendar.** Home `MonthCalendarCard` replaces `WeekCard`: month name, total, Mon-Sun header, a dot per day lit in 5 levels (habits colours), today ringed, future days dim. Tap opens `/calendar` full screen: month grid sized to the screen, each cell shows the date, a dot and a compact amount; swipe or arrows change month; tapping a day lists its transactions below with `TransactionRow`.
- **Tappable charts.** Habits heatmap cell → transactions in that weekday and time band; trends bar → calendar for that month; compare day card → calendar; budgets gauge → budget's transactions; Insights dot bars → calendar. Category pies already tap.
- **Top spends.** Rows use `TxnTile` (logo or brand initial) and spend type colours.
- **Your patterns.** Cards: lit category tile, title, facts as small stat chips (times, typical amount, time window), "Goes to {category}" pill, a full-width button row (primary "Yes, {category}", ghost "Not this"). Automatic ones become compact rows with a switch. Habits become two-column tiles with a big dot-digit number. `habits_page.dart`'s duplicate `_AskRow` goes.
- **Logos.** Simple Icons SVGs for merchants in `merchants.json` that it covers, drawn in the tile's ink colour on the brand colour via `flutter_svg`; a generator script under `mobile/tool/` and a license note.

## Owner actions (testing mode)

- Google Cloud project: OAuth consent screen in Testing, add test users, enable Gmail API, add the `gmail.readonly` scope; Android client (package `com.fincy.fincy`, debug and release SHA-1); iOS client and URL scheme (iOS Google config is missing today).

## Left to the builder

Exact template regexes, email sender addresses (best-known; user can add), allowlist package names (verify), copy, spacing within tokens, test fixtures.
