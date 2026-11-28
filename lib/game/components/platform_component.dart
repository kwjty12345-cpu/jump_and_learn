import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../physics/isometric_math.dart';

class PlatformComponent extends PositionComponent {
  final int index;
  final double wx;
  final double wy;
  final double halfSize;
  final double blockHeight;
  final bool isFinish;

  /// Highlights the active jump target with a soft rim glow and clearer center dot.
  bool isTarget = false;

  double _bounceOffset = 0.0;
  double _bounceVelocity = 0.0;
  double _glowPhase = 0.0;

  // Unified neutral minimalist palette (high contrast against #F2F3F7 background)
  static const Color _topColor = Color(0xFFFFFFFF);
  static const Color _leftColor = Color(0xFFE1E5ED);
  static const Color _rightColor = Color(0xFFC6CCD8);
  static const Color _accentPink = Color(0xFFE91E63);
  static const Color _finishGold = Color(0xFFFFB300);

  PlatformComponent({
    required this.index,
    required this.wx,
    required this.wy,
    this.halfSize = 62.0,
    this.blockHeight = 44.0,
    this.isFinish = false,
  }) : super(
          position: IsometricMath.worldToScreen(wx, wy, 0.0),
          priority: IsometricMath.depthPriority(wx, wy),
        );

  /// Exact isometric diamond hit test in ground-plane screen coordinates.
  /// [tolerance] > 1.0 grants subtle edge fairness (e.g., 1.06 = +6%).
  bool containsGroundPoint(double px, double py, {double tolerance = 1.06}) {
    final Vector2 pointScreen = IsometricMath.worldToScreen(px, py, 0.0);
    final Vector2 centerScreen = IsometricMath.worldToScreen(wx, wy, 0.0);

    final double halfW = 2.0 * halfSize * IsometricMath.cos30 * tolerance;
    final double halfH = halfSize * tolerance;

    final double dx = (pointScreen.x - centerScreen.x).abs() / halfW;
    final double dy = (pointScreen.y - centerScreen.y).abs() / halfH;
    return dx + dy <= 1.0;
  }

  /// Checks whether the landing point falls near the center bullseye dot.
  bool isNearCenter(double px, double py) {
    final double dist = math.sqrt((px - wx) * (px - wx) + (py - wy) * (py - wy));
    return dist <= halfSize * 0.28;
  }

  /// Gently settles barely-safe rim landings inward so the pawn never floats over air.
  Vector2 clampInsideSafeRim(double px, double py) {
    final double safeLimit = halfSize * 0.86;
    final double clampedWx = wx + (px - wx).clamp(-safeLimit, safeLimit);
    final double clampedWy = wy + (py - wy).clamp(-safeLimit, safeLimit);
    return Vector2(clampedWx, clampedWy);
  }

  void triggerLandBounce() {
    _bounceOffset = 8.0;
    _bounceVelocity = 0.0;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (isTarget) {
      _glowPhase += dt * 3.0;
    }

    if (_bounceOffset.abs() > 0.05 || _bounceVelocity.abs() > 0.05) {
      const double stiffness = 190.0;
      const double damping = 15.0;
      final double force =
          -stiffness * _bounceOffset - damping * _bounceVelocity;
      _bounceVelocity += force * dt;
      _bounceOffset += _bounceVelocity * dt;
      position = IsometricMath.worldToScreen(wx, wy, -_bounceOffset);
    } else if (_bounceOffset != 0.0) {
      _bounceOffset = 0.0;
      _bounceVelocity = 0.0;
      position = IsometricMath.worldToScreen(wx, wy, 0.0);
    }
  }

