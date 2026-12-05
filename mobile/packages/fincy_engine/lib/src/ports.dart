import 'ingest/incoming_sms.dart';

/// One page of the device's SMS inbox, read through a platform port.
final class SmsPage {
  const SmsPage({
    required this.admitted,
    required this.scanned,
    required this.lowestId,
    required this.highestId,
  });

  /// Messages that passed the gate, each carrying its inbox id.
  final List<IncomingSms> admitted;

  /// Rows looked at, admitted or not. 0 means there are no more rows.
  final int scanned;

  /// Lowest and highest inbox id over every scanned row, admitted or not, so
  /// a page of rejected rows still moves the cursor. Null when [scanned] is 0.
  final int? lowestId;
  final int? highestId;
}

/// Read-only view of the SMS inbox, newest ids last.
abstract interface class SmsArchive {
  /// Up to [limit] rows with id below [beforeId] (null: from the newest),
  /// newest first.
  Future<SmsPage> pageBefore(int? beforeId, int limit);

  /// Up to [limit] rows with id above [afterId], oldest first.
  Future<SmsPage> pageAfter(int afterId, int limit);
}
