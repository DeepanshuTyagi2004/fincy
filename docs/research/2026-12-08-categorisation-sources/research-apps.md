# India spend categorisation: how apps do it (research, 2026-12-08)

Labels: CONFIRMED = primary source (vendor/regulator/paper). REPORTED = secondary, forum, blog. Gaps stated at end.

## 1. Per-app inputs and methods

- Fold: input is Account Aggregator, plus Gmail (see below). Uses Setu "UPI Insights" API to turn VPA strings like "nextbillion@ybl" into merchant name and type. CONFIRMED https://setu.co/blog/a-deeper-look-inside-fold-s-categorisation-engine
- Fold's own engine "F1": embeddings in a Qdrant vector DB. New txn retrieves top-k similar past txns, heuristics pick best tag, standardise merchant name. Fold admits "Machine learning models are never completely right by design"; older rule-based tagging was inaccurate because descriptions are unstandardised. No accuracy number published. CONFIRMED https://fold.money/blog/automating-transaction-tagging
- Fold user tagging: edits are stored as user-specific embeddings and applied to future txns (example: "Ramesh Tea Stall" retagged "Chai Shop"). CONFIRMED same Fold post. P2P handling not described there.
- Fold CTO says relying on MCC leads to inaccurate categories. REPORTED (search summary of Fold material, not independently re-fetched): https://fold.money/blog/introducing-f1
- Fold Gmail path: only relevant transaction emails processed on device, then amount/merchant/time sent to servers. REPORTED: https://apps.apple.com/in/app/fold-money/id1626994334
- Jupiter: bank-integrated (own banking partner data). Team said P2P categorisation still needs work; app remembers category per payee; users told to recategorise "Miscellaneous"/"Transfers". Users report wrong auto-tags ("8 outta 10 times") and transfers mislabelled as fund transfer. Self-transfer marking hides txns as "Excluded from spends". REPORTED (community forum, staff replies): https://community.jupiter.money/t/categories-and-tags-should-be-improved/37305 , https://community.jupiter.money/t/categorisation-of-transactions/41 , https://community.jupiter.money/t/spend-categories/48164
- Jupiter users ask for "not a spend" / ignore option for wallet, refund, self-transfer; tags vanished after an update. REPORTED https://community.jupiter.money/t/revamped-spends-tracking-on-jupiter/43196?page=2
- Fi Money: no source found.
- CRED Money: Account Aggregator (partner Finvu). REPORTED https://analyticsindiamag.com/ai-insights-analysis/cred-money-personal-finance-manager-with-advanced-data-science/ and https://techcrunch.com/2024/07/24/cred-launches-personal-finance-manager-for-indias-affluent/
- INDmoney: Account Aggregator, structured feeds, not SMS (comparison blog, weak). REPORTED https://getfinny.app/blog/best-expense-tracker-apps-india-2026
- ET Money: listed as SMS-based by a competitor blog only. REPORTED same getfinny URL. No official doc found.
- Moneyview: SMS-based; reads transactional SMS after permission, reports filter by payee/payer and tag. CONFIRMED https://moneyview.in/money-manager and https://moneyview.in/money-view-app-faq . No contact-based P2P tagging found.
- Walnut/Axio: SMS parsing. A blog claims 85-90% accuracy with no source; same blogs say parsing breaks on varied bank formats and dual SIM. REPORTED (low quality, commercial) https://getfinny.app/blog/best-expense-tracker-apps-india-2026 , https://moonproduct.pages.dev/insights/upi-expense-tracker-india-2026
- Paytm: PSP itself, so it has the VPA/merchant data. Auto-categorisation launched Sept 2025, monthly "Spend Summary", customisable spend tags. Categories listed: groceries, dining, rent, entertainment, travel, utilities, health. Vendor claims only, no accuracy. CONFIRMED (vendor) https://paytm.com/blog/payments/paytm-introduces-automatic-spend-categorization-and-monthly-spend-summary-for-smarter-expense-tracking ; tags: https://digitalterminal.in/solutions/paytm-app-update-offers-customizable-spend-tags-and-smarter-financial-insights (REPORTED)
- Google Pay: assigns categories from "information about the businesses involved"; falls back to "Other". CONFIRMED https://Support.Google.Com/googlepay/answer/10197135
- PhonePe, Spendee/Money Manager, Cube, Spenny: nothing found.
- Pattern: AA apps (Fold, CRED, INDmoney) get only narration/VPA strings; PSP apps (Paytm, GPay) have richer merchant data; SMS apps get least. No app publishes an independently audited accuracy figure.

