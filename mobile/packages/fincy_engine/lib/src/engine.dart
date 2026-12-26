import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math' show max, min;

import 'package:drift/drift.dart';
import 'package:meta/meta.dart';

import 'budgets/budgets.dart' as budgets_;
import 'budgets/custom_budgets.dart' as custom_budgets_;
import 'budgets/custom_budgets.dart'
    show BudgetPeriod, CustomBudget, CustomBudgetUsage;
import 'privacy/mask_sample.dart' as mask_;
import 'categories/custom_categories.dart' as custom_;
import 'categories/custom_categories.dart' show CustomCategory;
import 'categories/subcategories.dart' as subcategories_;
import 'categories/subcategories.dart'
    show CustomSubcategory, pickOf, subcategoryKeys;
import 'classify/category_questions.dart';
import 'classify/category_rank.dart';
import 'classify/classifier.dart';
import 'classify/linked_groups.dart' show linkMaxSpan, linkMinMembers;
import 'classify/merchants.dart';
import 'classify/shop_words.dart';
import 'classify/today_payments.dart';
import 'classify/transfers.dart';
import 'domain/money.dart';
import 'domain/payee_label.dart';
import 'domain/time.dart';
import 'domain/transaction.dart';
import 'ingest/channel.dart';
import 'ingest/incoming_email.dart';
import 'ingest/incoming_notification.dart';
import 'ingest/incoming_sms.dart';
import 'insights/period.dart';
import 'insights/salary.dart';
import 'insights/tips.dart';
import 'parse/banks.dart';
import 'parse/bundle.dart';
import 'parse/gate_policy.dart';
import 'parse/generic.dart';
import 'parse/parser.dart';
import 'pipeline/cash_parts.dart';
import 'pipeline/classify_all.dart';
import 'patterns/patterns.dart';
import 'pipeline/history.dart';
import 'pipeline/classify_new.dart';
import 'pipeline/repair.dart';
import 'pipeline/same_payment.dart';
import 'pipeline/ingest.dart';
import 'ports.dart';
import 'reconcile/balance_gaps.dart';
import 'reconcile/payee.dart';
import 'recurring/recurring.dart';
import 'rules/rules.dart' as rules_;
import 'scan/upi_qr.dart';
import 'statement/statement_import.dart';
import 'statement/statement_reader.dart'
    show StatementReading, StatementRow, readStatement;
import 'store/database.dart';

final _emailShape = RegExp(r'^[^\s@]+@[^\s@.]+(?:\.[^\s@.]+)+$');

/// The `bank` of an entry the user typed in rather than read from a message.
const manualBank = 'Manual';

/// How many messages of each kind one [FincyEngine.ingest] call handled.
final class IngestReport {
  const IngestReport({
    required this.parsed,
    required this.duplicates,
    required this.nonFinancial,
    required this.rejected,
    required this.unknown,
  });

  final int parsed;
  final int duplicates;
  final int nonFinancial;
  final int rejected;
  final int unknown;
}

/// The identity of one SMS behind a payment (#59): its inbox `_id` when known,
/// its received time, and the sender and amount to find it by if the id is
/// stale or missing.
final class SourceSmsRef {
  const SourceSmsRef({
    required this.receivedAt,
    this.inboxId,
    this.sender,
    this.amount,
  });

  final int? inboxId;
  final DateTime receivedAt;
  final String? sender;
  final Paise? amount;
}

/// What the alert poster does next; see [FincyEngine.alertPlan].
final class AlertPlan {
  const AlertPlan({
    required this.show,
    required this.newIds,
    required this.clear,
  });

  /// The unhandled today payments, in deck order.
  final List<TodayPayment> show;

  /// Ids in [show] with no notification posted yet.
  final List<int> newIds;

  /// Ids with a posted notification to cancel: handled, or not today any more.
  final List<int> clear;
}

final class LedgerEntry {
  const LedgerEntry({
    required this.id,
    required this.amount,
    required this.direction,
    required this.ledgerClass,
    required this.occurredAt,
    required this.bank,
    required this.method,
    this.accountLast4,
    this.counterparty,
    this.upiId,
    this.note,
    this.category = rules_.defaultCategory,
    this.subcategory,
    this.categorySource = CategorySource.none,
    this.merchantName,
    this.merchantId,
    this.merchantColor,
    this.patternId,
    this.transfer,
    this.transferPeer,
    this.unsure = false,
    this.looksRightConfirmed = false,
    this.excluded = false,
    this.channels = const {Channel.sms},
    this.groupId,
    this.groupStatus,
    this.groupRole,
    this.myShare,
    this.splitId,
    this.settledPaise,
    this.settlementId,
    Map<String, Paise>? settlementLinks,
    this.cashPartOf,
    this.copyIds = const [],
    this.directCopyIds = const [],
    Paise? paidAmount,
  }) : _paidAmount = paidAmount,
       _settlementLinks = settlementLinks;

  final int id;

  /// The amount that counts: for the anchor of a clubbed group, its net.
  final Paise amount;

  /// The direction that counts, like [amount].
  final Direction direction;

  /// The effective class: it can be `transfer` although ingest said spend.
  final LedgerClass ledgerClass;
  final DateTime occurredAt;
  final String bank;
  final String? accountLast4;
  final String? counterparty;
  final String? upiId;
  final PaymentMethod method;

  /// What the user wrote about a hand-added entry.
  final String? note;

  /// The classifier's category; `other` when nothing matches.
  final String category;

  /// The subcategory of [category], if any: a built-in key
  /// ([subcategoryKeys]) or a `custom:` id.
  final String? subcategory;

  /// [category] and [subcategory] as one string (see [pickOf]).
  String get pick => pickOf(category, subcategory);

  /// Who chose [category].
  final CategorySource categorySource;

  /// Display name of the matched merchant, if any.
  final String? merchantName;

  /// Directory id of the matched merchant; keys its bundled logo.
  final String? merchantId;

  /// The matched merchant's brand colour as opaque ARGB, if it has one.
  final int? merchantColor;

  /// The confirmed pattern that chose [category], if any.
  final String? patternId;

  /// Why the row is a transfer; null for other rows.
  final TransferKind? transfer;

  /// The other leg of a self-transfer pair, for the row's label.
  final TransferPeer? transferPeer;

  /// What the row calls its payee, per #102: the counterparty, else the
  /// transfer pair, else the card bill, else the method and bank.
  PayeeLabel get payeeLabel {
    final payee = counterparty ?? upiId;
    if (payee != null) return PayeeLabel(PayeeLabelKind.payee, name: payee);
    final peer = transferPeer;
    if (peer != null) {
      return PayeeLabel(
        direction == Direction.credit
            ? PayeeLabelKind.transferFrom
            : PayeeLabelKind.transferTo,
        name: peer.bank,
        last4: peer.last4,
      );
    }
    if (cashPartOf != null) return const PayeeLabel(PayeeLabelKind.cashPart);
    if (transfer == TransferKind.cardBill) {
      return PayeeLabel(PayeeLabelKind.cardBill, name: bank);
    }
    if (isManual) return const PayeeLabel(PayeeLabelKind.manual);
    return PayeeLabel(PayeeLabelKind.method, name: bank, method: method);
  }

  /// Read by the generic fallback and not yet confirmed by the user.
  final bool unsure;
  final bool looksRightConfirmed;

  /// Fincy guessed the read and the user has not confirmed it. A guess is
  /// spend or income, or held in review (an unlisted sender) with a direction
  /// it read. A transfer, a row with no direction and a row the user said is
  /// not a payment have their own label; a payment folded into a clubbed
  /// group shows only on the group page. This is the one rule: the Home
  /// "unsure" count ([MonthSummary.unsure]) and the unsure list both use it.
  bool get showsUnsure => isShownUnsure(
    unsure: unsure,
    looksRightConfirmed: looksRightConfirmed,
    excluded: excluded,
    direction: direction,
    ledgerClass: ledgerClass,
    clubbedMember:
        groupStatus == GroupStatus.clubbed && groupRole == GroupRole.member,
  );

  /// Waiting for the user's review: in the Home "to review" count
  /// ([MonthSummary.needsReview]) and the needs-review list. A row the user
  /// said is not a payment is out of both.
  bool get showsNeedsReview =>
      isShownNeedsReview(ledgerClass: ledgerClass, excluded: excluded);

  /// The user said this is not a payment. It is in review and out of every
  /// total, and it is not unsure.
  final bool excluded;

  /// Where the messages behind this payment came from. Empty for a payment
  /// the user typed in.
  final Set<Channel> channels;

  /// The user typed this payment in: no message stands behind it. Whatever
  /// its bank: an entry added from a balance gap names the account it repairs
  /// and is still the user's own.
  bool get isManual => channels.isEmpty;

  /// The linked-payment group this payment is in while it is suggested or
  /// clubbed; null otherwise (also after Keep separate or Unclub).
  final int? groupId;
  final GroupStatus? groupStatus;

  /// Anchor or member, once the group is clubbed.
  final GroupRole? groupRole;

  /// The user's share of the split when they split this payment. [amount] is
  /// then what the payment counts for them: this share, plus any part of the
  /// payment that was not split. Null for a payment that is not split.
  final Paise? myShare;

  /// The split this payment belongs to; null when it is not split.
  final String? splitId;

  /// The part of this payment the user settled up with, over all its
  /// settle-ups; null when it is not linked to one. For a credit, [amount]
  /// excludes it.
  final Paise? settledPaise;

  /// The first settle-up this payment is linked to; null when it is not
  /// linked.
  final String? settlementId;

  /// The part of this payment in each settle-up it is linked to, by
  /// settle-up id.
  Map<String, Paise> get settlementLinks =>
      _settlementLinks ?? {?settlementId: ?settledPaise};
  final Map<String, Paise>? _settlementLinks;

  /// On the cash part of a split share (#203): the payment it belongs to.
  final int? cashPartOf;

  /// The other readings of this payment the user linked to it, direct or
  /// through another copy. None of them is listed or counted.
  final List<int> copyIds;

  /// Those of [copyIds] linked to this row itself.
  final List<int> directCopyIds;

  /// What the bank took: the payment's original amount, before any split.
  Paise get paidAmount => _paidAmount ?? amount;
  final Paise? _paidAmount;
}

/// The rule behind [LedgerEntry.showsUnsure], on the raw fields so the month
/// count can use it without building entries.
bool isShownUnsure({
  required bool unsure,
  required bool looksRightConfirmed,
  required bool excluded,
  required Direction direction,
  required LedgerClass ledgerClass,
  required bool clubbedMember,
}) =>
    unsure &&
    !looksRightConfirmed &&
    !excluded &&
    !clubbedMember &&
    direction != Direction.unknown &&
    ledgerClass != LedgerClass.transfer;

/// The rule behind [LedgerEntry.showsNeedsReview], on the raw fields.
bool isShownNeedsReview({
  required LedgerClass ledgerClass,
  required bool excluded,
}) => ledgerClass == LedgerClass.needsReview && !excluded;

/// Where a payment's group stands; a separate group is not shown, so it has
/// no value here.
enum GroupStatus { suggested, clubbed }

/// What [FincyEngine.deleteManualEntry] did (#202).
enum DeleteEntryResult { deleted, notManual, hasSplit }

/// A set of payments that look like one exchange with one person. [members]
/// carry their own amounts, oldest first. [net] is credits minus debits as a
/// positive amount, [netDirection] its side (`unknown` when it nets to zero).
final class LinkSuggestion {
  const LinkSuggestion({
    required this.id,
    required this.counterparty,
    required this.members,
    required this.net,
    required this.netDirection,
  });

  final int id;
  final String counterparty;
  final List<LedgerEntry> members;
  final Paise net;
  final Direction netDirection;
}

/// Totals for one IST calendar month. [spend] is a positive amount.
final class MonthSummary {
  const MonthSummary({
    required this.spend,
    required this.income,
    required this.needsReview,
    this.unsure = 0,
    this.settled = true,
  });

  final Paise spend;
  final Paise income;
  final int needsReview;

  /// Payments this month that [LedgerEntry.showsUnsure] (a guess the user has
  /// not confirmed), including a guess held in review, which is also in
  /// [needsReview]. It is exactly the rows the unsure list opens for the month.
  final int unsure;

  /// False while a history run is in progress or a transaction has no
  /// classification row. Until then [spend] and [income] count some rows at
  /// their raw class and are not the real totals.
  final bool settled;
}

/// What [FincyEngine.captureAnswer] saw before an answer.
final class AnswerState {
  AnswerState._(
    this._txnId,
    this._pattern,
    this._rule,
    this._choice,
    this._looksRight,
    this._marks,
  );

  final int _txnId;
  final String? _pattern;
  final RuleRow? _rule;
  final DecisionRow? _choice;
  final DecisionRow? _looksRight;
  final Map<int, PaymentPromptRow?> _marks;
}

/// Every payment with its classification row, and the entry built from each,
/// both in the database's order. Shared between callers: never changed.
typedef _Ledger = ({List<(TxnRow, ClassRow?)> rows, List<LedgerEntry> entries});

/// The one entry point the app uses: SMS in, ledger out.
final class FincyEngine {
  FincyEngine._(
    this._db,
    this._parser,
    this._gatePolicy,
    this._banks,
    this._merchants,
    this._shopWords,
    this._templates,
    this._key,
    this._bundleVersion,
    this._fullClassifyDelay,
  );

  final FincyDatabase _db;
  final Parser _parser;
  final GatePolicy _gatePolicy;
  final List<BankInfo> _banks;
  final MerchantDirectory _merchants;
  final ShopWords _shopWords;
  late final _payees = PayeeBook(_merchants, _shopWords);
  final Map<String, BankTemplate> _templates;
  final List<int> _key;
  final int _bundleVersion;

  /// How long after a fast classify the full one runs (see [classifyIfDirty]).
  /// Zero turns the fast tier off: every classify is a full one, at once.
  final Duration _fullClassifyDelay;

  bool get _singleTier => _fullClassifyDelay == Duration.zero;
  String? _userName;

  static Future<FincyEngine> open({
    required QueryExecutor executor,
    required String parserBundleJson,
    required String merchantsJson,
    required String shopWordsJson,
    required List<int> fingerprintKey,
    Duration fullClassifyDelay = const Duration(seconds: 3),
  }) async {
    if (fingerprintKey.length != 32) {
      throw ArgumentError.value(
        fingerprintKey.length,
        'fingerprintKey',
        'must be 32 bytes',
      );
    }
    // Parse first: bad data must throw before the executor is used.
    final bundle = ParserBundle.fromJson(parserBundleJson);
    final merchants = MerchantDirectory.fromJson(merchantsJson);
    final shopWords = ShopWords.fromJson(shopWordsJson);
    return FincyEngine._(
      FincyDatabase(executor),
      Parser(bundle),
      GatePolicy.fromBundle(bundle),
      List.unmodifiable(bundle.banks),
      merchants,
      shopWords,
      {for (final t in bundle.templates) t.id: t},
      List.unmodifiable(fingerprintKey),
      bundle.version,
      fullClassifyDelay,
    );
  }

  bool _classifiedChecked = false;

