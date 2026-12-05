import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/leaderboard_provider.dart';

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() =>
      _LeaderboardScreenState();
}

class _LeaderboardScreenState
    extends ConsumerState<LeaderboardScreen> {

  // Filter selections
  String _discipline = 'All';
  String _difficulty = 'All';
  String _mode = 'All';

  // Convert milliseconds into MM:SS
  String formatTime(int milliseconds) {
    final seconds = milliseconds ~/ 1000;
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${remainingSeconds.toString().padLeft(2, '0')}';
  }

  // Reusable filter dropdown
  Widget buildFilter({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
      ),
      items: options.map((option) {
        return DropdownMenuItem<String>(
          value: option,
          child: Text(option),
        );
      }).toList(),
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {

    final repository = ref.watch(
      leaderboardRepositoryProvider,
    );

    // Apply selected filters
    final leaderboardStream = repository.getLeaderboard(
      discipline: _discipline == 'All'
          ? null
          : _discipline,
      difficulty: _difficulty == 'All'
          ? null
          : _difficulty,
      mode: _mode == 'All'
          ? null
          : _mode,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Time-Based Leaderboard'),
        centerTitle: true,
      ),

      body: Column(
        children: [

          // Filter section
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [

                buildFilter(
                  label: 'Discipline',
                  value: _discipline,
                  options: [
                    'All',
                    'Computer Science',
                    'Business',
                    'Engineering',
                    'Mathematics',
                  ],
                  onChanged: (value) {
                    setState(() {
                      _discipline = value ?? 'All';
                    });
                  },
                ),

                const SizedBox(height: 12),

                buildFilter(
                  label: 'Difficulty',
                  value: _difficulty,
                  options: [
                    'All',
                    'Easy',
                    'Medium',
                    'Hard',
                  ],
                  onChanged: (value) {
                    setState(() {
                      _difficulty = value ?? 'All';
                    });
                  },
                ),

                const SizedBox(height: 12),

                buildFilter(
                  label: 'Game Mode',
                  value: _mode,
                  options: [
                    'All',
                    'Solo',
                    'Multiplayer',
                  ],
                  onChanged: (value) {
                    setState(() {
                      _mode = value ?? 'All';
                    });
                  },
                ),
              ],
            ),
          ),

          const Divider(),

          // Leaderboard records
          Expanded(
            child: StreamBuilder(
              stream: leaderboardStream,

              builder: (context, snapshot) {

                if (snapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Failed to load leaderboard:\n'
                      '${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  );
                }

                final records = snapshot.data ?? [];

                if (records.isEmpty) {
                  return const Center(
                    child: Text(
                      'No leaderboard records found.',
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: records.length,

                  itemBuilder: (context, index) {

                    final result = records[index];

                    final rank = index + 1;

                    return Card(
                      margin: const EdgeInsets.only(
                        bottom: 12,
                      ),

                      child: ListTile(

                        // Player ranking
                        leading: CircleAvatar(
                          backgroundColor: rank == 1
                              ? Colors.amber
                              : rank == 2
                                  ? Colors.blueGrey
                                  : rank == 3
                                      ? Colors.brown
                                      : Colors.grey,

                          child: Text(
                            '$rank',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),

                        // Player information
                        title: Text(
                          result.displayName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        subtitle: Text(
                          '${result.discipline} • '
                          '${result.difficulty.toUpperCase()} • '
                          '${result.mode.toUpperCase()}',
                        ),

                        // Completion time
                        trailing: Column(
                          mainAxisAlignment:
                              MainAxisAlignment.center,
                          crossAxisAlignment:
                              CrossAxisAlignment.end,
                          children: [
                            Text(
                              formatTime(result.totalTimeMs),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.green,
                              ),
                            ),
                            const Text(
                              'Total Time',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}