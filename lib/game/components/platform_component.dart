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
        color: _ink,
        fontSize: 11.5,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.2,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  late final TextPainter _quizIconPainter = TextPainter(
    text: const TextSpan(
      text: '?',
      style: TextStyle(
        color: _ink,
        fontSize: 16,
        fontWeight: FontWeight.w900,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  // Neo-Arcade pixel voxel palette
  static const Color _ink = Color(0xFF17151F);
  static const Color _surface = Color(0xFFFFFFFF);
  static const Color _surfaceAlt = Color(0xFFF5EEDD);
  static const Color _line = Color(0xFFE6DCC6);
  static const Color _primary = Color(0xFFFF6B2C);
  static const Color _sun = Color(0xFFFFD23F);
  static const Color _sunDark = Color(0xFFE0AC1A);
  static const Color _sunDeep = Color(0xFFC28E0E);
  static const Color _lime = Color(0xFFB8F34B);
  static const Color _limeSoft = Color(0xFFEAFBC4);
  static const Color _limeMid = Color(0xFF93D62B);
  static const Color _limeDeep = Color(0xFF6BA618);
  static const Color _sky = Color(0xFF5CC8FF);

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
    final double rawT = ((_entryElapsed - entryDelay) / 0.42).clamp(0.0, 1.0);
    if (rawT >= 1.0) return 0.0;
    const double c1 = 1.70158;
    const double c3 = c1 + 1.0;
    final double eased =
        1.0 + c3 * math.pow(rawT - 1.0, 3) + c1 * math.pow(rawT - 1.0, 2);
    return (1.0 - eased) * 56.0;
  }

  double get _entryOpacity {
    if (_entryElapsed < entryDelay) return 0.0;
    return ((_entryElapsed - entryDelay) / 0.22).clamp(0.0, 1.0);
  }

  @override
  void update(double dt) {
    super.update(dt);
    final double safeDt = dt.clamp(0.0, 0.05);
    _floatTime += safeDt;
    if (_entryElapsed < entryDelay + 0.5) {
      _entryElapsed += safeDt;
    }
    if (isTarget || isFinish) _glowPhase += safeDt * 3.4;

    if (_bounceOffset.abs() > 0.05 || _bounceVelocity.abs() > 0.05) {
      final double force = -195.0 * _bounceOffset - 15.0 * _bounceVelocity;
      _bounceVelocity += force * safeDt;
      _bounceOffset += _bounceVelocity * safeDt;
    } else if (_bounceOffset != 0.0) {
      _bounceOffset = 0.0;
      _bounceVelocity = 0.0;
    }

    // Subtle quantized pixel hover bob
    final double hoverZ =
        (math.sin(_floatTime * 1.9 + _floatPhaseOffset) * 2.0).roundToDouble();
    position = IsometricMath.worldToScreen(wx, wy, hoverZ - _bounceOffset) +
        Vector2(0, _entryOffsetY);
  }

  @override
  void render(Canvas canvas) {
    final double opacity = _entryOpacity;
    if (opacity <= 0.01) return;

    final double dx = 2.0 * halfSize * IsometricMath.cos30;
    final double dy = halfSize;
    final double h = blockHeight;

    final Offset top = Offset(0, -dy);
    final Offset right = Offset(dx, 0);
    final Offset bottom = Offset(0, dy);
    final Offset left = Offset(-dx, 0);

    // 1. Crisp flat isometric drop shadow (zero muddy blur)
    final Path shadowDiamond = Path()
      ..moveTo(0, -dy + h + 12)
      ..lineTo(dx * 0.96, h + 12)
      ..lineTo(0, dy + h + 12)
      ..lineTo(-dx * 0.96, h + 12)
      ..close();
    canvas.drawPath(
      shadowDiamond,
      Paint()..color = _ink.withValues(alpha: 0.14 * opacity),
    );

    // 2. Choose crisp flat Neo-Arcade block palette
    late final Color topColor;
    late final Color leftColor;
    late final Color rightColor;
    late final Color bevelColor;

    if (index == 0) {
      topColor = _lime;
      leftColor = _limeMid;
      rightColor = _limeDeep;
      bevelColor = _limeSoft;
    } else if (isFinish) {
      topColor = _sun;
      leftColor = _sunDark;
      rightColor = _sunDeep;
      bevelColor = const Color(0xFFFFF1BF);
    } else if (isCompleted) {
      topColor = _limeSoft;
      leftColor = _lime;
      rightColor = _limeMid;
      bevelColor = _surface;
    } else if (isTarget) {
      topColor = _surface;
      leftColor = const Color(0xFFFFD9C6);
      rightColor = const Color(0xFFFFB28E);
      bevelColor = const Color(0xFFFFF1BF);
    } else {
      topColor = _surface;
      leftColor = _surfaceAlt;
      rightColor = _line;
      bevelColor = _surface;
    }

    // 3. Sharp isometric voxel faces
    final Path leftFace = Path()
      ..moveTo(left.dx, left.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..lineTo(bottom.dx, bottom.dy + h)
      ..lineTo(left.dx, left.dy + h)
      ..close();

    final Path rightFace = Path()
      ..moveTo(bottom.dx, bottom.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(right.dx, right.dy + h)
      ..lineTo(bottom.dx, bottom.dy + h)
      ..close();

    final Path topFace = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..lineTo(left.dx, left.dy)
      ..close();

    canvas.drawPath(leftFace, Paint()..color = leftColor.withValues(alpha: opacity));
    canvas.drawPath(
      rightFace,
      Paint()..color = rightColor.withValues(alpha: opacity),
    );
    canvas.drawPath(topFace, Paint()..color = topColor.withValues(alpha: opacity));

    // Pixel brick/voxel lip strip along upper side edges for tactile 8-bit depth
    final double lipH = 10.0;
    final Path leftLip = Path()
      ..moveTo(left.dx, left.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..lineTo(bottom.dx, bottom.dy + lipH)
      ..lineTo(left.dx, left.dy + lipH)
      ..close();
    final Path rightLip = Path()
      ..moveTo(bottom.dx, bottom.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(right.dx, right.dy + lipH)
      ..lineTo(bottom.dx, bottom.dy + lipH)
      ..close();
    canvas.drawPath(
      leftLip,
      Paint()..color = _surface.withValues(alpha: 0.24 * opacity),
    );
    canvas.drawPath(
      rightLip,
      Paint()..color = _ink.withValues(alpha: 0.08 * opacity),
    );

    // Subtle pixel brick notches on side faces
    final Paint brickLine = Paint()
      ..color = _ink.withValues(alpha: 0.16 * opacity)
      ..strokeWidth = 1.6;
    final double midY = h * 0.54;
    canvas.drawLine(
      Offset(left.dx, left.dy + midY),
      Offset(bottom.dx, bottom.dy + midY),
      brickLine,
    );
    canvas.drawLine(
      Offset(bottom.dx, bottom.dy + midY),
      Offset(right.dx, right.dy + midY),
      brickLine,
    );
    // Vertical brick joints
    canvas.drawLine(
      Offset(left.dx * 0.5, bottom.dy * 0.5 + lipH),
      Offset(left.dx * 0.5, bottom.dy * 0.5 + midY),
      brickLine,
    );
    canvas.drawLine(
      Offset(right.dx * 0.5, bottom.dy * 0.5 + midY),
      Offset(right.dx * 0.5, bottom.dy * 0.5 + h),
      brickLine,
    );

    // 4. Inner pixel bevel frame on top face
    final double inset = 0.84;
    final Path innerBevel = Path()
      ..moveTo(0, -dy * inset)
      ..lineTo(dx * inset, 0)
      ..lineTo(0, dy * inset)
      ..lineTo(-dx * inset, 0)
      ..close();
    canvas.drawPath(
      innerBevel,
      Paint()
        ..color = bevelColor.withValues(alpha: 0.55 * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // 5. Crisp Neo-Arcade 2.2px ink outlines on every voxel edge
    final Paint outline = Paint()
      ..color = _ink.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.miter;
    canvas.drawPath(leftFace, outline);
    canvas.drawPath(rightFace, outline);
    canvas.drawPath(topFace, outline);

    // 6. Platform-specific pixel surface details
    if (index == 0) {
      _drawPixelFlag(canvas, Offset(-dx * 0.42, -dy * 0.08), _primary, opacity);
      _drawStartBadge(canvas, Offset(0, dy * 0.40), opacity);
    } else if (isFinish) {
      _drawFinishCheckers(canvas, dx, dy, opacity);
      _drawPixelFlag(canvas, Offset(dx * 0.40, -dy * 0.14), _primary, opacity);
    } else if (isTarget) {
      final double pulse = 0.5 + 0.5 * math.sin(_glowPhase);
      // Pulsing Neo-Arcade orange pixel rim
      canvas.drawPath(
        innerBevel,
        Paint()
          ..color = _primary.withValues(alpha: (0.65 + 0.35 * pulse) * opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0,
      );

      // Isometric pixel bullseye target center (hints perfect landing zone)
      _drawPixelDiamond(
        canvas,
        Offset.zero,
        16 + (pulse > 0.5 ? 2 : 0),
        9 + (pulse > 0.5 ? 1 : 0),
        fill: const Color(0xFFFFE3D3).withValues(alpha: opacity),
        stroke: _primary.withValues(alpha: opacity),
      );
      _drawPixelDiamond(
        canvas,
        Offset.zero,
        6,
        3.5,
        fill: _primary.withValues(alpha: opacity),
      );

      // Floating chunky pixel '?' arcade block (quantized 2px bob)
      final double bobY = -36.0 - (pulse * 5.0).roundToDouble();
      _drawPixelQuestionBlock(canvas, Offset(0, bobY), opacity);
    } else if (isCompleted) {
      _drawPixelDiamond(
        canvas,
        Offset.zero,
        9,
        5,
        fill: _limeDeep.withValues(alpha: 0.7 * opacity),
        stroke: _ink.withValues(alpha: 0.55 * opacity),
      );
    } else {
      // Upcoming tile subtle center pixel stud
      _drawPixelDiamond(
        canvas,
        Offset.zero,
        8,
        4.5,
        fill: _sky.withValues(alpha: 0.55 * opacity),
        stroke: _ink.withValues(alpha: 0.45 * opacity),
      );
    }
  }

  void _drawPixelDiamond(
    Canvas canvas,
    Offset center,
    double rx,
    double ry, {
    Color? fill,
    Color? stroke,
  }) {
    final Path p = Path()
      ..moveTo(center.dx, center.dy - ry)
      ..lineTo(center.dx + rx, center.dy)
      ..lineTo(center.dx, center.dy + ry)
      ..lineTo(center.dx - rx, center.dy)
      ..close();
    if (fill != null) canvas.drawPath(p, Paint()..color = fill);
    if (stroke != null) {
      canvas.drawPath(
        p,
        Paint()
          ..color = stroke
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
  }

  void _drawStartBadge(Canvas canvas, Offset center, double opacity) {
    final double w = _startLabelPainter.width + 14;
    final double h = _startLabelPainter.height + 6;
    final Rect box = Rect.fromCenter(center: center, width: w, height: h);
    // Hard shadow
    canvas.drawRect(
      box.shift(const Offset(2, 2)),
      Paint()..color = _ink.withValues(alpha: opacity),
    );
    canvas.drawRect(box, Paint()..color = _surface.withValues(alpha: opacity));
    canvas.drawRect(
      box,
      Paint()
        ..color = _ink.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    _startLabelPainter.paint(
      canvas,
      Offset(
        center.dx - _startLabelPainter.width / 2,
        center.dy - _startLabelPainter.height / 2,
      ),
    );
  }

  void _drawPixelQuestionBlock(Canvas canvas, Offset center, double opacity) {
    const double sz = 24.0;
    final Rect box = Rect.fromCenter(center: center, width: sz, height: sz);

    // Crisp hard shadow
    canvas.drawRect(
      box.shift(const Offset(3, 3)),
      Paint()..color = _ink.withValues(alpha: opacity),
    );
    // Sun yellow arcade block
    canvas.drawRect(box, Paint()..color = _sun.withValues(alpha: opacity));
    // Top-left pixel highlight
    canvas.drawRect(
      Rect.fromLTWH(box.left + 2, box.top + 2, sz - 6, 3),
      Paint()..color = const Color(0xFFFFF1BF).withValues(alpha: opacity),
    );
    // 4 corner pixel rivets
    final Paint rivet = Paint()..color = _ink.withValues(alpha: 0.45 * opacity);
    canvas.drawRect(Rect.fromLTWH(box.left + 3, box.top + 3, 2, 2), rivet);
    canvas.drawRect(Rect.fromLTWH(box.right - 5, box.top + 3, 2, 2), rivet);
    canvas.drawRect(Rect.fromLTWH(box.left + 3, box.bottom - 5, 2, 2), rivet);
    canvas.drawRect(Rect.fromLTWH(box.right - 5, box.bottom - 5, 2, 2), rivet);

    canvas.drawRect(
      box,
      Paint()
        ..color = _ink.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );

    _quizIconPainter.paint(
      canvas,
      Offset(
        center.dx - _quizIconPainter.width / 2,
        center.dy - _quizIconPainter.height / 2,
      ),
    );
  }

  void _drawPixelFlag(
    Canvas canvas,
    Offset base,
    Color pennantColor,
    double alpha,
  ) {
    // Pole
    canvas.drawRect(
      Rect.fromLTWH(base.dx - 1.5, base.dy - 26, 3, 26),
      Paint()..color = _ink.withValues(alpha: alpha),
    );
    // Pixel pennant (two stepped rects)
    final Rect flagMain = Rect.fromLTWH(base.dx + 1.5, base.dy - 25, 14, 10);
    canvas.drawRect(flagMain, Paint()..color = pennantColor.withValues(alpha: alpha));
    canvas.drawRect(
      flagMain,
      Paint()
        ..color = _ink.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    // Gold pixel finial
    canvas.drawRect(
      Rect.fromLTWH(base.dx - 2.5, base.dy - 29, 5, 4),
      Paint()..color = _sun.withValues(alpha: alpha),
    );
  }

  void _drawFinishCheckers(Canvas canvas, double dx, double dy, double alpha) {
    // Isometric 2x4 checkered pixel strip across the finish platform
    const int cols = 4;
    const int rows = 2;
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final double u0 = -0.5 + c * (1.0 / cols);
        final double u1 = u0 + (1.0 / cols);
        final double v0 = -0.25 + r * (0.5 / rows);
        final double v1 = v0 + (0.5 / rows);

        Offset iso(double u, double v) =>
            Offset((u - v) * dx * 0.6, (u + v) * dy * 0.6);

        final Path cell = Path()
          ..moveTo(iso(u0, v0).dx, iso(u0, v0).dy)
          ..lineTo(iso(u1, v0).dx, iso(u1, v0).dy)
          ..lineTo(iso(u1, v1).dx, iso(u1, v1).dy)
          ..lineTo(iso(u0, v1).dx, iso(u0, v1).dy)
          ..close();

        final bool dark = (r + c).isEven;
        canvas.drawPath(
          cell,
          Paint()..color = (dark ? _ink : _surface).withValues(alpha: alpha),
        );
      }
    }
  }
}