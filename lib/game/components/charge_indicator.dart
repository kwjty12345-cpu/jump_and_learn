import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../physics/isometric_math.dart';

/// Overhead direct-response charge bar; flashes rapidly above 82% as auto-jump warning.
class ChargeIndicator extends PositionComponent {
  double charge01 = 0.0;
  bool visible = false;
  double _blinkClock = 0.0;

  ChargeIndicator() : super(priority: 90000);

  Color _barColor(double t) {
    final double c = t.clamp(0.0, 1.0);
    if (c < 0.52) {
      return Color.lerp(
        const Color(0xFF00C2A8),
        const Color(0xFFFFB84D),
        c / 0.52,
      )!;
    }
    return Color.lerp(
      const Color(0xFFFFB84D),
      const Color(0xFFFF4D8D),
      (c - 0.52) / 0.48,
    )!;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _blinkClock = (visible && charge01 >= 0.80) ? _blinkClock + dt * 26.0 : 0.0;
  }

  @override
  void render(Canvas canvas) {
    if (!visible || charge01 <= 0.005) return;

    const double barW = 84.0;
    const double barH = 11.0;
    const double yOff = -92.0;
    final double c = charge01.clamp(0.0, 1.0);
    final bool nearMax = c >= 0.82;
    final bool flashOn = nearMax && math.sin(_blinkClock) > 0.0;

    final RRect bg = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-barW / 2, yOff, barW, barH),
      const Radius.circular(6),
    );

    // Soft floating shadow for bright-sky legibility
    canvas.drawRRect(
      bg.shift(const Offset(0, 3)),
      Paint()
        ..color = const Color(0xFF475569).withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    // Frosted white capsule track
    canvas.drawRRect(
      bg,
      Paint()..color = Colors.white.withValues(alpha: 0.90),
    );

    final double fillW = (barW - 4.0) * c;
    if (fillW > 0) {
      final Color activeColor =
          flashOn ? const Color(0xFFF43F5E) : _barColor(c);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-barW / 2 + 2, yOff + 2, fillW, barH - 4),
          const Radius.circular(4.5),
        ),
        Paint()..color = activeColor,
      );
    }

    canvas.drawRRect(
      bg,
      Paint()
        ..color = nearMax
            ? (flashOn ? const Color(0xFFF43F5E) : const Color(0xFFFF4D8D))
            : const Color(0xFF94A3B8).withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = nearMax ? 1.8 : 1.1,
    );
  }
}

/// Accessible landing preview synced 1:1 with hit-test:
/// Safe = pink ring, Perfect = double gold ring, Fall = red ring + X cross.
class JumpTrajectoryPreview extends PositionComponent {
  bool visible = false;
  bool showArc = true;
  bool isSafeLanding = true;
  bool isPerfectLanding = false;

  double startWx = 0.0;
  double startWy = 0.0;
  double targetWx = 0.0;
  double targetWy = 0.0;
  double peakHeight = 115.0;

  JumpTrajectoryPreview() : super(priority: 65000);

  @override
  void render(Canvas canvas) {
    if (!visible) return;

    final Color accent = !isSafeLanding
        ? const Color(0xFFF43F5E)
        : (isPerfectLanding ? const Color(0xFFFFB84D) : const Color(0xFFFF4D8D));

    if (showArc) {
      final Paint haloPaint = Paint()..color = Colors.white.withValues(alpha: 0.85);
      final Paint dotPaint = Paint()..color = accent.withValues(alpha: 0.90);
      for (int i = 1; i < 11; i++) {
        final double t = i / 11;
        final double wx = startWx + (targetWx - startWx) * t;
        final double wy = startWy + (targetWy - startWy) * t;
        final Vector2 p = IsometricMath.worldToScreen(
          wx,
          wy,
          IsometricMath.parabolaZ(t, peakHeight),
        );
        final Offset pt = Offset(p.x, p.y);
        canvas.drawCircle(pt, 4.2, haloPaint);
        canvas.drawCircle(pt, 2.8, dotPaint);
      }
    }

    final Vector2 land = IsometricMath.worldToScreen(targetWx, targetWy, 0.0);
    final Offset center = Offset(land.x, land.y);

    if (!isSafeLanding) {
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 34, height: 18),
        Paint()
          ..color = const Color(0xFFF43F5E).withValues(alpha: 0.14)
          ..style = PaintingStyle.fill,
      );
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 34, height: 18),
        Paint()
          ..color = accent.withValues(alpha: 0.95)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6,
      );
      final Paint xPaint = Paint()
        ..color = accent
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(center.dx - 7, center.dy - 4.5),
        Offset(center.dx + 7, center.dy + 4.5),
        xPaint,
      );
      canvas.drawLine(
        Offset(center.dx + 7, center.dy - 4.5),
        Offset(center.dx - 7, center.dy + 4.5),
        xPaint,
      );
    } else if (isPerfectLanding) {
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 38, height: 20),
        Paint()..color = accent.withValues(alpha: 0.16),
      );
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 38, height: 20),
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6,
      );
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 22, height: 12),
        Paint()
          ..color = accent.withValues(alpha: 0.80)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9,
      );
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 8.5, height: 4.8),
        Paint()..color = accent,
      );
    } else {
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 32, height: 17),
        Paint()..color = accent.withValues(alpha: 0.12),
      );
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 32, height: 17),
        Paint()
          ..color = accent.withValues(alpha: 0.92)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 9, height: 5),
        Paint()..color = accent.withValues(alpha: 0.90),
      );
    }
  }
}

