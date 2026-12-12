import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/models/app_models.dart';
import '../providers/leaderboard_provider.dart';

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() =>
      _LeaderboardScreenState();
}

class _LeaderboardScreenState
    extends ConsumerState<LeaderboardScreen> {
  String _discipline = 'All';
  String _difficulty = 'All';
  String _mode = 'All';

  String? get currentUserId =>
      FirebaseAuth.instance.currentUser?.uid;

  // TIME FORMAT

  String formatTime(int milliseconds) {
    final minutes = milliseconds ~/ 60000;
    final seconds = (milliseconds % 60000) ~/ 1000;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  // FILTER DROPDOWN

  Widget buildFilter({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
      ),
      items: options.map((option) {
        return DropdownMenuItem<String>(
          value: option,
          child: Text(
            option,
            overflow: TextOverflow.ellipsis,
          ),
        );
      }).toList(),
      onChanged: onChanged,
    );
  }

  // TOP 3 PODIUM PLAYER

  Widget buildPodiumPlayer({
    required LeaderboardEntry player,
    required int rank,
    required double height,
    required Color color,
  }) {
    final isCurrentUser = player.uid == currentUserId;

    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          SizedBox(
            height: 28,
            child: rank == 1
                ? const Icon(
                    Icons.emoji_events,
                    color: Colors.amber,
                    size: 28,
                  )
                : null,
          ),

          SizedBox(
            height: 22,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Text(
                player.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: isCurrentUser
                      ? Colors.green
                      : Colors.black87,
                ),
              ),
            ),
          ),

          SizedBox(
            height: 20,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatTime(player.totalTimeMs),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),

          const SizedBox(height: 6),

          // Podium block
          Container(
            width: double.infinity,
            height: height,
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              border: isCurrentUser
                  ? Border.all(
                      color: Colors.green,
                      width: 3,
                    )
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$rank',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                Text(
                  rank == 1
                      ? '1ST'
                      : rank == 2
                          ? '2ND'
                          : '3RD',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // TOP 3 PODIUM

  Widget buildPodium(List<LeaderboardEntry> records) {
    if (records.isEmpty) {
      return const SizedBox.shrink();
    }

    final topThree = records.take(3).toList();

    return Card(
      color: Colors.pink.shade50,
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'TOP 3 PLAYERS',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            // Fixed height prevents the podium children
            // from exceeding their available vertical space.
            SizedBox(
              height: 185,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (topThree.length >= 2)
                    buildPodiumPlayer(
                      player: topThree[1],
                      rank: 2,
                      height: 78,
                      color: Colors.blueGrey,
                    )
                  else
                    const Expanded(child: SizedBox()),

                  buildPodiumPlayer(
                    player: topThree[0],
                    rank: 1,
                    height: 105,
                    color: Colors.orange,
                  ),

                  if (topThree.length >= 3)
                    buildPodiumPlayer(
                      player: topThree[2],
                      rank: 3,
                      height: 68,
                      color: Colors.brown,
                    )
                  else
                    const Expanded(child: SizedBox()),
                ],
              ),
            ),

            const SizedBox(height: 8),

            Text(
              'Players with the fastest completion times',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // PLAYER RANKING CARD

  Widget buildRankingCard(
    LeaderboardEntry result,
    int index,
  ) {
    final rank = index + 1;
    final isCurrentUser = result.uid == currentUserId;

    Color rankColor;

    switch (rank) {
      case 1:
        rankColor = Colors.amber;
        break;
      case 2:
        rankColor = Colors.blueGrey;
        break;
      case 3:
        rankColor = Colors.brown;
        break;
      default:
        rankColor = Colors.grey;
    }

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      color: isCurrentUser
          ? Colors.green.withValues(alpha: 0.10)
          : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isCurrentUser
            ? const BorderSide(
                color: Colors.green,
                width: 2,
              )
            : BorderSide.none,
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: rankColor,
          child: Text(
            '$rank',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                result.displayName,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (isCurrentUser) ...[
              const SizedBox(width: 6),
              const Icon(
                Icons.person,
                size: 17,
                color: Colors.green,
              ),
              const Text(
                'You',
                style: TextStyle(
                  color: Colors.green,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ),
        subtitle: Text(
          '${result.discipline} • '
          '${result.difficulty.toUpperCase()} • '
          '${result.mode.toUpperCase()}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              formatTime(result.totalTimeMs),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.green,
              ),
            ),
            const Text(
              'Total Time',
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // MAIN SCREEN

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(
      leaderboardRepositoryProvider,
    );

    final leaderboardStream = repository.getLeaderboard();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Time-Based Leaderboard'),
        centerTitle: true,
      ),

      body: Column(
        children: [
          // FILTER SECTION

          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: buildFilter(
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
                          if (value != null) {
                            setState(() {
                              _discipline = value;
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: buildFilter(
                        label: 'Difficulty',
                        value: _difficulty,
                        options: [
                          'All',
                          'Easy',
                          'Medium',
                          'Hard',
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() {
                              _difficulty = value;
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                buildFilter(
                  label: 'Game Mode',
                  value: _mode,
                  options: [
                    'All',
                    'Solo',
                    'Multiplayer',
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _mode = value;
                      });
                    }
                  },
                ),
              ],
            ),
          ),

          const Divider(),

          // LEADERBOARD DATA

          Expanded(
            child: StreamBuilder<List<LeaderboardEntry>>(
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
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'Failed to load leaderboard:\n'
                        '${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                final allRecords = snapshot.data ?? [];

                // LOCAL FILTERING

                final records = allRecords.where((record) {
                  final matchesDiscipline =
                      _discipline == 'All' ||
                      record.discipline == _discipline;

                  final matchesDifficulty =
                      _difficulty == 'All' ||
                      record.difficulty.toLowerCase() ==
                          _difficulty.toLowerCase();

                  final matchesMode =
                      _mode == 'All' ||
                      record.mode.toLowerCase() ==
                          _mode.toLowerCase();

                  return matchesDiscipline &&
                      matchesDifficulty &&
                      matchesMode;
                }).toList();

                // FASTEST TIME FIRST

                records.sort(
                  (a, b) => a.totalTimeMs.compareTo(
                    b.totalTimeMs,
                  ),
                );

                if (records.isEmpty) {
                  return const Center(
                    child: Text(
                      'No leaderboard records found.',
                      style: TextStyle(fontSize: 16),
                    ),
                  );
                }

                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    buildPodium(records),

                    const SizedBox(height: 20),

                    const Text(
                      'All Rankings',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 8),

                    ...List.generate(
                      records.length,
                      (index) => buildRankingCard(
                        records[index],
                        index,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
