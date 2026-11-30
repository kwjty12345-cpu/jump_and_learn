import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/leaderboard_repository.dart';

// Firestore repository provider
final leaderboardRepositoryProvider =
    Provider<LeaderboardRepository>((ref) {
  return LeaderboardRepository(
    FirebaseFirestore.instance,
  );
});