import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth/auth_state.dart';
import 'catch_up.dart';
import 'engine_user_name.dart';
import 'format.dart';
import 'providers.dart';

/// Starts the message reads ([CatchUp]) when the app opens and on resume, at
/// most once every [catchUpMinGap] (#115): the SMS import or catch-up, the
/// payment-app notification drain and a linked Gmail account's catch-up. A
/// resume inside that gap only re-checks the SMS permission. The moment the
/// user becomes ready (sign-in, end of setup) starts them at once; an unlock
/// waits for the gap like a resume.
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
      _auto();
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
    _auto();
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

  void _auto() => unawaited(ref.read(catchUpProvider).auto());

  @override
  Widget build(BuildContext context) {
    ref.watch(engineUserNameProvider);
    // A start while signed out or locked does nothing, so the moment the
    // user is ready starts the reads: at once after sign-in or setup, and
    // after an unlock only when the last catch-up is old enough.
    ref.listen(authStateProvider, (prev, next) {
      if (next is! Ready || prev is Ready) return;
      if (prev is Locked) {
        _auto();
      } else {
        ref.read(catchUpProvider).now();
      }
    });
    return widget.child;
  }
}
