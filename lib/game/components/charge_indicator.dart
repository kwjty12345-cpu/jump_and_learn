import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../physics/isometric_math.dart';

/// Overhead charge bar floating cleanly above the player's head.
/// Directly reflects true [charge01] with zero easing delay (Green -> Yellow -> Red).
class ChargeIndicator extends PositionComponent {
  double charge01 = 0.0;
  bool visible = false;

  ChargeIndicator() : super(priority: 90000);

  Color _barColor(double t) {
    final double clamped = t.clamp(0.0, 1.0);
    if (clamped < 0.55) {
      return Color.lerp(
        const Color(0xFF43A047), // Green
        const Color(0xFFFBC02D), // Yellow
        clamped / 0.55,
      )!;
    }
    return Color.lerp(
      const Color(0xFFFBC02D), // Yellow
      const Color(0xFFE53935), // Red
      (clamped - 0.55) / 0.45,
    )!;
  }

  @override
  void render(Canvas canvas) {
    if (!visible || charge01 <= 0.005) return;

    const double barWidth = 76.0;
    const double barHeight = 9.0;
    const double yOffset = -84.0; // Positioned neatly above player's head

    final RRect bgRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-barWidth / 2, yOffset, barWidth, barHeight),
      const Radius.circular(6),
    );

    // Subtle elevation shadow + white capsule background
    canvas.drawRRect(
      bgRect.shift(const Offset(0, 2)),
      Paint()..color = Colors.black.withValues(alpha: 0.12),
    );
    canvas.drawRRect(
      bgRect,
      Paint()..color = Colors.white.withValues(alpha: 0.96),
    );

    final double clamped = charge01.clamp(0.0, 1.0);
    final Color fillColor = _barColor(clamped);
    final double fillWidth = (barWidth - 2.0) * clamped;

    if (fillWidth > 0) {
      final RRect fillRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(-barWidth / 2 + 1, yOffset + 1, fillWidth, barHeight - 2),
        const Radius.circular(5),
      );
      canvas.drawRRect(fillRect, Paint()..color = fillColor);
    }

    canvas.drawRRect(
      bgRect,
      Paint()
        ..color = const Color(0xFFCBD2DF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }
}

/// Accessible landing trajectory preview synced 1:1 with the actual hit-test:
/// - Safe landing: solid pink accent ring + center dot
/// - Perfect center zone: double golden ring + star dot
/// - Gap fall: red ring + crisp X cross mark (distinguishable without relying on color alone)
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

    final Color accentColor = !isSafeLanding
        ? const Color(0xFFE53935) // Red: will fall
        : (isPerfectLanding
            ? const Color(0xFFFFA000) // Gold: Perfect center
            : const Color(0xFFE91E63)); // Pink accent: safe landing

    // 1. Optional dotted parabolic arc (enabled for first 2 tutorial jumps)
    if (showArc) {
      const int dotCount = 11;
      final Paint dotPaint = Paint()
        ..color = accentColor.withValues(alpha: 0.58);

      for (int i = 1; i < dotCount; i++) {
        final double t = i / dotCount;
        final double wx = startWx + (targetWx - startWx) * t;
        final double wy = startWy + (targetWy - startWy) * t;
        final double wz = IsometricMath.parabolaZ(t, peakHeight);
        final Vector2 p = IsometricMath.worldToScreen(wx, wy, wz);
        canvas.drawCircle(Offset(p.x, p.y), 2.8, dotPaint);
      }
    }

    // 2. Ground target indicator at exact predicted landing point (wz = 0)
    final Vector2 landPos = IsometricMath.worldToScreen(targetWx, targetWy, 0.0);
    final Offset center = Offset(landPos.x, landPos.y);

    if (!isSafeLanding) {
      // Danger ring + bold X cross for colorblind accessibility
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 34, height: 18),
        Paint()
          ..color = accentColor.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
      final Paint xPaint = Paint()
        ..color = accentColor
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
      // Double golden ring for Perfect bullseye zone
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 38, height: 20),
        Paint()
          ..color = accentColor.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 22, height: 12),
        Paint()
          ..color = accentColor.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 8, height: 4.5),
        Paint()..color = accentColor,
      );
    } else {
      // Clean pink safe landing ring
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 32, height: 17),
        Paint()
          ..color = accentColor.withValues(alpha: 0.82)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
      canvas.drawOval(
        Rect.fromCenter(center: center, width: 9, height: 5),
        Paint()..color = accentColor.withValues(alpha: 0.78),
      );
    }
  }
}

/// Expanding isometric ripple + sparkles played when landing safely.
class LandingBurstEffect extends PositionComponent {
  final bool isPerfect;
  double _elapsed = 0.0;
  static const double _duration = 0.48;

  LandingBurstEffect({
    required Vector2 screenPosition,
    this.isPerfect = false,
  }) : super(position: screenPosition, priority: 80000);

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= _duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double t = (_elapsed / _duration).clamp(0.0, 1.0);
    final double alpha = 1.0 - t;
    final Color ringColor =
        isPerfect ? const Color(0xFFFFB300) : const Color(0xFFE91E63);
    final Color sparkleColor =
        isPerfect ? const Color(0xFFFFD54F) : const Color(0xFFF48FB1);

    final double rx = 18.0 + t * (isPerfect ? 58.0 : 42.0);
    final double ry = rx * 0.52;
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
      Paint()
        ..color = ringColor.withValues(alpha: alpha * 0.80)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (isPerfect ? 3.2 : 2.4) * (1.0 - t * 0.45),
    );

    final int sparkleCount = isPerfect ? 12 : 8;
    for (int i = 0; i < sparkleCount; i++) {
      final double angle = (i / sparkleCount) * math.pi * 2.0;
      final double dist = 14.0 + t * (isPerfect ? 50.0 : 38.0);
      final Offset p = Offset(
        math.cos(angle) * dist,
        math.sin(angle) * dist * 0.55,
      );
      canvas.drawCircle(
        p,
        (isPerfect ? 3.8 : 2.8) * alpha,
        Paint()..color = sparkleColor.withValues(alpha: alpha),
      );
    }
  }
}

/// Floating "PERFECT!" or "+3s Penalty" feedback text.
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
    if (_elapsed >= _duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double t = (_elapsed / _duration).clamp(0.0, 1.0);
    final double alpha = t < 0.7 ? 1.0 : (1.0 - (t - 0.7) / 0.3);

    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color.withValues(alpha: alpha.clamp(0.0, 1.0)),
          fontSize: 16,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.6,
          shadows: [
            Shadow(
              color: Colors.white.withValues(alpha: alpha * 0.95),
              blurRadius: 6,
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
  }
}