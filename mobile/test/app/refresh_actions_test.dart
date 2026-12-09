import 'dart:async';

import 'package:fincy/app/catch_up.dart';
import 'package:fincy/app/refresh_actions.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/app/theme/refresh_tokens.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/widgets/refresh_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A catch-up whose hard refresh decides when the test says, and ends when
/// [end] does.
class _FakeCatchUp extends CatchUp {
  _FakeCatchUp(super.ref);

  void Function(HardRefreshResult)? decide;
  final end = Completer<HardRefreshResult>();

  @override
  Future<HardRefreshResult> hardRefresh({
    void Function(HardRefreshResult)? onDecided,
  }) {
    decide = onDecided;
    return end.future;
  }
}

const _started = 'Re-reading all messages';
const _tooSoon = 'Up to date · checked for new messages';

void main() {
  late _FakeCatchUp fake;
  final shown = ValueNotifier<bool>(true);

  Future<void> open(WidgetTester tester) async {
    shown.value = true;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          catchUpProvider.overrideWith((ref) => fake = _FakeCatchUp(ref)),
        ],
        child: MaterialApp(
          theme: FincyTheme.dark(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ValueListenableBuilder<bool>(
              valueListenable: shown,
              builder: (context, on, _) => on
                  ? Consumer(
                      builder: (context, ref, _) => TextButton(
                        onPressed: () => hardRefreshWithNote(context, ref),
                        child: const Text('go'),
                      ),
                    )
                  : const SizedBox(),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump();
  }

  testWidgets('started shows the pill before the reads settle', (
    tester,
  ) async {
    await open(tester);
    fake.decide!(HardRefreshResult.started);
    await tester.pump();
    expect(fake.end.isCompleted, isFalse);
    expect(find.text(_started), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('the pill goes once the hard refresh has settled', (
    tester,
  ) async {
    await open(tester);
    fake.decide!(HardRefreshResult.started);
    await tester.pump();
    fake.end.complete(HardRefreshResult.started);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RefreshPill), findsNothing);
  });

  testWidgets('too soon shows its own note', (tester) async {
    await open(tester);
    fake.decide!(HardRefreshResult.tooSoon);
    await tester.pump();
    expect(find.text(_tooSoon), findsOneWidget);
    expect(find.text(_started), findsNothing);
    await tester.pump(RefreshTokens.pillDoneHold);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RefreshPill), findsNothing);
  });

  testWidgets('not allowed shows nothing', (tester) async {
    await open(tester);
    fake.decide!(HardRefreshResult.notAllowed);
    await tester.pump();
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(RefreshPill), findsNothing);
  });

  testWidgets('a screen gone before the answer is safe', (tester) async {
    await open(tester);
    shown.value = false;
    await tester.pump();
    fake.decide!(HardRefreshResult.started);
    await tester.pump();
    expect(find.byType(RefreshPill), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no overlay above the context shows nothing', (tester) async {
    late BuildContext inner;
    late WidgetRef innerRef;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          catchUpProvider.overrideWith((ref) => fake = _FakeCatchUp(ref)),
        ],
        child: Localizations(
          locale: const Locale('en'),
          delegates: AppLocalizations.localizationsDelegates,
          child: Consumer(
            builder: (context, ref, _) {
              inner = context;
              innerRef = ref;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    unawaited(hardRefreshWithNote(inner, innerRef));
    fake.decide!(HardRefreshResult.started);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
