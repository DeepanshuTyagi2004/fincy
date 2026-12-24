import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/onboarding/notification_permission.dart';
import '../features/splits/people_repository.dart';
import '../features/splits/split_detail_sheet.dart' show splitDetailProvider;
import '../features/splits/settlement_link.dart' show unlinkSettlement;
import '../features/splits/split_link.dart';
import '../features/splits/splits_repository.dart';
import 'api/api_exception.dart';
import 'api/api_providers.dart';
import 'clock.dart';
import 'import_controller.dart' show platformProvider;
import 'providers.dart' show engineProvider, keyStoreProvider;
import 'routes.dart';
import '../widgets/confirm_dialog.dart';
import '../l10n/gen/app_localizations.dart';

/// A push that reached the app: the text to show and the data keys the server
/// sets (`kind`, `inviteId`, `groupId`, `splitId`). No amount or name is ever
/// logged from it.
class PushMessage {
  const PushMessage({this.body, this.data = const {}});

  /// From the plugin's raw parts: the notification [body] and the message's
  /// data map, whose values are turned to text and whose null ones dropped.
  factory PushMessage.fromRaw(String? body, Map<String, Object?> data) =>
      PushMessage(
        body: body,
        data: {
          for (final e in data.entries)
            if (e.value != null) e.key: e.value.toString(),
        },
      );

  final String? body;
  final Map<String, String> data;
}

/// The messaging plugin behind one small interface, so tests use a fake.
abstract interface class PushMessaging {
  /// Asks the system for permission to show notifications (iOS; Android 13+
  /// is already asked by the payment alerts). True when allowed.
  Future<bool> requestPermission();

  /// This device's push token, or null when there is none yet.
  Future<String?> token();

  Stream<String> get onTokenRefresh;

  /// A message that arrived while the app is open.
  Stream<PushMessage> get onMessage;

  /// A notification tapped while the app was in the background.
  Stream<PushMessage> get onOpened;

  /// The notification whose tap started the app, if any.
  Future<PushMessage?> initialMessage();

  /// Drops this device's token so the next account gets its own.
  Future<void> deleteToken();
}

/// No push: tests, and builds without Firebase config.
class UnavailablePushMessaging implements PushMessaging {
  const UnavailablePushMessaging();

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<String?> token() async => null;

  @override
  Stream<String> get onTokenRefresh => const Stream.empty();

  @override
  Stream<PushMessage> get onMessage => const Stream.empty();

  @override
  Stream<PushMessage> get onOpened => const Stream.empty();

  @override
  Future<PushMessage?> initialMessage() async => null;

  @override
  Future<void> deleteToken() async {}
}

/// Calls [open] with the screen's context on the next frame. On a cold start
/// the navigator may not be up yet: with no context it tries once more a frame
/// later, then gives up. Nothing happens once [mounted] is false.
void openDetailWhenReady({
  required BuildContext? Function() context,
  required bool Function() mounted,
  required String splitId,
  required void Function(BuildContext context, String splitId) open,
  bool retry = true,
}) {
  WidgetsBinding.instance
    ..addPostFrameCallback((_) {
      final c = context();
      if (!mounted()) return;
      if (c == null) {
        if (retry) {
          openDetailWhenReady(
            context: context,
            mounted: mounted,
            splitId: splitId,
            open: open,
            retry: false,
          );
        }
        return;
      }
      open(c, splitId);
    })
    ..ensureVisualUpdate();
}

final pushMessagingProvider = Provider<PushMessaging>(
  (ref) => const UnavailablePushMessaging(),
);

/// What the running app lends the service: a snack for a message that arrives
/// while it is open, and the place a tap goes to.
abstract interface class PushUi {
  void showBody(String body);

  /// Opens [route] (from [PushService.routeFor]); with [splitId], then that
  /// split's detail over it.
  void open(String route, {String? splitId});
}

/// Split push: registers this device's token with the server after sign-in
/// and on refresh, unregisters it on sign-out, and turns a message or a tap
/// into a refresh or a route.
class PushService {
  PushService(this._ref);

  final Ref _ref;
  PushUi? ui;
  final _subs = <StreamSubscription<Object?>>[];
  bool _started = false;
  int _epoch = 0;
  bool _asked = false;

  /// The route for a push, or null for an unknown kind. `invite`,
  /// `invite_accepted` and `settlement` go to the Splits tab; a split kind
  /// goes to its group, or the Splits tab when the push names none (the
  /// split's detail opens over it).
  static String? routeFor(Map<String, String> data) {
    switch (data['kind']) {
      case 'invite' || 'invite_accepted' || 'settlement':
        return Routes.splits;
      case 'split_added' || 'split_edited' || 'split_deleted':
        final group = data['groupId'];
        return group == null || group.isEmpty
            ? Routes.splits
            : Routes.groupOf(group);
    }
    return null;
  }

