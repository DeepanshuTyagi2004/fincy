import 'dart:async';

import 'package:fincy/app/catch_up.dart';
import 'package:fincy/app/refresh_actions.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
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

const _started = "Re-reading all your messages. Numbers update when it's done.";
const _tooSoon =
    'Everything was re-read a few minutes ago. Checked for new messages.';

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

  testWidgets('started shows its note before the reads settle', (tester) async {
    await open(tester);
    fake.decide!(HardRefreshResult.started);
    await tester.pump();
    expect(fake.end.isCompleted, isFalse);
    expect(find.text(_started), findsOneWidget);
  });

  testWidgets('too soon shows its own note', (tester) async {
    await open(tester);
    fake.decide!(HardRefreshResult.tooSoon);
    await tester.pump();
    expect(find.text(_tooSoon), findsOneWidget);
    expect(find.text(_started), findsNothing);
  });

  testWidgets('not allowed shows nothing', (tester) async {
    await open(tester);
    fake.decide!(HardRefreshResult.notAllowed);
    await tester.pump();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a screen gone before the answer is safe', (tester) async {
    await open(tester);
    shown.value = false;
    await tester.pump();
    fake.decide!(HardRefreshResult.started);
    await tester.pump();
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no messenger above the context shows nothing', (tester) async {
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
