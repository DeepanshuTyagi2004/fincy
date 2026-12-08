import 'package:fincy/platform/contract.g.dart';
import 'package:fincy/platform/upi_handoff.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_host_api.dart';

void main() {
  const uri = 'upi://pay?pa=shop@okbank&pn=Shop%20One&am=10.00';

  test('open passes the uri unchanged and reports an app took it', () async {
    final host = FakeHostApi();
    expect(await UpiHandoff(host).open(uri), isTrue);
    expect(host.upiUris, [uri]);
  });

  test('open is false when the phone has no UPI app', () async {
    final host = FakeHostApi()..upiResult = OpenUpiResultMsg.noUpiApp;
    expect(await UpiHandoff(host).open(uri), isFalse);
  });

  test('the launch route is handed out once', () async {
    final host = FakeHostApi()..launchRoute = '/scan';
    final handoff = UpiHandoff(host);
    expect(await handoff.consumeLaunchRoute(), '/scan');
    expect(await handoff.consumeLaunchRoute(), isNull);
  });
}
