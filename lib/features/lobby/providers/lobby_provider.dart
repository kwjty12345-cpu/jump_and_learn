import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/app_models.dart';
import '../data/lobby_repository.dart';

final lobbyRepositoryProvider = Provider<LobbyRepository>((ref) {
  return FirestoreLobbyRepository();
});

final approvedTopicsProvider = StreamProvider<List<TopicModel>>((ref) {
  return ref.watch(lobbyRepositoryProvider).watchApprovedTopics();
});