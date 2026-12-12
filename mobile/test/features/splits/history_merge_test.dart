import 'package:fincy/features/splits/history_merge.dart';
import 'package:flutter_test/flutter_test.dart';

HistoryStamp _s(int day, [int hour = 0]) =>
    (on: DateTime(2026, 12, day), at: DateTime.utc(2026, 12, day, hour));

void main() {
  group('compareStamps', () {
    test('newest first: day, then saved time', () {
      expect(compareStamps(_s(5), _s(4)), lessThan(0));
      expect(compareStamps(_s(4), _s(5)), greaterThan(0));
      expect(compareStamps(_s(5, 9), _s(5, 8)), lessThan(0));
      expect(compareStamps(_s(5, 8), _s(5, 8)), 0);
    });
  });

  group('historyCutoff', () {
    test('no cutoff once both streams are read to the end', () {
      expect(
        historyCutoff(
          splitsOldest: _s(2),
          splitsMore: false,
          settlesOldest: _s(9),
          settlesMore: false,
        ),
        isNull,
      );
    });

    test('a finished stream holds nothing back; the open one does', () {
      expect(
        historyCutoff(
          splitsOldest: _s(2),
          splitsMore: true,
          settlesOldest: _s(9),
          settlesMore: false,
        ),
        _s(2),
      );
    });

    test('with both open, the newer oldest stamp is the cutoff', () {
      expect(
        historyCutoff(
          splitsOldest: _s(2),
          splitsMore: true,
          settlesOldest: _s(9),
          settlesMore: true,
        ),
        _s(9),
      );
    });

    test('an open stream with nothing loaded holds nothing it can name', () {
      expect(
        historyCutoff(
          splitsOldest: null,
          splitsMore: true,
          settlesOldest: _s(9),
          settlesMore: true,
        ),
        _s(9),
      );
    });
  });

  group('historyFetch', () {
    test('only a stream with a page left is read', () {
      expect(
        historyFetch(
          splitsOldest: _s(2),
          splitsMore: true,
          settlesOldest: _s(9),
          settlesMore: false,
        ),
        (splits: true, settles: false),
      );
      expect(
        historyFetch(
          splitsOldest: _s(2),
          splitsMore: false,
          settlesOldest: _s(9),
          settlesMore: true,
        ),
        (splits: false, settles: true),
      );
    });

    test('with both open, the stream whose oldest item is newest goes', () {
      expect(
        historyFetch(
          splitsOldest: _s(9),
          splitsMore: true,
          settlesOldest: _s(2),
          settlesMore: true,
        ),
        (splits: true, settles: false),
      );
      expect(
        historyFetch(
          splitsOldest: _s(2),
          splitsMore: true,
          settlesOldest: _s(9),
          settlesMore: true,
        ),
        (splits: false, settles: true),
      );
    });

    test('level or empty streams are both read', () {
      expect(
        historyFetch(
          splitsOldest: _s(5),
          splitsMore: true,
          settlesOldest: _s(5),
          settlesMore: true,
        ),
        (splits: true, settles: true),
      );
      expect(
        historyFetch(
          splitsOldest: null,
          splitsMore: true,
          settlesOldest: _s(5),
          settlesMore: true,
        ),
        (splits: true, settles: true),
      );
    });
  });
}
