import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth/auth_state.dart';
import 'engine_user_name.dart';
import 'format.dart';
import 'gmail/gmail_sync.dart';
import 'import_controller.dart';
import 'notification_ingest.dart';
import 'providers.dart';

/// Starts the history import when the app opens and again on every resume,
/// which re-checks the permission and catches up on new messages. It also
/// drains the payment-app notification queue the same way, and a linked
/// Gmail account catches up at the same moments (single-flight too). The
/// controller ignores a start while a run is going.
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // After the first frame: a provider must not change while widgets build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduleMidnight();
      _start();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _refreshClock();
    _start();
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

  void _start() {
    unawaited(ref.read(importControllerProvider.notifier).start());
    // Android only: reads what the notification listener queued.
    unawaited(ref.read(notificationAccessProvider.notifier).sync());
    // Linked Gmail catches up on every open and resume, once signed in.
    if (ref.read(authStateProvider) is Ready) {
      unawaited(ref.read(gmailSyncProvider).catchUpInBackground());
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(engineUserNameProvider);
    // A start while signed out does nothing, so the first moment the user is
    // ready (sign-in, unlock, end of setup) starts the import.
    ref.listen(authStateProvider, (prev, next) {
      if (next is Ready && prev is! Ready) _start();
    });
    return widget.child;
  }
}
