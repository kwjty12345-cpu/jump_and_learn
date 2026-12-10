import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/app_models.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/admin_provider.dart';

class ContentReviewScreen extends ConsumerStatefulWidget {
  final TopicModel topic;

  const ContentReviewScreen({
    super.key,
    required this.topic,
  });

  @override
  ConsumerState<ContentReviewScreen> createState() =>
      _ContentReviewScreenState();
}

class _ContentReviewScreenState
    extends ConsumerState<ContentReviewScreen> {
  bool _isSubmitting = false;
  String _searchQuery = '';

  final TextEditingController _searchController =
      TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasSearch => _searchQuery.trim().isNotEmpty;

  bool _matches(String value) {
    return value.toLowerCase().contains(
          _searchQuery.trim().toLowerCase(),
        );
  }

  // APPROVE CONFIRMATION
  Future<void> _approve() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm Approval'),
        content: Text(
          'Are you sure you want to approve '
          '"${widget.topic.title}"?\n\n'
          'Students will be able to access this topic '
          'after approval.',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.green,
            ),
            onPressed: () =>
                Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.check),
            label: const Text('Confirm Approve'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final admin = ref.read(currentUserProfileProvider).value;

    if (admin == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to identify admin account.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      await ref
          .read(adminReviewRepositoryProvider)
          .approveTopic(
            topicId: widget.topic.id,
            adminUid: admin.uid,
          );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Approved successfully! Students can now access this topic.',
          ),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );

      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Approve failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  // REJECT CONFIRMATION
  Future<void> _reject() async {
    final noteCtrl = TextEditingController();

    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject Material'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Please provide a reason for rejecting '
                'this submission.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: noteCtrl,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Reason for rejection',
                  hintText: 'Explain what needs to be improved...',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            onPressed: () {
              final text = noteCtrl.text.trim();

              if (text.isEmpty) {
                ScaffoldMessenger.of(dialogContext)
                    .showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Please enter a rejection reason.',
                    ),
                  ),
                );
                return;
              }

              Navigator.pop(dialogContext, text);
            },
            icon: const Icon(Icons.close),
            label: const Text('Confirm Reject'),
          ),
        ],
      ),
    );

    noteCtrl.dispose();

    if (reason == null || !mounted) return;

    final admin = ref.read(currentUserProfileProvider).value;

    if (admin == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to identify admin account.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      await ref
          .read(adminReviewRepositoryProvider)
          .rejectTopic(
            topicId: widget.topic.id,
            adminUid: admin.uid,
            reviewNote: reason,
          );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Material rejected successfully. Feedback has been saved.',
          ),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );

      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Reject failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final topic = widget.topic;

    final questionsAsync =
        ref.watch(adminTopicQuestionsProvider(topic.id));

    final notesMatch =
        !_hasSearch || _matches(topic.summaryMarkdown);

    final filteredFlashcards = topic.flashcards.where((card) {
      return !_hasSearch ||
          _matches(card.front) ||
          _matches(card.back);
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8FA),
      appBar: AppBar(
        title: const Text('Inspect Teacher Submission'),
      ),

      // BOTTOM ACTION BUTTONS
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(
              top: BorderSide(color: Colors.grey.shade200),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      _isSubmitting ? null : _reject,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                    ),
                  ),
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.close),
                  label: const Text('Reject'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed:
                      _isSubmitting ? null : _approve,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.green.shade600,
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                    ),
                  ),
                  icon: const Icon(Icons.check),
                  label: const Text('Approve & Publish'),
                ),
              ),
            ],
          ),
        ),
      ),

      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // TOPIC INFORMATION
              Text(
                topic.title,
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 10),

              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(
                    avatar: const Icon(
                      Icons.category_outlined,
                      size: 16,
                    ),
                    label: Text(topic.discipline),
                  ),
                  Chip(
                    label: Text(
                      topic.difficulty.toUpperCase(),
                    ),
                  ),
                  Chip(
                    label: Text(
                      'Status: ${topic.status.name.toUpperCase()}',
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // SEARCH BAR
              TextField(
                controller: _searchController,
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },
                decoration: InputDecoration(
                  hintText:
                      'Search notes, flashcards or questions...',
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
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // NOTES - COLLAPSIBLE
              Card(
                color: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: Colors.grey.shade200,
                  ),
                ),
                child: ExpansionTile(
                  initiallyExpanded: true,
                  leading: const Icon(
                    Icons.description_outlined,
                  ),
                  title: const Text(
                    'Notes',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: const Text('Topic summary'),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: notesMatch &&
                                topic.summaryMarkdown.isNotEmpty
                            ? Text(topic.summaryMarkdown)
                            : Text(
                                _hasSearch
                                    ? 'No matching notes found.'
                                    : 'No summary provided.',
                                style: const TextStyle(
                                  color: Colors.black54,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // FLASHCARDS - COLLAPSIBLE
              Card(
                color: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: Colors.grey.shade200,
                  ),
                ),
                child: ExpansionTile(
                  leading: const Icon(
                    Icons.style_outlined,
                  ),
                  title: const Text(
                    'Flashcards',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    '${filteredFlashcards.length} '
                    'matching / ${topic.flashcards.length} total',
                  ),
                  children: [
                    if (filteredFlashcards.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'No matching flashcards found.',
                          style: TextStyle(
                            color: Colors.black54,
                          ),
                        ),
                      )
                    else
                      ...filteredFlashcards.map(
                        (card) => Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          child: Card(
                            color: Colors.grey.shade50,
                            elevation: 0,
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'FRONT',
                                    style: TextStyle(
                                      color: Colors.blueGrey,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    card.front,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'BACK',
                                    style: TextStyle(
                                      color: Colors.blueGrey,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(card.back),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // QUESTIONS - COLLAPSIBLE
              Card(
                color: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: Colors.grey.shade200,
                  ),
                ),
                child: ExpansionTile(
                  leading: const Icon(
                    Icons.quiz_outlined,
                  ),
                  title: const Text(
                    'Questions',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: const Text(
                    'Quiz questions and answers',
                  ),
                  children: [
                    questionsAsync.when(
                      loading: () => const Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                      error: (e, _) => Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Failed to load questions: $e',
                        ),
                      ),
                      data: (questions) {
                        final filteredQuestions =
                            questions.where((question) {
                          return !_hasSearch ||
                              _matches(question.prompt) ||
                              question.options.any(_matches) ||
                              _matches(question.explanation);
                        }).toList();

                        if (filteredQuestions.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.all(20),
                            child: Text(
                              'No matching quiz questions found.',
                              style: TextStyle(
                                color: Colors.black54,
                              ),
                            ),
                          );
                        }

                        return Column(
                          children: List.generate(
                            filteredQuestions.length,
                            (i) {
                              final question =
                                  filteredQuestions[i];

                              return Padding(
                                padding: const EdgeInsets.all(12),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade50,
                                    borderRadius:
                                        BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Q${i + 1}. ${question.prompt}',
                                        style: const TextStyle(
                                          fontWeight:
                                              FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 12),

                                      ...List.generate(
                                        question.options.length,
                                        (optIdx) {
                                          final isCorrect =
                                              optIdx ==
                                                  question.correctIndex;

                                          return Padding(
                                            padding:
                                                const EdgeInsets.only(
                                              bottom: 6,
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    '${String.fromCharCode(65 + optIdx)}. '
                                                    '${question.options[optIdx]}',
                                                    style: TextStyle(
                                                      color: isCorrect
                                                          ? Colors.green.shade800
                                                          : Colors.black87,
                                                      fontWeight: isCorrect
                                                          ? FontWeight.bold
                                                          : FontWeight.normal,
                                                    ),
                                                  ),
                                                ),
                                                if (isCorrect)
                                                  const Icon(
                                                    Icons.check_circle,
                                                    color: Colors.green,
                                                    size: 18,
                                                  ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),

                                      if (question.explanation
                                          .isNotEmpty) ...[
                                        const Divider(height: 20),
                                        Text(
                                          'Explanation: ${question.explanation}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Colors.black54,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
