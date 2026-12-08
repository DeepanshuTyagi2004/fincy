import 'dart:convert';
import 'dart:io';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/parse/bundle.dart';

/// Raw text of the shipped parser bundle (path is relative to the package root).
String bundleJson() =>
    File('../../assets/parser/bundle.json').readAsStringSync();

/// Raw text of the shipped merchant directory.
String merchantsJson() =>
    File('../../assets/parser/merchants.json').readAsStringSync();

ParserBundle loadBundle() => ParserBundle.fromJson(bundleJson());

/// The synthetic SMS fixtures, each a map with `name`, `sender`, `body`,
/// `receivedAt`, optional `inboxId` and `expect`.
List<Map<String, Object?>> loadFixtures() =>
    (jsonDecode(File('test/fixtures/sms.json').readAsStringSync())
            as List<Object?>)
        .cast<Map<String, Object?>>();

IncomingSms smsFromFixture(
  Map<String, Object?> fixture, {
  String? sender,
  String? body,
  DateTime? receivedAt,
}) => IncomingSms(
  sender: sender ?? fixture['sender'] as String,
  body: RawText(body ?? fixture['body'] as String),
  receivedAt: receivedAt ?? DateTime.parse(fixture['receivedAt'] as String),
  inboxId: fixture['inboxId'] as int?,
);
