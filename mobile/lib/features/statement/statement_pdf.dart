import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pdfrx_statement_pdf.dart';

export 'statement_file_picker.dart' show statementFilePickerProvider;

/// The only code that touches the PDF file. Faked in tests.
abstract interface class StatementPdf {
  /// Opens [path]. Asks [password] when the file is locked: [wrongBefore] is
  /// true from the second ask on, and null from it cancels. Returns each
  /// page's text, or throws a [StatementPdfError]. The password is passed on
  /// to the PDF engine and kept nowhere.
  Future<List<String>> pagesOf(
    String path, {
    required Future<String?> Function(bool wrongBefore) password,
  });
}

/// Why [StatementPdf.pagesOf] gave no text.
enum StatementPdfError {
  /// The user backed out of the password.
  cancelled,

  /// The file is not a PDF Fincy can open.
  unreadable,
}

final statementPdfProvider = Provider<StatementPdf>((_) => PdfrxStatementPdf());
