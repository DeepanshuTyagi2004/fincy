# UPI merchant vs P2P and category: data sources (research 2026-12-08)

Labels: CONFIRMED = official/primary source. REPORTED = secondary. NOT FOUND = I could not verify; treat as unknown.

## 1. MCC / merchant type for a VPA
- CONFIRMED: NPCI circular 18 (2016-17) says the acquiring bank, when resolving a merchant VPA, must check the "MCC" and "Type" parameters against onboarding data. So MCC and Type exist in the UPI address-resolution layer. https://www.npci.org.in/PDF/npci/upi/circular/2017/Circular18_BankCompliances_to_enbaleUPIMerchantecosystem_0.pdf
- CONFIRMED: NPCI defines MCC as the ISO standard for merchant categories, applied to UPI. https://www.npci.org.in/PDF/npci/upi/circular/2017/UPI%20OC34-MCC%20Standardisation.pdf
- REPORTED (PSP API, not raw NPCI spec): Razorpay TPAP "Resolve VPA" returns `is_merchant_vpa`, `is_merchant_verified`, `mcc` (only when the merchant VPA is verified), and `merchant.identifier` (`merchant_type`, `merchant_genre`, `onboarding_type`, `mid`) plus `merchant.name` (`brand`, `legal`). https://razorpay.com/docs/api/payments/tpap-pro/payments-flow/resolve-vpa.md
- Implication: the data exists only for a licensed TPAP/PSP or bank that calls ValAdd. A third-party app that only reads SMS has no access. NOT FOUND: any public NPCI or bank merchant-directory API, or NPCI UPI Help / BHIM endpoint for third parties.
- REPORTED: Setu "UPI Insights" is a paid B2B API that Fold uses. Fold's co-founder says it gives "merchant name, and merchant type". The post does not say how it works, whether it uses AA data, or whether it returns MCC. https://setu.co/blog/a-deeper-look-inside-fold-s-categorisation-engine
- REPORTED: PSP VPA-validate APIs (PhonePe, PayU, Juspay) exist for gateway use. I did not verify that they return merchant fields. https://developer.phonepe.com/payment-gateway-custom-checkout/mobile-app-integration/api-reference/upi-address-validate-api

## 2. Account Aggregator (AA)
- CONFIRMED (ReBIT schema): the deposit `Transaction` element has `type` (CREDIT/DEBIT), `mode`, `amount`, `currentBalance`, `transactionTimestamp`, `valueDate`, `txnId`, `narration`, `reference`. `mode` enum: CASH, ATM, CARD, UPI, FT, OTHERS. `txnId`, `narration` and `reference` are free strings with no format. The schema has no UPI-specific rules, no VPA field, no MCC field and no P2M/P2P flag. https://specifications.rebit.org.in/api_schema/account_aggregator/documentation/deposit.html
- REPORTED: a real AA sample shows `mode: OTHERS` on a UPI debit, so `mode=UPI` is not reliable. Narration was `UPI-<NAME>-<vpa>@PTHDFC-<ref>-<ref>-NA`. The doc warns that responses differ across AA providers. https://docs.credeau.com/products/accountgator/transactions/
- So AA gives you the same narration your bank statement has. It adds structure (amount, balance, timestamp, txnId) but no merchant metadata. The VPA is present only if the bank writes it into narration.
- REPORTED: Fold uses AA for data and categorises with its own engine plus Setu UPI Insights, so the categorisation depth comes from enrichment, not from AA. https://setu.co/blog/a-deeper-look-inside-fold-s-categorisation-engine . Jupiter and INDmoney: NOT FOUND (no detail on how they categorise UPI).
- FIU eligibility, REPORTED (vendor docs, verify with Sahamati/RBI): only entities regulated by RBI, SEBI, IRDAI or PFRDA can be an FIU. Others need a regulated partner. Onboarding goes through an AA, Sahamati sandbox testing and agreements on stamp paper. https://unacores.github.io/unaport-docs/fiu_onboarding , https://setu.co/blog/licences-for-fintechs-to-go-live-on-account-aggregator , https://developer.sahamati.org.in
- Cost per fetch / FIU fee: NOT FOUND. Likely commercial, per TSP.
- Consequence for Fincy: an unregulated app probably cannot be an FIU directly. AA also contradicts the on-device, SMS-only design.