  @override
  void render(Canvas canvas) {
    final double dx = 2.0 * halfSize * IsometricMath.cos30;
    final double dy = halfSize;

    final Offset top = Offset(0, -dy);
    final Offset right = Offset(dx, 0);
    final Offset bottom = Offset(0, dy);
    final Offset left = Offset(-dx, 0);

    // 1. Soft two-layer ambient drop shadow for clean 3D depth on neutral background
    final Path outerShadow = Path()
      ..moveTo(top.dx, top.dy + blockHeight + 13)
      ..lineTo(right.dx + 10, right.dy + blockHeight + 13)
      ..lineTo(bottom.dx, bottom.dy + blockHeight + 16)
      ..lineTo(left.dx - 7, left.dy + blockHeight + 13)
      ..close();
    canvas.drawPath(
      outerShadow,
      Paint()..color = const Color(0xFF1F2937).withValues(alpha: 0.06),
    );

    final Path innerShadow = Path()
      ..moveTo(top.dx, top.dy + blockHeight + 6)
      ..lineTo(right.dx + 5, right.dy + blockHeight + 6)
      ..lineTo(bottom.dx, bottom.dy + blockHeight + 8)
      ..lineTo(left.dx - 3, left.dy + blockHeight + 6)
      ..close();
    canvas.drawPath(
      innerShadow,
      Paint()..color = const Color(0xFF1F2937).withValues(alpha: 0.08),
    );

    // 2. Left face (cool light gray)
    final Path leftFace = Path()
      ..moveTo(left.dx, left.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..lineTo(bottom.dx, bottom.dy + blockHeight)
      ..lineTo(left.dx, left.dy + blockHeight)
      ..close();
    canvas.drawPath(leftFace, Paint()..color = _leftColor);

    // 3. Right face (darker cool gray for crisp directional lighting)
    final Path rightFace = Path()
      ..moveTo(bottom.dx, bottom.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(right.dx, right.dy + blockHeight)
      ..lineTo(bottom.dx, bottom.dy + blockHeight)
      ..close();
    canvas.drawPath(rightFace, Paint()..color = _rightColor);

    // Subtle vertical corner highlight between left and right faces
    canvas.drawLine(
      bottom,
      Offset(bottom.dx, bottom.dy + blockHeight),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..strokeWidth = 1.0,
    );

    // 4. Top pure-white diamond face
    final Path topFace = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..lineTo(left.dx, left.dy)
      ..close();
    canvas.drawPath(topFace, Paint()..color = _topColor);

    // Crisp rim outline; target platform gets a gentle breathing pink/gold accent glow
    if (isTarget) {
      final double pulse = 0.22 + 0.14 * (0.5 + 0.5 * math.sin(_glowPhase));
      final Color glowColor = isFinish ? _finishGold : _accentPink;
      canvas.drawPath(
        topFace,
        Paint()
          ..color = glowColor.withValues(alpha: pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6,
      );
    } else {
      canvas.drawPath(
        topFace,
        Paint()
          ..color = const Color(0xFFD5DAE4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1,
      );
    }

    // 5. Center bullseye dot (clearer on target / finish platforms, no #1/#2 numbers)
    if (isFinish) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 46, height: 24),
        Paint()
          ..color = _finishGold.withValues(alpha: isTarget ? 0.9 : 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 16, height: 8.5),
        Paint()..color = _finishGold.withValues(alpha: 0.85),
      );
    } else if (isTarget) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 26, height: 13.5),
        Paint()..color = _accentPink.withValues(alpha: 0.14),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 12, height: 6.5),
        Paint()..color = _accentPink.withValues(alpha: 0.72),
      );
    } else {
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 11, height: 6),
        Paint()..color = const Color(0xFFB5BCC9).withValues(alpha: 0.65),
      );
    }

    // 6. Keep only "START" on platform 0 (all numeric labels removed)
    if (index == 0) {
      final TextPainter textPainter = TextPainter(
        text: const TextSpan(
          text: 'START',
          style: TextStyle(
            color: Color(0xFF7B8494),
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      textPainter.paint(
        canvas,
        Offset(-textPainter.width / 2, dy * 0.45 - textPainter.height / 2),
      );
    }
  }
}