  /// An import that was cancelled or failed skipped its classify, so before
  /// the first read or write after open, classify when a transaction has no
  /// classification row. Not in [open]: that must stay free of queries, so a
  /// wrong database key fails where the app's bootstrap expects it.
  Future<void> _ensureClassified() async {
    if (_classifiedChecked) return;
    final oldPatterns = await _db.hasPatternsWithoutIds();
    // Splits stored before cash entries existed (#203) get theirs once.
    final noCashYet = await _db.cursor(cashPartsAdded) == null;
    final oldPairs = await _db.cursor(pairNamesChecked) == null;
    // Rows from before subcategories (v15) read plain until classified again.
    // A ledger never classified has none.
    final noSubsYet = await _db.cursor(subcategoriesFilled) == null;
    if (oldPatterns ||
        noSubsYet && await _db.cursor(classifiedAt) != null ||
        oldPairs && await _db.hasTransferPairs() ||
        noCashYet && await _db.hasDecisionOfKind(decisionSplitShare) ||
        await _db.hasUnclassified() ||
        // A club stored with a split payment counts wrong until a run.
        (await clubbedLinkedIds(_db)).isNotEmpty) {
      await reclassify();
    }
    if (oldPatterns) await _db.markPatternsWithoutIds();
    if (noCashYet) await _db.setCursor(cashPartsAdded, 1);
    if (oldPairs) await _db.setCursor(pairNamesChecked, 1);
    if (noSubsYet) await _db.setCursor(subcategoriesFilled, 1);
    await keepManualCategories();
    _classifiedChecked = true;
  }

  /// Older versions kept the category of a hand-added expense as a rule on its
  /// label. Once, gives each such entry the category it shows as its own
  /// decision and removes those rules, so nothing the user sees changes.
  @visibleForTesting
  Future<void> keepManualCategories() async {
    if (await _db.cursor(manualCategoriesKept) != null) return;
    await _db.transaction(() async {
      final rows = await _db
          .customSelect(
            'SELECT t.id AS id, c.category AS category, '
            'c.subcategory AS subcategory FROM transactions t '
            'JOIN txn_classification c ON c.txn_id = t.id '
            'WHERE t.direction = ?1 '
            'AND NOT EXISTS (SELECT 1 FROM txn_events e WHERE e.txn_id = t.id) '
            'AND NOT EXISTS (SELECT 1 FROM user_decisions d '
            'WHERE d.txn_id = t.id AND d.kind = ?2)',
            variables: [
              Variable(Direction.debit.name),
              const Variable(decisionCategory),
            ],
          )
          .get();
      for (final row in rows) {
        await _storeDecision(
          row.read<int>('id'),
          decisionCategory,
          row.read<String>('category'),
          subcategory: row.readNullable<String>('subcategory'),
        );
      }
      await (_db.delete(
        _db.categoryRules,
      )..where((r) => r.source.equals('manual'))).go();
      await _db.setCursor(manualCategoriesKept, 1);
    });
  }

  /// Every institution whose SMS the app can read.
  List<BankInfo> get supportedBanks => _banks;

  /// Which messages are worth reading at all; see [GatePolicy].
  GatePolicy get gatePolicy => _gatePolicy;

  /// The brand directory; later classification steps read it.
  @internal
  MerchantDirectory get merchants => _merchants;

  @visibleForTesting
  FincyDatabase get database => _db;

  /// Reads SMS the app hands over (a live message). Classifies once when
  /// something new was stored, after any other read now going; a batch of
  /// duplicates classifies nothing.
  Future<IngestReport> ingest(List<IncomingSms> messages) => _ingestAll([
    for (final sms in messages)
      () => ingestOne(_db, _parser, _payees, _key, sms),
  ]);

  /// Reads bank emails the app fetched. Only transaction facts are kept, never
  /// the text. A sender that is neither bundled nor added by the user counts
  /// as non-financial. Without [classify] the rows wait for the classify that
  /// [endExternalRun] runs once, so a long backfill does not classify the
  /// whole ledger after every page.
  Future<IngestReport> ingestEmails(
    List<IncomingEmail> emails, {
    bool classify = true,
  }) async {
    final senders = await _userSenders();
    return _ingestAll([
      for (final e in emails)
        () => ingestEmail(
          _db,
          _parser,
          _payees,
          _key,
          e,
          senders,
          _bundleVersion,
        ),
    ], classify: classify);
  }

  Future<Map<String, String?>> _userSenders() async => {
    for (final s in await _db.select(_db.emailSenders).get())
      s.address: s.bankId,
  };

  /// Gmail ids of the payments the generic reader took from an email under an
  /// older bundle, newest first. The mail is not stored, so the app fetches it
  /// again and hands it to [rereadEmails].
  Future<List<String>> staleEmailIds() {
    final e = _db.sourceEvents;
    return (_db.selectOnly(e)
          ..addColumns([e.externalId])
          ..where(
            e.channel.equals(Channel.email.name) &
                e.outcome.equals('parsed') &
                e.templateId.isIn(genericTemplateIds) &
                e.bundleVersion.isSmallerThanValue(_bundleVersion),
          )
          ..orderBy([OrderingTerm.desc(e.receivedAt)]))
        .map((row) => row.read(e.externalId)!)
        .get();
  }

  /// Reads the [staleEmailIds] mails again, keyed by id, and takes back what
  /// an older bundle misread, as [rescan] does for SMS. A null mail can no
  /// longer be read: its payment stays. Either way the id is not stale again.
  /// The caller classifies afterwards ([classifyIfDirty]), and calls this
  /// after [markEmailRescanned]: a fake reference still stored would look like
  /// the mail's real one.
  Future<void> rereadEmails(Map<String, IncomingEmail?> mails) async {
    await _ensureClassified();
    final senders = await _userSenders();
    for (final MapEntry(key: id, value: mail) in mails.entries) {
      await _db.transaction(() async {
        // A sender the user has since removed says nothing about the payment.
        if (mail != null &&
            _parser.emailSender(mail.from.trim().toLowerCase(), senders) !=
                null) {
          await ingestEmail(
            _db,
            _parser,
            _payees,
            _key,
            mail,
            senders,
            _bundleVersion,
            rescan: true,
          );
        }
        await (_db.update(_db.sourceEvents)..where(
              (e) =>
                  e.channel.equals(Channel.email.name) &
                  e.externalId.equals(id),
            ))
            .write(SourceEventsCompanion(bundleVersion: Value(_bundleVersion)));
        await _db.markEmailSeen(id, _bundleVersion);
      });
    }
    _markChanged(null);
  }

  /// Reads payment-app notifications the platform queued. Only packages the
  /// bundle lists are read. Without [classify] the rows wait for
  /// [classifyIfDirty].
  Future<IngestReport> ingestNotifications(
    List<IncomingNotification> notifications, {
    bool classify = true,
  }) => _ingestAll([
    for (final n in notifications)
      () => ingestNotification(_db, _parser, _payees, _key, n),
  ], classify: classify);

  Future<IngestReport> _ingestAll(
    List<Future<Ingested> Function()> steps, {
    bool classify = true,
  }) async {
    await _ensureClassified();
    final counts = <IngestResult, int>{};
    _reads++;
    try {
      for (final step in steps) {
        final (:result, :txnId) = await step();
        if (ingestWroteRows(result)) {
          _markChanged(txnId);
          _holdExternal();
        }
        counts.update(result, (n) => n + 1, ifAbsent: () => 1);
      }
    } finally {
      _reads--;
      _flushIdle();
    }
    // The last read to end classifies for all that overlapped it.
    if (classify) await _classifyWhenIdle();
    return IngestReport(
      parsed: counts[IngestResult.parsed] ?? 0,
      duplicates: counts[IngestResult.duplicate] ?? 0,
      nonFinancial: counts[IngestResult.nonFinancial] ?? 0,
      rejected: counts[IngestResult.rejected] ?? 0,
      unknown: counts[IngestResult.unknown] ?? 0,
    );
  }

  /// Every bank email address to ask the mailbox for: the bundled ones (an
  /// entry starting with `@` is a whole domain) and the user's, lower-case,
  /// once each.
  Future<List<String>> emailSenderQuery() async => {
    for (final b in _banks) ...b.emailSenders,
    for (final s in await _db.select(_db.emailSenders).get()) s.address,
  }.toList();

  /// The addresses the user added, now and whenever they change.
  Stream<List<String>> watchUserEmailSenders() =>
      (_db.select(_db.emailSenders)
            ..orderBy([(s) => OrderingTerm.asc(s.addedAt)]))
          .watch()
          .map((rows) => [for (final r in rows) r.address]);

  /// Adds a sender the user wants read. Throws [ArgumentError] unless
  /// [address] looks like `name@host.tld`. Adding one twice changes nothing.
  /// Mail skipped before as not from a bank sender is read again, so the
  /// remembered ids are forgotten.
  Future<void> addEmailSender(String address) async {
    final value = address.trim().toLowerCase();
    if (!_emailShape.hasMatch(value)) {
      throw ArgumentError.value(address, 'address', 'not an email address');
    }
    await _db.transaction(() async {
      await _db
          .into(_db.emailSenders)
          .insert(
            EmailSendersCompanion.insert(
              address: value,
              addedAt: DateTime.now().toUtc(),
            ),
            mode: InsertMode.insertOrIgnore,
          );
      await _db.clearSeenEmails();
    });
  }

  Future<void> removeEmailSender(String address) => (_db.delete(
    _db.emailSenders,
  )..where((s) => s.address.equals(address.trim().toLowerCase()))).go();

  /// True when this bundle has not yet read the whole linked mailbox window,
  /// so mail an older bundle could not read is listed again.
  Future<bool> emailNeedsRescan() async =>
      (await _db.cursor(emailBundleScanned) ?? 0) < _bundleVersion;

  /// Records that this bundle read the whole mailbox window. A phone that reads
  /// only email has no inbox [rescan], so the stored rows are repaired here.
  Future<void> markEmailRescanned() async {
    final moved = await repairFakeReferences(_db, _parser, _payees);
    if (moved > 0) await reclassify();
    await _db.setCursor(emailBundleScanned, _bundleVersion);
  }

  /// Which of the Gmail message [messageIds] were already read, so a rerun
  /// does not fetch them again: kept as a payment, or read by this bundle
  /// version as no payment, unknown or rejected (only its id is kept). A
  /// newer bundle reads the others again.
  Future<Set<String>> knownEmailIds(Iterable<String> messageIds) async {
    final ids = messageIds.toList();
    if (ids.isEmpty) return {};
    final rows =
        await (_db.selectOnly(_db.sourceEvents)
              ..addColumns([_db.sourceEvents.externalId])
              ..where(
                _db.sourceEvents.channel.equals(Channel.email.name) &
                    _db.sourceEvents.externalId.isIn(ids) &
                    _db.sourceEvents.outcome.equals('parsed'),
              ))
            .get();
    final seen =
        await (_db.select(_db.seenEmails)..where(
              (s) =>
                  s.messageId.isIn(ids) &
                  s.bundleVersion.equals(_bundleVersion),
            ))
            .map((s) => s.messageId)
            .get();
    return {
      for (final r in rows) r.read(_db.sourceEvents.externalId)!,
      ...seen,
    };
  }

  /// Deletes every transaction whose events all came from email, with those
  /// events, and returns how many the ledger listed: a hidden copy goes too
  /// ([dropEmailCopies]). Email events no surviving transaction uses (unknown
  /// or rejected ones) go as well, so nothing of the mailbox stays. What other
  /// channels hold stays. Used when the user unlinks Gmail and asks for the
  /// email-only rows to go.
  Future<int> deleteEmailOnlyTransactions() async {
    final removed = await _db.transaction(() async {
      await dropEmailCopies(_db, banks: _linkBanks);
      final ids = await _db.emailOnlyTransactionIds();
      // The copies left under them are typed entries: those stay, and those of
      // one payment stay one. A pair that both carry a split is left apart.
      final copies = await sameCopies(_db);
      for (final id in ids) {
        final under = [
          for (final MapEntry(key: copy, value: kept) in copies.entries)
            if (kept == id) copy,
        ];
        for (final copy in under) {
          await unlinkCopy(_db, copy, banks: _linkBanks);
        }
        var kept = under.firstOrNull;
        for (final copy in under.skip(1)) {
          final linked = await linkCopy(_db, kept!, copy, banks: _linkBanks);
          kept = linked?.keptId ?? kept;
        }
      }
      await _db.deleteTransactions(ids);
      await _db.deleteUnusedEmailEvents();
      return ids.length;
    });
    await reclassify();
    return removed;
  }

  /// Deletes every email event no transaction uses (mail that was read but
  /// was no payment: its message id and sender address). Used when the user
  /// unlinks Gmail and keeps the email rows: those keep their own events.
  Future<void> deleteUnusedEmailEvents() => _db.deleteUnusedEmailEvents();

  /// Imports the inbox newest to oldest, resuming from the stored cursor.
  Stream<ImportProgress> backfill(SmsArchive archive, {int pageLimit = 200}) =>
      _singleFlight(
        () => runBackfill(
          _db,
          _parser,
          _payees,
          _key,
          archive,
          pageLimit,
          classifyIfDirty,
          _bundleVersion,
          onChange: _rowsChanged,
        ),
      );

  /// Imports messages newer than the last import; runs [backfill] first if it
  /// has not finished.
  Stream<ImportProgress> catchUp(SmsArchive archive, {int pageLimit = 200}) =>
      _singleFlight(
        () => runCatchUp(
          _db,
          _parser,
          _payees,
          _key,
          archive,
          pageLimit,
          classifyIfDirty,
          _bundleVersion,
          onChange: _rowsChanged,
        ),
      );

  /// True when the bundle has learned formats since the inbox was last read
  /// in full, and the first import had finished.
  Future<bool> needsRescan() => bundleNeedsRescan(_db, _bundleVersion);

  /// Reads the inbox once more after a bundle update; see [runRescan]. Adds
  /// messages the old bundle missed and keeps every existing transaction id.
  Stream<ImportProgress> rescan(SmsArchive archive, {int pageLimit = 200}) =>
      _singleFlight(
        () => runRescan(
          _db,
          _parser,
          _payees,
          _key,
          archive,
          pageLimit,
          reclassify,
          _bundleVersion,
          onChange: _rowsChanged,
        ),
        holdFromStart: true,
      );

  /// A history run is going and has written rows, so the ledger is not
  /// settled until it ends. A run that finds nothing never sets this.
  bool _historyHeld = false;

  /// A history run owns the engine (at most one at a time).
  bool _historyClaimed = false;

  /// Transactions or events changed since the last classify started.
  bool _dirty = false;

  /// Transactions the ingests wrote or updated since the last classify
  /// started: what the fast tier classifies.
  final _newTxnIds = <int>{};

  /// Something changed that only a full classify can answer for: an event
  /// without a transaction. Cleared when a full classify starts.
  bool _needsFull = false;

  /// Runs the full classify [_fullClassifyDelay] after the last fast tier.
  Timer? _fullTimer;

  void _markChanged(int? txnId) {
    _dirty = true;
    if (txnId == null) {
      _needsFull = true;
    } else {
      _newTxnIds.add(txnId);
    }
  }

  /// Reads (ingest calls) now going; a classify waits for them.
  int _reads = 0;

  /// Callers of [_classifyWhenIdle] waiting for the last read to end.
  Completer<void>? _idle;

  /// The classify now running, and the one queued behind it.
  Future<void>? _classifying;
  Future<void>? _classifyNext;

  /// A history run wrote a row: classification is stale and the run holds
  /// the settled snapshot from now until it ends.
  void _rowsChanged([int? txnId]) {
    _markChanged(txnId);
    if (_historyHeld) return;
    _historyHeld = true;
    _ping();
  }

