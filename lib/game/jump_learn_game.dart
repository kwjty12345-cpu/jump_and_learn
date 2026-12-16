import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'components/charge_indicator.dart';
import 'components/ghost_player_component.dart';
import 'components/platform_component.dart';
import 'components/player_component.dart';
import 'physics/isometric_math.dart';

enum GamePhase {
  readyToJump,
  charging,
  jumping,
  falling,
  respawning,
  retreating,
  answeringQuiz,
  finished,
}

enum GameLocale { en, zh }

class GameStrings {
  final GameLocale locale;
  const GameStrings(this.locale);

  bool get _zh => locale == GameLocale.zh;
  String get holdHint => _zh
      ? '按住任意位置蓄力 · 松手跳向发光平台'
      : 'Hold anywhere to charge · Release to jump';
  String get muteTooltip => _zh ? '关闭音效' : 'Mute audio';
  String get unmuteTooltip => _zh ? '开启音效' : 'Unmute audio';
  String get fellTitle => _zh ? '踩空掉落了' : 'Missed the platform';
  String fellSubtitle(int sec) => _zh
      ? '+$sec 秒罚时 · 正在返回上一平台重答'
      : '+${sec}s penalty · Returning to previous platform';
  String penaltyToast(int sec) => _zh ? '+$sec秒 罚时' : '+${sec}s Penalty';
  String retreatToast(int tiles) => tiles == 1 ? '-1 Tile' : '-$tiles Tiles';
  String freezeToast(int sec) => _zh ? '冰冻 ${sec}s' : 'FROZEN ${sec}s';
  String perfectToast(int streak) => streak > 1 ? 'PERFECT ×$streak' : 'PERFECT!';
  String streakBadge(int streak) =>
      _zh ? '完美连击 ×$streak' : 'PERFECT ×$streak';
  String endlessQuestionLabel(int q) => _zh ? '第 $q 题' : 'Q $q';
}

enum _LandingOutcome { nextPlatform, currentPlatform, gapFall }

enum _SpacingTier { near, medium, far }

class _PlatformRecord {
  final int index;
  final double wx;
  final double wy;
  final double halfSize;
  final bool isFinish;

  const _PlatformRecord({
    required this.index,
    required this.wx,
    required this.wy,
    required this.halfSize,
    required this.isFinish,
  });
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

  static const double _fixedStep = 1.0 / 120.0;
  static const double _chargeAssetBaseSec = 1.2;
  static const double _maxChargeSec = 1.2;
  static const double _chargeFadeOutSec = 0.065;

  static const double _minJumpDistance = 58.0;
  static const double _maxJumpDistance = 410.0;
  static const double _jumpDuration = 0.45;
  static const double _retreatHopDuration = 0.36;
  static const double _fallDuration = 0.45;
  static const double _fallBufferPause = 0.40;
  static const double _respawnDropDuration = 0.44;
  static const double _edgeTolerance = 1.06;

  /// WeChat Jump style lookahead: show at most 2 tiles ahead of the player.
  static const int _maxAheadPlatforms = 2;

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

  // Neo-Arcade palette constants for world feedback
  static const Color _bgCream = Color(0xFFFFF9EC);
  static const Color _primaryOrange = Color(0xFFFF6B2C);
  static const Color _sunYellow = Color(0xFFFFD23F);
  static const Color _tomatoRed = Color(0xFFFF5A47);
  static const Color _skyBlue = Color(0xFF5CC8FF);

  late final math.Random _random = math.Random(seed);
  final Stopwatch _stopwatch = Stopwatch();
  final Set<String> _availableAudioFiles = {};
  final Map<String, AudioPool> _sfxPools = {};
  final List<_FadingAudio> _fadingChargePlayers = [];
  final GameRunStats stats;

  final ValueNotifier<int> elapsedMsNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> progressNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> perfectCountNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> perfectStreakNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> penaltyToastEventNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> penaltyFlashCountNotifier = ValueNotifier<int>(0);
  final ValueNotifier<GamePhase> phaseNotifier =
      ValueNotifier<GamePhase>(GamePhase.readyToJump);

  final List<PlatformComponent> _platforms = [];
  final Map<int, _PlatformRecord> _platformHistory = {};
  final List<_SpacingTier> _recentTiers = [];
  final List<bool> _recentUpRight = [];
  late PlayerComponent _player;
  late ChargeIndicator _chargeIndicator;
  late JumpTrajectoryPreview _trajectoryPreview;
  late _PathGuideComponent _pathGuide;

  // Multiplayer translucent opponent ghost (purely visual, non-colliding)
  GhostPlayerComponent? _opponentGhost;
  bool _hasOpponent = false;
  int _opponentPlatformIndex = 0;
  bool _opponentIsRespawning = false;
  bool _opponentIsConnected = true;
  String _opponentName = 'Opponent';

