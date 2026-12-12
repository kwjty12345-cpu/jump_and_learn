import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_enums.dart';
import '../../../core/models/app_models.dart';
import '../../../core/router/app_router.dart';
import '../../auth/providers/auth_provider.dart';
import '../../quiz/data/firestore_seeder.dart';
import '../providers/admin_provider.dart';
import 'content_review_screen.dart';
import 'user_management_screen.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState
    extends ConsumerState<AdminDashboardScreen> {
  ContentStatus? _filterStatus = ContentStatus.pending;

  String _searchQuery = '';
  String? _filterDiscipline;

  final TextEditingController _searchController =
      TextEditingController();

  bool _isSeeding = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _runSeeder() async {
    final profile = ref.read(currentUserProfileProvider).value;
    if (profile == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Import Demo Seed Data'),
        content: const Text(
          'Upload demo topics, flashcards, and quiz questions '
          'from assets/seed_data/seed_data.json as APPROVED?',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, true),
            child: const Text('Import Now'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isSeeding = true);

    try {
      await FirestoreSeeder.uploadSeedData(
        adminUid: profile.uid,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Demo seed data uploaded successfully.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Seeder failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSeeding = false);
      }
    }
  }

  List<TopicModel> _filterTopics(List<TopicModel> topics) {
    return topics.where((topic) {
      final matchesStatus = _filterStatus == null ||
          topic.status == _filterStatus;

      final matchesDiscipline =
          _filterDiscipline == null ||
              topic.discipline == _filterDiscipline;

      final query = _searchQuery.toLowerCase().trim();

      final matchesSearch = query.isEmpty ||
          topic.title.toLowerCase().contains(query) ||
          topic.discipline.toLowerCase().contains(query) ||
          topic.difficulty.toLowerCase().contains(query);

      return matchesStatus &&
          matchesDiscipline &&
          matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final topicsAsync = ref.watch(adminAllTopicsProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8FA),
      appBar: AppBar(
        title: const Text('Admin Moderation'),
        actions: [
          IconButton(
            tooltip: 'Import Demo Seed Data',
            onPressed: _isSeeding ? null : _runSeeder,
            icon: _isSeeding
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(Icons.cloud_upload_outlined),
          ),
          IconButton(
            tooltip: 'Manage User Roles',
            icon: const Icon(Icons.manage_accounts_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const UserManagementScreen(),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Profile',
            icon: const Icon(Icons.person_outline),
            onPressed: () => context.push(AppRoutes.profile),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: topicsAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(),
            ),
            error: (e, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Failed to load moderation queue:\n$e',
                ),
              ),
            ),
            data: (allTopics) {
              final pendingCount = allTopics
                  .where(
                    (t) => t.status == ContentStatus.pending,
                  )
                  .length;

              final approvedCount = allTopics
                  .where(
                    (t) => t.status == ContentStatus.approved,
                  )
                  .length;

              final rejectedCount = allTopics
                  .where(
                    (t) => t.status == ContentStatus.rejected,
                  )
                  .length;

              final disciplines = allTopics
                  .map((t) => t.discipline)
                  .toSet()
                  .toList()
                ..sort();

              final visibleTopics = _filterTopics(allTopics);

              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  // Summary cards
                  Row(
                    children: [
                      _SummaryCard(
                        title: 'Pending',
                        count: pendingCount,
                        color: Colors.orange,
                        onTap: () {
                          setState(() {
                            _filterStatus = ContentStatus.pending;
                          });
                        },
                      ),
                      const SizedBox(width: 12),
                      _SummaryCard(
                        title: 'Approved',
                        count: approvedCount,
                        color: Colors.green,
                        onTap: () {
                          setState(() {
                            _filterStatus = ContentStatus.approved;
                          });
                        },
                      ),
                      const SizedBox(width: 12),
                      _SummaryCard(
                        title: 'Rejected',
                        count: rejectedCount,
                        color: Colors.red,
                        onTap: () {
                          setState(() {
                            _filterStatus = ContentStatus.rejected;
                          });
                        },
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Search bar
                  const Text(
                    'Search Materials',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 8),

                  TextField(
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Search topic title...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                });
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: Colors.grey.shade300,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: Colors.grey.shade300,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Discipline filter
                  const Text(
                    'Filter by Discipline',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 8),

                  DropdownButtonFormField<String?>(
                    initialValue: _filterDiscipline,
                    isExpanded: true,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      prefixIcon: const Icon(Icons.category_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    hint: const Text('All Disciplines'),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('All Disciplines'),
                      ),
                      ...disciplines.map(
                        (discipline) =>
                            DropdownMenuItem<String?>(
                          value: discipline,
                          child: Text(discipline),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _filterDiscipline = value;
                      });
                    },
                  ),

                  const SizedBox(height: 20),

                  // Status filters
                  const Text(
                    'Filter by Status',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 10),

                  Wrap(
                    spacing: 8,
                    children: [
                      _buildStatusChip(
                        'Pending',
                        ContentStatus.pending,
                      ),
                      _buildStatusChip(
                        'Approved',
                        ContentStatus.approved,
                      ),
                      _buildStatusChip(
                        'Rejected',
                        ContentStatus.rejected,
                      ),
                      ChoiceChip(
                        label: const Text('All'),
                        selected: _filterStatus == null,
                        onSelected: (_) {
                          setState(() {
                            _filterStatus = null;
                          });
                        },
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // Results
                  Row(
                    mainAxisAlignment:
                        MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Submitted Materials',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${visibleTopics.length} results',
                        style: const TextStyle(
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  if (visibleTopics.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(36),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.grey.shade200,
                        ),
                      ),
                      child: const Column(
                        children: [
                          Icon(
                            Icons.search_off,
                            size: 42,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'No materials found.',
                            style: TextStyle(
                              color: Colors.black54,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Try another search or filter.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.black45,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...visibleTopics.map(
                      (topic) => _AdminTopicTile(
                        topic: topic,
                        onInspect: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  ContentReviewScreen(
                                topic: topic,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip(
    String label,
    ContentStatus status,
  ) {
    return ChoiceChip(
      label: Text(label),
      selected: _filterStatus == status,
      onSelected: (_) {
        setState(() {
          _filterStatus = status;
        });
      },
    );
  }
}

// Summary Card
class _SummaryCard extends StatelessWidget {
  final String title;
  final int count;
  final Color color;
  final VoidCallback onTap;

  const _SummaryCard({
    required this.title,
    required this.count,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: color.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            children: [
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.black54,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Topic Card
class _AdminTopicTile extends StatelessWidget {
  final TopicModel topic;
  final VoidCallback onInspect;

  const _AdminTopicTile({
    required this.topic,
    required this.onInspect,
  });

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (topic.status) {
      ContentStatus.pending => (Colors.orange, 'PENDING'),
      ContentStatus.approved => (Colors.green, 'APPROVED'),
      ContentStatus.rejected => (Colors.red, 'REJECTED'),
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        title: Text(
          topic.title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(
            '${topic.discipline} • '
            '${topic.difficulty.toUpperCase()} • '
            '${topic.flashcards.length} flashcards',
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right),
          ],
        ),
        onTap: onInspect,
      ),
    );
  }
}