  Future<void> _classifyWhenIdle() {
    final wait = (_idle ??= Completer<void>()).future;
    _flushIdle();
    return wait;
  }

  /// Once no read is going, classifies if needed for everyone waiting.
  void _flushIdle() {
    final idle = _idle;
    if (_reads > 0 || idle == null) return;
    _idle = null;
    classifyIfDirty().then(idle.complete, onError: idle.completeError);
  }

  /// Pings when a history run starts or ends, so [watchSettled] re-reads.
  final _runChanges = StreamController<void>.broadcast(sync: true);

  void _ping() {
    if (!_runChanges.isClosed) _runChanges.add(null);
  }

  /// History reads the app drives itself (the Gmail backfill) now going.
  int _externalRuns = 0;

  /// An external run has written a row: the ledger is not settled until the
  /// last external run ends.
  bool _externalHeld = false;

  /// Marks a history read the app drives itself (the Gmail backfill) as
  /// going. Like a history run it holds the ledger unsettled only once it
  /// writes a row, so a run that finds nothing new (a backfill retried after
  /// a failure re-reads mail it already has) leaves the totals as they are.
  /// Pair every call with [endExternalRun], in a `finally`.
  void beginExternalRun() {
    _externalRuns++;
    _ping();
  }

  void _holdExternal() {
    if (_externalRuns == 0 || _externalHeld) return;
    _externalHeld = true;
    _ping();
  }

  /// Ends a run begun with [beginExternalRun]: classifies once, then the
  /// run no longer holds the ledger unsettled, even when the classify fails.
  Future<void> endExternalRun() async {
    try {
      // The full classify, not the fast tier: the run's rows must carry
      // patterns and groups before the ledger reads settled (#131, #134).
      await (_dirty ? reclassify() : classifyIfDirty());
    } on Object {
      // The rows stay unclassified: the next read or write classifies them.
      _classifiedChecked = false;
      rethrow;
    } finally {
      _externalRuns--;
      if (_externalRuns == 0) _externalHeld = false;
      _ping();
    }
  }

  /// True when no history run that has written rows is in progress and every
  /// transaction has a classification row, so totals read now are the real
  /// ones.
  Future<bool> isSettled() async =>
      !_historyHeld && !_externalHeld && !await _db.hasUnclassified();

  /// [isSettled] now, and again on every run start or end and ledger change.
  /// Distinct values only. A read that fails arrives as a stream error; the
  /// stream stays open and the next change is read again.
  ///
  /// With no run going it first classifies rows an aborted run left
  /// unclassified: the app reads totals only once this says settled (#115),
  /// so nothing else would repair them before the next run.
  Stream<bool> watchSettled() {
    late StreamController<bool> out;
    StreamSubscription<void>? runs;
    StreamSubscription<void>? ledger;
    var reading = Future<void>.value();
    void read(Object? _) {
      // Reads queue, so values come out in the order the changes happened.
      reading = reading.then((_) async {
        try {
          if (!_historyHeld && _externalRuns == 0) await _ensureClassified();
          if (!out.isClosed) out.add(await isSettled());
        } on Object catch (e, st) {
          // Told to the listener, not left on the queue: a failed future there
          // would skip every read after it.
          if (!out.isClosed) out.addError(e, st);
        }
      });
    }

    out = StreamController<bool>(
      onListen: () {
        runs = _runChanges.stream.listen(read);
        ledger = _db
            .customSelect(
              'SELECT 1 AS settled',
              readsFrom: {_db.transactions, _db.txnClassification},
            )
            .watch()
            .listen(read);
      },
      onCancel: () async {
        await runs?.cancel();
        await ledger?.cancel();
      },
    );
    return out.stream.distinct();
  }

  /// At most one history run per engine. The flag is taken when the stream is
  /// listened to and cleared on completion, error and cancellation.
  ///
  /// The run holds the ledger unsettled (see [isSettled]) only once it writes
  /// a row, or from the start with [holdFromStart]; a run that finds nothing
  /// new leaves [watchSettled] and the ledger watchers quiet (#125).
  Stream<ImportProgress> _singleFlight(
    Stream<ImportProgress> Function() start, {
    bool holdFromStart = false,
  }) async* {
    if (_historyClaimed) throw StateError('history import already running');
    _historyClaimed = true;
    if (holdFromStart) _rowsChanged();
    var finished = false;
    try {
      await _ensureClassified();
      yield* start();
      finished = true;
    } finally {
      _historyClaimed = false;
      // A run that did not finish may have failed its own classify: look again.
      if (!finished) _classifiedChecked = false;
      if (_historyHeld) {
        _historyHeld = false;
        _ping();
      }
    }
  }

  /// How many sender codes sent money messages the app could not read.
  Future<int> unreadSenderCount() => _db.unreadSenderCount();

  /// Ids of the banks that have messages in the inbox.
  Future<Set<String>> seenBankIds() async => {
    for (final sender in await _db.distinctSenders())
      ?_parser.bankForSender(sender)?.id,
  };

  /// Open balance gaps: money that moved in a bank account between two
  /// messages that quoted its balance, with no row to show for it. A statement
  /// row is a move, never a snapshot. Computed from the ledger on each call.
  ///
  /// Going forward, newest only (#201): only gaps whose later message arrived
  /// since the first call count, and at most one is returned, the newest (by
  /// time, then event id), and only when it is not older than the newest one
  /// shown before. Showing it raises that floor, so once it is added or
  /// dismissed, older gaps stay hidden.
  Future<List<BalanceGap>> balanceGaps({required DateTime now}) async {
    await _db.setCursorIfAbsent(balanceGapsSince, now.millisecondsSinceEpoch);
    final since = (await _db.cursor(balanceGapsSince))!;
    final open = [
      for (final g in await _openBalanceGaps(now))
        if (g.to.millisecondsSinceEpoch >= since) g,
    ];
    if (open.isEmpty) return const [];
    final newest = open.reduce(
      (a, b) =>
          a.to.isAfter(b.to) || (a.to == b.to && a.toEventId > b.toEventId)
          ? a
          : b,
    );
    if (await _compareToMark(balanceGapFloor, balanceGapFloorAt, newest) < 0) {
      return const [];
    }
    await _raiseMark(balanceGapFloor, balanceGapFloorAt, newest);
    return [newest];
  }

  /// The newest balance each account's messages named, by (bank, last 4).
  /// An account whose messages never carry a balance has no entry.
  Future<Map<(String, String), Paise>> accountBalances() async {
    final e = _db.sourceEvents;
    final rows =
        await (_db.selectOnly(e)
              ..addColumns([e.bank, e.accountLast4, e.balancePaise])
              ..where(
                e.outcome.equals('parsed') &
                    e.balancePaise.isNotNull() &
                    e.accountLast4.isNotNull() &
                    e.bank.isNotNull(),
              )
              ..orderBy([
                OrderingTerm.asc(e.receivedAt),
                OrderingTerm.asc(e.id),
              ]))
            .get();
    // Oldest first, so the newest wins. Re-adding moves the account to the
    // end: the map's order is newest balance last.
    final balances = <(String, String), Paise>{};
    for (final r in rows) {
      final key = (r.read(e.bank)!, r.read(e.accountLast4)!);
      balances
        ..remove(key)
        ..[key] = Paise(r.read(e.balancePaise)!);
    }
    return balances;
  }

  /// Negative, zero or positive: [gap] against the (time, event id) pair kept
  /// in the two cursors, the order `balanceGaps` picks the newest by.
  Future<int> _compareToMark(
    String idName,
    String atName,
    BalanceGap gap,
  ) async {
    final at = await _db.cursor(atName) ?? 0;
    final byTime = gap.to.millisecondsSinceEpoch.compareTo(at);
    if (byTime != 0) return byTime;
    return gap.toEventId.compareTo(await _db.cursor(idName) ?? 0);
  }

  /// Moves the pair to [gap] only when [gap] is newer: it can only rise.
  Future<void> _raiseMark(String idName, String atName, BalanceGap gap) async {
    if (await _compareToMark(idName, atName, gap) <= 0) return;
    await _db.setCursor(atName, gap.to.millisecondsSinceEpoch);
    await _db.setCursor(idName, gap.toEventId);
  }

  Future<List<BalanceGap>> _openBalanceGaps(DateTime now) async {
    // Only the columns the detector reads: this runs on every ledger change.
    final e = _db.sourceEvents;
    final events =
        await (_db.selectOnly(e)
              ..addColumns([
                e.id,
                e.bank,
                e.accountLast4,
                e.receivedAt,
                e.balancePaise,
              ])
              ..where(
                e.outcome.equals('parsed') &
                    e.channel.equals(Channel.statement.name).not() &
                    e.balancePaise.isNotNull() &
                    e.accountLast4.isNotNull() &
                    e.bank.isNotNull(),
              )
              ..orderBy([
                OrderingTerm.asc(e.receivedAt),
                OrderingTerm.asc(e.id),
              ]))
            .get();
    final links = <int, Set<int>>{};
    final te = _db.txnEvents;
    for (final l in await (_db.selectOnly(
      te,
    )..addColumns([te.txnId, te.eventId])).get()) {
      final txnId = l.read(te.txnId)!, eventId = l.read(te.eventId)!;
      (links[txnId] ??= {}).add(eventId);
    }
    final debitCardEvents = {
      for (final r
          in await (_db.selectOnly(e)
                ..addColumns([e.id])
                ..where(e.templateId.isIn(debitCardTemplateIds)))
              .get())
        r.read(e.id)!,
    };
    LedgerMove moveOf(TypedResult r) {
      final t = _db.transactions;
      final eventIds = links[r.read(t.id)!] ?? const <int>{};
      final debitCard = eventIds.any(debitCardEvents.contains);
      return LedgerMove(
        signed: Paise(switch (r.read(t.direction)) {
          'credit' => r.read(t.amountPaise)!,
          'debit' => -r.read(t.amountPaise)!,
          _ => 0,
        }),
        bank: r.read(t.bank)!,
        accountLast4: r.read(t.accountLast4),
        at: r.read(t.occurredAt)!,
        eventIds: eventIds,
        debitCard: debitCard,
        // A typed-in row (no events) is the user's own word, not a card's.
        creditCard:
            !debitCard &&
            eventIds.isNotEmpty &&
            r.read(t.method) == PaymentMethod.card.name,
      );
    }

    final t = _db.transactions;
    final moves = [
      for (final r
          in await (_db.selectOnly(t)
                ..addColumns([
                  t.id,
                  t.direction,
                  t.amountPaise,
                  t.bank,
                  t.accountLast4,
                  t.occurredAt,
                  t.method,
                ])
                ..where(_db.notACopy))
              .get())
        moveOf(r),
    ];
    final dismissed = {
      for (final d in await _db.select(_db.balanceGapDismissals).get())
        (d.fromEventId, d.toEventId),
    };
    return findBalanceGaps(
      [
        for (final r in events)
          BalanceSnapshot(
            eventId: r.read(e.id)!,
            bank: r.read(e.bank)!,
            accountLast4: r.read(e.accountLast4)!,
            at: r.read(e.receivedAt)!,
            balance: Paise(r.read(e.balancePaise)!),
          ),
      ],
      moves,
      dismissed,
      now,
      isUnknownBank: _parser.isUnknownBank,
      sameBank: _parser.sameBank,
    );
  }

  /// Reads bank statement text, one string per PDF page, with the bundle this
  /// engine runs on. Pure: nothing is stored; see [readStatement].
  StatementReading readStatementPages(List<String> pages) =>
      readStatement(pages, _parser.bundle);

  /// The name [bank]'s payments carry on their rows, which is what
  /// [previewStatement] and [importStatement] take as `bank`.
  String bankRowName(BankInfo bank) => _parser.rowNameOf(bank);

  /// What importing [reading] into [bank] (display name, as on its rows)
  /// would do: how many rows Fincy already has and how many it would add.
  /// Nothing is written.
  Future<StatementPreview> previewStatement(
    StatementReading reading, {
    required String bank,
    required String? accountLast4,
  }) => previewStatementRows(
    _db,
    _key,
    reading,
    bank: bank,
    accountLast4: accountLast4,
    banks: _bankMatch,
  );

  BankMatch get _bankMatch => (
    sameBank: _parser.sameBank,
    isUnknownBank: _parser.isUnknownBank,
    samePayee: (name, upi, line) =>
        _payees.agrees(
          _payees.resolve((name: name, upi: upi)),
          _payees.resolve((name: line, upi: null)),
        ) ==
        true,
  );

  /// Adds the rows of [reading] Fincy lacks, as payments from the `statement`
  /// channel, and returns how many. Rows already in the ledger are matched
  /// one to one and left alone; a second import adds nothing.
  Future<int> importStatement(
    StatementReading reading, {
    required String bank,
    required String? accountLast4,
    Set<StatementRow> leaveOut = const {},
  }) async {
    final added = await addStatementRows(
      _db,
      _key,
      reading,
      bank: bank,
      accountLast4: accountLast4,
      banks: _bankMatch,
      leaveOut: leaveOut,
    );
    // A match may have made a held payment count, so this runs with none added.
    await reclassify();
    return added;
  }

  /// Hides [gap] for good.
  Future<void> dismissBalanceGap(BalanceGap gap) => _db
      .into(_db.balanceGapDismissals)
      .insert(
        BalanceGapDismissalsCompanion.insert(
          bank: gap.bank,
          accountLast4: gap.accountLast4,
          fromEventId: gap.fromEventId,
          toEventId: gap.toEventId,
        ),
        mode: InsertMode.insertOrIgnore,
      );

  /// The open gap the user has not been told about, returned once (the same
  /// single gap [balanceGaps] shows): the cursor moves to it.
  Future<List<BalanceGap>> takeUnnotifiedBalanceGaps({
    required DateTime now,
  }) async {
    final fresh = [
      for (final g in await balanceGaps(now: now))
        if (await _compareToMark(balanceGapNotified, balanceGapNotifiedAt, g) >
            0)
          g,
    ];
    for (final g in fresh) {
      await _raiseMark(balanceGapNotified, balanceGapNotifiedAt, g);
    }
    return fresh;
  }

  Future<ImportState> importState() => readImportState(_db);

  /// Where to find the SMS behind [txnId] in the phone's inbox, or null when
  /// no SMS event backs it (manual, email, notification). The inbox id may be
  /// null on an old row. Only ids, time, sender and amount are kept, never
  /// the text (#6, #59).
  Future<SourceSmsRef?> sourceSmsOf(int txnId) async {
    final event = await _db.smsEventOf(txnId);
    if (event == null) return null;
    final txn = await (_db.select(
      _db.transactions,
    )..where((t) => t.id.equals(txnId))).getSingle();
    return SourceSmsRef(
      inboxId: event.inboxId,
      // Drift reads DateTime columns back in local time.
      receivedAt: event.receivedAt.toUtc(),
      sender: event.sender,
      amount: Paise(txn.amountPaise),
    );
  }

  /// Every transaction, newest first. Emits again whenever the ledger changes.
  ///
  /// Every `customSelect` watch needs its own SQL text: drift shares a stream
  /// by SQL and variables only, so a shared text would make the first
  /// subscriber's `readsFrom` decide the refresh for all.
  Stream<List<LedgerEntry>> watchLedger() {
    // The classification overlay, the user's decisions and rules all decide
    // an entry, so watch every table that feeds it.
    return _db
        .customSelect(
          'SELECT 1 AS ledger',
          readsFrom: {
            _db.transactions,
            _db.txnClassification,
            _db.userDecisions,
            _db.categoryRules,
            _db.scanIntents,
            _db.txnEvents,
          },
        )
        .watch()
        .asyncMap((_) async {
          // A copy: the shared list keeps the database's order.
          return [...(await _readLedger()).entries]..sort((a, b) {
            final byTime = b.occurredAt.compareTo(a.occurredAt);
            return byTime != 0 ? byTime : b.id.compareTo(a.id);
          });
        });
  }

