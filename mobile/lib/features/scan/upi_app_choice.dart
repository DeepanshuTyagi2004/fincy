import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart' show keyStoreProvider;
import '../../app/scan_to_pay.dart' show upiHandoffProvider;
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../platform/upi_handoff.dart';
import '../../widgets/fincy_bottom_sheet.dart';
import '../../widgets/list_search.dart';

const _upiAppKey = 'scan_upi_app';

/// The UPI app Scan to pay opens, as a package name; null until the user has
/// picked one. A read that fails counts as none: the picker asks again.
class DefaultUpiAppNotifier extends AsyncNotifier<String?> {
  @override
  Future<String?> build() async {
    try {
      final bytes = await ref.read(keyStoreProvider).read(_upiAppKey);
      final name = bytes == null
          ? ''
          : utf8.decode(bytes, allowMalformed: true);
      return name.isEmpty ? null : name;
    } on Object {
      return null;
    }
  }

  Future<void> set(String packageName) async {
    await ref
        .read(keyStoreProvider)
        .write(_upiAppKey, utf8.encode(packageName));
    state = AsyncData(packageName);
  }
}

final defaultUpiAppProvider =
    AsyncNotifierProvider<DefaultUpiAppNotifier, String?>(
      DefaultUpiAppNotifier.new,
    );

/// The UPI apps on the phone; empty when the phone cannot list them (iOS) or
/// the read fails.
final upiAppsProvider = FutureProvider.autoDispose<List<UpiApp>>((ref) async {
  try {
    return await ref.watch(upiHandoffProvider).apps();
  } on Object {
    return const [];
  }
});

/// Hands [uri] to the user's chosen UPI app. Opens the saved app when there is
/// one; when there is none, or it is gone or refuses, lists the installed apps,
/// asks, saves the choice and opens that. With no app to list (iOS) it hands
/// the URI to the system. False only when nothing could open it, or the user
/// closed the picker.
Future<bool> openUpiPayment(
  BuildContext context,
  WidgetRef ref,
  String uri,
) async {
  final handoff = ref.read(upiHandoffProvider);
  final saved = await ref.read(defaultUpiAppProvider.future);
  if (saved != null && await _tryOpen(handoff, uri, saved)) return true;
  final apps = await ref.read(upiAppsProvider.future);
  if (apps.isEmpty) return handoff.open(uri);
  if (!context.mounted) return false;
  final chosen = await showUpiAppPicker(context, apps, current: saved);
  if (chosen == null) return false;
  await _save(ref, chosen);
  return _tryOpen(handoff, uri, chosen);
}

/// A saved default that fails to open (gone, or the call throws) is not an
/// error: the caller asks again.
Future<bool> _tryOpen(UpiHandoff handoff, String uri, String package) async {
  try {
    return await handoff.open(uri, packageName: package);
  } on Object {
    return false;
  }
}

/// Keeps the choice; a failed save must not stop the payment.
Future<void> _save(WidgetRef ref, String package) async {
  try {
    await ref.read(defaultUpiAppProvider.notifier).set(package);
  } on Object {
    // The picker asks again next time.
  }
}

/// Asks which UPI app to pay with; the package name, or null when closed.
Future<String?> showUpiAppPicker(
  BuildContext context,
  List<UpiApp> apps, {
  String? current,
}) {
  final l10n = AppLocalizations.of(context);
  return showFincyBottomSheet<String>(
    context,
    title: l10n.upiPickerTitle,
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListSearch<UpiApp>(
          items: apps,
          text: (app) => app.label,
          builder: (context, shown) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final app in shown)
                _AppRow(
                  app: app,
                  selected: app.packageName == current,
                  onTap: () => Navigator.of(context).pop(app.packageName),
                ),
            ],
          ),
        ),
        const SizedBox(height: Space.s12),
        Text(
          l10n.upiPickerNote,
          style: Theme.of(
            context,
          ).textTheme.bodySmall!.copyWith(color: context.fincyColors.text3),
        ),
      ],
    ),
  );
}

class _AppRow extends StatelessWidget {
  const _AppRow({
    required this.app,
    required this.selected,
    required this.onTap,
  });

  final UpiApp app;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Semantics(
      button: true,
      selected: selected,
      label: app.label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s8),
            child: Row(
              children: [
                UpiAppIcon(app.icon),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Text(
                    app.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (selected) Icon(Icons.check_rounded, color: colors.text),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A UPI app's icon; a plain wallet glyph when the bytes do not decode.
class UpiAppIcon extends StatelessWidget {
  const UpiAppIcon(this.bytes, {super.key});

  final Uint8List bytes;

  @override
  Widget build(BuildContext context) {
    final glyph = Icon(
      Icons.account_balance_wallet_outlined,
      size: Sizes.tileIcon,
      color: context.fincyColors.text2,
    );
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.small),
        child: SizedBox.square(
          dimension: Sizes.upiIcon,
          child: Image.memory(
            bytes,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => Center(child: glyph),
          ),
        ),
      ),
    );
  }
}
