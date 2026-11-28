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

  // Slightly enlarged character (~1.22x) to match the larger platforms cleanly
  static const double _baseScale = 1.22;

  // Landing rebound spring animation
  double _reboundElapsed = -1.0;
  static const double _reboundDuration = 0.25;

  /// Always render above platforms when standing or airborne (wz >= 0).
  static const int airbornePriority = 75000;

  PlayerComponent() : super(priority: airbornePriority);

  /// Ground-plane screen coordinate (excludes jump height wz).
  Vector2 get groundScreenPos => IsometricMath.worldToScreen(wx, wy, 0.0);

  void syncTransform({bool isFallingBelowGround = false}) {
    position = IsometricMath.worldToScreen(wx, wy, wz);
    priority = isFallingBelowGround
        ? IsometricMath.depthPriority(wx, wy)
        : airbornePriority;
  }

  /// Downward squash while holding to charge.
  void applyChargeSquash(double charge01) {
    _reboundElapsed = -1.0;
    final double clamped = charge01.clamp(0.0, 1.0);
    squashY = 1.0 - clamped * 0.42;
    squashX = 1.0 + clamped * 0.26;
    airScale = 1.0;
  }

  /// Takeoff stretch -> airborne 360 flip + subtle arc scale -> smooth settle.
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
    final double clamped = t.clamp(0.0, 1.0);
    wx = startWx + (targetWx - startWx) * clamped;
    wy = startWy + (targetWy - startWy) * clamped;
    wz = IsometricMath.parabolaZ(clamped, peakHeight);

    final double launchStretch = (1.0 - clamped * 2.4).clamp(0.0, 1.0);
    squashY = 1.0 + launchStretch * 0.24;
    squashX = 1.0 - launchStretch * 0.15;

    airScale = 1.0 + math.sin(clamped * math.pi) * 0.10;
    airRotation = spinSign * math.pi * 2.0 * clamped;
    syncTransform();
  }

  /// Quick squash-and-rebound spring upon safe landing or respawn.
  void triggerLandRebound() {
    _reboundElapsed = 0.0;
    airRotation = 0.0;
    airScale = 1.0;
    opacity = 1.0;
    showGroundShadow = true;
  }

  /// Accelerating downward fall into the gap before respawn banner appears.
  void applyFallPose({
    required double startWx,
    required double startWy,
    required double t,
  }) {
    _reboundElapsed = -1.0;
    final double clamped = t.clamp(0.0, 1.0);
    wx = startWx;
    wy = startWy;
    wz = -240.0 * clamped * clamped;
    airRotation = 1.15 * clamped;
    airScale = 1.0 - 0.12 * clamped;
    squashX = 1.0;
    squashY = 1.0;
    opacity = (1.0 - clamped * 1.1).clamp(0.0, 1.0);
    showGroundShadow = false;
    syncTransform(isFallingBelowGround: true);
  }

  /// Smooth drop-in onto previous platform after falling.
  void applyRespawnPose({
    required double targetWx,
    required double targetWy,
    required double t,
  }) {
    _reboundElapsed = -1.0;
    final double clamped = t.clamp(0.0, 1.0);
    final double easeOut = 1.0 - (1.0 - clamped) * (1.0 - clamped);
    wx = targetWx;
    wy = targetWy;
    wz = 160.0 * (1.0 - easeOut);
    airRotation = 0.0;
    airScale = 1.0;
    squashX = 1.0;
    squashY = 1.0;
    opacity = clamped;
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
    final double safeAlpha = opacity.clamp(0.0, 1.0);
    if (safeAlpha <= 0.01) return;

    // 1. Dynamic ground shadow projected directly at ground plane (wz = 0)
    if (showGroundShadow && wz >= 0) {
      final double heightFactor = (1.0 - (wz / 260.0)).clamp(0.35, 1.0);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(0, wz),
          width: 34.0 * squashX * heightFactor,
          height: 17.0 * squashX * heightFactor,
        ),
        Paint()
          ..color = const Color(0xFF1F2937)
              .withValues(alpha: 0.20 * heightFactor * safeAlpha),
      );
    }

    canvas.save();

    if (airRotation != 0.0) {
      canvas.translate(0, -28 * _baseScale);
      canvas.rotate(airRotation);
      canvas.translate(0, 28 * _baseScale);
    }

    canvas.scale(
      _baseScale * squashX * airScale,
      _baseScale * squashY * airScale,
    );

    // 2. Vibrant pink focal-point pawn body
    final Path bodyPath = Path()
      ..moveTo(-12, 0)
      ..quadraticBezierTo(-10, -22, -6, -34)
      ..lineTo(6, -34)
      ..quadraticBezierTo(10, -22, 12, 0)
      ..quadraticBezierTo(0, 5, -12, 0)
      ..close();

    final Paint bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFFFF80AB).withValues(alpha: safeAlpha),
          const Color(0xFFE91E63).withValues(alpha: safeAlpha),
        ],
      ).createShader(const Rect.fromLTWH(-12, -36, 24, 42));
    canvas.drawPath(bodyPath, bodyPaint);

    // Crisp white collar accent
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, -33), width: 14, height: 5),
      Paint()..color = Colors.white.withValues(alpha: 0.94 * safeAlpha),
    );

    // 3. Glossy pink head sphere
    final Paint headPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.35),
        colors: [
          Colors.white.withValues(alpha: safeAlpha),
          const Color(0xFFF48FB1).withValues(alpha: safeAlpha),
          const Color(0xFFD81B60).withValues(alpha: safeAlpha),
        ],
        stops: const [0.0, 0.42, 1.0],
      ).createShader(Rect.fromCircle(center: const Offset(0, -45), radius: 11));
    canvas.drawCircle(const Offset(0, -45), 10.5, headPaint);

    canvas.restore();
  }
}