import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'components/charge_indicator.dart';
import 'components/platform_component.dart';
import 'components/player_component.dart';
import 'physics/isometric_math.dart';

enum GamePhase {
  readyToJump,
  charging,
  jumping,
  falling,
  respawning,
  answeringQuiz,
  finished,
}

enum GameLocale { en, zh }

/// Centralized copy so the entire engine UI can switch between EN and ZH cleanly.
class GameStrings {
  final GameLocale locale;
  const GameStrings(this.locale);

  bool get _zh => locale == GameLocale.zh;

  String get holdHint => _zh ? '按住蓄力 · 松手起跳' : 'Hold to charge · Release to jump';
  String get muteTooltip => _zh ? '静音' : 'Mute';
  String get unmuteTooltip => _zh ? '取消静音' : 'Unmute';
  String get fellTitle => _zh ? '踩空掉落了' : 'Missed the platform';
  String fellSubtitle(int sec) =>
      _zh ? '+$sec 秒罚时 · 正在返回上一平台重答' : '+${sec}s penalty · Returning to previous platform';
  String penaltyToast(int sec) => _zh ? '+$sec秒 罚时' : '+${sec}s Penalty';
  String perfectToast(int streak) => streak > 1 ? 'PERFECT ×$streak' : 'PERFECT!';
}

enum _LandingOutcome {
  nextPlatform,
  currentPlatform,
  gapFall,
}

class _FadingAudio {
  final AudioPlayer player;
  final double startVolume;
  double remainingSec;

  _FadingAudio({
    required this.player,
    required this.startVolume,
    required this.remainingSec,
  });
}

/// Telemetry & end-of-run summary data for analytics and result screen.
class GameRunStats {
  int gameplayTimeMs = 0;
  int penaltyTimeMs = 0;
  int fallCount = 0;
  int perfectCount = 0;
  int currentPerfectStreak = 0;
  int maxPerfectStreak = 0;
  final Map<int, int> fallsPerPlatform = {};
  final List<int> chargeDurationsMs = [];

  int get starRating {
    if (fallCount == 0 && perfectCount >= 2) return 3;
    if (fallCount <= 1) return 2;
    return 1;
  }
}

class JumpLearnGame extends FlameGame with TapCallbacks, DragCallbacks {
  static const String hudOverlayId = 'GameHud';
  static const String quizOverlayId = 'QuizOverlay';
  static const String respawnOverlayId = 'RespawnBanner';

  /// Remembers the user's mute preference when restarting or re-entering the game.
  static bool persistedMuted = false;

  final int totalPlatforms;
  final void Function(int platformIndex, bool isPenaltyReanswer) onTriggerQuiz;
  final void Function(int platformIndex) onProgressChanged;
  final void Function(int gameplayTimeMs) onCourseCompleted;

  /// Pauses stopwatch while answering quizzes; falls add a predictable fixed penalty.
  final bool pauseTimerDuringQuiz;

  /// Fixed time penalty added per fall (default 3000ms = +3s).
  final int fallPenaltyMs;

  /// Switchable UI language (default English).
  final GameLocale locale;

  JumpLearnGame({
    required this.totalPlatforms,
    required this.onTriggerQuiz,
    required this.onProgressChanged,
    required this.onCourseCompleted,
    this.pauseTimerDuringQuiz = true,
    this.fallPenaltyMs = 3000,
    this.locale = GameLocale.en,
  }) : _isMuted = persistedMuted;

  // Fixed-timestep physics (120Hz) for identical jump distance on 60Hz & 144Hz screens
  static const double _fixedStep = 1.0 / 120.0;

  // Exact match to charge_1200ms.wav (1.2s). Changing this auto-scales playbackRate.
  static const double _chargeAssetBaseSec = 1.2;
  static const double _maxChargeSec = 1.2;
  static const double _chargeFadeOutSec = 0.065; // 65ms smooth fade-out (no click/pop)

  static const double _minJumpDistance = 58.0;
  // ~1.3x farthest platform spacing (~265) so full charge overshoots
  static const double _maxJumpDistance = 350.0;
  static const double _jumpDuration = 0.45;
  static const double _fallDuration = 0.46;
  static const double _respawnDropDuration = 0.44;
  static const double _edgeTolerance = 1.06;

