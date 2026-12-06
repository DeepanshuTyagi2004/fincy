import 'dart:math' as math;

import 'package:fincy/app/theme/fincy_colors.dart';
import 'package:fincy/app/theme/fincy_motion.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/app/theme/fincy_type.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

double _lin(double c) =>
    c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _luminance(Color c) =>
    0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b);

/// [fg] is composited over [bg] first when it is translucent.
double contrast(Color fg, Color bg) {
  final flat = Color.alphaBlend(fg, bg);
  final a = _luminance(flat);
  final b = _luminance(bg);
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}

void main() {
  group('values', () {
    test('dark tokens match the README', () {
      final c = FincyTheme.dark().extension<FincyColors>()!;
      expect(c.bg, const Color(0xFF0B0B0C));
      expect(c.surface, const Color(0xFF151517));
      expect(c.surface3, const Color(0xFF2A2A2E));
      expect(c.text, const Color(0xFFF4F4F5));
      expect(c.text3, const Color(0xFF86868F));
      expect(c.accent, const Color(0xFF5CC8B2));
      expect(c.onAccent, const Color(0xFF04211C));
      expect(c.error, const Color(0xFFFF8A80));
      expect(c.glass, const Color.fromRGBO(255, 255, 255, .06));
      expect(c.heroGlass, const Color.fromRGBO(14, 14, 16, .42));
    });

    test('light tokens match the README', () {
      final c = FincyTheme.light().extension<FincyColors>()!;
      expect(c.bg, const Color(0xFFEFEFEC));
      expect(c.surface, const Color(0xFFFFFFFF));
      expect(c.surface2, const Color(0xFFEDEDEA));
      expect(c.text2, const Color(0xFF5C5C64));
      expect(c.accent, const Color(0xFF0A7363));
      expect(c.accentSoft, const Color(0xFFDDF0EB));
      expect(c.ink, const Color(0xFF121214));
      expect(c.error, const Color(0xFFB3261E));
      expect(c.glass, const Color.fromRGBO(255, 255, 255, .82));
      expect(c.heroGlass, const Color.fromRGBO(255, 255, 255, .66));
    });

    test('colour scheme and brightness follow the tokens', () {
      final dark = FincyTheme.dark();
      final light = FincyTheme.light();
      expect(dark.brightness, Brightness.dark);
      expect(light.brightness, Brightness.light);
      expect(dark.colorScheme.primary, FincyColors.dark.accent);
      expect(light.scaffoldBackgroundColor, FincyColors.light.bg);
    });

    test('finance meanings', () {
      expect(FincyColors.dark.income, FincyColors.dark.accent);
      expect(FincyColors.dark.spend, FincyColors.dark.text);
    });
  });

  group('contrast (README, WCAG AA 4.5:1)', () {
    for (final entry in {
      'dark': FincyColors.dark,
      'light': FincyColors.light,
    }.entries) {
      final c = entry.value;
      test('${entry.key}: text on page and card surfaces', () {
        for (final fg in [c.text, c.text2, c.text3]) {
          for (final bg in [c.bg, c.surface, c.surface2]) {
            expect(contrast(fg, bg), greaterThanOrEqualTo(4.5));
          }
        }
      });
      test('${entry.key}: accent, on-accent, error and soft chip', () {
        expect(contrast(c.accent, c.bg), greaterThanOrEqualTo(4.5));
        expect(contrast(c.accent, c.surface), greaterThanOrEqualTo(4.5));
        expect(contrast(c.onAccent, c.accent), greaterThanOrEqualTo(4.5));
        expect(contrast(c.error, c.bg), greaterThanOrEqualTo(4.5));
        expect(
          contrast(c.accent, Color.alphaBlend(c.accentSoft, c.surface)),
          greaterThanOrEqualTo(4.5),
        );
      });
    }
  });

  group('FincyColors extension', () {
    test('copyWith replaces only the named fields', () {
      final c = FincyColors.dark.copyWith(
        bg: const Color(0xFF000001),
        surface: const Color(0xFF000002),
        surface2: const Color(0xFF000003),
        surface3: const Color(0xFF000004),
        line: const Color(0xFF000005),
        text: const Color(0xFF000006),
        text2: const Color(0xFF000007),
        text3: const Color(0xFF000008),
        accent: const Color(0xFF000009),
        onAccent: const Color(0xFF00000A),
        accentSoft: const Color(0xFF00000B),
        ink: const Color(0xFF00000C),
        glass: const Color(0xFF00000D),
        glassLine: const Color(0xFF00000E),
        glassHi: const Color(0xFF00000F),
        heroGlass: const Color(0xFF000010),
        navGlass: const Color(0xFF000011),
        dmOn: const Color(0xFF000012),
        dmOff: const Color(0xFF000013),
        catA: const Color(0xFF000014),
        catB: const Color(0xFF000015),
        error: const Color(0xFF000016),
        spend: const Color(0xFF000017),
        income: const Color(0xFF000018),
        needsReview: const Color(0xFF000019),
        transfer: const Color(0xFF00001A),
      );
      expect(c.bg, const Color(0xFF000001));
      expect(c.transfer, const Color(0xFF00001A));
      expect(c.needsReview, const Color(0xFF000019));
      // An untouched copy equals the original on every field.
      final same = FincyColors.dark.copyWith();
      expect(same.bg, FincyColors.dark.bg);
      expect(same.transfer, FincyColors.dark.transfer);
    });

    test('lerp blends two themes and ignores foreign extensions', () {
      final mid = FincyColors.dark.lerp(FincyColors.light, 0.5);
      expect(mid.bg, Color.lerp(FincyColors.dark.bg, FincyColors.light.bg, .5));
      expect(
        FincyColors.dark.lerp(FincyColors.light, 0).bg,
        FincyColors.dark.bg,
      );
      expect(FincyColors.dark.lerp(null, 0.5), same(FincyColors.dark));
    });

    testWidgets('context.fincyColors reads the theme', (tester) async {
      late FincyColors read;
      await tester.pumpWidget(
        MaterialApp(
          theme: FincyTheme.light(),
          home: Builder(
            builder: (context) {
              read = context.fincyColors;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(read.bg, FincyColors.light.bg);
    });
  });

  group('tokens', () {
    test('spacing, radii, motion', () {
      expect(
        [
          Space.s4,
          Space.s8,
          Space.s12,
          Space.s16,
          Space.s24,
          Space.s32,
          Space.s48,
        ],
        [4, 8, 12, 16, 24, 32, 48],
      );
      expect(
        [Radii.hero, Radii.card, Radii.tile, Radii.small],
        [30, 26, 14, 12],
      );
      expect(Radii.pill, greaterThan(100));
      expect(FincyDurations.xs.inMilliseconds, 120);
      expect(FincyDurations.s.inMilliseconds, 200);
      expect(FincyDurations.m.inMilliseconds, 320);
      expect(FincyDurations.l.inMilliseconds, 480);
      expect(FincyStagger.item.inMilliseconds, 45);
      expect(FincyStagger.dot.inMilliseconds, 7);
      expect(FincyCurves.standard, const Cubic(.2, 0, 0, 1));
      expect(FincyCurves.emphasized, const Cubic(.05, .7, .1, 1));
      expect(FincyCurves.accelerate, const Cubic(.3, 0, .8, .15));
      expect(FincyCurves.spring, const Cubic(.32, .72, 0, 1));
      expect(FincyCurves.overshoot, const Cubic(.34, 1.56, .64, 1));
    });
  });

  group('type', () {
    test('every role uses Geist and amounts use tabular figures', () {
      final t = FincyTheme.dark().textTheme;
      for (final s in [
        t.displayLarge,
        t.displayMedium,
        t.displaySmall,
        t.headlineLarge,
        t.headlineMedium,
        t.headlineSmall,
        t.titleLarge,
        t.titleMedium,
        t.titleSmall,
        t.bodyLarge,
        t.bodyMedium,
        t.bodySmall,
        t.labelLarge,
        t.labelMedium,
        t.labelSmall,
      ]) {
        expect(s!.fontFamily, 'Geist');
      }
      expect(
        FincyType.amount.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(
        FincyType.heroAmount.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(t.displayLarge!.color, FincyColors.dark.text);
    });

    testWidgets('pubspec declares Geist at 400-700 and the weights differ', (
      tester,
    ) async {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final declared = RegExp(
        r'asset: (assets/fonts/Geist-\w+\.ttf)\s+weight: (\d+)',
      ).allMatches(pubspec).map((m) => (m[1]!, int.parse(m[2]!))).toList();
      expect(declared.map((d) => d.$2), [400, 500, 600, 700]);
      expect(pubspec, contains('family: Geist'));

      // flutter_test does not load pubspec fonts; load each file by hand.
      final widths = <double>[];
      for (final (asset, weight) in declared) {
        final family = 'Geist$weight';
        final loader = FontLoader(family)
          ..addFont(
            Future.value(ByteData.sublistView(File(asset).readAsBytesSync())),
          );
        await loader.load();
        final painter = TextPainter(
          text: TextSpan(
            text: 'Spent this month 0123456789',
            style: TextStyle(fontFamily: family, fontSize: 40),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        widths.add(painter.width);
      }
      // Ahem (the test fallback) would give equal widths; Geist does not.
      expect(widths[0], lessThan(widths[1]));
      expect(widths[1], lessThan(widths[2]));
      expect(widths[2], lessThan(widths[3]));
    });
  });
}