  /// One question per payee for every uncategorised spend payment, in the
  /// order the stack shows them. Emits again whenever the ledger, a snooze or
  /// a custom category changes. [now] is the clock for the recency and
  /// history windows; it defaults to the real time. With [period] only the
  /// payments inside it (`fromUtc` inclusive, `toUtc` exclusive) are asked
  /// about, and with [also] those inside that second span too; the learning
  /// still uses every payment.
  Stream<List<CategoryQuestion>> watchCategoryQuestions({
    DateTime Function()? now,
    ({DateTime fromUtc, DateTime toUtc})? period,
    ({DateTime fromUtc, DateTime toUtc})? also,
  }) {
    return _db
        .customSelect(
          'SELECT 1 AS category_questions',
          readsFrom: {
            _db.transactions,
            _db.txnClassification,
            _db.userDecisions,
            _db.categoryRules,
            _db.scanIntents,
            _db.txnEvents,
            _db.questionSnoozes,
            _db.customCategories,
          },
        )
        .watch()
        .asyncMap((_) async {
          final (:rows, :entries) = await _readLedger();
          final custom = await _db.select(_db.customCategories).get();
          final snoozes = await _db.select(_db.questionSnoozes).get();
          return buildCategoryQuestions(
            words: _shopWords,
            entries: entries,
            // Rules match the stored row's own payee, not a scan's.
            payeeKeys: {
              for (final (txn, _) in rows)
                txn.id: ?payeeKeyOf(
                  upiId: txn.upiId,
                  counterparty: txn.counterparty,
                ),
            },
            snoozes: {for (final s in snoozes) s.key: s.snoozedAt},
            categoryKeys: {...categoryKeys, for (final c in custom) c.id},
            now: (now ?? DateTime.now)(),
            period: period,
            also: also,
          );
        });
  }

  /// Every category key that exists now (built-in, then the user's own), best
  /// first by how the user uses them (see `rankCategoriesByUse`). Emits again
  /// whenever the ledger or the custom categories change. [now] defaults to
  /// the real time.
  Stream<List<String>> watchCategoryRanking({DateTime Function()? now}) {
    return _db
        .customSelect(
          'SELECT 1 AS category_ranking',
          readsFrom: {
            _db.transactions,
            _db.txnClassification,
            _db.userDecisions,
            _db.categoryRules,
            _db.scanIntents,
            _db.txnEvents,
            _db.customCategories,
          },
        )
        .watch()
        .asyncMap((_) async {
          final entries = (await _readLedger()).entries;
          final custom = await _db.select(_db.customCategories).get();
          return rankCategoriesByUse(
            entries: entries,
            categoryKeys: [...categoryKeys, for (final c in custom) c.id],
            now: (now ?? DateTime.now)(),
          );
        });
  }

  /// Today's payments the user has not handled, in the order the Home deck
  /// shows them (see [buildTodayPayments]). Emits again whenever the ledger, a
  /// prompt mark or a custom category changes. [now] defaults to the real time.
  Stream<List<TodayPayment>> watchTodayPayments({DateTime Function()? now}) {
    return _db
        .customSelect(
          'SELECT 1 AS today_payments',
          readsFrom: {
            _db.transactions,
            _db.txnClassification,
            _db.userDecisions,
            _db.categoryRules,
            _db.scanIntents,
            _db.txnEvents,
            _db.customCategories,
            _db.paymentPrompts,
          },
        )
        .watch()
        .asyncMap(
          (_) async => (await _todayState((now ?? DateTime.now)())).show,
        );
  }

  /// One payment by id for the alert popup: today's list entry when it is
  /// still there, else built from the ledger entry (handled, or from an
  /// earlier day). Null when no such payment exists.
  Future<TodayPayment?> paymentById(
    int txnId, {
    DateTime Function()? now,
  }) async {
    final at = (now ?? DateTime.now)();
    // An alert or link made before the user linked it away.
    txnId = rootOf(await sameCopies(_db), txnId);
    final listed = (await _todayState(
      at,
    )).show.where((p) => p.entry.id == txnId).firstOrNull;
    if (listed != null) return listed;
    final (:rows, :entries) = await _readLedger();
    final custom = await _db.select(_db.customCategories).get();
    return buildPaymentById(
      words: _shopWords,
      entries: entries,
      id: txnId,
      payeeKeys: {
        for (final (txn, _) in rows)
          txn.id: ?payeeKeyOf(upiId: txn.upiId, counterparty: txn.counterparty),
      },
      categoryKeys: {...categoryKeys, for (final c in custom) c.id},
      now: at,
    );
  }

  /// What the alert poster should do now: [AlertPlan.show] is the list the
  /// notifications mirror, [AlertPlan.newIds] the ones to post, and
  /// [AlertPlan.clear] the posted ones to cancel (handled, or no longer today).
  Future<AlertPlan> alertPlan({DateTime Function()? now}) async =>
      (await _todayState((now ?? DateTime.now)())).plan;

  Future<({List<TodayPayment> show, AlertPlan plan})> _todayState(
    DateTime now,
  ) async {
    final (:rows, :entries) = await _readLedger();
    final custom = await _db.select(_db.customCategories).get();
    final prompts = await _db.select(_db.paymentPrompts).get();
    final handled = {
      for (final p in prompts)
        if (p.handledAt != null) p.txnId,
    };
    final notified = {
      for (final p in prompts)
        if (p.notifiedAt != null) p.txnId,
    };
    final show = buildTodayPayments(
      words: _shopWords,
      entries: entries,
      handled: handled,
      notified: notified,
      snoozes: {
        for (final p in prompts)
          if (p.snoozedAt != null) p.txnId: p.snoozedAt!,
      },
      payeeKeys: {
        for (final (txn, _) in rows)
          txn.id: ?payeeKeyOf(upiId: txn.upiId, counterparty: txn.counterparty),
      },
      categoryKeys: {...categoryKeys, for (final c in custom) c.id},
      now: now,
    );
    final todayIds = {
      for (final e in entries)
        if (isTodayPayment(e, now)) e.id,
    };
    return (
      show: show,
      plan: AlertPlan(
        show: show,
        newIds: [
          for (final p in show)
            if (!p.notified) p.entry.id,
        ],
        clear: [
          for (final p in prompts)
            if (p.notifiedAt != null &&
                p.clearedAt == null &&
                (handled.contains(p.txnId) || !todayIds.contains(p.txnId)))
              p.txnId,
        ],
      ),
    );
  }

  /// The notifications for [txnIds] were posted.
  Future<void> markNotified(List<int> txnIds) async {
    final at = Value(DateTime.now().toUtc());
    for (final id in txnIds) {
      await _db.savePrompt(id, PaymentPromptsCompanion(notifiedAt: at));
    }
  }

  /// The notifications for [txnIds] were cancelled.
  Future<void> markCleared(List<int> txnIds) async {
    final at = Value(DateTime.now().toUtc());
    for (final id in txnIds) {
      await _db.savePrompt(id, PaymentPromptsCompanion(clearedAt: at));
    }
  }

  Future<void> markHandled(int txnId, HandledHow how) => _db.savePrompt(
    txnId,
    PaymentPromptsCompanion(
      handledAt: Value(DateTime.now().toUtc()),
      handledHow: Value(how.name),
    ),
  );

  Future<bool> _isHandled(int txnId) async =>
      await (_db.select(_db.paymentPrompts)
            ..where((p) => p.txnId.equals(txnId) & p.handledAt.isNotNull()))
          .getSingleOrNull() !=
      null;

  /// The ids of today's payments whose payee is [pattern]'s.
  Future<List<int>> _todayIdsOfPayee(String pattern, DateTime now) async {
    final want = rules_.normalizeRulePattern(pattern);
    final (:rows, :entries) = await _readLedger();
    final keys = {
      for (final (txn, _) in rows)
        txn.id: ?payeeKeyOf(upiId: txn.upiId, counterparty: txn.counterparty),
    };
    // As the rule itself matches: the payee, or the recognised shop's name.
    bool wanted(String? name) =>
        name != null && rules_.normalizeRulePattern(name) == want;
    return [
      for (final e in entries)
        if (isTodayPayment(e, now) &&
            keys[e.id] != null &&
            (wanted(keys[e.id]) || wanted(e.merchantName)))
          e.id,
    ];
  }

  /// Clears the handled mark only when the user's own sorting made it.
  Future<void> _clearHandledSorted(int txnId) =>
      (_db.update(_db.paymentPrompts)..where(
            (p) =>
                p.txnId.equals(txnId) &
                p.handledHow.equals(HandledHow.sorted.name),
          ))
          .write(
            const PaymentPromptsCompanion(
              handledAt: Value(null),
              handledHow: Value(null),
            ),
          );

  /// Undo of [markHandled]: the payment is a today payment again.
  Future<void> clearHandled(int txnId) =>
      (_db.update(
        _db.paymentPrompts,
      )..where((p) => p.txnId.equals(txnId))).write(
        const PaymentPromptsCompanion(
          handledAt: Value(null),
          handledHow: Value(null),
        ),
      );

  /// Tells drift every table changed, so every `watch*` stream reads again.
  /// Call it after another engine on the same database file wrote (the
  /// notification popup): drift cannot see a write made on another connection.
  void notifyExternalWrite() => _db.markTablesUpdated(_db.allTables);

  /// "Later" on a today payment: it goes behind the rest until the day ends.
  Future<void> snoozeToday(int txnId) => _db.savePrompt(
    txnId,
    PaymentPromptsCompanion(snoozedAt: Value(DateTime.now().toUtc())),
  );

  /// Scans that matched a payment, by that payment's id.
  Future<Map<int, ScanRow>> _matchedScans() async => {
    for (final s in await _db.select(_db.scanIntents).get())
      if (s.matchedTxnId != null) s.matchedTxnId!: s,
  };

  /// The last whole-ledger read and the database state it was started at, so
  /// every caller woken by one write shares one build (#81).
  ({(int, int) version, Future<_Ledger> read})? _shared;

  /// The whole ledger as it is now. A call made after a write never gets a
  /// build started before it. Inside a transaction it always builds, and keeps
  /// nothing: its writes can still roll back, and waiting for a build started
  /// outside would deadlock.
  Future<_Ledger> _readLedger() async {
    if (_db.inTransaction) return _buildLedger();
    final version = await _db.stateVersion();
    final held = _shared;
    if (held != null && held.version == version) return held.read;
    final read = _buildLedger();
    _shared = _closed ? null : (version: version, read: read);
    // A failed build reaches those waiting for it and is not kept.
    unawaited(
      read.then<void>(
        (_) {},
        onError: (Object _) {
          if (identical(_shared?.read, read)) _shared = null;
        },
      ),
    );
    return read;
  }

  Future<_Ledger> _buildLedger() async {
    final rows = await _db.classifiedTransactions();
    return (
      rows: List<(TxnRow, ClassRow?)>.unmodifiable(rows),
      entries: List<LedgerEntry>.unmodifiable(await _entriesOf(rows)),
    );
  }

  /// Entries for [rows], in the order given. [original] shows each payment's
  /// own amount and direction, as the members of a group do.
  Future<List<LedgerEntry>> _entriesOf(
    List<(TxnRow, ClassRow?)> rows, {
    bool original = false,
  }) async {
    final resolver = await rules_.loadResolver(_db);
    final decisions = await _db.select(_db.userDecisions).get();
    final confirmed = {
      for (final d in decisions)
        if (d.kind == decisionLooksRight) d.txnId,
    };
    final excluded = {
      for (final d in decisions)
        if (d.kind == decisionExclude) d.txnId,
    };
    final splits = {
      for (final d in decisions)
        if (d.kind == decisionSplitShare) d.txnId: ?parseSplitShare(d.value),
    };
    final settles = {
      for (final d in decisions)
        if (d.kind == decisionSettlementLink)
          d.txnId: parseSettlementLinks(d.value),
    };
    final notes = {
      for (final d in decisions)
        if (d.kind == decisionNote) d.txnId: d.value,
    };
    final cash = {
      for (final d in decisions)
        if (d.kind == decisionCashPart) d.txnId: int.parse(d.value),
    };
    final copies = copiesIn(decisions);
    final copyIds = <int, List<int>>{};
    final directCopyIds = <int, List<int>>{};
    for (final copy in copies.keys.toList()..sort()) {
      (copyIds[rootOf(copies, copy)] ??= []).add(copy);
      (directCopyIds[copies[copy]!] ??= []).add(copy);
    }
    final scans = await _matchedScans();
    final channels = await _db.channelsByTxn();
    final byId = {for (final (txn, _) in rows) txn.id: txn};
    return [
      for (final (txn, cls) in rows)
        _entryOf(
          txn,
          cls,
          resolver,
          _merchants,
          looksRight: confirmed.contains(txn.id),
          excluded: excluded.contains(txn.id),
          split: splits[txn.id],
          settles: settles[txn.id] ?? const [],
          scan: scans[txn.id],
          // Unchangeable: callers of one build share the entry.
          channels: switch (channels[txn.id]) {
            null => null,
            final found => UnmodifiableSetView(found),
          },
          note: notes[txn.id],
          cashPartOf: cash[txn.id],
          // Unchangeable, like [channels].
          copyIds: List.unmodifiable(copyIds[txn.id] ?? const <int>[]),
          directCopyIds: List.unmodifiable(
            directCopyIds[txn.id] ?? const <int>[],
          ),
          original: original,
          linked: cls?.transferKind == TransferKind.pair.name
              ? byId[cls!.linkedTxnId]
              : null,
        ),
    ];
  }

  /// The groups the user has not answered yet, newest first. Emits again
  /// whenever a group or a payment changes.
  Stream<List<LinkSuggestion>> watchLinkSuggestions() => _db
      .customSelect(
        'SELECT 1 AS link_suggestions',
        readsFrom: {
          _db.txnGroups,
          _db.txnGroupMembers,
          _db.transactions,
          _db.txnClassification,
        },
      )
      .watch()
      .asyncMap((_) async {
        final groups =
            await (_db.select(_db.txnGroups)
                  ..where((g) => g.status.equals(groupSuggested))
                  ..orderBy([(g) => OrderingTerm.desc(g.id)]))
                .get();
        return [for (final g in groups) ?await _suggestionOf(g.id)];
      });

  /// One group with its payments, whatever its state; null for an unknown id,
  /// or one whose payments are all copies now.
  Future<LinkSuggestion?> groupDetail(int id) async {
    final row = await (_db.select(
      _db.txnGroups,
    )..where((g) => g.id.equals(id))).getSingleOrNull();
    return row == null ? null : _suggestionOf(id);
  }