  // Audio asset names & balanced volumes (leaves headroom for future BGM)
  static const String _sfxCharge = 'charge_1200ms.wav';
  static const String _sfxJump = 'jump.wav';
  static const String _sfxLand = 'land.wav';
  static const String _sfxPerfect = 'land_perfect.wav';
  static const String _sfxFail = 'fail.wav';
  static const String _sfxCorrect = 'correct.wav';

  static const double _volCharge = 0.38;
  static const double _volJump = 0.42;
  static const double _volLand = 0.62;
  static const double _volPerfect = 0.68;
  static const double _volFail = 0.58;
  static const double _volCorrect = 0.55;

  final math.Random _random = math.Random();
  final Stopwatch _stopwatch = Stopwatch();
  final Set<String> _availableAudioFiles = {};
  final Map<String, AudioPool> _sfxPools = {};
  final List<_FadingAudio> _fadingChargePlayers = [];
  final GameRunStats stats = GameRunStats();

  final ValueNotifier<int> elapsedMsNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> progressNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> perfectCountNotifier = ValueNotifier<int>(0);
  final ValueNotifier<GamePhase> phaseNotifier =
      ValueNotifier<GamePhase>(GamePhase.readyToJump);

  final List<PlatformComponent> _platforms = [];
  late PlayerComponent _player;
  late ChargeIndicator _chargeIndicator;
  late JumpTrajectoryPreview _trajectoryPreview;

  bool _isMuted;
  bool _audioInitializedOnGesture = false;
  bool _hasStartedTimer = false;
  int _chargePlayToken = 0;
  AudioPlayer? _activeChargePlayer;

  int currentPlatformIndex = 0;

  // Fixed timestep accumulator
  double _physicsAccumulator = 0.0;

  // Charge state: one press = at most one jump; 100% triggers instant auto-jump
  double _chargeElapsedSec = 0.0;
  bool _pressConsumed = false;
  bool _isDragging = false;
  bool _pendingTapCancel = false;
  double _tapCancelGraceSec = 0.0;

  // Parabolic flight state
  double _jumpElapsed = 0.0;
  double _jumpStartWx = 0.0;
  double _jumpStartWy = 0.0;
  double _jumpTargetWx = 0.0;
  double _jumpTargetWy = 0.0;
  double _jumpPeakHeight = 115.0;
  double _jumpSpinSign = 1.0;

  // Fall & respawn state
  double _fallElapsed = 0.0;
  double _respawnElapsed = 0.0;
  double _fallStartWx = 0.0;
  double _fallStartWy = 0.0;
  double _cameraFallDip = 0.0;

  // Smooth camera target
  Vector2 _cameraTarget = Vector2.zero();

  bool get isMuted => _isMuted;
  set isMuted(bool value) {
    _isMuted = value;
    persistedMuted = value;
    if (value) {
      _stopAllChargeAudioImmediately();
    }
  }

  GameStrings get _strings => GameStrings(locale);

  GamePhase get phase => phaseNotifier.value;
  set _phase(GamePhase value) => phaseNotifier.value = value;

  /// True normalized charge [0.0..1.0], shared directly by overhead bar & jump physics.
  double get charge01 => (_chargeElapsedSec / _maxChargeSec).clamp(0.0, 1.0);

  /// Total gameplay time including fixed fall penalties (starts on first press).
  int get totalGameplayTimeMs =>
      _stopwatch.elapsedMilliseconds + stats.penaltyTimeMs;

  PlatformComponent get _currentPlatform =>
      _platforms.firstWhere((p) => p.index == currentPlatformIndex);

  PlatformComponent? get _nextPlatform {
    for (final p in _platforms) {
      if (p.index == currentPlatformIndex + 1) return p;
    }
    return null;
  }

  @override
  Color backgroundColor() => const Color(0xFFF2F3F7);

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    await _scanAudioManifest();
    camera.viewfinder.anchor = Anchor.center;
    _applyResponsiveZoom();

    final PlatformComponent startPlatform = _createPlatform(
      index: 0,
      wx: 0.0,
      wy: 0.0,
    );
    _platforms.add(startPlatform);
    world.add(startPlatform);

    // Spawn 2 platforms ahead so current + next + peek of 3rd are visible on screen
    _ensureUpcomingPlatforms();
    _syncTargetPlatformGlow();

    _player = PlayerComponent()..syncTransform();
    _chargeIndicator = ChargeIndicator();
    _trajectoryPreview = JumpTrajectoryPreview();

    world.add(_trajectoryPreview);
    world.add(_player);
    world.add(_chargeIndicator);

