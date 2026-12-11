import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/contract.g.dart';
import 'auth/auth_state.dart';
import 'catch_up.dart';
import 'engine_user_name.dart';
import 'gmail/gmail_live.dart';
import 'gmail/gmail_state.dart';
import 'format.dart';
import '../features/alerts/alerts_providers.dart';
import '../features/alerts/payment_alerts.dart';
import '../features/today/today_providers.dart';
import 'import_controller.dart';
import 'live_inbox.dart';
import 'notification_ingest.dart';
import 'providers.dart';

/// How long the alerts wait after the Today list changes before they sync.
const alertsSyncDebounce = Duration(milliseconds: 500);

/// Starts the message reads ([CatchUp]) when the app opens and on resume
/// (#115): the SMS import or catch-up, the payment-app notification drain and,
/// a Gmail poll for a linked account (#141). A
/// resume within [catchUpDoubleStart] of a start only re-checks the SMS
/// permission. The moment the user becomes ready (sign-in, end of setup)
/// starts them at once.
///
/// While resumed and Ready it also polls Gmail every 15 s ([GmailLive]); the
/// timer stops on pause, inactive, hidden, detached, sign-out and dispose.
///
/// On Android it also listens to the native live signals ([LiveInbox], #134)
/// while mounted, so a new SMS shows within about a second.
///
/// It also refreshes [nowProvider], which holds its value for the life of the
/// process: on every resume and at each IST midnight, so the month, the week
/// and the relative dates follow the real date.
class ImportLifecycle extends ConsumerStatefulWidget {
  const ImportLifecycle({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ImportLifecycle> createState() => _ImportLifecycleState();
}

class _ImportLifecycleState extends ConsumerState<ImportLifecycle>
    with WidgetsBindingObserver {
  Timer? _midnight;
  Timer? _alertsDebounce;
  bool _listening = false;
  late final GmailLive _gmailLive;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _gmailLive = ref.read(gmailLiveProvider);
    if (ref.read(platformProvider) == TargetPlatform.android) {
      FincyEventsApi.setUp(ref.read(liveInboxProvider));
      _listening = true;
    }
    // After the first frame: a provider must not change while widgets build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduleMidnight();
      _gmailLive.setResumed(true);
      _auto();
      _applyAlerts();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    _alertsDebounce?.cancel();
    _gmailLive.stop();
    if (_listening) FincyEventsApi.setUp(null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _gmailLive.setResumed(state == AppLifecycleState.resumed);
    if (state != AppLifecycleState.resumed) return;
    _refreshClock();
    _auto();
    _applyAlerts();
    // Back from Android's Notification access screen (#160): the guard below
    // may skip the full read, so check access alone.
    unawaited(ref.read(notificationAccessProvider.notifier).recheck());
    // The notification permission may have been revoked in system settings
    // while away; the Home nudge and the switch follow it.
    ref.invalidate(osNotificationsGrantedProvider);
    // The double-start guard may skip the catch-up, and a payment handled
    // elsewhere (the notification's own buttons) must clear at once.
    if (ref.read(authStateProvider) is Ready) {
      unawaited(ref.read(paymentAlertsProvider).sync());
    }
  }

  void _refreshClock() {
    ref.invalidate(nowProvider);
    _scheduleMidnight();
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = ref.read(nowProvider);
    _midnight = Timer(nextIstMidnightUtc(now).difference(now), _refreshClock);
  }

  /// Re-applies the native alerts state, off the UI path. Only for a ready
  /// user, like the reads; a failure leaves the last state in place.
  void _applyAlerts() {
    if (ref.read(authStateProvider) is! Ready) return;
    unawaited(ref.read(paymentAlertsProvider).applyNative().catchError((_) {}));
  }

  /// A payment handled inside the app (an answer, a split, an Undo) changes
  /// Home's Today list: the alerts follow it a moment later, one sync for a
  /// burst of changes.
  void _syncAlertsSoon() {
    _alertsDebounce?.cancel();
    _alertsDebounce = Timer(alertsSyncDebounce, () {
      if (ref.read(authStateProvider) is! Ready) return;
      unawaited(ref.read(paymentAlertsProvider).sync().catchError((_) {}));
    });
  }

  void _auto() => unawaited(ref.read(catchUpProvider).auto());

  @override
  Widget build(BuildContext context) {
    ref.watch(engineUserNameProvider);
    // A start while signed out or locked does nothing, so the moment the
    // user is ready starts the reads: at once after sign-in or setup, and
    // after an unlock only when the last catch-up is old enough.
    // The first value is the list as it is on open, which open already syncs.
    ref.listen(todayPaymentsProvider, (prev, next) {
      if (prev?.hasValue ?? false) _syncAlertsSoon();
    });
    // A link or unlink changes whether Gmail may wake the background read.
    ref.listen(gmailStateProvider, (prev, next) {
      // At app open the stored address stands in for a Loading state, so the
      // value sent then is "an account exists"; send again when the real state
      // says otherwise (NeedsReconnect).
      final sent = prev == null || prev is GmailLoading
          ? next is GmailAccount
          : gmailLinkedForBackground(prev);
      if (sent != gmailLinkedForBackground(next)) {
        _applyAlerts();
      }
    });
    ref.listen(authStateProvider, (prev, next) {
      if (next is! Ready || prev is Ready) return;
      _applyAlerts();
      if (prev is Locked) {
        _auto();
      } else {
        ref.read(catchUpProvider).now();
      }
    });
    return widget.child;
  }
}
