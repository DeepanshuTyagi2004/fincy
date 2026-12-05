# Fincy — Project Overview

## What Fincy is

Fincy is a personal finance app for the Indian market that tracks a user's spending automatically. Users do not enter expenses by hand. The app detects, understands, categorises and analyses financial transactions in the background.

Fincy is a **read-only financial intelligence layer**. It works alongside the user's existing banks and UPI apps (Google Pay, PhonePe, Paytm, BHIM, banking apps) and does not change how the user pays.

## The problem it solves

Most expense trackers fail because they depend on manual entry, and people stop entering expenses after a few days. In India, nearly every transaction already produces a signal: a bank SMS, a UPI app notification, or both. Fincy turns those existing signals into a complete, categorised view of where the user's money goes, without any extra effort from the user.

## What Fincy does

- **Detects transactions automatically.** Bank transaction SMS are the primary source. UPI and banking app notifications are a secondary source.
- **Extracts transaction details.** Amount, direction (debit or credit), date and time, bank, masked account, payment method, merchant, UPI ID, and reference numbers.
- **Counts each transaction once.** One payment often produces both an SMS and a notification. Fincy reconciles these into a single transaction.
- **Identifies merchants.** Different descriptions of the same merchant resolve to one merchant identity.
- **Categorises spending.** Categories include food, groceries, transport, fuel, shopping, rent, utilities, subscriptions, personal transfers, investments and more. Users can add custom categories.
- **Learns from the user.** Peer-to-peer UPI payments are hard to categorise. Fincy learns from each user's own corrections and history. It asks first, then suggests, then categorises automatically once it is reliably accurate.
- **Explains finances clearly.** A dashboard shows monthly spending, income, cash flow, category breakdowns, trends, recurring payments, subscriptions, budgets and unusual transactions, explained in plain language.

## What Fincy does not do

- It does not make, intercept, route or modify payments.
- It does not replace UPI apps or require users to change banks or accounts.
- It does not make manual entry the normal workflow.
- It does not collect OTPs, UPI PINs, passwords or unrelated personal messages.
- It does not upload raw SMS content by default. Parsing happens on the device.

## Who it is for

Individuals in India who pay digitally (UPI, cards, net banking) and want to understand their spending without maintaining a ledger.

## Platform and scope

- **Initial platform:** Android, because SMS-based tracking depends on Android SMS access.
- **Later:** iOS. The architecture keeps a path open for it.
- **Future data source:** Account Aggregator (AA), through an eligible partner arrangement. AA is not part of the initial product.

## Guiding principles

1. Automatic tracking is the core experience.
2. Privacy is a core requirement, not an afterthought. Financial data is handled with strong protections and explicit user consent.
3. Accuracy matters more than appearing to classify everything. When Fincy is unsure about a transaction, it says so.
4. User corrections are authoritative.
5. Any learning shared across users is opt-in and never exposes an individual's transactions.
6. Build a reliable, maintainable foundation before scaling.

## Current status

Early stage. A monorepo holds a Flutter app scaffold (`mobile/`, Android and iOS) and a Node backend scaffold (`backend/`). Architecture and planning documents (Phase 0) come next. Feature implementation starts only after the architecture is reviewed and approved.
