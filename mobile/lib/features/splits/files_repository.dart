import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../app/api/api_client.dart';
import '../../app/api/api_providers.dart';
import '../../app/auth/auth_state.dart';

/// What an uploaded image is for; the wire value is `X-File-Kind`.
enum FileKind {
  groupPhoto('group_photo'),
  splitPhoto('split_photo');

  const FileKind(this.wire);

  final String wire;
}

/// The image type of [bytes] by magic bytes; anything else is sent as JPEG.
String _imageType(Uint8List bytes) {
  bool starts(List<int> magic, [int at = 0]) =>
      bytes.length >= at + magic.length &&
      magic.indexed.every((m) => bytes[at + m.$1] == m.$2);
  if (starts(const [0x89, 0x50, 0x4e, 0x47])) return 'image/png';
  if (starts(const [0x52, 0x49, 0x46, 0x46]) &&
      starts(const [0x57, 0x45, 0x42, 0x50], 8)) {
    return 'image/webp';
  }
  return 'image/jpeg';
}

final _fileId = RegExp(r'^[0-9a-fA-F-]{8,64}$');

/// Photos on the server. A file never changes, so [bytes] keeps what it
/// fetched in memory and on disk (`<cache dir>/files/<id>`).
class FilesRepository {
  FilesRepository(this.api, {Future<Directory> Function()? cacheDir})
    : _cacheDir = cacheDir ?? getApplicationCacheDirectory;

  final ApiClient api;
  final Future<Directory> Function() _cacheDir;
  final _memory = <String, Uint8List>{};

  /// Uploads an image (JPEG, PNG or WebP, told by its first bytes, as the
  /// server does) and returns the file id to attach to a split or group.
  Future<String> upload(Uint8List jpeg, {required FileKind kind}) async {
    final json =
        await api.postBytes(
              '/v1/files',
              jpeg,
              contentType: _imageType(jpeg),
              headers: {'x-file-kind': kind.wire},
            )
            as Map<String, Object?>;
    final id = json['id']! as String;
    _memory[id] = jpeg;
    return id;
  }

  /// The file [id]: from memory, then disk, then the server (once).
  Future<Uint8List> bytes(String id) async {
    final held = _memory[id];
    if (held != null) return held;
    // An id that is not a plain id never touches the file system.
    final file = _fileId.hasMatch(id) ? await _file(id) : null;
    try {
      if (file != null && file.existsSync()) {
        return _memory[id] = await file.readAsBytes();
      }
    } on FileSystemException {
      // Unreadable cache: fetch again.
    }
    final fetched = await api.getBytes('/v1/files/$id');
    _memory[id] = fetched;
    if (file != null) {
      try {
        await file.parent.create(recursive: true);
        await file.writeAsBytes(fetched, flush: true);
      } on FileSystemException {
        // Not cached on disk: still shown from memory.
      }
    }
    return fetched;
  }

  Future<File> _file(String id) async =>
      File('${(await _cacheDir()).path}/files/$id');
}

/// Deletes the on-disk photo cache (`<cache dir>/files`), for the user's own
/// sign-out and account delete. Never throws: a missing cache or a scope with
/// no platform plugin (a test) has nothing to wipe.
Future<void> wipePhotoCache({
  Future<Directory> Function() cacheDir = getApplicationCacheDirectory,
}) async {
  try {
    final dir = Directory('${(await cacheDir()).path}/files');
    if (dir.existsSync()) await dir.delete(recursive: true);
  } on Object {
    // Best effort: nothing to wipe, or not deletable.
  }
}

final filesRepositoryProvider = Provider<FilesRepository>((ref) {
  ref.watch(authStateProvider.select((s) => s is SignedOut));
  return FilesRepository(ref.watch(apiClientProvider));
});
