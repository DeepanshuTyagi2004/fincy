import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/dealt.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/cover_card.dart';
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

  /// Takes [photo] off; returns where it was, for an undo.
  int _remove(_Photo photo) {
    final at = _photos.indexOf(photo);
    _photos.remove(photo);
    _notify();
    return at;
  }

  void _restore(_Photo photo, int at) {
    if (_disposed || full || _photos.contains(photo)) return;
    _photos.insert(at.clamp(0, _photos.length), photo);
    _notify();
  }

  /// Moves [photo] to the front: the one shown on the split.
  void _makeFirst(_Photo photo) {
    if (!_photos.remove(photo)) return;
    _photos.insert(0, photo);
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

Future<void> _addPhoto(
  BuildContext context,
  WidgetRef ref,
  SplitPhotosController controller,
) async {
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
  if (bytes == null) return;
  controller.add(bytes, repo);
  // An Undo offered for a removed photo may have no room left now.
  messenger?.hideCurrentSnackBar();
}

void _removeWithUndo(
  BuildContext context,
  SplitPhotosController controller,
  _Photo photo,
) {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final at = controller._remove(photo);
  if (messenger == null) return;
  showFincySnack(
    messenger,
    l10n.splitsPhotoRemoved,
    actionLabel: l10n.settleUndo,
    onAction: () => controller._restore(photo, at),
  );
}

/// The photos of a split being written: up to [SplitsTokens.maxPhotos] thumbs,
/// an add tile (gone at the limit) and an x on each thumb. A pick uploads at
/// once with a progress ring; a failed upload shows a retry icon (tap the
/// thumb). All state is in the [controller].
class SplitPhotosRow extends ConsumerWidget {
  const SplitPhotosRow({super.key, required this.controller});

  final SplitPhotosController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Wrap(
        spacing: Space.s8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final p in controller._photos)
            _Thumb(
              key: ObjectKey(p),
              photo: p,
              onRemove: () => _removeWithUndo(context, controller, p),
              onOpen: () => _openViewer(
                context,
                controller,
                controller._photos.indexOf(p),
                editable: true,
              ),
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
                  onTap: () => _addPhoto(context, ref, controller),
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
                      color: context.fincyColors.soft,
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: SplitsTokens.photoOverhang),
            child: Text(
              controller._photos.isEmpty
                  ? l10n.splitsPhotoUpTo(SplitsTokens.maxPhotos)
                  : l10n.splitsPhotoCount(
                      controller._photos.length,
                      SplitsTokens.maxPhotos,
                    ),
              style: FincyType.s.copyWith(color: context.fincyColors.soft),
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
    required this.onOpen,
  });

  final _Photo photo;
  final VoidCallback onOpen;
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
              ColoredBox(color: colors.raised)
            else
              Image.memory(
                bytes,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => ColoredBox(color: colors.raised),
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
                : working
                ? tile
                : Semantics(
                    button: true,
                    label: l10n.splitsPhotoOpen,
                    child: InkWell(
                      key: const ValueKey('photo-open'),
                      onTap: onOpen,
                      child: tile,
                    ),
                  ),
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

/// A split's photos, read only: the first as a card, the others as thumbs;
/// each opens full screen.
class SplitPhotoStrip extends StatelessWidget {
  const SplitPhotoStrip({super.key, required this.fileIds});

  final List<String> fileIds;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget open(int i, Widget child) => Semantics(
      button: true,
      label: l10n.splitsPhotoOpen,
      child: InkWell(
        key: ValueKey('photo-thumb-${fileIds[i]}'),
        borderRadius: BorderRadius.circular(Radii.small),
        onTap: () => showPhotoViewer(context, fileIds, i),
        child: child,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (fileIds.isNotEmpty)
          open(
            0,
            _PhotoImage(
              photo: _Photo(id: fileIds.first),
              width: double.infinity,
              height: SplitsTokens.settingsCover,
            ),
          ),
        if (fileIds.length > 1) ...[
          const SizedBox(height: Space.s8),
          Wrap(
            spacing: Space.s8,
            runSpacing: Space.s8,
            children: [
              for (var i = 1; i < fileIds.length; i++)
                open(i, _PhotoImage(photo: _Photo(id: fileIds[i]))),
            ],
          ),
        ],
      ],
    );
  }
}

class _PhotoImage extends ConsumerWidget {
  const _PhotoImage({
    required this.photo,
    this.width = SplitsTokens.photoThumb,
    this.height = SplitsTokens.photoThumb,
  });

  final _Photo photo;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.fincyColors;
    final id = photo.id;
    final bytes =
        photo.bytes ??
        (id == null ? null : ref.watch(fileBytesProvider(id)).value);
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.small),
      child: SizedBox(
        width: width,
        height: height,
        child: bytes == null
            ? ColoredBox(color: colors.raised)
            : Image.memory(
                bytes,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => ColoredBox(color: colors.raised),
              ),
      ),
    );
  }
}

