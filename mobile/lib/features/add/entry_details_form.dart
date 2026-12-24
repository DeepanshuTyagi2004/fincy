import 'package:flutter/material.dart';

import '../../app/theme/home_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';

/// Longest name and note an entry takes.
const _maxName = 40;
const _maxNote = 200;

/// The optional words on a hand-added entry, trimmed; empty when not given.
typedef EntryDetails = ({String name, String note});

/// The name and note of an entry, or with [named] false the note alone (a
/// payment the bank named). Done hands both back; dismissing the sheet keeps
/// what was there.
class EntryDetailsForm extends StatefulWidget {
  const EntryDetailsForm({super.key, required this.details, this.named = true});

  final EntryDetails details;
  final bool named;

  @override
  State<EntryDetailsForm> createState() => _EntryDetailsFormState();
}

class _EntryDetailsFormState extends State<EntryDetailsForm> {
  late final _name = TextEditingController(text: widget.details.name);
  late final _note = TextEditingController(text: widget.details.note);

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.named)
          TextField(
            key: const ValueKey('add-name'),
            controller: _name,
            autofocus: true,
            maxLength: _maxName,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(labelText: l10n.addNameLabel),
          ),
        TextField(
          key: const ValueKey('add-note'),
          controller: _note,
          autofocus: !widget.named,
          maxLength: _maxNote,
          minLines: 1,
          maxLines: AddTokens.noteLines,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: l10n.addNoteLabel),
        ),
        const SizedBox(height: Space.s8),
        FincyButton(
          key: const ValueKey('add-details-done'),
          label: l10n.addDetailsDone,
          onPressed: () => Navigator.pop(context, (
            name: _name.text.trim(),
            note: _note.text.trim(),
          )),
        ),
      ],
    );
  }
}
