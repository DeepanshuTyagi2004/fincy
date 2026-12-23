/// Behaviour pattern detectors (#87). Pure: no store, pipeline or drift.
///
/// Every detector learns its windows, bands and payee sets from the user's own
/// ledger. The numbers in [PatternPolicy] are only minimum-evidence floors.
library;

enum PatternKind {
  rides,
  regularPayee,
  recurring,
  foodDelivery,
  quickCommerce,
  dayParts,
}

/// The key under which a stored candidate keeps [PatternCandidate.txnIds]
/// inside its facts JSON.
const patternTxnIdsKey = 'txnIds';

enum PatternStatus { suggested, confirmed, dismissed, off, insight }

enum PayeeScope { newPayees, onePayee }

const _istShift = Duration(hours: 5, minutes: 30);
const _lookbackDays = 183;
const _defaultNewPayeeMaxSeen = 2;
const _weekdays = {1, 2, 3, 4, 5, 6, 7};
const _bandStepPaise = 5000;

/// Merchant ids (from the bundled directory) of food-delivery apps.
const _foodDeliveryIds = {
  'swiggy',
  'zomato',
  'eatsure',
  'magicpin',
  'faasos',
  'freshmenu',
  'boxeight',
};

/// Merchant ids of quick-commerce and grocery-delivery apps.
const _quickCommerceIds = {
  'blinkit',
  'zepto',
  'instamart',
  'bigbasket',
  'bbdaily',
  'jiomart',
};

/// When a user's payment is matched: which days, hours, amounts and payees.
final class PatternRule {
  const PatternRule({
    required this.weekdays,
    required this.startHour,
    required this.endHour,
    required this.minPaise,
    required this.maxPaise,
    required this.scope,
    this.payeeKey,
    this.payeeName,
  });

  factory PatternRule.fromJson(Map<String, Object?> json) => PatternRule(
    weekdays: {for (final d in json['weekdays']! as List<Object?>) d! as int},
    startHour: json['startHour']! as int,
    endHour: json['endHour']! as int,
    minPaise: json['minPaise']! as int,
    maxPaise: json['maxPaise']! as int,
    scope: PayeeScope.values.byName(json['scope']! as String),
    payeeKey: json['payeeKey'] as String?,
    payeeName: json['payeeName'] as String?,
  );

  /// DateTime.weekday values: 1 = Monday ... 7 = Sunday.
  final Set<int> weekdays;

  /// Hours are IST wall-clock; the range is [startHour, endHour).
  final int startHour;
  final int endHour;
  final int minPaise;
  final int maxPaise;
  final PayeeScope scope;
  final String? payeeKey;

  /// The payee as the bank wrote it, to show; [payeeKey] is its lower-cased
  /// matching form. Not part of the pattern's identity.
  final String? payeeName;

  /// This rule, widened so it also covers everything [old] covered.
  PatternRule including(PatternRule old) => PatternRule(
    weekdays: {...weekdays, ...old.weekdays},
    startHour: _min(startHour, old.startHour),
    endHour: _max(endHour, old.endHour),
    minPaise: _min(minPaise, old.minPaise),
    maxPaise: _max(maxPaise, old.maxPaise),
    scope: scope,
    payeeKey: payeeKey,
    payeeName: payeeName,
  );

  Map<String, Object?> toJson() => {
    'weekdays': (weekdays.toList()..sort()),
    'startHour': startHour,
    'endHour': endHour,
    'minPaise': minPaise,
    'maxPaise': maxPaise,
    'scope': scope.name,
    'payeeKey': payeeKey,
    'payeeName': payeeName,
  };
}

/// One debit as the detectors see it. The caller passes debits only.
final class PatternTxn {
  const PatternTxn({
    required this.id,
    required this.paise,
    required this.atIst,
    required this.p2p,
    this.payeeKey,
    this.payeeName,
    this.merchantId,
    this.merchantCategory,
  });

  final int id;
  final int paise;

  /// IST wall time. Treated as IST as it is; never shifted again.
  final DateTime atIst;

