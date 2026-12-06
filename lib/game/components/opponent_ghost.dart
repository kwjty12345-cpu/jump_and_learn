import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;
import '../../features/multiplayer/domain/multiplayer_models.dart';

class OpponentGhost extends PositionComponent {
  final Stream<MultiplayerPlayer?>? opponentStream;
  final Vector2 Function(int platformIndex)? platformPositionResolver;
  final Vector2 fallbackOrigin;
  final Vector2 fallbackIsoStep;
  final double jumpDuration;
  final double jumpArcHeight;
  final Color ghostColor;

  StreamSubscription<MultiplayerPlayer?>? _subscription;
  MultiplayerPlayer? _latestPlayer;

  int _currentPlatformIndex = 0;
  Vector2 _startPos = Vector2.zero();
  Vector2 _targetPos = Vector2.zero();
  double _jumpElapsed = 1.0;
  double _bobClock = 0.0;
  bool _hasInitializedPosition = false;

  OpponentGhost({
    this.opponentStream,
    this.platformPositionResolver,
    Vector2? fallbackOrigin,
    Vector2? fallbackIsoStep,
    this.jumpDuration = 0.42,
    this.jumpArcHeight = 54.0,
    this.ghostColor = const Color(0xFF00ACC1),
    int priority = 20,
  })  : fallbackOrigin = fallbackOrigin ?? Vector2(180, 420),
        fallbackIsoStep = fallbackIsoStep ?? Vector2(88, -44),
        super(
          size: Vector2(48, 66),
          anchor: Anchor.bottomCenter,
          priority: priority,
        );

  @override
  void onMount() {
    super.onMount();
    _subscription = opponentStream?.listen(applySnapshot);
  }

  @override
  void onRemove() {
    _subscription?.cancel();
    _subscription = null;
    super.onRemove();
  }

  void applySnapshot(MultiplayerPlayer? player) {
    _latestPlayer = player;
    if (player == null) return;

    final nextPos = _resolvePlatformPosition(player.platformIndex);
    if (!_hasInitializedPosition) {
      _hasInitializedPosition = true;
      _currentPlatformIndex = player.platformIndex;
      _startPos = nextPos.clone();
      _targetPos = nextPos.clone();
      position.setFrom(nextPos);
      _jumpElapsed = jumpDuration;
      return;
    }

    if (player.platformIndex != _currentPlatformIndex) {
      _currentPlatformIndex = player.platformIndex;
      _startPos = position.clone();
      _targetPos = nextPos.clone();
      _jumpElapsed = 0.0;
    }
  }

  Vector2 _resolvePlatformPosition(int platformIndex) {
    if (platformPositionResolver != null) {
      return platformPositionResolver!(platformIndex);
    }
    return Vector2(
      fallbackOrigin.x + (fallbackIsoStep.x * platformIndex),
      fallbackOrigin.y + (fallbackIsoStep.y * platformIndex),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_latestPlayer == null) return;

    _bobClock += dt;

    if (_jumpElapsed < jumpDuration) {
      _jumpElapsed = math.min(_jumpElapsed + dt, jumpDuration);
      final t = (_jumpElapsed / jumpDuration).clamp(0.0, 1.0);
      final easedT = 1 - math.pow(1 - t, 3).toDouble();
      final x = _startPos.x + (_targetPos.x - _startPos.x) * easedT;
      final baseY = _startPos.y + (_targetPos.y - _startPos.y) * easedT;
      final arcOffset = 4 * jumpArcHeight * t * (1 - t);
      position.setValues(x, baseY - arcOffset);
    } else {
      final bob = math.sin(_bobClock * 3.8) * 3.0;
      position.setValues(_targetPos.x, _targetPos.y + bob);
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final player = _latestPlayer;
    if (player == null) return;

    final isRespawning = player.isRespawning;
    final hasFinished = player.hasFinished;
    final isOffline = !player.connected;
    final isJumping = _jumpElapsed < jumpDuration;

    final baseColor = isOffline
        ? const Color(0xFF78909C)
        : (isRespawning
            ? const Color(0xFFFF7043)
            : (hasFinished ? const Color(0xFF43A047) : ghostColor));

    final pulse = 0.55 + 0.22 * math.sin(_bobClock * 5.5);
    final alpha = isOffline ? 0.34 : (isRespawning ? pulse : 0.72);
    final outlineAlpha = (alpha + 0.18).clamp(0.0, 1.0);

    final centerX = size.x / 2;
    final bottomY = size.y;

    // 1. Soft radial platform aura & shadow
    final auraPaint = Paint()
      ..color = baseColor.withValues(alpha: alpha * 0.42)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(centerX, bottomY - 3),
        width: isJumping ? 24 : 34,
        height: isJumping ? 8 : 12,
      ),
      auraPaint,
    );