  bool _isMuted;
  bool _audioInitialized = false;
  bool _hasStartedTimer = false;
  bool _pausedByLifecycle = false;
  bool _isFreezePenaltyActive = false;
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

  // Step-by-step retreat penalty state
  final List<int> _retreatQueue = [];
  int? _retreatFinalIndex;
  int _retreatHopTargetIndex = 0;
  double _retreatElapsed = 0.0;
  double _retreatStartWx = 0.0;
  double _retreatStartWy = 0.0;
  double _retreatTargetWx = 0.0;
  double _retreatTargetWy = 0.0;
  double _retreatSpinSign = -1.0;

  double _fallElapsed = 0.0;
  double _respawnElapsed = 0.0;
  double _fallStartWx = 0.0;
  double _fallStartWy = 0.0;
  double _cameraFallDip = 0.0;

  Vector2 _cameraTarget = Vector2.zero();
  double _targetZoom = 1.32;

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

  PlatformComponent? _findPlatform(int index) {
    for (final p in _platforms) {
      if (p.index == index) return p;
    }
    return null;
  }

  PlatformComponent get _currentPlatform =>
      _findPlatform(currentPlatformIndex) ?? _platforms.first;

  PlatformComponent? get _nextPlatform =>
      _findPlatform(currentPlatformIndex + 1);

  @override
  Color backgroundColor() => _bgCream;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    await _scanAudioManifest();
    camera.viewfinder.anchor = Anchor.center;
    camera.backdrop.add(_PixelArcadeBackdrop());

    _pathGuide = _PathGuideComponent(platforms: _platforms);
    world.add(_pathGuide);

    final PlatformComponent start = _createPlatform(
      index: 0,
      wx: 0.0,
      wy: 0.0,
      entryDelay: 0.0,
    );
    _platforms.add(start);
    world.add(start);

    _ensureUpcomingPlatforms(staggerInitial: true);
    _syncTargetPlatformGlow();

    _player = PlayerComponent()..syncTransform();
    _chargeIndicator = ChargeIndicator();
    _trajectoryPreview = JumpTrajectoryPreview();
    world.addAll([_trajectoryPreview, _player, _chargeIndicator]);

