import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'import_controller.dart';

/// Starts the history import when the app opens and again on every resume,
/// which re-checks the permission and catches up on new messages. The
/// controller ignores a start while a run is going.
class ImportLifecycle extends ConsumerStatefulWidget {
  const ImportLifecycle({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ImportLifecycle> createState() => _ImportLifecycleState();
}

class _ImportLifecycleState extends ConsumerState<ImportLifecycle>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // After the first frame: a provider must not change while widgets build.
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _start();
  }

  void _start() =>
      unawaited(ref.read(importControllerProvider.notifier).start());

  @override
  Widget build(BuildContext context) => widget.child;
}
