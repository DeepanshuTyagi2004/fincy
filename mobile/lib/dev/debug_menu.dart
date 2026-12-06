import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';
import '../l10n/gen/app_localizations.dart';
import '../widgets/fincy_bottom_sheet.dart';
import '../widgets/fincy_button.dart';
import '../widgets/list_row.dart';
import 'sample_sms.dart';

/// Opens the debug menu. Call it only inside `if (kDebugMode)`.
Future<void> showDebugMenu(BuildContext context) => showFincyBottomSheet<void>(
  context,
  title: AppLocalizations.of(context).debugMenuTitle,
  builder: (_) => const DebugMenu(),
);

/// Debug-only actions: loads synthetic bank messages through the real engine
/// and shows the ingest report.
class DebugMenu extends ConsumerStatefulWidget {
  const DebugMenu({super.key});

  @override
  ConsumerState<DebugMenu> createState() => _DebugMenuState();
}

class _DebugMenuState extends ConsumerState<DebugMenu> {
  bool _loading = false;
  bool _failed = false;
  IngestReport? _report;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final engine = ref.read(engineProvider);
    final messages = sampleSms(ref.read(nowProvider));
    try {
      final report = await engine.ingest(messages);
      if (!mounted) return;
      setState(() {
        _report = report;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final report = _report;
    Widget count(int n) => Text('$n', style: text.titleMedium);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.screen),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FincyButton(
            label: _loading ? l10n.debugLoading : l10n.debugLoadSamples,
            icon: Icons.sms_outlined,
            onPressed: _loading ? null : _load,
          ),
          if (_failed) ...[
            const SizedBox(height: Space.s12),
            Text(
              l10n.debugError,
              style: text.bodyMedium!.copyWith(color: colors.text2),
            ),
          ],
          if (report != null) ...[
            const SizedBox(height: Space.s16),
            Text(l10n.debugReportTitle, style: text.titleMedium),
            ListRow(
              title: l10n.debugReportParsed,
              trailing: count(report.parsed),
            ),
            ListRow(
              title: l10n.debugReportDuplicates,
              trailing: count(report.duplicates),
            ),
            ListRow(
              title: l10n.debugReportNonFinancial,
              trailing: count(report.nonFinancial),
            ),
            ListRow(
              title: l10n.debugReportRejected,
              trailing: count(report.rejected),
            ),
            ListRow(
              title: l10n.debugReportUnknown,
              trailing: count(report.unknown),
            ),
          ],
          const SizedBox(height: Space.s16),
        ],
      ),
    );
  }
}
