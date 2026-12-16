import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../physics/isometric_math.dart';

/// Translucent Pixel Neo-Arcade opponent ghost (purely visual, non-colliding)
/// matching the player's pixel proportions in `sky` (#5CC8FF).
class GhostPlayerComponent extends PositionComponent {
  static const Color _ink = Color(0xFF17151F);
  static const Color _ghostMain = Color(0xFF5CC8FF);
  static const Color _ghostLight = Color(0xFFA6E3FF);
  static const Color _ghostDark = Color(0xFF1A96D8);
  static const Color _surface = Color(0xFFFFFFFF);
  static const Color _tomato = Color(0xFFFF5A47);

  static const double _hopDuration = 0.42;
  static const double _px = 3.0;
  static const double _baseScale = 1.12;

  double wx = 0.0;
  double wy = 0.0;
  double wz = 0.0;

  String displayName;
  bool isRespawning = false;
  bool isConnected = true;

  bool _isHopping = false;
  double _hopElapsed = 0.0;
  double _startWx = 0.0;
  double _startWy = 0.0;
  double _targetWx = 0.0;
  double _targetWy = 0.0;
  double _hopPeakHeight = 96.0;

  double _screenOffsetX = 0.0;
  double _screenOffsetY = 0.0;
  double _targetScreenOffsetX = 0.0;
  double _targetScreenOffsetY = 0.0;

  double _time = 0.0;
  TextPainter? _namePainter;
  String _cachedName = '';

  GhostPlayerComponent({
    this.displayName = 'Opponent',
  }) : super(anchor: Anchor.center);

  bool get isHopping => _isHopping;

  Vector2 get groundScreenPos =>
      IsometricMath.worldToScreen(wx, wy, 0.0) +
      Vector2(_screenOffsetX, _screenOffsetY);

  void snapTo(double targetWx, double targetWy, {required bool sharePlatform}) {
    wx = targetWx;
    wy = targetWy;
    wz = 0.0;
    _isHopping = false;
    _hopElapsed = 0.0;
    setSharedPlatformOffset(sharePlatform, immediate: true);
    syncTransform();
  }

  void hopTo(double targetWx, double targetWy, {required bool sharePlatform}) {
    setSharedPlatformOffset(sharePlatform);
    final double dx = targetWx - wx;
    final double dy = targetWy - wy;
    final double dist = math.sqrt(dx * dx + dy * dy);
    if (dist < 1.0) {
      wx = targetWx;
      wy = targetWy;
      wz = 0.0;
      _isHopping = false;
      syncTransform();
      return;
    }

    _startWx = wx;
    _startWy = wy;
    _targetWx = targetWx;
    _targetWy = targetWy;
    _hopPeakHeight = (78.0 + dist * 0.22).clamp(80.0, 155.0);
    _hopElapsed = 0.0;
    _isHopping = true;
  }

  void setSharedPlatformOffset(bool sharePlatform, {bool immediate = false}) {
    _targetScreenOffsetX = sharePlatform ? -26.0 : 0.0;
    _targetScreenOffsetY = sharePlatform ? -10.0 : 0.0;
    if (immediate) {
      _screenOffsetX = _targetScreenOffsetX;
      _screenOffsetY = _targetScreenOffsetY;
    }
  }

  void syncTransform() {
    final Vector2 p = IsometricMath.worldToScreen(wx, wy, wz);
    position.setValues(p.x + _screenOffsetX, p.y + _screenOffsetY);
  }

  @override
  void update(double dt) {
    super.update(dt);
    final double safeDt = dt.clamp(0.0, 0.05);
    _time += safeDt;

    final double offsetLerp = 1.0 - math.exp(-10.0 * safeDt);
    _screenOffsetX += (_targetScreenOffsetX - _screenOffsetX) * offsetLerp;
    _screenOffsetY += (_targetScreenOffsetY - _screenOffsetY) * offsetLerp;

    if (_isHopping) {
      _hopElapsed += safeDt;
      final double t = (_hopElapsed / _hopDuration).clamp(0.0, 1.0);
      final double eased = Curves.easeInOut.transform(t);
      wx = _startWx + (_targetWx - _startWx) * eased;
      wy = _startWy + (_targetWy - _startWy) * eased;
      wz = 4.0 * _hopPeakHeight * t * (1.0 - t);

      if (t >= 1.0) {
        wx = _targetWx;
        wy = _targetWy;
        wz = 0.0;
        _isHopping = false;
      }
    }

    syncTransform();
  }