    _updateCameraTarget(snapImmediately: true);
    // Note: timer intentionally stays at 00:00.0 until the player's first press.
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (isLoaded) {
      _applyResponsiveZoom();
      _updateCameraTarget();
    }
  }

  @override
  void lifecycleStateChange(AppLifecycleState state) {
    super.lifecycleStateChange(state);
    if (state != AppLifecycleState.resumed) {
      _cancelCharge();
    }
  }

  @override
  void onRemove() {
    _stopwatch.stop();
    _stopAllChargeAudioImmediately();
    for (final AudioPool pool in _sfxPools.values) {
      pool.dispose();
    }
    _sfxPools.clear();
    elapsedMsNotifier.dispose();
    progressNotifier.dispose();
    perfectCountNotifier.dispose();
    phaseNotifier.dispose();
    super.onRemove();
  }

  void _applyResponsiveZoom() {
    final double w = size.x > 0 ? size.x : 800.0;
    final double h = size.y > 0 ? size.y : 640.0;
    // Frame enlarged platforms at ~15-22% width while keeping top HUD completely clear
    final double zoomByWidth = w / 860.0;
    final double zoomByHeight = h / 580.0;
    camera.viewfinder.zoom = math.min(zoomByWidth, zoomByHeight).clamp(0.46, 1.02);
  }

  // =========================================================
  // Audio Engine (User-Gesture Init, Preload, Pooling & Fade-Out)
  // =========================================================

  Future<void> _scanAudioManifest() async {
    try {
      final AssetManifest manifest =
          await AssetManifest.loadFromAssetBundle(rootBundle);
      for (final String asset in manifest.listAssets()) {
        if (asset.startsWith('assets/audio/')) {
          _availableAudioFiles.add(asset.substring('assets/audio/'.length));
        }
      }
      // Preload raw bytes into cache without touching Web Audio playback
      final List<String> toPreload = [
        _sfxCharge,
        _sfxJump,
        _sfxLand,
        _sfxPerfect,
        _sfxFail,
        _sfxCorrect,
      ].where(_availableAudioFiles.contains).toList();
      if (toPreload.isNotEmpty) {
        await FlameAudio.audioCache.loadAll(toPreload);
      }
    } catch (_) {
      // Safe silent fallback when audio files are not bundled yet.
    }
  }

  /// Lazily creates multi-instance AudioPools on the first user gesture
  /// to satisfy browser autoplay rules and support rapid overlapping playback.
  Future<void> _initAudioOnFirstGesture() async {
    if (_audioInitializedOnGesture) return;
    _audioInitializedOnGesture = true;

    const List<String> pooledFiles = [
      _sfxJump,
      _sfxLand,
      _sfxPerfect,
      _sfxFail,
      _sfxCorrect,
    ];

    for (final String file in pooledFiles) {
      if (!_availableAudioFiles.contains(file)) continue;
      try {
        _sfxPools[file] = await FlameAudio.createPool(
          file,
          minPlayers: 1,
          maxPlayers: 4,
        );
      } catch (_) {
        // Ignore pool creation errors on restricted devices.
      }
    }
  }

  void _startChargeSound() {
    if (_isMuted || !_availableAudioFiles.contains(_sfxCharge)) return;
    _fadeOutActiveChargeSound();

    final int token = ++_chargePlayToken;
    final double rate = (_chargeAssetBaseSec / _maxChargeSec).clamp(0.5, 2.0);

    FlameAudio.play(_sfxCharge, volume: _volCharge).then((player) async {
      if (token != _chargePlayToken || _isMuted || phase != GamePhase.charging) {
        try {
          await player.stop();
          await player.dispose();
        } catch (_) {}
        return;
      }
      _activeChargePlayer = player;
      if ((rate - 1.0).abs() > 0.01) {
        try {
          await player.setPlaybackRate(rate);
        } catch (_) {}
      }
    }).catchError((_) {});
  }

  /// Smooth 65ms fade-out when charge stops (prevents hard-cut click/pop).
  void _fadeOutActiveChargeSound() {
    _chargePlayToken++;
    final AudioPlayer? active = _activeChargePlayer;
    _activeChargePlayer = null;
    if (active == null) return;

    _fadingChargePlayers.add(
      _FadingAudio(
        player: active,
        startVolume: _volCharge,
        remainingSec: _chargeFadeOutSec,
      ),
    );
  }

  void _stepAudioFades(double dt) {
    if (_fadingChargePlayers.isEmpty) return;

    for (int i = _fadingChargePlayers.length - 1; i >= 0; i--) {
      final _FadingAudio item = _fadingChargePlayers[i];
      item.remainingSec -= dt;
      if (item.remainingSec <= 0.0 || _isMuted) {
        _fadingChargePlayers.removeAt(i);
        item.player.setVolume(0.0).catchError((_) {});
        item.player.stop().then((_) => item.player.dispose()).catchError((_) {});
      } else {
        final double vol =
            item.startVolume * (item.remainingSec / _chargeFadeOutSec).clamp(0.0, 1.0);
        item.player.setVolume(vol).catchError((_) {});
      }
    }
  }

  void _stopAllChargeAudioImmediately() {
    _chargePlayToken++;
    final AudioPlayer? active = _activeChargePlayer;
    _activeChargePlayer = null;
    if (active != null) {
      active.stop().then((_) => active.dispose()).catchError((_) {});
    }
    for (final _FadingAudio item in _fadingChargePlayers) {
      item.player.stop().then((_) => item.player.dispose()).catchError((_) {});
    }
    _fadingChargePlayers.clear();
  }

  void _playPooledSfx(String fileName, {required double volume}) {
    if (_isMuted || !_availableAudioFiles.contains(fileName)) return;

    final AudioPool? pool = _sfxPools[fileName];
    if (pool != null) {
      pool.start(volume: volume).catchError((_) => () {});
      return;
    }

    // Fallback if pool is still initializing on the very first press
    FlameAudio.play(fileName, volume: volume).catchError((_) => AudioPlayer());
  }

  // =========================================================
  // Input Handling (Strict State Guard + Single Jump Per Press)
  // =========================================================

  void _beginCharge() {
    if (phase != GamePhase.readyToJump || _pressConsumed) return;

    // Initialize audio pools & start stopwatch on the player's very first press
    _initAudioOnFirstGesture();
    if (!_hasStartedTimer) {
      _hasStartedTimer = true;
      _stopwatch.start();
    }

    _phase = GamePhase.charging;
    _chargeElapsedSec = 0.0;
    _pendingTapCancel = false;
    _chargeIndicator.visible = true;
    _chargeIndicator.charge01 = 0.0;
    _trajectoryPreview.visible = true;

    _startChargeSound();
    _updateChargingVisuals();
  }

  void _cancelCharge() {
    _fadeOutActiveChargeSound();
    _chargeElapsedSec = 0.0;
    _isDragging = false;
    _pendingTapCancel = false;
    _pressConsumed = false;
    _chargeIndicator.visible = false;
    _chargeIndicator.charge01 = 0.0;
    _trajectoryPreview.visible = false;
    if (phase == GamePhase.charging) {
      _player.resetPose();
      _phase = GamePhase.readyToJump;
    }
  }

  @override
  void onTapDown(TapDownEvent event) {
    super.onTapDown(event);
    _pressConsumed = false;
    _beginCharge();
  }

  @override
  void onTapUp(TapUpEvent event) {
    super.onTapUp(event);
    _pendingTapCancel = false;
    final bool wasConsumed = _pressConsumed;
    _pressConsumed = false;
    if (!wasConsumed && phase == GamePhase.charging) {
      _releaseJump();
    }
  }

  @override
  void onTapCancel(TapCancelEvent event) {
    super.onTapCancel(event);
    if (phase == GamePhase.charging && !_isDragging && !_pressConsumed) {
      _pendingTapCancel = true;
      _tapCancelGraceSec = 0.0;
    }
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    _isDragging = true;
    _pendingTapCancel = false;
    if (phase == GamePhase.readyToJump && !_pressConsumed) {
      _beginCharge();
    }
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    _isDragging = false;
    _pendingTapCancel = false;
    final bool wasConsumed = _pressConsumed;
    _pressConsumed = false;
    if (!wasConsumed && phase == GamePhase.charging) {
      _releaseJump();
    }
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    super.onDragCancel(event);
    _cancelCharge();
  }

  /// Invoked by QuizOverlayDialog once the student answers (or reaches max attempts).
  void resumeAfterCorrectAnswer() {
    _playPooledSfx(_sfxCorrect, volume: _volCorrect);
    _hideOverlay(quizOverlayId);
    _chargeElapsedSec = 0.0;
    _pressConsumed = false;
    _chargeIndicator.visible = false;
    _chargeIndicator.charge01 = 0.0;
    if (phase == GamePhase.answeringQuiz) {
      if (pauseTimerDuringQuiz && _hasStartedTimer) {
        _stopwatch.start();
      }
      _phase = GamePhase.readyToJump;
    }
  }

  // =========================================================
  // Fixed-Timestep Main Loop
  // =========================================================

  @override
  void update(double dt) {
    super.update(dt);

    final double safeDt = dt.clamp(0.0, 0.05);
    _stepAudioFades(safeDt);

    if (phase != GamePhase.finished) {
      elapsedMsNotifier.value = totalGameplayTimeMs;
    }

    if (_pendingTapCancel && !_isDragging) {
      _tapCancelGraceSec += safeDt;
      if (_tapCancelGraceSec > 0.08) {
        _cancelCharge();
      }
    }

    _physicsAccumulator += safeDt;
    while (_physicsAccumulator >= _fixedStep) {
      _stepPhysics(_fixedStep);
      _physicsAccumulator -= _fixedStep;
    }

    // Frame-rate-independent smooth camera follow
    _updateCameraTarget();
    final double smoothFactor = 1.0 - math.exp(-6.5 * safeDt);
    final Vector2 camPos = camera.viewfinder.position;
    camera.moveTo(
      Vector2(
        camPos.x + (_cameraTarget.x - camPos.x) * smoothFactor,
        camPos.y + (_cameraTarget.y - camPos.y) * smoothFactor,
      ),
    );
  }

  void _stepPhysics(double stepDt) {
    switch (phase) {
      case GamePhase.charging:
        _stepCharging(stepDt);
      case GamePhase.jumping:
        _stepJumping(stepDt);
      case GamePhase.falling:
        _stepFalling(stepDt);
      case GamePhase.respawning:
        _stepRespawning(stepDt);
      case GamePhase.readyToJump:
      case GamePhase.answeringQuiz:
      case GamePhase.finished:
        break;
    }
  }

  Vector2 _aimDirection() {
    final PlatformComponent? next = _nextPlatform;
    if (next == null) return Vector2(1.0, 0.0);
    final Vector2 delta = Vector2(next.wx - _player.wx, next.wy - _player.wy);
    if (delta.length2 < 1e-4) return Vector2(1.0, 0.0);
    return delta.normalized();
  }

  void _stepCharging(double stepDt) {
    _chargeElapsedSec += stepDt;

    // P0 Rule: Auto-jump on the exact frame charge hits 100%, zero pause.
    if (_chargeElapsedSec >= _maxChargeSec) {
      _chargeElapsedSec = _maxChargeSec;
      _pressConsumed = true; // Release afterwards will not trigger a second jump
      _releaseJump();
      return;
    }

    _updateChargingVisuals();
  }

  void _updateChargingVisuals() {
    final double ratio = charge01;
    _player.applyChargeSquash(ratio);
    _chargeIndicator.visible = true;
    _chargeIndicator.charge01 = ratio;
    _chargeIndicator.position = _player.groundScreenPos;

    final double distance = IsometricMath.chargeDistance(
      charge01: ratio,
      minDistance: _minJumpDistance,
      maxDistance: _maxJumpDistance,
    );
    final Vector2 dir = _aimDirection();
    final double predWx = _player.wx + dir.x * distance;
    final double predWy = _player.wy + dir.y * distance;

    // Exact same hit-test as actual landing -> 100% consistent visual preview
    final (_LandingOutcome outcome, bool isPerfect) =
        _classifyLandingPoint(predWx, predWy);

    _trajectoryPreview
      ..visible = true
      ..showArc = currentPlatformIndex < 2
      ..isSafeLanding = outcome != _LandingOutcome.gapFall
      ..isPerfectLanding = outcome == _LandingOutcome.nextPlatform && isPerfect
      ..startWx = _player.wx
      ..startWy = _player.wy
      ..targetWx = predWx
      ..targetWy = predWy
      ..peakHeight = 100.0 + ratio * 65.0;
  }

  void _releaseJump() {
    final double ratio = charge01;
    stats.chargeDurationsMs.add((_chargeElapsedSec * 1000).round());

    // Fade out charge sound (65ms) and play jump sound on the exact same frame
    _fadeOutActiveChargeSound();
    _playPooledSfx(_sfxJump, volume: _volJump);

    _chargeElapsedSec = 0.0;
    _pendingTapCancel = false;
    _chargeIndicator.visible = false;
    _chargeIndicator.charge01 = 0.0;

    final double distance = IsometricMath.chargeDistance(
      charge01: ratio,
      minDistance: _minJumpDistance,
      maxDistance: _maxJumpDistance,
    );
    final Vector2 dir = _aimDirection();

    _jumpStartWx = _player.wx;
    _jumpStartWy = _player.wy;
    _jumpTargetWx = _jumpStartWx + dir.x * distance;
    _jumpTargetWy = _jumpStartWy + dir.y * distance;
    _jumpPeakHeight = 100.0 + ratio * 65.0;
    _jumpSpinSign = (dir.x - dir.y) >= 0 ? 1.0 : -1.0;
    _jumpElapsed = 0.0;

    _trajectoryPreview.visible = false;
    _player.resetPose();
    _phase = GamePhase.jumping;
  }

  void _stepJumping(double stepDt) {
    _jumpElapsed += stepDt;
    final double t = (_jumpElapsed / _jumpDuration).clamp(0.0, 1.0);

    _player.applyJumpPose(
      startWx: _jumpStartWx,
      startWy: _jumpStartWy,
      targetWx: _jumpTargetWx,
      targetWy: _jumpTargetWy,
      peakHeight: _jumpPeakHeight,
      t: t,
      spinSign: _jumpSpinSign,
    );

    // Evaluate landing ONLY on the exact frame the character reaches ground height
    if (t >= 1.0) {
      _player.wz = 0.0;
      _player.airRotation = 0.0;
      _player.airScale = 1.0;
      _player.syncTransform();
      _evaluateLanding();
    }
  }

  // =========================================================
  // Single-Source Landing Classification & Fall/Respawn Flow
  // =========================================================

  (_LandingOutcome outcome, bool isPerfect) _classifyLandingPoint(
    double px,
    double py,
  ) {
    final PlatformComponent? next = _nextPlatform;
    if (next != null &&
        next.containsGroundPoint(px, py, tolerance: _edgeTolerance)) {
      return (_LandingOutcome.nextPlatform, next.isNearCenter(px, py));
    }

    if (_currentPlatform.containsGroundPoint(
      px,
      py,
      tolerance: _edgeTolerance,
    )) {
      return (_LandingOutcome.currentPlatform, false);
    }

    return (_LandingOutcome.gapFall, false);
  }

  void _evaluateLanding() {
    final (_LandingOutcome outcome, bool isPerfect) =
        _classifyLandingPoint(_player.wx, _player.wy);

    switch (outcome) {
      case _LandingOutcome.nextPlatform:
        final PlatformComponent next = _nextPlatform!;
        final Vector2 settled = next.clampInsideSafeRim(_player.wx, _player.wy);
        _player.wx = settled.x;
        _player.wy = settled.y;
        _player.syncTransform();
        _player.triggerLandRebound();
        next.triggerLandBounce();

        world.add(
          LandingBurstEffect(
            screenPosition: _player.groundScreenPos,
            isPerfect: isPerfect,
          ),
        );

        // Perfect landing replaces normal land sound (no stacking) + haptic pulse
        if (isPerfect) {
          stats.perfectCount++;
          stats.currentPerfectStreak++;
          if (stats.currentPerfectStreak > stats.maxPerfectStreak) {
            stats.maxPerfectStreak = stats.currentPerfectStreak;
          }
          perfectCountNotifier.value = stats.perfectCount;
          _playPooledSfx(_sfxPerfect, volume: _volPerfect);
          HapticFeedback.mediumImpact();
          world.add(
            FloatingFeedbackText(
              startPosition: _player.groundScreenPos + Vector2(0, -76),
              text: _strings.perfectToast(stats.currentPerfectStreak),
              color: const Color(0xFFFFA000),
            ),
          );
        } else {
          stats.currentPerfectStreak = 0;
          _playPooledSfx(_sfxLand, volume: _volLand);
          HapticFeedback.lightImpact();
        }

        currentPlatformIndex = next.index;
        progressNotifier.value = currentPlatformIndex;
        onProgressChanged(currentPlatformIndex);

        if (currentPlatformIndex >= totalPlatforms) {
          _stopwatch.stop();
          final int finalMs = totalGameplayTimeMs;
          stats.gameplayTimeMs = finalMs;
          elapsedMsNotifier.value = finalMs;
          _phase = GamePhase.finished;
          _syncTargetPlatformGlow();
          onCourseCompleted(finalMs);
          return;
        }

        _ensureUpcomingPlatforms();
        _pruneOldPlatforms();
        _syncTargetPlatformGlow();

        _enterQuizPhase(isPenaltyReanswer: false);

      case _LandingOutcome.currentPlatform:
        stats.currentPerfectStreak = 0;
        final Vector2 settled =
            _currentPlatform.clampInsideSafeRim(_player.wx, _player.wy);
        _player.wx = settled.x;
        _player.wy = settled.y;
        _player.syncTransform();
        _player.triggerLandRebound();
        _currentPlatform.triggerLandBounce();
        _playPooledSfx(_sfxLand, volume: _volLand * 0.85);
        HapticFeedback.lightImpact();
        _phase = GamePhase.readyToJump;

      case _LandingOutcome.gapFall:
        _startFalling();
    }
  }

  void _enterQuizPhase({required bool isPenaltyReanswer}) {
    _fadeOutActiveChargeSound();
    _chargeElapsedSec = 0.0;
    _pressConsumed = false;
    _isDragging = false;
    _pendingTapCancel = false;
    _chargeIndicator.visible = false;
    _chargeIndicator.charge01 = 0.0;
    _trajectoryPreview.visible = false;

    if (pauseTimerDuringQuiz) {
      _stopwatch.stop();
    }
    _phase = GamePhase.answeringQuiz;
    _showOverlay(quizOverlayId);
    onTriggerQuiz(currentPlatformIndex, isPenaltyReanswer);
  }

  void _startFalling() {
    stats.fallCount++;
    stats.currentPerfectStreak = 0;
    stats.fallsPerPlatform[currentPlatformIndex] =
        (stats.fallsPerPlatform[currentPlatformIndex] ?? 0) + 1;

    _fadeOutActiveChargeSound();
    _chargeElapsedSec = 0.0;
    _pressConsumed = false;
    _isDragging = false;
    _pendingTapCancel = false;
    _chargeIndicator.visible = false;
    _chargeIndicator.charge01 = 0.0;
    _trajectoryPreview.visible = false;

    _phase = GamePhase.falling;
    _fallElapsed = 0.0;
    _fallStartWx = _player.wx;
    _fallStartWy = _player.wy;
    _cameraFallDip = 0.0;

    // Play fail sound + heavy haptic immediately when character begins falling
    _playPooledSfx(_sfxFail, volume: _volFail);
    HapticFeedback.heavyImpact();
  }

  void _stepFalling(double stepDt) {
    _fallElapsed += stepDt;
    final double t = (_fallElapsed / _fallDuration).clamp(0.0, 1.0);
    _player.applyFallPose(
      startWx: _fallStartWx,
      startWy: _fallStartWy,
      t: t,
    );
    _cameraFallDip = 34.0 * t;

    if (t >= 1.0) {
      _beginRespawnDrop();
    }
  }

  void _beginRespawnDrop() {
    stats.penaltyTimeMs += fallPenaltyMs;
    elapsedMsNotifier.value = totalGameplayTimeMs;

    _cameraFallDip = 0.0;
    _respawnElapsed = 0.0;
    _phase = GamePhase.respawning;

    // Snap camera immediately back to previous platform (no slow float-back)
    _updateCameraTarget(snapImmediately: true);
    _showOverlay(respawnOverlayId);

    world.add(
      FloatingFeedbackText(
        startPosition:
            IsometricMath.worldToScreen(_currentPlatform.wx, _currentPlatform.wy) +
                Vector2(0, -78),
        text: _strings.penaltyToast(fallPenaltyMs ~/ 1000),
        color: const Color(0xFFE91E63),
      ),
    );
  }

  void _stepRespawning(double stepDt) {
    _respawnElapsed += stepDt;
    final double t = (_respawnElapsed / _respawnDropDuration).clamp(0.0, 1.0);
    final PlatformComponent prev = _currentPlatform;

    _player.applyRespawnPose(
      targetWx: prev.wx,
      targetWy: prev.wy,
      t: t,
    );

    if (t >= 1.0) {
      _player.wx = prev.wx;
      _player.wy = prev.wy;
      _player.wz = 0.0;
      _player.syncTransform();
      _player.triggerLandRebound();
      prev.triggerLandBounce();
      _playPooledSfx(_sfxLand, volume: _volLand * 0.85);
      HapticFeedback.lightImpact();

      _hideOverlay(respawnOverlayId);
      _enterQuizPhase(isPenaltyReanswer: true);
    }
  }

  // =========================================================
  // Enlarged Platforms, Difficulty Curve & Multi-Platform Ahead
  // =========================================================

  void _ensureUpcomingPlatforms() {
    // Keep up to 2 upcoming platforms spawned so player sees current + next + peek of 3rd
    while (_platforms.last.index < totalPlatforms &&
        _platforms.last.index < currentPlatformIndex + 2) {
      _spawnNextPlatform();
    }
  }

  void _syncTargetPlatformGlow() {
    for (final PlatformComponent p in _platforms) {
      p.isTarget = p.index == currentPlatformIndex + 1 &&
          phase != GamePhase.finished;
    }
  }

  void _spawnNextPlatform() {
    final PlatformComponent last = _platforms.last;
    final int nextIndex = last.index + 1;
    final bool isFinish = nextIndex >= totalPlatforms;

    final double nextHalfSize = _platformHalfSizeForIndex(nextIndex, isFinish);
    final double avgWidth = last.halfSize + nextHalfSize;

    // Gentle ramp: 1.32x-1.55x on tutorial jumps -> 1.50x-1.88x mid -> 1.60x-1.98x late
    final double multiplier;
    if (nextIndex <= 2) {
      multiplier = 1.32 + _random.nextDouble() * 0.23;
    } else if (nextIndex <= 4) {
      multiplier = 1.50 + _random.nextDouble() * 0.36;
    } else {
      multiplier = 1.60 + _random.nextDouble() * 0.38;
    }

    final double spacing = (avgWidth * multiplier).clamp(170.0, 268.0);
    final bool goUpRight = _random.nextBool();
    final double nextWx = goUpRight ? last.wx + spacing : last.wx;
    final double nextWy = goUpRight ? last.wy : last.wy + spacing;

    final PlatformComponent platform = _createPlatform(
      index: nextIndex,
      wx: nextWx,
      wy: nextWy,
      halfSizeOverride: nextHalfSize,
      isFinish: isFinish,
    );
    _platforms.add(platform);
    world.add(platform);
  }

  double _platformHalfSizeForIndex(int index, bool isFinish) {
    if (index == 0) return 70.0; // Generous start block
    if (isFinish) return 68.0; // Fair finish target
    if (index <= 2) return 64.0; // ~4x player width for confident start
    if (index <= 4) return 58.0 + _random.nextDouble() * 6.0;
    // Occasional slightly smaller challenge block, never < 2.5x player width
    return _random.nextDouble() < 0.35 ? 48.0 : 56.0;
  }

  PlatformComponent _createPlatform({
    required int index,
    required double wx,
    required double wy,
    double? halfSizeOverride,
    bool isFinish = false,
  }) {
    return PlatformComponent(
      index: index,
      wx: wx,
      wy: wy,
      halfSize: halfSizeOverride ?? _platformHalfSizeForIndex(index, isFinish),
      isFinish: isFinish,
    );
  }

  void _pruneOldPlatforms() {
    final List<PlatformComponent> toRemove =
        _platforms.where((p) => p.index < currentPlatformIndex - 3).toList();
    for (final p in toRemove) {
      p.removeFromParent();
      _platforms.remove(p);
    }
  }

  void _updateCameraTarget({bool snapImmediately = false}) {
    final PlatformComponent current = _currentPlatform;
    final PlatformComponent? next = _nextPlatform;

    final Vector2 currentPos = IsometricMath.worldToScreen(current.wx, current.wy);
    // Keep current platform in the lower third and next platform clearly below top HUD
    final double verticalLead =
        (size.y > 0 ? size.y * 0.05 : 32.0) / camera.viewfinder.zoom;

    if (next != null) {
      final Vector2 nextPos = IsometricMath.worldToScreen(next.wx, next.wy);
      final Vector2 midpoint = (currentPos + nextPos) / 2.0;
      _cameraTarget = Vector2(
        midpoint.x,
        midpoint.y - verticalLead + _cameraFallDip,
      );
    } else {
      _cameraTarget = Vector2(
        currentPos.x,
        currentPos.y - verticalLead + _cameraFallDip,
      );
    }

    if (snapImmediately) {
      camera.moveTo(_cameraTarget.clone());
    }
  }

  void _showOverlay(String name) {
    if (!overlays.isActive(name)) {
      overlays.add(name);
    }
  }

  void _hideOverlay(String name) {
    if (overlays.isActive(name)) {
      overlays.remove(name);
    }
  }
}