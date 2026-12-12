import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/models/app_models.dart';
import '../../../core/providers/game_session_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/leaderboard_provider.dart';

class ResultScreen extends ConsumerStatefulWidget {
  // Time information
  final int warmupTimeMs;
  final int gameplayTimeMs;

  // Game information
  final String discipline;
  final String topicId;
  final String difficulty;
  final String mode;

  // Navigation callbacks
  final VoidCallback onViewLeaderboard;
  final VoidCallback onReturnToLobby;

  const ResultScreen({
    super.key,
    required this.warmupTimeMs,
    required this.gameplayTimeMs,
    required this.discipline,
    required this.topicId,
    required this.difficulty,
    required this.mode,
    required this.onViewLeaderboard,
    required this.onReturnToLobby,
  });

  @override
  ConsumerState<ResultScreen> createState() =>
      _ResultScreenState();
}

class _ResultScreenState extends ConsumerState<ResultScreen> {
  late Future<void> _saveFuture;

  // Calculate total completion time
  int get totalTimeMs =>
      widget.warmupTimeMs + widget.gameplayTimeMs;

  @override
  void initState() {
    super.initState();
    _saveFuture = _saveResult();
  }

  // Convert milliseconds into MM:SS
  String formatTime(int milliseconds) {
    final seconds = milliseconds ~/ 1000;
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${remainingSeconds.toString().padLeft(2, '0')}';
  }

  // Save game result to Firestore
  Future<void> _saveResult() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('User is not logged in.');
    }

    final profile = ref.read(currentUserProfileProvider).value;
    final session = ref.read(gameSessionProvider);

    final resolvedName =
        (profile?.displayName.trim().isNotEmpty == true)
            ? profile!.displayName.trim()
            : (user.displayName?.trim().isNotEmpty == true
                ? user.displayName!.trim()
                : (user.email?.split('@').first ?? 'Player'));

    final entry = LeaderboardEntry(
      uid: user.uid,
      displayName: resolvedName,
      discipline: widget.discipline,
      topicId: widget.topicId,
      difficulty: widget.difficulty.toLowerCase(),
      mode: widget.mode.toLowerCase(),
      warmupTimeMs: widget.warmupTimeMs,
      gameplayTimeMs: widget.gameplayTimeMs,
      falls: session.falls,
      accuracy: session.accuracy,
    );

    final repository = ref.read(leaderboardRepositoryProvider);
    await repository.saveResult(entry);
  }

  // Retry saving
  void retrySaving() {
    setState(() {
      _saveFuture = _saveResult();
    });
  }

  // Build time information card
  Widget buildTimeCard({
    required String title,
    required String time,
    required IconData icon,
    bool isTotal = false,
  }) {
    return Card(
      elevation: isTotal ? 4 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Icon(
              icon,
              size: 30,
              color: isTotal ? Colors.green : Colors.blueGrey,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Text(
              time,
              style: TextStyle(
                fontSize: isTotal ? 24 : 20,
                fontWeight: FontWeight.bold,
                color: isTotal ? Colors.green : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Build game statistics card
  Widget buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: 22,
            horizontal: 10,
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 34,
                color: color,
              ),
              const SizedBox(height: 12),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.grey,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Display Firestore saving status
  Widget buildSavingStatus() {
    return FutureBuilder<void>(
      future: _saveFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                ),
              ),
              SizedBox(width: 12),
              Text('Saving your result...'),
            ],
          );
        }

        if (snapshot.hasError) {
          return Column(
            children: [
              const Text(
                'Failed to save result.',
                style: TextStyle(color: Colors.red),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: retrySaving,
                child: const Text('Retry Saving'),
              ),
            ],
          );
        }

        return const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 8),
            Text(
              'Result saved successfully!',
              style: TextStyle(
                color: Colors.green,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Get game session statistics
    final session = ref.watch(gameSessionProvider);

    // Support accuracy stored as either 0.0-1.0 or 0-100.
    final rawAccuracy = session.accuracy;
    final accuracyPercentage = rawAccuracy <= 1
        ? rawAccuracy * 100
        : rawAccuracy;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Game Results'),
        centerTitle: true,
        automaticallyImplyLeading: false,
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 20),

            // Trophy icon
            const Icon(
              Icons.emoji_events,
              size: 80,
              color: Colors.amber,
            ),

            const SizedBox(height: 12),

            // Congratulations
            const Text(
              'Congratulations!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            const Text(
              'You have completed the challenge!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),

            const SizedBox(height: 30),

            // Discipline and difficulty
            Text(
              '${widget.discipline} • ${widget.difficulty}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),

            const SizedBox(height: 20),

            // Warm-up time
            buildTimeCard(
              title: 'Warm-Up Time',
              time: formatTime(widget.warmupTimeMs),
              icon: Icons.menu_book,
            ),

            // Gameplay time
            buildTimeCard(
              title: 'Gameplay Time',
              time: formatTime(widget.gameplayTimeMs),
              icon: Icons.sports_esports,
            ),

            const SizedBox(height: 12),

            // Total completion time
            buildTimeCard(
              title: 'Total Completion Time',
              time: formatTime(totalTimeMs),
              icon: Icons.timer,
              isTotal: true,
            ),

            const SizedBox(height: 24),

            // Game statistics heading
            const Text(
              'Game Statistics',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            // Accuracy and Falls cards
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                buildStatCard(
                  title: 'Accuracy',
                  value:
                      '${accuracyPercentage.toStringAsFixed(1)}%',
                  icon: Icons.track_changes,
                  color: Colors.blue,
                ),

                buildStatCard(
                  title: 'Falls',
                  value: session.falls.toString(),
                  icon: Icons.trending_down,
                  color: Colors.orange,
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Firestore saving status
            buildSavingStatus(),

            const SizedBox(height: 30),

            // View leaderboard button
            ElevatedButton.icon(
              onPressed: widget.onViewLeaderboard,
              icon: const Icon(Icons.leaderboard),
              label: const Text(
                'View Time-Based Leaderboard',
              ),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.all(16),
              ),
            ),

            const SizedBox(height: 12),

            // Return to lobby button
            OutlinedButton.icon(
              onPressed: widget.onReturnToLobby,
              icon: const Icon(Icons.home),
              label: const Text('Return to Lobby'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.all(16),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
