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

class GameStrings {
  final GameLocale locale;
  const GameStrings(this.locale);

  bool get _zh => locale == GameLocale.zh;
  String get holdHint =>
      _zh ? '按住蓄力 · 松手起跳' : 'Hold to charge · Release to jump';
  String get muteTooltip => _zh ? '静音' : 'Mute';
  String get unmuteTooltip => _zh ? '取消静音' : 'Unmute';
  String get fellTitle => _zh ? '踩空掉落了' : 'Missed the platform';
  String fellSubtitle(int sec) => _zh
      ? '+$sec 秒罚时 · 正在返回上一平台重答'
      : '+${sec}s penalty · Returning to previous platform';
  String penaltyToast(int sec) => _zh ? '+$sec秒 罚时' : '+${sec}s Penalty';
  String perfectToast(int streak) => streak > 1 ? 'PERFECT ×$streak' : 'PERFECT!';
  String endlessQuestionLabel(int q) => _zh ? '第 $q 题' : 'Q $q';
}

enum _LandingOutcome { nextPlatform, currentPlatform, gapFall }

enum _SpacingTier { near, medium, far }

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

class GameRunStats {
  final int seed;
  final int threeStarMaxSeconds;
  GameRunStats({required this.seed, required this.threeStarMaxSeconds});

  int actualTimeMs = 0;
  int penaltyTimeMs = 0;
  int gameplayTimeMs = 0;
  int fallCount = 0;
  int perfectCount = 0;
  int currentPerfectStreak = 0;
  int maxPerfectStreak = 0;
  final Map<int, int> fallsPerPlatform = {};
  final List<int> chargeDurationsMs = [];

  int get starRating {
    final double sec = gameplayTimeMs / 1000.0;
    if (fallCount == 0 && sec <= threeStarMaxSeconds) return 3;
    if (fallCount <= 2 && sec <= threeStarMaxSeconds * 1.65) return 2;
    return 1;
  }
}

class JumpLearnGame extends FlameGame with TapCallbacks, DragCallbacks {
  static const String hudOverlayId = 'GameHud';
  static const String quizOverlayId = 'QuizOverlay';
  static const String respawnOverlayId = 'RespawnBanner';

  static bool persistedMuted = false;
  static bool hasCompletedOnboardingHint = false;

  final int totalPlatforms;
  final bool isEndless;
  final int seed;
  final void Function(int platformIndex, bool isPenaltyReanswer) onTriggerQuiz;
  final void Function(int platformIndex) onProgressChanged;
  final void Function(int gameplayTimeMs) onCourseCompleted;
  final bool pauseTimerDuringQuiz;
  final int fallPenaltyMs;
  final bool showTrajectoryAfterTutorial;
  final GameLocale locale;

  JumpLearnGame({
    required this.totalPlatforms,
    required this.onTriggerQuiz,
    required this.onProgressChanged,
    required this.onCourseCompleted,
    int? seed,
    this.isEndless = false,
    this.pauseTimerDuringQuiz = true,
    this.fallPenaltyMs = 3000,
    this.showTrajectoryAfterTutorial = false,
    this.locale = GameLocale.en,
    int? threeStarTargetSeconds,
  })  : seed = seed ?? (DateTime.now().microsecondsSinceEpoch & 0x7FFFFFFF),
        _isMuted = persistedMuted,
        stats = GameRunStats(
          seed: seed ?? (DateTime.now().microsecondsSinceEpoch & 0x7FFFFFFF),
          threeStarMaxSeconds:
              threeStarTargetSeconds ?? math.max(18, totalPlatforms * 7),
        );

  // 120Hz fixed timestep -> identical jump distance on 60Hz & 144Hz monitors
  static const double _fixedStep = 1.0 / 120.0;
  static const double _chargeAssetBaseSec = 1.2;
  static const double _maxChargeSec = 1.2;
  static const double _chargeFadeOutSec = 0.065; // 65ms smooth fade-out

  // Max spacing = 328 vs max jump = 410 -> exact 20% safety margin
  static const double _minJumpDistance = 58.0;
  static const double _maxJumpDistance = 410.0;
  static const double _jumpDuration = 0.45;
  static const double _fallDuration = 0.45;
  static const double _fallBufferPause = 0.40; // Clear fall perception before popup
  static const double _respawnDropDuration = 0.44;
  static const double _edgeTolerance = 1.06;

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

