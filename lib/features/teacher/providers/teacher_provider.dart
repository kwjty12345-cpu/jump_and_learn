import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/app_models.dart';
import '../../auth/providers/auth_provider.dart';
import '../data/teacher_material_repository.dart';

final teacherMaterialRepositoryProvider =
    Provider<TeacherMaterialRepository>((ref) {
  return TeacherMaterialRepository();
});

final teacherTopicsProvider = StreamProvider.autoDispose<List<TopicModel>>((ref) {
  final profile = ref.watch(currentUserProfileProvider).value;
  if (profile == null) return Stream.value(const []);
  return ref
      .watch(teacherMaterialRepositoryProvider)
      .watchMyTopics(profile.uid);
});

final teacherTopicQuestionsProvider = StreamProvider.autoDispose
    .family<List<QuestionModel>, String>((ref, topicId) {
  return ref
      .watch(teacherMaterialRepositoryProvider)
      .watchTopicQuestions(topicId);
});