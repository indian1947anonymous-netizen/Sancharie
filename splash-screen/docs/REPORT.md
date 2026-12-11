# Sancharie splash: research, skills and test report (2026-12-11)

## 1. GitHub repositories researched

| Repo | Stars / license / last push | Verdict |
| --- | --- | --- |
| tsnAnh/mobile-assets-skills | 1 / none / 2026-06 | **Skipped.** No license; depends on Nano Banana API scripts |
| orbitextechlab/taste-mobile-app-skill | 3 / MIT / 2026-10 | **Imported.** Art direction, Flutter stack guide |
| obatried/mobile-taste | 1 / MIT / 2026-05 | **Skipped.** React Native / Expo only; Sancharie is Flutter |
| orbitextechlab/mobile-app-studio | 3 / MIT / 2026-10 | **Imported.** Device QA and motion audit |
| awesome-skills/mobile-app-design | 116 / none / 2026-02 | **Skipped.** No license; React Native focused; overlaps the material-3 and Apple HIG skills |
| hamen/material-3-skill | 1662 / MIT / 2026-07 | **Imported.** Material 3, Flutter section |
| CarlosZiegler/apple-hig-skills | 12 / MIT / 2026-10 | **Imported** (3 of 21 subskills) |
| AyushRajSinghParihar/apple-human-interface-skills | 31 / custom / 2026-12 | Skipped. Non-standard license; CarlosZiegler covers the same ground under MIT |
| farhansadikgalib/flutter-claude-skills | 0 / MIT / 2026-12 | **Imported** (5 of 25 skills). Flutter motion, premium UX, performance, goldens |
| Harishwarrior/flutter-claude-skills | 72 / MIT / 2026-10 | Skipped. Testing, security and toolchain only; nothing for splash or motion |
| uianimation/rive-skill | 11 / MIT / 2026-09 | **Imported.** Rive authoring and runtime guidance |
| BowTiedSwan/rive-skills | 36 / none | Skipped. No license; React/Luau focus |
| xenitV1/liquid-glass-skill | 25 / MIT / 2026-10 | **Imported.** Liquid Glass on any platform, including Flutter |
| haider-nawaz/liquid-glass-skill, heyparsadev/liquid-glass-skill | 97, 21 | Skipped. SwiftUI-only |
| (search) Lottie skills | none found | No maintained Lottie skill exists on GitHub. See section 5 |

## 2. Skills imported, in `~/.claude/skills/`

Only Markdown instruction and reference files plus LICENSE were installed.
Every file was read and scanned first. Bundled scripts (`verify.dart`, `.ps1`,
`.py`, `.sh`) were **not** installed or run.

| Skill folder | From | Purpose |
| --- | --- | --- |
| `flutter-motion-design` | farhansadikgalib | Motion rules: durations, curves, reduced motion |
| `flutter-premium-ux` | farhansadikgalib | Polish and hierarchy for Flutter screens |
| `flutter-image-perf` | farhansadikgalib | Image decode and memory |
| `flutter-golden-tests` | farhansadikgalib | Widget and golden tests |
| `flutter-app-size` | farhansadikgalib | APK/IPA size |
| `material-3` | hamen | Material 3 tokens, theming, Flutter |
| `apple-design-foundations` | CarlosZiegler | HIG color, materials, motion, branding |
| `apple-design-patterns` | CarlosZiegler | HIG launching, loading, onboarding |
| `apple-design-ios` | CarlosZiegler | iPhone layout and adaptivity |
| `rive` | uianimation | Rive state machines and runtimes |
| `taste-mobile-app` | orbitextechlab | Art direction for mobile screens |
| `mobile-app-studio` | orbitextechlab | Pre-launch device QA and motion audit |
| `liquid-glass` | xenitV1 | Liquid Glass look and fallbacks |

No name clashes with existing skills.

## 3. Dependencies added to the splash project

* `shared_preferences ^2.5.5` (runtime): remembers that the full intro has been seen.
* `flutter_native_splash ^2.4.7` (dev only): generates the native launch screens.

## 4. Existing Sancharie app: what was found

* The Flutter source of `com.sancharie.sancharie_app` is **not on this Mac**,
  and not in `indian1947anonymous-netizen/Sancharie` (2 images) or
  `Phenix42/Sancharie` (Vite web app, backend, admin).
* So the splash was built as a drop-in module in a standalone Flutter project,
  with an integration guide. Existing booking, auth and navigation code was not
  touched, because it wasn't available.
* Brand source: the glossy gold ticket + pin logo (also on the Play Store
  listing), redrawn as vectors.

## 5. Animation technology choices

* **Native platform animation (chosen).** One `AnimationController` driving
  `CustomPainter`s: the fastest start, no runtime to load, and it reacts to
  dark mode and Reduce Motion.
* **Lottie: not used.** A Lottie file needs the `lottie` runtime and a JSON
  parse at cold start. The 22 Sancharie Lottie files on the Desktop are
  in-app states (payment, seat selection, and so on), not a logo reveal.
* **Rive: not used.** Nothing is interactive on a splash. A Rive runtime would
  add start-up cost and app size for no benefit. The `rive` skill is installed
  for later in-app micro-interactions.

## 6. Test results

**Automated (`flutter test`): 20 / 20 pass**

* Cold launch: full intro, home only after it finishes, first launch remembered
* Warm launch: hands off in about 1 s
* Slow start-up: progress hint at 2.4 s, no blank screen, then home
* Failed start-up: retry shown; retry recovers
* Reduced motion reaches home
* Dark appearance uses the night background
* No overflow and correct hand-off at 7 sizes × light/dark: iPhone SE
  320×568, small Android 360×640, iPhone 15 393×852, iPhone 15 Pro Max 430×932,
  Pixel 8 Pro 412×915, iPad mini 744×1133, phone landscape 852×393

**Builds**

* `flutter analyze`: no issues
* `flutter build apk --release`: OK (native splash resources compile, including
  Android 12 `values-v31` and night variants) →
  `Sancharie-Splash-Demo.apk`
* `flutter build web`: OK, used for the renders below

**Rendered (Flutter web in a phone-size browser viewport)**

`docs/screenshots/`: first frame, glass + light sweep, route light + pin lift,
final light, final dark, hand-off to home on iPhone SE.

**Not tested (no device available)**

* No Android emulator image or phone was connected, and Xcode isn't installed,
  so the intro was **not run on a real Android or iOS device**. Smoothness in
  profile mode, the native-to-Flutter hand-off on hardware, and the iOS
  storyboard are unverified. Sideload `Sancharie-Splash-Demo.apk` and run the
  checklist in INTEGRATION.md.

## 7. Remaining issues

1. Integrating into the real app needs its source (see INTEGRATION.md).
2. The mark is a faithful vector redraw of the glossy logo, not the original
   raster. Have the brand owner approve it.
3. The wordmark uses the platform font (SF Pro / Roboto). Swap in a brand font
   in `_Wordmark` if there is one.
4. iOS build is unverified because Xcode is missing on this Mac.
