import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/app_enums.dart';
import '../../../core/models/app_models.dart';

class AdminReviewRepository {
  final FirebaseFirestore _firestore;

  AdminReviewRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Streams all topics across all teachers. Pending items appear first.
  Stream<List<TopicModel>> watchAllTopics() {
    return _firestore.collection('topics').snapshots().map((snap) {
      final list = snap.docs
          .map((doc) => TopicModel.fromMap(doc.id, doc.data()))
          .toList();
      list.sort((a, b) {
        final rankA = a.status == ContentStatus.pending ? 0 : 1;
        final rankB = b.status == ContentStatus.pending ? 0 : 1;
        if (rankA != rankB) return rankA.compareTo(rankB);
        final aTime = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  Stream<List<QuestionModel>> watchTopicQuestions(String topicId) {
    return _firestore
        .collection('topics')
        .doc(topicId)
        .collection('questions')
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => QuestionModel.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  Future<void> approveTopic({
    required String topicId,
    required String adminUid,
  }) async {
    await _firestore.collection('topics').doc(topicId).update({
      'status': 'approved',
      'reviewedBy': adminUid,
      'reviewNote': null,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> rejectTopic({
    required String topicId,
    required String adminUid,
    required String reviewNote,
  }) async {
    await _firestore.collection('topics').doc(topicId).update({
      'status': 'rejected',
      'reviewedBy': adminUid,
      'reviewNote': reviewNote.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<UserProfile>> watchAllUsers() {
    return _firestore.collection('users').snapshots().map((snap) {
      final users = snap.docs
          .map((doc) => UserProfile.fromMap(doc.id, doc.data()))
          .toList();
      users.sort((a, b) => a.displayName.compareTo(b.displayName));
      return users;
    });
  }

  Future<void> updateUserRole({
    required String targetUid,
    required UserRole newRole,
  }) async {
    await _firestore.collection('users').doc(targetUid).update({
      'role': newRole.name,
    });
  }
}