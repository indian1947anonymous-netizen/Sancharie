import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sancharie_splash/splash/sancharie_splash.dart';
import 'package:sancharie_splash/splash/splash_style.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _home = ValueKey('home');

Widget _app({
  required Future<void> Function() init,
  bool? forceCold,
  Brightness brightness = Brightness.light,
  bool disableAnimations = false,
}) => MediaQuery(
  data: MediaQueryData(
    platformBrightness: brightness,
    disableAnimations: disableAnimations,
  ),
  child: MaterialApp(
    home: SancharieSplashGate(
      init: init,
      forceCold: forceCold,
      child: const Scaffold(body: Text('Book Bus Tickets', key: _home)),
    ),
  ),
);

/// Advance time frame by frame, as a device would, rather than in one jump.
Future<void> _run(WidgetTester t, Duration d) async {
  for (var ms = 0; ms < d.inMilliseconds; ms += 16) {
    await t.pump(const Duration(milliseconds: 16));
  }
}

Future<void> _setSize(WidgetTester t, Size logical) async {
  t.view.devicePixelRatio = 3;
  t.view.physicalSize = logical * 3;
  addTearDown(t.view.reset);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'cold launch: full intro, then home; first launch is remembered',
    (t) async {
      await t.pumpWidget(_app(init: () async {}));
      expect(find.byKey(_home), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Sancharie')), findsWidgets);

      await _run(t, const Duration(milliseconds: 1000));
      expect(find.byKey(_home), findsNothing, reason: 'intro still playing');

      await _run(t, SplashMotion.cold);
      await _run(t, SplashMotion.exit + const Duration(milliseconds: 50));
      await t.pump();
      expect(find.byKey(_home), findsOneWidget);
      expect(
        find.text('Travel Made Simple.'),
        findsNothing,
        reason: 'splash removed',
      );

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('sancharie_splash_intro_seen'), 1);
    },
  );

  testWidgets('warm launch hands off in about a second', (t) async {
    SharedPreferences.setMockInitialValues({'sancharie_splash_intro_seen': 1});
    await t.pumpWidget(_app(init: () async {}));
    await _run(t, const Duration(milliseconds: 50)); // prefs read
    await _run(t, SplashMotion.warm);
    await _run(t, SplashMotion.exit + const Duration(milliseconds: 50));
    await t.pump();
    expect(find.byKey(_home), findsOneWidget);
  });

  testWidgets('slow start-up: progress hint, no blank screen, then home', (
    t,
  ) async {
    final done = Completer<void>();
    await t.pumpWidget(_app(init: () => done.future, forceCold: false));
    await _run(t, const Duration(milliseconds: 1500));
    expect(find.text('Getting your journey ready…'), findsNothing);
    expect(
      find.text('Travel Made Simple.'),
      findsOneWidget,
      reason: 'intro holds its last frame',
    );

    await _run(t, const Duration(milliseconds: 1200));
    expect(find.text('Getting your journey ready…'), findsOneWidget);
    expect(find.byKey(_home), findsNothing);

    done.complete();
    await t.pump();
    await _run(t, SplashMotion.exit + const Duration(milliseconds: 50));
    await t.pump();
    expect(find.byKey(_home), findsOneWidget);
  });

  testWidgets('failed start-up shows retry, and retry recovers', (t) async {
    var calls = 0;
    await t.pumpWidget(
      _app(
        forceCold: false,
        init: () async {
          calls++;
          if (calls == 1) throw StateError('offline');
        },
      ),
    );
    await _run(t, SplashMotion.warm + const Duration(milliseconds: 300));
    expect(find.text('Try again'), findsOneWidget);
    expect(find.byKey(_home), findsNothing);

    await t.tap(find.text('Try again'));
    await t.pump();
    await _run(t, SplashMotion.exit + const Duration(milliseconds: 50));
    await t.pump();
    expect(calls, 2);
    expect(find.byKey(_home), findsOneWidget);
  });

  testWidgets('reduced motion still reaches home', (t) async {
    await t.pumpWidget(_app(init: () async {}, disableAnimations: true));
    await _run(t, SplashMotion.cold);
    await _run(t, SplashMotion.exit + const Duration(milliseconds: 50));
    await t.pump();
    expect(find.byKey(_home), findsOneWidget);
  });

  testWidgets('dark appearance uses the night background', (t) async {
    await t.pumpWidget(
      _app(init: () async {}, brightness: Brightness.dark, forceCold: false),
    );
    await t.pump();
    expect(
      find.byWidgetPredicate(
        (w) => w is ColoredBox && w.color == SplashPalette.night,
      ),
      findsOneWidget,
    );
    await _run(t, const Duration(seconds: 2));
  });

  const sizes = {
    'iPhone SE': Size(320, 568),
    'small Android': Size(360, 640),
    'iPhone 15': Size(393, 852),
    'iPhone 15 Pro Max': Size(430, 932),
    'Pixel 8 Pro': Size(412, 915),
    'iPad mini': Size(744, 1133),
    'phone landscape': Size(852, 393),
  };
  for (final e in sizes.entries) {
    for (final b in Brightness.values) {
      testWidgets('lays out without overflow: ${e.key}, ${b.name}', (t) async {
        await _setSize(t, e.value);
        final done = Completer<void>();
        await t.pumpWidget(_app(init: () => done.future, brightness: b));
        for (var ms = 0; ms <= 2600; ms += 100) {
          await _run(t, const Duration(milliseconds: 100));
        }
        expect(t.takeException(), isNull);
        expect(find.text('Getting your journey ready…'), findsOneWidget);
        done.complete();
        await t.pump();
        await _run(t, const Duration(milliseconds: 400));
        await t.pump();
        expect(find.byKey(_home), findsOneWidget);
      });
    }
  }
}
