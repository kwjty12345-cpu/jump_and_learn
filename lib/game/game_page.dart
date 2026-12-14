import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/models/app_models.dart';
import '../core/providers/game_session_provider.dart';
import '../core/router/app_router.dart';
import '../features/quiz/presentation/quiz_overlay_dialog.dart';
import '../features/quiz/providers/quiz_provider.dart';
import 'jump_learn_game.dart';
import 'overlays/game_hud_overlay.dart';
import 'overlays/respawn_banner.dart';

class GamePage extends ConsumerStatefulWidget {
  final String topicId;
  final String difficulty;
  final String? roomCode;
  final void Function(int gameplayTimeMs) onGameCompleted;

  const GamePage({
    super.key,
    required this.topicId,
    required this.difficulty,
    this.roomCode,
    required this.onGameCompleted,
  });

  @override
  ConsumerState<GamePage> createState() => _GamePageState();
}

class _GamePageState extends ConsumerState<GamePage> {
  final math.Random _random = math.Random();

  JumpLearnGame? _game;
  int _gameInstanceKey = 0;

  List<QuestionModel> _questionPool = [];
  bool _poolInitialized = false;
  int _questionCursor = 0;

  List<QuestionModel> _activeQuizQuestions = const [];
  bool _isPenaltyQuiz = false;
  int _quizDialogKey = 0;
  bool _hasCompletedCourse = false;

  int _totalPlatformsForDifficulty(String difficulty) {
    return switch (difficulty.toLowerCase()) {
      'easy' => 8,
      'hard' => 12,
      _ => 10,
    };
  }

  int? get _roomSeed {
    final code = widget.roomCode;
    if (code == null || code.isEmpty) return null;
    return code.hashCode & 0x7FFFFFFF;
  }

  JumpLearnGame _buildGame() {
    return JumpLearnGame(
      totalPlatforms: _totalPlatformsForDifficulty(widget.difficulty),
      seed: _roomSeed,
      onTriggerQuiz: _handleTriggerQuiz,
      onProgressChanged: _handleProgressChanged,
      onCourseCompleted: _handleCourseCompleted,
    );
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
    // Multiplayer progress sync hook (if roomCode is active)
  }

  void _handleCourseCompleted(int gameplayTimeMs) {
    if (!mounted || _hasCompletedCourse) return;
    _hasCompletedCourse = true;
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      widget.onGameCompleted(gameplayTimeMs);
    });
  }

  void _restartFromBeginning() {
    if (!mounted) return;
    setState(() {
      _activeQuizQuestions = const [];
      _isPenaltyQuiz = false;
      _quizDialogKey++;
      _gameInstanceKey++;
      _game = _buildGame();
    });
  }

  Future<void> _confirmQuitToLobby() async {
    final shouldQuit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave Match?'),
        content: const Text(
          'Your current run progress will not be saved to the leaderboard.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Playing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Exit to Lobby'),
          ),
        ],
      ),
    );

    if (shouldQuit == true && mounted) {
      ref.read(gameSessionProvider.notifier).reset();
      context.go(AppRoutes.lobby);
    }
  }

  @override
  Widget build(BuildContext context) {
    final questionsAsync = ref.watch(
      randomizedQuestionsProvider((
        topicId: widget.topicId,
        difficulty: widget.difficulty,
      )),
    );

    return Scaffold(
      body: questionsAsync.when(
        loading: () => const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('Loading course & quiz questions...'),
            ],
          ),
        ),
        error: (error, _) {
          _game ??= _buildGame();
          return _buildGameStack(_game!);
        },
        data: (questions) {
          if (!_poolInitialized) {
            _poolInitialized = true;
            _questionPool = List<QuestionModel>.from(questions);
          }
          _game ??= _buildGame();
          return _buildGameStack(_game!);
        },
      ),
    );
  }

  Widget _buildGameStack(JumpLearnGame game) {
    return Stack(
      children: [
        GameWidget<JumpLearnGame>(
          key: ValueKey('jump_learn_game_$_gameInstanceKey'),
          game: game,
          initialActiveOverlays: const [JumpLearnGame.hudOverlayId],
          overlayBuilderMap: {
            JumpLearnGame.hudOverlayId: (context, g) => GameHudOverlay(game: g),
            JumpLearnGame.respawnOverlayId: (context, g) =>
                const RespawnBanner(),
            JumpLearnGame.quizOverlayId: (context, g) {
              if (_activeQuizQuestions.isEmpty) {
                return const SizedBox.shrink();
              }
              return QuizOverlayDialog(
                key: ValueKey(_quizDialogKey),
                questions: _activeQuizQuestions,
                isPenaltyReanswer: _isPenaltyQuiz,
                onAnswerSubmitted: (isCorrect) {
                  ref
                      .read(gameSessionProvider.notifier)
                      .recordAnswer(isCorrect: isCorrect);
                },
                onQuizCompleted: () {
                  g.resumeAfterCorrectAnswer();
                },
                onReviveFailed: _restartFromBeginning,
                onKnockbackPenalty: (steps) {
                  g.stepBackPlatforms(steps);
                },
              );
            },
          },
        ),
        Positioned(
          left: 12,
          bottom: 16,
          child: SafeArea(
            child: Material(
              color: Colors.white.withValues(alpha: 0.88),
              shape: const CircleBorder(),
              elevation: 2,
              child: IconButton(
                tooltip: 'Exit to Lobby',
                icon: const Icon(Icons.exit_to_app_rounded, size: 20),
                onPressed: _confirmQuitToLobby,
              ),
            ),
          ),
        ),
      ],
    );
  }
}