  /// Starts listening and registers the token. Safe to call again.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    final epoch = ++_epoch;
    final m = _ref.read(pushMessagingProvider);
    _subs
      ..add(m.onTokenRefresh.listen((t) => unawaited(_register(t, epoch))))
      ..add(m.onMessage.listen(_foreground))
      ..add(m.onOpened.listen(_tapped));
    // The tap that started the app first, on its own: on iOS the token call
    // throws before the APNs token is there, and that must not lose the tap.
    try {
      final first = await m.initialMessage();
      if (first != null && epoch == _epoch) _tapped(first);
    } on Object {
      // No launch message.
    }
    try {
      await _register(await m.token(), epoch);
    } on Object {
      // No token yet (iOS before permission): a refresh brings it.
    }
  }

  /// Asks for notification permission the first time the Splits tab opens:
  /// on iOS, then registers the token; on Android only when the system
  /// permission (Android 13+) is not granted yet.
  ///
  /// [wantsIt] is Fincy's own question first; null when it could not be put,
  /// which asks again another time.
  Future<void> askOnce(Future<bool?> Function() wantsIt) async {
    if (_asked) return;
    _asked = true;
    final keys = _ref.read(keyStoreProvider);
    try {
      if ((await keys.read(_askedKey)) != null) return;
      final ios = _ref.read(platformProvider) == TargetPlatform.iOS;
      final permission = _ref.read(notificationPermissionProvider);
      final granted = await permission.isGranted();
      if (granted && !ios) return;
      // Fincy's own question comes before the system prompt, once.
      final yes = granted ? true : await wantsIt();
      if (yes == null) return;
      if (yes) return await allow();
      await keys.write(_askedKey, utf8.encode('1'));
    } on Object {
      // Nothing to tell the user: the switch in Settings is the way back.
    }
  }

  /// Shows the system prompt when the phone still can, and on iOS registers
  /// the token. Also what the "Split updates" switch does when turned on, so a
  /// "Not now" is never final. Never throws.
  Future<void> allow() async {
    try {
      final keys = _ref.read(keyStoreProvider);
      if (_ref.read(platformProvider) != TargetPlatform.iOS) {
        final permission = _ref.read(notificationPermissionProvider);
        if (!await permission.isGranted()) await permission.request();
        return await keys.write(_askedKey, utf8.encode('1'));
      }
      final m = _ref.read(pushMessagingProvider);
      final allowed = await m.requestPermission();
      // Only once the system prompt has been answered: a prompt cut short
      // (app killed) is asked again.
      await keys.write(_askedKey, utf8.encode('1'));
      if (allowed) await _register(await m.token(), _epoch);
    } on Object {
      // Best effort: the switch can be turned on again.
    }
  }

  static const _askedKey = 'push_permission_asked';

  /// Registers [token] unless the service was reset since [epoch] began.
  Future<void> _register(String? token, int epoch) async {
    if (token == null || token.isEmpty || epoch != _epoch || !_started) return;
    try {
      final id = await _ref.read(deviceIdProvider).get();
      final people = _ref.read(peopleRepositoryProvider);
      await people.registerPushToken(
        id,
        token,
        _ref.read(platformProvider) == TargetPlatform.iOS ? 'ios' : 'android',
      );
      // The sign-out came while the request was out: it registered a token
      // for an account that has left. A newer start registers its own.
      if (epoch != _epoch && !_started) await people.unregisterPushToken(id);
    } on Object {
      // Best effort: the next start or token refresh registers again.
    }
  }

  void _foreground(PushMessage m) {
    invalidateSplitsData(_ref.invalidate);
    _ref
      ..invalidate(invitesProvider)
      ..invalidate(splitDetailProvider);
    unawaited(_relink(m.data));
    final body = m.body;
    if (body != null && body.isNotEmpty) ui?.showBody(body);
  }

  /// Someone else edited or deleted a split: the payment behind it counts the
  /// user's share as the split says now. Someone else removing a settle-up
  /// frees the payment linked to it. Never throws; a split with no
  /// payment behind it is not even fetched.
  Future<void> _relink(Map<String, String> data) async {
    final settlementId = data['settlementId'];
    final kind = data['kind'];
    if (settlementId != null && kind == 'settlement') {
      // The other person removed this settle-up (only a removal names it):
      // a payment linked to it counts in full again.
      await unlinkSettlement(_ref.read(engineProvider), settlementId);
      return;
    }
    final splitId = data['splitId'];
    if (splitId == null ||
        (kind != 'split_edited' && kind != 'split_deleted')) {
      return;
    }
    try {
      final engine = _ref.read(engineProvider);
      if (await engine.txnForSplit(splitId) == null) return;
      final me = await _ref.read(meIdProvider.future);
      final saved = await _ref.read(splitsRepositoryProvider).expense(splitId);
      await linkShare(engine, saved: saved, meId: me);
    } on Object {
      // The split is relinked the next time it is opened.
    }
  }

  static const _shareRefreshGap = Duration(minutes: 15);
  static const _shareRefreshMax = 50;
  DateTime? _sharesReadAt;

  /// On open and resume: reads the splits and settle-ups behind the user's
  /// payments again, so an edit or delete whose push was never opened reaches
  /// their share, and a removed settle-up frees its payment. Only an answer
  /// that says deleted clears a link. Never throws.
  // ponytail: one read each, the latest 50 of both only; a "changed since"
  // list from the server if people edit older ones.
  Future<void> refreshShares() async {
    final now = _ref.read(clockSourceProvider)();
    final last = _sharesReadAt;
    if (last != null && now.difference(last) < _shareRefreshGap) return;
    try {
      final engine = _ref.read(engineProvider);
      final splits = await engine.linkedSplitIds(limit: _shareRefreshMax);
      final settlements = {
        for (final e in await engine.watchLedger().first)
          ...e.settlementLinks.keys,
      }.take(_shareRefreshMax);
      if (splits.isEmpty && settlements.isEmpty) return;
      _sharesReadAt = now;
      final repo = _ref.read(splitsRepositoryProvider);
      for (final id in settlements) {
        await _unlessSkipped(() async {
          if ((await repo.settlement(id)).deleted) {
            await unlinkSettlement(engine, id);
          }
        });
      }
      if (splits.isEmpty) return;
      final me = await _ref.read(meIdProvider.future);
      for (final id in splits) {
        await _unlessSkipped(
          () async =>
              linkShare(engine, saved: await repo.expense(id), meId: me),
        );
      }
    } on Object {
      // Not read: the next open after the gap tries again.
    }
  }

  /// No connection: the rest would fail too. Any other refusal (a group the
  /// user left) skips only this one.
  static Future<void> _unlessSkipped(Future<void> Function() read) async {
    try {
      await read();
    } on ApiException catch (e) {
      if (e.kind == ApiErrorKind.offline) rethrow;
    }
  }

  void _tapped(PushMessage m) {
    final route = routeFor(m.data);
    if (route == null) return;
    unawaited(_relink(m.data));
    final split = m.data['splitId'];
    ui?.open(
      route,
      splitId: m.data['kind']?.startsWith('split_') ?? false ? split : null,
    );
  }

  bool _stop() {
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    _subs.clear();
    _epoch++;
    final was = _started;
    _started = false;
    return was;
  }

  /// Deletes this device's token, unless a newer start began since [epoch]:
  /// the token it registered is the live one.
  Future<void> _dropLocalToken(int epoch) async {
    if (epoch != _epoch || _started) return;
    try {
      await _ref.read(pushMessagingProvider).deleteToken();
    } on Object {
      // Nothing more to do.
    }
  }

  /// Any sign-out, forced or not, with no session to use: stops listening and
  /// deletes this device's FCM token. The old registration then goes dead and
  /// the server drops it at its next send. The next sign-in starts afresh.
  Future<void> reset() async {
    if (!_stop()) return;
    await _dropLocalToken(_epoch);
  }

  /// The user's own sign-out: the server forgets this device's token, then
  /// the device drops it. Best effort and before the session goes, since the
  /// call needs it.
  Future<void> unregister() async {
    if (!_stop()) return;
    final epoch = _epoch;
    try {
      final id = await _ref.read(deviceIdProvider).get();
      await _ref
          .read(peopleRepositoryProvider)
          .unregisterPushToken(id)
          .timeout(const Duration(seconds: 5));
    } on Object {
      // The server also drops a token it finds dead.
    }
    await _dropLocalToken(epoch);
  }
}

final pushServiceProvider = Provider<PushService>(PushService.new);

/// Asks about notifications when the Splits tab first shows: Fincy's question,
/// and the system prompt only after a yes.
class PushPermissionAsk extends ConsumerStatefulWidget {
  const PushPermissionAsk({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PushPermissionAsk> createState() => _PushPermissionAskState();
}

class _PushPermissionAskState extends ConsumerState<PushPermissionAsk> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(ref.read(pushServiceProvider).askOnce(_wantsIt)),
    );
  }

  Future<bool?> _wantsIt() async {
    if (!mounted) return null;
    final l10n = AppLocalizations.of(context);
    return askDialog(
      context,
      title: l10n.pushAskTitle,
      message: l10n.pushAskBody,
      confirmLabel: l10n.pushAskYes,
      cancelLabel: l10n.pushAskNo,
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