## 2. P2P handling observed

- Common pattern: user retags, app remembers per payee/VPA (Jupiter, Fold). Both rely on user correction, not automatic inference. Sources above.
- Household/self transfers are not spend; need an "ignore / not a spend" class. REPORTED https://vyaktigatvikas.com/tools/upi-spend-categorizer (low authority) plus Jupiter threads above.
- No source found on contact-name use, recurring-payee detection for rent/maid/driver in any Indian app. Treat as open design space.

## 3. Techniques (general)

- Plaid: moved from bag-of-words to neural word-embedding models, because word order matters in short narrations. CONFIRMED https://plaid.com/blog/making-sense-of-messy-data/
- Plaid enrichment engine: rules plus transformer; reports >90% merchant coverage at 99% precision. CONFIRMED (vendor claim) https://plaid.com/blog/transaction-enrichment-engine
- Plaid foundation model: shared representation for merchant normalisation and categorisation. CONFIRMED https://plaid.com/en-gb/blog/building-transaction-foundation-model-intelligent-finance/
- Practitioner write-up: merchant-name embedding alone is insufficient; add date, amount, bank, digit features. REPORTED https://medium.com/@mauriciotorob/streamlining-transaction-categorisation-at-scale-part-3-0875ca8cc3be
- Paper: merchant name alone gives low F1; adding business-activity description raises it substantially, but fails when merchant is registered under the wrong activity. CONFIRMED https://arxiv.org/pdf/2312.07730
- Paper (Visa): LLM sentence embeddings precomputed offline to avoid runtime inference cost. CONFIRMED https://arxiv.org/html/2601.05271v1
- Implication for on-device: small precomputed embedding index plus per-user override store is feasible; Fold's design (kNN over embeddings plus user vectors) is the closest published analogue.

## 4. UPI share: P2M vs P2P

- H1 2025: P2M about 63% of volume; P2P about 72% of value (P2P value Rs 103.86 trn vs P2M Rs 39.48 trn). CONFIRMED-ish (Worldline report, cites NPCI) https://worldline.com/content/dam/worldline/local/en-in/documents/main-page11111/Worldline-India-Digital-Payment-Report-1H-2025-1.pdf
- June 2025: P2M 64% volume, 28% value (IIMB analysis of NPCI data) REPORTED https://www.iimb.ac.in/cdpg/pdf/digital-public-infrastructure-truly-scalable.pdf
- FY2025-26: P2M 63% volume, 29% value. REPORTED https://www.businesstoday.in/india/story/10-years-of-upi-transaction-value-surges-4000-fold-to-reach-rs314-lakh-crore-550975-2026-08-24
- Outlier: Inc42 March 2025 says P2P 72.93% of volume; likely mislabelled value split. REPORTED https://inc42.com/buzz/phonepe-google-pay-maintain-upi-lead-in-march-cred-loses-market-share
- Small merchants: P2PM (QR into personal accounts, up to Rs 1 lakh/month) is a recognised category; txns up to Rs 2,000 are claimed to be over 95% of UPI merchant txns. REPORTED https://vyaparapp.in/blog/new-upi-mdr-charges-for-merchants/ , https://inc42.com/buzz/npci-unveils-new-mdr-funded-scheme-to-promote-upi-among-small-merchants/
- Implication: about 36% of UPI txns by count are true P2P, and many "P2P-looking" VPAs are kirana/P2PM shops. No source found giving the P2PM share of volume. By value, P2P dominates, so a user's biggest transfers are mostly people, not merchants.

## Gaps
No accuracy figure from any app is independently verified. Nothing on Fi, PhonePe insights, ET Money internals, Spendee, Cube, Spenny, notification-listening apps, or Gmail receipt parsers (beyond Fold). Check Play Store reviews and Reddit r/IndiaInvestments for user-reported accuracy.
