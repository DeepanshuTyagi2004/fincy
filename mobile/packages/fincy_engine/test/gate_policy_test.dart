import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final policy = GatePolicy.fromBundle(loadBundle());

  test('admits every fixture exactly as gate_fixtures.json says', () {
    final fixtures =
        (jsonDecode(
                  File(
                    '../../assets/parser/gate_fixtures.json',
                  ).readAsStringSync(),
                )
                as List<Object?>)
            .cast<Map<String, Object?>>();
    expect(fixtures.length, greaterThanOrEqualTo(8));
    for (final f in fixtures) {
      expect(
        policy.admits(f['sender']! as String, RawText(f['body']! as String)),
        f['admit'],
        reason: f['name']! as String,
      );
    }
  });

  test("toWire carries the bundle's patterns", () {
    final bundle = loadBundle();
    final wire = policy.toWire();
    expect(wire.senderPattern, bundle.bankSender.pattern);
    expect(wire.currencyPattern, bundle.currency.pattern);
    expect(wire.credentialPatterns, [for (final p in bundle.otp) p.pattern]);
  });

  test('engine exposes gatePolicy', () async {
    final engine = await FincyEngine.open(
      executor: NativeDatabase.memory(),
      parserBundleJson: bundleJson(),
      fingerprintKey: List.filled(32, 1),
    );
    expect(
      engine.gatePolicy.admits('AD-HDFCBK', RawText('Rs.10 debited')),
      isTrue,
    );
  });
}
