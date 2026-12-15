import 'dart:math' as math;
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/app_models.dart';
import '../core/providers/game_session_provider.dart';
import '../features/multiplayer/domain/multiplayer_models.dart';
import '../features/multiplayer/presentation/race_progress_hud.dart';
import '../features/multiplayer/providers/multiplayer_providers.dart';
import '../features/quiz/presentation/quiz_overlay_dialog.dart';
import '../features/quiz/providers/quiz_provider.dart';
import 'jump_learn_game.dart';
import 'overlays/game_hud_overlay.dart';
import 'overlays/respawn_banner.dart';

class GamePage extends ConsumerStatefulWidget {
  final String topicId;
  final String difficulty;
  final String? roomCode;
  final int totalPlatforms;
  final void Function(int gameplayTimeMs) onGameCompleted;

  const GamePage({
    super.key,
    required this.topicId,
    required this.difficulty,
    required this.onGameCompleted,
    this.roomCode,
    this.totalPlatforms = 10,
  });

  @override
  ConsumerState<GamePage> createState() => _GamePageState();
}

class _GamePageState extends ConsumerState<GamePage> {
  final math.Random _random = math.Random();

  JumpLearnGame? _game;
  int _gameInstanceVersion = 0;

  List<QuestionModel> _questionPool = const [];
  int _questionCursor = 0;

