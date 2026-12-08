# Payment categorisation strategy (merchants and people)

**Date:** 2026-12-08 · **Status:** proposal for the owner. Nothing here is decided until it is recorded in `DECISIONS.md`. Decided so far: #92 (2026-12-08) disables Scan to pay; categories must come only from sources that add no step to the payment journey.
**Sources:** the four research reports in `docs/research/2026-12-08-categorisation-sources/`, each claim with a URL and labelled CONFIRMED (primary source) or REPORTED (secondary). Fincy constraints come from `PROJECT_OVERVIEW.md`, `DECISIONS.md` (#15, #16, #20, #24, #43, #85-#91), `GOOGLE_PLAY_COMPLIANCE.md` and `ARCHITECTURE.md` §8.

## 1. What the device test and the research showed

- **Scan to pay cannot start most payments.** NPCI circular OC-76A (12 Mar 2024, in force 2024-04-01) makes the payer's UPI app refuse a person-to-person payment started by intent (modes 04/05), and an intent payment to an offline, non-verified merchant (CONFIRMED via a TaxGuru reproduction; read the NPCI PDF to be sure). This matches the owner's tests on 2026-12-08: a P2P QR opened in slice greyed out every account ("Available for merchant payments"), and a Paytm sticker QR was declined by the receiver's bank. Both worked from slice's own scanner. Fincy's hand-off forwards the QR text unchanged; it is not a Fincy bug and cannot be fixed by editing the URI.
- **Small-shop QRs carry no category.** The Paytm sticker decodes to `upi://pay?pa=paytm.s…@pty&pn=Paytm`: no `mc`, and the name is just "Paytm". Scanning only yields the UPI ID.
- **No outside source gives an app like Fincy a merchant category.** The data exists inside UPI (MCC and merchant type are returned when a merchant VPA is resolved, NPCI circular 18), but only licensed apps, PSPs or banks can query it (Razorpay TPAP Resolve-VPA, REPORTED). Account Aggregator data has no VPA, MCC or P2M field, and only RBI/SEBI/IRDAI/PFRDA-regulated entities can be FIUs. The one commercial option found is **Setu UPI Insights**: named only in a 2024 Setu blog post about Fold, it returns at least merchant name and merchant type for a UPI handle such as `nextbillion@ybl`. The same post says Fold "isn't using it right now". It has no public docs, no published pricing or eligibility, and a contact-sales link only. Setu's documented Insights API is different: it takes whole bank statements from Account Aggregator or PDFs, not a single VPA (https://setu.co/blog/a-deeper-look-inside-fold-s-categorisation-engine, https://docs.setu.co/data/insights/overview).
- **Nobody auto-categorises P2P well.** Fold, Jupiter, Paytm, MX and others make the user tag a payee once and remember it. Jupiter's staff call P2P the weak spot. No app publishes audited accuracy.
- **P2P matters most by value.** P2P is about 36% of UPI volume but about 72% of value; P2M is about 64% of volume (REPORTED, Worldline/IIMB). Many "P2P" payees are small shops on personal VPAs.
- **Signals closed or too costly:** contacts (Android 17+ apps may request `READ_CONTACTS` only when the Contact Picker cannot serve the core function, plus a Play declaration, CONFIRMED), location (declarations, low value), accessibility (high rejection risk, CONFIRMED policy), Gmail receipts (restricted scope, CASA assessment, CONFIRMED), launching another app's scanner or shortcut (only the default launcher may, CONFIRMED).
- **Unverified but promising:** UPI-app "Paid to X" notifications. A notification listener is not a Play sensitive permission (CONFIRMED), and Android 15 redacts only OTP-type notifications for untrusted listeners (REPORTED). What GPay, PhonePe, Paytm and slice actually put in the notification (payee name? VPA?) is unknown and must be checked on a phone.

## 2. Strategy: layered, on-device first

Each payment goes through the layers in order. Every result carries its source ("From your scan", "Same as last time", "Looks like a medical shop") and the user's correction always wins (`PROJECT_OVERVIEW.md` principle 4). Layers marked **built** exist today.

| # | Layer | Covers | Cost |
|---|---|---|---|
| 1 | **Signal extraction** from SMS: payee name, VPA when present, gateway descriptors (`RAZORPAY*`, `PAYU*`, `CASHFREE*`, `BILLDESK`) unwrapped to the real merchant | all | small; partly built |
| 2 | **Merchant directory** (357 entries, built) grown with Indian brands and gateway names; matched on payee name and VPA | big merchants (most P2M volume) | ongoing data work |
| 3 | **Person-or-shop classifier**, new: VPA shape (10-digit phone, `paytm.s…@pty`, `paytmqr…`, `Q…@ybl`, `bharatpe…`, `@okbizaxis`; patterns unverified, to be checked against real data) plus name shape (shop words such as STORE, KIRANA, MEDICAL, CHEMIST, TRADERS, ENTERPRISES, MART, CAFE, DHABA, FUELS, PETROLEUM; person = 2-3 name tokens). A shop word also gives a category (MEDICAL to health, FUELS to fuel, DHABA to food). | small shops on personal VPAs; P2P vs P2M | small, on-device; expect about 90% person/shop accuracy (estimate) |
| 5 | **Payee memory**: one confirmation per payee applies to all past and future payments to that payee, with "this time only" as the exception | repeat P2P (driver, maid, tiffin, rent, local shop) | small; extends #87 |
| 6 | **Behaviour patterns** (built, #87): rides, lunch payee, rent, recurring | habits | built |
| 7 | **Review queue**: the few payments still unknown, ranked by amount × uncertainty, answered by swipe in batches (weekly or monthly), never one prompt per payment | the remainder | UI work |
| 8 | **UPI-app notifications** (opt-in, own consent, allowlisted packages only, never SMS apps): payee name and maybe VPA for payments made in those apps. A supplement only: many users turn these notifications off, so every layer must work from SMS alone (owner, 2026-12-08) | P2P and shops paid from GPay/PhonePe/Paytm/slice | medium; verify content first |
| 9 | **Server enrichment** (later, opt-in): Setu UPI Insights, if Setu sales confirms a VPA-only lookup, for VPAs already classed as shops; the opt-in registry (#16, #20, #24, ≥5 users, general categories only) | long tail of shops | paid API, DPDP and Play disclosure work |

**Not planned:** Account Aggregator (Fincy cannot be an FIU), contacts, location, accessibility, Gmail.

**Measure, don't guess:** log on the device, per layer, how often an applied category is later changed by the user. That rate is the accuracy number; there is no public benchmark for UPI P2P.

## 3. Scan to pay (disabled, #92)

Scanning in Fincy cannot start most payments (OC-76A), and the owner ruled out a second scan in the UPI app. Scan to pay is disabled; the categories it would have given come from layers 1-3 and 5-8 instead. **Settle up** (Splits) also paid a person by intent, which OC-76A blocks; #93 makes it a manual record only.

## 4. Order of work

1. **Disable Scan to pay** (#92) and make Settle up a manual record (#93).
2. **Person-or-shop classifier and payee memory** (layers 3 and 5). Biggest gain for P2P, all on-device.
3. **Review queue** (layer 7).
4. **Notification check on a real phone**, then layer 8 if the notifications carry payee and VPA.
5. **Directory growth and gateway unwrapping** (layers 1-2), continuous.
6. **Server enrichment** (layer 9): only after a legal check under the DPDP Act and Play disclosure.

## 5. Decisions needed from the owner

1. Notification listener (layer 8): verify notification content on the owner's phone, then decide?
2. Setu UPI Insights (layer 9): ask Setu sales whether a VPA-only lookup exists, its price and its data terms?