    if (_hasOpponent) {
      _applyOpponentSync(
        platformIndex: _opponentPlatformIndex,
        isRespawning: _opponentIsRespawning,
        isConnected: _opponentIsConnected,
        displayName: _opponentName,
        immediate: true,
      );
    }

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
          (phase != GamePhase.answeringQuiz || _isFreezePenaltyActive) &&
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
    perfectStreakNotifier.dispose();
    penaltyToastEventNotifier.dispose();
    penaltyFlashCountNotifier.dispose();
    phaseNotifier.dispose();
    super.onRemove();
  }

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
    } catch (_) {}
  }

  Future<void> _initAudioOnFirstGesture() async {
    if (_audioInitialized) return;
    _audioInitialized = true;
    for (final String f in [
      _sfxJump,
      _sfxLand,
      _sfxPerfect,
      _sfxFail,
      _sfxCorrect,
    ]) {
      if (!_availableAudioFiles.contains(f)) continue;
      try {
        _sfxPools[f] =
            await FlameAudio.createPool(f, minPlayers: 1, maxPlayers: 4);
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
        item.player
            .stop()
            .then((_) => item.player.dispose())
            .catchError((_) {});
      } else {
        final double vol = item.startVolume *
            (item.remainingSec / _chargeFadeOutSec).clamp(0.0, 1.0);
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
        player.onPlayerComplete.first
            .then((_) => player.dispose())
            .catchError((_) {});
      } catch (_) {}
    }).catchError((_) {});
  }

  // ==================== Input & State Guard ====================

  void _clearInputState() {
    _fadeOutActiveChargeSound();
    _chargeElapsedSec = 0.0;
    _pressConsumed = false;
    _isDragging = false;
    _pendingTapCancel = false;
    _chargeIndicator
      ..visible = false
      ..charge01 = 0.0;
    _trajectoryPreview.visible = false;
  }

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
    _clearInputState();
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
    _isFreezePenaltyActive = false;
    _playPooledSfx(_sfxCorrect, volume: _volCorrect);
    HapticFeedback.lightImpact();
    _player.triggerCelebrate();
    _hideOverlay(quizOverlayId);
    _clearInputState();
    if (phase == GamePhase.answeringQuiz) {
      if (pauseTimerDuringQuiz && _hasStartedTimer && !_stopwatch.isRunning) {
        _stopwatch.start();
      }
      _phase = GamePhase.readyToJump;
    }
  }

  void startFreezePenalty(int seconds) {
    _isFreezePenaltyActive = true;
    stats.currentPerfectStreak = 0;
    perfectStreakNotifier.value = 0;
    _playPooledSfx(_sfxFail, volume: _volFail);
    HapticFeedback.heavyImpact();

    world.add(FloatingFeedbackText(
      startPosition: _player.groundScreenPos + Vector2(0, -86),
      text: _strings.freezeToast(seconds),
      color: _skyBlue,
    ));

    if (_hasStartedTimer && !_stopwatch.isRunning) {
      _stopwatch.start();
    }
  }

  void resumeAfterFreezePenalty() {
    _isFreezePenaltyActive = false;
    _hideOverlay(quizOverlayId);
    _clearInputState();
    if (phase == GamePhase.answeringQuiz) {
      if (_hasStartedTimer && !_stopwatch.isRunning) {
        _stopwatch.start();
      }
      _phase = GamePhase.readyToJump;
    }
  }

  void syncOpponentState({
    required int platformIndex,
    required bool isRespawning,
    bool isConnected = true,
    String? displayName,
  }) {
    final int clampedIndex = isEndless
        ? math.max(0, platformIndex)
        : platformIndex.clamp(0, totalPlatforms);

    _hasOpponent = true;
    _opponentPlatformIndex = clampedIndex;
    _opponentIsRespawning = isRespawning;
    _opponentIsConnected = isConnected;
    if (displayName != null && displayName.trim().isNotEmpty) {
      _opponentName = displayName.trim();
    }

    if (!isLoaded) return;
    _applyOpponentSync(
      platformIndex: clampedIndex,
      isRespawning: isRespawning,
      isConnected: isConnected,
      displayName: _opponentName,
      immediate: _opponentGhost == null,
    );
  }

  void clearOpponentGhost() {
    _hasOpponent = false;
    _opponentGhost?.removeFromParent();
    _opponentGhost = null;
  }

  void _applyOpponentSync({
    required int platformIndex,
    required bool isRespawning,
    required bool isConnected,
    required String displayName,
    required bool immediate,
  }) {
    _ensurePlatformsUpTo(
      math.max(currentPlatformIndex + _maxAheadPlatforms, platformIndex),
    );
    final PlatformComponent targetPlatform =
        _ensurePlatformExists(platformIndex);
    final bool sharePlatform = platformIndex == currentPlatformIndex;

    if (_opponentGhost == null) {
      _opponentGhost = GhostPlayerComponent(displayName: displayName);
      world.add(_opponentGhost!);
    }

    final GhostPlayerComponent ghost = _opponentGhost!;
    ghost
      ..displayName = displayName
      ..isRespawning = isRespawning
      ..isConnected = isConnected;

    if (immediate) {
      ghost.snapTo(
        targetPlatform.wx,
        targetPlatform.wy,
        sharePlatform: sharePlatform,
      );
    } else {
      ghost.hopTo(
        targetPlatform.wx,
        targetPlatform.wy,
        sharePlatform: sharePlatform,
      );
    }

    _syncOpponentDepthAndOffset();
  }

  void _syncOpponentDepthAndOffset() {
    final GhostPlayerComponent? ghost = _opponentGhost;
    if (ghost == null) return;

    final bool sharePlatform = _opponentPlatformIndex == currentPlatformIndex;
    ghost.setSharedPlatformOffset(sharePlatform);

    final PlatformComponent? oppPlatform =
        _findPlatform(_opponentPlatformIndex);
    if (sharePlatform) {
      final int minAbovePlatform =
          oppPlatform != null ? oppPlatform.priority + 1 : 0;
      ghost.priority = math.max(minAbovePlatform, _player.priority - 1);
    } else if (oppPlatform != null) {
      ghost.priority = oppPlatform.priority + (ghost.isHopping ? 2 : 1);
    }
  }

  void applyWrongAnswerRetreat(int steps) {
    _isFreezePenaltyActive = false;
    _hideOverlay(quizOverlayId);
    _clearInputState();

    final int targetIndex = math.max(0, currentPlatformIndex - steps);
    final int actualRetreat = currentPlatformIndex - targetIndex;

    stats.currentPerfectStreak = 0;
    perfectStreakNotifier.value = 0;

    if (actualRetreat <= 0) {
      if (pauseTimerDuringQuiz && _hasStartedTimer && !_stopwatch.isRunning) {
        _stopwatch.start();
      }
      _phase = GamePhase.readyToJump;
      return;
    }

    final int minVisible = math.max(0, targetIndex - 1);
    for (int idx = currentPlatformIndex - 1; idx >= minVisible; idx--) {
      _ensurePlatformExists(idx);
    }

    _retreatQueue.clear();
    for (int idx = currentPlatformIndex - 1; idx >= targetIndex; idx--) {
      _retreatQueue.add(idx);
    }
    _retreatFinalIndex = targetIndex;

    world.add(FloatingFeedbackText(
      startPosition: _player.groundScreenPos + Vector2(0, -86),
      text: _strings.retreatToast(actualRetreat),
      color: _primaryOrange,
    ));

    _playPooledSfx(_sfxFail, volume: _volFail);
    HapticFeedback.mediumImpact();

    if (pauseTimerDuringQuiz && _hasStartedTimer && !_stopwatch.isRunning) {
      _stopwatch.start();
    }

    _beginNextRetreatHop();
  }

  void _beginNextRetreatHop() {
    if (_retreatQueue.isEmpty) {
      _retreatFinalIndex = null;
      _syncTargetPlatformGlow();
      _phase = GamePhase.readyToJump;
      return;
    }

    final int nextTargetIdx = _retreatQueue.removeAt(0);
    final PlatformComponent dest = _ensurePlatformExists(nextTargetIdx);

    _retreatHopTargetIndex = nextTargetIdx;
    _retreatElapsed = 0.0;
    _retreatStartWx = _player.wx;
    _retreatStartWy = _player.wy;
    _retreatTargetWx = dest.wx;
    _retreatTargetWy = dest.wy;

    final double dx = _retreatTargetWx - _retreatStartWx;
    final double dy = _retreatTargetWy - _retreatStartWy;
    _retreatSpinSign = (dx - dy) >= 0 ? 1.0 : -1.0;

    _player.resetPose();
    _phase = GamePhase.retreating;
    _updateCameraTarget();
  }

  void _stepRetreating(double dt) {
    _retreatElapsed += dt;
    final double t = (_retreatElapsed / _retreatHopDuration).clamp(0.0, 1.0);
    _player.applyJumpPose(
      startWx: _retreatStartWx,
      startWy: _retreatStartWy,
      targetWx: _retreatTargetWx,
      targetWy: _retreatTargetWy,
      peakHeight: 78.0,
      t: t,
      spinSign: _retreatSpinSign,
    );

    if (t >= 1.0) {
      final PlatformComponent dest =
          _ensurePlatformExists(_retreatHopTargetIndex);
      _player
        ..wx = dest.wx
        ..wy = dest.wy
        ..wz = 0.0
        ..airRotation = 0.0
        ..airScale = 1.0
        ..syncTransform()
        ..triggerLandRebound();
      dest.triggerLandBounce();

      currentPlatformIndex = dest.index;
      progressNotifier.value = currentPlatformIndex;
      onProgressChanged(currentPlatformIndex);
      _syncTargetPlatformGlow();

      _playPooledSfx(_sfxLand, volume: _volLand * 0.85);
      HapticFeedback.lightImpact();

      if (_retreatQueue.isNotEmpty) {
        _beginNextRetreatHop();
      } else {
        _retreatFinalIndex = null;
        _phase = GamePhase.readyToJump;
      }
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

    if (_opponentGhost != null) {
      _syncOpponentDepthAndOffset();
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
      case GamePhase.retreating:
        _stepRetreating(dt);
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
    if (next != null &&
        next.containsGroundPoint(px, py, tolerance: _edgeTolerance)) {
      return (_LandingOutcome.nextPlatform, next.isNearCenter(px, py));
    }
    if (_currentPlatform.containsGroundPoint(px, py,
        tolerance: _edgeTolerance)) {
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
          perfectStreakNotifier.value = stats.currentPerfectStreak;
          _playPerfectSfxWithComboPitch(stats.currentPerfectStreak);
          HapticFeedback.mediumImpact();
          world.add(FloatingFeedbackText(
            startPosition: _player.groundScreenPos + Vector2(0, -86),
            text: _strings.perfectToast(stats.currentPerfectStreak),
            color: _sunYellow,
          ));
        } else {
          stats.currentPerfectStreak = 0;
          perfectStreakNotifier.value = 0;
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
          world.add(_VictoryConfettiEffect(origin: _player.groundScreenPos));
          onCourseCompleted(stats.gameplayTimeMs);
          return;
        }

        _ensureUpcomingPlatforms();
        _pruneOldPlatforms();
        _syncTargetPlatformGlow();
        _enterQuizPhase(isPenaltyReanswer: false);

      case _LandingOutcome.currentPlatform:
        stats.currentPerfectStreak = 0;
        perfectStreakNotifier.value = 0;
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
    _isFreezePenaltyActive = false;
    _clearInputState();

    if (pauseTimerDuringQuiz) _stopwatch.stop();
    _phase = GamePhase.answeringQuiz;
    _showOverlay(quizOverlayId);
    onTriggerQuiz(currentPlatformIndex, isPenaltyReanswer);
  }

  void _startFalling() {
    stats.fallCount++;
    _consecutiveFalls++;
    stats.currentPerfectStreak = 0;
    perfectStreakNotifier.value = 0;
    stats.fallsPerPlatform[currentPlatformIndex] =
        (stats.fallsPerPlatform[currentPlatformIndex] ?? 0) + 1;

    _clearInputState();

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
              Vector2(0, -86),
      text: _strings.penaltyToast(fallPenaltyMs ~/ 1000),
      color: _tomatoRed,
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

  void _ensureUpcomingPlatforms({bool staggerInitial = false}) {
    final int targetMax = _hasOpponent
        ? math.max(
            currentPlatformIndex + _maxAheadPlatforms,
            _opponentPlatformIndex,
          )
        : currentPlatformIndex + _maxAheadPlatforms;
    _ensurePlatformsUpTo(targetMax, staggerInitial: staggerInitial);
  }

  void _ensurePlatformsUpTo(int targetIndex, {bool staggerInitial = false}) {
    int spawnOrder = 1;
    while ((isEndless || _platforms.last.index < totalPlatforms) &&
        _platforms.last.index < targetIndex) {
      _spawnNextPlatform(entryDelay: staggerInitial ? spawnOrder * 0.08 : 0.0);
      spawnOrder++;
    }
  }

  PlatformComponent _ensurePlatformExists(int index) {
    final existing = _findPlatform(index);
    if (existing != null) return existing;

    final record = _platformHistory[index];
    if (record == null) return _currentPlatform;

    final restored = PlatformComponent(
      index: record.index,
      wx: record.wx,
      wy: record.wy,
      halfSize: record.halfSize,
      isFinish: record.isFinish,
      entryDelay: 0.0,
    );
    _platforms.add(restored);
    _platforms.sort((a, b) => a.index.compareTo(b.index));
    world.add(restored);
    return restored;
  }

  void _syncTargetPlatformGlow() {
    for (final p in _platforms) {
      p.isTarget =
          p.index == currentPlatformIndex + 1 && phase != GamePhase.finished;
      p.isCurrent = p.index == currentPlatformIndex;
      p.isCompleted = p.index < currentPlatformIndex ||
          (phase == GamePhase.finished && p.index <= currentPlatformIndex);
      p.distanceFromPlayer = (p.index - currentPlatformIndex).abs();
    }
    _syncOpponentDepthAndOffset();
  }

  _SpacingTier _pickNextSpacingTier(int nextIndex) {
    if (nextIndex == 1) return _SpacingTier.near;
    if (nextIndex == 2) return _SpacingTier.medium;

    if (_consecutiveFalls >= 2) {
      return _random.nextDouble() < 0.65
          ? _SpacingTier.near
          : _SpacingTier.medium;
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
      final _SpacingTier cand = r < 0.30
          ? _SpacingTier.near
          : (r < 0.76 ? _SpacingTier.medium : _SpacingTier.far);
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

  void _spawnNextPlatform({double entryDelay = 0.0}) {
    final PlatformComponent last = _platforms.last;
    final int nextIdx = last.index + 1;
    final bool isFinish = !isEndless && nextIdx >= totalPlatforms;
    final double nextHalf = _platformHalfSizeForIndex(nextIdx, isFinish);
    final double sumHalf = last.halfSize + nextHalf;

    final _SpacingTier tier = _pickNextSpacingTier(nextIdx);
    _recentTiers.add(tier);
    if (_recentTiers.length > 4) _recentTiers.removeAt(0);

    final double gapRatio = switch (tier) {
      _SpacingTier.near => 0.35 + _random.nextDouble() * 0.25,
      _SpacingTier.medium => 0.85 + _random.nextDouble() * 0.35,
      _SpacingTier.far => 1.45 + _random.nextDouble() * 0.40,
    };
    final double spacing =
        (sumHalf + sumHalf * gapRatio).clamp(sumHalf + 36.0, 328.0);

    final bool goUpRight = _pickNextGoUpRight(nextIdx);
    _recentUpRight.add(goUpRight);
    if (_recentUpRight.length > 4) _recentUpRight.removeAt(0);

    final PlatformComponent p = _createPlatform(
      index: nextIdx,
      wx: goUpRight ? last.wx + spacing : last.wx,
      wy: goUpRight ? last.wy : last.wy + spacing,
      halfSizeOverride: nextHalf,
      isFinish: isFinish,
      entryDelay: entryDelay,
    );
    _platforms.add(p);
    world.add(p);
  }

  double _platformHalfSizeForIndex(int index, bool isFinish) {
    if (index == 0) return 68.0;
    if (isFinish) return 66.0;
    if (index <= 2) return 62.0;
    return 47.0 + _random.nextDouble() * 14.0;
  }

  PlatformComponent _createPlatform({
    required int index,
    required double wx,
    required double wy,
    double? halfSizeOverride,
    bool isFinish = false,
    double entryDelay = 0.0,
  }) {
    final double resolvedHalf =
        halfSizeOverride ?? _platformHalfSizeForIndex(index, isFinish);
    _platformHistory[index] = _PlatformRecord(
      index: index,
      wx: wx,
      wy: wy,
      halfSize: resolvedHalf,
      isFinish: isFinish,
    );
    return PlatformComponent(
      index: index,
      wx: wx,
      wy: wy,
      halfSize: resolvedHalf,
      isFinish: isFinish,
      entryDelay: entryDelay,
    );
  }

  void _pruneOldPlatforms() {
    // Keep only 1 tile behind the player (or opponent) for a clean WeChat Jump frame
    final int minKeep = _hasOpponent
        ? math.min(currentPlatformIndex, _opponentPlatformIndex) - 1
        : currentPlatformIndex - 1;
    final List<PlatformComponent> old =
        _platforms.where((p) => p.index < minKeep).toList();
    for (final p in old) {
      p.removeFromParent();
      _platforms.remove(p);
    }
  }

  void _updateCameraTarget({bool snapImmediately = false}) {
    final PlatformComponent cur =
        (phase == GamePhase.retreating && _retreatFinalIndex != null)
            ? (_findPlatform(_retreatFinalIndex!) ?? _currentPlatform)
            : _currentPlatform;
    final PlatformComponent? next =
        (phase == GamePhase.retreating && _retreatFinalIndex != null)
            ? _findPlatform(_retreatFinalIndex! + 1)
            : _nextPlatform;

    final double w = size.x > 0 ? size.x : 800.0;
    final double h = size.y > 0 ? size.y : 640.0;
    final Vector2 curPos = IsometricMath.worldToScreen(cur.wx, cur.wy);
    final double quizZoomBoost = phase == GamePhase.answeringQuiz ? 1.04 : 1.0;

    // Gentle top shift so the compact HUD clears the next platform's '?' block
    final double topHudSafeShift = math.max(24.0, h * 0.045);

    if (next != null) {
      final Vector2 nextPos = IsometricMath.worldToScreen(next.wx, next.wy);
      final double spanX = (nextPos.x - curPos.x).abs();
      final double spanY = (nextPos.y - curPos.y).abs();
      // WeChat Jump close-up framing: current + next platform fill the stage,
      // showing at most 1–2 upcoming tiles at once.
      final double zoomX = (w * 0.84) / (spanX + 230.0);
      final double zoomY = (h * 0.80) / (spanY + 235.0);
      _targetZoom = (math.min(zoomX, zoomY) * quizZoomBoost).clamp(0.68, 1.56);
      final Vector2 mid = (curPos + nextPos) / 2.0;
      _cameraTarget = Vector2(
        mid.x,
        mid.y - topHudSafeShift / _targetZoom + _cameraFallDip,
      );
    } else {
      _targetZoom =
          (math.min(w / 520.0, h / 420.0) * quizZoomBoost).clamp(0.82, 1.56);
      _cameraTarget = Vector2(
        curPos.x,
        curPos.y - topHudSafeShift / _targetZoom + _cameraFallDip,
      );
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

// ==================== Pixel Path Stepping Stones ====================

class _PathGuideComponent extends Component {
  final List<PlatformComponent> platforms;
  double _time = 0.0;

  _PathGuideComponent({required this.platforms}) : super(priority: -1000000);

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    if (platforms.length < 2) return;
    final Paint fillPaint = Paint()..style = PaintingStyle.fill;
    final Paint strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFF17151F);

    for (int i = 0; i < platforms.length - 1; i++) {
      final PlatformComponent a = platforms[i];
      final PlatformComponent b = platforms[i + 1];
      if (b.index != a.index + 1) continue;

      final Vector2 pa = IsometricMath.worldToScreen(a.wx, a.wy, 0.0);
      final Vector2 pb = IsometricMath.worldToScreen(b.wx, b.wy, 0.0);
      final bool completed = a.isCompleted && (b.isCompleted || b.isCurrent);
      final bool isActiveSegment = a.isCurrent && b.isTarget;

      const int steps = 5;
      for (int s = 1; s < steps; s++) {
        final double frac = s / steps;
        final double x = ui.lerpDouble(pa.x, pb.x, frac)!;
        final double y = ui.lerpDouble(pa.y, pb.y, frac)! + 14.0;
        final double wave =
            isActiveSegment ? (0.5 + 0.5 * math.sin(_time * 4.5 - s * 0.9)) : 0.0;

        if (completed) {
          final Rect r = Rect.fromCenter(center: Offset(x, y), width: 6, height: 6);
          fillPaint.color = const Color(0xFFB8F34B);
          canvas.drawRect(r, fillPaint);
          canvas.drawRect(r, strokePaint);
        } else if (isActiveSegment) {
          final double sz = 6.0 + (wave > 0.55 ? 2.0 : 0.0);
          final Rect r =
              Rect.fromCenter(center: Offset(x, y), width: sz, height: sz);
          fillPaint.color = wave > 0.55
              ? const Color(0xFFFFD23F)
              : const Color(0xFFFF6B2C);
          canvas.drawRect(r, fillPaint);
          canvas.drawRect(r, strokePaint);
        } else {
          final Rect r = Rect.fromCenter(center: Offset(x, y), width: 5, height: 5);
          fillPaint.color = const Color(0xFFE6DCC6);
          canvas.drawRect(r, fillPaint);
        }
      }
    }
  }
}

// ==================== Crisp Pixel Neo-Arcade Backdrop ====================

class _PixelCloud {
  double nx;
  final double ny;
  final double pixelSize;
  final double speed;
  final double parallax;
  _PixelCloud({
    required this.nx,
    required this.ny,
    required this.pixelSize,
    required this.speed,
    required this.parallax,
  });
}

class _PixelSparkle {
  double nx;
  double ny;
  final double size;
  final double speedY;
  final double phase;
  final int colorIndex;
  _PixelSparkle({
    required this.nx,
    required this.ny,
    required this.size,
    required this.speedY,
    required this.phase,
    required this.colorIndex,
  });
}

class _PixelArcadeBackdrop extends Component
    with HasGameReference<JumpLearnGame> {
  final List<_PixelCloud> _clouds = [];
  final List<_PixelSparkle> _sparkles = [];

  double _time = 0.0;

  static const Color _bgTop = Color(0xFFFFF9EC);
  static const Color _bgMid = Color(0xFFFDF3DF);
  static const Color _bgLow = Color(0xFFF7EBD0);
  static const Color _gridLine = Color(0xFFE6DCC6);
  static const Color _cloudFill = Color(0xFFFFFFFF);
  static const Color _cloudShade = Color(0xFFF5EEDD);
  static const Color _cloudEdge = Color(0xFFD9CEB8);

  static const List<Color> _sparklePalette = [
    Color(0xFFFFD23F),
    Color(0xFFFF6B2C),
    Color(0xFF5CC8FF),
    Color(0xFFB8F34B),
  ];

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final math.Random rng = math.Random(108);

    const List<double> cloudBands = [0.13, 0.24, 0.78, 0.88];
    for (int i = 0; i < cloudBands.length; i++) {
      _clouds.add(_PixelCloud(
        nx: (i * 0.28 + rng.nextDouble() * 0.14) % 1.0,
        ny: cloudBands[i],
        pixelSize: i >= 2 ? 7.0 : 5.5,
        speed: i >= 2 ? 0.008 : 0.0045,
        parallax: i >= 2 ? 0.035 : 0.018,
      ));
    }

    for (int i = 0; i < 14; i++) {
      _sparkles.add(_PixelSparkle(
        nx: rng.nextDouble(),
        ny: rng.nextDouble(),
        size: i.isEven ? 4.0 : 6.0,
        speedY: 0.008 + rng.nextDouble() * 0.010,
        phase: rng.nextDouble() * math.pi * 2,
        colorIndex: i % _sparklePalette.length,
      ));
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    final double safeDt = dt.clamp(0.0, 0.05);
    _time += safeDt;

    for (final c in _clouds) {
      c.nx = (c.nx + c.speed * safeDt) % 1.28;
    }
    for (final s in _sparkles) {
      s.ny -= s.speedY * safeDt;
      if (s.ny < -0.04) s.ny = 1.04;
    }
  }

  @override
  void render(Canvas canvas) {
    final double w = game.size.x;
    final double h = game.size.y;
    if (w <= 0 || h <= 0) return;

    // 1. Flat retro stepped warm-cream sky bands (zero gradients)
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h * 0.56), Paint()..color = _bgTop);
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.56, w, h * 0.24),
      Paint()..color = _bgMid,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.80, w, h * 0.20 + 2),
      Paint()..color = _bgLow,
    );

    // 2. Subtle pixel grid markers for crisp arcade depth
    final Vector2 cam = game.camera.viewfinder.position;
    const double cell = 48.0;
    final double offX = ((-cam.x * 0.14) % cell + cell) % cell;
    final double offY = ((-cam.y * 0.14) % cell + cell) % cell;
    final Paint plusPaint = Paint()..color = _gridLine.withValues(alpha: 0.65);

    for (double x = offX; x < w; x += cell) {
      for (double y = offY; y < h; y += cell) {
        canvas.drawRect(Rect.fromLTWH(x - 1, y - 1, 3, 3), plusPaint);
      }
    }

    // 3. Stepped 8-bit pixel clouds
    for (final c in _clouds) {
      final double span = w + 240;
      final double x =
          ((c.nx * w - cam.x * c.parallax) % span + span) % span - 120;
      final double y = c.ny * h - cam.y * c.parallax * 0.10;
      _drawPixelCloud(canvas, x.roundToDouble(), y.roundToDouble(), c.pixelSize);
    }

    // 4. Tiny stepped Neo-Arcade pixel sparkles
    final Paint sparkPaint = Paint();
    for (final s in _sparkles) {
      final double x = ((s.nx * w - cam.x * 0.03) % w + w) % w;
      final double y = s.ny * h;
      final bool bright = math.sin(_time * 2.4 + s.phase) > 0.0;
      sparkPaint.color =
          _sparklePalette[s.colorIndex].withValues(alpha: bright ? 0.55 : 0.22);
      canvas.drawRect(
        Rect.fromLTWH(x.roundToDouble(), y.roundToDouble(), s.size, s.size),
        sparkPaint,
      );
    }
  }

  void _drawPixelCloud(Canvas canvas, double cx, double cy, double p) {
    final Paint edge = Paint()..color = _cloudEdge;
    final Paint fill = Paint()..color = _cloudFill;
    final Paint shade = Paint()..color = _cloudShade;

    // Outer stepped silhouette (+1 pixel border feel)
    canvas.drawRect(Rect.fromLTWH(cx - 5 * p, cy - 2 * p, 10 * p, 3 * p), edge);
    canvas.drawRect(Rect.fromLTWH(cx - 3 * p, cy - 4 * p, 6 * p, 2 * p), edge);
    canvas.drawRect(Rect.fromLTWH(cx - 7 * p, cy - 1 * p, 14 * p, 3 * p), edge);

    // Crisp white pixel body
    canvas.drawRect(
      Rect.fromLTWH(cx - 6.5 * p, cy - 0.5 * p, 13 * p, 2 * p),
      fill,
    );
    canvas.drawRect(
      Rect.fromLTWH(cx - 4.5 * p, cy - 1.5 * p, 9 * p, 2 * p),
      fill,
    );
    canvas.drawRect(
      Rect.fromLTWH(cx - 2.5 * p, cy - 3.5 * p, 5 * p, 2.5 * p),
      fill,
    );

    // Bottom pixel shadow strip
    canvas.drawRect(
      Rect.fromLTWH(cx - 6.5 * p, cy + 0.8 * p, 13 * p, 0.7 * p),
      shade,
    );
  }
}