/// A saved split's photos full screen, read only, starting at [initial].
Future<void> showPhotoViewer(
  BuildContext context,
  List<String> fileIds,
  int initial,
) => _openViewer(
  context,
  SplitPhotosController(fileIds),
  initial,
  editable: false,
);

/// The photos full screen, one page each: swipe or use the arrows and
/// thumbnails, pinch or double tap to zoom. When [editable] a photo can be
/// made the first, removed (with Undo) and more added.
Future<void> _openViewer(
  BuildContext context,
  SplitPhotosController controller,
  int initial, {
  required bool editable,
}) {
  final scope = ProviderScope.containerOf(context);
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => UncontrolledProviderScope(
        container: scope,
        child: _PhotoViewer(
          controller: controller,
          initial: initial,
          editable: editable,
        ),
      ),
    ),
  );
}

class _PhotoViewer extends ConsumerStatefulWidget {
  const _PhotoViewer({
    required this.controller,
    required this.initial,
    required this.editable,
  });

  final SplitPhotosController controller;
  final int initial;
  final bool editable;

  @override
  ConsumerState<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends ConsumerState<_PhotoViewer> {
  late final _pages = PageController(initialPage: widget.initial);
  late int _at = widget.initial;

  /// A zoomed photo pans instead of turning the page.
  bool _zoomed = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _show(int index) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(index);
    } else {
      _pages.animateToPage(
        index,
        duration: FincyDurations.m,
        curve: FincyCurves.standard,
      );
    }
  }

  void _remove(_Photo photo) {
    _removeWithUndo(context, widget.controller, photo);
    final left = widget.controller._photos.length;
    if (left == 0) return Navigator.of(context).pop();
    if (_at >= left) setState(() => _at = left - 1);
  }

  void _makeFirst(_Photo photo) {
    widget.controller._makeFirst(photo);
    setState(() => _at = 0);
    _pages.jumpToPage(0);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: CoverCard(
          pigment: ref.dealt('photo-view').pigment,
          child: ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) => _body(context, l10n),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, AppLocalizations l10n) {
    final colors = context.fincyColors;
    final photos = widget.controller._photos;
    final at = _at.clamp(0, photos.isEmpty ? 0 : photos.length - 1);
    final many = photos.length > 1;
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: l10n.splitsPhotoClose,
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(l10n.splitsPhotoTitle, style: FincyType.body),
              ),
            ),
          ],
        ),
        Expanded(
          child: PageView.builder(
            controller: _pages,
            physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
            itemCount: photos.length,
            onPageChanged: (i) => setState(() {
              _at = i;
              _zoomed = false;
            }),
            itemBuilder: (_, i) => _ViewerPage(
              key: ObjectKey(photos[i]),
              photo: photos[i],
              onZoomed: (z) {
                if (z != _zoomed) setState(() => _zoomed = z);
              },
            ),
          ),
        ),
        if (many)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                key: const ValueKey('photo-prev'),
                tooltip: l10n.splitsPhotoPrevious,
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: at > 0 ? () => _show(at - 1) : null,
              ),
              Text(
                l10n.splitsPhotoPosition(at + 1, photos.length),
                style: FincyType.p.copyWith(color: colors.soft),
              ),
              IconButton(
                key: const ValueKey('photo-next'),
                tooltip: l10n.splitsPhotoNext,
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: at < photos.length - 1 ? () => _show(at + 1) : null,
              ),
            ],
          ),
        if (many || (widget.editable && !widget.controller.full))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s12),
            child: Wrap(
              spacing: Space.s8,
              runSpacing: Space.s8,
              children: [
                if (many)
                  for (final (i, photo) in photos.indexed)
                    Semantics(
                      button: true,
                      selected: i == at,
                      label: l10n.splitsPhotoPosition(i + 1, photos.length),
                      child: InkWell(
                        key: ValueKey('photo-strip-$i'),
                        onTap: () => _show(i),
                        child: DecoratedBox(
                          position: DecorationPosition.foreground,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(Radii.small),
                            border: i == at
                                ? Border.all(
                                    color: colors.text,
                                    width: SplitsTokens.selectStroke,
                                  )
                                : null,
                          ),
                          child: _PhotoImage(photo: photo),
                        ),
                      ),
                    ),
                if (widget.editable && !widget.controller.full)
                  IconButton(
                    key: const ValueKey('photo-viewer-add'),
                    tooltip: l10n.splitsPhotoAdd,
                    iconSize: Space.s32,
                    icon: const Icon(Icons.add_rounded),
                    onPressed: () => _addPhoto(context, ref, widget.controller),
                  ),
              ],
            ),
          ),
        if (widget.editable && photos.isNotEmpty)
          Row(
            children: [
              Expanded(
                child: at == 0
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l10n.splitsPhotoFirst, style: FincyType.body),
                          Text(l10n.splitsPhotoShown, style: FincyType.s),
                        ],
                      )
                    : Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton(
                          key: const ValueKey('photo-make-first'),
                          onPressed: () => _makeFirst(photos[at]),
                          child: Text(l10n.splitsPhotoMakeFirst),
                        ),
                      ),
              ),
              IconButton(
                key: const ValueKey('photo-viewer-remove'),
                tooltip: l10n.splitsPhotoRemove,
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => _remove(photos[at]),
              ),
            ],
          ),
      ],
    );
  }
}

