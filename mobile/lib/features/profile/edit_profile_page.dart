import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/orb_tokens.dart';
import '../../app/theme/profile_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/orb.dart';
import 'profile_frame.dart';
import 'profile_providers.dart';

/// Edit name, email and the orb's colour. Saves with `PATCH /v1/me`.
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

class _EditForm extends ConsumerStatefulWidget {
  const _EditForm({required this.user});

  final UserProfile user;

  @override
  ConsumerState<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends ConsumerState<_EditForm> {
  late final _name = TextEditingController(text: widget.user.name);
  late final _email = TextEditingController(text: widget.user.email ?? '');
  late OrbHue _hue = widget.user.orbHue;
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
    final bad = name.isEmpty || (email.isNotEmpty && !email.contains('@'));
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
        'orbHue': _hue.name,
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
    Widget hueSwatch(OrbHue hue) => Semantics(
      button: true,
      selected: hue == _hue,
      label: hue.name,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.pill),
        onTap: () => setState(() => _hue = hue),
        child: Container(
          width: Space.minTarget,
          height: Space.minTarget,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: hue == _hue
                  ? colors.accent
                  : colors.bg.withValues(alpha: 0),
            ),
          ),
          child: ExcludeSemantics(
            child: Orb(id: 'me', hue: hue, size: ProfileTokens.swatchOrb),
          ),
        ),
      ),
    );
    final hues = OrbHue.values;
    final perRow = (hues.length / 2).ceil();
    return ProfileFrame(
      title: l10n.editProfileTitle,
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null)
            Padding(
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
          FincyButton(
            label: _saving ? l10n.editProfileSaving : l10n.editProfileSave,
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
      children: [
        // With the keyboard up the hero gives its room to the fields, so the
        // one being typed in is not squeezed under the pinned Save. The slot
        // stays (an empty box), so the fields keep their place and focus.
        if (MediaQuery.viewInsetsOf(context).bottom > 0)
          const SizedBox.shrink()
        else
          PageHero(
            size: ProfileTokens.editRings,
            center: Orb(
              id: 'me',
              hue: _hue,
              size: ProfileTokens.editOrb,
              label: l10n.profileOrbLabel,
            ),
          ),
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
                    !_email.text.contains('@')
                ? l10n.editProfileEmailError
                : null,
          ),
        ),
        const SizedBox(height: Space.s24),
        Semantics(
          header: true,
          child: Text(
            l10n.editProfileOrbColour,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: Space.s8),
        for (var r = 0; r < 2; r++) ...[
          if (r > 0) const SizedBox(height: Space.s8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final hue in hues.skip(r * perRow).take(perRow))
                hueSwatch(hue),
            ],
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
