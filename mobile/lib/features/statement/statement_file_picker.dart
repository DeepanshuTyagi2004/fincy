import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opens the system file picker on PDFs; the chosen file's path, or null.
final statementFilePickerProvider = Provider<Future<String?> Function()>(
  (_) => pickStatementFile,
);

/// The one call into the file_selector plugin: the system file picker, PDFs
/// only. It needs no storage permission. The chosen file's path, or null when
/// the user backs out.
Future<String?> pickStatementFile() async {
  const pdf = XTypeGroup(
    label: 'PDF',
    extensions: ['pdf'],
    mimeTypes: ['application/pdf'],
    uniformTypeIdentifiers: ['com.adobe.pdf'],
  );
  final file = await openFile(acceptedTypeGroups: const [pdf]);
  return file?.path;
}
