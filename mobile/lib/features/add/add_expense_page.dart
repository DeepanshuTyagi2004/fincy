import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/categories.dart';
import '../../app/category_order.dart';
import '../../app/format.dart';
import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/home_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/dot_matrix.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/screen_header.dart';
import '../categories/category_editor.dart';
import '../shell/fincy_snack.dart';
import '../../widgets/fincy_card.dart';

const _paisePerRupee = 100;

/// Adds an expense by hand: amount on the keypad, a category, Save. The entry
/// goes through the engine like any other and is dated now (IST).
class AddExpensePage extends ConsumerStatefulWidget {
  const AddExpensePage({super.key});

  @override
  ConsumerState<AddExpensePage> createState() => _AddExpensePageState();
}

class _AddExpensePageState extends ConsumerState<AddExpensePage> {
  /// Whole rupees typed so far, no leading zeros.
  String _digits = '';
  String _category = kCategories.first;
  bool _saving = false;

  void _type(String keys) {
    final next = (_digits + keys).replaceFirst(RegExp(r'^0+'), '');
    if (next.length > AddTokens.maxRupeeDigits) return;
    HapticFeedback.selectionClick();
    setState(() => _digits = next);
  }

  void _backspace() {
    if (_digits.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _digits = _digits.substring(0, _digits.length - 1));
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final amount = Paise(int.parse(_digits) * _paisePerRupee);
    final label = categoryLabel(l10n, _category);
    setState(() => _saving = true);
    try {
      await ref
          .read(engineProvider)
          .addManualExpense(
            amount: amount,
            occurredAt: ref.read(nowProvider),
            label: label,
            category: _category,
          );
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      showFincySnack(messenger, l10n.addSaveFailed);
      return;
    }
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(Routes.home);
    }
    // After leaving: the snack lifts for the page it shows on (Home's nav).
    showFincySnack(messenger, l10n.addSaved(formatRupees(amount)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final empty = _digits.isEmpty;
    final shown = formatRupees(
      Paise((empty ? 0 : int.parse(_digits)) * _paisePerRupee),
    ).replaceFirst('₹', '');

    return FincyScaffold(
      body: Column(
        children: [
          FincyScreenHeader(title: l10n.addTitle),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: Space.screen),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Semantics(
                                container: true,
                                label: l10n.addAmountLabel,
                                value: l10n.addAmountValue(shown),
                                excludeSemantics: true,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '₹',
                                      style: Theme.of(context)
                                          .textTheme
                                          .displaySmall!
                                          .copyWith(color: colors.text2),
                                    ),
                                    const SizedBox(width: Space.s12),
                                    Flexible(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: DotMatrix.digits(
                                          shown,
                                          on: empty ? colors.text3 : null,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: Space.s8),
                                    SizedBox(
                                      width: AddTokens.caretWidth,
                                      height: AddTokens.caretHeight,
                                      child: ColoredBox(color: colors.accent),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: Space.s12),
                              // The entry is dated now, on the IST calendar.
                              Text(
                                l10n.addWhen(
                                  formatIstDate(ref.watch(nowProvider)),
                                ),
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall!
                                    .copyWith(color: colors.text2),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: Space.s16),
                        _CategoryChips(
                          selected: _category,
                          onChanged: (c) => setState(() => _category = c),
                        ),
                        const SizedBox(height: Space.s16),
                        _Keypad(
                          onKeys: _type,
                          onBackspace: _backspace,
                          backspaceLabel: l10n.addBackspace,
                        ),
                        const SizedBox(height: Space.s16),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          FincyBottomBar(
            child: Padding(
              padding: EdgeInsets.only(
                left: Space.screen,
                right: Space.screen,
                bottom: Space.s16 + MediaQuery.paddingOf(context).bottom,
              ),
              child: FincyButton(
                key: const ValueKey('add-save'),
                label: _saving ? l10n.addSaving : l10n.addSave,
                busy: _saving,
                onPressed: empty || _digits == '0' ? null : _save,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChips extends ConsumerWidget {
  const _CategoryChips({required this.selected, required this.onChanged});

  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final categories = customFirst(ref.watch(categoryOrderProvider));
    return Semantics(
      label: l10n.addCategoryLabel,
      container: true,
      child: SizedBox(
        height: Space.minTarget,
        // Bleeds to the screen edge like the prototype's scrolling chip row.
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          itemCount: categories.length + 1,
          separatorBuilder: (_, _) => const SizedBox(width: Space.s8),
          itemBuilder: (context, i) {
            if (i == categories.length) {
              return Semantics(
                button: true,
                excludeSemantics: true,
                label: l10n.categoryNew,
                child: FincyCard(
                  key: const ValueKey('add-cat-new'),
                  radius: Radii.pill,
                  onTap: () async {
                    final made = await showCategoryEditor(context);
                    if (made != null && context.mounted) onChanged(made.id);
                  },
                  child: Center(
                    widthFactor: 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Space.s16,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.add_rounded,
                            size: Sizes.tileIcon,
                            color: colors.text,
                          ),
                          const SizedBox(width: Space.s4),
                          Text(
                            l10n.categoryNew,
                            style: text.titleSmall!.copyWith(
                              color: colors.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }
            final category = categories[i];
            final on = category == selected;
            return Semantics(
              button: true,
              selected: on,
              excludeSemantics: true,
              label: categoryLabel(l10n, category),
              child: FincyCard(
                key: ValueKey('add-cat-$category'),
                radius: Radii.pill,
                selected: on,
                onTap: () => onChanged(category),
                child: Center(
                  widthFactor: 1,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.s16),
                    child: Text(
                      categoryLabel(l10n, category),
                      style: text.titleSmall!.copyWith(color: colors.text),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({
    required this.onKeys,
    required this.onBackspace,
    required this.backspaceLabel,
  });

  final ValueChanged<String> onKeys;
  final VoidCallback onBackspace;
  final String backspaceLabel;

  @override
  Widget build(BuildContext context) {
    Widget key(String label) => _Key(
      key: ValueKey('key-$label'),
      semantics: label,
      onTap: () => onKeys(label),
      child: Text(label, style: Theme.of(context).textTheme.titleLarge),
    );
    final rows = [
      [key('1'), key('2'), key('3')],
      [key('4'), key('5'), key('6')],
      [key('7'), key('8'), key('9')],
      [
        key('00'),
        key('0'),
        _Key(
          key: const ValueKey('key-back'),
          semantics: backspaceLabel,
          onTap: onBackspace,
          child: const Icon(Icons.backspace_outlined),
        ),
      ],
    ];
    return Column(
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) const SizedBox(height: Space.s8),
          Row(
            children: [
              for (var c = 0; c < rows[r].length; c++) ...[
                if (c > 0) const SizedBox(width: Space.s8),
                Expanded(child: rows[r][c]),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({
    super.key,
    required this.semantics,
    required this.onTap,
    required this.child,
  });

  final String semantics;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: FincyCard(
        radius: Radii.card,
        onTap: onTap,
        child: SizedBox(
          height: AddTokens.keyHeight,
          child: Center(child: child),
        ),
      ),
    );
  }
}