class _ViewerPage extends ConsumerStatefulWidget {
  const _ViewerPage({super.key, required this.photo, required this.onZoomed});

  final _Photo photo;
  final ValueChanged<bool> onZoomed;

  @override
  ConsumerState<_ViewerPage> createState() => _ViewerPageState();
}

class _ViewerPageState extends ConsumerState<_ViewerPage> {
  static const double _zoom = 2.5;
  final _transform = TransformationController();
  Offset _tapped = Offset.zero;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  bool get _isZoomed => _transform.value.getMaxScaleOnAxis() > 1;

  /// Zooms on the tapped point, or back out.
  void _toggle() {
    _transform.value = _isZoomed
        ? Matrix4.identity()
        : (Matrix4.identity()
            ..translateByDouble(
              -_tapped.dx * (_zoom - 1),
              -_tapped.dy * (_zoom - 1),
              0,
              1,
            )
            ..scaleByDouble(_zoom, _zoom, _zoom, 1));
    widget.onZoomed(_isZoomed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // A photo just picked is shown from memory.
    final id = widget.photo.id;
    final file = widget.photo.bytes != null || id == null
        ? null
        : ref.watch(fileBytesProvider(id));
    final bytes = widget.photo.bytes ?? file?.value;
    return Center(
      child: file?.hasError ?? false
          ? ErrorState(
              title: l10n.splitsErrorTitle,
              message: l10n.splitsErrorMessage,
              actionLabel: l10n.splitsErrorRetry,
              onAction: () => ref.invalidate(fileBytesProvider(id!)),
            )
          : bytes == null
          ? const CircularProgressIndicator()
          : GestureDetector(
              onDoubleTapDown: (d) => _tapped = d.localPosition,
              onDoubleTap: _toggle,
              child: InteractiveViewer(
                key: const ValueKey('photo-viewer'),
                transformationController: _transform,
                onInteractionEnd: (_) => widget.onZoomed(_isZoomed),
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
    );
  }
}
