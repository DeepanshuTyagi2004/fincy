import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

/// What a hidden amount shows.
const maskedAmount = '₹ ••••';

const _maskKey = 'mask_amounts';

/// How long a tap on the hero shows the real amount.
const peekDuration = Duration(seconds: 4);

/// The "Hide amounts on Home" preference, kept in the key store like the
/// theme. Off until the user turns it on.
class MaskAmountsNotifier extends Notifier<bool> {
  Future<void> _loading = Future.value();

  @override
  bool build() {
    _loading = _load();
    return false;
  }

  /// The stored choice, once it is read (`state` is false until then). A
  /// caller that must not show an amount the user hides awaits this.
  Future<bool> loaded() async {
    await _loading;
    return state;
  }

  Future<void> _load() async {
    try {
      final stored = await ref.read(keyStoreProvider).read(_maskKey);
      if (stored != null && ref.mounted) state = utf8.decode(stored) == 'on';
    } on Object {
      // Unreadable counts as off: amounts stay visible.
    }
  }

  Future<void> set(bool hidden) async {
    await ref
        .read(keyStoreProvider)
        .write(_maskKey, utf8.encode(hidden ? 'on' : 'off'));
    state = hidden;
  }
}

final maskAmountsProvider = NotifierProvider<MaskAmountsNotifier, bool>(
  MaskAmountsNotifier.new,
);

/// Tells the money widgets below it whether to print [maskedAmount].
class AmountMask extends InheritedWidget {
  const AmountMask({super.key, required this.masked, required super.child});

  final bool masked;

  /// False outside a scope: only Home opts in.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AmountMask>()?.masked ?? false;

  @override
  bool updateShouldNotify(AmountMask old) => masked != old.masked;
}

/// Masks the amounts below it while [maskAmountsProvider] is on.
class AmountMaskScope extends ConsumerWidget {
  const AmountMaskScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      AmountMask(masked: ref.watch(maskAmountsProvider), child: child);
}

/// A tap on [child] shows the real amounts below it for [peekDuration], then
/// hides them again. Does nothing while amounts are not masked.
class PeekMask extends StatefulWidget {
  const PeekMask({super.key, required this.child});

  final Widget child;

  @override
  State<PeekMask> createState() => _PeekMaskState();
}

class _PeekMaskState extends State<PeekMask> {
  Timer? _timer;
  bool _peeking = false;

  void _peek() {
    _timer?.cancel();
    setState(() => _peeking = true);
    _timer = Timer(peekDuration, () {
      if (mounted) setState(() => _peeking = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final masked = AmountMask.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: masked ? _peek : null,
      child: AmountMask(masked: masked && !_peeking, child: widget.child),
    );
  }
}