  Future<LinkSuggestion?> _suggestionOf(int id) async {
    final memberIds = await (_db.select(
      _db.txnGroupMembers,
    )..where((m) => m.groupId.equals(id))).map((m) => m.txnId).get();
    final rows = await _db.classifiedTransactions(
      where: (t) => t.id.isIn(memberIds),
    );
    rows.sort((a, b) {
      final byTime = a.$1.occurredAt.compareTo(b.$1.occurredAt);
      return byTime != 0 ? byTime : a.$1.id.compareTo(b.$1.id);
    });
    // Copies are not among the rows, and a group may hold nothing else.
    if (rows.isEmpty) return null;
    final members = await _entriesOf(rows, original: true);
    var net = 0;
    for (final m in members) {
      net += m.direction == Direction.credit ? m.amount.value : -m.amount.value;
    }
    final first = members.first;
    return LinkSuggestion(
      id: id,
      counterparty: first.counterparty ?? first.upiId!,
      members: members,
      net: Paise(net.abs()),
      netDirection: net > 0
          ? Direction.credit
          : net < 0
          ? Direction.debit
          : Direction.unknown,
    );
  }

  /// Counts the group's net once: the earliest payment carries it and the
  /// rest leave every total. With [memberTxnIds] only those payments are
  /// clubbed (at least two, all from the group); the others count on their
  /// own and the chosen set is what the user's answer remembers (#112).
  /// Throws [ArgumentError] for an unknown [id], a bad set, or a split or
  /// settled payment among those to club.
  Future<void> clubGroup(int id, {Set<int>? memberTxnIds}) async {
    if (memberTxnIds == null) {
      await _requireUnlinked(await _memberIds(id));
      return _answerGroup(id, groupClubbed);
    }
    final members = await _memberIds(id);
    if (!members.containsAll(memberTxnIds) ||
        memberTxnIds.length < linkMinMembers) {
      throw ArgumentError.value(memberTxnIds, 'memberTxnIds', 'not a subset');
    }
    await _requireUnlinked(memberTxnIds);
    await _setMembers(id, memberTxnIds);
    await _answerGroup(id, groupClubbed);
  }

  /// Replaces the payments of a clubbed group: remove some, or add others
  /// (see [groupCandidates]); the net is counted again. Fewer than two left
  /// unclubs it. Throws [ArgumentError] for a group that is not clubbed, or a
  /// payment that does not exist or is split or settled.
  Future<void> editGroup(int id, {required Set<int> memberTxnIds}) async {
    final row = await (_db.select(
      _db.txnGroups,
    )..where((g) => g.id.equals(id))).getSingleOrNull();
    if (row?.status != groupClubbed) {
      throw ArgumentError.value(id, 'id', 'not a clubbed group');
    }
    if (memberTxnIds.length < linkMinMembers) return unclub(id);
    final known = await (_db.select(
      _db.transactions,
    )..where((t) => t.id.isIn(memberTxnIds))).get();
    if (known.length != memberTxnIds.length) {
      throw ArgumentError.value(memberTxnIds, 'memberTxnIds', 'unknown');
    }
    await _requireUnlinked(memberTxnIds);
    await _setMembers(id, memberTxnIds);
    await reclassify();
  }

  /// Payments [editGroup] can add to group [id]: the same person, within 7
  /// days of its first or last payment, counting as spend or income, not
  /// split or settled and not in a clubbed group. Oldest first; empty for an
  /// unknown id, or a group whose payments are all copies now.
  Future<List<LedgerEntry>> groupCandidates(int id) async {
    final memberIds = await _memberIds(id);
    if (memberIds.isEmpty) return const [];
    final all = await _db.classifiedTransactions();
    final members = [
      for (final r in all)
        if (memberIds.contains(r.$1.id)) r.$1,
    ];
    if (members.isEmpty) return const [];
    final key = _payeeKey(members.first);
    final times = [for (final m in members) m.occurredAt.toUtc()]..sort();
    final linked = await linkedPaymentIds(_db);
    final from = times.first.subtract(linkMaxSpan);
    final to = times.last.add(linkMaxSpan);
    final rows = [
      for (final r in all)
        if (!memberIds.contains(r.$1.id) &&
            !linked.contains(r.$1.id) &&
            _payeeKey(r.$1) == key &&
            !r.$1.occurredAt.isBefore(from) &&
            !r.$1.occurredAt.isAfter(to) &&
            r.$2?.groupRole == null)
          r,
    ]..sort((a, b) => a.$1.occurredAt.compareTo(b.$1.occurredAt));
    final entries = await _entriesOf(rows, original: true);
    return [
      for (final e in entries)
        if (e.ledgerClass == LedgerClass.spend ||
            e.ledgerClass == LedgerClass.income)
          e,
    ];
  }

  String? _payeeKey(TxnRow t) =>
      payeeKeyOf(upiId: t.upiId, counterparty: t.counterparty);

  Future<void> _requireUnlinked(Set<int> ids) async {
    if ((await linkedPaymentIds(_db)).any(ids.contains)) {
      throw ArgumentError.value(ids, 'memberTxnIds', 'split or settled up');
    }
  }

  Future<Set<int>> _memberIds(int id) async => {
    ...await (_db.select(
      _db.txnGroupMembers,
    )..where((m) => m.groupId.equals(id))).map((m) => m.txnId).get(),
  };

  /// Stores [ids] as the group's members and its key. An older answer with
  /// the same set is replaced by this one.
  Future<void> _setMembers(int id, Set<int> ids) async {
    final sorted = ids.toList()..sort();
    final key = sorted.join(',');
    await _db.transaction(() async {
      final clash = await (_db.select(
        _db.txnGroups,
      )..where((g) => g.memberKey.equals(key) & g.id.equals(id).not())).get();
      final gone = [for (final g in clash) g.id];
      await (_db.delete(_db.txnGroups)..where((g) => g.id.isIn(gone))).go();
      await (_db.delete(
        _db.txnGroupMembers,
      )..where((m) => m.groupId.isIn([...gone, id]))).go();
      await (_db.update(_db.txnGroups)..where((g) => g.id.equals(id))).write(
        TxnGroupsCompanion(memberKey: Value(key)),
      );
      await _db.batch(
        (b) => b.insertAll(_db.txnGroupMembers, [
          for (final t in sorted)
            TxnGroupMembersCompanion.insert(groupId: id, txnId: t),
        ]),
      );
    });
  }

  /// Counts every payment of the group on its own, and never asks about this
  /// set of payments again. A new payment with the same person is a new set.
  Future<void> keepSeparate(int id) => _answerGroup(id, groupSeparate);

  /// Undoes a club: every payment counts on its own again, and the group is
  /// not suggested again.
  Future<void> unclub(int id) => _answerGroup(id, groupSeparate);

  Future<void> _answerGroup(int id, String status) async {
    final changed =
        await (_db.update(_db.txnGroups)..where((g) => g.id.equals(id))).write(
          TxnGroupsCompanion(
            status: Value(status),
            decidedAt: Value(DateTime.now().toUtc()),
          ),
        );
    if (changed == 0) throw ArgumentError.value(id, 'id', 'no such group');
    await reclassify();
  }

  Future<List<budgets_.Budget>> budgets() => budgets_.listBudgets(_db);

  /// Sets the overall limit ([category] null) or one category's limit. A
  /// [monthlyPaise] of 0 removes it.
  Future<void> setBudget({String? category, required int monthlyPaise}) =>
      budgets_.setBudget(_db, category: category, monthlyPaise: monthlyPaise);

  /// Spend against every budget in the IST month.
  Future<List<budgets_.BudgetUsage>> budgetUsage(int year, int month) =>
      budgets_.budgetUsage(_db, year, month);

  /// The budgets the user built, oldest first.
  Future<List<CustomBudget>> customBudgets() =>
      custom_budgets_.listCustomBudgets(_db);

  /// Adds a custom budget, or replaces the one with [id]; returns its id.
  /// [firstDay] and [lastDay] (IST days, both inside) are for
  /// [BudgetPeriod.dates] only. Throws [ArgumentError] for an empty name, an
  /// amount of 0 or less, neither a category nor a payee, or bad dates.
  Future<int> saveCustomBudget({
    int? id,
    required String name,
    required Paise amount,
    required BudgetPeriod period,
    DateTime? firstDay,
    DateTime? lastDay,
    Iterable<String> categories = const [],
    Iterable<String> payees = const [],
  }) => custom_budgets_.saveCustomBudget(
    _db,
    id: id,
    name: name,
    amount: amount,
    period: period,
    firstDay: firstDay,
    lastDay: lastDay,
    categories: categories,
    payees: payees,
  );

  Future<void> deleteCustomBudget(int id) =>
      custom_budgets_.deleteCustomBudget(_db, id);

  /// Every custom budget against the spend of its range at [now].
  Future<List<CustomBudgetUsage>> customBudgetUsage(DateTime now) =>
      custom_budgets_.customBudgetUsage(_db, now);

  /// [text] of one bank message with everything personal masked, to send with
  /// a bank request; null for an OTP or login message (never sent) and for
  /// text that leaves nothing.
  String? maskSample(String text) => mask_.maskSample(
    text,
    bundle: _parser.bundle,
    bankNames: [for (final b in _banks) b.name],
  );

  /// Payees paid about monthly and still active at [nowUtc] (default now).
  Future<List<RecurringPayment>> recurring({DateTime? nowUtc}) async {
    await _ensureClassified();
    return detectRecurring(_db, _merchants, nowUtc: nowUtc);
  }

  /// Regular salary credits with the four weeks of spend after each. A cycle
  /// is listed only once its four weeks are over by [nowUtc] (default now).
  Future<List<SalaryCycle>> salaryCycles({DateTime? nowUtc}) async {
    await _ensureClassified();
    return findSalaryCycles(
      await _db.classifiedTransactions(),
      await _excludedIds(),
      nowUtc ?? DateTime.now().toUtc(),
    );
  }

  /// Tips the last four weeks support, biggest first, without the ones the
  /// user dismissed. No tips while the ledger is not settled.
  Future<SavingsReport> savingsTips(DateTime nowUtc) async {
    await _ensureClassified();
    return buildSavingsReport(
      rows: await _db.classifiedTransactions(),
      excluded: await _excludedIds(),
      recurring: await recurring(nowUtc: nowUtc),
      dismissed: {
        for (final d in await _db.select(_db.tipDismissals).get())
          d.id: d.dismissedAt,
      },
      nowUtc: nowUtc,
      settled: await isSettled(),
      scans: await _matchedScans(),
    );
  }

  /// "Not for me": [id] (`SavingsTip.id`) never comes back. [nowUtc] (default
  /// now) dates the dismissal, which counts for its IST month (#211).
  Future<void> dismissTip(String id, {DateTime? nowUtc}) => _db
      .into(_db.tipDismissals)
      .insert(
        TipDismissalsCompanion.insert(
          id: id,
          dismissedAt: nowUtc ?? DateTime.now().toUtc(),
        ),
        mode: InsertMode.insertOrIgnore,
      );

  /// "Later" on a category question: [key] (`CategoryQuestion.key`) goes to
  /// the back of the stack. Asking again moves it back to now.
  Future<void> snoozeQuestion(String key) => _db
      .into(_db.questionSnoozes)
      .insert(
        QuestionSnoozesCompanion.insert(
          key: key,
          snoozedAt: DateTime.now().toUtc(),
        ),
        mode: InsertMode.insertOrReplace,
      );

  /// The categories the user made, oldest first.
  Future<List<CustomCategory>> customCategories() =>
      custom_.listCustomCategories(_db);

  /// [customCategories], again after every change.
  Stream<List<CustomCategory>> watchCustomCategories() =>
      custom_.watchCustomCategories(_db);

  /// Makes a category (`custom:<uuid>`). [name] is trimmed, at most 24
  /// characters and unique ignoring case among the user's categories and
  /// [reservedNames] (the built-in labels); else a `CategoryException`.
  Future<CustomCategory> createCategory({
    required String name,
    required String icon,
    required int colorIndex,
    Set<String> reservedNames = const {},
  }) async {
    final made = await custom_.createCustomCategory(
      _db,
      name: name,
      icon: icon,
      colorIndex: colorIndex,
      reserved: reservedNames,
    );
    // Payees holding the name's words move to it at once (#74).
    await reclassify();
    return made;
  }

  /// Renames and restyles a category; payments keep it. Same name rules as
  /// [createCategory].
  Future<void> updateCategory(
    String id, {
    required String name,
    required String icon,
    required int colorIndex,
    Set<String> reservedNames = const {},
  }) => custom_.updateCustomCategory(
    _db,
    id,
    name: name,
    icon: icon,
    colorIndex: colorIndex,
    reserved: reservedNames,
  );

  /// Deletes a category and its subcategories; its payments, rules, pattern
  /// answers and budget move to [moveTo] (default `other`).
  Future<void> deleteCategory(
    String id, {
    String moveTo = rules_.defaultCategory,
  }) async {
    await custom_.deleteCustomCategory(_db, id, moveTo: moveTo);
    await reclassify();
  }

  /// The subcategories the user made, oldest first.
  Future<List<CustomSubcategory>> customSubcategories() =>
      subcategories_.listCustomSubcategories(_db);

  /// [customSubcategories], again after every change.
  Stream<List<CustomSubcategory>> watchCustomSubcategories() =>
      subcategories_.watchCustomSubcategories(_db);

  /// Makes a subcategory (`custom:<uuid>`) of the spending category
  /// [category]. The name rules are those of [createCategory], unique within
  /// the category; else a `CategoryException`.
  Future<CustomSubcategory> createSubcategory({
    required String category,
    required String name,
    Set<String> reservedNames = const {},
  }) => subcategories_.createCustomSubcategory(
    _db,
    category: category,
    name: name,
    reserved: reservedNames,
  );

  /// Renames a subcategory; payments and rules keep it.
  Future<void> renameSubcategory(
    String id, {
    required String name,
    Set<String> reservedNames = const {},
  }) => subcategories_.renameCustomSubcategory(
    _db,
    id,
    name: name,
    reserved: reservedNames,
  );

  /// Deletes a subcategory; its payments and rules stay in the category.
  Future<void> deleteSubcategory(String id) async {
    await subcategories_.deleteCustomSubcategory(_db, id);
    await reclassify();
  }

  Future<List<rules_.CategoryRule>> rules() => rules_.listRules(_db);

  /// Always map [pattern] (payee name or UPI id) to [category], which may be
  /// a pick with a subcategory (`transport/auto`). With [handledTxnId] (the
  /// today payment the user answered), that payment and every other today
  /// payment of the same payee the rule now sorts are marked handled in the
  /// same transaction, so none stays on the list or in the alerts. [now] is
  /// for tests.
  ///
  /// [correctedTxnId] (and [handledTxnId]) is the payment the user corrected:
  /// its own earlier choice, which outranks any rule, gives way to the rule.
  /// Other payments keep theirs.
  Future<void> upsertRule(
    String pattern,
    String category, {
    int? handledTxnId,
    int? correctedTxnId,
    DateTime Function()? now,
  }) async {
    await _db.transaction(() async {
      await rules_.upsertRule(_db, pattern, category);
      for (final id in {?correctedTxnId, ?handledTxnId}) {
        await _yieldToRule(id, pattern, category);
      }
      if (handledTxnId == null) return;
      final others = await _todayIdsOfPayee(pattern, (now ?? DateTime.now)());
      for (final id in {handledTxnId, ...others}) {
        // A payment the user dealt with another way keeps that mark.
        if (id == handledTxnId || !await _isHandled(id)) {
          await markHandled(id, HandledHow.sorted);
        }
      }
    });
    await reclassify();
  }

