import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sancharie_mark.dart';
import 'splash_style.dart';

/// Wraps the app's first real screen with the Sancharie launch intro.
///
/// * The native launch screen (flutter_native_splash) shows the gold mark on
///   ivory, or on navy in dark mode. The first Flutter frame draws the same
///   mark at the same size and place, so the hand-off cannot be seen.
/// * [init] (Firebase, session restore, remote config…) starts at once and runs
///   in parallel with the intro. The intro never adds waiting time of its own
///   beyond its short animation.
/// * The first launch after install or update plays the full intro; later
///   launches play a 0.7 s version. Reduce Motion / "remove animations" gets
///   fades only.
/// * If [init] is slow, a quiet progress line appears; if it throws, an inline
///   retry is shown instead of a blank screen.
class SancharieSplashGate extends StatefulWidget {
  const SancharieSplashGate({
    super.key,
    required this.init,
    required this.child,
    this.introVersion = 1,
    this.forceCold,
  });

  /// App start-up work. The home screen is shown only after it completes.
  final Future<void> Function() init;

  /// The first real screen, built once the intro hands off.
  final Widget child;

  /// Bump to replay the full intro once for everyone (e.g. after a rebrand).
  final int introVersion;

  /// Test hook: force the cold (true) or warm (false) intro.
  final bool? forceCold;

  @override
  State<SancharieSplashGate> createState() => _SancharieSplashGateState();
}

enum _Phase { intro, exiting, done }

class _SancharieSplashGateState extends State<SancharieSplashGate>
    with TickerProviderStateMixin {
  static const _seenKey = 'sancharie_splash_intro_seen';

  late final AnimationController _intro = AnimationController(vsync: this);
  late final AnimationController _exit = AnimationController(
    vsync: this,
    duration: SplashMotion.exit,
  );

  _Phase _phase = _Phase.intro;
  bool _cold = true;
  bool _initDone = false;
  bool _introDone = false;
  bool _slow = false;
  Object? _error;
  Timer? _slowTimer;

  @override
  void initState() {
    super.initState();
    _runInit();
    _startIntro();
    _exit.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        setState(() => _phase = _Phase.done);
      }
    });
  }

  Future<void> _startIntro() async {
    var cold = widget.forceCold ?? true;
    if (widget.forceCold == null) {
      try {
        final prefs = await SharedPreferences.getInstance().timeout(
          const Duration(milliseconds: 250),
        );
        cold = (prefs.getInt(_seenKey) ?? 0) < widget.introVersion;
        if (cold) unawaited(prefs.setInt(_seenKey, widget.introVersion));
      } catch (_) {
        cold =
            false; // storage unavailable or slow: never block, play the short intro
      }
    }
    if (!mounted) return;
    setState(() => _cold = cold);
    _intro.duration = cold ? SplashMotion.cold : SplashMotion.warm;
    await _intro.forward().orCancel.catchError((_) {});
    if (!mounted) return;
    _introDone = true;
    _maybeExit();
  }

  Future<void> _runInit() async {
    _slowTimer?.cancel();
    _slowTimer = Timer(SplashMotion.slowHint, () {
      if (mounted && !_initDone) setState(() => _slow = true);
    });
    try {
      await widget.init();
      if (!mounted) return;
      _initDone = true;
      _slowTimer?.cancel();
      _maybeExit();
    } catch (e) {
      _slowTimer?.cancel();
      if (mounted) setState(() => _error = e);
    }
  }

  void _retry() {
    setState(() {
      _error = null;
      _slow = false;
    });
    _runInit();
  }

  void _maybeExit() {
    if (!_initDone || !_introDone || _phase != _Phase.intro) return;
    setState(() => _phase = _Phase.exiting);
    _exit.forward();
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    _intro.dispose();
    _exit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == _Phase.done) return widget.child;

    final splash = _SplashScene(
      intro: _intro,
      cold: _cold,
      slow: _slow && _error == null,
      error: _error,
      onRetry: _retry,
    );

    if (_phase == _Phase.intro) return splash;

    // Exiting: home fades in underneath while the splash lifts away.
    final t = CurvedAnimation(parent: _exit, curve: SplashMotion.leave);
    return Stack(
      fit: StackFit.expand,
      children: [
        FadeTransition(opacity: t, child: widget.child),
        IgnorePointer(
          child: FadeTransition(
            opacity: ReverseAnimation(t),
            child: ScaleTransition(
              scale: Tween(begin: 1.0, end: 1.04).animate(t),
              child: splash,
            ),
          ),
        ),
      ],
    );
  }
}

class _SplashScene extends StatelessWidget {
  const _SplashScene({
    required this.intro,
    required this.cold,
    required this.slow,
    required this.error,
    required this.onRetry,
  });