  late final math.Random _random = math.Random(seed);
  final Stopwatch _stopwatch = Stopwatch();
  final Set<String> _availableAudioFiles = {};
  final Map<String, AudioPool> _sfxPools = {};
  final List<_FadingAudio> _fadingChargePlayers = [];
  final GameRunStats stats;

  final ValueNotifier<int> elapsedMsNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> progressNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> perfectCountNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> penaltyToastEventNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> penaltyFlashCountNotifier = ValueNotifier<int>(0);
  final ValueNotifier<GamePhase> phaseNotifier =
      ValueNotifier<GamePhase>(GamePhase.readyToJump);

  final List<PlatformComponent> _platforms = [];
  final List<_SpacingTier> _recentTiers = [];
  final List<bool> _recentUpRight = [];
  late PlayerComponent _player;
  late ChargeIndicator _chargeIndicator;
  late JumpTrajectoryPreview _trajectoryPreview;

  bool _isMuted;
  bool _audioInitialized = false;
  bool _hasStartedTimer = false;
  bool _pausedByLifecycle = false;
  int _chargePlayToken = 0;
  AudioPlayer? _activeChargePlayer;

  int currentPlatformIndex = 0;
  int lastPenaltyDeltaMs = 3000;
  int _consecutiveFalls = 0;

  double _physicsAccumulator = 0.0;
  double _chargeElapsedSec = 0.0;
  bool _pressConsumed = false;
  bool _isDragging = false;
  bool _pendingTapCancel = false;
  double _tapCancelGraceSec = 0.0;

  double _jumpElapsed = 0.0;
  double _jumpStartWx = 0.0;
  double _jumpStartWy = 0.0;
  double _jumpTargetWx = 0.0;
  double _jumpTargetWy = 0.0;
  double _jumpPeakHeight = 115.0;
  double _jumpSpinSign = 1.0;

  double _fallElapsed = 0.0;
  double _respawnElapsed = 0.0;
  double _fallStartWx = 0.0;
  double _fallStartWy = 0.0;
  double _cameraFallDip = 0.0;

  Vector2 _cameraTarget = Vector2.zero();
  double _targetZoom = 0.85;

  bool get isMuted => _isMuted;
  set isMuted(bool value) {
    _isMuted = value;
    persistedMuted = value;
    if (value) _stopAllChargeAudioImmediately();
  }

  GameStrings get _strings => GameStrings(locale);
  GamePhase get phase => phaseNotifier.value;
  set _phase(GamePhase value) => phaseNotifier.value = value;
  double get charge01 => (_chargeElapsedSec / _maxChargeSec).clamp(0.0, 1.0);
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
  Color backgroundColor() => const Color(0xFF0B0D12);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    await _scanAudioManifest();
    camera.viewfinder.anchor = Anchor.center;
    camera.backdrop.add(_DarkParallaxBackdrop());

    final PlatformComponent start = _createPlatform(index: 0, wx: 0.0, wy: 0.0);
    _platforms.add(start);
    world.add(start);

    _ensureUpcomingPlatforms();
    _syncTargetPlatformGlow();

    _player = PlayerComponent()..syncTransform();
    _chargeIndicator = ChargeIndicator();
    _trajectoryPreview = JumpTrajectoryPreview();
    world.addAll([_trajectoryPreview, _player, _chargeIndicator]);