  /// Drops the user's own category for [txnId] so the new rule applies to it.
  /// A rule matches the stored row (and the shop recognised from it), not a
  /// payee a scan supplied: where it cannot match, the choice takes [pick]
  /// instead.
  Future<void> _yieldToRule(int txnId, String pattern, String pick) async {
    if (!await _hasDecision(txnId, decisionCategory)) return;
    final row = await (_db.select(
      _db.transactions,
    )..where((t) => t.id.equals(txnId))).getSingle();
    final (:category, :subcategory) = subcategories_.readPick(pick);
    final matches =
        rules_.RuleResolver([
          rules_.CategoryRule(
            pattern: rules_.normalizeRulePattern(pattern),
            category: category,
            source: 'you',
          ),
        ]).ruleOf(
          upiId: row.upiId,
          counterparty: row.counterparty,
          merchantName: _merchants
              .match(counterparty: row.counterparty, upiId: row.upiId)
              ?.name,
        ) !=
        null;
    if (!matches) {
      return _storeDecision(
        txnId,
        decisionCategory,
        category,
        subcategory: subcategory,
      );
    }
    await _deleteCategoryDecision(txnId);
  }

  Future<void> _deleteCategoryDecision(int txnId) =>
      (_db.delete(_db.userDecisions)..where(
            (d) => d.txnId.equals(txnId) & d.kind.equals(decisionCategory),
          ))
          .go();

  /// Removes the rule for [pattern].
  Future<void> removeRule(String pattern) async {
    await rules_.removeRule(_db, pattern);
    await reclassify();
  }

  /// What an answer about [txnId] can change, as it is now, for Undo
  /// ([restoreAnswer]): the payment's own category choice, "looks right" and
  /// handled mark
  /// and, with [pattern] (the answer writes a rule), the rule on that payee
  /// and the handled marks of its today payments. [now] is for tests.
  Future<AnswerState> captureAnswer(
    int txnId, {
    String? pattern,
    DateTime Function()? now,
  }) => _db.transaction(() async {
    txnId = await _categoryOwner(txnId);
    final key = pattern == null ? null : rules_.normalizeRulePattern(pattern);
    final ids = {
      txnId,
      if (key != null) ...await _todayIdsOfPayee(key, (now ?? DateTime.now)()),
    };
    final marks = {
      for (final p in await (_db.select(
        _db.paymentPrompts,
      )..where((p) => p.txnId.isIn(ids))).get())
        p.txnId: p,
    };
    return AnswerState._(
      txnId,
      key,
      key == null
          ? null
          : await (_db.select(
              _db.categoryRules,
            )..where((r) => r.pattern.equals(key))).getSingleOrNull(),
      await (_db.select(_db.userDecisions)..where(
            (d) => d.txnId.equals(txnId) & d.kind.equals(decisionCategory),
          ))
          .getSingleOrNull(),
      await (_db.select(_db.userDecisions)..where(
            (d) => d.txnId.equals(txnId) & d.kind.equals(decisionLooksRight),
          ))
          .getSingleOrNull(),
      {for (final id in ids) id: marks[id]},
    );
  });

  /// Puts back exactly what [captureAnswer] saw: an earlier rule or none, an
  /// earlier choice or none, earlier handled marks or none. A payment split
  /// since keeps that mark.
  Future<void> restoreAnswer(AnswerState state) async {
    await _db.transaction(() async {
      final pattern = state._pattern;
      if (pattern != null) {
        final rule = state._rule;
        if (rule == null) {
          await rules_.removeRule(_db, pattern);
        } else {
          await _db
              .into(_db.categoryRules)
              .insert(rule, mode: InsertMode.insertOrReplace);
        }
      }
      final choice = state._choice;
      if (choice == null) {
        await _deleteCategoryDecision(state._txnId);
      } else {
        await _db
            .into(_db.userDecisions)
            .insert(choice, mode: InsertMode.insertOrReplace);
      }
      final looksRight = state._looksRight;
      if (looksRight == null) {
        await (_db.delete(_db.userDecisions)..where(
              (d) =>
                  d.txnId.equals(state._txnId) &
                  d.kind.equals(decisionLooksRight),
            ))
            .go();
      } else {
        await _db
            .into(_db.userDecisions)
            .insert(looksRight, mode: InsertMode.insertOrReplace);
      }
      for (final MapEntry(key: id, value: mark) in state._marks.entries) {
        await (_db.update(_db.paymentPrompts)..where(
              (p) =>
                  p.txnId.equals(id) &
                  p.handledHow.equals(HandledHow.split.name).not(),
            ))
            .write(
              PaymentPromptsCompanion(
                handledAt: Value(mark?.handledAt),
                handledHow: Value(mark?.handledHow),
              ),
            );
      }
    });
    await reclassify();
  }

  /// Records an expense the user typed in, and returns its ledger id.
  ///
  /// [label] is what the entry is called in the ledger (stored as its payee).
  /// [category] (or a pick with a subcategory) is kept as the user's own
  /// decision on this entry: a rule on the label would change every entry with
  /// that label. [bank] (default [manualBank]) and [accountLast4] put it on a
  /// bank account. Throws [ArgumentError] unless [amount] is positive.
  Future<int> addManualExpense({
    required Paise amount,
    required DateTime occurredAt,
    required String label,
    String category = rules_.defaultCategory,
    String? bank,
    String? accountLast4,
    String? note,
  }) async {
    _checkManualAmount(amount);
    final pick = subcategories_.readPick(category);
    final id = await _db.transaction(() async {
      final id = await _addManualRow(
        Direction.debit,
        amount,
        occurredAt,
        label,
        bank,
        accountLast4,
      );
      await _storeDecision(
        id,
        decisionCategory,
        pick.category,
        subcategory: pick.subcategory,
      );
      await _storeNote(id, note);
      return id;
    });
    await _classifySaved();
    return id;
  }

  /// Records money the user received and the app missed, and returns its
  /// ledger id. [category] is an income key, kept as the user's own decision
  /// on the entry. [bank] and [accountLast4] put it on a bank account, which
  /// closes a balance gap there. Throws [ArgumentError] unless [amount] is
  /// positive and [category] is an income category.
  Future<int> addManualIncome({
    required Paise amount,
    required DateTime occurredAt,
    required String label,
    String category = 'from_people',
    String? bank,
    String? accountLast4,
    String? note,
  }) async {
    _checkManualAmount(amount);
    final value = category.trim().toLowerCase();
    if (!incomeCategoryKeys.contains(value)) {
      throw ArgumentError.value(category, 'category', 'not an income category');
    }
    final id = await _db.transaction(() async {
      final id = await _addManualRow(
        Direction.credit,
        amount,
        occurredAt,
        label,
        bank,
        accountLast4,
      );
      await _storeDecision(id, decisionCategory, value);
      await _storeNote(id, note);
      return id;
    });
    await _classifySaved();
    return id;
  }

  /// The user's own words on a payment, kept with their decisions so
  /// they go when the payment does.
  Future<void> _storeNote(int txnId, String? note) async {
    final text = note?.trim() ?? '';
    if (text.isNotEmpty) await _storeDecision(txnId, decisionNote, text);
  }

  Future<void> _dropNote(int txnId) => (_db.delete(
    _db.userDecisions,
  )..where((d) => d.txnId.equals(txnId) & d.kind.equals(decisionNote))).go();

  /// Replaces the user's note on any payment; an empty [note] removes it. For
  /// a copy it is the kept payment's note. Throws [ArgumentError] for the cash
  /// part of a split and for an unknown id.
  Future<void> setNote(int txnId, String? note) async {
    await _db.transaction(() async {
      final id = rootOf(await sameCopies(_db), txnId);
      await _requireOwnRow(id);
      final row = await (_db.select(
        _db.transactions,
      )..where((t) => t.id.equals(id))).getSingleOrNull();
      if (row == null) {
        throw ArgumentError.value(txnId, 'txnId', 'not in the ledger');
      }
      await _dropNote(id);
      await _storeNote(id, note);
    });
    await _classifySaved();
  }

  /// Classifies after a hand-added entry or a link was committed. Never inside
  /// its transaction: a classify already going needs the database, and waiting
  /// for it there would block both for good. The change is saved whatever
  /// happens here, so a failure is not the caller's: it leaves the ledger dirty (see
  /// [_track]) and the next [classifyIfDirty] classifies it.
  Future<void> _classifySaved() async {
    try {
      await reclassify();
    } on Object {
      return;
    }
  }

  /// Renames a hand-added entry and replaces its note (an empty note removes
  /// it). The category stays the entry's own. Throws [ArgumentError] for an
  /// empty [label], and for anything but a hand-added entry: a row a message
  /// made, the cash part of a split, or an unknown id.
  Future<void> editManualEntry(
    int txnId, {
    required String label,
    String? note,
  }) async {
    final name = label.trim();
    if (name.isEmpty) throw ArgumentError.value(label, 'label', 'empty');
    await _db.transaction(() async {
      await _requireOwnRow(txnId);
      final events = await (_db.select(
        _db.txnEvents,
      )..where((e) => e.txnId.equals(txnId))).get();
      final renamed = events.isNotEmpty
          ? 0
          : await (_db.update(_db.transactions)
                  ..where((t) => t.id.equals(txnId)))
                .write(TransactionsCompanion(counterparty: Value(name)));
      if (renamed == 0) {
        throw ArgumentError.value(txnId, 'txnId', 'not a hand-added entry');
      }
      await _dropNote(txnId);
      await _storeNote(txnId, note);
    });
    // The name feeds the merchant match and a split's cash part.
    await _classifySaved();
  }

  /// Deletes a hand-added entry with everything keyed to it (#202): its
  /// classification, decisions, payment prompt and linked-group membership
  /// (a group it was in keeps its other members, and goes when fewer than two
  /// are left).
  /// Returns [DeleteEntryResult.notManual] for a row any message made (or an
  /// unknown id) and [DeleteEntryResult.hasSplit] for a row that carries a
  /// split or a settlement link; nothing is deleted in either case.
  Future<DeleteEntryResult> deleteManualEntry(int txnId) async {
    final result = await _db.transaction(() async {
      final events = await (_db.select(
        _db.txnEvents,
      )..where((e) => e.txnId.equals(txnId))).get();
      final row = await (_db.select(
        _db.transactions,
      )..where((t) => t.id.equals(txnId))).getSingleOrNull();
      // A copy has no events, yet is no entry of the user's own.
      if (row == null ||
          events.isNotEmpty ||
          await _hasDecision(txnId, decisionSamePayment)) {
        return DeleteEntryResult.notManual;
      }
      if (await _hasDecision(txnId, decisionSplitShare) ||
          await _hasDecision(txnId, decisionSettlementLink)) {
        return DeleteEntryResult.hasSplit;
      }
      final paid = (await cashParts(_db))[txnId];
      if (paid != null) await _dismissCashPart(paid);
      await leaveGroups(_db, txnId);
      await _db.deleteTransactions([txnId]);
      return DeleteEntryResult.deleted;
    });
    if (result == DeleteEntryResult.deleted) await reclassify();
    return result;
  }

  /// Remembers that the user deleted the cash entry of [txnId] at this share.
  Future<void> _dismissCashPart(int txnId) async {
    final share = (await decisionsByTxn(_db, [
      txnId,
    ]))[txnId]?[decisionSplitShare];
    await _storeDecision(
      txnId,
      decisionCashDismissed,
      '${parseSplitShare(share)?.share}',
    );
  }

  /// A cash entry takes its category, and whether it counts, from its payment;
  /// a copy is hidden behind its kept payment. Neither takes a decision.
  Future<void> _requireOwnRow(int txnId) async {
    if ((await cashParts(_db)).containsKey(txnId)) {
      throw ArgumentError.value(txnId, 'txnId', 'cash part of a split');
    }
    if (await _hasDecision(txnId, decisionSamePayment)) {
      throw ArgumentError.value(txnId, 'txnId', 'a copy of another payment');
    }
  }

  /// The payment a category given for [txnId] is for: the kept one for a copy,
  /// the split one for a cash entry.
  Future<int> _categoryOwner(int txnId) async {
    final id = rootOf(await sameCopies(_db), txnId);
    return (await cashParts(_db))[id] ?? id;
  }

  Banks get _linkBanks => banksOf(_parser);

  /// The user says [txnId] and [otherId] are one payment. One is kept (see the
  /// same payment design), the other leaves every list and total until
  /// [unlinkSamePayment]. Null, with nothing changed, when both carry a split,
  /// a settle-up or a clubbed group. Throws [ArgumentError] unless the two are
  /// different payments of one amount and direction, neither a copy nor a cash
  /// part.
  Future<({int keptId, int copyId})?> linkSamePayment(
    int txnId,
    int otherId,
  ) async {
    await _ensureClassified();
    final linked = await linkCopy(_db, txnId, otherId, banks: _linkBanks);
    if (linked != null) await _classifySaved();
    return linked;
  }

  /// Undoes [linkSamePayment] for [copyId]. Throws [ArgumentError] unless it
  /// is a copy.
  Future<void> unlinkSamePayment(int copyId) async {
    await unlinkCopy(_db, copyId, banks: _linkBanks);
    await _classifySaved();
  }

  /// Undoes every link under [keptId], all or none. Throws [ArgumentError]
  /// unless it has copies.
  Future<void> unlinkAllCopies(int keptId) async {
    await _db.transaction(() async {
      final copies = copiesUnder(await sameCopies(_db), keptId);
      if (copies.isEmpty) {
        throw ArgumentError.value(keptId, 'keptId', 'has no copies');
      }
      for (final copy in copies) {
        await unlinkCopy(_db, copy, banks: _linkBanks);
      }
    });
    await _classifySaved();
  }

  /// The payments [txnId] can be linked with: the same amount and direction
  /// within 7 days, nearest first. No copies and no cash parts.
  Future<List<LedgerEntry>> samePaymentCandidates(int txnId) async {
    await _ensureClassified();
    const window = Duration(days: 7);
    final row = await _db.transactionById(txnId);
    final cash = await cashParts(_db);
    Duration gap(TxnRow t) => t.occurredAt.difference(row.occurredAt).abs();
    final rows = [
      for (final r in await _db.classifiedTransactions(
        where: (t) =>
            t.amountPaise.equals(row.amountPaise) &
            t.direction.equals(row.direction) &
            t.occurredAt.isBetweenValues(
              row.occurredAt.subtract(window),
              row.occurredAt.add(window),
            ),
      ))
        if (r.$1.id != txnId && !cash.containsKey(r.$1.id)) r,
    ]..sort((a, b) => gap(a.$1).compareTo(gap(b.$1)));
    return _entriesOf(rows, original: true);
  }

  void _checkManualAmount(Paise amount) {
    if (amount.value <= 0) {
      throw ArgumentError.value(amount.value, 'amount', 'must be positive');
    }
  }

  Future<int> _addManualRow(
    Direction direction,
    Paise amount,
    DateTime occurredAt,
    String label,
    String? bank,
    String? accountLast4,
  ) async {
    final id = await _db
        .into(_db.transactions)
        .insert(
          TransactionsCompanion.insert(
            amountPaise: amount.value,
            direction: direction.name,
            ledgerClass: ledgerClassOf(direction).name,
            occurredAt: occurredAt.toUtc(),
            bank: bank ?? manualBank,
            accountLast4: Value(accountLast4),
            method: PaymentMethod.other.name,
            counterparty: Value(label.trim()),
          ),
        );
    // The user knows what they just typed: it counts as already told, so no
    // notification is posted for it (and none is there to cancel).
    final now = Value(DateTime.now().toUtc());
    await _db.savePrompt(
      id,
      PaymentPromptsCompanion(notifiedAt: now, clearedAt: now),
    );
    return id;
  }

