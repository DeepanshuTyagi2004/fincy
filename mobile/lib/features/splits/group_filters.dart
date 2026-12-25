import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart' show DateTimeRange;

import '../../app/format.dart';
import '../../app/theme/splits_tokens.dart';
import 'split_receipt.dart' show splitDay;
import 'splits_models.dart';

/// Which days a group's history is narrowed to.
enum GroupWhen { any, week, today, range }

/// What a group's history is narrowed by. It works on what is loaded: the page
/// offers to read older splits while any of it is on.
class GroupFilter {
  const GroupFilter({
    this.query = '',
    this.payerId,
    this.when = GroupWhen.any,
    this.range,
    this.unsettled = false,
  });

  final String query;

  /// Who paid; null for anyone.
  final String? payerId;
  final GroupWhen when;

  /// Both days included, for [GroupWhen.range].
  final DateTimeRange? range;
  final bool unsettled;

  bool get active =>
      query.trim().isNotEmpty ||
      payerId != null ||
      when != GroupWhen.any ||
      unsettled;

  GroupFilter copy({
    String? query,
    String? Function()? payerId,
    GroupWhen? when,
    DateTimeRange? range,
    bool? unsettled,
  }) => GroupFilter(
    query: query ?? this.query,
    payerId: payerId == null ? this.payerId : payerId(),
    when: when ?? this.when,
    range: range ?? this.range,
    unsettled: unsettled ?? this.unsettled,
  );

  bool _day(DateTime on, DateTime today) {
    final day = DateTime.utc(on.year, on.month, on.day);
    final now = DateTime.utc(today.year, today.month, today.day);
    DateTime utc(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    return switch (when) {
      GroupWhen.any => true,
      GroupWhen.today => day == now,
      GroupWhen.week =>
        day.isAfter(now.subtract(SplitsTokens.filterWeek)) && !day.isAfter(now),
      GroupWhen.range =>
        range == null ||
            (!day.isBefore(utc(range!.start)) && !day.isAfter(utc(range!.end))),
    };
  }

  /// [words] is what the search reads: title, names and amount.
  bool _text(String words) {
    final q = query.trim().toLowerCase().replaceAll(',', '');
    return q.isEmpty || words.toLowerCase().replaceAll(',', '').contains(q);
  }

  /// [openWith] are the members you still have a balance with in this group.
  bool matchesSplit(
    Expense e, {
    required String me,
    required DateTime today,
    required String title,
    required String payerName,
    required Set<String> openWith,
  }) {
    if (payerId != null && e.payerUserId != payerId) return false;
    if (!_day(e.occurredOn, today)) return false;
    if (unsettled && !_open(e, me, openWith)) return false;
    return _text(
      '$title $payerName ${_rupees(e.paise)} ${splitDay(e.occurredOn)}',
    );
  }

  /// A settle-up is money paid back, so never unsettled.
  bool matchesSettlement(
    Settlement s, {
    required DateTime today,
    required String names,
  }) =>
      !unsettled &&
      (payerId == null || s.fromUserId == payerId) &&
      _day(s.occurredOn, today) &&
      _text('$names ${_rupees(s.paise)} ${splitDay(s.occurredOn)}');

  /// A split between you and someone you still have a balance with: you paid
  /// and they have a share, or they paid and you have one. The server keeps no
  /// per-split state, so this is as near as it gets.
  static bool _open(Expense e, String me, Set<String> openWith) =>
      e.payerUserId == me
      ? e.shares.any(
          (x) => x.userId != me && x.paise > 0 && openWith.contains(x.userId),
        )
      : openWith.contains(e.payerUserId) &&
            e.shares.any((x) => x.userId == me && x.paise > 0);

  static String _rupees(int paise) => amountSearchText(Paise(paise));
}
