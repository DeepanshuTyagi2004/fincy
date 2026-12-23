import 'dart:io';

String _normal(String path) => Uri.file(path).normalizePath().toFilePath();

/// The app's own folders a picker copies into: its caches (Android) and its
/// temp folder, where the iPhone document picker puts the copy.
List<String> pickedCopyRoots(String cacheDir) => [
  cacheDir,
  Directory.systemTemp.path,
];

/// Drops the copy of a picked PDF the system file picker made in one of
/// [cacheDirs] (Android hands over `<cache>/<uuid>/name.pdf`), and the folder
/// it sat in once that is empty. A file anywhere else is the user's own and
/// stays: only a path strictly inside one of them is ever deleted, compared
/// with a trailing separator so a sibling like `<cache>-other` is not inside.
/// Links are followed first: iOS names one folder both `/var` and
/// `/private/var`.
void discardPickedCopy(String path, {required List<String> cacheDirs}) {
  final normal = File(_normal(path));
  if (!normal.existsSync()) return;
  final file = File(normal.resolveSymbolicLinksSync());
  for (final dir in cacheDirs) {
    if (!Directory(dir).existsSync()) continue;
    final root = Directory(_normal(dir)).resolveSymbolicLinksSync();
    if (!file.path.startsWith(root + Platform.pathSeparator)) continue;
    file.deleteSync();
    final folder = file.parent;
    if (folder.parent.path == root && folder.listSync().isEmpty) {
      folder.deleteSync();
    }
    return;
  }
}
