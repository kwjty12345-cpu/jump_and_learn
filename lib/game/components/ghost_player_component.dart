import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../physics/isometric_math.dart';

class GhostPlayerComponent extends PositionComponent {
  static const Color _ghostMain = Color(0xFF00ACC1);
  static const Color _ghostHighlight = Color(0xFF4DD0E1);
  static const Color _ghostDark = Color(0xFF007C91);
  static const double _hopDuration = 0.42;

  double wx = 0.0;
  double wy = 0.0;
  double wz = 0.0;

  String displayName;
  bool isRespawning = false;
  bool isConnected = true;

  // 平滑跳格插值状态
  bool _isHopping = false;
  double _hopElapsed = 0.0;
  double _startWx = 0.0;
  double _startWy = 0.0;
  double _targetWx = 0.0;
  double _targetWy = 0.0;
  double _hopPeakHeight = 96.0;

  // 同格错位（屏幕空间轻微偏移，避免与本地玩家完全重叠）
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

  /// 瞬间定位（首次同步或重开时使用）
  void snapTo(double targetWx, double targetWy, {required bool sharePlatform}) {
    wx = targetWx;
    wy = targetWy;
    wz = 0.0;
    _isHopping = false;
    _hopElapsed = 0.0;
    setSharedPlatformOffset(sharePlatform, immediate: true);
    syncTransform();
  }

  /// 触发抛物线跳格动画（前进、退格、重置均可平滑过渡）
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

  /// 双方站在同一平台时，将幽灵稍微偏到左上方，避免挡住自己
  void setSharedPlatformOffset(bool sharePlatform, {bool immediate = false}) {
    _targetScreenOffsetX = sharePlatform ? -24.0 : 0.0;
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
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    // 掉线更淡、复活闪烁、正常保持半透明幽灵质感
    final double baseAlpha = !isConnected
        ? 0.22
        : isRespawning
            ? 0.24 + 0.14 * (0.5 + 0.5 * math.sin(_time * 12.0))
            : 0.46;

    // 轻微漂浮感
    final double floatY = _isHopping ? 0.0 : math.sin(_time * 3.4) * 3.0;

    // 1. 地面虚影（随起跳高度缩放淡化）
    final double shadowScale = (1.0 - (wz / 240.0)).clamp(0.45, 1.0);
    final Paint shadowPaint = Paint()
      ..color = _ghostDark.withValues(alpha: baseAlpha * 0.40 * shadowScale);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, wz * 0.55 + 4),
        width: 34 * shadowScale,
        height: 15 * shadowScale,
      ),
      shadowPaint,
    );

    canvas.save();
    canvas.translate(0, floatY);

    // 2. 柔和青色外光晕
    final Paint glowPaint = Paint()
      ..color = _ghostHighlight.withValues(alpha: baseAlpha * 0.38)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-18, -50, 36, 52),
        const Radius.circular(18),
      ),
      glowPaint,
    );

    // 3. 半透明角色身体
    final RRect bodyRect = RRect.fromRectAndCorners(
      const Rect.fromLTWH(-15, -46, 30, 46),
      topLeft: const Radius.circular(15),
      topRight: const Radius.circular(15),
      bottomLeft: const Radius.circular(13),
      bottomRight: const Radius.circular(13),
    );
    final Paint bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          _ghostHighlight.withValues(alpha: baseAlpha),
          _ghostMain.withValues(alpha: baseAlpha),
          _ghostDark.withValues(alpha: baseAlpha * 0.92),
        ],
      ).createShader(bodyRect.outerRect);
    canvas.drawRRect(bodyRect, bodyPaint);

    // 半透明白边描边，保证在亮色天空和白色平台上清晰可见
    final Paint outlinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = Colors.white.withValues(alpha: baseAlpha * 1.15);
    canvas.drawRRect(bodyRect, outlinePaint);

    // 4. 顶部天线与发光球
    final Paint antennaStem = Paint()
      ..color = _ghostMain.withValues(alpha: baseAlpha * 1.2)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(0, -46), const Offset(0, -56), antennaStem);
    canvas.drawCircle(
      const Offset(0, -58),
      3.8,
      Paint()
        ..color =
            const Color(0xFFB2EBF2).withValues(alpha: baseAlpha * 1.45),
    );

    // 5. 表情（眼睛 + 微笑）
    final Paint facePaint = Paint()
      ..color = const Color(0xFF0F172A).withValues(alpha: baseAlpha * 1.35);
    canvas.drawCircle(const Offset(-5.5, -28), 2.3, facePaint);
    canvas.drawCircle(const Offset(5.5, -28), 2.3, facePaint);

    final Paint smilePaint = Paint()
      ..color = const Color(0xFF0F172A).withValues(alpha: baseAlpha * 1.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(0, -24), width: 7, height: 5),
      0.15 * math.pi,
      0.70 * math.pi,
      false,
      smilePaint,
    );

    // 6. 头顶悬浮名字标签
    _ensureNamePainter();
    if (_namePainter != null) {
      const double padX = 7.0;
      const double padY = 3.0;
      final double pillW = _namePainter!.width + padX * 2;
      final double pillH = _namePainter!.height + padY * 2;
      final Rect pillRect = Rect.fromCenter(
        center: const Offset(0, -74),
        width: pillW,
        height: pillH,
      );
      final Color pillBg = !isConnected
          ? const Color(0xFF64748B)
          : isRespawning
              ? const Color(0xFFEA580C)
              : _ghostDark;
      canvas.drawRRect(
        RRect.fromRectAndRadius(pillRect, const Radius.circular(999)),
        Paint()..color = pillBg.withValues(alpha: 0.74),
      );
      _namePainter!.paint(
        canvas,
        Offset(pillRect.left + padX, pillRect.top + padY),
      );
    }

    canvas.restore();
  }
}