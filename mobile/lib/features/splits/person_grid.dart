import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';

/// One person in a grid of faces: the face, the name and a small line under it.
/// [selected] set draws a check on the orb (null: a plain, unchecked tile);
/// [dimmed] fades the whole tile; [dashed] puts a dashed ring round the orb
/// for someone who has not joined yet. A tile with [onTap] is a 48 dp target.
class PersonGridTile extends StatelessWidget {
  const PersonGridTile({
    super.key,
    required this.id,
    required this.name,
    this.hue,
    this.note,
    this.selected,
    this.dimmed = false,
    this.dashed = false,
    this.icon,
    this.semanticsLabel,
    this.onTap,
  });

  final String id;
  final String name;
  final String? hue;

  /// The line under the name: a tag, or what is owed.
  final String? note;
  final bool? selected;
  final bool dimmed;
  final bool dashed;

  /// In the orb in place of the initial.
  final IconData? icon;

  /// What a screen reader says in place of the name and note.
  final String? semanticsLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    const ring = SplitsTokens.gridRingGap;
    const box = SplitsTokens.gridOrb + 2 * ring;
    final tile = SizedBox(
      width: SplitsTokens.gridTileWidth,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: box,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (dashed)
                    Positioned.fill(
                      child: CustomPaint(painter: _DashedRing(colors.rgLine)),
                    ),
                  ExcludeSemantics(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: (selected ?? false)
                            ? colors.text
                            : colors.surface2,
                      ),
                      child: SizedBox.square(
                        dimension: SplitsTokens.gridOrb,
                        child: Center(
                          child: icon != null
                              ? Icon(icon, color: colors.text)
                              : MediaQuery.withNoTextScaling(
                                  child: Text(
                                    _initial,
                                    style: FincyType.heading.copyWith(
                                      color: (selected ?? false)
                                          ? colors.page
                                          : colors.text,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                  if (selected ?? false)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.accent,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colors.surface,
                            width: SplitsTokens.gridCheckBorder,
                          ),
                        ),
                        child: Icon(
                          Icons.check_rounded,
                          size: SplitsTokens.gridCheck,
                          color: colors.onAccent,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: Space.s4),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: text.labelLarge,
            ),
            if (note != null)
              Text(
                note!,
                maxLines: SplitsTokens.gridNoteLines,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: text.labelSmall!.copyWith(color: colors.text2),
              ),
          ],
        ),
      ),
    );
    final faded = dimmed
        ? Opacity(opacity: SplitsTokens.dimmed, child: tile)
        : tile;
    if (onTap == null) {
      return Semantics(
        label: _label(),
        child: ExcludeSemantics(child: faded),
      );
    }
    return Semantics(
      button: true,
      selected: selected,
      label: _label(),
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.tile),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Space.minTarget),
            child: faded,
          ),
        ),
      ),
    );
  }

  String get _initial {
    final trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
  }

  String _label() => semanticsLabel ?? (note == null ? name : '$name, $note');
}

/// A wrapped grid of [PersonGridTile]s.
class PersonGrid extends StatelessWidget {
  const PersonGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: Space.s8, runSpacing: Space.s8, children: children);
}

/// A round outline tile with an icon and a label, for the Add person flows.
class AddTile extends StatelessWidget {
  const AddTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.tile),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Space.minTarget),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.s16,
                vertical: Space.s12,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: Sizes.tileIcon, color: colors.accent),
                  const SizedBox(width: Space.s8),
                  Flexible(child: Text(label, style: text.labelLarge)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRing extends CustomPainter {
  const _DashedRing(this.color);

  final Color color;

  static const _dashes = 24;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final rect = (Offset.zero & size).deflate(1);
    const step = 2 * math.pi / _dashes;
    for (var i = 0; i < _dashes; i++) {
      canvas.drawArc(rect, i * step, step * .55, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedRing old) => old.color != color;
}
