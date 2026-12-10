import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/contract.g.dart';
import 'auth/auth_state.dart';
import 'catch_up.dart';
import 'engine_user_name.dart';
import 'gmail/gmail_live.dart';
import 'format.dart';
import '../features/alerts/payment_alerts.dart';
import 'import_controller.dart';
import 'live_inbox.dart';
import 'providers.dart';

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

  void _auto() => unawaited(ref.read(catchUpProvider).auto());

  @override
  Widget build(BuildContext context) {
    ref.watch(engineUserNameProvider);
    // A start while signed out or locked does nothing, so the moment the
    // user is ready starts the reads: at once after sign-in or setup, and
    // after an unlock only when the last catch-up is old enough.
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
