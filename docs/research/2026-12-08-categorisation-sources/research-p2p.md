# P2P/P2PM categorisation research (2026-12-08)
Label rule: CONFIRMED = official/primary source (from search excerpt; pages not fully fetched). REPORTED = vendor/blog/secondary or unverified figure. Gaps stated openly.

## Policy cost (Android)
- READ_CONTACTS: apps targeting Android 17 (API 37)+ may request it only if Contact Picker cannot deliver core function; Play Console declaration needed; enforcement from 2026-10-28; contacts = personal and sensitive data. CONFIRMED. https://support.google.com/googleplay/android-developer/answer/16935362 and https://android-developers.googleblog.com/2026/04/giving-users-clearer-choice-and-everyone-a-safer-more-trusted-app-ecosystem.html
  => Matching payee name to contacts silently is hard to justify as "core". Picker gives only user-chosen contacts. Verdict: skip contacts.
- Location: background location needs declaration form, video, in-app disclosure; precise (FINE) location needs separate declaration, enforcement for Android 17+ expected late Oct 2026. CONFIRMED. https://support.google.com/googleplay/android-developer/answer/9799150
  => High cost, low value for P2P. Skip. Also adds SMS-app review burden (see docs/GOOGLE_PLAY_COMPLIANCE.md).

## Categorisation techniques
- Per-merchant learning propagation: Paytm tags all future payments to a reclassified merchant. REPORTED (company blog). https://paytm.com/blog/payments/paytm-introduces-automatic-spend-categorization-and-monthly-spend-summary-for-smarter-expense-tracking
- Apply-to-all prompt with "this time only" option and retroactive toggle is standard (MX, Empower, PocketGuard). REPORTED (help pages). https://docs.mx.com/products/experience/legacy-mobile/end-user-guides/transactions ; https://support-personalwealth.empower.com/hc/en-us/articles/26791477954583-Creating-a-New-Rule-for-Transactions
- Confidence gating: high confidence auto-post, low confidence to review queue. REPORTED (vendor). https://www.aiaccountant.com/blog/expense-category-automation-india
- Hobby-project pattern: a payee mapping must be confirmed N times before skipping the review queue (guards against one wrong tap). REPORTED. https://seanlewis08.github.io/budget_app/docs/04-categorization-engine.html
- VPA normalisation (strip PSP handle, lowercase); shared/common-name VPAs need human review. REPORTED (vendor). https://www.aiaccountant.com/blog/wallet-and-upi-feed-normalisation
- Cold start: Intuit QuickBooks uses retrieval of similar past transactions by embedding, plus a population-level model for new users. CONFIRMED (paper). https://arxiv.org/pdf/2506.09234
- Few-shot SetFit on transaction strings: author reports 55.7% -> 80.5% accuracy on 505 test items; tiny eval, not rigorous. REPORTED. https://huggingface.co/maaz-zaidi/transaction-classifier-setfit
- Weak supervision for bank transactions (Flowcast): CONFIRMED paper exists, claims beat market solutions, no usable number found. https://arxiv.org/abs/2305.18430
- Active learning: uncertainty sampling (entropy / least-confidence / margin) is simplest, most used query strategy. CONFIRMED (survey). https://arxiv.org/pdf/2210.10109v1 . LLM few-shot reduces need for AL; one comparison says LLMs halve manual effort. REPORTED. https://arxiv.org/html/2503.09701v2
  => Practical: ask about payees ranked by (amount sum x uncertainty), not each txn.

## Person vs business names
- No India-specific person-vs-shop name study found. Gap.
- General person/org classifier: InternetNZ 29,348 labelled names, best fastText 92.9%, LR/SVM/NB ~92%. REPORTED (blog). https://internetnz.nz/news-and-articles/registrant-classification-using-machine-learning/
- Char-LSTM on 7M business + 7M person names: 95% F1, 86% with typos. REPORTED (GitHub README). https://www.github.com/omalab/business-individual-classifier
- Ambiguity: "Henry Auto Service" looks like a person name token-wise. REPORTED (patent). https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/8024347
  => Cheap on-device version: lexicon of shop tokens (store, traders, enterprises, kirana, medical, mart, agency...) + title-case two-token person shape. Expect ~90% ceiling; my estimate, not sourced.

## Temporal/amount features
- No academic source found on time-of-day/weekday/round-amount features for UPI. Gap. Your existing detectors are heuristic; treat accuracy as unmeasured, so log user accept/reject rate per detector.

## Crowd/privacy learning
- RAPPOR: local DP randomised response, per-report eps = ln(3) example; guarantee degrades on repeated reports. CONFIRMED. https://arxiv.org/pdf/1407.6981 ; https://blog.chromium.org/2014/10/learning-statistics-with-privacy-aided.html
- No fintech example of hashed-VPA crowd lookup or k-anonymity thresholds found. Gap.
- DPDP: grounds are consent (s.6) or legitimate uses (s.7); anonymised irreversibly likely outside Act; hashing generally pseudonymisation = still personal data (law-firm FAQ; not confirmed for DPDP text). REPORTED. https://www.indiacode.nic.in/bitstream/123456789/22037/2/a2023-22.pdf ; https://www.cyrilshroff.com/wp-content/uploads/2025/12/FAQs-DPDPA.pdf
- DPDP Rules notified 2025-11-14, phased over ~12-18 months; separate plain-language notice per purpose. CONFIRMED (PIB). https://pib.gov.in/PressReleasePage.aspx?PRID=2190655
  => A hashed VPA of a person is still personal data of the payee (a third party who never consented). Crowd VPA lookup only safe if: opt-in, k>=~20 distinct users, only VPAs that classify as business, no person VPAs uploaded. Get counsel review. Also conflicts with SMS-derived-data limits in Play policy.

## Accuracy numbers
- Vendor claims ">90%" are marketing, unverified. REPORTED. https://www.aiaccountant.com/blog/expense-category-automation-india
- No independent UPI P2P/P2PM benchmark found. Measure on-device: first-suggestion acceptance rate.

## Recommendations (ranked)
1. Payee-level learning with confirm-twice, "apply to all / this time only", retroactive toggle.
2. Name-shape classifier (person vs shop) to route: shop -> keyword/directory; person -> behaviour detectors or "Personal transfer" bucket.
3. Active queue: monthly batch of top-N payees by spend x uncertainty; swipe UI.
4. Optional later: small embedding model on-device for payee-name kNN against 357 directory (cold start).
5. Skip contacts and location. Skip crowd lookup until legal review.
