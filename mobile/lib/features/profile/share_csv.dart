import 'dart:convert';
import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

/// The file name of the ledger export.
const ledgerCsvName = 'fincy-ledger.csv';

/// Opens the system share sheet with [csv] as a file. The platform boundary:
/// tests override `csvSharerProvider`.
Future<void> shareCsvExternally(String csv) => SharePlus.instance.share(
  ShareParams(
    files: [
      XFile.fromData(
        Uint8List.fromList(utf8.encode(csv)),
        mimeType: 'text/csv',
        name: ledgerCsvName,
      ),
    ],
    fileNameOverrides: [ledgerCsvName],
    subject: ledgerCsvName,
  ),
);