    _updateCameraTarget(snapImmediately: true);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (isLoaded) _updateCameraTarget();
  }

  @override
  void lifecycleStateChange(AppLifecycleState state) {
    super.lifecycleStateChange(state);
    if (state != AppLifecycleState.resumed) {
      _cancelCharge();
      if (_stopwatch.isRunning) {
        _stopwatch.stop();
        _pausedByLifecycle = true;
      }
    } else if (_pausedByLifecycle) {
      _pausedByLifecycle = false;
      if (_hasStartedTimer &&
          phase != GamePhase.answeringQuiz &&
          phase != GamePhase.finished) {
        _stopwatch.start();
      }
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
    penaltyToastEventNotifier.dispose();
    penaltyFlashCountNotifier.dispose();
    phaseNotifier.dispose();
    super.onRemove();
  }

  /// Adds a fixed penalty (used on fall respawn or optional wrong-answer penalty)
  /// and triggers the floating red "+Xs" toast next to the stopwatch.
  void addTimePenalty(int penaltyMs) {
    if (penaltyMs <= 0) return;
    lastPenaltyDeltaMs = penaltyMs;
    stats.penaltyTimeMs += penaltyMs;
    elapsedMsNotifier.value = totalGameplayTimeMs;
    penaltyToastEventNotifier.value++;
    penaltyFlashCountNotifier.value++;
  }

  // ==================== Audio Engine ====================

  Future<void> _scanAudioManifest() async {
    try {
      final AssetManifest manifest =
          await AssetManifest.loadFromAssetBundle(rootBundle);
      for (final String asset in manifest.listAssets()) {
        if (asset.startsWith('assets/audio/')) {
          _availableAudioFiles.add(asset.substring('assets/audio/'.length));
        }
      }
      final List<String> toPreload = [
        _sfxCharge, _sfxJump, _sfxLand, _sfxPerfect, _sfxFail, _sfxCorrect,
      ].where(_availableAudioFiles.contains).toList();
      if (toPreload.isNotEmpty) {
        await FlameAudio.audioCache.loadAll(toPreload);
      }
    } catch (_) {}
  }

  Future<void> _initAudioOnFirstGesture() async {
    if (_audioInitialized) return;
    _audioInitialized = true;
    for (final String f in [_sfxJump, _sfxLand, _sfxPerfect, _sfxFail, _sfxCorrect]) {
      if (!_availableAudioFiles.contains(f)) continue;
      try {
        _sfxPools[f] = await FlameAudio.createPool(f, minPlayers: 1, maxPlayers: 4);
      } catch (_) {}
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

  void _playPooledSfx(String file, {required double volume}) {
    if (_isMuted || !_availableAudioFiles.contains(file)) return;
    final AudioPool? pool = _sfxPools[file];
    if (pool != null) {
      pool.start(volume: volume).then<void>((_) {}, onError: (_) {});
      return;
    }
    FlameAudio.play(file, volume: volume).catchError((_) => AudioPlayer());
  }

  void _playPerfectSfxWithComboPitch(int streak) {
    if (_isMuted || !_availableAudioFiles.contains(_sfxPerfect)) return;
    if (streak <= 1) {
      _playPooledSfx(_sfxPerfect, volume: _volPerfect);
      return;
    }
    final double pitch = (1.0 + (streak - 1) * 0.08).clamp(1.0, 1.48);
    FlameAudio.play(_sfxPerfect, volume: _volPerfect).then((player) async {
      try {
        await player.setPlaybackRate(pitch);
        player.onPlayerComplete.first.then((_) => player.dispose()).catchError((_) {});
      } catch (_) {}
    }).catchError((_) {});
  }

  // ==================== Input & State Guard ====================

  void _beginCharge() {
    if (phase != GamePhase.readyToJump || _pressConsumed) return;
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
    final bool consumed = _pressConsumed;
    _pressConsumed = false;
    if (!consumed && phase == GamePhase.charging) _releaseJump();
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
    if (phase == GamePhase.readyToJump && !_pressConsumed) _beginCharge();
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    _isDragging = false;
    _pendingTapCancel = false;
    final bool consumed = _pressConsumed;
    _pressConsumed = false;
    if (!consumed && phase == GamePhase.charging) _releaseJump();
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    super.onDragCancel(event);
    _cancelCharge();
  }

  void resumeAfterCorrectAnswer() {
    _playPooledSfx(_sfxCorrect, volume: _volCorrect);
    _hideOverlay(quizOverlayId);
    _chargeElapsedSec = 0.0;
    _pressConsumed = false;
    _chargeIndicator.visible = false;
    _chargeIndicator.charge01 = 0.0;
    if (phase == GamePhase.answeringQuiz) {
      if (pauseTimerDuringQuiz && _hasStartedTimer) _stopwatch.start();
      _phase = GamePhase.readyToJump;
    }
  }

  // ==================== Physics & Camera Loop ====================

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
      if (_tapCancelGraceSec > 0.08) _cancelCharge();
    }

    _physicsAccumulator += safeDt;
    while (_physicsAccumulator >= _fixedStep) {
      _stepPhysics(_fixedStep);
      _physicsAccumulator -= _fixedStep;
    }

    _updateCameraTarget();
    final double panA = 1.0 - math.exp(-6.5 * safeDt);
    final double zoomA = 1.0 - math.exp(-5.0 * safeDt);
    final Vector2 c = camera.viewfinder.position;
    camera.moveTo(Vector2(
      c.x + (_cameraTarget.x - c.x) * panA,
      c.y + (_cameraTarget.y - c.y) * panA,
    ));
    camera.viewfinder.zoom += (_targetZoom - camera.viewfinder.zoom) * zoomA;
  }

  void _stepPhysics(double dt) {
    switch (phase) {
      case GamePhase.charging:
        _chargeElapsedSec += dt;
        if (_chargeElapsedSec >= _maxChargeSec) {
          _chargeElapsedSec = _maxChargeSec;
          _pressConsumed = true;
          _releaseJump();
        } else {
          _updateChargingVisuals();
        }
      case GamePhase.jumping:
        _stepJumping(dt);
      case GamePhase.falling:
        _stepFalling(dt);
      case GamePhase.respawning:
        _stepRespawning(dt);
      case GamePhase.readyToJump:
      case GamePhase.answeringQuiz:
      case GamePhase.finished:
        break;
    }
  }

  Vector2 _aimDirection() {
    final PlatformComponent? next = _nextPlatform;
    if (next == null) return Vector2(1.0, 0.0);
    final Vector2 d = Vector2(next.wx - _player.wx, next.wy - _player.wy);
    return d.length2 < 1e-4 ? Vector2(1.0, 0.0) : d.normalized();
  }

  void _updateChargingVisuals() {
    final double ratio = charge01;
    _player.applyChargeSquash(ratio);
    _chargeIndicator
      ..visible = true
      ..charge01 = ratio
      ..position = _player.groundScreenPos;

    final double dist = IsometricMath.chargeDistance(
      charge01: ratio,
      minDistance: _minJumpDistance,
      maxDistance: _maxJumpDistance,
    );
    final Vector2 dir = _aimDirection();
    final double px = _player.wx + dir.x * dist;
    final double py = _player.wy + dir.y * dist;
    final (_LandingOutcome out, bool perf) = _classifyLandingPoint(px, py);

    _trajectoryPreview
      ..visible = true
      ..showArc = currentPlatformIndex < 2 || showTrajectoryAfterTutorial
      ..isSafeLanding = out != _LandingOutcome.gapFall
      ..isPerfectLanding = out == _LandingOutcome.nextPlatform && perf
      ..startWx = _player.wx
      ..startWy = _player.wy
      ..targetWx = px
      ..targetWy = py
      ..peakHeight = 100.0 + ratio * 75.0;
  }

  void _releaseJump() {
    final double ratio = charge01;
    stats.chargeDurationsMs.add((_chargeElapsedSec * 1000).round());
    _fadeOutActiveChargeSound();
    _playPooledSfx(_sfxJump, volume: _volJump);

    _chargeElapsedSec = 0.0;
    _pendingTapCancel = false;
    _chargeIndicator
      ..visible = false
      ..charge01 = 0.0;

    final double dist = IsometricMath.chargeDistance(
      charge01: ratio,
      minDistance: _minJumpDistance,
      maxDistance: _maxJumpDistance,
    );
    final Vector2 dir = _aimDirection();
    _jumpStartWx = _player.wx;
    _jumpStartWy = _player.wy;
    _jumpTargetWx = _jumpStartWx + dir.x * dist;
    _jumpTargetWy = _jumpStartWy + dir.y * dist;
    _jumpPeakHeight = 100.0 + ratio * 75.0;
    _jumpSpinSign = (dir.x - dir.y) >= 0 ? 1.0 : -1.0;
    _jumpElapsed = 0.0;

    _trajectoryPreview.visible = false;
    _player.resetPose();
    _phase = GamePhase.jumping;
  }

  void _stepJumping(double dt) {
    _jumpElapsed += dt;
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
    if (t >= 1.0) {
      _player
        ..wz = 0.0
        ..airRotation = 0.0
        ..airScale = 1.0
        ..syncTransform();
      _evaluateLanding();
    }
  }

  // ==================== Landing & Fall/Respawn ====================

  (_LandingOutcome, bool) _classifyLandingPoint(double px, double py) {
    final PlatformComponent? next = _nextPlatform;
    if (next != null && next.containsGroundPoint(px, py, tolerance: _edgeTolerance)) {
      return (_LandingOutcome.nextPlatform, next.isNearCenter(px, py));
    }
    if (_currentPlatform.containsGroundPoint(px, py, tolerance: _edgeTolerance)) {
      return (_LandingOutcome.currentPlatform, false);
    }
    return (_LandingOutcome.gapFall, false);
  }

  void _evaluateLanding() {
    final (_LandingOutcome out, bool isPerfect) =
        _classifyLandingPoint(_player.wx, _player.wy);

    switch (out) {
      case _LandingOutcome.nextPlatform:
        hasCompletedOnboardingHint = true;
        _consecutiveFalls = 0;

        final PlatformComponent next = _nextPlatform!;
        final Vector2 settled = next.clampInsideSafeRim(_player.wx, _player.wy);
        _player
          ..wx = settled.x
          ..wy = settled.y
          ..syncTransform()
          ..triggerLandRebound();
        next.triggerLandBounce();
        world.add(LandingBurstEffect(
          screenPosition: _player.groundScreenPos,
          isPerfect: isPerfect,
        ));

        if (isPerfect) {
          stats.perfectCount++;
          stats.currentPerfectStreak++;
          stats.maxPerfectStreak =
              math.max(stats.maxPerfectStreak, stats.currentPerfectStreak);
          perfectCountNotifier.value = stats.perfectCount;
          _playPerfectSfxWithComboPitch(stats.currentPerfectStreak);
          HapticFeedback.mediumImpact();
          world.add(FloatingFeedbackText(
            startPosition: _player.groundScreenPos + Vector2(0, -78),
            text: _strings.perfectToast(stats.currentPerfectStreak),
            color: const Color(0xFFFBBF24),
          ));
        } else {
          stats.currentPerfectStreak = 0;
          _playPooledSfx(_sfxLand, volume: _volLand);
          HapticFeedback.lightImpact();
        }

        currentPlatformIndex = next.index;
        progressNotifier.value = currentPlatformIndex;
        onProgressChanged(currentPlatformIndex);

        if (!isEndless && currentPlatformIndex >= totalPlatforms) {
          _stopwatch.stop();
          stats.actualTimeMs = _stopwatch.elapsedMilliseconds;
          stats.gameplayTimeMs = totalGameplayTimeMs;
          elapsedMsNotifier.value = stats.gameplayTimeMs;
          _phase = GamePhase.finished;
          _syncTargetPlatformGlow();
          onCourseCompleted(stats.gameplayTimeMs);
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
        _player
          ..wx = settled.x
          ..wy = settled.y
          ..syncTransform()
          ..triggerLandRebound();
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
    _chargeIndicator
      ..visible = false
      ..charge01 = 0.0;
    _trajectoryPreview.visible = false;

    if (pauseTimerDuringQuiz) _stopwatch.stop();
    _phase = GamePhase.answeringQuiz;
    _showOverlay(quizOverlayId);
    onTriggerQuiz(currentPlatformIndex, isPenaltyReanswer);
  }

  void _startFalling() {
    stats.fallCount++;
    _consecutiveFalls++;
    stats.currentPerfectStreak = 0;
    stats.fallsPerPlatform[currentPlatformIndex] =
        (stats.fallsPerPlatform[currentPlatformIndex] ?? 0) + 1;

    _fadeOutActiveChargeSound();
    _chargeElapsedSec = 0.0;
    _pressConsumed = false;
    _isDragging = false;
    _pendingTapCancel = false;
    _chargeIndicator
      ..visible = false
      ..charge01 = 0.0;
    _trajectoryPreview.visible = false;

    _phase = GamePhase.falling;
    _fallElapsed = 0.0;
    _fallStartWx = _player.wx;
    _fallStartWy = _player.wy;
    _cameraFallDip = 0.0;
    _playPooledSfx(_sfxFail, volume: _volFail);
    HapticFeedback.heavyImpact();
  }

  void _stepFalling(double dt) {
    _fallElapsed += dt;
    if (_fallElapsed <= _fallDuration) {
      final double t = (_fallElapsed / _fallDuration).clamp(0.0, 1.0);
      _player.applyFallPose(startWx: _fallStartWx, startWy: _fallStartWy, t: t);
      _cameraFallDip = 36.0 * t;
      return;
    }
    if (_fallElapsed >= _fallDuration + _fallBufferPause) {
      _beginRespawnDrop();
    }
  }

  void _beginRespawnDrop() {
    addTimePenalty(fallPenaltyMs);
    _cameraFallDip = 0.0;
    _respawnElapsed = 0.0;
    _phase = GamePhase.respawning;
    _updateCameraTarget(snapImmediately: true);
    _showOverlay(respawnOverlayId);

    world.add(FloatingFeedbackText(
      startPosition:
          IsometricMath.worldToScreen(_currentPlatform.wx, _currentPlatform.wy) +
              Vector2(0, -78),
      text: _strings.penaltyToast(fallPenaltyMs ~/ 1000),
      color: const Color(0xFFFF4D6D),
    ));
  }

  void _stepRespawning(double dt) {
    _respawnElapsed += dt;
    final double t = (_respawnElapsed / _respawnDropDuration).clamp(0.0, 1.0);
    final PlatformComponent prev = _currentPlatform;
    _player.applyRespawnPose(targetWx: prev.wx, targetWy: prev.wy, t: t);

    if (t >= 1.0) {
      _player
        ..wx = prev.wx
        ..wy = prev.wy
        ..wz = 0.0
        ..syncTransform()
        ..triggerLandRebound();
      prev.triggerLandBounce();
      _playPooledSfx(_sfxLand, volume: _volLand * 0.85);
      HapticFeedback.lightImpact();
      _hideOverlay(respawnOverlayId);
      _enterQuizPhase(isPenaltyReanswer: true);
    }
  }

  // ==================== Seeded Tiered Spawning & DDA ====================

  void _ensureUpcomingPlatforms() {
    while ((isEndless || _platforms.last.index < totalPlatforms) &&
        _platforms.last.index < currentPlatformIndex + 3) {
      _spawnNextPlatform();
    }
  }

  void _syncTargetPlatformGlow() {
    for (final p in _platforms) {
      p.isTarget = p.index == currentPlatformIndex + 1 && phase != GamePhase.finished;
    }
  }

  _SpacingTier _pickNextSpacingTier(int nextIndex) {
    if (nextIndex == 1) return _SpacingTier.near;
    if (nextIndex == 2) return _SpacingTier.medium;

    // Dynamic difficulty: quietly shorten next gap after 2+ consecutive falls
    if (_consecutiveFalls >= 2) {
      return _random.nextDouble() < 0.65 ? _SpacingTier.near : _SpacingTier.medium;
    }

    final bool forbidFar = _recentTiers.length >= 2 &&
        _recentTiers.last == _SpacingTier.far &&
        _recentTiers[_recentTiers.length - 2] == _SpacingTier.far;
    final _SpacingTier? forbidSame = _recentTiers.length >= 2 &&
            _recentTiers.last == _recentTiers[_recentTiers.length - 2]
        ? _recentTiers.last
        : null;

    for (int i = 0; i < 8; i++) {
      final double r = _random.nextDouble();
      final _SpacingTier cand =
          r < 0.30 ? _SpacingTier.near : (r < 0.76 ? _SpacingTier.medium : _SpacingTier.far);
      if (forbidFar && cand == _SpacingTier.far) continue;
      if (forbidSame != null && cand == forbidSame) continue;
      return cand;
    }
    return _SpacingTier.medium;
  }

  bool _pickNextGoUpRight(int nextIndex) {
    if (nextIndex == 1) return true;
    if (_recentUpRight.length >= 2 &&
        _recentUpRight.last == _recentUpRight[_recentUpRight.length - 2]) {
      return !_recentUpRight.last;
    }
    return _random.nextBool();
  }

  void _spawnNextPlatform() {
    final PlatformComponent last = _platforms.last;
    final int nextIdx = last.index + 1;
    final bool isFinish = !isEndless && nextIdx >= totalPlatforms;
    final double nextHalf = _platformHalfSizeForIndex(nextIdx, isFinish);
    final double sumHalf = last.halfSize + nextHalf;

    final _SpacingTier tier = _pickNextSpacingTier(nextIdx);
    _recentTiers.add(tier);
    if (_recentTiers.length > 4) _recentTiers.removeAt(0);

    // Distinct non-overlapping center-to-center spacing tiers (max 328 vs 410 jump = 20% margin)
    final double gapRatio = switch (tier) {
      _SpacingTier.near => 0.35 + _random.nextDouble() * 0.25,
      _SpacingTier.medium => 0.85 + _random.nextDouble() * 0.35,
      _SpacingTier.far => 1.45 + _random.nextDouble() * 0.40,
    };
    final double spacing = (sumHalf + sumHalf * gapRatio).clamp(sumHalf + 36.0, 328.0);

    final bool goUpRight = _pickNextGoUpRight(nextIdx);
    _recentUpRight.add(goUpRight);
    if (_recentUpRight.length > 4) _recentUpRight.removeAt(0);

    final PlatformComponent p = _createPlatform(
      index: nextIdx,
      wx: goUpRight ? last.wx + spacing : last.wx,
      wy: goUpRight ? last.wy : last.wy + spacing,
      halfSizeOverride: nextHalf,
      isFinish: isFinish,
    );
    _platforms.add(p);
    world.add(p);
  }

  double _platformHalfSizeForIndex(int index, bool isFinish) {
    if (index == 0) return 68.0;
    if (isFinish) return 66.0;
    if (index <= 2) return 62.0;
    return 47.0 + _random.nextDouble() * 14.0; // Always > 2.5x player width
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
    final List<PlatformComponent> old =
        _platforms.where((p) => p.index < currentPlatformIndex - 3).toList();
    for (final p in old) {
      p.removeFromParent();
      _platforms.remove(p);
    }
  }

  void _updateCameraTarget({bool snapImmediately = false}) {
    final PlatformComponent cur = _currentPlatform;
    final PlatformComponent? next = _nextPlatform;
    final double w = size.x > 0 ? size.x : 800.0;
    final double h = size.y > 0 ? size.y : 640.0;
    final Vector2 curPos = IsometricMath.worldToScreen(cur.wx, cur.wy);

    if (next != null) {
      final Vector2 nextPos = IsometricMath.worldToScreen(next.wx, next.wy);
      final double spanX = (nextPos.x - curPos.x).abs();
      final double spanY = (nextPos.y - curPos.y).abs();
      _targetZoom = math
          .min((w * 0.74) / (spanX + 270.0), (h * 0.56) / (spanY + 260.0))
          .clamp(0.45, 0.98);
      final Vector2 mid = (curPos + nextPos) / 2.0;
      _cameraTarget = Vector2(mid.x, mid.y - (h * 0.045) / _targetZoom + _cameraFallDip);
    } else {
      _targetZoom = math.min(w / 860.0, h / 580.0).clamp(0.52, 0.96);
      _cameraTarget =
          Vector2(curPos.x, curPos.y - (h * 0.045) / _targetZoom + _cameraFallDip);
    }

    if (snapImmediately) {
      camera.viewfinder.zoom = _targetZoom;
      camera.moveTo(_cameraTarget.clone());
    }
  }

  void _showOverlay(String name) {
    if (!overlays.isActive(name)) overlays.add(name);
  }

  void _hideOverlay(String name) {
    if (overlays.isActive(name)) overlays.remove(name);
  }
}

class _DarkParallaxBackdrop extends Component with HasGameReference<JumpLearnGame> {
  final List<({double nx, double ny, double r, double d, double a})> _specks = [];

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final math.Random rng = math.Random(42);
    for (int i = 0; i < 24; i++) {
      _specks.add((
        nx: rng.nextDouble(),
        ny: rng.nextDouble(),
        r: 1.0 + rng.nextDouble() * 1.6,
        d: 0.04 + rng.nextDouble() * 0.08,
        a: 0.08 + rng.nextDouble() * 0.14,
      ));
    }
  }

  @override
  void render(Canvas canvas) {
    final double w = game.size.x;
    final double h = game.size.y;
    if (w <= 0 || h <= 0) return;

    final Rect rect = Rect.fromLTWH(0, 0, w, h);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0.0, -0.08),
          radius: 0.85,
          colors: [Color(0xFF171C28), Color(0xFF0E1119), Color(0xFF0B0D12)],
          stops: [0.0, 0.55, 1.0],
        ).createShader(rect),
    );

    final Vector2 cam = game.camera.viewfinder.position;
    for (final s in _specks) {
      final double x = ((s.nx * w - cam.x * s.d) % w + w) % w;
      final double y = ((s.ny * h - cam.y * s.d) % h + h) % h;
      canvas.drawCircle(
        Offset(x, y),
        s.r,
        Paint()..color = const Color(0xFFCBD5E1).withValues(alpha: s.a),
      );
    }
  }
}