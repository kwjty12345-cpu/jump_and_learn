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

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  ContentStatus? _filterStatus = ContentStatus.pending;
  bool _isSeeding = false;

  Future<void> _runSeeder() async {
    final profile = ref.read(currentUserProfileProvider).value;
    if (profile == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Import Demo Seed Data'),
        content: const Text(
          'Upload demo topics, flashcards, and quiz questions from '
          'assets/seed_data/seed_data.json as APPROVED?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Import Now'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isSeeding = true);
    try {
      await FirestoreSeeder.uploadSeedData(adminUid: profile.uid);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Demo seed data uploaded as APPROVED.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Seeder failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSeeding = false);
    }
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
                    child: CircularProgressIndicator(strokeWidth: 2),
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
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Failed to load moderation queue:\n$e'),
              ),
            ),
            data: (allTopics) {
              final pendingCount = allTopics
                  .where((t) => t.status == ContentStatus.pending)
                  .length;
              final approvedCount = allTopics
                  .where((t) => t.status == ContentStatus.approved)
                  .length;
              final rejectedCount = allTopics
                  .where((t) => t.status == ContentStatus.rejected)
                  .length;

              final visibleTopics = _filterStatus == null
                  ? allTopics
                  : allTopics.where((t) => t.status == _filterStatus).toList();

              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Row(
                    children: [
                      _SummaryCard(
                        title: 'Pending',
                        count: pendingCount,
                        color: Colors.orange,
                        onTap: () => setState(
                          () => _filterStatus = ContentStatus.pending,
                        ),
                      ),
                      const SizedBox(width: 12),
                      _SummaryCard(
                        title: 'Approved',
                        count: approvedCount,
                        color: Colors.green,
                        onTap: () => setState(
                          () => _filterStatus = ContentStatus.approved,
                        ),
                      ),
                      const SizedBox(width: 12),
                      _SummaryCard(
                        title: 'Rejected',
                        count: rejectedCount,
                        color: Colors.red,
                        onTap: () => setState(
                          () => _filterStatus = ContentStatus.rejected,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Pending'),
                        selected: _filterStatus == ContentStatus.pending,
                        onSelected: (_) => setState(
                          () => _filterStatus = ContentStatus.pending,
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('Approved'),
                        selected: _filterStatus == ContentStatus.approved,
                        onSelected: (_) => setState(
                          () => _filterStatus = ContentStatus.approved,
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('Rejected'),
                        selected: _filterStatus == ContentStatus.rejected,
                        onSelected: (_) => setState(
                          () => _filterStatus = ContentStatus.rejected,
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('All'),
                        selected: _filterStatus == null,
                        onSelected: (_) => setState(() => _filterStatus = null),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (visibleTopics.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(36),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: const Center(
                        child: Text(
                          'No materials in this category.',
                          style: TextStyle(color: Colors.black54),
                        ),
                      ),
                    )
                  else
                    ...visibleTopics.map(
                      (topic) => _AdminTopicTile(
                        topic: topic,
                        onInspect: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ContentReviewScreen(topic: topic),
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
}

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
            border: Border.all(color: color.withValues(alpha: 0.35)),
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
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        title: Text(
          topic.title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '${topic.discipline} • ${topic.difficulty.toUpperCase()} • '
          '${topic.flashcards.length} flashcards',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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