class LandingBurstEffect extends PositionComponent {
  final bool isPerfect;
  double _elapsed = 0.0;
  static const double _duration = 0.56;

  LandingBurstEffect({required Vector2 screenPosition, this.isPerfect = false})
      : super(position: screenPosition, priority: 80000);

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= _duration) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final double t = (_elapsed / _duration).clamp(0.0, 1.0);
    final double ease = 1.0 - math.pow(1.0 - t, 3).toDouble();
    final double alpha = (1.0 - t).clamp(0.0, 1.0);

    final Color ring =
        isPerfect ? const Color(0xFFFFB84D) : const Color(0xFFFF4D8D);
    final Color secondary =
        isPerfect ? const Color(0xFFFF4D8D) : const Color(0xFF00C2A8);

    // Primary isometric water-ripple ring
    final double rx1 = 16.0 + ease * (isPerfect ? 64.0 : 46.0);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: rx1 * 2, height: rx1 * 1.04),
      Paint()
        ..color = ring.withValues(alpha: alpha * 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (isPerfect ? 3.4 : 2.5) * (1.0 - t * 0.5),
    );

    // Delayed secondary inner ripple
    if (t > 0.12) {
      final double t2 = ((t - 0.12) / 0.88).clamp(0.0, 1.0);
      final double rx2 = 10.0 + t2 * (isPerfect ? 44.0 : 30.0);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: rx2 * 2, height: rx2 * 1.04),
        Paint()
          ..color = secondary.withValues(alpha: (1.0 - t2) * 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * (1.0 - t2 * 0.5),
      );
    }

    // Radial pastel particles hopping up and outward
    final int count = isPerfect ? 14 : 8;
    for (int i = 0; i < count; i++) {
      final double a = (i / count) * math.pi * 2.0 + 0.25;
      final double d = 14.0 + ease * (isPerfect ? 58.0 : 40.0);
      final double lift = math.sin(t * math.pi) * (isPerfect ? 26.0 : 16.0);
      final Offset pos = Offset(
        math.cos(a) * d,
        math.sin(a) * d * 0.54 - lift,
      );
      final Color pColor = i.isEven ? ring : secondary;
      final double r = (isPerfect ? 4.2 : 3.0) * alpha;
      canvas.drawCircle(pos, r, Paint()..color = pColor.withValues(alpha: alpha));
    }
  }
}

class FloatingFeedbackText extends PositionComponent {
  final String text;
  final Color color;
  double _elapsed = 0.0;
  static const double _duration = 1.05;

  FloatingFeedbackText({
    required Vector2 startPosition,
    required this.text,
    required this.color,
  }) : super(position: startPosition, priority: 85000);

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    position.y -= 42.0 * dt;
    if (_elapsed >= _duration) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final double t = (_elapsed / _duration).clamp(0.0, 1.0);
    final double alpha =
        (t < 0.72 ? 1.0 : 1.0 - (t - 0.72) / 0.28).clamp(0.0, 1.0);

    // Snappy elastic pop-in scale
    final double popT = (t / 0.18).clamp(0.0, 1.0);
    final double popScale = popT < 1.0
        ? (0.65 + 0.45 * math.sin(popT * math.pi * 0.75))
        : 1.0;

    final TextPainter fillTp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color.withValues(alpha: alpha),
          fontSize: 16,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.7,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    canvas.save();
    canvas.scale(popScale, popScale);

    // Crisp frosted white pill behind text for 4.5:1+ contrast on bright sky
    final RRect badge = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: fillTp.width + 22,
        height: fillTp.height + 10,
      ),
      const Radius.circular(14),
    );
    canvas.drawRRect(
      badge.shift(const Offset(0, 3)),
      Paint()
        ..color = const Color(0xFF475569).withValues(alpha: 0.16 * alpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawRRect(
      badge,
      Paint()..color = Colors.white.withValues(alpha: 0.92 * alpha),
    );
    canvas.drawRRect(
      badge,
      Paint()
        ..color = color.withValues(alpha: 0.45 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    fillTp.paint(canvas, Offset(-fillTp.width / 2, -fillTp.height / 2));
    canvas.restore();
  }
}