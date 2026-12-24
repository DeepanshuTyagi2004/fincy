import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/dealt.dart';
import '../../app/theme/control_tokens.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/silk_tokens.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../widgets/silk.dart';
import 'files_repository.dart';

/// The bytes of one uploaded photo. A file never changes, so it is kept.
final fileBytesProvider = FutureProvider.family<Uint8List, String>(
  (ref, id) => ref.watch(filesRepositoryProvider).bytes(id),
  retry: (_, _) => null,
);

/// A group's picture: its photo, or its own silk (the colour dealt when the
/// group was made, else one worked out from its id) when it has none, while the
/// photo loads, or when it cannot load.
class GroupAvatar extends ConsumerWidget {
  const GroupAvatar({
    super.key,
    required this.groupId,
    this.photoFileId,
    required this.size,
  });

  final String groupId;
  final String? photoFileId;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ClipRRect(
    borderRadius: BorderRadius.circular(Radii.tile),
    child: SizedBox.square(
      dimension: size,
      child: GroupArt(groupId: groupId, photoFileId: photoFileId, small: true),
    ),
  );
}

/// What a group's card is painted with, filling its box: its photo under a
/// shade, else silk of its own colour flowing over near black. With [dealt] set
/// that colour is drawn (a group not made yet). [small] is a tile, where the
/// dark cloth would show no colour: bright silk covers it.
class GroupArt extends ConsumerWidget {
  const GroupArt({
    super.key,
    required this.groupId,
    this.photoFileId,
    this.dealt,
    this.small = false,
  });

  final String groupId;
  final String? photoFileId;
  final Dealt? dealt;
  final bool small;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pigment = (dealt ?? ref.groupDealt('group:$groupId')).pigment;
    final silk = small
        ? Silk(pigment: pigment, cover: true, animate: false)
        : Silk(
            pigment: pigment,
            flowing: true,
            ground: Pigments.groupGround(pigment),
            strength: SilkTokens.groupStrength,
          );
    final file = photoFileId;
    if (file == null) return silk;
    final bytes = ref.watch(fileBytesProvider(file)).value;
    if (bytes == null) return silk;
    final photo = Image.memory(
      bytes,
      key: const ValueKey('group-photo'),
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => silk,
    );
    if (small) return photo;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            SplitsTokens.coverShade.withValues(
              alpha: SplitsTokens.coverShadeTop,
            ),
            SplitsTokens.coverShade,
          ],
        ),
      ),
      child: photo,
    );
  }
}

/// A group's art as a card with white words on it, readable on its dark silk
/// and on a shaded photo. At least [height] tall; it grows
/// with its content.
class GroupCover extends StatelessWidget {
  const GroupCover({
    super.key,
    required this.art,
    required this.child,
    required this.height,
    this.width,
    this.radius = Radii.card,
  });

  /// Usually a [GroupArt].
  final Widget art;
  final Widget child;
  final double height;
  final double? width;
  final double radius;

  static const _ink = Pigments.onDeep;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: height,
        minWidth: width ?? double.infinity,
        maxWidth: width ?? double.infinity,
      ),
      child: Stack(
        alignment: Alignment.bottomLeft,
        children: [
          Positioned.fill(child: art),
          // The theme too: a Material under here sets its own text style from
          // it, which in paper is dark ink.
          Theme(
            data: Theme.of(context).copyWith(
              textTheme: Theme.of(
                context,
              ).textTheme.apply(bodyColor: _ink, displayColor: _ink),
            ),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: _ink),
              child: IconTheme.merge(
                data: const IconThemeData(color: _ink),
                child: child,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A button on the cover: white words on a shade, readable on any art.
class GroupCoverButton extends StatelessWidget {
  const GroupCoverButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onPressed,
    icon: Icon(icon, size: ControlTokens.smallIcon),
    label: Text(label),
    style: OutlinedButton.styleFrom(
      foregroundColor: Pigments.onDeep,
      backgroundColor: Pigments.onBright.withValues(
        alpha: SplitsTokens.coverButtonFill,
      ),
      side: const BorderSide(color: Pigments.onDeep),
      minimumSize: const Size(Space.minTarget, Space.minTarget),
    ),
  );
}

/// Who is in, on a group's cover: white faces overlapping. The names are read
/// elsewhere, so this is silent.
class CoverFaces extends StatelessWidget {
  const CoverFaces({super.key, required this.names});

  final List<String> names;

  static const double _size = 32;
  static const double _step = 24;

  @override
  Widget build(BuildContext context) {
    if (names.isEmpty) return const SizedBox(height: _size);
    return ExcludeSemantics(
      child: SizedBox(
        width: _size + _step * (names.length - 1),
        height: _size,
        child: Stack(
          children: [
            for (final (i, name) in names.indexed)
              PositionedDirectional(
                start: _step * i,
                child: _face(name.trim()),
              ),
          ],
        ),
      ),
    );
  }

  Widget _face(String name) => SizedBox.square(
    dimension: _size,
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Pigments.onDeep,
        border: Border.all(
          color: Pigments.onBright.withValues(
            alpha: SplitsTokens.coverFaceEdge,
          ),
        ),
      ),
      child: Center(
        child: MediaQuery.withNoTextScaling(
          child: Text(
            name.isEmpty ? '?' : name.characters.first.toUpperCase(),
            style: FincyType.s.copyWith(color: Pigments.onBright),
          ),
        ),
      ),
    ),
  );
}
