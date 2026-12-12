import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_card.dart';

/// Longest note a split takes.
const splitNoteMaxLength = 1000;

/// What the split was for. Shows "Add note" (or the note) as one line; a tap
/// opens an inline text field. The photo half of this row comes later.
class SplitNoteRow extends StatefulWidget {
  const SplitNoteRow({super.key, required this.controller, this.onChanged});

  final TextEditingController controller;
  final VoidCallback? onChanged;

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
                constraints: const BoxConstraints(minHeight: Space.minTarget),
                child: Row(
                  children: [
                    const Icon(Icons.notes_rounded),
                    const SizedBox(width: Space.s12),
                    Expanded(
                      child: Text(
                        note.isEmpty ? l10n.splitAddNote : note,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyLarge!.copyWith(
                          color: note.isEmpty ? colors.text2 : colors.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