## 3. Bank statement narration formats
- CONFIRMED that a standard exists: NPCI UPI Circular No. 43 (2018) standardises UPI narrations (slash-delimited, DR/CR, 12-digit RRN, name, bank code). Banks may add or trim fields because of the 50-65 character limit. I could not read the PDF text; the detail is from a search snippet. https://www.npci.org.in/PDF/npci/upi/circular/2018/UPI%20-%20Circular%20No.43.pdf
- REPORTED (illustrative, not bank-specific): `UPI/CR/412345678901/RAMESH KUMAR/rk1990@okbank/Payment for order`. Banks differ in field order, name truncation, whether the VPA appears, and separators. Some configs carry a P2P/P2M flag "where available". https://www.terra-insight.com/insights/what-does-a-upi-narration-in-a-bank-statement-tell-a-lender
- NOT FOUND: a verified per-bank list of which banks (HDFC, SBI, ICICI, Axis, Kotak) write VPA or a "P2M"/"P2A" token. Tokens "P2M" and "P2A" in narration are unconfirmed; only unofficial blogs mention them. Check real statements per bank.

## 4. VPA handle patterns
- CONFIRMED-ish (official PSP docs): handle = PSP/bank identifier. Google Pay: @okhdfcbank, @okaxis, @oksbi, @okicici. PhonePe: @ybl, @ibl, @axl. Paytm: @paytm, also @ptaxis, @pthdfc (consumer examples) . https://paytm.com/blog/payments/upi/upi-id-vs-vpa-difference , https://paytm.com/support/upi/upi-id-format-rules-valid-structure
- REPORTED: Paytm gateway docs show merchant VPA sample `paytm-5XXXX290@paytm`. https://business.paytm.com/docs/upi-solutions (sample only).
- NOT FOUND (no reliable source): PhonePe merchant "Q123456@ybl", Paytm "paytmqr...@paytm", "paytm.s...@pty", BharatPe, GPay "@okbizaxis", "gpay-...", Razorpay/Cashfree/PayU gateway handles. These are common in community knowledge but I cannot cite them. Personal VPAs are usually phone-number based (`9999999999@ybl`, https://developer.phonepe.com/v1/reference/pay-api), so a 10-digit prefix hints at P2P. A handle alone does not prove merchant or person.
- Practical: build the pattern list from your own SMS corpus and label it as heuristic. Do not present it as authoritative.

## 5. NPCI restrictions on intent
- CONFIRMED (via TaxGuru reproduction of NPCI circular NPCI/UPI/2023-24/OC/76A, 12 Mar 2024, effective 2024-04-01): "Payer PSP shall ensure P2P Intent based transactions (Initiation mode '04' and '05') shall be disallowed." And: "Payee PSP shall ensure Intent based transactions (Initiation mode '04') shall be disallowed for all 'Offline' non-verified merchants." https://taxguru.in/?p=909563 . NPCI circular index: https://www.npci.org.in/what-we-do/upi/circular (I did not open the primary PDF).
- REPORTED: P2PM = small merchants with projected inward UPI of up to INR 50,000 per month. Introduced 2019. The exact rule text for P2PM is NOT FOUND. https://taxguru.in/finance/npci-circular-revision-transaction-limits-upi-merchants.html
- CONFIRMED-ish: P2P collect ended 2025-10-01 per an NPCI circular of 2025-07-29. https://www.businesstoday.in/amp/personal-finance/banking/story/npci-to-tighten-upi-rules-peer-to-peer-collect-feature-to-end-in-october-489244-2025-08-13
- Per-app behaviour (slice, PhonePe, GPay, Paytm rejecting incoming intent): NOT FOUND. Only generic reports (some handles such as @okaxis fail on intent, per https://razorpay.com/docs/payments/payment-methods/upi/faqs).

## Bottom line
No public API gives MCC or merchant flag to an SMS-only app. AA lacks it too. MCC and verified-merchant data live in ValAdd, reachable only by a TPAP/PSP/bank or via a paid enricher such as Setu. Realistic path: parse payee name and VPA from SMS, apply handle and name heuristics, keep a local merchant dictionary, and let the user correct and learn from corrections.