// ==================== Course Completion Pixel Confetti ====================

class _ConfettiPiece {
  double x;
  double y;
  double vx;
  double vy;
  double rot;
  final double vRot;
  final double size;
  final Color color;
  _ConfettiPiece({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.rot,
    required this.vRot,
    required this.size,
    required this.color,
  });
}

class _VictoryConfettiEffect extends PositionComponent {
  final List<_ConfettiPiece> _pieces = [];
  double _elapsed = 0.0;
  static const double _life = 2.6;

  _VictoryConfettiEffect({required Vector2 origin})
      : super(position: origin.clone(), priority: 100000) {
    final math.Random rng = math.Random();
    const List<Color> palette = [
      Color(0xFFFF6B2C),
      Color(0xFFFFD23F),
      Color(0xFFB8F34B),
      Color(0xFF5CC8FF),
      Color(0xFFFF5A47),
    ];
    for (int i = 0; i < 42; i++) {
      final double angle = -math.pi * 0.1 - rng.nextDouble() * math.pi * 0.8;
      final double speed = 130.0 + rng.nextDouble() * 210.0;
      _pieces.add(_ConfettiPiece(
        x: 0,
        y: -20,
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed - 60,
        rot: rng.nextDouble() * math.pi * 2,
        vRot: (rng.nextDouble() - 0.5) * 10.0,
        size: 6.0 + rng.nextDouble() * 4.0,
        color: palette[i % palette.length],
      ));
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= _life) {
      removeFromParent();
      return;
    }
    for (final p in _pieces) {
      p.vy += 320.0 * dt;
      p.vx *= 0.992;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.rot += p.vRot * dt;
    }
  }

  @override
  void render(Canvas canvas) {
    final double alpha = (1.0 - (_elapsed / _life)).clamp(0.0, 1.0);
    final Paint fill = Paint();
    final Paint stroke = Paint()
      ..color = const Color(0xFF17151F).withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    for (final p in _pieces) {
      fill.color = p.color.withValues(alpha: alpha);
      canvas.save();
      canvas.translate(p.x, p.y);
      canvas.rotate(p.rot);
      final Rect r =
          Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size);
      canvas.drawRect(r, fill);
      canvas.drawRect(r, stroke);
      canvas.restore();
    }
  }
}