  /// No merchant match and not a transfer.
  final bool p2p;
  final String? payeeKey;

  /// The payee as the bank wrote it (the name, else the UPI id).
  final String? payeeName;
  final String? merchantId;
  final String? merchantCategory;
}

final class PatternCandidate {
  const PatternCandidate({
    required this.id,
    required this.kind,
    required this.rule,
    required this.category,
    required this.status,
    required this.evidence,
    required this.facts,
    this.txnIds = const [],
  });

  final String id;
  final PatternKind kind;
  final PatternRule? rule;
  final String? category;
  final PatternStatus status;
  final int evidence;

  /// Keys: count, minPaise, maxPaise, medianPaise, startHour, endHour,
  /// perWeekX10, peakHour (and the day-part shares for dayParts).
  final Map<String, int> facts;

  /// The payments the detector counted for this candidate, so a card opens
  /// exactly the payments its figures describe (#130). Empty for a candidate
  /// loaded from a row written before ids were stored; the next classify
  /// fills it.
  final List<int> txnIds;
}

/// Minimum-evidence floors in one place.
final class PatternPolicy {
  const PatternPolicy({
    this.minCount = 8,
    this.minWeeks = 3,
    this.windowHours = 3,
    this.newPayeeMaxSeen = _defaultNewPayeeMaxSeen,
    this.regularMinCount = 8,
    this.foodMaxPaise = 20000,
    this.rentMinPaise = 300000,
    this.maxBandRatio = 3,
    this.minConcentration = 1.5,
  });

  final int minCount;
  final int minWeeks;
  final int windowHours;
  final int newPayeeMaxSeen;
  final int regularMinCount;
  final int foodMaxPaise;
  final int rentMinPaise;

  /// A ride amount band never spans more than this ratio (max <= ratio * min).
  final int maxBandRatio;

  /// A ride window must hold this many times the payments an evenly spread
  /// day would put in it.
  final double minConcentration;
}

/// Stable id: it only changes when the rule moves to another 50-rupee band
/// step, another start hour or another weekday set.
String patternId(PatternKind kind, PatternRule? rule) {
  if (rule == null) return '${kind.name}::::';
  final days = (rule.weekdays.toList()..sort()).join();
  final band =
      '${rule.minPaise ~/ _bandStepPaise}-${rule.maxPaise ~/ _bandStepPaise}';
  return '${kind.name}:$days:${rule.startHour}:$band:${rule.payeeKey ?? ''}';
}

/// True when [t] is covered by a stored rule of [kind]. [payeeCounts] is the
/// number of payments per payee key up to and including [t], for the new-payee
/// scope: "new" is judged when a payment was made, so paying someone again
/// later never takes their earlier payments out.
///
/// Every rule kind needs a P2P payment: a merchant's category comes from the
/// merchant, never from a pattern. Insight kinds have no rule and never match.
bool matchesRule(
  PatternKind kind,
  PatternRule rule,
  PatternTxn t,
  Map<String, int> payeeCounts, {
  int newPayeeMaxSeen = _defaultNewPayeeMaxSeen,
}) {
  if (kind != PatternKind.recurring &&
      kind != PatternKind.rides &&
      kind != PatternKind.regularPayee) {
    return false;
  }
  if (!t.p2p || !rule.weekdays.contains(t.atIst.weekday)) return false;
  if (t.atIst.hour < rule.startHour || t.atIst.hour >= rule.endHour) {
    return false;
  }
  if (t.paise < rule.minPaise || t.paise > rule.maxPaise) return false;
  return switch (rule.scope) {
    PayeeScope.onePayee => t.payeeKey == rule.payeeKey,
    PayeeScope.newPayees => _isNewPayee(t, payeeCounts, newPayeeMaxSeen),
  };
}

/// The payments of [txns] the detectors look at: the last six months.
List<PatternTxn> recentTxns(List<PatternTxn> txns, DateTime nowUtc) {
  final cutoff = nowUtc
      .toUtc()
      .add(_istShift)
      .subtract(const Duration(days: _lookbackDays));
  return [
    for (final t in txns)
      if (!_wall(t.atIst).isBefore(cutoff)) t,
  ];
}