  Future<MonthSummary> monthSummary(int year, int month) async {
    if (month < 1 || month > 12) {
      throw ArgumentError.value(month, 'month', 'must be 1..12');
    }
    final range = istMonthRangeUtc(year, month);
    await _ensureClassified();
    final rows = await _db.classifiedTransactions(
      where: (t) =>
          t.occurredAt.isBiggerOrEqualValue(range.fromUtc) &
          t.occurredAt.isSmallerThanValue(range.toUtc),
    );
    var spend = const Paise(0);
    var income = const Paise(0);
    var needsReview = 0;
    var unsure = 0;
    final decisions = await _db.select(_db.userDecisions).get();
    final excluded = {
      for (final d in decisions)
        if (d.kind == decisionExclude) d.txnId,
    };
    final confirmed = {
      for (final d in decisions)
        if (d.kind == decisionLooksRight) d.txnId,
    };
    for (final (txn, cls) in rows) {
      final amount = Paise(effectiveAmountOf(txn, cls));
      final ledgerClass = effectiveClassOf(txn, cls);
      final isExcluded = excluded.contains(txn.id);
      if (ledgerClass == LedgerClass.spend) spend += amount;
      if (ledgerClass == LedgerClass.income) income += amount;
      if (isShownNeedsReview(ledgerClass: ledgerClass, excluded: isExcluded)) {
        needsReview++;
      }
      if (isShownUnsure(
        unsure: cls?.unsure ?? false,
        looksRightConfirmed: confirmed.contains(txn.id),
        excluded: isExcluded,
        direction: Direction.values.byName(
          cls?.effectiveDirection ?? txn.direction,
        ),
        ledgerClass: ledgerClass,
        clubbedMember: cls?.groupRole == GroupRole.member.name,
      )) {
        unsure++;
      }
    }
    return MonthSummary(
      spend: spend,
      income: income,
      needsReview: needsReview,
      unsure: unsure,
      settled: await isSettled(),
    );
  }

  /// A monthly budget to offer: the median spend (as [monthSummary] counts it)
  /// of the complete IST months, up to [budgets_.suggestionMonths] before the
  /// month of [now], that have spend. Null when there is none. With a
  /// [category], only what was spent in it.
  Future<budgets_.BudgetSuggestion?> suggestedBudget({
    required DateTime now,
    String? category,
  }) async {
    final first =
        await (_db.select(_db.transactions)
              ..where((_) => _db.notACopy)
              ..orderBy([(t) => OrderingTerm.asc(t.occurredAt)])
              ..limit(1))
            .getSingleOrNull();
    if (first == null) return null;
    final ist = istWallClock(now);
    final spends = <Paise>[];
    for (var back = 1; back <= budgets_.suggestionMonths; back++) {
      final month = DateTime.utc(ist.year, ist.month - back);
      final start = istMonthRangeUtc(month.year, month.month).fromUtc;
      final startedBy = start.add(
        const Duration(days: budgets_.suggestionStartDays),
      );
      if (!first.occurredAt.toUtc().isBefore(startedBy)) break;
      final Paise spend;
      if (category == null) {
        spend = (await monthSummary(month.year, month.month)).spend;
      } else {
        final range = istMonthRangeUtc(month.year, month.month);
        final summary = await periodSummary(range.fromUtc, range.toUtc);
        spend = summary.byCategory[category] ?? const Paise(0);
      }
      if (spend.value > 0) spends.add(spend);
    }
    return budgets_.suggestBudget(spends);
  }

  Future<List<PeriodRow>> _periodRows(DateTime fromUtc, DateTime toUtc) async {
    await _ensureClassified();
    return _db.classifiedTransactions(
      where: (t) =>
          t.occurredAt.isBiggerOrEqualValue(fromUtc) &
          t.occurredAt.isSmallerThanValue(toUtc),
    );
  }

  /// Spend, income and splits for [fromUtc] (inclusive) to [toUtc]
  /// (exclusive), over effective classes only: transfers, card bills and
  /// excluded rows never count.
  Future<PeriodSummary> periodSummary(
    DateTime fromUtc,
    DateTime toUtc, {
    InsightFilters? filters,
  }) async => summarizePeriod(
    await _periodRows(fromUtc, toUtc),
    fromUtc,
    toUtc,
    excluded: await _excludedIds(),
    settled: await isSettled(),
    resolver: await rules_.loadResolver(_db),
    filters: filters,
  );

  Future<Comparison> compare(
    ({DateTime fromUtc, DateTime toUtc}) a,
    ({DateTime fromUtc, DateTime toUtc}) b, {
    InsightFilters? filters,
  }) async => compareSummaries(
    await periodSummary(a.fromUtc, a.toUtc, filters: filters),
    await periodSummary(b.fromUtc, b.toUtc, filters: filters),
  );

  Future<List<TopSpend>> topSpends(
    DateTime fromUtc,
    DateTime toUtc, {
    int limit = 5,
  }) async => summarizeTopSpends(
    await _periodRows(fromUtc, toUtc),
    excluded: await _excludedIds(),
    scans: await _matchedScans(),
    cashPartIds: (await cashParts(_db)).keys.toSet(),
    resolver: await rules_.loadResolver(_db),
    merchantName: (id) => _merchants.byId(id)?.name,
    merchantColor: (id) => _merchants.byId(id)?.color,
    limit: limit,
  );

  /// Spend by IST weekday (Mon..Sun) and two-hour band from 06:00.
  Future<List<List<Paise>>> spendHeatmap(
    DateTime fromUtc,
    DateTime toUtc,
  ) async => summarizeHeatmap(
    await _periodRows(fromUtc, toUtc),
    excluded: await _excludedIds(),
  );

  /// Spend per IST day from [fromUtc] to [toUtc] (exclusive), keyed by the
  /// day's IST midnight as a UTC instant. Days with no spend are absent.
  Future<Map<DateTime, Paise>> dailySpend(
    DateTime fromUtc,
    DateTime toUtc,
  ) async => summarizeDailySpend(
    await _periodRows(fromUtc, toUtc),
    excluded: await _excludedIds(),
  );

  Future<Set<int>> _excludedIds() async => {
    for (final d in await (_db.select(
      _db.userDecisions,
    )..where((d) => d.kind.equals(decisionExclude))).get())
      d.txnId,
  };

  /// Gives the engine the user's own name, which switches on the own-name
  /// transfer rule (it needs two name parts). Kept in memory only.
  Future<void> setUserName(String? name) async {
    final trimmed = name?.trim();
    final next = trimmed == null || trimmed.isEmpty ? null : trimmed;
    if (next == _userName) return;
    _userName = next;
    await reclassify();
  }

  /// Marks a payment as a self-transfer, or undoes a detected one. The
  /// decision survives later imports and rescans.
  Future<void> setTransfer(int txnId, {required bool isTransfer}) async {
    await _requireOwnRow(txnId);
    await _decide(txnId, decisionTransfer, isTransfer.toString());
  }

  /// The user's category for one payment, or a pick with a subcategory
  /// (`transport/auto`); it beats every rule. A today payment is also marked
  /// handled, in the same transaction. Throws [ArgumentError] for an empty
  /// part, a subcategory of income, or a key of the wrong direction: a credit
  /// takes only income categories, a debit only the others. A payee rule
  /// ([upsertRule]) has no direction; the classifier ignores its key on a
  /// payment of the other direction.
  Future<void> setCategory(int txnId, String category) async {
    final pick = subcategories_.readPick(category);
    final value = pick.category;
    // Sorting a cash entry sorts the split payment it belongs to.
    txnId = await _categoryOwner(txnId);
    final row = await (_db.select(
      _db.transactions,
    )..where((t) => t.id.equals(txnId))).getSingleOrNull();
    final cls = await (_db.select(
      _db.txnClassification,
    )..where((c) => c.txnId.equals(txnId))).getSingleOrNull();
    // The anchor of a clubbed group counts as its net's direction.
    final direction = cls?.effectiveDirection ?? row?.direction;
    // A credit takes only income categories, a debit only the others.
    if (direction == Direction.credit.name &&
            !incomeCategoryKeys.contains(value) ||
        direction == Direction.debit.name &&
            incomeCategoryKeys.contains(value)) {
      throw ArgumentError.value(category, 'category', 'wrong direction');
    }
    await _db.transaction(() async {
      await _storeDecision(
        txnId,
        decisionCategory,
        value,
        subcategory: pick.subcategory,
      );
      await markHandled(txnId, HandledHow.sorted);
    });
    await reclassify();
  }

  /// Undoes [setCategory]: removes the user's category for this payment (other
  /// decisions stay) and its handled mark, and reclassifies, so the payment is
  /// sorted by its source again or by none.
  Future<void> clearCategory(int txnId) async {
    txnId = await _categoryOwner(txnId);
    await _db.transaction(() async {
      await _deleteCategoryDecision(txnId);
      // Only a mark that sorting made: Undo must not bring back a payment the
      // user split or confirmed.
      await _clearHandledSorted(txnId);
    });
    await reclassify();
  }

  /// The user checked a guessed row and it is right. A guess from a sender
  /// the bank list does not know then counts as spend or income, as it read.
  Future<void> confirmLooksRight(int txnId) =>
      _decide(txnId, decisionLooksRight, 'true');

  /// The user says this is not a payment (a bill reminder, a balance note): it
  /// stays in review, out of every total, and leaves the unsure list. With
  /// [excluded] false the decision is removed. It survives later imports and
  /// rescans.
  Future<void> setExcluded(int txnId, {required bool excluded}) async {
    await _requireOwnRow(txnId);
    if (excluded) return _decide(txnId, decisionExclude, 'true');
    await (_db.delete(
          _db.userDecisions,
        )..where((d) => d.txnId.equals(txnId) & d.kind.equals(decisionExclude)))
        .go();
    await reclassify();
  }

  /// Records that this payment is split and only [myShare] of the split is
  /// the user's: spend, budgets and Insights count [myShare], plus any part
  /// of the payment that was not split. [splitAmount] is the amount that was
  /// split; leave it out when the whole payment was split. One per payment; a
  /// new call replaces the old. When the payment is only a part of a bigger
  /// split, [myShare] can be above it: the payment then counts in full, never
  /// more. Throws [ArgumentError] unless 0 <= [myShare] <= [splitAmount] (the
  /// payment's amount when left out; a 0 share keeps the payment listed), or
  /// when the payment is in a clubbed group.
  Future<void> setSplitShare(
    int txnId, {
    required String splitId,
    required Paise myShare,
    Paise? splitAmount,
  }) async {
    final row = await (_db.select(
      _db.transactions,
    )..where((t) => t.id.equals(txnId))).getSingleOrNull();
    if (row == null) throw ArgumentError.value(txnId, 'txnId', 'unknown');
    await _requireOwnRow(txnId);
    if (row.direction != Direction.debit.name) {
      throw ArgumentError.value(txnId, 'txnId', 'not a debit');
    }
    if (myShare.value < 0 ||
        splitAmount == null && myShare.value > row.amountPaise) {
      throw ArgumentError.value(myShare.value, 'myShare', 'out of range');
    }
    if (splitAmount != null && splitAmount.value < myShare.value) {
      throw ArgumentError.value(
        splitAmount.value,
        'splitAmount',
        'below share',
      );
    }
    if (await _hasDecision(txnId, decisionSettlementLink)) {
      throw ArgumentError.value(txnId, 'txnId', 'already settled up');
    }
    await _requireNotClubbed(txnId);
    final head = splitAmount == null
        ? '${myShare.value}'
        : '${myShare.value}/${splitAmount.value}';
    await _decide(txnId, decisionSplitShare, '$head:$splitId');
  }

  /// Undoes [setSplitShare]: the full payment counts again.
  Future<void> clearSplitShare(int txnId) async {
    await (_db.delete(_db.userDecisions)..where(
          (d) => d.txnId.equals(txnId) & d.kind.equals(decisionSplitShare),
        ))
        .go();
    await reclassify();
  }

  /// The payment behind [splitId], or null when none carries it.
  Future<int?> txnForSplit(String splitId) async {
    final rows = await (_db.select(
      _db.userDecisions,
    )..where((d) => d.kind.equals(decisionSplitShare))).get();
    for (final d in rows) {
      if (parseSplitShare(d.value)?.splitId == splitId) return d.txnId;
    }
    return null;
  }

  /// The splits behind the [limit] latest payments that carry a share, the
  /// latest first: what to read again for changes other people made.
  Future<List<String>> linkedSplitIds({required int limit}) async {
    final rows =
        await (_db.select(_db.userDecisions)
              ..where((d) => d.kind.equals(decisionSplitShare))
              ..orderBy([(d) => OrderingTerm.desc(d.txnId)]))
            .get();
    final ids = [for (final d in rows) ?parseSplitShare(d.value)?.splitId];
    return ids.take(limit).toList();
  }

  /// A payment inside a clubbed group is only part of the group's net, so it
  /// cannot be split or settled on its own.
  Future<void> _requireNotClubbed(int txnId) async {
    final rows = await _db.classifiedTransactions(
      where: (t) => t.id.equals(txnId),
    );
    if (rows.isNotEmpty && rows.first.$2?.groupRole != null) {
      throw ArgumentError.value(txnId, 'txnId', 'in a clubbed group');
    }
  }

  Future<bool> _hasDecision(int txnId, String kind) async =>
      await (_db.select(_db.userDecisions)
            ..where((d) => d.txnId.equals(txnId) & d.kind.equals(kind)))
          .getSingleOrNull() !=
      null;

  /// Records that [settled] of this payment is a settle-up with [settlementId]
  /// (#187). For a credit that part stops counting as income; a debit stays
  /// spend. A new call replaces every link of the payment; use
  /// [setSettlementLinks] for several payments or settle-ups. Throws
  /// [ArgumentError] unless 0 < [settled] <= the payment's amount, or when the
  /// payment is already split or in a clubbed group.
  Future<void> setSettlementLink(
    int txnId, {
    required String settlementId,
    required Paise settled,
  }) async {
    _checkSettlementId(settlementId);
    await _db.transaction(() async {
      final row = await _linkablePayment(txnId);
      if (settled.value <= 0 || settled.value > row.amountPaise) {
        throw ArgumentError.value(settled.value, 'settled', 'out of range');
      }
      await _storeLinks(txnId, [
        (settled: settled.value, settlementId: settlementId),
      ]);
    });
    await reclassify();
  }

  /// Makes [parts] (payment id to the part of it used) the payments of
  /// [settlementId], in one transaction: its earlier parts are dropped, other
  /// settle-ups' parts stay. Nothing changes and [ArgumentError] is thrown
  /// when a part is 0 or less or above [settlementLeft], or a payment is
  /// unknown, split, a cash part or in a clubbed group.
  Future<void> setSettlementLinks(
    String settlementId,
    Map<int, Paise> parts,
  ) async {
    _checkSettlementId(settlementId);
    await _db.transaction(() async {
      await _removeLinks(settlementId);
      for (final MapEntry(key: txnId, value: part) in parts.entries) {
        final row = await _linkablePayment(txnId);
        final others = await _linksOf(txnId);
        if (part.value <= 0 ||
            part.value > row.amountPaise - settledTotal(others)) {
          throw ArgumentError.value(part.value, 'part', 'out of range');
        }
        await _storeLinks(txnId, [
          ...others,
          (settled: part.value, settlementId: settlementId),
        ]);
      }
    });
    await reclassify();
  }

