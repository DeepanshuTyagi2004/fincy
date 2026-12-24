import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../l10n/gen/app_localizations.dart';

/// What a tip says: a headline, the reason in the user's own figures, and an
/// icon. Neutral wording; the rupee saving is shown beside the headline.
typedef TipCopy = ({String title, String why, IconData icon});

const _weekendDays = 8;
const _weekdayDays = 20;

/// The category a tip is about, for its colour; null for a tip about spending
/// in general.
String? tipPick(SavingsTip tip) => switch (tip.kind) {
  TipKind.foodDelivery || TipKind.lateNight => 'food',
  TipKind.categoryAboveAverage => tip.subject,
  TipKind.subscription => 'subscriptions',
  TipKind.cabsVsMetro => 'transport',
  TipKind.smallPayments ||
  TipKind.weekendSpend ||
  TipKind.afterSalaryWeek => null,
};

/// The copy for [tip], from the figures the engine put in `tip.facts`.
TipCopy tipCopy(AppLocalizations l10n, SavingsTip tip) {
  final f = tip.facts;
  String money(String key) => formatRupees(Paise(f[key]!));
  return switch (tip.kind) {
    TipKind.foodDelivery => (
      title: l10n.saveTipFoodTitle,
      why: l10n.saveTipFoodWhy(
        f['count']!,
        money('totalPaise'),
        formatRupees(Paise(f['totalPaise']! ~/ f['count']!), paise: false),
      ),
      icon: Icons.restaurant_outlined,
    ),
    TipKind.smallPayments => (
      title: l10n.saveTipSmallTitle,
      why: l10n.saveTipSmallWhy(f['count']!, money('totalPaise')),
      icon: Icons.toll_outlined,
    ),
    TipKind.subscription => (
      title: l10n.saveTipSubscriptionTitle(tip.label ?? tip.subject),
      why: l10n.saveTipSubscriptionWhy(money('amountPaise'), f['months']!),
      icon: Icons.subscriptions_outlined,
    ),
    TipKind.weekendSpend => (
      title: l10n.saveTipWeekendTitle,
      // The engine compares a day's cost over its four weeks (8 weekend
      // days, 20 weekdays); the totals alone can read the other way round.
      why: l10n.saveTipWeekendWhy(
        formatRupees(Paise(f['weekendPaise']! ~/ _weekendDays), paise: false),
        formatRupees(Paise(f['weekdayPaise']! ~/ _weekdayDays), paise: false),
      ),
      icon: Icons.weekend_outlined,
    ),
    TipKind.categoryAboveAverage => (
      title: l10n.saveTipCategoryTitle(categoryLabel(l10n, tip.subject)),
      why: l10n.saveTipCategoryWhy(
        f['count']!,
        money('totalPaise'),
        money('averagePaise'),
      ),
      icon: Icons.bar_chart_rounded,
    ),
    TipKind.afterSalaryWeek => (
      title: l10n.saveTipSalaryTitle,
      why: l10n.saveTipSalaryWhy(
        f['cycles']!,
        money('firstWeekPaise'),
        money('laterWeekPaise'),
      ),
      icon: Icons.payments_outlined,
    ),
    TipKind.cabsVsMetro => (
      title: l10n.saveTipCabsTitle,
      why: l10n.saveTipCabsWhy(
        f['cabCount']!,
        money('cabFarePaise'),
        f['metroCount']!,
        money('metroFarePaise'),
      ),
      icon: Icons.local_taxi_outlined,
    ),
    TipKind.lateNight => (
      title: l10n.saveTipLateTitle,
      why: l10n.saveTipLateWhy(f['count']!, money('totalPaise')),
      icon: Icons.nightlight_outlined,
    ),
  };
}
