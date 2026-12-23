import '../domain/transaction.dart';
import '../engine.dart' show LedgerEntry;
import '../insights/salary.dart' show istDaysFrom;
import '../rules/rules.dart' show normalizeRulePattern;
import 'category_questions.dart';
import 'category_rank.dart';
import 'classifier.dart' show CategorySource;
import 'guess.dart';
import 'shop_words.dart' show ShopWords;

/// How the user dealt with a today payment, as stored in `payment_prompts`.
enum HandledHow { split, sorted, yes }

/// One payment of today's IST date for the Home deck and its notification.
final class TodayPayment {
  const TodayPayment({
    required this.question,
    required this.source,
    required this.category,
    required this.notified,
    required this.snoozed,
  });

  /// A one-payment question: the same shape Just paid cards use, so the
  /// sorting widgets work on it as they are. It is never listed there.
  final CategoryQuestion question;

  /// Who chose [category]; [CategorySource.none] when nobody did.
  final CategorySource source;
  final String category;

  /// Its notification was posted.
  final bool notified;

  /// "Later" put it behind the rest.
  final bool snoozed;

  LedgerEntry get entry => question.shown;

  bool get sorted => source != CategorySource.none;
}

/// True for a spend payment of today's IST date that counts: not excluded and
/// not a clubbed group member. Handled marks are not looked at.
bool isTodayPayment(LedgerEntry e, DateTime now) =>
    e.ledgerClass == LedgerClass.spend &&
    !e.excluded &&
    e.cashPartOf == null &&
    !isClubbedMember(e) &&
    istDaysFrom(e.occurredAt, now) == 0;

/// Today's payments in [entries] the user has not [handled]: the unsnoozed
/// ones newest first, then the snoozed ones, oldest snooze first. Pure: [now]
/// is given. [snoozes] maps a payment id to its "Later" time; [notified] holds
/// the ids already posted. [payeeKeys] and [categoryKeys] are as for
/// [buildCategoryQuestions].
List<TodayPayment> buildTodayPayments({
  required List<LedgerEntry> entries,
  required Set<int> handled,
  required Set<int> notified,
  required Map<int, DateTime> snoozes,
  required Map<int, String> payeeKeys,
  required Set<String> categoryKeys,
  required DateTime now,
  required ShopWords words,
}) {
  // The same ranking every picker and the Just paid chips use (#152).
  final popular = rankCategoriesByUse(
    entries: entries,
    categoryKeys: categoryKeys,
    now: now,
  );
  final payments = [
    for (final e in entries)
      if (isTodayPayment(e, now) && !handled.contains(e.id))
        _paymentOf(
          e,
          payeeKeys[e.id],
          popular,
          notified.contains(e.id),
          snoozes[e.id],
          words,
        ),
  ];
  final unsnoozed = payments.where((p) => !p.snoozed).toList()
    ..sort((a, b) => newestFirst(a.entry, b.entry));
  final later = payments.where((p) => p.snoozed).toList()
    ..sort((a, b) {
      final bySnooze = snoozes[a.entry.id]!.compareTo(snoozes[b.entry.id]!);
      return bySnooze != 0 ? bySnooze : a.entry.id.compareTo(b.entry.id);
    });
  return [...unsnoozed, ...later];
}

/// One payment as a [TodayPayment] whether or not it is today's or handled:
/// the popup of a payment alert falls back to it when the payment has left the
/// list. Null when no entry has [id].
TodayPayment? buildPaymentById({
  required List<LedgerEntry> entries,
  required int id,
  required Map<int, String> payeeKeys,
  required Set<String> categoryKeys,
  required DateTime now,
  required ShopWords words,
}) {
  final entry = entries.where((e) => e.id == id).firstOrNull;
  if (entry == null) return null;
  return _paymentOf(
    entry,
    payeeKeys[id],
    rankCategoriesByUse(entries: entries, categoryKeys: categoryKeys, now: now),
    false,
    null,
    words,
  );
}

TodayPayment _paymentOf(
  LedgerEntry e,
  String? payeeKey,
  List<String> popular,
  bool notified,
  DateTime? snoozedAt,
  ShopWords words,
) {
  final sorted = e.categorySource != CategorySource.none;
  // A sorted payment is not guessed about: its category leads the chips.
  final guess = sorted
      ? const CategoryGuess(reason: GuessReason.none)
      : guessCategory(
          counterparty: e.counterparty,
          upiId: e.upiId,
          words: words,
        );
  return TodayPayment(
    question: CategoryQuestion(
      key: 'txn:${e.id}',
      // The payee of a hand-added entry is only its label: no rule on it.
      rulePattern: payeeKey == null || e.isManual
          ? null
          : normalizeRulePattern(payeeKey),
      txnIds: [e.id],
      shown: e,
      count: 1,
      totalPaise: e.amount.value,
      guess: guess.category,
      guessReason: guess.reason,
      guessWord: guess.word,
      likely: likelyCategories(sorted ? e.category : guess.category, popular),
      snoozed: snoozedAt != null,
    ),
    source: e.categorySource,
    category: e.category,
    notified: notified,
    snoozed: snoozedAt != null,
  );
}