  List<QuestionModel> _activeQuizQuestions = const [];
  bool _isPenaltyQuiz = false;
  int _quizDialogKey = 0;
  bool _hasCompletedCourse = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(gameSessionProvider.notifier).markGameStarted();
      }
    });
  }

  @override
  void dispose() {
    _detachPhaseListener(_game);
    super.dispose();
  }

  void _detachPhaseListener(JumpLearnGame? game) {
    game?.phaseNotifier.removeListener(_onGamePhaseChanged);
  }

  /// 根据 6 位 roomCode 生成跨端一致的地图种子，确保双方在同一张赛道上同屏竞赛
  int _seedFromRoomCode(String roomCode) {
    int hash = 17;
    for (final int unit in roomCode.trim().toUpperCase().codeUnits) {
      hash = ((hash * 31) + unit) & 0x7FFFFFFF;
    }
    return hash == 0 ? 1 : hash;
  }

  void _initGameIfNeeded(List<QuestionModel> questions) {
    if (_game != null) return;
    _questionPool = List<QuestionModel>.from(questions);
    _questionCursor = 0;
    _game = _createGameInstance();
    _syncLatestOpponentToGame();
  }

  JumpLearnGame _createGameInstance() {
    final roomCode = widget.roomCode;
    final game = JumpLearnGame(
      totalPlatforms: widget.totalPlatforms,
      seed: roomCode != null ? _seedFromRoomCode(roomCode) : null,
      onTriggerQuiz: _handleTriggerQuiz,
      onProgressChanged: _handleProgressChanged,
      onCourseCompleted: _handleCourseCompleted,
    );
    game.phaseNotifier.addListener(_onGamePhaseChanged);
    return game;
  }

  void _syncOpponentFromRoom(MultiplayerRoom? room) {
    final game = _game;
    if (game == null) return;
    if (room == null) {
      game.clearOpponentGhost();
      return;
    }

    final uid = ref.read(multiplayerIdentityProvider).uid;
    final opponent = room.opponentOf(uid);
    if (opponent == null) {
      game.clearOpponentGhost();
      return;
    }

    game.syncOpponentState(
      platformIndex: opponent.platformIndex,
      isRespawning: opponent.isRespawning,
      isConnected: opponent.connected,
      displayName: opponent.displayName,
    );
  }

  void _syncLatestOpponentToGame() {
    final roomCode = widget.roomCode;
    if (roomCode == null || _game == null) return;
    ref.read(roomStreamProvider(roomCode)).whenData(_syncOpponentFromRoom);
  }

  void _onGamePhaseChanged() {
    final roomCode = widget.roomCode;
    final game = _game;
    if (roomCode == null || game == null) return;

    if (game.phase == GamePhase.respawning) {
      ref.read(multiplayerControllerProvider.notifier).setRespawning(
            roomCode: roomCode,
            isRespawning: true,
          );
    } else if (game.phase == GamePhase.readyToJump) {
      ref.read(multiplayerControllerProvider.notifier).setRespawning(
            roomCode: roomCode,
            isRespawning: false,
          );
    }
  }

  QuestionModel? _drawNextQuestion() {
    if (_questionPool.isEmpty) return null;
    if (_questionCursor >= _questionPool.length) {
      _questionPool.shuffle(_random);
      _questionCursor = 0;
    }
    return _questionPool[_questionCursor++];
  }

  void _handleTriggerQuiz(int platformIndex, bool isPenaltyReanswer) {
    if (!mounted) return;

    if (isPenaltyReanswer) {
      ref.read(gameSessionProvider.notifier).recordFall();
    }

    final nextQuestion = _drawNextQuestion();
    if (nextQuestion == null) {
      // No questions seeded for this topic yet -> avoid soft-locking the player
      _game?.resumeAfterCorrectAnswer();
      return;
    }

    setState(() {
      _activeQuizQuestions = [nextQuestion];
      _isPenaltyQuiz = isPenaltyReanswer;
      _quizDialogKey++;
    });
  }

  void _handleProgressChanged(int platformIndex) {
    final roomCode = widget.roomCode;
    if (roomCode == null) return;

    ref.read(multiplayerControllerProvider.notifier).updateProgress(
          roomCode: roomCode,
          platformIndex: platformIndex,
          isRespawning: false,
        );
  }

  void _handleCourseCompleted(int gameplayTimeMs) {
    if (_hasCompletedCourse || !mounted) return;
    _hasCompletedCourse = true;

    final roomCode = widget.roomCode;
    if (roomCode != null) {
      ref.read(multiplayerControllerProvider.notifier).submitFinishTime(
            roomCode: roomCode,
            finishTimeMs: gameplayTimeMs,
          );
    }

    widget.onGameCompleted(gameplayTimeMs);
  }

  void _restartFromBeginning() {
    final oldGame = _game;
    _detachPhaseListener(oldGame);
    oldGame?.overlays.remove(JumpLearnGame.quizOverlayId);
    oldGame?.overlays.remove(JumpLearnGame.respawnOverlayId);

    final roomCode = widget.roomCode;
    if (roomCode != null) {
      ref.read(multiplayerControllerProvider.notifier).updateProgress(
            roomCode: roomCode,
            platformIndex: 0,
            isRespawning: false,
          );
    }

    setState(() {
      _hasCompletedCourse = false;
      _activeQuizQuestions = const [];
      _isPenaltyQuiz = false;
      _gameInstanceVersion++;
      _game = _createGameInstance();
    });
    _syncLatestOpponentToGame();
  }

  @override
  Widget build(BuildContext context) {
    final roomCode = widget.roomCode;
    if (roomCode != null) {
      ref.listen<AsyncValue<MultiplayerRoom?>>(
        roomStreamProvider(roomCode),
        (_, next) {
          next.whenData(_syncOpponentFromRoom);
        },
      );
    }

    final questionsAsync = ref.watch(
      randomizedQuestionsProvider((
        topicId: widget.topicId,
        difficulty: widget.difficulty,
      )),
    );

    return Scaffold(
      backgroundColor: const Color(0xFF0B0D12),
      body: questionsAsync.when(
        loading: () => const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Color(0xFFF43F8E)),
              SizedBox(height: 16),
              Text(
                'Preparing arena & quiz deck...',
                style: TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  color: Colors.redAccent,
                  size: 48,
                ),
                const SizedBox(height: 12),
                Text(
                  'Failed to load quiz questions:\n$error',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => ref.invalidate(
                    randomizedQuestionsProvider((
                      topicId: widget.topicId,
                      difficulty: widget.difficulty,
                    )),
                  ),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (questions) {
          _initGameIfNeeded(questions);
          final game = _game!;

          return Stack(
            children: [
              GameWidget<JumpLearnGame>(
                key: ValueKey(_gameInstanceVersion),
                game: game,
                initialActiveOverlays: const [JumpLearnGame.hudOverlayId],
                overlayBuilderMap: {
                  JumpLearnGame.hudOverlayId: (_, g) => GameHudOverlay(game: g),
                  JumpLearnGame.respawnOverlayId: (_, g) => RespawnBanner(
                        penaltySeconds: g.fallPenaltyMs ~/ 1000,
                        locale: g.locale,
                      ),
                  JumpLearnGame.quizOverlayId: (_, g) {
                    if (_activeQuizQuestions.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return QuizOverlayDialog(
                      key: ValueKey(_quizDialogKey),
                      questions: _activeQuizQuestions,
                      isPenaltyReanswer: _isPenaltyQuiz,
                      currentPlatformIndex: g.currentPlatformIndex,
                      onAnswerSubmitted: (isCorrect) {
                        ref
                            .read(gameSessionProvider.notifier)
                            .recordAnswer(isCorrect: isCorrect);
                      },
                      onQuizCompleted: () {
                        g.resumeAfterCorrectAnswer();
                      },
                      onRetreatPenalty: (int tiles) {
                        g.applyWrongAnswerRetreat(tiles);
                      },
                      onFreezePenaltyStarted: (int seconds) {
                        g.startFreezePenalty(seconds);
                      },
                      onFreezePenaltyCompleted: () {
                        g.resumeAfterFreezePenalty();
                      },
                      onReviveFailed: _restartFromBeginning,
                    );
                  },
                },
              ),
              if (roomCode != null)
                Positioned(
                  top: 66,
                  left: 16,
                  right: 16,
                  child: SafeArea(
                    child: RaceProgressHud(
                      roomCode: roomCode,
                      totalPlatforms: widget.totalPlatforms,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}