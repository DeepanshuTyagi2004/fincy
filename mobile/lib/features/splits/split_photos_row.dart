import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/states.dart';
import '../shell/fincy_snack.dart';
import 'files_repository.dart';
import 'group_avatar.dart' show fileBytesProvider;
import 'photo_picker.dart';

/// One photo on the form: uploaded (has an [id]), uploading, or failed.
class _Photo {
  _Photo({this.id, this.bytes});

  String? id;
  final Uint8List? bytes;
  Future<void>? upload;
  bool failed = false;
}

/// The photos of a split being written, owned by the form so that uploads
/// keep running and results are kept when the photo row leaves the screen
/// (the How to split step replaces it). [fileIds] are the photos the split
/// already has.
class SplitPhotosController extends ChangeNotifier {
  SplitPhotosController(List<String> fileIds)
    : _photos = [for (final id in fileIds) _Photo(id: id)];

  final List<_Photo> _photos;
  bool _disposed = false;

  /// An upload is still in flight.
  bool get uploading => _photos.any((p) => p.upload != null);

  /// A photo did not upload and is still on the form.
  bool get failed => _photos.any((p) => p.failed);

  bool get full => _photos.length >= SplitsTokens.maxPhotos;

  /// The ids of the photos uploaded so far, in order.
  List<String> get ids => [
    for (final p in _photos)
      if (p.id != null) p.id!,
  ];

  /// Waits for every upload in flight; true when all photos are uploaded.
  Future<bool> settle() async {
    while (true) {
      final pending = [
        for (final p in _photos)
          if (p.upload != null) p.upload!,
      ];
      if (pending.isEmpty) return !failed;
      await Future.wait(pending);
    }
  }

  void _start(_Photo photo, FilesRepository repo) {
    photo.failed = false;
    photo.upload = repo
        .upload(photo.bytes!, kind: FileKind.splitPhoto)
        .then<void>(
          (id) => photo.id = id,
          onError: (Object _) => photo.failed = true,
        )
        .whenComplete(() {
          photo.upload = null;
          _notify();
        });
    _notify();
  }

  void add(Uint8List bytes, FilesRepository repo) {
    if (full) return;
    final photo = _Photo(bytes: bytes);
    _photos.add(photo);
    _start(photo, repo);
  }

  void _retry(_Photo photo, FilesRepository repo) => _start(photo, repo);

