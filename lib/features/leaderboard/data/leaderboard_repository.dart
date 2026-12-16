import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/models/app_models.dart';

class LeaderboardRepository {
  final FirebaseFirestore _firestore;

  LeaderboardRepository(this._firestore);

  Future<void> saveResult(LeaderboardEntry entry) async {
    await _firestore.collection('leaderboards').add({
      ...entry.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<LeaderboardEntry>> getLeaderboard({
    String? discipline,
    String? difficulty,
    String? mode,
  }) {
    Query<Map<String, dynamic>> query =
        _firestore.collection('leaderboards');

    if (discipline != null && discipline.isNotEmpty) {
      query = query.where('discipline', isEqualTo: discipline);
    }

    if (difficulty != null && difficulty.isNotEmpty) {
      query = query.where('difficulty', isEqualTo: difficulty.toLowerCase());
    }

    if (mode != null && mode.isNotEmpty) {
      query = query.where('mode', isEqualTo: mode.toLowerCase());
    }

    return query
        .orderBy('totalTimeMs', descending: false)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => LeaderboardEntry.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }
}