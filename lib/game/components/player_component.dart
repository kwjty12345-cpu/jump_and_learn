import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../physics/isometric_math.dart';

enum _MascotMood { idle, charging, jumping, falling, celebrating }

class _TrailDot {
  final Vector2 screenPos;
  double age;
  static const double maxAge = 0.24;
  _TrailDot(this.screenPos) : age = 0.0;
}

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

  static const double _baseScale = 1.42;
  static const int airbornePriority = 75000;
  static const double _reboundDuration = 0.28;
  static const double _celebrateDuration = 0.65;

  double _reboundElapsed = -1.0;
  double _celebrateElapsed = -1.0;
  double _idleTime = 0.0;
  double _blinkTimer = 2.4;
  double _blinkProgress = 0.0;
  double _chargeRatio = 0.0;
  _MascotMood _mood = _MascotMood.idle;

  final List<_TrailDot> _trail = [];

  static const Color _primaryPink = Color(0xFFFF4D8D);
  static const Color _pinkLight = Color(0xFFFF9EC4);
  static const Color _pinkDeep = Color(0xFFE11D68);
  static const Color _inkColor = Color(0xFF1F2540);
  static const Color _shadowInk = Color(0xFF475569);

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
    _celebrateElapsed = -1.0;
    _mood = _MascotMood.charging;
    _chargeRatio = charge01.clamp(0.0, 1.0);
    squashY = 1.0 - _chargeRatio * 0.40;
    squashX = 1.0 + _chargeRatio * 0.28;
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
    _celebrateElapsed = -1.0;
    _mood = _MascotMood.jumping;
    _chargeRatio = 0.0;

    final double c = t.clamp(0.0, 1.0);
    wx = startWx + (targetWx - startWx) * c;
    wy = startWy + (targetWy - startWy) * c;
    wz = IsometricMath.parabolaZ(c, peakHeight);

    // Classic squash-and-stretch: stretch on takeoff & descent, rounded at apex
    final double stretchTakeoff = (1.0 - c * 2.2).clamp(0.0, 1.0);
    final double stretchFall = ((c - 0.65) / 0.35).clamp(0.0, 1.0) * 0.45;
    final double stretch = math.max(stretchTakeoff, stretchFall);
    squashY = 1.0 + stretch * 0.25;
    squashX = 1.0 - stretch * 0.14;
    airScale = 1.0 + math.sin(c * math.pi) * 0.10;
    airRotation = spinSign * math.pi * 2.0 * c;
    syncTransform();

    // Sample smooth motion trail in screen space
    final Vector2 centerPos = position + Vector2(0, -24 * _baseScale);
    if (_trail.isEmpty || _trail.last.screenPos.distanceTo(centerPos) >= 12.0) {
      _trail.add(_TrailDot(centerPos));
      if (_trail.length > 8) _trail.removeAt(0);
    }
  }

  void triggerLandRebound() {
    _reboundElapsed = 0.0;
    _mood = _MascotMood.idle;
    _chargeRatio = 0.0;
    airRotation = 0.0;
    airScale = 1.0;
    opacity = 1.0;
    showGroundShadow = true;
  }

  /// Optional celebration animation (can be called on correct quiz answer)
  void triggerCelebrate() {
    _celebrateElapsed = 0.0;
    _reboundElapsed = -1.0;
    _mood = _MascotMood.celebrating;
    airRotation = 0.0;
    airScale = 1.0;
  }

  void applyFallPose({
    required double startWx,
    required double startWy,
    required double t,
  }) {
    _reboundElapsed = -1.0;
    _celebrateElapsed = -1.0;
    _mood = _MascotMood.falling;
    _chargeRatio = 0.0;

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
    _celebrateElapsed = -1.0;
    _mood = _MascotMood.idle;
    _chargeRatio = 0.0;
    _trail.clear();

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
    _celebrateElapsed = -1.0;
    _mood = _MascotMood.idle;
    _chargeRatio = 0.0;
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
    final double safeDt = dt.clamp(0.0, 0.05);
    _idleTime += safeDt;

    // Fade out jump trail dots
    for (int i = _trail.length - 1; i >= 0; i--) {
      _trail[i].age += safeDt;
      if (_trail[i].age >= _TrailDot.maxAge) {
        _trail.removeAt(i);
      }
    }

    // Natural eye blink cycle when idle
    if (_mood == _MascotMood.idle) {
      if (_blinkProgress > 0.0) {
        _blinkProgress += safeDt * 7.5;
        if (_blinkProgress >= 1.0) _blinkProgress = 0.0;
      } else {
        _blinkTimer -= safeDt;
        if (_blinkTimer <= 0.0) {
          _blinkProgress = 0.01;
          _blinkTimer = 2.6 + (math.sin(_idleTime * 1.7).abs() * 1.8);
        }
      }
    } else {
      _blinkProgress = 0.0;
    }

    // Landing elastic rebound
    if (_reboundElapsed >= 0.0) {
      _reboundElapsed += safeDt;
      final double t = (_reboundElapsed / _reboundDuration).clamp(0.0, 1.0);
      final double wave = math.sin(t * math.pi * 1.5) * (1.0 - t);
      squashY = 1.0 - 0.26 * wave;
      squashX = 1.0 + 0.20 * wave;
      if (t >= 1.0) {
        _reboundElapsed = -1.0;
        squashX = 1.0;
        squashY = 1.0;
      }
      return;
    }

    // Joyful mini hop on quiz celebration
    if (_celebrateElapsed >= 0.0) {
      _celebrateElapsed += safeDt;
      final double t = (_celebrateElapsed / _celebrateDuration).clamp(0.0, 1.0);
      final double hop = math.sin(t * math.pi * 2).abs();
      wz = hop * 22.0 * (1.0 - t * 0.4);
      squashY = 1.0 + hop * 0.12;
      squashX = 1.0 - hop * 0.08;
      syncTransform();
      if (t >= 1.0) {
        _celebrateElapsed = -1.0;
        _mood = _MascotMood.idle;
        wz = 0.0;
        squashX = 1.0;
        squashY = 1.0;
        syncTransform();
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final double alpha = opacity.clamp(0.0, 1.0);
    if (alpha <= 0.01) return;

    // 1. Pastel motion trail behind mascot (in unrotated world-screen space)
    for (final dot in _trail) {
      final double life = (1.0 - dot.age / _TrailDot.maxAge).clamp(0.0, 1.0);
      final Offset local = Offset(
        dot.screenPos.x - position.x,
        dot.screenPos.y - position.y,
      );
      canvas.drawCircle(
        local,
        10.5 * life,
        Paint()..color = _pinkLight.withValues(alpha: 0.42 * life * alpha),
      );
      canvas.drawCircle(
        local,
        5.5 * life,
        Paint()..color = Colors.white.withValues(alpha: 0.50 * life * alpha),
      );
    }

    // 2. Soft daylight contact shadow on platform
    if (showGroundShadow && wz >= 0) {
      final double h = (1.0 - (wz / 260.0)).clamp(0.32, 1.0);
      final Rect shadowRect = Rect.fromCenter(
        center: Offset(0, wz + 2),
        width: 36.0 * squashX * h,
        height: 17.5 * squashX * h,
      );
      canvas.drawOval(
        shadowRect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              _shadowInk.withValues(alpha: 0.30 * h * alpha),
              _shadowInk.withValues(alpha: 0.0),
            ],
          ).createShader(shadowRect),
      );
    }

    // Subtle idle breathing when resting on platform
    final bool isResting = _mood == _MascotMood.idle && _reboundElapsed < 0;
    final double breath = isResting ? math.sin(_idleTime * 3.1) * 0.032 : 0.0;
    final double sx = _baseScale * squashX * airScale * (1.0 - breath * 0.65);
    final double sy = _baseScale * squashY * airScale * (1.0 + breath);

    canvas.save();
    if (airRotation != 0.0) {
      canvas.translate(0, -24 * _baseScale);
      canvas.rotate(airRotation);
      canvas.translate(0, 24 * _baseScale);
    }
    canvas.scale(sx, sy);

    // 3. Cute little sprout / antenna on top of head
    final double sway = math.sin(_idleTime * 4.0) * 1.6;
    canvas.drawLine(
      const Offset(0, -45),
      Offset(sway, -54),
      Paint()
        ..color = _pinkDeep.withValues(alpha: alpha)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(sway, -55.5),
      3.4,
      Paint()..color = const Color(0xFFFFB84D).withValues(alpha: alpha),
    );

    // 4. Tiny expressive arms (raised when jumping or celebrating)
    final bool armsUp =
        _mood == _MascotMood.jumping || _mood == _MascotMood.celebrating;
    final Paint armPaint = Paint()
      ..color = _primaryPink.withValues(alpha: alpha)
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round;
    if (armsUp) {
      canvas.drawLine(const Offset(-12, -23), const Offset(-19, -32), armPaint);
      canvas.drawLine(const Offset(12, -23), const Offset(19, -32), armPaint);
    } else {
      final double armDrop = _mood == _MascotMood.charging ? 2.5 : 0.0;
      canvas.drawLine(
        const Offset(-12, -21),
        Offset(-17, -14 + armDrop),
        armPaint,
      );
      canvas.drawLine(
        const Offset(12, -21),
        Offset(17, -14 + armDrop),
        armPaint,
      );
    }

    // 5. Plump rounded mascot body (pear / mochi silhouette)
    final Path body = Path()
      ..moveTo(-14.5, -5)
      ..cubicTo(-16.5, -24, -14.5, -46, 0, -46)
      ..cubicTo(14.5, -46, 16.5, -24, 14.5, -5)
      ..quadraticBezierTo(0, 3.5, -14.5, -5)
      ..close();

    canvas.drawPath(
      body,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 1.05,
          colors: [
            _pinkLight.withValues(alpha: alpha),
            _primaryPink.withValues(alpha: alpha),
            _pinkDeep.withValues(alpha: alpha),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(const Rect.fromLTWH(-17, -47, 34, 52)),
    );

    // Soft white outline rim for bright-sky contrast
    canvas.drawPath(
      body,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.72 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Cream belly highlight patch
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, -10), width: 15, height: 11),
      Paint()..color = const Color(0xFFFFF0F5).withValues(alpha: 0.58 * alpha),
    );

    // Glossy top-left specular shine
    canvas.save();
    canvas.translate(-6.5, -36.5);
    canvas.rotate(-0.45);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 7.5, height: 3.6),
      Paint()..color = Colors.white.withValues(alpha: 0.65 * alpha),
    );
    canvas.restore();

    // 6. Cute face (eyes + rosy cheeks + mouth by mood)
    _drawFace(canvas, alpha);

    canvas.restore();
  }

  void _drawFace(Canvas canvas, double alpha) {
    final Paint eyePaint = Paint()
      ..color = _inkColor.withValues(alpha: alpha)
      ..style = PaintingStyle.fill;
    final Paint strokePaint = Paint()
      ..color = _inkColor.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round;

    // Rosy cheeks
    final Paint blush = Paint()
      ..color = const Color(0xFFFFB3C6).withValues(alpha: 0.85 * alpha);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-8.5, -24.5), width: 5.2, height: 3.0),
      blush,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(8.5, -24.5), width: 5.2, height: 3.0),
      blush,
    );

    if (_mood == _MascotMood.celebrating) {
      // Happy ^ ^ eyes
      _drawHappyArcEye(canvas, const Offset(-5.2, -28.5), strokePaint);
      _drawHappyArcEye(canvas, const Offset(5.2, -28.5), strokePaint);
      // Big joyful smile
      final Path smile = Path()
        ..moveTo(-3.2, -24.2)
        ..quadraticBezierTo(0, -20.5, 3.2, -24.2);
      canvas.drawPath(smile, strokePaint);
      return;
    }

    if (_mood == _MascotMood.falling) {
      // Wide shocked eyes + 'O' mouth
      canvas.drawCircle(
        const Offset(-5.2, -29.0),
        3.2,
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
      canvas.drawCircle(
        const Offset(5.2, -29.0),
        3.2,
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
      canvas.drawCircle(const Offset(-5.2, -29.0), 1.4, eyePaint);
      canvas.drawCircle(const Offset(5.2, -29.0), 1.4, eyePaint);
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, -23.0), width: 4.5, height: 5.5),
        eyePaint,
      );
      return;
    }

    if (_mood == _MascotMood.charging && _chargeRatio > 0.25) {
      // Determined > < eyes during deep charge
      canvas.drawLine(
        const Offset(-7.2, -30.5),
        const Offset(-3.8, -28.5),
        strokePaint,
      );
      canvas.drawLine(
        const Offset(-7.2, -26.5),
        const Offset(-3.8, -28.5),
        strokePaint,
      );
      canvas.drawLine(
        const Offset(7.2, -30.5),
        const Offset(3.8, -28.5),
        strokePaint,
      );
      canvas.drawLine(
        const Offset(7.2, -26.5),
        const Offset(3.8, -28.5),
        strokePaint,
      );
      // Determined little mouth
      canvas.drawLine(
        const Offset(-2.2, -23.5),
        const Offset(2.2, -23.5),
        strokePaint,
      );

      // Cute blue sweat drop when near max charge
      if (_chargeRatio > 0.72) {
        final Path drop = Path()
          ..moveTo(11.5, -39)
          ..quadraticBezierTo(14.5, -34, 11.5, -33)
          ..quadraticBezierTo(8.5, -34, 11.5, -39)
          ..close();
        canvas.drawPath(
          drop,
          Paint()..color = const Color(0xFF38BDF8).withValues(alpha: 0.9 * alpha),
        );
      }
      return;
    }

    // Idle or Jumping: glossy expressive round eyes with blink support
    final double blinkClose =
        _blinkProgress > 0.0 ? math.sin(_blinkProgress * math.pi) : 0.0;
    final double eyeH = (5.4 * (1.0 - blinkClose * 0.88)).clamp(0.8, 5.4);

    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-5.2, -29.0), width: 4.4, height: eyeH),
      eyePaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(5.2, -29.0), width: 4.4, height: eyeH),
      eyePaint,
    );

    if (eyeH > 2.4) {
      final Paint sparkle = Paint()..color = Colors.white.withValues(alpha: alpha);
      canvas.drawCircle(const Offset(-6.0, -30.2), 1.3, sparkle);
      canvas.drawCircle(const Offset(4.4, -30.2), 1.3, sparkle);
    }

    // Friendly little smile
    final Path smile = Path()
      ..moveTo(-2.4, -24.2)
      ..quadraticBezierTo(0, -21.8, 2.4, -24.2);
    canvas.drawPath(smile, strokePaint..strokeWidth = 1.6);
  }

  void _drawHappyArcEye(Canvas canvas, Offset center, Paint paint) {
    final Path arc = Path()
      ..moveTo(center.dx - 2.8, center.dy + 1.0)
      ..quadraticBezierTo(center.dx, center.dy - 2.6, center.dx + 2.8, center.dy + 1.0);
    canvas.drawPath(arc, paint);
  }
}