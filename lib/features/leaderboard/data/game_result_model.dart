
class GameResult {
  // User information
  final String uid;
  final String displayName;

  // Game information
  final String discipline;
  final String topicId;
  final String difficulty;
  final String mode;

  // Time records (milliseconds)
  final int warmupTimeMs;
  final int gameplayTimeMs;
  final int totalTimeMs;

  // Record creation time
  final DateTime? createdAt;

  GameResult({
    required this.uid,
    required this.displayName,
    required this.discipline,
    required this.topicId,
    required this.difficulty,
    required this.mode,
    required this.warmupTimeMs,
    required this.gameplayTimeMs,
    DateTime? createdAt,
  })  : totalTimeMs = warmupTimeMs + gameplayTimeMs,
        createdAt = createdAt;

  // Convert GameResult into Firestore Map
  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'displayName': displayName,
      'discipline': discipline,
      'topicId': topicId,
      'difficulty': difficulty,
      'mode': mode,
      'warmupTimeMs': warmupTimeMs,
      'gameplayTimeMs': gameplayTimeMs,
      'totalTimeMs': totalTimeMs,
      'createdAt': createdAt,
    };
  }

  // Convert Firestore Map into GameResult
  factory GameResult.fromMap(Map<String, dynamic> map) {
    final timestamp = map['createdAt'];

    return GameResult(
      uid: map['uid'] as String? ?? '',
      displayName: map['displayName'] as String? ?? 'Player',
      discipline: map['discipline'] as String? ?? '',
      topicId: map['topicId'] as String? ?? '',
      difficulty: map['difficulty'] as String? ?? '',
      mode: map['mode'] as String? ?? 'Solo',
      warmupTimeMs:
          (map['warmupTimeMs'] as num?)?.toInt() ?? 0,
      gameplayTimeMs:
          (map['gameplayTimeMs'] as num?)?.toInt() ?? 0,
      createdAt: timestamp == null
          ? null
          : (timestamp as dynamic).toDate() as DateTime,
    );
  }
}
