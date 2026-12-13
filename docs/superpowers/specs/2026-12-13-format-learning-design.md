# Learned bank formats

Date: 2026-12-13. Decisions: #196, #197, #198, #199.

**Status: deferred (#199), not approved, nothing built.** If resumed: leave Gmail out (SMS and app notifications only; Limited Use covers Gmail-derived data and the repo is public), call the LLM through OpenRouter (`OPENROUTER_API_KEY` in dotenvx, providers with no training and no retention) instead of the Anthropic SDK, then get the owner's approval of this doc before planning.

## Intent

Fincy misses money when a bank message has a format it cannot read: no template matches and the generic reader fails or is unsure. The owner's ₹480 slice credit was one case (`docs/superpowers/specs/2026-12-13-missed-money-design.md`). Writing templates by hand only covers formats someone has seen.

The goal is for Fincy to learn a format the first time any opted-in user meets it, and to read it for every user of that bank after the owner approves it. No message text, amount, name, account or reference ever leaves a phone (#6, #196).

## Goals

- On the phone, pick only bank messages Fincy failed to read, and turn each into a skeleton that holds no personal data.
- Send each distinct skeleton once, only for users who opted in.
- On the backend, draft a template from one skeleton (#197) with a cheap LLM, check it, and open a GitHub pull request that adds it to the parser bundle with a test (#198).
- The owner reviews and merges. The next app release ships it, and the bundle version bump re-reads old SMS and mail.

## Non-goals

- Over-the-air bundle updates (#198). They come later, with signed deltas.
- Statement PDFs. The statement reader has no templates; a later phase may send header skeletons.
- Re-reading old notifications. Notifications are not stored (#6), so a learned notification format only reads future notifications.
- Categorisation or payee learning. This feature only learns how to read amount, direction, account, payee and reference from a message.

## Anti-goals

- Any personal data in an upload: an amount, a date, a name, a payee, an account or card ending, a UPI id, a reference, a phone number, an OTP, or any word not in the fixed vocabulary.
- An upload without the user's opt-in.
- A learned template that reads messages an existing template already reads, or messages from another sender.
- A learned template reaching phones without the owner merging its pull request.
- An LLM call per message (COMMON_FOOTSHOTS "No LLM per SMS"). The LLM runs once per distinct format, on the server.

## Design

### 1. Candidates (engine, pure Dart)
A message is a candidate when all of these hold:
- Its channel is SMS, email or notification.
- It comes from a bank source: an SMS from a listed bank sender, or from an unlisted sender that passes the existing gate (money word, amount, account mask); a Gmail message from a bank sender (bundled or user-added); a notification from an allowlisted app.
- Fincy failed to read it: the outcome is `Unknown(noTemplate)`, or it was read only by the generic reader and is held as "Check these" (needs review).
- It is not an OTP, promo, reminder, loan ad, not-completed or balance-only message. The existing gate and parser already decide this.

Candidates are found during ingest, when the message text is in memory. The text is never stored (#6). Only the skeleton is queued.

### 2. Skeleton (engine, pure Dart)
`String? skeletonOf(String text, Vocabulary vocabulary)` returns the skeleton, or null when it cannot be made safe.
- Collapse whitespace and keep the original line breaks as `\n`.
- Replace, in this order: OTP-like codes → refuse (null); UPI ids → `<UPI>`; email addresses and URLs → `<LINK>`; account or card masks (`XX1234`, `****1234`, `a/c 1234`) → `<ACC>`; amounts with a currency (`Rs 1,234.50`, `INR 1234`, `₹1,00,000`) → `<CUR> <AMT>`, keeping the currency word apart so the template can match it; bare decimals → `<AMT>`; dates and times in every bank format → `<DATE>` / `<TIME>`; phone numbers → `<PHONE>`; any run of letters and digits with 6 or more characters that contains a digit → `<REF>`; any remaining number → `<NUM>`.
- Every word left is checked against the vocabulary: lower-case match, so case is not data. A word outside it becomes `<W>`. A run of `<W>` collapses to `<W>+`, so the skeleton does not reveal how many words a name had.
- Self-check: the result must contain no digit and no word outside the vocabulary. Otherwise return null.

The vocabulary lives in the parser bundle as a `formatVocabulary` list: bank-message words (debited, credited, a/c, avl, bal, upi, ref, on, to, from, via, your, has, been, txn, info…), the bundle's money words, and every bank name and sender code in the bundle. Growing it is a bundle change like any other.

Example. Text: `Rs 480.00 credited to your slice A/c XX7734 from RAHUL KUMAR on 13-12-26. UPI Ref 634512345678. Avl Bal Rs 9,520.00`
Skeleton: `<CUR> <AMT> credited to your slice a/c <ACC> from <W>+ on <DATE>. upi ref <REF>. avl bal <CUR> <AMT>`

### 3. Queue and upload (app + engine)
- An engine table `format_queue(hash TEXT PRIMARY KEY, channel, source, skeleton, bundle_version, queued_at, sent_at NULL)`. `hash` is SHA-256 of `channel|source|skeleton`. The skeleton holds no personal data, so it may be stored. The same hash is queued once.
- The app uploads unsent rows on app open, signed in and opted in, at most 20 a day, in one batch: `POST /v1/formats`. A 2xx marks them sent. A failure leaves them for the next open.
- The queue is cleared on sign-out wipe and on opt-out. Rows are kept 30 days after sending, so the same format is not sent again, and then deleted.

### 4. Opt-in (app)
- A Settings switch "Help Fincy read more banks", off by default, with a short disclosure: what a skeleton is, an example, and that no amount, name or number is sent. The disclosure is shown before the switch turns on.
- When the queue first holds a format and the user has not decided, Home shows one notice: "Fincy couldn't read some messages from {source}. Share their format? No amounts, names or numbers are sent." The actions are Share (turns the switch on) and No thanks (remembered, never asked again). *(Claude's call: the notice is the only way most users would find the switch.)*
- The flag is stored on the backend user like the UPI registry's (`users.format_share_opt_in`) and checked by the endpoint. It is separate from `registry_opt_in`.

### 5. Endpoint (backend)
`POST /v1/formats` with a body of `{formats: [{channel: 'sms'|'email'|'notification', source: string, skeleton: string, bundleVersion: int}]}` (1-20 items). It requires auth and opt-in (403 `format_opt_in_required`), and is rate limited per user (20 a day).
- The server repeats the skeleton self-check (no digit, length ≤ 1,000, only `<…>` tokens and the vocabulary shipped with that `bundleVersion`). It drops any item that fails, counts the drop, and never stores it.
- Tables: `format_samples(hash PK, channel, source, skeleton, first_seen, user_count, status: new|drafted|rejected|pr_open|merged)` and `format_votes(user_id, hash, PK(user_id, hash))`. Votes are deleted with the account.

### 6. Drafting (backend job, pg-boss)
For each `new` sample (#197: one user is enough):
- **The LLM labels; the server builds the regex** *(Claude's call: an LLM never writes the regex, so it cannot produce one that compiles but misreads)*. The model (Claude Haiku, `claude-haiku-5-5`) gets the skeleton and that bank's existing templates as examples. It returns JSON: `direction` (debit|credit|null if it is not a payment), `method`, `kind` (normal|cardPayment), and for each placeholder its role: `amount`, `balance`, `account`, `counterparty`, `upi`, `reference`, `date` or `ignore`. Exactly one `amount` is required. A `null` direction marks the sample rejected.
- The server turns the labelled skeleton into a pattern. Literal text is escaped. `<AMT>` labelled amount becomes `(?<amount>[\d,]+(?:\.\d+)?)`, `<CUR>` becomes `(?:rs\.?|inr|₹)`, `<ACC>` labelled account becomes `(?<account>…)`, `<W>+` labelled counterparty becomes `(?<counterparty>[^\n]+?)`, other placeholders become non-capturing groups, and whitespace becomes `\s+`. The pattern uses the same named groups and style as the bundle's templates.
- **Checks before a pull request.** The pattern compiles. It matches a synthetic message rendered from the skeleton (fixed sample values per placeholder) with the labelled amount and direction. It passes the #88 safety checks (amount positive, below ₹1 crore, not the balance, direction word agrees). If the source is a known bank, it is scoped to that bank's senders. A draft that fails is marked rejected, with the reason counted.
- Cost: one small call per distinct format, about a tenth of a cent.

### 7. Pull request (backend job)
For each drafted sample, the job uses the GitHub REST API with a fine-grained token limited to this repository's contents and pull requests:
- It opens a branch `learned/<hash8>` from `main` and edits `mobile/assets/parser/bundle.json`. It adds the template (`id: learned_<bank>_<hash8>`, `rev: 1`, `verified: false`, `note: "learned from skeleton <hash8>"`, `channels: [<channel>]`). For an unlisted SMS sender or an unknown email domain, it adds a bank entry with that sender or domain and the name `Unknown (<source>)` for the owner to rename.
- It appends the synthetic message to the right fixture file with its expected facts (`test/fixtures/sms.json`, `email.json` or `notifications.json`), so the existing fixture tests cover it.
- It does not bump the bundle version. The owner bumps it once per release, so learned templates do not conflict with each other.
- The pull request body shows the skeleton, the labels, the pattern and the synthetic message, and asks the owner to check the bank name.
- CI runs the parser corpus and fixture tests. A template that breaks another bank's messages fails before review.
- When the pull request is merged or closed, the sample's status is updated by polling. A closed pull request marks it rejected, so it is not drafted again.

### 8. Feedback (phase 3)
When a user corrects a payment read by a `learned_*` template (amount, direction, "not a payment"), an opted-in app sends `{templateId, correction: amount|direction|notPayment}`. The server counts these per template and comments on a GitHub issue per template when the count crosses 3. *(Claude's call.)*

## Approaches considered

- **Approval:** a GitHub pull request (picked, #198), an admin page with over-the-air delivery, or automatic release after 5 users (rejected by the owner).
- **Who writes the regex:** the LLM (rejected: a plausible regex can misread money), or the LLM labels placeholders and the server builds the regex (picked).
- **Privacy unit:** raw text (rejected, #6, Play, Gmail Limited Use), redacted text with names masked (rejected: free text leaks too easily), or a vocabulary-whitelist skeleton (picked: anything unknown becomes `<W>`).

## Compliance and docs (before release)

- `GOOGLE_PLAY_COMPLIANCE.md`: skeletons are SMS-derived data sent off the device for a core feature (reading payments) with opt-in and disclosure. Update the Data safety form ("Financial info / other: message formats, not content") and the Permissions Declaration text. Owner to check with Play policy.
- `SECURITY.md` and `site/privacy.html`: describe the skeleton, the opt-in and the retention.
- Gmail Limited Use: a skeleton is derived from Gmail data, so the Limited Use statement must cover it. Owner to confirm with Google's policy, because #110 kept every Gmail-derived item on the phone.
- `COMMON_FOOTSHOTS.md`: note that the LLM is per format on the server, never per message.
- New backend dependencies: `@anthropic-ai/sdk` (key `ANTHROPIC_API_KEY` in dotenvx, #79) and a GitHub token (`GITHUB_FORMATS_TOKEN`, fine-grained, one repository).

## Phases

1. Skeleton, vocabulary, candidates, queue (engine); opt-in switch, Home notice, upload (app); endpoint and tables (backend).
2. The drafting job (LLM labels, server-built pattern, checks) and the pull request job.
3. Correction feedback.

## Builder check answers (Claude's calls unless marked)

1. **`source` is limited and checked.** SMS: the sender code only (the bundle's `senderCode` form, letters only, the DLT prefix such as `AD-` stripped). A sender with any digit (a phone number or long code) is never a candidate. Email: the domain only (`@hdfcbank.net`), never the address. Notification: the app package. The server accepts `source` only as `^[A-Z]{3,9}$` (SMS), `^@[a-z0-9.-]+\.[a-z]{2,}$` (email) or a package-name pattern (notification), and drops anything else. Only this checked `source` may appear in a pull request.
2. **Vocabulary location.** The vocabulary is its own file, `mobile/assets/parser/format_vocabulary.json`, shipped in the app. The backend reads the same file from the monorepo at build time. The vocabulary only ever grows, so the server checks every upload against the current list, whatever its `bundleVersion`. Old apps' skeletons are a subset. `bundleVersion` is kept only for the record.
3. **Checks beyond the synthetic message.** The drafting job also runs the pattern against every message in the corpus and fixture files (`sms_corpus.json`, `sms.json`, `email.json`, `notifications.json`). A match on any message from another sender, or on any message an existing template already reads, rejects the draft. Placeholder regexes reuse the shapes the bundle already uses for dates, references and UPI ids (the builder picks them from existing templates). Patterns are compiled case-insensitive, as all bundle patterns are (`bundle.dart:265`, `caseSensitive: false`). The skeleton loses case, which does not matter. It also loses word counts, which `<W>+` absorbs. The owner's review is the final check on real variants.
4. **`verified: false` reads normally.** `verified` has no effect at runtime: unverified templates already parse as exact under #88's safety checks. So a merged learned template reads the payment and counts it. Nothing extra is needed.
5. **Signed out or not yet decided.** Candidates are queued on the phone regardless of opt-in: a skeleton holds no personal data and stays on the device until the user opts in. Nothing is uploaded unless the user is signed in and opted in. The Home notice shows only to a signed-in user who has not decided. Opting out or a sign-out wipe deletes the queue.
6. **Pull request conflicts.** One pull request per format. Every open learned pull request appends to the same array, so after any merge the job re-creates each open learned branch from the new `main` (polling GitHub's `mergeable` state) and force-pushes only `learned/*` branches. The owner never rebases by hand.
7. **Queue after a bundle bump.** When the bundle version rises, unsent queue rows from an older version are deleted. The rescan that follows queues again only the formats the new bundle still cannot read. Sent rows keep their hash for 30 days, so the dedupe still holds.
8. **External calls behind interfaces.** The Anthropic and GitHub clients sit behind small interfaces in the backend (like the existing ports in `backend/src/modules/ports.ts`), with fakes in tests. Real keys come from dotenvx. Both jobs are off unless their keys are set.

## Left to the builder

- The exact vocabulary list (start from the bundle's money words, bank names, and the words in the current SMS corpus fixtures that are not names).
- The synthetic sample values per placeholder.
- How the pull request job batches when many samples arrive at once (one pull request per sample is the default).

## Owner to check

- The Claude's calls above: the Home notice ask, the LLM-labels-only design, and the feedback threshold of 3.
- Play policy and Gmail Limited Use for skeletons, before release.
- The backend is not deployed yet (#78). Both jobs need it running with the two keys.
