import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy_engine/src/classify/shop_words.dart';
import 'package:fincy_engine/src/parse/bundle.dart';

/// Raw text of the shipped parser bundle (path is relative to the package root).
String bundleJson() =>
    File('../../assets/parser/bundle.json').readAsStringSync();

/// Raw text of the shipped merchant directory.
String merchantsJson() =>
    File('../../assets/parser/merchants.json').readAsStringSync();

/// Raw text of the shipped shop-word library.
String shopWordsJson() =>
    File('../../assets/parser/shop_words.json').readAsStringSync();

/// The shipped shop-word library, parsed.
ShopWords loadShopWords() => ShopWords.fromJson(shopWordsJson());

ParserBundle loadBundle() => ParserBundle.fromJson(bundleJson());

/// The synthetic SMS fixtures, each a map with `name`, `sender`, `body`,
/// `receivedAt`, optional `inboxId` and `expect`.
List<Map<String, Object?>> loadFixtures() => _fixtures('sms.json');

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

/// Opens an engine on a fresh in-memory database with the shipped bundle.
/// A zero [fullClassifyDelay] (the default here) keeps every classify full;
/// the two-tier tests pass a delay.
Future<FincyEngine> openTestEngine({
  Duration fullClassifyDelay = Duration.zero,
}) => FincyEngine.open(
  fullClassifyDelay: fullClassifyDelay,
  executor: NativeDatabase.memory(),
  parserBundleJson: bundleJson(),
  merchantsJson: merchantsJson(),
  shopWordsJson: shopWordsJson(),
  fingerprintKey: List<int>.generate(32, (i) => i),
);

List<Map<String, Object?>> _fixtures(String file) =>
    (jsonDecode(File('test/fixtures/$file').readAsStringSync())
            as List<Object?>)
        .cast<Map<String, Object?>>();

/// Synthetic bank emails: `name`, `from`, `subject`, `body`, `receivedAt`,
/// `expect`. Every email template has one.
List<Map<String, Object?>> loadEmailFixtures() => _fixtures('email.json');

/// Synthetic payment-app notifications: `name`, `package`, `title`, `text`,
/// `postedAt`, `expect`.
List<Map<String, Object?>> loadNotificationFixtures() =>
    _fixtures('notifications.json');

/// Bank mail that must never become a ledger row: `name`, `from`, `subject`,
/// `body`, `note`, `receivedAt`.
List<Map<String, Object?>> loadEmailRejects() =>
    _fixtures('email_rejects.json');

IncomingEmail emailOf({
  String id = 'm1',
  String from = 'alerts@hdfcbank.net',
  String subject = 'Alert',
  required String body,
  required DateTime at,
}) => IncomingEmail(
  messageId: id,
  from: from,
  subject: RawText(subject),
  body: RawText(body),
  receivedAt: at,
);

IncomingEmail emailFromFixture(Map<String, Object?> f, {String? id}) => emailOf(
  id: id ?? f['name'] as String,
  from: f['from'] as String,
  subject: f['subject'] as String,
  body: f['body'] as String,
  at: DateTime.parse(f['receivedAt'] as String),
);

IncomingNotification notificationOf({
  String key = 'k1',
  String package = 'com.google.android.apps.nbu.paisa.user',
  String title = '',
  required String text,
  required DateTime at,
}) => IncomingNotification(
  key: key,
  packageName: package,
  title: RawText(title),
  text: RawText(text),
  postedAt: at,
);

IncomingNotification notificationFromFixture(
  Map<String, Object?> f, {
  String? key,
}) => notificationOf(
  key: key ?? f['name'] as String,
  package: f['package'] as String,
  title: f['title'] as String,
  text: f['text'] as String,
  at: DateTime.parse(f['postedAt'] as String),
);

IncomingSms smsOf(String body, DateTime at, {String sender = 'AD-HDFCBK'}) =>
    IncomingSms(sender: sender, body: RawText(body), receivedAt: at);

/// The `template_id` of every stored event, in insertion order.
Future<List<String?>> storedTemplateIds(FincyEngine engine) async {
  final rows = await engine.database
      .customSelect('SELECT template_id FROM source_events ORDER BY id')
      .get();
  return [for (final r in rows) r.read<String?>('template_id')];
}
