import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'format.dart';

/// Which greeting Home shows.
enum Greeting { morning, afternoon, evening }

/// Hours (IST, 24 h clock) at which the greeting changes: morning 05:00 to
/// 11:59, afternoon 12:00 to 16:59, evening otherwise.
const _morningStart = 5;
const _afternoonStart = 12;
const _eveningStart = 17;

/// Auto theme: light from 06:00 to 17:59 IST, dark otherwise.
const _lightStart = 6;
const _lightEnd = 18;

/// The greeting for the UTC instant [nowUtc], by the IST hour.
Greeting greetingFor(DateTime nowUtc) {
  final hour = istNow(nowUtc).hour;
  if (hour >= _morningStart && hour < _afternoonStart) return Greeting.morning;
  if (hour >= _afternoonStart && hour < _eveningStart) {
    return Greeting.afternoon;
  }
  return Greeting.evening;
}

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
/// every minute. Feed it to [greetingFor] and [autoThemeModeFor] for the
/// greeting and the Auto theme.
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
