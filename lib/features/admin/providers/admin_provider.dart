import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/app_models.dart';
import '../data/admin_review_repository.dart';

final adminReviewRepositoryProvider = Provider<AdminReviewRepository>((ref) {
  return AdminReviewRepository();
});

final adminAllTopicsProvider =
    StreamProvider.autoDispose<List<TopicModel>>((ref) {
  return ref.watch(adminReviewRepositoryProvider).watchAllTopics();
});

final adminTopicQuestionsProvider = StreamProvider.autoDispose
    .family<List<QuestionModel>, String>((ref, topicId) {
  return ref.watch(adminReviewRepositoryProvider).watchTopicQuestions(topicId);
});

final adminAllUsersProvider =
    StreamProvider.autoDispose<List<UserProfile>>((ref) {
  return ref.watch(adminReviewRepositoryProvider).watchAllUsers();
});