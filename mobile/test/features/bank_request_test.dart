import 'package:fincy/features/banks/bank_request.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/profile_harness.dart';
import '../support/shell_harness.dart';

const _message =
    'Dear Customer, A/c XX3021 is debited by Rs.450.00 on 22-12-26 to '
    'SHARMA TEA. Ref 635698124410. -Nainital Bank';

final _field = find.byKey(const ValueKey('bank-sample-field'));
final _preview = find.byKey(const ValueKey('bank-sample-preview'));
final _include = find.byKey(const ValueKey('bank-sample-include'));

Future<ProfileRig> _open(WidgetTester tester, {required bool samples}) async {
  final rig = ProfileRig(FakeApi());
  rig.api.on('POST', '/v1/bank-requests', (_) => const FakeReply(204));
  final engine = await openEngine(tester);
  await rig.pump(
    tester,
    engine,
    location: '/banks/supported',
    overrides: [if (samples) bankSampleProvider.overrideWithValue(true)],
  );
  await tapText(tester, "My bank isn't listed");
  return rig;
}

Future<Object?> _send(WidgetTester tester, ProfileRig rig) async {
  await tester.enterText(find.byType(TextField).last, 'Nainital Bank');
  await tester.pump();
  await tester.ensureVisible(find.text('Send request'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Send request'));
  await tester.pumpAndSettle();
  return rig.api.requests
      .firstWhere((r) => r.path == '/v1/bank-requests')
      .body;
}

void main() {
  shellTest('without the build flag only the name is asked and sent', (
    tester,
  ) async {
    final rig = await _open(tester, samples: false);
    expect(_field, findsNothing);
    expect(find.text('What will be sent'), findsNothing);
    expect(await _send(tester, rig), {'bankName': 'Nainital Bank'});
  });

  shellTest('the preview is exactly what is sent, and only when ticked', (
    tester,
  ) async {
    final rig = await _open(tester, samples: true);
    await tester.enterText(_field, _message);
    await tester.pumpAndSettle();
    final shown = tester.widget<Text>(_preview).data!;
    expect(shown, isNot(contains(RegExp('[1-9@]'))));
    expect(shown, isNot(contains('SHARMA')));
    await tester.ensureVisible(_include);
    await tester.tap(_include);
    await tester.pumpAndSettle();
    expect(await _send(tester, rig), {
      'bankName': 'Nainital Bank',
      'sample': shown,
    });
  });

  shellTest('an unticked message is left out', (tester) async {
    final rig = await _open(tester, samples: true);
    await tester.enterText(_field, _message);
    await tester.pumpAndSettle();
    expect(await _send(tester, rig), {'bankName': 'Nainital Bank'});
  });

  shellTest('an edited message has to be ticked again', (tester) async {
    final rig = await _open(tester, samples: true);
    await tester.enterText(_field, _message);
    await tester.pumpAndSettle();
    await tester.ensureVisible(_include);
    await tester.tap(_include);
    await tester.pumpAndSettle();
    await tester.enterText(_field, '$_message again');
    await tester.pumpAndSettle();
    expect(await _send(tester, rig), {'bankName': 'Nainital Bank'});
  });

  shellTest('a code message is never offered', (tester) async {
    final rig = await _open(tester, samples: true);
    await tester.enterText(
      _field,
      '482913 is your OTP to log in. Do not share it.',
    );
    await tester.pumpAndSettle();
    expect(_include, findsNothing);
    expect(find.textContaining('cannot be sent'), findsOneWidget);
    expect(await _send(tester, rig), {'bankName': 'Nainital Bank'});
  });
}
