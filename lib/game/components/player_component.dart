import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../physics/isometric_math.dart';

class PlayerComponent extends PositionComponent {
  double wx = 0.0;
  double wy = 0.0;
  double wz = 0.0;

  double squashX = 1.0;
  double squashY = 1.0;
  double airRotation = 0.0;
  double airScale = 1.0;
  double opacity = 1.0;
  bool showGroundShadow = true;

  static const double _baseScale = 1.22;
  static const int airbornePriority = 75000;
  static const double _reboundDuration = 0.25;
  double _reboundElapsed = -1.0;

  PlayerComponent() : super(priority: airbornePriority);

  Vector2 get groundScreenPos => IsometricMath.worldToScreen(wx, wy, 0.0);

  void syncTransform({bool isFallingBelowGround = false}) {
    position = IsometricMath.worldToScreen(wx, wy, wz);
    priority = isFallingBelowGround
        ? IsometricMath.depthPriority(wx, wy)
        : airbornePriority;
  }

  void applyChargeSquash(double charge01) {
    _reboundElapsed = -1.0;
    final double c = charge01.clamp(0.0, 1.0);
    squashY = 1.0 - c * 0.42;
    squashX = 1.0 + c * 0.26;
    airScale = 1.0;
  }

  void applyJumpPose({
    required double startWx,
    required double startWy,
    required double targetWx,
    required double targetWy,
    required double peakHeight,
    required double t,
    required double spinSign,
  }) {
    _reboundElapsed = -1.0;
    final double c = t.clamp(0.0, 1.0);
    wx = startWx + (targetWx - startWx) * c;
    wy = startWy + (targetWy - startWy) * c;
    wz = IsometricMath.parabolaZ(c, peakHeight);

    final double stretch = (1.0 - c * 2.4).clamp(0.0, 1.0);
    squashY = 1.0 + stretch * 0.24;
    squashX = 1.0 - stretch * 0.15;
    airScale = 1.0 + math.sin(c * math.pi) * 0.10;
    airRotation = spinSign * math.pi * 2.0 * c;
    syncTransform();
  }

  void triggerLandRebound() {
    _reboundElapsed = 0.0;
    airRotation = 0.0;
    airScale = 1.0;
    opacity = 1.0;
    showGroundShadow = true;
  }

  void applyFallPose({
    required double startWx,
    required double startWy,
    required double t,
  }) {
    _reboundElapsed = -1.0;
    final double c = t.clamp(0.0, 1.0);
    wx = startWx;
    wy = startWy;
    wz = -250.0 * c * c;
    airRotation = 1.15 * c;
    airScale = 1.0 - 0.12 * c;
    squashX = 1.0;
    squashY = 1.0;
    opacity = (1.0 - c * 1.1).clamp(0.0, 1.0);
    showGroundShadow = false;
    syncTransform(isFallingBelowGround: true);
  }

  void applyRespawnPose({
    required double targetWx,
    required double targetWy,
    required double t,
  }) {
    _reboundElapsed = -1.0;
    final double c = t.clamp(0.0, 1.0);
    final double easeOut = 1.0 - (1.0 - c) * (1.0 - c);
    wx = targetWx;
    wy = targetWy;
    wz = 160.0 * (1.0 - easeOut);
    airRotation = 0.0;
    airScale = 1.0;
    squashX = 1.0;
    squashY = 1.0;
    opacity = c;
    showGroundShadow = true;
    syncTransform();
  }

  void resetPose() {
    _reboundElapsed = -1.0;
    squashX = 1.0;
    squashY = 1.0;
    airRotation = 0.0;
    airScale = 1.0;
    opacity = 1.0;
    showGroundShadow = true;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_reboundElapsed >= 0.0) {
      _reboundElapsed += dt;
      final double t = (_reboundElapsed / _reboundDuration).clamp(0.0, 1.0);
      final double wave = math.sin(t * math.pi) * (1.0 - t * 0.45);
      squashY = 1.0 - 0.24 * wave;
      squashX = 1.0 + 0.18 * wave;
      if (t >= 1.0) {
        _reboundElapsed = -1.0;
        squashX = 1.0;
        squashY = 1.0;
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final double alpha = opacity.clamp(0.0, 1.0);
    if (alpha <= 0.01) return;

    if (showGroundShadow && wz >= 0) {
      final double h = (1.0 - (wz / 260.0)).clamp(0.35, 1.0);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(0, wz),
          width: 34.0 * squashX * h,
          height: 17.0 * squashX * h,
        ),
        Paint()..color = const Color(0xFF0F172A).withValues(alpha: 0.24 * h * alpha),
      );
    }

    canvas.save();
    if (airRotation != 0.0) {
      canvas.translate(0, -28 * _baseScale);
      canvas.rotate(airRotation);
      canvas.translate(0, 28 * _baseScale);
    }
    canvas.scale(_baseScale * squashX * airScale, _baseScale * squashY * airScale);

    // Subtle pink rim halo against dark background
    canvas.drawCircle(
      const Offset(0, -26),
      20,
      Paint()
        ..color = const Color(0xFFF43F8E).withValues(alpha: 0.14 * alpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    // Pawn body
    final Path body = Path()
      ..moveTo(-12, 0)
      ..quadraticBezierTo(-10, -22, -6, -34)
      ..lineTo(6, -34)
      ..quadraticBezierTo(10, -22, 12, 0)
      ..quadraticBezierTo(0, 5, -12, 0)
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFFF80B5).withValues(alpha: alpha),
            const Color(0xFFE91E63).withValues(alpha: alpha),
          ],
        ).createShader(const Rect.fromLTWH(-12, -36, 24, 42)),
    );

    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, -33), width: 14, height: 5),
      Paint()..color = Colors.white.withValues(alpha: 0.94 * alpha),
    );

    // Head sphere
    canvas.drawCircle(
      const Offset(0, -45),
      10.5,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: [
            Colors.white.withValues(alpha: alpha),
            const Color(0xFFF48FB1).withValues(alpha: alpha),
            const Color(0xFFD81B60).withValues(alpha: alpha),
          ],
          stops: const [0.0, 0.42, 1.0],
        ).createShader(Rect.fromCircle(center: const Offset(0, -45), radius: 11)),
    );

    canvas.restore();
  }
}