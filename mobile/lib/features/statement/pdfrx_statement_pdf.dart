import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

import 'statement_copy.dart';
import 'statement_pdf.dart';

/// [StatementPdf] on pdfrx: the text layer of each page, read on the phone.
final class PdfrxStatementPdf implements StatementPdf {
  @override
  Future<List<String>> pagesOf(
    String path, {
    required Future<String?> Function(bool wrongBefore) password,
  }) async {
    var asked = 0;
    PdfDocument? document;
    try {
      document = await PdfDocument.openFile(
        path,
        passwordProvider: () async => password(asked++ > 0),
      );
      return [
        for (final page in document.pages)
          (await page.loadText())?.fullText ?? '',
      ];
    } on PdfPasswordException {
      throw StatementPdfError.cancelled;
    } on Object {
      throw StatementPdfError.unreadable;
    } finally {
      await document?.dispose();
      // Never let the clean-up hide why the read failed.
      try {
        final caches = (await getTemporaryDirectory()).path;
        discardPickedCopy(path, cacheDirs: pickedCopyRoots(caches));
      } on Object {
        // The copy stays in the cache; the system clears it.
      }
    }
  }
}