  /// The payments of [settlementId] on this phone, oldest first, each with the
  /// part of it used.
  Future<List<({LedgerEntry payment, Paise part})>> paymentsForSettlement(
    String settlementId,
  ) async {
    await _ensureClassified();
    final ids = await _txnIdsOfSettlement(settlementId);
    final rows = await _db.classifiedTransactions(where: (t) => t.id.isIn(ids));
    rows.sort((a, b) => a.$1.occurredAt.compareTo(b.$1.occurredAt));
    return [
      for (final e in await _entriesOf(rows))
        (payment: e, part: e.settlementLinks[settlementId]!),
    ];
  }

  /// How much of payment [txnId] can still go to a settle-up, not counting the
  /// part [except] already uses (for editing it). Zero for a payment that
  /// cannot be linked.
  Future<Paise> settlementLeft(int txnId, {String? except}) async {
    final TxnRow row;
    try {
      row = await _linkablePayment(txnId);
    } on ArgumentError {
      return const Paise(0);
    }
    final used = settledTotal([
      for (final l in await _linksOf(txnId))
        if (l.settlementId != except) l,
    ]);
    return Paise(max(0, row.amountPaise - used));
  }

  /// Removes [settlementId]'s parts; other settle-ups keep theirs.
  Future<void> clearSettlementLinks(String settlementId) async {
    await _db.transaction(() => _removeLinks(settlementId));
    await reclassify();
  }

  /// Undoes every link of one payment: it counts in full again.
  Future<void> clearSettlementLink(int txnId) async {
    await _storeLinks(txnId, const []);
    await reclassify();
  }

  /// A payment linked to [settlementId], or null when none is.
  Future<int?> txnForSettlement(String settlementId) async =>
      (await _txnIdsOfSettlement(settlementId)).firstOrNull;

  void _checkSettlementId(String id) {
    if (id.isEmpty || id.contains(',')) {
      throw ArgumentError.value(id, 'settlementId', 'not an id');
    }
  }

  /// The row of [txnId] when a settle-up may use it.
  Future<TxnRow> _linkablePayment(int txnId) async {
    final row = await (_db.select(
      _db.transactions,
    )..where((t) => t.id.equals(txnId))).getSingleOrNull();
    if (row == null) throw ArgumentError.value(txnId, 'txnId', 'unknown');
    await _requireOwnRow(txnId);
    if (await _hasDecision(txnId, decisionSplitShare)) {
      throw ArgumentError.value(txnId, 'txnId', 'already split');
    }
    await _requireNotClubbed(txnId);
    return row;
  }

  Future<List<({int settled, String settlementId})>> _linksOf(
    int txnId,
  ) async => parseSettlementLinks(
    (await decisionsByTxn(_db, [txnId]))[txnId]?[decisionSettlementLink],
  );

  Future<List<int>> _txnIdsOfSettlement(String settlementId) async {
    final rows = await (_db.select(
      _db.userDecisions,
    )..where((d) => d.kind.equals(decisionSettlementLink))).get();
    return [
      for (final d in rows)
        if (parseSettlementLinks(
          d.value,
        ).any((l) => l.settlementId == settlementId))
          d.txnId,
    ];
  }

  Future<void> _removeLinks(String settlementId) async {
    for (final txnId in await _txnIdsOfSettlement(settlementId)) {
      await _storeLinks(txnId, [
        for (final l in await _linksOf(txnId))
          if (l.settlementId != settlementId) l,
      ]);
    }
  }

  Future<void> _storeLinks(
    int txnId,
    List<({int settled, String settlementId})> links,
  ) async {
    if (links.isEmpty) {
      await (_db.delete(_db.userDecisions)..where(
            (d) =>
                d.txnId.equals(txnId) & d.kind.equals(decisionSettlementLink),
          ))
          .go();
    } else {
      await _storeDecision(
        txnId,
        decisionSettlementLink,
        settlementLinksValue(links),
      );
    }
  }

  Future<void> _decide(int txnId, String kind, String value) async {
    await _storeDecision(txnId, kind, value);
    await reclassify();
  }

  Future<void> _storeDecision(
    int txnId,
    String kind,
    String value, {
    String? subcategory,
  }) => _db
      .into(_db.userDecisions)
      .insert(
        UserDecisionsCompanion.insert(
          txnId: txnId,
          kind: kind,
          value: value,
          subcategory: Value(subcategory),
          decidedAt: DateTime.now().toUtc(),
        ),
        mode: InsertMode.insertOrReplace,
      );

  /// Suggested, confirmed, turned-off and insight patterns, never dismissed
  /// ones. Emits again whenever a pattern changes.
  Stream<List<PatternCandidate>> watchPatterns() =>
      (_db.select(_db.patternCandidates)
            ..where((p) => p.status.equals(PatternStatus.dismissed.name).not()))
          .watch()
          .map((rows) => [for (final p in rows) _candidateOf(p)]);

  /// Applies the pattern to every matching payment. [category] is required
  /// when the candidate has none; it also overrides the suggested one. Of a
  /// pick (`transport/auto`) only the main category is kept.
  Future<void> confirmPattern(String id, {String? category}) =>
      _answerPattern(id, PatternStatus.confirmed, category: category);

  /// Hides the pattern for 60 days or until its evidence doubles.
  Future<void> dismissPattern(String id) =>
      _answerPattern(id, PatternStatus.dismissed);

  /// Stops applying a confirmed pattern and keeps it listed.
  Future<void> turnOffPattern(String id) =>
      _answerPattern(id, PatternStatus.off);

  Future<void> _answerPattern(
    String id,
    PatternStatus status, {
    String? category,
  }) async {
    await setPatternStatus(
      _db,
      id,
      status,
      // Patterns have no subcategory, so a pick keeps its main category.
      category: category == null
          ? null
          : subcategories_.readPick(category).category,
      nowUtc: DateTime.now().toUtc(),
    );
    await reclassify();
  }

  /// Remembers a QR the user scanned just before paying, so the payment's SMS
  /// can take the payee's name, UPI ID and category from it. Stored on the
  /// phone only. Only stores the scan, so the hand-off to the UPI app stays
  /// fast; the next import or [reclassify] matches it.
  Future<void> recordScan(UpiQr qr) async {
    await _db
        .into(_db.scanIntents)
        .insert(
          ScanIntentsCompanion.insert(
            pa: qr.payeeAddress,
            pn: Value(qr.payeeName),
            mc: Value(qr.mcc),
            amountPaise: Value(qr.amount?.value),
            scannedAt: DateTime.now().toUtc(),
          ),
        );
  }

  /// Re-derives every class, category and pattern candidate, whatever
  /// changed: for a user decision, a rule, a category or name change, a
  /// bundle update and the hard refresh. Asks while a classify is running run
  /// once more after it, all together (see [classifyIfDirty]).
  Future<void> reclassify() {
    final running = _classifying;
    if (running == null) return _startClassify();
    return _classifyNext ??= running
        .then<void>((_) {}, onError: (Object _) {})
        .then((_) {
          _classifyNext = null;
          return _startClassify();
        });
  }

  /// Classifies, only if a transaction or event row was inserted, updated or
  /// deleted since the last classify started; else does nothing and writes
  /// nothing. When a classify is running, waits for it (and for the one
  /// queued behind it), so the ledger is classified when this returns. The
  /// app calls it once per open after every source ended.
  ///
  /// Two tiers (#134). When only new or updated transactions changed, the
  /// fast tier classifies just those (see [classifyNew]) and the full classify
  /// follows [fullClassifyDelay] after the last fast tier, so a burst of new
  /// messages costs one full pass. Any other change runs the full classify
  /// now.
  Future<void> classifyIfDirty() {
    if (!_dirty) return _classifyNext ?? _classifying ?? Future<void>.value();
    if (_needsFull || _newTxnIds.isEmpty || _singleTier) return reclassify();
    return _classifyFast();
  }

  bool _closed = false;

  /// Runs the full classify that is waiting for its delay now, or that a
  /// process which ended first still owed, and waits for every classify going.
  Future<void> flushClassify() async {
    if (_fullTimer == null && !await _db.fullClassifyPending()) {
      return _classifyNext ?? _classifying ?? Future<void>.value();
    }
    return reclassify();
  }

  /// How many times the full classifier has run on this engine.
  @visibleForTesting
  int classifyRuns = 0;

  /// How many times the fast tier has run on this engine.
  @visibleForTesting
  int fastClassifyRuns = 0;

  Future<void> _startClassify() {
    _dirty = false;
    _needsFull = false;
    _newTxnIds.clear();
    _fullTimer?.cancel();
    _fullTimer = null;
    classifyRuns++;
    final fastRuns = fastClassifyRuns;
    return _track(
      classifyAll(
        _db,
        merchants: _merchants,
        words: _shopWords,
        templates: _templates,
        userName: _userName,
        nowUtc: DateTime.now().toUtc(),
      ).then((_) async {
        // A quick classify begun meanwhile may have added rows this one
        // never saw: they are still owed a full one.
        if (fastRuns == fastClassifyRuns) await _db.clearFullClassifyPending();
      }),
    );
  }

  Future<void> _classifyFast() {
    final ids = _newTxnIds.toList();
    _newTxnIds.clear();
    _dirty = false;
    fastClassifyRuns++;
    return _track(
      _db.markFullClassifyPending().then(
        (_) => classifyNew(
          _db,
          ids,
          merchants: _merchants,
          words: _shopWords,
          templates: _templates,
          userName: _userName,
          nowUtc: DateTime.now().toUtc(),
        ),
      ),
    ).then((done) {
      if (!done) return reclassify();
      // Closed while the fast tier ran: arm no timer on a closed database.
      if (_closed) return null;
      _fullTimer?.cancel();
      _fullTimer = Timer(_fullClassifyDelay, () {
        _fullTimer = null;
        // A failed full classify leaves the ledger dirty: the next
        // classifyIfDirty runs it again.
        reclassify().ignore();
      });
      return null;
    });
  }

  /// Holds [run] as the classify going. A failed run leaves the ledger dirty
  /// with no fast-tier ids, so the next [classifyIfDirty] runs the full one.
  Future<T> _track<T>(Future<T> run) {
    _classifying = run;
    return run.then(
      (value) {
        if (identical(_classifying, run)) _classifying = null;
        return value;
      },
      onError: (Object error, StackTrace stack) {
        _dirty = true;
        if (identical(_classifying, run)) _classifying = null;
        Error.throwWithStackTrace(error, stack);
      },
    );
  }

  /// Deletes every row of every table: the ledger, the budgets and the rules.
  /// Used once the account is deleted on the server.
  Future<void> wipe() async {
    await _db.transaction(() async {
      for (final table in _db.allTables) {
        await _db.delete(table).go();
      }
    });
    _shared = null;
  }

  Future<void> close() async {
    _closed = true;
    _shared = null;
    _fullTimer?.cancel();
    _fullTimer = null;
    await _runChanges.close();
    await _db.close();
  }
}

LedgerEntry _entryOf(
  TxnRow row,
  ClassRow? cls,
  rules_.RuleResolver resolver,
  MerchantDirectory merchants, {
  required bool looksRight,
  required bool excluded,
  ({int share, String splitId, int? splitAmount})? split,
  List<({int settled, String settlementId})> settles = const [],
  ScanRow? scan,
  TxnRow? linked,
  Set<Channel>? channels,
  String? note,
  int? cashPartOf,
  List<int> copyIds = const [],
  List<int> directCopyIds = const [],
  bool original = false,
}) {
  final rule = resolver.ruleOf(
    upiId: row.upiId,
    counterparty: row.counterparty,
  );
  final merchantId = cls?.merchantId;
  final merchant = merchantId == null ? null : merchants.byId(merchantId);
  final payee = payeeOf(row, scan);
  final visibleSplit = row.direction == Direction.debit.name ? split : null;
  return LedgerEntry(
    id: row.id,
    amount: Paise(original ? row.amountPaise : effectiveAmountOf(row, cls)),
    direction: Direction.values.byName(
      (original ? null : cls?.effectiveDirection) ?? row.direction,
    ),
    ledgerClass: effectiveClassOf(row, cls),
    // Drift reads DateTime columns back in local time.
    occurredAt: row.occurredAt.toUtc(),
    bank: row.bank,
    accountLast4: row.accountLast4,
    note: note,
    counterparty: payee.counterparty,
    upiId: payee.upiId,
    method: PaymentMethod.values.byName(row.method),
    category: resolver.categoryOfRow(row, cls),
    subcategory: cls == null ? rule?.subcategory : cls.subcategory,
    categorySource: cls == null
        ? (rule == null ? CategorySource.none : CategorySource.userRule)
        : CategorySource.values.byName(cls.categorySource),
    merchantName: merchant?.name,
    merchantId: merchant?.id,
    merchantColor: merchant?.color,
    patternId: cls?.patternId,
    transfer: cls?.transferKind == null
        ? null
        : TransferKind.values.byName(cls!.transferKind!),
    transferPeer: linked == null
        ? null
        : TransferPeer(bank: linked.bank, last4: linked.accountLast4),
    unsure: cls?.unsure ?? false,
    looksRightConfirmed: looksRight,
    excluded: excluded,
    // The share of the split, which can be above this payment. Without the
    // split's amount the payment was the split, so a corrected amount caps it.
    myShare: visibleSplit == null
        ? null
        : Paise(
            visibleSplit.splitAmount == null
                ? min(visibleSplit.share, row.amountPaise)
                : visibleSplit.share,
          ),
    splitId: visibleSplit?.splitId,
    settledPaise: settles.isEmpty
        ? null
        : Paise(min(settledTotal(settles), row.amountPaise)),
    settlementId: settles.firstOrNull?.settlementId,
    settlementLinks: _cappedParts(settles, row.amountPaise),
    cashPartOf: cashPartOf,
    copyIds: copyIds,
    directCopyIds: directCopyIds,
    paidAmount: Paise(row.amountPaise),
    channels: channels ?? const {},
    groupId: cls?.groupId,
    groupStatus: cls?.groupId == null
        ? null
        : cls!.groupRole == null
        ? GroupStatus.suggested
        : GroupStatus.clubbed,
    groupRole: cls?.groupRole == null
        ? null
        : GroupRole.values.byName(cls!.groupRole!),
  );
}

/// The part of a payment of [amount] paise in each settle-up. A corrected
/// amount can be below what was linked: the parts are filled in the order they
/// were stored, so together they never pass the payment.
Map<String, Paise> _cappedParts(
  List<({int settled, String settlementId})> settles,
  int amount,
) {
  var left = amount;
  return {
    for (final l in settles)
      l.settlementId: () {
        final part = min(l.settled, left);
        left -= part;
        return Paise(part);
      }(),
  };
}

PatternCandidate _candidateOf(PatternRow row) {
  final stored = jsonDecode(row.factsJson) as Map<String, Object?>;
  return PatternCandidate(
    id: row.id,
    kind: PatternKind.values.byName(row.kind),
    rule: row.ruleJson == null
        ? null
        : PatternRule.fromJson(
            jsonDecode(row.ruleJson!) as Map<String, Object?>,
          ),
    category: row.category,
    status: PatternStatus.values.byName(row.status),
    evidence: row.evidence,
    facts: {
      for (final e in stored.entries)
        if (e.value is int) e.key: e.value! as int,
    },
    txnIds: [...?(stored[patternTxnIdsKey] as List<Object?>?)?.cast<int>()],
  );
}