  void _ensureNamePainter() {
    final String label = !isConnected
        ? '$displayName · Offline'
        : isRespawning
            ? '$displayName · Respawning'
            : displayName;
    if (_cachedName == label && _namePainter != null) return;
    _cachedName = label;
    _namePainter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: _ink,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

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
    super.render(canvas);

    final double baseAlpha = !isConnected
        ? 0.26
        : isRespawning
            ? 0.26 + 0.16 * (0.5 + 0.5 * math.sin(_time * 12.0))
            : 0.56;

    final double floatY =
        _isHopping ? 0.0 : (math.sin(_time * 3.4) * 2.5).roundToDouble();

    // 1. Flat isometric pixel shadow
    final double shadowScale = (1.0 - (wz / 240.0)).clamp(0.45, 1.0);
    final double sw = 30.0 * shadowScale;
    final double sh = 13.0 * shadowScale;
    final double sy = wz * 0.55 + 3;
    final Path shadow = Path()
      ..moveTo(0, sy - sh * 0.5)
      ..lineTo(sw * 0.5, sy)
      ..lineTo(0, sy + sh * 0.5)
      ..lineTo(-sw * 0.5, sy)
      ..close();
    canvas.drawPath(
      shadow,
      Paint()..color = _ghostDark.withValues(alpha: baseAlpha * 0.35),
    );

    canvas.save();
    canvas.translate(0, floatY);
    canvas.scale(_baseScale, _baseScale);

    // 2. Antenna
    _pxRect(canvas, -0.5, -18, 1, 2, _ink, baseAlpha);
    _pxRect(canvas, -1.5, -20.5, 3, 3, _ink, baseAlpha);
    _pxRect(canvas, -1.0, -20.0, 2, 2, _ghostLight, baseAlpha * 1.2);

    // 3. Pixel Ghost Silhouette (wavy pixel skirt bottom)
    _pxRect(canvas, -5, -16.5, 10, 14, _ink, baseAlpha);
    _pxRect(canvas, -6, -15.5, 12, 12.5, _ink, baseAlpha);

    // Sky-blue pixel fill
    _pxRect(canvas, -5, -14.5, 10, 11, _ghostMain, baseAlpha);
    _pxRect(canvas, -4, -15.5, 8, 12, _ghostMain, baseAlpha);
    _pxRect(canvas, -4, -15.5, 5, 1.2, _ghostLight, baseAlpha);
    _pxRect(canvas, 3.8, -14.0, 1.2, 10, _ghostDark, baseAlpha);

    // Wavy ghost pixel feet
    _pxRect(canvas, -5, -3.0, 2.5, 1.5, _ghostMain, baseAlpha);
    _pxRect(canvas, -1.2, -3.0, 2.4, 1.5, _ghostMain, baseAlpha);
    _pxRect(canvas, 2.5, -3.0, 2.5, 1.5, _ghostMain, baseAlpha);

    // 4. Pixel visor & eyes
    _pxRect(canvas, -4.0, -13.0, 8.0, 5.5, _ink, baseAlpha);
    _pxRect(canvas, -3.4, -12.4, 6.8, 4.3, _surface, baseAlpha * 1.15);
    _pxRect(canvas, -2.4, -11.3, 1.4, 1.8, _ink, baseAlpha * 1.35);
    _pxRect(canvas, 1.0, -11.3, 1.4, 1.8, _ink, baseAlpha * 1.35);

    canvas.restore();

    // 5. Crisp Neo-Arcade pixel nameplate pill above ghost
    _ensureNamePainter();
    if (_namePainter != null) {
      const double padX = 7.0;
      const double padY = 3.0;
      final double pillW = _namePainter!.width + padX * 2;
      final double pillH = _namePainter!.height + padY * 2;
      final Rect pillRect = Rect.fromCenter(
        center: Offset(0, floatY - 76),
        width: pillW,
        height: pillH,
      );
      final Color pillBg = !isConnected
          ? const Color(0xFFE6DCC6)
          : isRespawning
              ? _tomato
              : _ghostMain;

      canvas.drawRect(
        pillRect.shift(const Offset(2, 2)),
        Paint()..color = _ink.withValues(alpha: 0.78),
      );
      canvas.drawRect(
        pillRect,
        Paint()..color = pillBg.withValues(alpha: 0.92),
      );
      canvas.drawRect(
        pillRect,
        Paint()
          ..color = _ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
      _namePainter!.paint(
        canvas,
        Offset(pillRect.left + padX, pillRect.top + padY),
      );
    }
  }
}