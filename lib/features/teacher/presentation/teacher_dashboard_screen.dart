
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_enums.dart';
import '../../../core/models/app_models.dart';
import '../../../core/router/app_router.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/teacher_provider.dart';
import 'material_editor_screen.dart';
import 'question_editor_screen.dart';

class TeacherDashboardScreen extends ConsumerStatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  ConsumerState<TeacherDashboardScreen> createState() =>
      _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState
    extends ConsumerState<TeacherDashboardScreen> {
  ContentStatus? _selectedStatus;
  String? _selectedDiscipline;

  static const Color _pink = Color(0xFFF06292);

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    TopicModel topic,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Material'),
        content: Text(
          'Delete "${topic.title}" and all its quiz questions? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(teacherMaterialRepositoryProvider).deleteTopic(topic.id);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Material deleted.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete: $e')),
        );
      }
    }
  }

  Widget _buildStatusChip(String label, ContentStatus? status) {
    final selected = _selectedStatus == status;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: _pink.withValues(alpha: 0.15),
      onSelected: (_) {
        setState(() {
          _selectedStatus = status;
        });
      },
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Container(
      padding: const EdgeInsets.all(36),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Icon(icon, size: 48, color: Colors.black38),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black54),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentUserProfileProvider).value;
    final topicsAsync = ref.watch(teacherTopicsProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8FA),
      appBar: AppBar(
        title: const Text('Teacher Studio'),
        actions: [
          IconButton(
            tooltip: 'Profile',
            icon: const Icon(Icons.person_outline),
            onPressed: () => context.push(AppRoutes.profile),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _pink,
        foregroundColor: Colors.white,
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const MaterialEditorScreen(),
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('New Material'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: topicsAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(),
            ),
            error: (e, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Error loading your materials:\n$e'),
              ),
            ),
            data: (topics) {
              final pendingCount = topics
                  .where((t) => t.status == ContentStatus.pending)
                  .length;

              final approvedCount = topics
                  .where((t) => t.status == ContentStatus.approved)
                  .length;

              final rejectedCount = topics
                  .where((t) => t.status == ContentStatus.rejected)
                  .length;

              final disciplines = topics
                  .map((topic) => topic.discipline)
                  .toSet()
                  .toList()
                ..sort();

              final filteredTopics = topics.where((topic) {
                final matchesStatus = _selectedStatus == null ||
                    topic.status == _selectedStatus;

                final matchesDiscipline = _selectedDiscipline == null ||
                    topic.discipline == _selectedDiscipline;

                return matchesStatus && matchesDiscipline;
              }).toList();

              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
                children: [
                  // Welcome banner and material statistics
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFFF06292),
                          Color(0xFFEC407A),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Welcome, ${profile?.displayName ?? 'Teacher'}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Publish study notes, flashcards, and quiz questions. '
                          'Admin approval is required before students can play.',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            _StatPill(
                              label: 'Pending',
                              count: pendingCount,
                            ),
                            const SizedBox(width: 10),
                            _StatPill(
                              label: 'Approved',
                              count: approvedCount,
                            ),
                            const SizedBox(width: 10),
                            _StatPill(
                              label: 'Rejected',
                              count: rejectedCount,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Status filters
                  const Text(
                    'Filter by status',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      _buildStatusChip('All', null),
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
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Discipline filters
                  if (disciplines.isNotEmpty) ...[
                    const Text(
                      'Filter by discipline',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        ChoiceChip(
                          label: const Text('All disciplines'),
                          selected: _selectedDiscipline == null,
                          selectedColor: _pink.withValues(alpha: 0.15),
                          onSelected: (_) {
                            setState(() {
                              _selectedDiscipline = null;
                            });
                          },
                        ),
                        ...disciplines.map(
                          (discipline) => ChoiceChip(
                            label: Text(discipline),
                            selected: _selectedDiscipline == discipline,
                            selectedColor: _pink.withValues(alpha: 0.15),
                            onSelected: (_) {
                              setState(() {
                                _selectedDiscipline = discipline;
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 16),

                  // Material list and empty states
                  if (topics.isEmpty)
                    _buildEmptyState(
                      icon: Icons.library_books_outlined,
                      title: 'No materials created yet',
                      message:
                          'Tap "New Material" below to author your first topic, '
                          'flashcards, and quiz questions.',
                    )
                  else if (filteredTopics.isEmpty)
                    _buildEmptyState(
                      icon: Icons.search_off_outlined,
                      title: 'No matching materials',
                      message:
                          'There are no materials matching your selected filters. '
                          'Try changing your status or discipline.',
                    )
                  else ...[
                    Text(
                      '${filteredTopics.length} '
                      '${filteredTopics.length == 1 ? 'material' : 'materials'}',
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.black54,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...filteredTopics.map(
                      (topic) => _TeacherTopicCard(
                        topic: topic,
                        onEditMaterial: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => MaterialEditorScreen(
                                existingTopic: topic,
                              ),
                            ),
                          );
                        },
                        onManageQuestions: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => QuestionEditorScreen(
                                topic: topic,
                              ),
                            ),
                          );
                        },
                        onDelete: topic.status == ContentStatus.approved
                            ? null
                            : () => _confirmDelete(context, ref, topic),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final int count;

  const _StatPill({
    required this.label,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: 10,
          horizontal: 12,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TeacherTopicCard extends StatelessWidget {
  final TopicModel topic;
  final VoidCallback onEditMaterial;
  final VoidCallback onManageQuestions;
  final VoidCallback? onDelete;

  const _TeacherTopicCard({
    required this.topic,
    required this.onEditMaterial,
    required this.onManageQuestions,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final (badgeColor, badgeBg, badgeText) = switch (topic.status) {
      ContentStatus.approved => (
          Colors.green.shade800,
          Colors.green.shade50,
          'APPROVED',
        ),
      ContentStatus.rejected => (
          Colors.red.shade800,
          Colors.red.shade50,
          'REJECTED',
        ),
      ContentStatus.pending => (
          Colors.orange.shade800,
          Colors.orange.shade50,
          'PENDING REVIEW',
        ),
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    topic.title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(
                      color: badgeColor,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${topic.discipline} • ${topic.difficulty.toUpperCase()} • '
              '${topic.flashcards.length} flashcards',
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 13,
              ),
            ),
            if (topic.status == ContentStatus.rejected &&
                topic.reviewNote != null &&
                topic.reviewNote!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.feedback_outlined,
                      size: 18,
                      color: Colors.red.shade700,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Admin feedback: ${topic.reviewNote}',
                        style: TextStyle(
                          color: Colors.red.shade900,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: onEditMaterial,
                  icon: const Icon(Icons.edit_note, size: 18),
                  label: const Text('Notes & Flashcards'),
                ),
                FilledButton.tonalIcon(
                  onPressed: onManageQuestions,
                  icon: const Icon(Icons.quiz_outlined, size: 18),
                  label: const Text('Quiz Questions'),
                ),
                if (onDelete != null)
                  IconButton(
                    tooltip: 'Delete material',
                    onPressed: onDelete,
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Colors.red,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
