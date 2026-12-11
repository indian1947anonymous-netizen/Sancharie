# Integrating into the Sancharie app

The splash is self-contained. It doesn't touch booking, auth, routing or state
management. Only the first screen gets wrapped.

## 1. Copy files

* `lib/splash/` → `lib/splash/` in the app
* `assets/splash/splash_mark.png` and `assets/splash/splash_mark_android12.png` → same paths
* `test/render_assets_test.dart` (optional, to regenerate the PNGs)

In `render_assets_test.dart`, change the import from
`package:sancharie_splash/...` to `package:sancharie_app/...`.

## 2. Dependencies

```yaml
dependencies:
  shared_preferences: ^2.5.5      # remembers if the full intro was already shown

dev_dependencies:
  flutter_native_splash: ^2.4.7
```

Copy the `flutter_native_splash:` block from this repo's `pubspec.yaml`, then:

```bash
flutter pub get
dart run flutter_native_splash:create
```

**Before you run it:** if the app already has a custom
`LaunchScreen.storyboard` or `launch_background.xml`, commit first. The
generator overwrites them, and you can review the diff afterwards.

## 3. Wrap the first screen

```dart
MaterialApp(
  // ...existing theme, routes, localization...
  home: SancharieSplashGate(
    init: () async {
      // Move the app's existing start-up awaits here, for example:
      // await Firebase.initializeApp(...);
      // await authRepository.restoreSession();
      // await remoteConfig.fetchAndActivate();
    },
    child: const ExistingHomeOrAuthGate(),   // whatever `home:` was before
  ),
)
```

If the app uses `MaterialApp.router` (go_router), wrap the router's output
instead:

```dart
MaterialApp.router(
  routerConfig: router,
  builder: (context, child) => SancharieSplashGate(init: bootstrap, child: child!),
)
```

Keep `WidgetsFlutterBinding.ensureInitialized()` and `runApp` as they are.
Move only the slow awaits that currently run before `runApp` into `init`, so
the native launch screen isn't held while they run.

## 4. Checklist on real devices

Run these in **profile** mode (`flutter run --profile`):

- [ ] Android 12+ cold start: system splash, mark, intro, home. No jump in mark size.
- [ ] Android 8–11 cold start: same.
- [ ] iPhone cold start: launch storyboard, intro, home.
- [ ] Kill the app and relaunch: short 0.7 s intro.
- [ ] Dark mode on both platforms: navy throughout, no white flash.
- [ ] Reduce Motion (iOS) / Remove animations (Android): fades only.
- [ ] Airplane mode with a failing `init`: retry message, then recovery.
- [ ] Background the app during the intro, then return: it continues and hands off.
- [ ] DevTools performance overlay: no red frames during the intro.

If the mark looks a few pixels off between native and Flutter on one device,
change `SplashMetrics.markBox` (192) and re-render the PNGs.
