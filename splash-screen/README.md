# Sancharie launch screen

A launch experience for the Sancharie Flutter app (`com.sancharie.sancharie_app`):
a native launch screen on iOS and Android, followed by a short animated intro in
Flutter that hands off to the home screen.

![final light](docs/screenshots/04-final-light-iphone15.jpg)

## How it works

| Stage | What the user sees | Built with |
| --- | --- | --- |
| Native launch (0 ms) | Gold Sancharie mark on ivory, or on navy in dark mode. No text, per Apple HIG and Android 12 rules | `flutter_native_splash`: iOS `LaunchScreen.storyboard`, Android launch theme, Android 12+ SplashScreen API |
| First Flutter frame | The same mark at the same size and place, so the hand-off can't be seen | `SancharieMarkPainter` (vector) |
| Cold intro, 1.9 s (first launch after install or update) | A frosted-glass disc forms behind the mark, a light sweeps across the ticket, a light travels along the S road, the pin lifts and pulses, then the mark settles and **SANCHARIE**, *Travel Made Simple.* and *SMART TRAVEL • ZERO HASSLE* reveal | `CustomPainter` + one `AnimationController` |
| Warm intro, 0.7 s (every later launch) | The mark settles and the wordmark fades in | same controller, shorter timeline |
| Hand-off, 0.32 s | The splash lifts away (fade + 4 % scale) while home fades in underneath | `FadeTransition` / `ScaleTransition` |

Start-up work (`init`) runs **in parallel** with the intro. The home screen
appears when both have finished, so the intro adds at most its own short length
to a fast start and nothing to a slow one.

* **Slow start-up**: after 2.4 s a thin gold progress line and *Getting your
  journey ready…* appear. The screen is never blank.
* **Failed start-up**: an inline message and a **Try again** button; retry
  re-runs `init`.
* **Reduce Motion (iOS) / Remove animations (Android)**: fades only, nothing moves.
* **Dark appearance**: native and Flutter both switch to navy, so night launches
  don't flash white.
* **Battery and performance**: no video, no Lottie/Rive runtime, no
  `BackdropFilter`, no network fonts. One controller and two painters; the mark
  sits in a `RepaintBoundary`. Nothing animates after the intro except the
  progress line on a slow start.

## Files

```
lib/splash/
  splash_style.dart      colours, sizes, timings (single source of truth)
  sancharie_mark.dart    vector mark + animation hooks; SancharieMark widget
  sancharie_splash.dart  SancharieSplashGate (the intro + hand-off)
lib/main.dart            demo host (web switches: ?delay=ms&fail=1&warm=1)
assets/splash/           PNGs rendered from the vector mark
test/widget_test.dart    20 behaviour + layout tests
test/render_assets_test.dart  regenerates the PNGs
pubspec.yaml             flutter_native_splash config (bottom of file)
docs/screenshots/        renders from the test run
```

## Add it to the Sancharie app

See [INTEGRATION.md](INTEGRATION.md).

## Regenerate the native launch screen

```bash
flutter test test/render_assets_test.dart --tags render
dart run flutter_native_splash:create
```
