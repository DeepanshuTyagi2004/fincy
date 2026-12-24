import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'format.dart';

/// Auto theme: light from 06:00 to 17:59 IST, dark otherwise.
const _lightStart = 6;
const _lightEnd = 18;

/// The theme the Auto setting picks at the UTC instant [nowUtc]: light from
/// 06:00 to 17:59 IST, dark otherwise.
ThemeMode autoThemeModeFor(DateTime nowUtc) {
  final hour = istNow(nowUtc).hour;
  return hour >= _lightStart && hour < _lightEnd
      ? ThemeMode.light
      : ThemeMode.dark;
}

/// Where [clockProvider] reads the time. Overridden in tests.
final clockSourceProvider = Provider<DateTime Function()>(
  (ref) =>
      () => DateTime.now().toUtc(),
);

/// How often [clockProvider] ticks.
const clockTick = Duration(minutes: 1);

/// The current instant (UTC, like `nowProvider`), emitted at once and then
/// every minute. Feed it to [autoThemeModeFor] for the Auto theme.
final clockProvider = StreamProvider<DateTime>((ref) {
  final now = ref.watch(clockSourceProvider);
  final controller = StreamController<DateTime>()..add(now());
  final timer = Timer.periodic(clockTick, (_) => controller.add(now()));
  ref.onDispose(() {
    timer.cancel();
    controller.close();
  });
  return controller.stream;
});