    // 2. Respawn expanding pulse ring
    if (isRespawning && !isOffline) {
      final ringWave = (_bobClock * 1.4) % 1.0;
      final ringRadius = 14 + (ringWave * 14);
      final ringOpacity = (1.0 - ringWave) * 0.85;
      final ringPaint = Paint()
        ..color = const Color(0xFFFF7043).withValues(alpha: ringOpacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(centerX, bottomY - 4),
          width: ringRadius * 2.2,
          height: ringRadius * 0.92,
        ),
        ringPaint,
      );
    }

    // 3. Pawn silhouette with jump squash/stretch & forward hop tilt
    canvas.save();
    canvas.translate(centerX, bottomY - 4);
    if (isJumping) {
      final jumpT = (_jumpElapsed / jumpDuration).clamp(0.0, 1.0);
      final stretch = 1.0 + 0.14 * math.sin(jumpT * math.pi);
      final tiltDir = _targetPos.x >= _startPos.x ? 1.0 : -1.0;
      canvas.rotate(tiltDir * 0.12 * math.sin(jumpT * math.pi));
      canvas.scale(1.0 / math.sqrt(stretch), stretch);
    }
    canvas.translate(-centerX, -(bottomY - 4));

    final bodyPaint = Paint()..color = baseColor.withValues(alpha: alpha);
    final innerGlowPaint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: alpha * 0.26);
    final outlinePaint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: outlineAlpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;

    final bodyPath = Path()
      ..moveTo(centerX - 14, bottomY - 6)
      ..quadraticBezierTo(centerX - 11.5, bottomY - 35, centerX, bottomY - 40)
      ..quadraticBezierTo(centerX + 11.5, bottomY - 35, centerX + 14, bottomY - 6)
      ..close();

    canvas.drawPath(bodyPath, bodyPaint);
    canvas.drawPath(bodyPath, innerGlowPaint);
    canvas.drawPath(bodyPath, outlinePaint);

    // Collar ring between body & head
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(centerX, bottomY - 38),
          width: 16,
          height: 4.5,
        ),
        const Radius.circular(3),
      ),
      outlinePaint,
    );

    // Ghost head
    final headCenter = Offset(centerX, bottomY - 48);
    canvas.drawCircle(headCenter, 11.0, bodyPaint);
    canvas.drawCircle(headCenter, 11.0, innerGlowPaint);
    canvas.drawCircle(headCenter, 11.0, outlinePaint);

    // Subtle translucent visor/eyes facing isometric forward-right
    final eyePaint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: outlineAlpha);
    canvas.drawCircle(Offset(centerX + 2.5, bottomY - 49), 1.6, eyePaint);
    canvas.drawCircle(Offset(centerX + 6.5, bottomY - 48), 1.6, eyePaint);

    canvas.restore();

    // 4. Floating name & status pill above the ghost
    final badgeText = isOffline
        ? '${player.displayName} \u00B7 Offline'
        : (isRespawning
            ? '${player.displayName} \u00B7 Respawning'
            : (hasFinished
                ? '${player.displayName} \u2605'
                : player.displayName));

    final textPainter = TextPainter(
      text: TextSpan(
        text: badgeText,
        style: const TextStyle(
          color: Color(0xFFFFFFFF),
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 145);

    final pillWidth = textPainter.width + 14;
    final pillHeight = textPainter.height + 6;
    const pillCenterY = -6.0;
    final pillRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(centerX, pillCenterY),
        width: pillWidth,
        height: pillHeight,
      ),
      const Radius.circular(9),
    );

    canvas.drawRRect(
      pillRect,
      Paint()..color = const Color(0xFF10141F).withValues(alpha: 0.82),
    );
    canvas.drawRRect(
      pillRect,
      Paint()
        ..color = baseColor.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    textPainter.paint(
      canvas,
      Offset(
        centerX - textPainter.width / 2,
        pillCenterY - textPainter.height / 2,
      ),
    );
  }
}
