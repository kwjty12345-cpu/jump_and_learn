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
  final double entryDelay;

  bool isTarget = false;
  bool isCurrent = false;
  bool isCompleted = false;
  int distanceFromPlayer = 0;

  double _bounceOffset = 0.0;
  double _bounceVelocity = 0.0;
  double _glowPhase = 0.0;
  double _floatTime = 0.0;
  double _entryElapsed = 0.0;

  late final double _floatPhaseOffset = index * 1.37;
  late final TextPainter _startLabelPainter = TextPainter(
    text: const TextSpan(
      text: 'START',
      style: TextStyle(
        color: Color(0xFF0F766E),
        fontSize: 13.5,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.4,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  late final TextPainter _quizIconPainter = TextPainter(
    text: const TextSpan(
      text: '?',
      style: TextStyle(
        color: Colors.white,
        fontSize: 15,
        fontWeight: FontWeight.w900,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  // High-contrast crisp 2.5D block colors so every platform pops against sky
  static const Color _topWhite = Color(0xFFFFFFFF);
  static const Color _topSoftBlue = Color(0xFFF0F5FC);
  static const Color _leftLit = Color(0xFFC2D4EC);
  static const Color _rightShadow = Color(0xFF8EA5C8);
  static const Color _edgeStroke = Color(0xFF7B93B6);

  static const Color _primaryPink = Color(0xFFFF4D8D);
  static const Color _mintGreen = Color(0xFF00C2A8);
  static const Color _warmGold = Color(0xFFFFB84D);
  static const Color _accentPurple = Color(0xFF6C5CE7);
  static const Color _shadowInk = Color(0xFF3B4F6B);

  PlatformComponent({
    required this.index,
    required this.wx,
    required this.wy,
    this.halfSize = 60.0,
    this.blockHeight = 44.0,
    this.isFinish = false,
    this.entryDelay = 0.0,
  }) : super(
          position: IsometricMath.worldToScreen(wx, wy, 0.0),
          priority: IsometricMath.depthPriority(wx, wy),
        );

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
    _bounceOffset = 8.5;
    _bounceVelocity = 0.0;
  }

  double get _entryOffsetY {
    if (_entryElapsed < entryDelay) return 56.0;
    final double rawT = ((_entryElapsed - entryDelay) / 0.45).clamp(0.0, 1.0);
    if (rawT >= 1.0) return 0.0;
    const double c1 = 1.70158;
    const double c3 = c1 + 1.0;
    final double eased =
        1.0 + c3 * math.pow(rawT - 1.0, 3) + c1 * math.pow(rawT - 1.0, 2);
    return (1.0 - eased) * 56.0;
  }

  double get _entryOpacity {
    if (_entryElapsed < entryDelay) return 0.0;
    return ((_entryElapsed - entryDelay) / 0.24).clamp(0.0, 1.0);
  }

  @override
  void update(double dt) {
    super.update(dt);
    final double safeDt = dt.clamp(0.0, 0.05);
    _floatTime += safeDt;
    if (_entryElapsed < entryDelay + 0.5) {
      _entryElapsed += safeDt;
    }
    if (isTarget || isFinish) _glowPhase += safeDt * 3.0;

    if (_bounceOffset.abs() > 0.05 || _bounceVelocity.abs() > 0.05) {
      final double force = -195.0 * _bounceOffset - 15.0 * _bounceVelocity;
      _bounceVelocity += force * safeDt;
      _bounceOffset += _bounceVelocity * safeDt;
    } else if (_bounceOffset != 0.0) {
      _bounceOffset = 0.0;
      _bounceVelocity = 0.0;
    }

    final double hoverZ = math.sin(_floatTime * 1.85 + _floatPhaseOffset) * 2.5;
    position = IsometricMath.worldToScreen(wx, wy, hoverZ - _bounceOffset) +
        Vector2(0, _entryOffsetY);
  }

  @override
  void render(Canvas canvas) {
    final double opacity = _entryOpacity;
    if (opacity <= 0.01) return;

    final double dx = 2.0 * halfSize * IsometricMath.cos30;
    final double dy = halfSize;
    final Offset top = Offset(0, -dy);
    final Offset right = Offset(dx, 0);
    final Offset bottom = Offset(0, dy);
    final Offset left = Offset(-dx, 0);

    // 1. Crisp elliptical drop shadow beneath floating block
    final double hoverNorm =
        0.5 + 0.5 * math.sin(_floatTime * 1.85 + _floatPhaseOffset);
    final double shadowScale = 1.0 - hoverNorm * 0.06;
    final Rect shadowRect = Rect.fromCenter(
      center: Offset(0, blockHeight + 18),
      width: dx * 2.04 * shadowScale,
      height: dy * 1.94 * shadowScale,
    );
    canvas.drawOval(
      shadowRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _shadowInk.withValues(alpha: 0.30 * opacity),
            _shadowInk.withValues(alpha: 0.11 * opacity),
            _shadowInk.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(shadowRect),
    );

    // 2. Seam-aligned rounded 2.5D isometric geometry
    final double edgeLen = math.sqrt(dx * dx + dy * dy);
    final double r = math.min(9.0, edgeLen * 0.16);
    final double ux = dx / edgeLen;
    final double uy = dy / edgeLen;

    final Offset topL = Offset(-r * ux, -dy + r * uy);
    final Offset topR = Offset(r * ux, -dy + r * uy);
    final Offset rightT = Offset(dx - r * ux, -r * uy);
    final Offset rightB = Offset(dx - r * ux, r * uy);
    final Offset botR = Offset(r * ux, dy - r * uy);
    final Offset botL = Offset(-r * ux, dy - r * uy);
    final Offset leftB = Offset(-dx + r * ux, r * uy);
    final Offset leftT = Offset(-dx + r * ux, -r * uy);

    final Offset leftMid = Offset(-dx + 0.5 * r * ux, 0);
    final Offset leftBotCtrl =
        Offset((left.dx + leftB.dx) * 0.5, (left.dy + leftB.dy) * 0.5);

    final Offset botMid = Offset(0, dy - 0.5 * r * uy);
    final Offset botLeftCtrl =
        Offset((botL.dx + bottom.dx) * 0.5, (botL.dy + bottom.dy) * 0.5);
    final Offset botRightCtrl =
        Offset((bottom.dx + botR.dx) * 0.5, (bottom.dy + botR.dy) * 0.5);

    final Offset rightMid = Offset(dx - 0.5 * r * ux, 0);
    final Offset rightBotCtrl =
        Offset((rightB.dx + right.dx) * 0.5, (rightB.dy + right.dy) * 0.5);

    final double h = blockHeight;

    late final Color topStart;
    late final Color topEnd;
    late final Color leftFaceColor;
    late final Color rightFaceColor;
    late final Color outlineColor;

    if (index == 0) {
      topStart = _topWhite;
      topEnd = const Color(0xFFE0FBF5);
      leftFaceColor = const Color(0xFF9BE6D8);
      rightFaceColor = const Color(0xFF6BC9B9);
      outlineColor = const Color(0xFF2D9C8B);
    } else if (isFinish) {
      topStart = const Color(0xFFFFFDF4);
      topEnd = const Color(0xFFFFECC0);
      leftFaceColor = const Color(0xFFFFCF70);
      rightFaceColor = const Color(0xFFE0A33A);
      outlineColor = const Color(0xFFC58520);
    } else if (isCompleted) {
      topStart = const Color(0xFFFFF4F8);
      topEnd = const Color(0xFFFFDAE7);
      leftFaceColor = const Color(0xFFFFA3C4);
      rightFaceColor = const Color(0xFFE37099);
      outlineColor = const Color(0xFFCF5683);
    } else {
      topStart = _topWhite;
      topEnd = _topSoftBlue;
      leftFaceColor = _leftLit;
      rightFaceColor = _rightShadow;
      outlineColor = _edgeStroke;
    }

    // Left lit face
    final Path leftFace = Path()
      ..moveTo(leftMid.dx, leftMid.dy)
      ..quadraticBezierTo(leftBotCtrl.dx, leftBotCtrl.dy, leftB.dx, leftB.dy)
      ..lineTo(botL.dx, botL.dy)
      ..quadraticBezierTo(botLeftCtrl.dx, botLeftCtrl.dy, botMid.dx, botMid.dy)
      ..lineTo(botMid.dx, botMid.dy + h)
      ..quadraticBezierTo(
          botLeftCtrl.dx, botLeftCtrl.dy + h, botL.dx, botL.dy + h)
      ..lineTo(leftB.dx, leftB.dy + h)
      ..quadraticBezierTo(
          leftBotCtrl.dx, leftBotCtrl.dy + h, leftMid.dx, leftMid.dy + h)
      ..close();
    canvas.drawPath(
      leftFace,
      Paint()..color = leftFaceColor.withValues(alpha: opacity),
    );

    // Right shadow face
    final Path rightFace = Path()
      ..moveTo(botMid.dx, botMid.dy)
      ..quadraticBezierTo(botRightCtrl.dx, botRightCtrl.dy, botR.dx, botR.dy)
      ..lineTo(rightB.dx, rightB.dy)
      ..quadraticBezierTo(
          rightBotCtrl.dx, rightBotCtrl.dy, rightMid.dx, rightMid.dy)
      ..lineTo(rightMid.dx, rightMid.dy + h)
      ..quadraticBezierTo(
          rightBotCtrl.dx, rightBotCtrl.dy + h, rightB.dx, rightB.dy + h)
      ..lineTo(botR.dx, botR.dy + h)
      ..quadraticBezierTo(
          botRightCtrl.dx, botRightCtrl.dy + h, botMid.dx, botMid.dy + h)
      ..close();
    canvas.drawPath(
      rightFace,
      Paint()..color = rightFaceColor.withValues(alpha: opacity),
    );

    // Center ridge highlight between left & right faces
    canvas.drawLine(
      botMid,
      Offset(botMid.dx, botMid.dy + h),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45 * opacity)
        ..strokeWidth = 1.2,
    );

    // 3. Rounded top diamond face + crisp silhouette border (keeps far platforms sharp)
    final Path topFace = Path()
      ..moveTo(topL.dx, topL.dy)
      ..quadraticBezierTo(top.dx, top.dy, topR.dx, topR.dy)
      ..lineTo(rightT.dx, rightT.dy)
      ..quadraticBezierTo(right.dx, right.dy, rightB.dx, rightB.dy)
      ..lineTo(botR.dx, botR.dy)
      ..quadraticBezierTo(bottom.dx, bottom.dy, botL.dx, botL.dy)
      ..lineTo(leftB.dx, leftB.dy)
      ..quadraticBezierTo(left.dx, left.dy, leftT.dx, leftT.dy)
      ..close();

    final Rect topBounds = Rect.fromLTRB(-dx, -dy, dx, dy);
    canvas.drawPath(
      topFace,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            topStart.withValues(alpha: opacity),
            topEnd.withValues(alpha: opacity),
          ],
        ).createShader(topBounds),
    );

    // Subtle geometric dot-grid texture
    canvas.save();
    canvas.clipPath(topFace);
    final Paint dotPaint = Paint()
      ..color = const Color(0xFF64748B).withValues(alpha: 0.16 * opacity);
    for (int gx = -2; gx <= 2; gx++) {
      for (int gy = -2; gy <= 2; gy++) {
        if (gx == 0 && gy == 0) continue;
        final double px = (gx - gy) * halfSize * 0.27;
        final double py = (gx + gy) * halfSize * 0.155;
        canvas.drawCircle(Offset(px, py), 1.35, dotPaint);
      }
    }
    canvas.restore();

    // Clean outline around top face so every platform separates cleanly from sky/clouds
    canvas.drawPath(
      topFace,
      Paint()
        ..color = outlineColor.withValues(alpha: 0.42 * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35,
    );

    // 4. Target checkpoint light beam (compact height so it never clips HUD) + pulse rim
    if (isTarget) {
      final double pulse = 0.5 + 0.5 * math.sin(_glowPhase);
      final Color beamColor = isFinish ? _warmGold : _primaryPink;

      final Rect beamRect = Rect.fromLTRB(-dx * 0.52, -84, dx * 0.52, 4);
      final Path beamPath = Path()
        ..moveTo(-dx * 0.40, 0)
        ..lineTo(-dx * 0.24, -84)
        ..lineTo(dx * 0.24, -84)
        ..lineTo(dx * 0.40, 0)
        ..close();
      canvas.drawPath(
        beamPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              beamColor.withValues(alpha: (0.20 + 0.08 * pulse) * opacity),
              beamColor.withValues(alpha: (0.06 + 0.03 * pulse) * opacity),
              beamColor.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.52, 1.0],
          ).createShader(beamRect),
      );

      canvas.drawPath(
        topFace,
        Paint()
          ..color = beamColor.withValues(alpha: (0.55 + 0.30 * pulse) * opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8,
      );
    }

    // 5. Platform-specific surface emblems
    if (index == 0) {
      canvas.drawPath(
        topFace,
        Paint()
          ..color = _mintGreen.withValues(alpha: 0.70 * opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
      _drawMiniFlag(canvas, Offset(-dx * 0.44, -dy * 0.08), opacity);

      // Larger, high-contrast START badge
      final Offset labelPos = Offset(0, dy * 0.34);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: labelPos,
            width: _startLabelPainter.width + 14,
            height: _startLabelPainter.height + 6,
          ),
          const Radius.circular(8),
        ),
        Paint()..color = const Color(0xFFCCFBF1).withValues(alpha: 0.85 * opacity),
      );
      _startLabelPainter.paint(
        canvas,
        Offset(
          labelPos.dx - _startLabelPainter.width / 2,
          labelPos.dy - _startLabelPainter.height / 2,
        ),
      );
    } else if (isFinish) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 48, height: 25),
        Paint()
          ..color = _warmGold.withValues(alpha: (isTarget ? 0.98 : 0.78) * opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0,
      );
      _drawStar(canvas, Offset.zero, 10.5, _warmGold.withValues(alpha: opacity));
    } else if (isTarget) {
      final double pulse = 0.5 + 0.5 * math.sin(_glowPhase);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: 30 + pulse * 6,
          height: 16 + pulse * 3,
        ),
        Paint()..color = _primaryPink.withValues(alpha: (0.18 + 0.08 * pulse) * opacity),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 13, height: 7),
        Paint()..color = _primaryPink.withValues(alpha: 0.92 * opacity),
      );
      // High-contrast solid pink floating '?' checkpoint badge
      final Offset badgeCenter = Offset(0, -28 - pulse * 4.0);
      canvas.drawCircle(
        badgeCenter.translate(0, 2),
        12.5,
        Paint()..color = const Color(0xFF1F2540).withValues(alpha: 0.16 * opacity),
      );
      canvas.drawCircle(
        badgeCenter,
        12.5,
        Paint()..color = _primaryPink.withValues(alpha: opacity),
      );
      canvas.drawCircle(
        badgeCenter,
        12.5,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.95 * opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      _quizIconPainter.paint(
        canvas,
        Offset(
          badgeCenter.dx - _quizIconPainter.width / 2,
          badgeCenter.dy - _quizIconPainter.height / 2,
        ),
      );
    } else if (isCompleted) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 14, height: 7.5),
        Paint()..color = _primaryPink.withValues(alpha: 0.55 * opacity),
      );
    } else {
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 12, height: 6.5),
        Paint()..color = _accentPurple.withValues(alpha: 0.45 * opacity),
      );
    }
  }

  void _drawMiniFlag(Canvas canvas, Offset base, double alpha) {
    final Paint pole = Paint()
      ..color = const Color(0xFF1F2540).withValues(alpha: 0.78 * alpha)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(base, Offset(base.dx, base.dy - 24), pole);

    final Path pennant = Path()
      ..moveTo(base.dx, base.dy - 24)
      ..lineTo(base.dx + 16, base.dy - 18.5)
      ..lineTo(base.dx, base.dy - 13)
      ..close();
    canvas.drawPath(
      pennant,
      Paint()..color = _mintGreen.withValues(alpha: 0.98 * alpha),
    );
  }

  void _drawStar(Canvas canvas, Offset c, double radius, Color color) {
    final Path path = Path();
    const int points = 5;
    for (int i = 0; i < points * 2; i++) {
      final double r = i.isEven ? radius : radius * 0.46;
      final double angle = -math.pi / 2 + i * math.pi / points;
      final double x = c.dx + math.cos(angle) * r;
      final double y = c.dy + math.sin(angle) * r * 0.62;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }
}