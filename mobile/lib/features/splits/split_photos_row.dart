import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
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

/// The photos of a split being written: up to [SplitsTokens.maxPhotos] thumbs,
/// an add tile (gone at the limit) and an x on each thumb. A pick uploads at
/// once with a progress ring; a failed upload shows a retry icon (tap the
/// thumb). [fileIds] are the photos the split already has (shown from the
/// file cache); [onChanged] gets the ids of every photo uploaded so far, in
/// order. Only the first [fileIds] is read: this row owns the list after that.
///
/// The host reads [SplitPhotosRowState.uploading] / `failed` and awaits
/// [SplitPhotosRowState.settle] before it saves.
class SplitPhotosRow extends ConsumerStatefulWidget {
  const SplitPhotosRow({
    super.key,
    required this.fileIds,
    required this.onChanged,
  });

  final List<String> fileIds;
  final ValueChanged<List<String>> onChanged;

  @override
  ConsumerState<SplitPhotosRow> createState() => SplitPhotosRowState();
}

class SplitPhotosRowState extends ConsumerState<SplitPhotosRow> {
  late final List<_Photo> _photos = [
    for (final id in widget.fileIds) _Photo(id: id),
  ];

  /// An upload is still in flight.
  bool get uploading => _photos.any((p) => p.upload != null);

  /// A photo did not upload and is still on the form.
  bool get failed => _photos.any((p) => p.failed);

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

  List<String> get _ids => [
    for (final p in _photos)
      if (p.id != null) p.id!,
  ];

  void _emit() => widget.onChanged(_ids);

  void _start(_Photo photo) {
    setState(() => photo.failed = false);
    final repo = ref.read(filesRepositoryProvider);
    photo.upload = repo
        .upload(photo.bytes!, kind: FileKind.splitPhoto)
        .then<void>(
          (id) => photo.id = id,
          onError: (Object _) => photo.failed = true,
        )
        .whenComplete(() {
          photo.upload = null;
          if (!mounted) return;
          setState(() {});
          if (photo.id != null && _photos.contains(photo)) _emit();
        });
  }

  Future<void> _add() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final message = AppLocalizations.of(context).splitsPhotoPickFailed;
    final Uint8List? bytes;
    try {
      bytes = await ref.read(photoPickerProvider)(context, square: false);
    } on Object {
      if (messenger != null && mounted) showFincySnack(messenger, message);
      return;
    }
    if (bytes == null || !mounted || _photos.length >= SplitsTokens.maxPhotos) {
      return;
    }
    final photo = _Photo(bytes: bytes);
    setState(() => _photos.add(photo));
    _start(photo);
  }

  void _remove(_Photo photo) {
    setState(() => _photos.remove(photo));
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: Space.s8,
      runSpacing: Space.s8,
      children: [
        for (final p in _photos)
          _Thumb(
            key: ObjectKey(p),
            photo: p,
            onRemove: () => _remove(p),
            onRetry: () => _start(p),
          ),
        if (_photos.length < SplitsTokens.maxPhotos)
          Semantics(
            button: true,
            label: l10n.splitsPhotoAdd,
            child: InkWell(
              key: const ValueKey('photo-add'),
              onTap: _add,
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
      ],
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
    return SizedBox(
      width: SplitsTokens.photoThumb,
      height: SplitsTokens.photoThumb,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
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
            top: SplitsTokens.photoBadgeInset,
            right: SplitsTokens.photoBadgeInset,
            child: IconButton(
              key: const ValueKey('photo-remove'),
              tooltip: l10n.splitsPhotoRemove,
              iconSize: SplitsTokens.photoBadgeIcon,
              padding: EdgeInsets.zero,
              style: IconButton.styleFrom(
                minimumSize: const Size.square(SplitsTokens.photoBadge),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                backgroundColor: scheme.surface,
                foregroundColor: scheme.onSurface,
              ),
              icon: const Icon(Icons.close_rounded),
              onPressed: onRemove,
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
    final bytes = ref.watch(fileBytesProvider(id)).value;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.splitsPhotoClose,
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Center(
        child: bytes == null
            ? const CircularProgressIndicator()
            : InteractiveViewer(
                key: const ValueKey('photo-viewer'),
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
      ),
    );
  }
}
