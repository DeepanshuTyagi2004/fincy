import 'dart:io';

String _normal(String path) => Uri.file(path).normalizePath().toFilePath();

/// Drops the copy of a picked PDF the system file picker made in [cacheDir]
/// (Android hands over `<cache>/<uuid>/name.pdf`), and the `<uuid>` folder it
/// sat in once that is empty. A file anywhere else is the user's own and
/// stays: only a path strictly inside [cacheDir] is ever deleted, compared
/// with a trailing separator so a sibling like `<cache>-other` is not inside.
void discardPickedCopy(String path, {required String cacheDir}) {
  final root = _normal(cacheDir);
  final file = File(_normal(path));
  if (!file.path.startsWith(root + Platform.pathSeparator)) return;
  if (!file.existsSync()) return;
  file.deleteSync();
  final folder = file.parent;
  if (_normal(folder.parent.path) == root && folder.listSync().isEmpty) {
    folder.deleteSync();
  }
}
