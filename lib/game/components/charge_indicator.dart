import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../physics/isometric_math.dart';

/// Overhead Neo-Arcade segmented pixel charge bar; flashes tomato above 82%.
class ChargeIndicator extends PositionComponent {
  double charge01 = 0.0;
  bool visible = false;
  double _blinkClock = 0.0;

  static const Color _ink = Color(0xFF17151F);
  static const Color _surface = Color(0xFFFFFFFF);
  static const Color _lime = Color(0xFFB8F34B);
  static const Color _sun = Color(0xFFFFD23F);
  static const Color _primary = Color(0xFFFF6B2C);
  static const Color _tomato = Color(0xFFFF5A47);

  ChargeIndicator() : super(priority: 90000);

  Color _barColor(double t) {
    final double c = t.clamp(0.0, 1.0);
    if (c < 0.42) return _lime;
    if (c < 0.74) return _sun;
    return _primary;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _blinkClock = (visible && charge01 >= 0.80) ? _blinkClock + dt * 26.0 : 0.0;
  }

  @override
  void render(Canvas canvas) {
    if (!visible || charge01 <= 0.005) return;

    const double barW = 86.0;
    const double barH = 14.0;
    const double yOff = -88.0;
    final double c = charge01.clamp(0.0, 1.0);
    final bool nearMax = c >= 0.82;
    final bool flashOn = nearMax && math.sin(_blinkClock) > 0.0;

    const Rect outer = Rect.fromLTWH(-barW / 2, yOff, barW, barH);

    // Crisp hard shadow
    canvas.drawRect(
      outer.shift(const Offset(2.5, 2.5)),
      Paint()..color = _ink,
    );

    // White track
    canvas.drawRect(outer, Paint()..color = _surface);

    // Segmented pixel blocks inside bar
    const int segments = 10;
    const double pad = 3.0;
    const double gap = 2.0;
    final double segW = (barW - pad * 2 - gap * (segments - 1)) / segments;
    final int filledCount = (c * segments).ceil().clamp(0, segments);
    final Color activeColor = flashOn ? _tomato : _barColor(c);
    final Paint segPaint = Paint()..color = activeColor;

    for (int i = 0; i < filledCount; i++) {
      final double sx = -barW / 2 + pad + i * (segW + gap);
      canvas.drawRect(
        Rect.fromLTWH(sx, yOff + pad, segW, barH - pad * 2),
        segPaint,
      );
    }

    // 2px crisp ink outline
    canvas.drawRect(
      outer,
      Paint()
        ..color = nearMax && flashOn ? _tomato : _ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  }
}

/// Pixel landing preview synced 1:1 with hit-test:
/// Safe = orange diamond, Perfect = double sun diamond, Fall = tomato X cross.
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

  static const Color _ink = Color(0xFF17151F);
  static const Color _primary = Color(0xFFFF6B2C);
  static const Color _sun = Color(0xFFFFD23F);
  static const Color _tomato = Color(0xFFFF5A47);

  JumpTrajectoryPreview() : super(priority: 65000);

  @override
  void render(Canvas canvas) {
    if (!visible) return;

    final Color accent =
        !isSafeLanding ? _tomato : (isPerfectLanding ? _sun : _primary);

    if (showArc) {
      final Paint fill = Paint()..color = accent;
      final Paint border = Paint()
        ..color = _ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;

      for (int i = 1; i < 10; i++) {
        final double t = i / 10;
        final double wx = startWx + (targetWx - startWx) * t;
        final double wy = startWy + (targetWy - startWy) * t;
        final Vector2 p = IsometricMath.worldToScreen(
          wx,
          wy,
          IsometricMath.parabolaZ(t, peakHeight),
        );
        final Rect sq =
            Rect.fromCenter(center: Offset(p.x, p.y), width: 6, height: 6);
        canvas.drawRect(sq, fill);
        canvas.drawRect(sq, border);
      }
    }

    final Vector2 land = IsometricMath.worldToScreen(targetWx, targetWy, 0.0);
    final Offset center = Offset(land.x, land.y);

    void drawDiamond(double rx, double ry, {Color? fill, Color? stroke, double sw = 2.2}) {
      final Path d = Path()
        ..moveTo(center.dx, center.dy - ry)
        ..lineTo(center.dx + rx, center.dy)
        ..lineTo(center.dx, center.dy + ry)
        ..lineTo(center.dx - rx, center.dy)
        ..close();
      if (fill != null) canvas.drawPath(d, Paint()..color = fill);
      if (stroke != null) {
        canvas.drawPath(
          d,
          Paint()
            ..color = stroke
            ..style = PaintingStyle.stroke
            ..strokeWidth = sw,
        );
      }
    }

    if (!isSafeLanding) {
      drawDiamond(18, 10, fill: _tomato.withValues(alpha: 0.22), stroke: _tomato, sw: 2.4);
      final Paint xPaint = Paint()
        ..color = _tomato
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.square;
      canvas.drawLine(
        Offset(center.dx - 7, center.dy - 4),
        Offset(center.dx + 7, center.dy + 4),
        xPaint,
      );
      canvas.drawLine(
        Offset(center.dx + 7, center.dy - 4),
        Offset(center.dx - 7, center.dy + 4),
        xPaint,
      );
    } else if (isPerfectLanding) {
      drawDiamond(20, 11, fill: _sun.withValues(alpha: 0.28), stroke: _ink, sw: 2.2);
      drawDiamond(12, 6.5, fill: _sun, stroke: _ink, sw: 1.8);
    } else {
      drawDiamond(16, 9, fill: _primary.withValues(alpha: 0.22), stroke: _ink, sw: 2.0);
      drawDiamond(6, 3.5, fill: _primary);
    }
  }
}

