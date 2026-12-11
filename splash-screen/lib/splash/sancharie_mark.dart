import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'splash_style.dart';

/// The Sancharie mark (gold ticket with an S-shaped road and a location pin),
/// drawn as vectors so it stays sharp on every screen and can be animated.
///
/// All geometry is in a 240 x 240 design box and scaled to the paint size.
class SancharieMarkPainter extends CustomPainter {
  SancharieMarkPainter({
    this.sheen = -1,
    this.route = 0,
    this.pinLift = 0,
    this.pinPulse = 0,
    this.glow = 0,
  });

  /// Position of the specular light sweep across the ticket, -1 (off, left)
  /// to 2 (gone, right). Values between 0 and 1 are visible.
  final double sheen;

  /// 0..1 progress of the light travelling along the S road.
  final double route;

  /// 0..1 vertical lift of the pin (0 = resting on the ticket).
  final double pinLift;

  /// 0..1 ring pulse radiating from the pin head.
  final double pinPulse;

  /// 0..1 soft warm glow behind the mark.
  final double glow;

  static const _design = 240.0;
  static const _center = Offset(128, 140);
  static const _angle = -24 * math.pi / 180;
  static const _w = 170.0, _h = 88.0;

  static Path ticketLocal() {
    final body = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: _w, height: _h),
          const Radius.circular(11),
        ),
      );
    final cuts = Path()
      ..addOval(Rect.fromCircle(center: const Offset(-_w / 2, 0), radius: 14))
      ..addOval(Rect.fromCircle(center: const Offset(_w / 2, 0), radius: 14))
      ..addOval(Rect.fromCircle(center: const Offset(40, -_h / 2), radius: 5))
      ..addOval(Rect.fromCircle(center: const Offset(40, _h / 2), radius: 5));
    return Path.combine(PathOperation.difference, body, cuts);
  }

  static Path roadLocal() => Path()
    // A classic S: in at the top right, across, down, out at the bottom left.
    ..moveTo(14, -24)
    ..cubicTo(-6, -36, -56, -34, -52, -14)
    ..cubicTo(-48, 2, 10, -4, 12, 14)
    ..cubicTo(14, 32, -36, 38, -62, 22);

  static Matrix4 _ticketMatrix() => Matrix4.identity()
    ..translateByDouble(_center.dx, _center.dy, 0, 1)
    ..rotateZ(_angle);

  static Path ticketPath() => ticketLocal().transform(_ticketMatrix().storage);
  static Path roadPath() => roadLocal().transform(_ticketMatrix().storage);

  static Path pinPath() {
    const head = Offset(64, 66);
    const r = 30.0;
    const tip = Offset(64, 108);
    // Teardrop: tangents from the tip to the head circle.
    final d = tip.dy - head.dy;
    final a = math.acos(r / d);
    final left = Offset(head.dx - r * math.sin(a), head.dy + r * math.cos(a));
    final right = Offset(head.dx + r * math.sin(a), head.dy + r * math.cos(a));
    final sweepStart = math.pi / 2 + a;
    final drop = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(left.dx, left.dy)
      // Clockwise over the top of the head, from the left tangent to the right.
      ..arcTo(
        Rect.fromCircle(center: head, radius: r),
        sweepStart,
        2 * math.pi - 2 * a,
        false,
      )
      ..lineTo(right.dx, right.dy)
      ..close();
    final hole = Path()..addOval(Rect.fromCircle(center: head, radius: 11.5));
    return Path.combine(PathOperation.difference, drop, hole);
  }

  static const pinHead = Offset(64, 66);
  static const ball = Offset(64, 113);

  Shader _gold(Rect r) => const LinearGradient(
    begin: Alignment(-0.9, -1),
    end: Alignment(0.9, 1),
    colors: [
      SplashPalette.goldLight,
      SplashPalette.gold,
      SplashPalette.goldDeep,
      SplashPalette.bronze,
    ],
    stops: [0, 0.38, 0.78, 1],
  ).createShader(r);

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height) / _design;
    canvas.save();
    canvas.translate(
      (size.width - _design * s) / 2,
      (size.height - _design * s) / 2,
    );
    canvas.scale(s);

    const box = Rect.fromLTWH(0, 0, _design, _design);

    if (glow > 0) {
      canvas.drawCircle(
        const Offset(124, 128),
        118,
        Paint()
          ..shader =
              RadialGradient(
                colors: [
                  SplashPalette.gold.withValues(alpha: 0.34 * glow),
                  SplashPalette.gold.withValues(alpha: 0),
                ],
              ).createShader(
                Rect.fromCircle(center: const Offset(124, 128), radius: 118),
              ),
      );
    }

    final ticket = ticketPath();
    final road = roadPath();

    // Contact shadow, so the mark sits on the glass rather than floating.
    canvas.drawPath(
      ticket.shift(const Offset(0, 7)),
      Paint()
        ..color = const Color(0xFF6B3A05).withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    // Ticket body.
    canvas.drawPath(ticket, Paint()..shader = _gold(box));
    // Top-left highlight bevel.
    canvas.save();
    canvas.clipPath(ticket);
    canvas.drawPath(
      ticket.shift(const Offset(2.2, 3.2)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = const Color(0xFFFFF6CF).withValues(alpha: 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );
    canvas.restore();
    canvas.drawPath(
      ticket,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = SplashPalette.rim,
    );

    // Perforation.
    canvas.save();
    canvas.transform(_ticketMatrix().storage);
    final dash = Paint()..color = SplashPalette.groove.withValues(alpha: 0.85);
    for (var i = 0; i < 6; i++) {
      final y = -_h / 2 + 15 + i * 11.6;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(40, y), width: 4.6, height: 7.4),
          const Radius.circular(2),
        ),
        dash,
      );
    }
    canvas.restore();

    // S road: an engraved groove with a lit lower edge.
    canvas.drawPath(
      road,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 13
        ..color = SplashPalette.groove,
    );
    canvas.drawPath(
      road.shift(const Offset(0.8, 1.6)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 8.5
        ..shader = const LinearGradient(
          colors: [SplashPalette.goldDeep, SplashPalette.gold],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(box),
    );

    // Light travelling along the road: the journey.
    if (route > 0 && route < 1) {
      final metric = road.computeMetrics().first;
      final head = metric.length * route;
      final tail = math.max(0.0, head - metric.length * 0.38);
      final trail = metric.extractPath(tail, head);
      final tangent = metric.getTangentForOffset(head);
      canvas.drawPath(
        trail,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 5
          ..color = const Color(0xFFFFFBEA).withValues(alpha: 0.9)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
      );
      if (tangent != null) {
        canvas.drawCircle(
          tangent.position,
          7,
          Paint()
            ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.75)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
        canvas.drawCircle(
          tangent.position,
          3,
          Paint()..color = const Color(0xFFFFFFFF),
        );
      }
    }

    // Specular sheen sweeping across the ticket.
    if (sheen > -0.4 && sheen < 1.4) {
      canvas.save();
      canvas.clipPath(ticket);
      final x = -60 + sheen * 360;
      canvas.drawRect(
        box,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(x - 36, 0),
            Offset(x + 36, 40),
            [
              const Color(0x00FFFFFF),
              const Color(0xB3FFFFFF),
              const Color(0x00FFFFFF),
            ],
            [0, 0.5, 1],
          )
          ..blendMode = BlendMode.softLight,
      );
      canvas.restore();
    }

    // Pin and the ball that joins it to the ticket.
    canvas.drawCircle(
      ball.translate(0, 2),
      7.5,
      Paint()
        ..color = const Color(0xFF6B3A05).withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawCircle(
      ball,
      7,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.4, -0.5),
          colors: [
            SplashPalette.goldLight,
            SplashPalette.goldDeep,
            SplashPalette.bronze,
          ],
        ).createShader(Rect.fromCircle(center: ball, radius: 7)),
    );

    final lift = -14 * pinLift;
    canvas.save();
    canvas.translate(0, lift);
    final pin = pinPath();
    canvas.drawPath(
      pin.shift(const Offset(0, 5)),
      Paint()
        ..color = const Color(
          0xFF6B3A05,
        ).withValues(alpha: 0.18 + 0.1 * (1 - pinLift))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5 + 6 * pinLift),
    );
    canvas.drawPath(
      pin,
      Paint()..shader = _gold(const Rect.fromLTWH(30, 30, 70, 85)),
    );
    canvas.drawPath(
      pin,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = SplashPalette.rim,
    );
    // Inner shadow of the ring hole.
    canvas.drawCircle(
      pinHead,
      11.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = SplashPalette.groove.withValues(alpha: 0.9),
    );
    if (pinPulse > 0 && pinPulse < 1) {
      canvas.drawCircle(
        pinHead,
        30 + 34 * pinPulse,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2 * (1 - pinPulse)
          ..color = SplashPalette.gold.withValues(alpha: 0.55 * (1 - pinPulse)),
      );
    }
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(SancharieMarkPainter old) =>
      old.sheen != sheen ||
      old.route != route ||
      old.pinLift != pinLift ||
      old.pinPulse != pinPulse ||
      old.glow != glow;
}

/// Static mark, for app bars, empty states or about screens.
class SancharieMark extends StatelessWidget {
  const SancharieMark({super.key, this.size = SplashMetrics.markBox});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Sancharie',
    image: true,
    child: CustomPaint(
      size: Size.square(size),
      painter: SancharieMarkPainter(),
    ),
  );
}
