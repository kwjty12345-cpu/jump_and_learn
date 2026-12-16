import 'package:flutter_riverpod/flutter_riverpod.dart';

class GameSession {
  final String discipline;
  final String topicId;
  final String difficulty;
  final bool isMultiplayer;
  final String? roomCode;
  final int warmupTimeMs;
  final int gameplayTimeMs;
  final DateTime? startedAt;
  final int falls;
  final int correctAnswers;
  final int totalAnswers;

  const GameSession({
    this.discipline = 'Computer Science',
    this.topicId = 'cs_01',
    this.difficulty = 'medium',
    this.isMultiplayer = false,
    this.roomCode,
    this.warmupTimeMs = 0,
    this.gameplayTimeMs = 0,
    this.startedAt,
    this.falls = 0,
    this.correctAnswers = 0,
    this.totalAnswers = 0,
  });

  int get totalTimeMs => warmupTimeMs + gameplayTimeMs;
  String get mode => isMultiplayer ? 'multiplayer' : 'solo';
  double get accuracy => totalAnswers == 0 ? 1.0 : correctAnswers / totalAnswers;

  GameSession copyWith({
    String? discipline,
    String? topicId,
    String? difficulty,
    bool? isMultiplayer,
    String? roomCode,
    bool clearRoomCode = false,
    int? warmupTimeMs,
    int? gameplayTimeMs,
    DateTime? startedAt,
    bool clearStartedAt = false,
    int? falls,
    int? correctAnswers,
    int? totalAnswers,
  }) {
    return GameSession(
      discipline: discipline ?? this.discipline,
      topicId: topicId ?? this.topicId,
      difficulty: difficulty ?? this.difficulty,
      isMultiplayer: isMultiplayer ?? this.isMultiplayer,
      roomCode: clearRoomCode ? null : (roomCode ?? this.roomCode),
      warmupTimeMs: warmupTimeMs ?? this.warmupTimeMs,
      gameplayTimeMs: gameplayTimeMs ?? this.gameplayTimeMs,
      startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
      falls: falls ?? this.falls,
      correctAnswers: correctAnswers ?? this.correctAnswers,
      totalAnswers: totalAnswers ?? this.totalAnswers,
    );
  }
}

class GameSessionNotifier extends Notifier<GameSession> {
  @override
  GameSession build() => const GameSession();

  void setConfig({
    required String discipline,
    required String topicId,
    required String difficulty,
    required bool isMultiplayer,
  }) {
    state = state.copyWith(
      discipline: discipline,
      topicId: topicId,
      difficulty: difficulty.toLowerCase(),
      isMultiplayer: isMultiplayer,
      clearRoomCode: !isMultiplayer,
      warmupTimeMs: 0,
      gameplayTimeMs: 0,
      clearStartedAt: true,
      falls: 0,
      correctAnswers: 0,
      totalAnswers: 0,
    );
  }

  void setRoomCode(String code) => state = state.copyWith(roomCode: code);
  void setWarmupTime(int ms) => state = state.copyWith(warmupTimeMs: ms);
  void markGameStarted() => state = state.copyWith(startedAt: DateTime.now());
  void recordFall() => state = state.copyWith(falls: state.falls + 1);
  void recordAnswer({required bool isCorrect}) {
    state = state.copyWith(
      totalAnswers: state.totalAnswers + 1,
      correctAnswers: state.correctAnswers + (isCorrect ? 1 : 0),
    );
  }
  void setGameplayTime(int ms) => state = state.copyWith(gameplayTimeMs: ms);
  void reset() => state = const GameSession();
}

final gameSessionProvider =
    NotifierProvider<GameSessionNotifier, GameSession>(GameSessionNotifier.new);