/// The figures of a pattern that is about [payments]: how many there are and
/// what they cost. With none there is no amount to give, only the count.
Map<String, int> paymentFacts(List<PatternTxn> payments) {
  final amounts = _sortedPaise(payments);
  return {
    'count': amounts.length,
    if (amounts.isNotEmpty) ...{
      'minPaise': amounts.first,
      'maxPaise': amounts.last,
      'medianPaise': _median(amounts),
    },
  };
}

/// Runs every detector over the debits of the last six months.
List<PatternCandidate> detectPatterns(
  List<PatternTxn> txns, {
  required DateTime nowUtc,
  PatternPolicy policy = const PatternPolicy(),
}) {
  final recent = recentTxns(txns, nowUtc);
  final p2p = [
    for (final t in recent)
      if (t.p2p) t,
  ];
  // The payments made while their payee was still new, as [matchesRule] says.
  final seen = <String, int>{};
  final whileNew = <int>{};
  for (final t in [...txns]..sort((a, b) => a.atIst.compareTo(b.atIst))) {
    final key = t.payeeKey;
    if (key != null) seen[key] = (seen[key] ?? 0) + 1;
    if (_isNewPayee(t, seen, policy.newPayeeMaxSeen)) whileNew.add(t.id);
  }
  final regular = _regularPayees(p2p, policy);
  return [
    ..._rides(p2p, whileNew, policy),
    ...regular,
    ..._recurring(p2p, policy, {for (final c in regular) c.rule!.payeeKey!}),
    ..._habit(recent, PatternKind.foodDelivery, _foodDeliveryIds, policy),
    ..._habit(recent, PatternKind.quickCommerce, _quickCommerceIds, policy),
    ..._dayParts(recent, policy),
  ];
}

bool _isNewPayee(PatternTxn t, Map<String, int> counts, int maxSeen) {
  final key = t.payeeKey;
  return key == null || (counts[key] ?? 0) <= maxSeen;
}

List<PatternCandidate> _rides(
  List<PatternTxn> p2p,
  Set<int> whileNew,
  PatternPolicy policy,
) {
  final fresh = [
    for (final t in p2p)
      if (t.atIst.weekday <= 5 && whileNew.contains(t.id)) t,
  ];
  final daytime = fresh.where((t) => t.atIst.hour >= 6).length;
  final expected = daytime * policy.windowHours / 18;
  final best = <bool, List<PatternTxn>>{};
  for (var start = 6; start <= 20; start++) {
    final cluster = _densestCluster([
      for (final t in fresh)
        if (t.atIst.hour >= start && t.atIst.hour < start + policy.windowHours)
          t,
    ], policy.maxBandRatio);
    if (cluster.isEmpty ||
        cluster.length < policy.minCount ||
        _isoWeeks(cluster).length < policy.minWeeks ||
        cluster.length < policy.minConcentration * expected) {
      continue;
    }
    final current = best[start < 12];
    if (current == null || cluster.length > current.length) {
      best[start < 12] = cluster;
    }
  }
  return [
    for (final morning in [true, false])
      if (best[morning] case final b?) _ridesCandidate(b),
  ];
}

/// The largest set of payments with max <= ratio * min; lowest amounts win a
/// tie.
List<PatternTxn> _densestCluster(List<PatternTxn> txns, int ratio) {
  final sorted = [...txns]..sort((a, b) => a.paise.compareTo(b.paise));
  var bestFrom = 0;
  var bestLength = 0;
  var to = 0;
  for (var from = 0; from < sorted.length; from++) {
    while (to < sorted.length &&
        sorted[to].paise <= ratio * sorted[from].paise) {
      to++;
    }
    if (to - from > bestLength) {
      bestFrom = from;
      bestLength = to - from;
    }
  }
  return sorted.sublist(bestFrom, bestFrom + bestLength);
}

