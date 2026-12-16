import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/models/app_models.dart';

abstract class LobbyRepository {
  Stream<List<TopicModel>> watchApprovedTopics();
}

class FirestoreLobbyRepository implements LobbyRepository {
  final FirebaseFirestore _firestore;

  FirestoreLobbyRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  @override
  Stream<List<TopicModel>> watchApprovedTopics() {
    // Must include status == 'approved' to satisfy Firestore RBAC rules
    return _firestore
        .collection('topics')
        .where('status', isEqualTo: 'approved')
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => TopicModel.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }
}