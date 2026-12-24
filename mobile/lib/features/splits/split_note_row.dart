import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/splits_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/morph.dart';

/// Longest note a split takes.
const splitNoteMaxLength = 1000;

/// What the split was for. Shows "Add note" (or the note) as one line; a tap
/// opens an inline text field. [photos] (the split's photo thumbs) sit under
/// the note in the same card.
class SplitNoteRow extends StatefulWidget {
  const SplitNoteRow({
    super.key,
    required this.controller,
    this.onChanged,
    this.photos,
  });

  final TextEditingController controller;
  final VoidCallback? onChanged;
  final Widget? photos;

  @override
  State<SplitNoteRow> createState() => _SplitNoteRowState();
}

class _SplitNoteRowState extends State<SplitNoteRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final note = widget.controller.text.trim();
    return FincyCard(
      padding: FincyCard.inset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Morph(
            child: KeyedSubtree(
              key: ValueKey(_open),
              child: _open
                  ? TextField(
                      key: const ValueKey('split-note-field'),
                      controller: widget.controller,
                      autofocus: true,
                      maxLength: splitNoteMaxLength,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: l10n.splitsNoteLabel,
                        counterText: '',
                      ),
                      onChanged: (_) => widget.onChanged?.call(),
                    )
                  : InkWell(
                      key: const ValueKey('split-note-row'),
                      onTap: () => setState(() => _open = true),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: Space.minTarget,
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.notes_rounded),
                            const SizedBox(width: Space.s12),
                            Expanded(
                              child: Text(
                                note.isEmpty ? l10n.splitAddNote : note,
                                maxLines: SplitsTokens.noteMaxLines,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodyLarge!.copyWith(
                                  color: note.isEmpty
                                      ? colors.text2
                                      : colors.text,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
          if (widget.photos != null) ...[
            const SizedBox(height: Space.s12),
            Align(alignment: Alignment.centerLeft, child: widget.photos),
          ],
        ],
      ),
    );
  }
}