  final Animation<double> intro;
  final bool cold;
  final bool slow;
  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final dark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final reduced = SplashMotion.reduced(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Semantics(
        label: 'Sancharie. Travel Made Simple. Loading.',
        liveRegion: true,
        // Gives Text a proper default style (no debug underline) without
        // painting anything: the gate sits above MaterialApp's Scaffold.
        child: Material(
          type: MaterialType.transparency,
          child: ColoredBox(
            color: dark ? SplashPalette.night : SplashPalette.ivory,
            child: CustomPaint(
              painter: _BackdropPainter(dark: dark, t: intro),
              child: LayoutBuilder(
                builder: (context, c) => AnimatedBuilder(
                  animation: intro,
                  builder: (context, _) =>
                      _frame(context, c, intro.value, dark, reduced),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Interval helper: maps the intro clock to 0..1 inside [a, b].
  static double _iv(
    double t,
    double a,
    double b, [
    Curve curve = SplashMotion.enter,
  ]) => curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  Widget _frame(
    BuildContext context,
    BoxConstraints c,
    double t,
    bool dark,
    bool reduced,
  ) {
    final w = c.maxWidth, h = c.maxHeight;
    final pad = MediaQuery.paddingOf(context);
    final compact = h < 600;

    // Timeline (fractions of the intro). Warm launches compress everything.
    final glow = _iv(t, 0.0, cold ? 0.35 : 0.5);
    final disc = _iv(t, cold ? 0.05 : 0.0, cold ? 0.40 : 0.5);
    final sheen = reduced || !cold
        ? -1.0
        : -0.2 + 1.4 * _iv(t, 0.15, 0.55, Curves.easeInOut);
    final route = reduced || !cold
        ? 0.0
        : _iv(t, 0.24, 0.74, Curves.easeInOutCubic);
    final pinUp = reduced || !cold
        ? 0.0
        : _iv(t, 0.30, 0.42) - _iv(t, 0.42, 0.56, Curves.easeInCubic);
    final pulse = reduced || !cold ? 0.0 : _iv(t, 0.54, 0.82, Curves.easeOut);
    final settle = reduced
        ? 0.0
        : _iv(t, cold ? 0.50 : 0.10, cold ? 0.80 : 0.65, SplashMotion.settle);
    final word = _iv(t, cold ? 0.58 : 0.25, cold ? 0.86 : 0.85);
    final tag = _iv(t, cold ? 0.68 : 0.35, cold ? 0.93 : 0.95);
    final foot = _iv(t, cold ? 0.76 : 0.45, 1.0);

    final settledSize = compact ? 120.0 : SplashMetrics.markSettled;
    final markSize =
        SplashMetrics.markBox + (settledSize - SplashMetrics.markBox) * settle;
    final lift = (compact ? 54.0 : 66.0) * settle;
    final markCenter = Offset(w / 2, h / 2 - lift);
    final reducedShift = reduced
        ? 30.0
        : 0.0; // reduced motion: text sits lower, mark never moves
    // Clear of the glass disc (radius 0.62 x mark) with breathing room.
    final textTop = markCenter.dy + markSize * 0.62 + 20 + reducedShift;

    final navy = dark ? SplashPalette.pearl : SplashPalette.navy;
    final ink = dark ? SplashPalette.mist : SplashPalette.ink;
    final red = dark ? SplashPalette.redNight : SplashPalette.red;

    return Stack(
      children: [
        // Glass disc behind the mark.
        Positioned(
          left: markCenter.dx - markSize * 0.62,
          top: markCenter.dy - markSize * 0.62,
          width: markSize * 1.24,
          height: markSize * 1.24,
          child: Opacity(
            opacity: disc,
            child: Transform.scale(
              scale: reduced ? 1 : 0.9 + 0.1 * disc,
              child: _GlassDisc(dark: dark),
            ),
          ),
        ),
        Positioned(
          left: markCenter.dx - markSize / 2,
          top: markCenter.dy - markSize / 2,
          width: markSize,
          height: markSize,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: SancharieMarkPainter(
                sheen: sheen,
                route: route,
                pinLift: pinUp,
                pinPulse: pulse,
                glow: glow * (dark ? 0.8 : 0.55),
              ),
            ),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          top: textTop,
          child: Column(
            children: [
              Opacity(
                opacity: word,
                child: Transform.translate(
                  offset: Offset(0, reduced ? 0 : 10 * (1 - word)),
                  child: _Wordmark(
                    navy: navy,
                    spacing: reduced ? 7 : 7 + 9 * (1 - word),
                    size: compact ? 26 : 31,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Opacity(
                opacity: word,
                child: Container(
                  width: 44 * (reduced ? 1 : word),
                  height: 2,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(1),
                    gradient: LinearGradient(colors: [SplashPalette.gold, red]),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Opacity(
                opacity: tag,
                child: Transform.translate(
                  offset: Offset(0, reduced ? 0 : 8 * (1 - tag)),
                  child: Text(
                    'Travel Made Simple.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: compact ? 15 : 16.5,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.2,
                      color: ink,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              _Status(
                slow: slow,
                error: error,
                onRetry: onRetry,
                dark: dark,
                ink: ink,
              ),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: pad.bottom + (compact ? 20 : 34),
          child: Opacity(
            opacity: foot,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Eyebrow('SMART TRAVEL', color: ink),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: red,
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox.square(dimension: 4),
                      ),
                    ),
                    _Eyebrow('ZERO HASSLE', color: ink),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark({
    required this.navy,
    required this.spacing,
    required this.size,
  });
  final Color navy;
  final double spacing;
  final double size;

  @override
  Widget build(BuildContext context) {
    final gold = TextStyle(
      foreground: Paint()
        ..shader = const LinearGradient(
          colors: [SplashPalette.gold, SplashPalette.goldDeep],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, 0, size, size * 1.2)),
    );
    final base = TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w800,
      letterSpacing: spacing,
      color: navy,
      height: 1,
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text.rich(
        TextSpan(
          style: base,
          children: [
            TextSpan(text: 'S', style: gold),
            const TextSpan(text: 'ANCHAR'),
            TextSpan(text: 'I', style: gold),
            const TextSpan(text: 'E'),
          ],
        ),
        textAlign: TextAlign.center,
        semanticsLabel: 'Sancharie',
      ),
    );
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text, {required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 2.6,
      color: color.withValues(alpha: 0.85),
    ),
  );
}

/// Frosted glass disc with a rim light. Painted, not a BackdropFilter: the
/// backdrop is a smooth gradient, so a real blur would cost GPU for nothing.
class _GlassDisc extends StatelessWidget {
  const _GlassDisc({required this.dark});
  final bool dark;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: dark
            ? [const Color(0x24FFFFFF), const Color(0x08FFFFFF)]
            : [const Color(0xD9FFFFFF), const Color(0x73FFFFFF)],
      ),
      border: Border.all(
        color: dark ? const Color(0x33FFFFFF) : const Color(0xF2FFFFFF),
        width: 1.2,
      ),
      boxShadow: [
        BoxShadow(
          color: (dark ? Colors.black : const Color(0xFF8A5A12)).withValues(
            alpha: dark ? 0.45 : 0.10,
          ),
          blurRadius: 40,
          offset: const Offset(0, 18),
        ),
        BoxShadow(
          color: SplashPalette.gold.withValues(alpha: dark ? 0.10 : 0.16),
          blurRadius: 60,
          spreadRadius: -6,
        ),
      ],
    ),
    child: DecoratedBox(
      // Rim light on the upper-left edge.
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.55, -0.7),
          radius: 0.9,
          colors: [
            Colors.white.withValues(alpha: dark ? 0.10 : 0.55),
            Colors.white.withValues(alpha: 0),
          ],
        ),
      ),
    ),
  );
}

class _Status extends StatelessWidget {
  const _Status({
    required this.slow,
    required this.error,
    required this.onRetry,
    required this.dark,
    required this.ink,
  });
  final bool slow;
  final Object? error;
  final VoidCallback onRetry;
  final bool dark;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (error != null) {
      child = Column(
        key: const ValueKey('error'),
        children: [
          Text(
            "We couldn't get things ready.\nCheck your connection and try again.",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.35, color: ink),
          ),
          const SizedBox(height: 14),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              foregroundColor: dark ? SplashPalette.night : Colors.white,
              backgroundColor: SplashPalette.goldDeep,
              minimumSize: const Size(140, 44),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
            child: const Text('Try again'),
          ),
        ],
      );
    } else if (slow) {
      child = Column(
        key: const ValueKey('slow'),
        children: [
          SizedBox(
            width: 120,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                minHeight: 2.5,
                color: SplashPalette.gold,
                backgroundColor: SplashPalette.gold.withValues(alpha: 0.18),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Getting your journey ready…',
            style: TextStyle(fontSize: 13, color: ink),
          ),
        ],
      );
    } else {
      child = const SizedBox(key: ValueKey('none'), height: 0);
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: child,
    );
  }
}

/// Ivory (or night navy) with a warm gold bloom top-right and a faint red
/// bloom bottom-left: depth without noise.
class _BackdropPainter extends CustomPainter {
  _BackdropPainter({required this.dark, required this.t}) : super(repaint: t);
  final bool dark;
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final a = Curves.easeOut.transform((t.value / 0.45).clamp(0.0, 1.0));
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          // Starts flat, exactly like the native launch screen, then deepens.
          colors: dark
              ? [
                  SplashPalette.night,
                  Color.lerp(SplashPalette.night, SplashPalette.nightDeep, a)!,
                ]
              : [
                  SplashPalette.ivory,
                  Color.lerp(SplashPalette.ivory, SplashPalette.ivoryDeep, a)!,
                ],
        ).createShader(rect),
    );
    void bloom(Offset c, double r, Color color, double alpha) =>
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..shader = RadialGradient(
              colors: [
                color.withValues(alpha: alpha * a),
                color.withValues(alpha: 0),
              ],
            ).createShader(Rect.fromCircle(center: c, radius: r)),
        );
    final m = size.shortestSide;
    bloom(
      Offset(size.width * 0.92, size.height * 0.08),
      m * 0.95,
      SplashPalette.gold,
      dark ? 0.16 : 0.22,
    );
    bloom(
      Offset(size.width * 0.05, size.height * 0.95),
      m * 0.85,
      SplashPalette.red,
      dark ? 0.14 : 0.07,
    );
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.dark != dark;
}
