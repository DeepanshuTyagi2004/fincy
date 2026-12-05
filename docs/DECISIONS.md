# Fincy — Decision Log

Every significant decision about Fincy, newest last. This is the single decision log for product, architecture, stack and process. ARCHITECTURE.md describes the current design; this file records why it is that way.

## What to record

Record a decision when it:

- picks between real alternatives (a library, a stack, a data model, a protocol, a policy),
- changes or reverses an earlier decision,
- sets a constraint later work must follow (a privacy rule, a scope limit, a naming or layout rule),
- would make a future reader ask "why is it like this?"

Do not record routine implementation choices that the code already makes obvious.

## How to record

- Add a row at the bottom with the next number, the date (YYYY-MM-DD), the decision, and the reason.
- Record only decisions the owner has made or agreed to. A proposal that is not agreed goes in `STATUS.md` under "Waiting on owner", not here.
- Never rewrite an old row's meaning. To change a decision, add a new row that says "Supersedes #N", and set the old row's status to "Superseded by #M".
- If the decision changes the design, update ARCHITECTURE.md (or the relevant doc) in the same change.
- If the reason needs more than two sentences (alternatives weighed, trade-offs), add a short section under "Details" and link it from the row.

## Log

| # | Date | Decision | Reason | Status |
|---|---|---|---|---|
| 1 | 2026-11-07 | Flutter app with Android + iOS platforms, package `com.fincy.fincy` | Android-first with a path to iOS | Active |
| 2 | 2026-11-07 | SMS is the primary ingestion source; notifications secondary; AA future | SMS gives the broadest coverage in India without partner agreements | Active |
| 3 | 2026-11-09 | Business logic and all local state live in a pure-Dart package `packages/fincy_engine` behind one facade; `lib/features` is UI only (replaces the planned `lib/{core,data}` + `features/{ingestion,parsing,reconciliation,classification}`) | The build enforces "no Flutter in business logic" and single-writer state; the app cannot see tables or engine internals | Active |
| 4 | 2026-11-09 | Reconciliation is a pure set function over a re-derived neighborhood, not attach-on-arrival | Inbox scans, late notifications, refunds and re-parse make arrival order arbitrary; results must be order-independent and idempotent | Active |
| 5 | 2026-11-09 | User decisions are a separate authoritative layer that outranks all classification levels (changes the earlier §6 placement of corrections at level 4) | Principle 4: user corrections are authoritative; re-parse and re-classify can never overwrite them | Active |
| 6 | 2026-11-09 | Fincy stores no raw message text; the system SMS store is the re-parse source; notifications and deleted SMS are not re-parseable | Minimal privacy surface; a stored copy is one bug away from a log or an export | Active |
| 7 | 2026-11-09 | Native gate drops credential shapes before disk; residual OTP-with-amount may transit the encrypted queue ≤72 h, deleted on ack | A wider native OTP filter would drop real debit alerts that say "never share your OTP" | Active |
| 8 | 2026-11-09 | Native code gates and queues; Dart pulls with leases and acks after commit; a headless engine runs the same Dart entrypoint (with a kill switch) | One parsing implementation; at-least-once delivery plus idempotent identity gives exactly-once effect | Active |
| 9 | 2026-11-09 | One Pigeon contract source with a fingerprint handshake; gate rules derived from the Dart bundle | Prevents silent Kotlin/Dart drift (no hand-synced lists) | Active |
| 10 | 2026-11-09 | Non-financial messages are counted, never stored; generic templates off by default | ARCHITECTURE §5 "dropped early and never persisted"; principle 3, accuracy over appearance | Active |
| 11 | 2026-12-05 | Monorepo: Flutter app moved to `mobile/`, backend in `backend/`, shared `docs/` at the root | App and backend evolve together; the sync wire contract changes in one place | Active |
| 12 | 2026-12-05 | Backend is Node + Express 5 + TypeScript, replacing the planned FastAPI stack | Owner decision | Active |
| 13 | 2026-12-05 | Decisions are logged in `docs/DECISIONS.md` (moved from ARCHITECTURE.md §14); session handoff lives in `docs/STATUS.md`; session rules live in `CLAUDE.md` | Any new session, human or Claude, can pick up the work from the repo alone | Active |
| 14 | 2026-12-05 | Product scope: an Indian-market finance tracker that reads SMS, categorises spending automatically and gives analytics to help users manage and control their money | Owner's product definition (see PROJECT_OVERVIEW.md) | Active |
| 15 | 2026-12-05 | Categorisation learns each user's patterns and spending behaviour so that it works without the user stepping in | Manual categorisation is the same failure mode as manual entry | Active |
| 16 | 2026-12-05 | A shared, cross-user UPI ID → category registry gives recommendations (and auto-categorisation once reliable), mainly for P2P payments. Opt-in, under principle 5 | P2P UPI payments are common in India and no merchant database covers personal UPI IDs | Active |
| 17 | 2026-12-05 | Built-in bill splitting with full Splitwise-style functionality; splits are inferred from usage patterns, and the user gives minimal input through notifications, widgets or in-app prompts, whichever gives the best experience | Fincy already sees the payments, so splitting should not need manual entry | Active |
| 18 | 2026-12-05 | Fincy is a minimal background analyser and never adds a step to, or interferes with, the user's payment journey (principle 7) | Users must not change how they pay; any friction at payment time would hurt adoption | Active |
| 19 | 2026-12-05 | Investment tracking is on the roadmap, after the core tracking features | Owner's roadmap: full financial picture, not only spending | Active |
| 20 | 2026-12-05 | The UPI ID registry only uses general spending categories (for example cab, groceries, food). Sensitive categories (for example loan, medical) are never shared or shown. For a UPI ID, users see the top 5 categories with the percentage of users who chose each; the top one is the recommendation. Refines #16 | Gives useful P2P recommendations without revealing sensitive facts about the person who owns the UPI ID | Active |
| 21 | 2026-12-05 | Users can split bills with other Fincy users, and also with people who do not use Fincy yet. Splits with a non-user are kept and attach to that person when they join later. Refines #17 | Splitting must work from day one, before the user's friends install the app | Active |
| 22 | 2026-12-05 | Settle-up can open the user's UPI app with the amount filled in (UPI intent); the user completes the payment there. The user can also record a settlement they already made themselves. Fincy still never makes or intercepts the payment | Easy settle-up without Fincy handling money; covers settlements made outside the app | Active |
| 23 | 2026-12-05 | Deferred: on-screen popups (drawing over other apps) and investment tracking data sources. Decide when those features are scheduled | Not needed for current work | Active |
| 24 | 2026-12-05 | The UPI ID registry shows category percentages for a UPI ID only once at least 5 distinct users have categorised it. Refines #20 | Below that, a percentage can reveal what one person chose | Active |
| 25 | 2026-12-05 | A person who has not joined Fincy is identified in splits by phone number, so their splits attach when they join. If storing a non-user's phone number would break Indian data protection law (DPDP Act 2023), people must join Fincy before they can be added to a split instead. Refines #21 | Phone number is how Indian users already identify each other (UPI, contacts); legal compliance outranks convenience | Active, legal check pending |
| 26 | 2026-12-05 | Code must be clean and simple, easy for humans to read and change. Written with the ponytail plugin's "lazy senior dev" approach (YAGNI, stdlib and platform first, no unrequested abstractions), within the approved architecture. Rules in `CODING_RULES.md` | Owner rule: maintainable code that people can work with | Active |
| 27 | 2026-12-05 | Backend uses PostgreSQL by default and MongoDB only where a module clearly needs document storage, with the reason logged here first | Money, splits and balances need transactions; two databases only where the second one earns its cost | Active |
| 28 | 2026-12-05 | MikroORM is the ORM for both PostgreSQL and MongoDB (resolves the ORM choice open in ARCHITECTURE.md §11) | One TypeScript ORM supports both databases. Prisma 7 has no MongoDB connector and Prisma 8's MongoDB support is early access (checked 2026-12-05) | Active |
| 29 | 2026-12-05 | 100% line coverage, reached with feature-level tests; no tests for trivial code or for every small change, no test bloat; generated and native code excluded | Owner rule: full coverage without tests nobody needs | Active |
| 30 | 2026-12-05 | Android and iOS launch together, and every feature works on both. Replaces "Android first, iOS later" | Owner decision: target both platforms from launch | Active |
| 31 | 2026-12-05 | On iOS, transactions come in through an iOS Shortcuts "message received" automation that passes bank SMS to Fincy (setup should be one tap; feasibility check pending), bank statement import, and manual entry. Statement import and manual entry are on Android too | iOS gives apps no SMS or notification access; this is the closest to automatic tracking iOS allows | Active. Feasible (checked 2026-12-05, `IOS_INGESTION.md`); one-tap setup is not possible |
| 32 | 2026-12-05 | Features are tested with simple unit and integration tests only (Dart, widget, backend, native JUnit/XCTest). No emulator, simulator, device or running-app testing after features; no device UI automation. Device checklists remain only as a release QA reference | Owner rule: fast, simple verification during development | Active |
| 33 | 2026-12-05 | The Android and iOS device checklists (TESTING_CHECKLIST.md, "Release QA") are run on real devices before every release. Refines #32 | Background SMS capture, OEM battery killers, permission changes and the iOS Shortcuts automation can only be verified on real devices | Active |
| 34 | 2026-12-05 | Automatic tracking on iPhone supports iOS 17 and later: about 3 steps on iOS 27+ (add the ready-made shortcut, switch its automation on, Allow), about 5 guided steps on iOS 17-26. The iOS edge cases (screened senders, keyword coverage, personal messages caught by keywords, the automation going silent) are handled in the iOS ingestion design. Refines #31 (one-tap setup is not possible) | Apple does not let apps create or enable automations; supporting older iOS keeps automatic tracking for more users | Active |
| 35 | 2026-12-05 | The app uses Fincy's own design system built on Material 3: one look on Android and iOS, with native platform behaviour (back gesture, scrolling, pickers). Rules in `UI_RULES.md` | One UI to build and test; consistent brand on both platforms without losing platform feel | Active |
| 36 | 2026-12-05 | Every visual value (colours, type, spacing, radius, motion) comes from design tokens from day one; every screen handles safe areas, keyboard, text scale up to 200%, small screens, content extremes, the five data states and accessibility | Owner rule: consistent UI that covers edge cases from the start | Active |
| 37 | 2026-12-05 | Transaction facts and references are stored as columns on `source_events`, not in separate `event_facts_rows` / `event_refs` tables (ARCHITECTURE.md §9) | Simpler schema with the same information; one row per event | Active |
| 38 | 2026-12-05 | Until `v_ledger` exists, the ledger is read from `transactions` directly. `v_ledger` is added when classifications and user decisions exist | The view has nothing to merge yet; adding it early is unused code | Active |
| 39 | 2026-12-05 | Visual direction: monochrome base with one teal accent (Fincy Teal), built from three references the owner picked (Nexux Lab lead, Ayesha Riaz, Tino; `docs/design/INSPIRATION.md`). Draft tokens and mockups in `docs/design/fincy-theme/` | Owner choice: calm, premium look with one brand colour that works in both themes | Active |
| 40 | 2026-12-05 | The look adds glassmorphism (frosted panels, fluted glass hero on a Nexux-style home), a dot-matrix layer for numbers and charts, and a defined motion system with real transitions. Rules in `docs/design/fincy-theme/MOTION.md`; builds on #39 | Owner found the flat mockups too plain and asked for these | Active |
| 41 | 2026-12-05 | Adding a split is always one tap away: the centre + opens a chooser with Split, Add expense and the last 2-3 found payments as one-tap "Split this" chips. The Splits tab stays as it is | Owner choice: instant splits from any screen without a busier nav bar | Active |
| 42 | 2026-12-05 | The split flow starts from payments Fincy already found; typing an amount is the fallback for cash or missed payments | Keeps manual entry the fallback (PROJECT_OVERVIEW principle 1) | Active |
| 43 | 2026-12-05 | People for a split outside a group come from people the user split with before and from the phone's contacts. This needs the contacts permission, asked only when the user opens the contacts list, with typing a phone number as the fallback. `GOOGLE_PLAY_COMPLIANCE.md` and the iOS privacy details must cover it before it ships | Owner choice: finding anyone quickly matters more than avoiding the permission | Active |
| 44 | 2026-12-05 | Light theme direction: light pages with real card depth (borders, layered shadows), a dark "ink" panel carrying the fluted sculpture as each screen's anchor (Home hero, bill card), softer dots lit in grey and teal. Dark theme unchanged | Owner found light mode washed out, flat and noisy | Active |
| 45 | 2026-12-05 | Dot matrix stays the data style for numbers and charts (#40 unchanged). Considered and not taken: capsule bars with rolling digits, Meter (seven-segment), Station board (split-flap), Mint (halftone, guilloche, microprint), Pulli (kolam), Paisa (coins) | Owner compared them on the same data and preferred dot matrix | Active |
| 46 | 2026-12-06 | Insights shows spending by category as a dot donut: one ring of dots (a pair per 1%) split into category arcs with a gap between them, including Others; tapping a category (arc or chip) lights it teal and the centre shows its amount in dot digits and its share; amount and change vs last month sit under the chart. Replaces the glass category bubbles | Owner picked it from four options (dot donut, better bubbles, dot waffle, split bar with ranked list) | Superseded by #47 |
| 47 | 2026-12-06 | Insights shows one dot pie per category, in a cluster of circles sized by share (like the earlier bubbles): each circle has a ring of dots lit clockwise to its share, with icon, name, share and amount inside; tapping a circle lights it teal and the line under the chart shows its amount and change vs last month. Supersedes #46 | Owner asked for multiple pie charts of different sizes, like before, in the dot style | Active |
| 48 | 2026-12-06 | Light Home matches dark Home: the dark fluted sculpture band runs full-bleed behind the greeting, hero and action row, ending with rounded corners; the rest of the page is light. Replaces the ink hero card on light Home from #44; the Split bill card keeps its ink panel | Owner asked for light Home to look like the dark one | Superseded by #49 |

## Details

None yet.
| 49 | 2026-12-06 | Light Home uses the same layout as dark Home in light colours: the light fluted sculpture runs full-bleed behind the greeting and hero, light glass on top, no dark band. Supersedes #48; the Split bill card keeps its ink panel (#44) | Owner asked for a light background on light Home | Active |