PatternCandidate _ridesCandidate(List<PatternTxn> kept) {
  final amounts = _sortedPaise(kept);
  final hours = [for (final t in kept) t.atIst.hour]..sort();
  final rule = PatternRule(
    weekdays: const {1, 2, 3, 4, 5},
    startHour: hours.first,
    endHour: hours.last + 1,
    minPaise: amounts.first,
    maxPaise: amounts.last,
    scope: PayeeScope.newPayees,
  );
  return _candidate(
    PatternKind.rides,
    rule,
    'transport',
    PatternStatus.suggested,
    kept,
  );
}

List<PatternCandidate> _regularPayees(
  List<PatternTxn> p2p,
  PatternPolicy policy,
) {
  final found = <PatternCandidate>[];
  for (final group in _groupBy(p2p, (t) => t.payeeKey).values) {
    if (group.length < policy.regularMinCount) continue;
    final median = _median(_sortedPaise(group));
    final kept = [
      for (final t in group)
        if ((t.paise - median).abs() * 2 <= median) t,
    ];
    if (kept.length < policy.regularMinCount ||
        _isoWeeks(kept).length < policy.minWeeks) {
      continue;
    }
    final amounts = _sortedPaise(kept);
    final hours = [for (final t in kept) t.atIst.hour]..sort();
    final modeHour = _mode(hours);
    final rule = PatternRule(
      weekdays: {for (final t in kept) t.atIst.weekday},
      startHour: _min(modeHour, _percentile(hours, 10)),
      endHour: _max(modeHour, _percentile(hours, 90)) + 1,
      minPaise: _percentile(amounts, 10),
      maxPaise: _percentile(amounts, 90),
      scope: PayeeScope.onePayee,
      payeeKey: kept.first.payeeKey,
      payeeName: kept.first.payeeName,
    );
    final lunch = modeHour >= 11 && modeHour < 15;
    found.add(
      _candidate(
        PatternKind.regularPayee,
        rule,
        lunch && _median(amounts) < policy.foodMaxPaise ? 'food' : null,
        PatternStatus.suggested,
        kept,
      ),
    );
  }
  return found;
}

/// A P2P payee paid about the same amount in three or more months. A known
/// merchant is never suggested: its category already comes from the merchant.
List<PatternCandidate> _recurring(
  List<PatternTxn> p2p,
  PatternPolicy policy,
  Set<String> regularPayees,
) {
  final found = <PatternCandidate>[];
  final groups = _groupBy(p2p, (t) => t.payeeKey);
  for (final entry in groups.entries) {
    if (regularPayees.contains(entry.key)) continue;
    final median = _median(_sortedPaise(entry.value));
    final near = [
      for (final t in entry.value)
        if ((t.paise - median).abs() * 10 <= median) t,
    ];
    final months = {for (final t in near) t.atIst.year * 12 + t.atIst.month};
    if (months.length < 3 || near.length > 2 * months.length) continue;
    final rule = PatternRule(
      weekdays: _weekdays,
      startHour: 0,
      endHour: 24,
      minPaise: median - median ~/ 10,
      maxPaise: median + median ~/ 10,
      scope: PayeeScope.onePayee,
      payeeKey: entry.key,
      payeeName: near.first.payeeName,
    );
    found.add(
      _candidate(
        PatternKind.recurring,
        rule,
        median >= policy.rentMinPaise ? 'rent' : null,
        PatternStatus.suggested,
        near,
      ),
    );
  }
  return found;
}

List<PatternCandidate> _habit(
  List<PatternTxn> recent,
  PatternKind kind,
  Set<String> merchantIds,
  PatternPolicy policy,
) {
  final orders = [
    for (final t in recent)
      if (merchantIds.contains(t.merchantId)) t,
  ];
  if (orders.isEmpty || orders.length < policy.minCount) return const [];
  final times = [for (final t in orders) _wall(t.atIst)]..sort();
  final spanDays = times.last.difference(times.first).inDays;
  final weeks = _max(1, spanDays / 7);
  final amounts = _sortedPaise(orders);
  final hours = [for (final t in orders) t.atIst.hour]..sort();
  return [
    PatternCandidate(
      id: patternId(kind, null),
      kind: kind,
      rule: null,
      category: null,
      status: PatternStatus.insight,
      evidence: orders.length,
      facts: {
        'count': orders.length,
        'perWeekX10': (orders.length * 10 / weeks).round(),
        'peakHour': _mode(hours),
        'medianPaise': _median(amounts),
      },
      txnIds: _idsOf(orders),
    ),
  ];
}

