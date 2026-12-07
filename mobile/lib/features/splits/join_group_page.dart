import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/glass_panel.dart';
import 'invites.dart';
import 'splits_repository.dart';
import 'splits_widgets.dart';

/// Join a group with a code, full screen. The field takes upper case letters
/// and digits of the invite alphabet, 8 of them; a good code opens the group.
class JoinGroupPage extends ConsumerStatefulWidget {
  const JoinGroupPage({super.key});

  @override
  ConsumerState<JoinGroupPage> createState() => _JoinGroupPageState();
}

class _JoinGroupPageState extends ConsumerState<JoinGroupPage> {
  final _code = TextEditingController();
  InviteFailure? _failure;
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      final group = await ref
          .read(splitsRepositoryProvider)
          .joinByCode(_code.text);
      refreshSplits(ref);
      if (mounted) context.pushReplacement(Routes.groupOf(group.id));
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failure = inviteFailureOf(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final failure = _failure;
    return FincyScaffold(
      body: Column(
        children: [
          SplitsHeader(title: l10n.splitsJoinGroup),
          Expanded(
            child: PinnedBody(
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.splitsJoinTitle,
                      style: text.headlineLarge,
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  Text(
                    l10n.splitsJoinBody,
                    style: text.bodyLarge!.copyWith(color: colors.text2),
                  ),
                ],
              ),
              actions: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  GlassPanel(
                    padding: const EdgeInsets.all(Space.s16),
                    child: TextField(
                      controller: _code,
                      autofocus: true,
                      enabled: !_busy,
                      textAlign: TextAlign.center,
                      textCapitalization: TextCapitalization.characters,
                      autocorrect: false,
                      enableSuggestions: false,
                      maxLength: inviteCodeLength,
                      style: text.headlineMedium,
                      inputFormatters: const [InviteCodeFormatter()],
                      onChanged: (_) => setState(() => _failure = null),
                      decoration: InputDecoration(
                        labelText: l10n.splitsJoinField,
                        // Centred like the code typed under it.
                        floatingLabelAlignment: FloatingLabelAlignment.center,
                        counterText: '',
                      ),
                    ),
                  ),
                  if (failure != null) ...[
                    const SizedBox(height: Space.s12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        inviteFailureText(l10n, failure),
                        style: text.bodyMedium!.copyWith(color: colors.error),
                      ),
                    ),
                  ],
                  const SizedBox(height: Space.s16),
                  FincyButton(
                    label: l10n.splitsJoinAction,
                    onPressed: _busy || _code.text.length != inviteCodeLength
                        ? null
                        : _join,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
