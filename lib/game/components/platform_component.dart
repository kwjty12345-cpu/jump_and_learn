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

  bool isTarget = false;
  double _bounceOffset = 0.0;
  double _bounceVelocity = 0.0;
  double _glowPhase = 0.0;

  // Unified global top-left lighting on dark #0B0D12 backdrop
  static const Color _topColor = Color(0xFFF3F6FB);
  static const Color _leftColor = Color(0xFF8C9AB0); // Lit side
  static const Color _rightColor = Color(0xFF4F5B70); // Shadow side
  static const Color _ambientGlow = Color(0xFF60A5FA);
  static const Color _accentPink = Color(0xFFF43F8E);
  static const Color _finishGold = Color(0xFFFBBF24);

  PlatformComponent({
    required this.index,
    required this.wx,
    required this.wy,
    this.halfSize = 60.0,
    this.blockHeight = 44.0,
    this.isFinish = false,
  }) : super(
          position: IsometricMath.worldToScreen(wx, wy, 0.0),
          priority: IsometricMath.depthPriority(wx, wy),
        );

  /// Exact isometric diamond hit test in ground-plane screen space.
  bool containsGroundPoint(double px, double py, {double tolerance = 1.06}) {
    final Vector2 p = IsometricMath.worldToScreen(px, py, 0.0);
    final Vector2 c = IsometricMath.worldToScreen(wx, wy, 0.0);
    final double halfW = 2.0 * halfSize * IsometricMath.cos30 * tolerance;
    final double halfH = halfSize * tolerance;
    return ((p.x - c.x).abs() / halfW) + ((p.y - c.y).abs() / halfH) <= 1.0;
  }

  bool isNearCenter(double px, double py) {
    final double dist = math.sqrt((px - wx) * (px - wx) + (py - wy) * (py - wy));
    return dist <= halfSize * 0.28;
  }

  Vector2 clampInsideSafeRim(double px, double py) {
    final double limit = halfSize * 0.86;
    return Vector2(
      wx + (px - wx).clamp(-limit, limit),
      wy + (py - wy).clamp(-limit, limit),
    );
  }

  void triggerLandBounce() {
    _bounceOffset = 8.0;
    _bounceVelocity = 0.0;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (isTarget) _glowPhase += dt * 3.0;

    if (_bounceOffset.abs() > 0.05 || _bounceVelocity.abs() > 0.05) {
      final double force = -190.0 * _bounceOffset - 15.0 * _bounceVelocity;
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

    // 1. Soft floating under-glow (replaces dark shadow on dark background)
    final Color glowTint =
        isFinish ? _finishGold : (isTarget ? _accentPink : _ambientGlow);
    final Rect glowRect = Rect.fromCenter(
      center: Offset(0, blockHeight + 12),
      width: dx * 2.15,
      height: dy * 2.15,
    );
    canvas.drawOval(
      glowRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            glowTint.withValues(alpha: isTarget ? 0.24 : 0.14),
            glowTint.withValues(alpha: 0.0),
          ],
          stops: const [0.15, 1.0],
        ).createShader(glowRect),
    );

    // 2. Left lit face & right shadow face
    final Path leftFace = Path()
      ..moveTo(left.dx, left.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..lineTo(bottom.dx, bottom.dy + blockHeight)
      ..lineTo(left.dx, left.dy + blockHeight)
      ..close();
    canvas.drawPath(leftFace, Paint()..color = _leftColor);

    final Path rightFace = Path()
      ..moveTo(bottom.dx, bottom.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(right.dx, right.dy + blockHeight)
      ..lineTo(bottom.dx, bottom.dy + blockHeight)
      ..close();
    canvas.drawPath(rightFace, Paint()..color = _rightColor);

    canvas.drawLine(
      bottom,
      Offset(bottom.dx, bottom.dy + blockHeight),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..strokeWidth = 1.0,
    );

    // 3. Bright top diamond face + ultra-thin top-left highlight edge
    final Path topFace = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..lineTo(left.dx, left.dy)
      ..close();
    canvas.drawPath(topFace, Paint()..color = _topColor);

    canvas.drawLine(
      left,
      top,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.92)
        ..strokeWidth = 1.2,
    );
    canvas.drawLine(
      top,
      right,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.72)
        ..strokeWidth = 1.1,
    );

    if (isTarget) {
      final double pulse = 0.28 + 0.18 * (0.5 + 0.5 * math.sin(_glowPhase));
      canvas.drawPath(
        topFace,
        Paint()
          ..color = (isFinish ? _finishGold : _accentPink).withValues(alpha: pulse)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
    }

    // 4. Center bullseye dot (no #1/#2 numbers)
    if (isFinish) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 46, height: 24),
        Paint()
          ..color = _finishGold.withValues(alpha: isTarget ? 0.95 : 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 16, height: 8.5),
        Paint()..color = _finishGold.withValues(alpha: 0.9),
      );
    } else if (isTarget) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 26, height: 13.5),
        Paint()..color = _accentPink.withValues(alpha: 0.16),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 12, height: 6.5),
        Paint()..color = _accentPink.withValues(alpha: 0.80),
      );
    } else {
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 11, height: 6),
        Paint()..color = const Color(0xFF94A3B8).withValues(alpha: 0.70),
      );
    }

    // 5. Keep only START label on platform 0
    if (index == 0) {
      final TextPainter tp = TextPainter(
        text: const TextSpan(
          text: 'START',
          style: TextStyle(
            color: Color(0xFF64748B),
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(-tp.width / 2, dy * 0.45 - tp.height / 2));
    }
  }
}