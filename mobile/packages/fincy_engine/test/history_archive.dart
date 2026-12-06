import 'package:fincy_engine/fincy_engine.dart';

/// An inbox held in memory. Rows without a message are scanned but not
/// admitted, like the gate dropping them on the platform side.
final class FakeArchive implements SmsArchive {
  FakeArchive(this.rows);

  final List<({int id, IncomingSms? sms})> rows;

  /// Called before each page is served; may throw.
  void Function(int pageNumber)? onPage;

  /// Re-serves the previous page's last admitted message once.
  bool overlap = false;

  /// Every `pageAfter` request as (afterId, limit), in order.
  final afterCalls = <(int, int)>[];

  int _pages = 0;
  IncomingSms? _lastAdmitted;
  bool _overlapped = false;

  Future<SmsPage> _serve(List<({int id, IncomingSms? sms})> picked) async {
    _pages++;
    onPage?.call(_pages);
    final admitted = [
      if (overlap && !_overlapped && _lastAdmitted != null) _lastAdmitted!,
      for (final r in picked)
        if (r.sms != null) r.sms!,
    ];
    if (overlap && _lastAdmitted != null) _overlapped = true;
    if (admitted.isNotEmpty) _lastAdmitted = admitted.last;
    if (picked.isEmpty) {
      return const SmsPage(
        admitted: [],
        scanned: 0,
        lowestId: null,
        highestId: null,
      );
    }
    final ids = picked.map((r) => r.id);
    return SmsPage(
      admitted: admitted,
      scanned: picked.length,
      lowestId: ids.reduce((a, b) => a < b ? a : b),
      highestId: ids.reduce((a, b) => a > b ? a : b),
    );
  }

  @override
  Future<SmsPage> pageBefore(int? beforeId, int limit) {
    final sorted =
        rows.where((r) => beforeId == null || r.id < beforeId).toList()
          ..sort((a, b) => b.id.compareTo(a.id));
    return _serve(sorted.take(limit).toList());
  }

  @override
  Future<SmsPage> pageAfter(int afterId, int limit) {
    afterCalls.add((afterId, limit));
    final sorted = rows.where((r) => r.id > afterId).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    return _serve(sorted.take(limit).toList());
  }
}

/// A distinct parsed message: the HDFC UPI fixture with its own reference.
IncomingSms syntheticParsed(
  Map<String, Object?> fixture,
  int n, {
  required int inboxId,
}) {
  final body = (fixture['body'] as String).replaceFirst(
    RegExp(r'Ref \d+'),
    'Ref ${600000000000 + n}',
  );
  return IncomingSms(
    sender: fixture['sender'] as String,
    body: RawText(body),
    receivedAt: DateTime.utc(2026, 1, 1).add(Duration(minutes: 5 * n)),
    inboxId: inboxId,
  );
}
