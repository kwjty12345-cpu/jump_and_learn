import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/app_models.dart';
import '../data/warmup_repository.dart';

final warmupRepositoryProvider = Provider<WarmupRepository>((ref) {
  return FirestoreWarmupRepository();
});

final warmupTopicProvider =
    FutureProvider.autoDispose.family<TopicModel?, String>((ref, topicId) {
  return ref.watch(warmupRepositoryProvider).fetchTopic(topicId);
});