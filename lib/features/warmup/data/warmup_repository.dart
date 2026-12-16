import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/models/app_models.dart';

abstract class WarmupRepository {
  Future<TopicModel?> fetchTopic(String topicId);
}

class FirestoreWarmupRepository implements WarmupRepository {
  final FirebaseFirestore _firestore;

  FirestoreWarmupRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  @override
  Future<TopicModel?> fetchTopic(String topicId) async {
    final doc = await _firestore.collection('topics').doc(topicId).get();
    if (!doc.exists || doc.data() == null) return null;
    return TopicModel.fromMap(doc.id, doc.data()!);
  }
}