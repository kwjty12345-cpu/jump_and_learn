import '../constants/app_enums.dart';

DateTime? _parseDateTime(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return (value as dynamic).toDate() as DateTime;
}

class UserProfile {
  final String uid;
  final String displayName;
  final String email;
  final String major;
  final UserRole role;
  final DateTime? createdAt;

  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.major,
    this.role = UserRole.student,
    this.createdAt,
  });

  factory UserProfile.fromMap(String uid, Map<String, dynamic> map) {
    return UserProfile(
      uid: uid,
      displayName: (map['displayName'] as String?) ?? 'Student',
      email: (map['email'] as String?) ?? '',
      major: (map['major'] as String?) ?? 'Computer Science',
      role: UserRole.fromString(map['role'] as String?),
      createdAt: _parseDateTime(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'displayName': displayName,
      'email': email,
      'major': major,
      'role': role.name,
      if (createdAt != null) 'createdAt': createdAt,
    };
  }
}

class FlashcardItem {
  final String front;
  final String back;

  const FlashcardItem({
    required this.front,
    required this.back,
  });

  factory FlashcardItem.fromMap(Map<String, dynamic> map) {
    return FlashcardItem(
      front: (map['front'] as String?) ?? '',
      back: (map['back'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() => {'front': front, 'back': back};
}

class TopicModel {
  final String id;
  final String discipline;
  final String title;
  final String difficulty; // 'easy' | 'medium' | 'hard'
  final String summaryMarkdown;
  final List<FlashcardItem> flashcards;
  final String authorId;
  final ContentStatus status;
  final String? reviewNote;
  final String? reviewedBy;
  final DateTime? updatedAt;

  const TopicModel({
    required this.id,
    required this.discipline,
    required this.title,
    required this.difficulty,
    required this.summaryMarkdown,
    required this.flashcards,
    this.authorId = '',
    this.status = ContentStatus.pending,
    this.reviewNote,
    this.reviewedBy,
    this.updatedAt,
  });

  factory TopicModel.fromMap(String id, Map<String, dynamic> map) {
    final rawCards = (map['flashcards'] as List<dynamic>?) ?? const [];
    return TopicModel(
      id: id,
      discipline: (map['discipline'] as String?) ?? 'Computer Science',
      title: (map['title'] as String?) ?? '',
      difficulty: ((map['difficulty'] as String?) ?? 'medium').toLowerCase(),
      summaryMarkdown: (map['summaryMarkdown'] as String?) ?? '',
      flashcards: rawCards
          .map((e) => FlashcardItem.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      authorId: (map['authorId'] as String?) ?? '',
      status: ContentStatus.fromString(map['status'] as String?),
      reviewNote: map['reviewNote'] as String?,
      reviewedBy: map['reviewedBy'] as String?,
      updatedAt: _parseDateTime(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'discipline': discipline,
      'title': title,
      'difficulty': difficulty.toLowerCase(),
      'summaryMarkdown': summaryMarkdown,
      'flashcards': flashcards.map((c) => c.toMap()).toList(),
      'authorId': authorId,
      'status': status.name,
      if (reviewNote != null) 'reviewNote': reviewNote,
      if (reviewedBy != null) 'reviewedBy': reviewedBy,
      if (updatedAt != null) 'updatedAt': updatedAt,
    };
  }
}

class QuestionModel {
  final String id;
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final String difficulty; // 'easy' | 'medium' | 'hard'
  final String authorId;

  const QuestionModel({
    required this.id,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    this.difficulty = 'medium',
    this.authorId = '',
  });

  factory QuestionModel.fromMap(String id, Map<String, dynamic> map) {
    final rawOptions = (map['options'] as List<dynamic>?) ?? const [];
    return QuestionModel(
      id: id,
      prompt: (map['prompt'] as String?) ?? '',
      options: rawOptions.map((e) => e.toString()).toList(),
      correctIndex: (map['correctIndex'] as num?)?.toInt() ?? 0,
      explanation: (map['explanation'] as String?) ?? '',
      difficulty: ((map['difficulty'] as String?) ?? 'medium').toLowerCase(),
      authorId: (map['authorId'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'prompt': prompt,
      'options': options,
      'correctIndex': correctIndex,
      'explanation': explanation,
      'difficulty': difficulty.toLowerCase(),
      'authorId': authorId,
    };
  }
}

class LeaderboardEntry {
  final String id;
  final String uid;
  final String displayName;
  final String discipline;
  final String topicId;
  final String difficulty; // 'easy' | 'medium' | 'hard'
  final String mode; // normalized lowercase: 'solo' | 'multiplayer'
  final int warmupTimeMs;
  final int gameplayTimeMs;
  final int totalTimeMs;
  final int falls;
  final double accuracy;
  final DateTime? createdAt;

  const LeaderboardEntry({
    this.id = '',
    required this.uid,
    required this.displayName,
    required this.discipline,
    required this.topicId,
    required this.difficulty,
    required this.mode,
    required this.warmupTimeMs,
    required this.gameplayTimeMs,
    int? totalTimeMs,
    this.falls = 0,
    this.accuracy = 1.0,
    this.createdAt,
  }) : totalTimeMs = totalTimeMs ?? (warmupTimeMs + gameplayTimeMs);

  factory LeaderboardEntry.fromMap(String id, Map<String, dynamic> map) {
    final warmup = (map['warmupTimeMs'] as num?)?.toInt() ?? 0;
    final gameplay = (map['gameplayTimeMs'] as num?)?.toInt() ?? 0;
    return LeaderboardEntry(
      id: id,
      uid: (map['uid'] as String?) ?? '',
      displayName: (map['displayName'] as String?) ?? 'Anonymous',
      discipline: (map['discipline'] as String?) ?? '',
      topicId: (map['topicId'] as String?) ?? '',
      difficulty: ((map['difficulty'] as String?) ?? 'medium').toLowerCase(),
      mode: ((map['mode'] as String?) ?? 'solo').toLowerCase(),
      warmupTimeMs: warmup,
      gameplayTimeMs: gameplay,
      totalTimeMs: (map['totalTimeMs'] as num?)?.toInt() ?? (warmup + gameplay),
      falls: (map['falls'] as num?)?.toInt() ?? 0,
      accuracy: (map['accuracy'] as num?)?.toDouble() ?? 1.0,
      createdAt: _parseDateTime(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'displayName': displayName,
      'discipline': discipline,
      'topicId': topicId,
      'difficulty': difficulty.toLowerCase(),
      'mode': mode.toLowerCase(),
      'warmupTimeMs': warmupTimeMs,
      'gameplayTimeMs': gameplayTimeMs,
      'totalTimeMs': totalTimeMs,
      'falls': falls,
      'accuracy': accuracy,
      if (createdAt != null) 'createdAt': createdAt,
    };
  }
}