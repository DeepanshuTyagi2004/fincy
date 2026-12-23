# Fincy — Project Overview

## What Fincy is

Fincy is a personal finance app for the Indian market. It tracks a user's finances automatically by reading bank transaction SMS, categorises their spending, and shows clear analytics so they can manage and control their money better. Users do not enter expenses by hand. The app detects, understands, categorises and analyses financial transactions in the background.

Fincy is a **read-only financial intelligence layer**. It works alongside the user's existing banks and UPI apps (Google Pay, PhonePe, Paytm, BHIM, banking apps) and does not change how the user pays. It never adds a step to the user's payment journey.

## The problem it solves

Most expense trackers fail because they depend on manual entry, and people stop entering expenses after a few days. In India, nearly every transaction already produces a signal: a bank SMS, a UPI app notification, or both. Fincy turns those existing signals into a complete, categorised view of where the user's money goes, without any extra effort from the user.

Peer-to-peer (P2P) UPI payments are a large share of Indian spending and are the hardest to categorise: a payment to a personal UPI ID can be rent, groceries from a local shop, or a share of a dinner. Fincy combines each user's own patterns with what other users have taught it to categorise these without asking.

Shared spending is common (flatmates, trips, group dinners), but bill-splitting apps need every expense entered by hand. Fincy already sees the payments, so it can track splits with little or no input.

## What Fincy does

### Tracking (core)

- **Detects transactions automatically.** On Android, bank transaction SMS are the primary source and UPI and banking app notifications are a secondary source. iOS does not let apps read SMS, so on iPhone an iOS Shortcuts automation passes incoming bank SMS to Fincy. Setup is a short guided flow: about 3 steps on iOS 27 and later, about 5 on iOS 17-26.
- **Imports and manual entry.** On both platforms, users can import bank statements and add transactions by hand. These are the fallback, not the normal workflow.
- **Extracts transaction details.** Amount, direction (debit or credit), date and time, bank, masked account, payment method, merchant, UPI ID, and reference numbers.
- **Counts each transaction once.** One payment often produces both an SMS and a notification. Fincy reconciles these into a single transaction.
- **Identifies merchants.** Different descriptions of the same merchant resolve to one merchant identity.

### Automatic categorisation

- **Categorises spending.** Categories include food, groceries, transport, fuel, shopping, rent, utilities, subscriptions, personal transfers, investments and more. A category can have subcategories (Transport: auto, cab, metro). Users can add custom categories and subcategories.
- **Learns the user's patterns and spending behaviour.** Fincy learns from each user's own corrections and history (who they pay, how much, when, how often) so that, over time, it categorises their spending without them stepping in. For a new kind of payment it asks first, then suggests, then categorises automatically once it is reliably accurate.
- **Shared UPI ID category registry.** When enough users have categorised the same UPI ID the same way, other users get that category as a recommendation, or applied automatically once it is reliable. This mainly helps P2P and small-merchant payments that no merchant database covers. Once at least 5 distinct users have categorised a UPI ID, the user sees its top 5 categories with the percentage of users who chose each, and the top one is the recommendation. Only general spending categories (for example cab, groceries, food) are shared; sensitive categories (for example loan or medical) are never shared or shown. Contributing to and using the registry is opt-in. Only privacy-preserving identifiers and categories are shared, never amounts, times or who paid whom (see Guiding principles 5).

### Shared expenses and splitting

- **Full bill-splitting functionality**, in the style of Splitwise: groups, shared expenses, who owes whom, running balances and settle-ups.
- **Works with people who do not use Fincy yet.** Users can split with other Fincy users, or keep adding splits with someone who has not joined. That person is identified by phone number, and the splits attach to them when they join. (If a legal check finds that storing a non-user's number is not allowed, people will need to join first; see `DECISIONS.md` #25.)
- **Settle-up without Fincy handling money.** The user records a settlement they made themselves, outside Fincy. Fincy does not open a UPI app or start a payment (#93).
- **Little manual entry.** Fincy infers splits from the user's patterns, for example a payment that recurs with the same flatmates, or money received back from the same people after a group payment. When it needs the user, it asks for the minimum input through whichever surface gives the best experience in that moment: a notification, a home-screen widget, or an in-app prompt.

### Analytics and insight

- **Explains finances clearly.** A dashboard shows monthly spending, income, cash flow, category breakdowns, trends, recurring payments, subscriptions, budgets and unusual transactions, explained in plain language.
- **Helps users control their finances**, not only see them: budgets, alerts on unusual spending, and insights on where money goes.

### Planned

- **Investment tracking** (mutual funds, stocks, SIPs and similar) alongside spending.
- More features for financial analysis and control will follow. Add them here as they are agreed.

## What Fincy does not do

- It does not make, intercept, route or modify payments. (Settle-up is a manual record only.)
- It does not add a required step to the user's payment journey, or interrupt it. Fincy observes a payment only after it has happened. The optional "Scan to pay" (#89) is switched off (#92, #94): UPI apps refuse payments that another app starts, and Fincy will not ask for a second scan.
- It does not replace UPI apps or require users to change banks or accounts.
- It does not make manual entry the normal workflow.
- It does not collect OTPs, UPI PINs, passwords or unrelated personal messages.
- It does not upload raw SMS content by default. Parsing happens on the device.

## Who it is for

Individuals in India who pay digitally (UPI, cards, net banking) and want to understand and control their spending without maintaining a ledger, including people who share expenses with flatmates, friends or family.

## Platform and scope

- **Market:** India.
- **Platforms:** Android and iOS, launched together. Every feature works on both. Only the way transactions come in differs (Android reads SMS and notifications; iOS uses a Shortcuts automation), and both platforms support statement import and manual entry.
- **Future data source:** Account Aggregator (AA), through an eligible partner arrangement. AA is not part of the initial product.

## Guiding principles

1. Automatic tracking is the core experience.
2. Privacy is a core requirement, not an afterthought. Financial data is handled with strong protections and explicit user consent.
3. Accuracy matters more than appearing to classify everything. When Fincy is unsure about a transaction, it says so.
4. User corrections are authoritative.
5. Any learning shared across users (including the UPI ID category registry) is opt-in and never exposes an individual's transactions.
6. Build a reliable, maintainable foundation before scaling.
7. Fincy is a minimal background analyser. It never interferes with the payment journey or makes a step mandatory. Features that touch payment time are not offered (#92): "Scan to pay" (#89) is switched off. If one is ever added, it must be at least as fast as the user's UPI app and never hold, route or alter the payment.
8. When Fincy needs the user, it asks for the least input possible, at a moment and on a surface that does not get in the way.

## Current status

Early stage. The Phase 0 architecture was approved on 2026-11-09 (`ARCHITECTURE.md`). Coding rules are in `CODING_RULES.md`. A monorepo holds a Flutter app scaffold (`mobile/`, Android and iOS) and a Node + Express backend scaffold (`backend/`). Feature implementation has not started. The Phase 0 architecture does not yet cover shared expenses or investment tracking.

For what is in progress and what comes next, see `STATUS.md`. For why things are the way they are, see `DECISIONS.md`.
