
import 'package:cloud_firestore/cloud_firestore.dart';

import 'game_result_model.dart';

class LeaderboardRepository {
  final FirebaseFirestore _firestore;

  LeaderboardRepository(this._firestore);

  // Save completed game result
  Future<void> saveResult(GameResult result) async {
    await _firestore.collection('leaderboards').add({
      ...result.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // Retrieve leaderboard records
  Stream<List<GameResult>> getLeaderboard({
    String? discipline,
    String? difficulty,
    String? mode,
  }) {
    Query<Map<String, dynamic>> query =
        _firestore.collection('leaderboards');

    // Filter by discipline
    if (discipline != null) {
      query = query.where(
        'discipline',
        isEqualTo: discipline,
      );
    }

    // Filter by difficulty
    if (difficulty != null) {
      query = query.where(
        'difficulty',
        isEqualTo: difficulty,
      );
    }

    // Filter by game mode
    if (mode != null) {
      query = query.where(
        'mode',
        isEqualTo: mode,
      );
    }

    // Fastest completion time appears first
    return query
        .orderBy('totalTimeMs', descending: false)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return GameResult.fromMap(doc.data());
      }).toList();
    });
  }
}
