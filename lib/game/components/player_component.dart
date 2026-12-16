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

/// Crisp Pixel Neo-Arcade Jumper character matching the app's
/// primary orange (#FF6B2C), sun (#FFD23F), and deep ink (#17151F) palette.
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

  static const double _baseScale = 1.18;
  static const double _px = 3.0; // 1 logical pixel = 3 world units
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

  // Neo-Arcade Pixel Palette
  static const Color _ink = Color(0xFF17151F);
  static const Color _primary = Color(0xFFFF6B2C);
  static const Color _primaryLight = Color(0xFFFF9666);
  static const Color _primaryDark = Color(0xFFD94B12);
  static const Color _sun = Color(0xFFFFD23F);
  static const Color _cream = Color(0xFFFFF9EC);
  static const Color _surface = Color(0xFFFFFFFF);
  static const Color _blush = Color(0xFFFF5A47);
  static const Color _sky = Color(0xFF5CC8FF);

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
    squashY = 1.0 - _chargeRatio * 0.38;
    squashX = 1.0 + _chargeRatio * 0.26;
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

    final double stretchTakeoff = (1.0 - c * 2.2).clamp(0.0, 1.0);
    final double stretchFall = ((c - 0.65) / 0.35).clamp(0.0, 1.0) * 0.45;
    final double stretch = math.max(stretchTakeoff, stretchFall);
    squashY = 1.0 + stretch * 0.24;
    squashX = 1.0 - stretch * 0.14;
    airScale = 1.0 + math.sin(c * math.pi) * 0.10;
    airRotation = spinSign * math.pi * 2.0 * c;
    syncTransform();

    final Vector2 centerPos = position + Vector2(0, -24 * _baseScale);
    if (_trail.isEmpty || _trail.last.screenPos.distanceTo(centerPos) >= 13.0) {
      _trail.add(_TrailDot(centerPos));
      if (_trail.length > 7) _trail.removeAt(0);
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

    for (int i = _trail.length - 1; i >= 0; i--) {
      _trail[i].age += safeDt;
      if (_trail[i].age >= _TrailDot.maxAge) {
        _trail.removeAt(i);
      }
    }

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

    if (_reboundElapsed >= 0.0) {
      _reboundElapsed += safeDt;
      final double t = (_reboundElapsed / _reboundDuration).clamp(0.0, 1.0);
      final double wave = math.sin(t * math.pi * 1.5) * (1.0 - t);
      squashY = 1.0 - 0.24 * wave;
      squashX = 1.0 + 0.18 * wave;
      if (t >= 1.0) {
        _reboundElapsed = -1.0;
        squashX = 1.0;
        squashY = 1.0;
      }
      return;
    }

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

  /// Helper to draw crisp pixel blocks on our logical pixel grid.
  /// Origin (0, 0) is bottom-center where the mascot stands on the tile.
  void _pxRect(
    Canvas canvas,
    double gx,
    double gy,
    double gw,
    double gh,
    Color color,
    double alpha,
  ) {
    canvas.drawRect(
      Rect.fromLTWH(gx * _px, gy * _px, gw * _px, gh * _px),
      Paint()..color = color.withValues(alpha: alpha),
    );
  }

  @override
  void render(Canvas canvas) {
    final double alpha = opacity.clamp(0.0, 1.0);
    if (alpha <= 0.01) return;

    // 1. Crisp square pixel jump trail behind mascot
    for (int i = 0; i < _trail.length; i++) {
      final dot = _trail[i];
      final double life = (1.0 - dot.age / _TrailDot.maxAge).clamp(0.0, 1.0);
      final double sz = (10.0 * life).clamp(3.0, 10.0);
      final Offset local = Offset(
        dot.screenPos.x - position.x,
        dot.screenPos.y - position.y,
      );
      final Rect r = Rect.fromCenter(center: local, width: sz, height: sz);
      canvas.drawRect(
        r,
        Paint()
          ..color = (i.isEven ? _sun : _primary).withValues(alpha: 0.72 * life * alpha),
      );
      canvas.drawRect(
        r,
        Paint()
          ..color = _ink.withValues(alpha: 0.55 * life * alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

    // 2. Stepped flat pixel contact shadow on platform
    if (showGroundShadow && wz >= 0) {
      final double h = (1.0 - (wz / 260.0)).clamp(0.35, 1.0);
      final double sw = 34.0 * squashX * h;
      final double sh = 14.0 * squashX * h;
      final Path shadow = Path()
        ..moveTo(0, wz - sh * 0.5 + 2)
        ..lineTo(sw * 0.5, wz + 2)
        ..lineTo(0, wz + sh * 0.5 + 2)
        ..lineTo(-sw * 0.5, wz + 2)
        ..close();
      canvas.drawPath(
        shadow,
        Paint()..color = _ink.withValues(alpha: 0.24 * h * alpha),
      );
    }

    final bool isResting = _mood == _MascotMood.idle && _reboundElapsed < 0;
    final double idleStep =
        isResting && math.sin(_idleTime * 3.4) > 0.3 ? -1.5 : 0.0;
    final double sx = _baseScale * squashX * airScale;
    final double sy = _baseScale * squashY * airScale;

    canvas.save();
    if (airRotation != 0.0) {
      canvas.translate(0, -26 * _baseScale);
      canvas.rotate(airRotation);
      canvas.translate(0, 26 * _baseScale);
    }
    canvas.translate(0, idleStep);
    canvas.scale(sx, sy);

    final bool armsUp =
        _mood == _MascotMood.jumping || _mood == _MascotMood.celebrating;

    // 3. Antenna on top of helmet (sways 1 pixel)
    final double sway = math.sin(_idleTime * 4.0) > 0.35 ? 0.5 : (math.sin(_idleTime * 4.0) < -0.35 ? -0.5 : 0.0);
    _pxRect(canvas, -0.5 + sway, -18, 1, 2, _ink, alpha);
    _pxRect(canvas, -1.5 + sway, -20.5, 3, 3, _ink, alpha);
    _pxRect(canvas, -1.0 + sway, -20.0, 2, 2, _sun, alpha);

    // 4. Pixel Boots (feet)
    final double footLift = _mood == _MascotMood.jumping ? -1.0 : 0.0;
    _pxRect(canvas, -4.5, -2.5 + footLift, 3.5, 2.5, _ink, alpha);
    _pxRect(canvas, 1.0, -2.5 + footLift, 3.5, 2.5, _ink, alpha);
    _pxRect(canvas, -3.5, -2.0 + footLift, 1.5, 1.0, _sun, alpha);
    _pxRect(canvas, 2.0, -2.0 + footLift, 1.5, 1.0, _sun, alpha);

    // 5. Pixel Arms (raised when jumping / celebrating)
    if (armsUp) {
      // Left raised arm
      _pxRect(canvas, -8, -11.5, 3, 4, _ink, alpha);
      _pxRect(canvas, -7, -10.5, 1.5, 2.5, _sun, alpha);
      // Right raised arm
      _pxRect(canvas, 5, -11.5, 3, 4, _ink, alpha);
      _pxRect(canvas, 5.5, -10.5, 1.5, 2.5, _sun, alpha);
    } else {
      final double drop = _mood == _MascotMood.charging ? 1.0 : 0.0;
      _pxRect(canvas, -7.5, -8.0 + drop, 2.5, 4, _ink, alpha);
      _pxRect(canvas, -6.5, -7.0 + drop, 1.2, 2.2, _sun, alpha);
      _pxRect(canvas, 5.0, -8.0 + drop, 2.5, 4, _ink, alpha);
      _pxRect(canvas, 5.3, -7.0 + drop, 1.2, 2.2, _sun, alpha);
    }

    // 6. Chunky Pixel Arcade Body Silhouette (ink outline)
    _pxRect(canvas, -5, -16.5, 10, 14.5, _ink, alpha);
    _pxRect(canvas, -6, -15.5, 12, 12.5, _ink, alpha);

    // Main Primary Orange Fill
    _pxRect(canvas, -5, -14.5, 10, 11.5, _primary, alpha);
    _pxRect(canvas, -4, -15.5, 8, 12.5, _primary, alpha);

    // Top-left pixel highlight + right/bottom pixel shadow
    _pxRect(canvas, -4, -15.5, 6, 1.2, _primaryLight, alpha);
    _pxRect(canvas, -5, -14.5, 1.2, 6, _primaryLight, alpha);
    _pxRect(canvas, 3.8, -14.0, 1.2, 10.5, _primaryDark, alpha);
    _pxRect(canvas, -4, -4.0, 9, 1.2, _primaryDark, alpha);

    // Sun-yellow belt / scarf stripe across lower torso
    _pxRect(canvas, -5, -6.2, 10, 2.0, _ink, alpha);
    _pxRect(canvas, -4.5, -5.8, 9, 1.2, _sun, alpha);

    // 7. Cream Pixel Face Visor Screen
    _pxRect(canvas, -4.2, -13.2, 8.4, 6.2, _ink, alpha);
    _pxRect(canvas, -3.6, -12.6, 7.2, 5.0, _cream, alpha);
    _pxRect(canvas, -3.6, -12.6, 7.2, 1.0, _surface, alpha);

    // 8. Expressive Pixel Face
    _drawPixelFace(canvas, alpha);

    canvas.restore();
  }

  void _drawPixelFace(Canvas canvas, double alpha) {
    // Pixel rosy cheeks
    _pxRect(canvas, -3.2, -9.0, 1.1, 0.9, _blush, alpha * 0.8);
    _pxRect(canvas, 2.1, -9.0, 1.1, 0.9, _blush, alpha * 0.8);

    if (_mood == _MascotMood.celebrating) {
      // Happy ^ ^ pixel eyes
      _pxRect(canvas, -2.5, -11.2, 1.4, 0.7, _ink, alpha);
      _pxRect(canvas, -3.0, -10.5, 0.7, 0.7, _ink, alpha);
      _pxRect(canvas, -1.3, -10.5, 0.7, 0.7, _ink, alpha);

      _pxRect(canvas, 1.1, -11.2, 1.4, 0.7, _ink, alpha);
      _pxRect(canvas, 0.6, -10.5, 0.7, 0.7, _ink, alpha);
      _pxRect(canvas, 2.3, -10.5, 0.7, 0.7, _ink, alpha);

      // Big pixel smile
      _pxRect(canvas, -1.2, -8.5, 2.4, 0.8, _ink, alpha);
      _pxRect(canvas, -1.7, -9.1, 0.7, 0.7, _ink, alpha);
      _pxRect(canvas, 1.0, -9.1, 0.7, 0.7, _ink, alpha);
      return;
    }

    if (_mood == _MascotMood.falling) {
      // Shocked pixel eyes + O mouth
      _pxRect(canvas, -2.6, -11.6, 1.6, 1.8, _ink, alpha);
      _pxRect(canvas, -2.2, -11.2, 0.8, 0.8, _surface, alpha);
      _pxRect(canvas, 1.0, -11.6, 1.6, 1.8, _ink, alpha);
      _pxRect(canvas, 1.4, -11.2, 0.8, 0.8, _surface, alpha);
      _pxRect(canvas, -0.8, -9.3, 1.6, 1.5, _ink, alpha);
      return;
    }

    if (_mood == _MascotMood.charging && _chargeRatio > 0.25) {
      // Determined > < pixel eyes
      _pxRect(canvas, -2.8, -11.5, 1.0, 0.7, _ink, alpha);
      _pxRect(canvas, -1.8, -10.8, 1.0, 0.7, _ink, alpha);
      _pxRect(canvas, -2.8, -10.1, 1.0, 0.7, _ink, alpha);

      _pxRect(canvas, 1.8, -11.5, 1.0, 0.7, _ink, alpha);
      _pxRect(canvas, 0.8, -10.8, 1.0, 0.7, _ink, alpha);
      _pxRect(canvas, 1.8, -10.1, 1.0, 0.7, _ink, alpha);

      _pxRect(canvas, -1.0, -8.8, 2.0, 0.7, _ink, alpha);

      // Pixel sweat drop near max charge
      if (_chargeRatio > 0.72) {
        _pxRect(canvas, 5.2, -16.5, 1.6, 2.6, _ink, alpha);
        _pxRect(canvas, 5.5, -16.1, 1.0, 1.8, _sky, alpha);
      }
      return;
    }

    // Idle or Jumping: crisp square pixel eyes with white glint
    final bool blinking = _blinkProgress > 0.15 && _blinkProgress < 0.85;
    if (blinking) {
      _pxRect(canvas, -2.6, -10.5, 1.6, 0.7, _ink, alpha);
      _pxRect(canvas, 1.0, -10.5, 1.6, 0.7, _ink, alpha);
    } else {
      _pxRect(canvas, -2.6, -11.6, 1.5, 1.9, _ink, alpha);
      _pxRect(canvas, 1.1, -11.6, 1.5, 1.9, _ink, alpha);
      _pxRect(canvas, -2.5, -11.5, 0.6, 0.6, _surface, alpha);
      _pxRect(canvas, 1.2, -11.5, 0.6, 0.6, _surface, alpha);
    }

    // Friendly pixel smile
    _pxRect(canvas, -1.0, -8.8, 2.0, 0.7, _ink, alpha);
  }
}