  void _remove(_Photo photo) {
    _photos.remove(photo);
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// The photos of a split being written: up to [SplitsTokens.maxPhotos] thumbs,
/// an add tile (gone at the limit) and an x on each thumb. A pick uploads at
/// once with a progress ring; a failed upload shows a retry icon (tap the
/// thumb). All state is in the [controller].
class SplitPhotosRow extends ConsumerWidget {
  const SplitPhotosRow({super.key, required this.controller});

  final SplitPhotosController controller;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final message = AppLocalizations.of(context).splitsPhotoPickFailed;
    final repo = ref.read(filesRepositoryProvider);
    final Uint8List? bytes;
    try {
      bytes = await ref.read(photoPickerProvider)(context, square: false);
    } on Object {
      if (messenger != null && context.mounted) {
        showFincySnack(messenger, message);
      }
      return;
    }
    if (bytes != null) controller.add(bytes, repo);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Wrap(
        spacing: Space.s8,
        children: [
          for (final p in controller._photos)
            _Thumb(
              key: ObjectKey(p),
              photo: p,
              onRemove: () => controller._remove(p),
              onRetry: () =>
                  controller._retry(p, ref.read(filesRepositoryProvider)),
            ),
          if (!controller.full)
            Padding(
              padding: const EdgeInsets.only(top: SplitsTokens.photoOverhang),
              child: Semantics(
                button: true,
                label: l10n.splitsPhotoAdd,
                child: InkWell(
                  key: const ValueKey('photo-add'),
                  onTap: () => _add(context, ref),
                  borderRadius: BorderRadius.circular(Radii.small),
                  child: Container(
                    width: SplitsTokens.photoThumb,
                    height: SplitsTokens.photoThumb,
                    decoration: BoxDecoration(
                      border: Border.all(color: context.fincyColors.line),
                      borderRadius: BorderRadius.circular(Radii.small),
                    ),
                    child: Icon(
                      Icons.add_a_photo_rounded,
                      color: context.fincyColors.text2,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Thumb extends ConsumerWidget {
  const _Thumb({
    super.key,
    required this.photo,
    required this.onRemove,
    required this.onRetry,
  });

  final _Photo photo;
  final VoidCallback onRemove;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final colors = context.fincyColors;
    final id = photo.id;
    final bytes =
        photo.bytes ??
        (id == null ? null : ref.watch(fileBytesProvider(id)).value);
    final working = photo.upload != null;
    final failed = photo.failed;
    final tile = ClipRRect(
      borderRadius: BorderRadius.circular(Radii.small),
      child: SizedBox(
        width: SplitsTokens.photoThumb,
        height: SplitsTokens.photoThumb,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (bytes == null)
              ColoredBox(color: colors.surface2)
            else
              Image.memory(
                bytes,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => ColoredBox(color: colors.surface2),
              ),
            if (working || failed)
              ColoredBox(
                color: scheme.scrim.withValues(alpha: Opacities.scrim),
                child: Center(
                  child: working
                      ? Semantics(
                          label: l10n.splitsPhotoUploading,
                          child: const CircularProgressIndicator(
                            strokeWidth: SplitsTokens.photoRingStroke,
                          ),
                        )
                      : Icon(Icons.refresh_rounded, color: scheme.error),
                ),
              ),
          ],
        ),
      ),
    );
    // The cell is bigger than the thumb so the 48 dp remove target, centred
    // near the thumb's corner, lies inside it (a tap outside the parent's
    // bounds would not arrive) and stays clear of the retry tap in the middle.
    const cell = SplitsTokens.photoThumb + SplitsTokens.photoOverhang;
    return SizedBox(
      width: cell,
      height: cell,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            bottom: 0,
            width: SplitsTokens.photoThumb,
            height: SplitsTokens.photoThumb,
            child: failed
                ? Semantics(
                    button: true,
                    label: l10n.splitsPhotoRetry,
                    child: InkWell(
                      key: const ValueKey('photo-retry'),
                      onTap: onRetry,
                      child: tile,
                    ),
                  )
                : tile,
          ),
          Positioned(
            top: 0,
            right: 0,
            child: Tooltip(
              message: l10n.splitsPhotoRemove,
              child: Semantics(
                button: true,
                label: l10n.splitsPhotoRemove,
                child: InkResponse(
                  key: const ValueKey('photo-remove'),
                  onTap: onRemove,
                  child: SizedBox.square(
                    dimension: Space.minTarget,
                    child: Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox.square(
                          dimension: SplitsTokens.photoBadge,
                          child: Icon(
                            Icons.close_rounded,
                            size: SplitsTokens.photoBadgeIcon,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A split's photos, read only: thumbs that open full screen on a tap.
class SplitPhotoStrip extends StatelessWidget {
  const SplitPhotoStrip({super.key, required this.fileIds});

  final List<String> fileIds;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: Space.s8,
      runSpacing: Space.s8,
      children: [
        for (final id in fileIds)
          Semantics(
            button: true,
            label: l10n.splitsPhotoOpen,
            child: InkWell(
              key: ValueKey('photo-thumb-$id'),
              borderRadius: BorderRadius.circular(Radii.small),
              onTap: () => showPhotoViewer(context, id),
              child: _ReadThumb(id: id),
            ),
          ),
      ],
    );
  }
}

class _ReadThumb extends ConsumerWidget {
  const _ReadThumb({required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.fincyColors;
    final bytes = ref.watch(fileBytesProvider(id)).value;
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.small),
      child: SizedBox(
        width: SplitsTokens.photoThumb,
        height: SplitsTokens.photoThumb,
        child: bytes == null
            ? ColoredBox(color: colors.surface2)
            : Image.memory(
                bytes,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => ColoredBox(color: colors.surface2),
              ),
      ),
    );
  }
}

/// One photo full screen: pinch to zoom, a close button on top.
Future<void> showPhotoViewer(BuildContext context, String fileId) {
  final scope = ProviderScope.containerOf(context);
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => UncontrolledProviderScope(
        container: scope,
        child: _PhotoViewer(id: fileId),
      ),
    ),
  );
}

class _PhotoViewer extends ConsumerWidget {
  const _PhotoViewer({required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final file = ref.watch(fileBytesProvider(id));
    final bytes = file.value;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.splitsPhotoClose,
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Center(
        child: file.hasError
            ? ErrorState(
                title: l10n.splitsErrorTitle,
                message: l10n.splitsErrorMessage,
                actionLabel: l10n.splitsErrorRetry,
                onAction: () => ref.invalidate(fileBytesProvider(id)),
              )
            : bytes == null
            ? const CircularProgressIndicator()
            : InteractiveViewer(
                key: const ValueKey('photo-viewer'),
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
      ),
    );
  }
}