List<PatternCandidate> _dayParts(
  List<PatternTxn> recent,
  PatternPolicy policy,
) {
  final total = recent.fold<int>(0, (sum, t) => sum + t.paise);
  if (recent.length < policy.minCount || total <= 0) return const [];
  int share(bool Function(PatternTxn) test) =>
      (recent.where(test).fold<int>(0, (sum, t) => sum + t.paise) * 100 / total)
          .round();
  bool within(PatternTxn t, int from, int to) =>
      t.atIst.hour >= from && t.atIst.hour < to;
  return [
    PatternCandidate(
      id: patternId(PatternKind.dayParts, null),
      kind: PatternKind.dayParts,
      rule: null,
      category: null,
      status: PatternStatus.insight,
      evidence: recent.length,
      facts: {
        'count': recent.length,
        'morningPct': share((t) => within(t, 5, 12)),
        'afternoonPct': share((t) => within(t, 12, 17)),
        'eveningPct': share((t) => within(t, 17, 22)),
        'nightPct': share((t) => t.atIst.hour >= 22 || t.atIst.hour < 5),
        'weekendPct': share((t) => t.atIst.weekday >= 6),
      },
      txnIds: _idsOf(recent),
    ),
  ];
}

PatternCandidate _candidate(
  PatternKind kind,
  PatternRule rule,
  String? category,
  PatternStatus status,
  List<PatternTxn> kept,
) => PatternCandidate(
  id: patternId(kind, rule),
  kind: kind,
  rule: rule,
  category: category,
  status: status,
  evidence: kept.length,
  facts: {
    ...paymentFacts(kept),
    'startHour': rule.startHour,
    'endHour': rule.endHour,
  },
  txnIds: _idsOf(kept),
);

List<int> _idsOf(List<PatternTxn> txns) => [for (final t in txns) t.id];

Map<String, List<PatternTxn>> _groupBy(
  List<PatternTxn> txns,
  String? Function(PatternTxn) key,
) {
  final groups = <String, List<PatternTxn>>{};
  for (final t in txns) {
    final k = key(t);
    if (k != null) groups.putIfAbsent(k, () => []).add(t);
  }
  return groups;
}

List<int> _sortedPaise(List<PatternTxn> txns) =>
    [for (final t in txns) t.paise]..sort();

int _median(List<int> sorted) {
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) ~/ 2;
}

/// Nearest-rank percentile of an ascending list.
int _percentile(List<int> sorted, int p) {
  final rank = (p * sorted.length / 100).ceil();
  return sorted[_max(rank, 1) - 1];
}

/// Most common value; the smallest wins a tie.
int _mode(List<int> sorted) {
  final counts = <int, int>{};
  for (final v in sorted) {
    counts[v] = (counts[v] ?? 0) + 1;
  }
  var best = sorted.first;
  for (final v in sorted) {
    if (counts[v]! > counts[best]!) best = v;
  }
  return best;
}

/// The same wall-clock reading as a UTC value, so comparisons ignore the
/// device time zone.
DateTime _wall(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second);

T _min<T extends num>(T a, T b) => a < b ? a : b;
T _max<T extends num>(T a, T b) => a > b ? a : b;

/// Distinct ISO (year, week) keys of the payments' IST dates.
Set<int> _isoWeeks(List<PatternTxn> txns) => {
  for (final t in txns) _isoWeek(t.atIst),
};

int _isoWeek(DateTime d) {
  final day = DateTime.utc(d.year, d.month, d.day);
  final thursday = day.add(Duration(days: 4 - day.weekday));
  final dayOfYear = thursday.difference(DateTime.utc(thursday.year)).inDays;
  return thursday.year * 100 + dayOfYear ~/ 7 + 1;
}
