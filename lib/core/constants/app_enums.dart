enum UserRole {
  student,
  teacher,
  admin;

  static UserRole fromString(String? value) {
    return UserRole.values.firstWhere(
      (r) => r.name == value?.toLowerCase(),
      orElse: () => UserRole.student,
    );
  }
}

enum ContentStatus {
  pending,
  approved,
  rejected;

  static ContentStatus fromString(String? value) {
    return ContentStatus.values.firstWhere(
      (s) => s.name == value?.toLowerCase(),
      orElse: () => ContentStatus.approved, // Backward-compatible for old seeded docs
    );
  }
}

enum GameDifficulty {
  easy,
  medium,
  hard;

  static GameDifficulty fromString(String? value) {
    return GameDifficulty.values.firstWhere(
      (d) => d.name == value?.toLowerCase(),
      orElse: () => GameDifficulty.medium,
    );
  }
}

enum GameMode {
  solo,
  multiplayer;

  static GameMode fromString(String? value) {
    return GameMode.values.firstWhere(
      (m) => m.name == value?.toLowerCase(),
      orElse: () => GameMode.solo,
    );
  }
}