class LandingBurstEffect extends PositionComponent {
  final bool isPerfect;
  double _elapsed = 0.0;
  static const double _duration = 0.52;

  static const Color _ink = Color(0xFF17151F);
  static const Color _primary = Color(0xFFFF6B2C);
  static const Color _sun = Color(0xFFFFD23F);
  static const Color _lime = Color(0xFFB8F34B);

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

    final Color main = isPerfect ? _sun : _lime;
    final Color secondary = _primary;

    // Expanding isometric pixel diamond wave
    final double rx = 14.0 + ease * (isPerfect ? 60.0 : 42.0);
    final double ry = rx * 0.54;
    final Path wave = Path()
      ..moveTo(0, -ry)
      ..lineTo(rx, 0)
      ..lineTo(0, ry)
      ..lineTo(-rx, 0)
      ..close();
    canvas.drawPath(
      wave,
      Paint()
        ..color = main.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isPerfect ? 3.2 : 2.4,
    );

    // Square pixel particles hopping outward
    final int count = isPerfect ? 12 : 8;
    for (int i = 0; i < count; i++) {
      final double a = (i / count) * math.pi * 2.0 + 0.25;
      final double d = 12.0 + ease * (isPerfect ? 54.0 : 38.0);
      final double lift = math.sin(t * math.pi) * (isPerfect ? 26.0 : 16.0);
      final Offset pos = Offset(
        math.cos(a) * d,
        math.sin(a) * d * 0.54 - lift,
      );
      final Color pColor = i.isEven ? main : secondary;
      final double sz = (isPerfect ? 7.5 : 5.5) * alpha;
      final Rect r = Rect.fromCenter(center: pos, width: sz, height: sz);
      canvas.drawRect(r, Paint()..color = pColor.withValues(alpha: alpha));
      canvas.drawRect(
        r,
        Paint()
          ..color = _ink.withValues(alpha: alpha * 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
  }
}

/// Crisp Neo-Arcade pixel badge toast floating upward on Perfect / Penalty / Freeze.
class FloatingFeedbackText extends PositionComponent {
  final String text;
  final Color color;
  double _elapsed = 0.0;
  static const double _duration = 1.05;

  static const Color _ink = Color(0xFF17151F);

  FloatingFeedbackText({
    required Vector2 startPosition,
    required this.text,
    required this.color,
  }) : super(position: startPosition, priority: 85000);

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    position.y -= 40.0 * dt;
    if (_elapsed >= _duration) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final double t = (_elapsed / _duration).clamp(0.0, 1.0);
    final double alpha =
        (t < 0.72 ? 1.0 : 1.0 - (t - 0.72) / 0.28).clamp(0.0, 1.0);

    final double popT = (t / 0.18).clamp(0.0, 1.0);
    final double popScale = popT < 1.0
        ? (0.70 + 0.40 * math.sin(popT * math.pi * 0.75))
        : 1.0;

    final TextPainter fillTp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: _ink.withValues(alpha: alpha),
          fontSize: 14.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.6,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    canvas.save();
    canvas.scale(popScale, popScale);

    final Rect badge = Rect.fromCenter(
      center: Offset.zero,
      width: fillTp.width + 20,
      height: fillTp.height + 10,
    );
    // Hard shadow
    canvas.drawRect(
      badge.shift(const Offset(2.5, 2.5)),
      Paint()..color = _ink.withValues(alpha: alpha),
    );
    // Solid Neo-Arcade fill + crisp ink outline
    canvas.drawRect(badge, Paint()..color = color.withValues(alpha: alpha));
    canvas.drawRect(
      badge,
      Paint()
        ..color = _ink.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    fillTp.paint(canvas, Offset(-fillTp.width / 2, -fillTp.height / 2));
    canvas.restore();
  }
}