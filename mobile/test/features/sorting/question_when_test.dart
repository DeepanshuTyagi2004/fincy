import 'package:fincy/features/sorting/question_when.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));
  final now = DateTime.utc(2026, 12, 8, 17); // 8 Dec, 10:30 pm IST

  test('today, yesterday and an older day (IST days)', () {
    expect(
      questionWhen(l10n, DateTime.utc(2026, 12, 8, 16, 12), now),
      'Today, 9:42 pm',
    );
    expect(
      questionWhen(l10n, DateTime.utc(2026, 12, 7, 16, 12), now),
      'Yesterday, 9:42 pm',
    );
    expect(
      questionWhen(l10n, DateTime.utc(2026, 12, 6, 16, 12), now),
      '6 Dec 2026, 9:42 pm',
    );
  });

  test('a payment added by hand has no bank in its line', () {
    final manual = entry(bank: manualBank, channels: const {});
    expect(
      paymentSubLine(l10n, manual, 'Today, 3:00 pm'),
      'Added by you · Today, 3:00 pm',
    );
    expect(
      paymentSubLine(l10n, manual, 'Today, 3:00 pm', count: 2),
      'Added by you · Today, 3:00 pm · 2 payments',
    );
    expect(
      paymentSubLine(l10n, entry(), 'Today, 3:00 pm'),
      'HDFC · UPI · Today, 3:00 pm',
    );
  });

  test('the day turns over at IST midnight, not UTC', () {
    // 19:00 UTC on the 8th is 00:30 IST on the 9th.
    expect(
      questionWhen(
        l10n,
        DateTime.utc(2026, 12, 8, 16, 12),
        DateTime.utc(2026, 12, 8, 19),
      ),
      'Yesterday, 9:42 pm',
    );
  });
}
