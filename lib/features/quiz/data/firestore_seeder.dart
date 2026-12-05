import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';

class FirestoreSeeder {
  static Future<void> uploadSeedData({
    FirebaseFirestore? firestore,
    String? adminUid,
  }) async {
    final db = firestore ?? FirebaseFirestore.instance;
    final authorId = adminUid ?? FirebaseAuth.instance.currentUser?.uid ?? 'admin_seed';

    final jsonString =
        await rootBundle.loadString('assets/seed_data/seed_data.json');
    final Map<String, dynamic> data = jsonDecode(jsonString);
    final List<dynamic> topics = data['topics'] as List<dynamic>;

    final batch = db.batch();

    for (final rawTopic in topics) {
      final topic = Map<String, dynamic>.from(rawTopic as Map);
      final topicId = topic['id'] as String;
      final topicDifficulty =
          ((topic['difficulty'] as String?) ?? 'medium').toLowerCase();
      final questions = (topic['questions'] as List<dynamic>?) ?? [];

      final topicRef = db.collection('topics').doc(topicId);
      batch.set(topicRef, {
        'discipline': topic['discipline'],
        'title': topic['title'],
        'difficulty': topicDifficulty,
        'summaryMarkdown': topic['summaryMarkdown'],
        'flashcards': topic['flashcards'],
        'authorId': authorId,
        'status': 'approved',
        'reviewedBy': authorId,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      for (final rawQ in questions) {
        final q = Map<String, dynamic>.from(rawQ as Map);
        final qId = q['id'] as String;
        final qRef = topicRef.collection('questions').doc(qId);
        batch.set(qRef, {
          'difficulty':
              ((q['difficulty'] as String?) ?? topicDifficulty).toLowerCase(),
          'prompt': q['prompt'],
          'options': q['options'],
          'correctIndex': q['correctIndex'],
          'explanation': q['explanation'],
          'authorId': authorId,
        });
      }
    }

    await batch.commit();
  }
}