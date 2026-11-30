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
    if (c < 0.55) {
      return Color.lerp(const Color(0xFF4ADE80), const Color(0xFFFACC15), c / 0.55)!;
    }
    return Color.lerp(
      const Color(0xFFFACC15),
      const Color(0xFFF43F5E),
      (c - 0.55) / 0.45,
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

    const double barW = 80.0;
    const double barH = 10.0;
    const double yOff = -86.0;
    final double c = charge01.clamp(0.0, 1.0);
    final bool nearMax = c >= 0.82;
    final bool flashOn = nearMax && math.sin(_blinkClock) > 0.0;

    final RRect bg = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-barW / 2, yOff, barW, barH),
      const Radius.circular(6),
    );
    canvas.drawRRect(bg, Paint()..color = const Color(0xFF161A23).withValues(alpha: 0.92));

    final double fillW = (barW - 2.0) * c;
    if (fillW > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-barW / 2 + 1, yOff + 1, fillW, barH - 2),
          const Radius.circular(5),
        ),
        Paint()..color = flashOn ? Colors.white : _barColor(c),
      );
    }

    canvas.drawRRect(
      bg,
      Paint()
        ..color = nearMax
            ? (flashOn ? Colors.white : const Color(0xFFF43F5E))
            : Colors.white.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = nearMax ? 1.8 : 1.0,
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
        ? const Color(0xFFFF4D6D)
        : (isPerfectLanding ? const Color(0xFFFBBF24) : const Color(0xFFF43F8E));

    if (showArc) {
      final Paint dotPaint = Paint()..color = accent.withValues(alpha: 0.72);
      for (int i = 1; i < 11; i++) {
        final double t = i / 11;
        final double wx = startWx + (targetWx - startWx) * t;
        final double wy = startWy + (targetWy - startWy) * t;
        final Vector2 p = IsometricMath.worldToScreen(
          wx,
          wy,
          IsometricMath.parabolaZ(t, peakHeight),
        );
        canvas.drawCircle(Offset(p.x, p.y), 2.8, dotPaint);
      }
    }

    final Vector2 land = IsometricMath.worldToScreen(targetWx, targetWy, 0.0);
    final Offset center = Offset(land.x, land.y);

    if (!isSafeLanding) {
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 34, height: 18),
        Paint()
          ..color = accent.withValues(alpha: 0.92)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
      final Paint xPaint = Paint()
        ..color = accent
        ..strokeWidth = 2.6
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
        Paint()
          ..color = accent.withValues(alpha: 0.90)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 22, height: 12),
        Paint()
          ..color = accent.withValues(alpha: 0.70)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 8, height: 4.5),
        Paint()..color = accent,
      );
    } else {
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 32, height: 17),
        Paint()
          ..color = accent.withValues(alpha: 0.88)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 9, height: 5),
        Paint()..color = accent.withValues(alpha: 0.85),
      );
    }
  }
}

class LandingBurstEffect extends PositionComponent {
  final bool isPerfect;
  double _elapsed = 0.0;
  static const double _duration = 0.48;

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
    final double alpha = 1.0 - t;
    final Color ring = isPerfect ? const Color(0xFFFBBF24) : const Color(0xFFF43F8E);
    final Color spark = isPerfect ? const Color(0xFFFDE047) : const Color(0xFFFF80B5);

    final double rx = 18.0 + t * (isPerfect ? 60.0 : 42.0);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: rx * 2, height: rx * 1.04),
      Paint()
        ..color = ring.withValues(alpha: alpha * 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (isPerfect ? 3.2 : 2.4) * (1.0 - t * 0.45),
    );

    final int count = isPerfect ? 12 : 8;
    for (int i = 0; i < count; i++) {
      final double a = (i / count) * math.pi * 2.0;
      final double d = 14.0 + t * (isPerfect ? 52.0 : 38.0);
      canvas.drawCircle(
        Offset(math.cos(a) * d, math.sin(a) * d * 0.55),
        (isPerfect ? 3.8 : 2.8) * alpha,
        Paint()..color = spark.withValues(alpha: alpha),
      );
    }
  }
}

class FloatingFeedbackText extends PositionComponent {
  final String text;
  final Color color;
  double _elapsed = 0.0;
  static const double _duration = 0.95;

  FloatingFeedbackText({
    required Vector2 startPosition,
    required this.text,
    required this.color,
  }) : super(position: startPosition, priority: 85000);

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    position.y -= 44.0 * dt;
    if (_elapsed >= _duration) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final double t = (_elapsed / _duration).clamp(0.0, 1.0);
    final double alpha = (t < 0.7 ? 1.0 : 1.0 - (t - 0.7) / 0.3).clamp(0.0, 1.0);
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color.withValues(alpha: alpha),
          fontSize: 16,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.6,
          shadows: [
            Shadow(
              color: const Color(0xFF0B0D12).withValues(alpha: alpha * 0.9),
              blurRadius: 8,
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
  }
}