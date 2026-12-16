import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/models/app_models.dart';

class TeacherMaterialRepository {
  final FirebaseFirestore _firestore;

  TeacherMaterialRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Streams all topics authored by [teacherUid], sorted newest first client-side.
  Stream<List<TopicModel>> watchMyTopics(String teacherUid) {
    return _firestore
        .collection('topics')
        .where('authorId', isEqualTo: teacherUid)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((doc) => TopicModel.fromMap(doc.id, doc.data()))
          .toList();
      list.sort((a, b) {
        final aTime = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  /// Streams questions under topics/{topicId}/questions.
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

  /// Creates or updates a topic. Always forces status = 'pending' for admin review.
  Future<String> saveTopic({
    String? existingTopicId,
    required String teacherUid,
    required String discipline,
    required String title,
    required String difficulty,
    required String summaryMarkdown,
    required List<FlashcardItem> flashcards,
  }) async {
    final docRef = existingTopicId != null && existingTopicId.isNotEmpty
        ? _firestore.collection('topics').doc(existingTopicId)
        : _firestore.collection('topics').doc();

    final payload = {
      'discipline': discipline.trim(),
      'title': title.trim(),
      'difficulty': difficulty.toLowerCase(),
      'summaryMarkdown': summaryMarkdown.trim(),
      'flashcards': flashcards.map((c) => c.toMap()).toList(),
      'authorId': teacherUid,
      'status': 'pending',
      'reviewNote': null,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (existingTopicId != null && existingTopicId.isNotEmpty) {
      await docRef.update(payload);
    } else {
      await docRef.set(payload);
    }
    return docRef.id;
  }

  /// Saves a question AND sets parent topic to 'pending' in one batch
  /// to satisfy getAfter() in firestore.rules.
  Future<void> saveQuestion({
    required String topicId,
    required String teacherUid,
    String? existingQuestionId,
    required String prompt,
    required List<String> options,
    required int correctIndex,
    required String difficulty,
    required String explanation,
  }) async {
    final topicRef = _firestore.collection('topics').doc(topicId);
    final qRef = existingQuestionId != null && existingQuestionId.isNotEmpty
        ? topicRef.collection('questions').doc(existingQuestionId)
        : topicRef.collection('questions').doc();

    final batch = _firestore.batch();
    batch.set(qRef, {
      'prompt': prompt.trim(),
      'options': options.map((e) => e.trim()).toList(),
      'correctIndex': correctIndex,
      'difficulty': difficulty.toLowerCase(),
      'explanation': explanation.trim(),
      'authorId': teacherUid,
    });
    batch.update(topicRef, {
      'status': 'pending',
      'reviewNote': null,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  /// Deletes a question AND resets parent topic to 'pending'.
  Future<void> deleteQuestion({
    required String topicId,
    required String questionId,
  }) async {
    final topicRef = _firestore.collection('topics').doc(topicId);
    final qRef = topicRef.collection('questions').doc(questionId);

    final batch = _firestore.batch();
    batch.delete(qRef);
    batch.update(topicRef, {
      'status': 'pending',
      'reviewNote': null,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  /// Deletes a non-approved topic and all its child questions.
  Future<void> deleteTopic(String topicId) async {
    final topicRef = _firestore.collection('topics').doc(topicId);
    final questionsSnap = await topicRef.collection('questions').get();

    if (questionsSnap.docs.isNotEmpty) {
      final batch = _firestore.batch();
      batch.update(topicRef, {
        'status': 'pending',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      for (final doc in questionsSnap.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }

    await topicRef.delete();
  }
}