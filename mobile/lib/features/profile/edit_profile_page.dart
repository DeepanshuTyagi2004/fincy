import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/profile_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/list_row.dart';
import '../../widgets/reveal.dart';
import 'profile_frame.dart';
import 'profile_providers.dart';

/// Edit name and email; the phone number is fixed. Saves with `PATCH /v1/me`.
class EditProfilePage extends ConsumerWidget {
  const EditProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => asyncFrame(
    context,
    ref,
    title: AppLocalizations.of(context).editProfileTitle,
    provider: profileProvider,
    builder: (user) => _EditForm(user: user),
  );
}

/// The server's own rule (zod's `z.email()`), so it never refuses what passes.
final _emailRule = RegExp(
  r"^(?:[A-Za-z0-9_'+\-]+\.)*[A-Za-z0-9_'+\-]*[A-Za-z0-9_+-]@"
  r'(?:[A-Za-z0-9][A-Za-z0-9\-]*\.)+[A-Za-z]{2,}$',
);

class _EditForm extends ConsumerStatefulWidget {
  const _EditForm({required this.user});

  final UserProfile user;

  @override
  ConsumerState<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends ConsumerState<_EditForm> {
  late final _name = TextEditingController(text: widget.user.name);
  late final _email = TextEditingController(text: widget.user.email ?? '');
  bool _saving = false;
  bool _invalid = false;

  /// A failed save, shown right above the pinned Save button: a snackbar
  /// would cover it.
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final email = _email.text.trim();
    final bad =
        name.isEmpty || (email.isNotEmpty && !_emailRule.hasMatch(email));
    setState(() => _invalid = bad);
    if (bad) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final ok = await runGuarded(
      context,
      () => ref.read(profileProvider.notifier).save({
        'name': name,
        // Unchanged: left out. Emptied: null, which clears it. Never ''.
        if (email != (widget.user.email ?? ''))
          'email': email.isEmpty ? null : email,
      }),
      onError: (message) => _error = message,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    return ProfileFrame(
      title: l10n.editProfileTitle,
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Reveal(
            child: _error == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(bottom: Space.s8),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _error!,
                        key: const ValueKey('edit-profile-error'),
                        style: Theme.of(
                          context,
                        ).textTheme.bodyMedium!.copyWith(color: colors.error),
                      ),
                    ),
                  ),
          ),
          FincyButton(
            label: _saving ? l10n.editProfileSaving : l10n.editProfileSave,
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
      children: [
        TextField(
          controller: _name,
          maxLength: ProfileTokens.nameMaxLength,
          buildCounter: _noCounter,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: l10n.editProfileName,
            errorText: _invalid && _name.text.trim().isEmpty
                ? l10n.editProfileNameError
                : null,
          ),
        ),
        const SizedBox(height: Space.s16),
        TextField(
          controller: _email,
          maxLength: ProfileTokens.emailMaxLength,
          buildCounter: _noCounter,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            labelText: l10n.editProfileEmail,
            errorText:
                _invalid &&
                    _email.text.trim().isNotEmpty &&
                    !_emailRule.hasMatch(_email.text.trim())
                ? l10n.editProfileEmailError
                : null,
          ),
        ),
        if (widget.user.phone != null) ...[
          const SizedBox(height: Space.s24),
          ListRow(
            title: l10n.editProfilePhone,
            trailing: Text(displayPhone(widget.user.phone!)),
          ),
          Text(
            l10n.editProfilePhoneNote,
            style: Theme.of(
              context,
            ).textTheme.bodySmall!.copyWith(color: colors.soft),
          ),
        ],
      ],
    );
  }
}

Widget? _noCounter(
  BuildContext context, {
  required int currentLength,
  required bool isFocused,
  required int? maxLength,
}) => null;
