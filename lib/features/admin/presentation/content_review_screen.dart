import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/app_models.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/admin_provider.dart';

class ContentReviewScreen extends ConsumerStatefulWidget {
  final TopicModel topic;

  const ContentReviewScreen({super.key, required this.topic});

  @override
  ConsumerState<ContentReviewScreen> createState() =>
      _ContentReviewScreenState();
}

class _ContentReviewScreenState extends ConsumerState<ContentReviewScreen> {
  bool _isSubmitting = false;

  Future<void> _approve() async {
    final admin = ref.read(currentUserProfileProvider).value;
    if (admin == null) return;

    setState(() => _isSubmitting = true);
    try {
      await ref.read(adminReviewRepositoryProvider).approveTopic(
            topicId: widget.topic.id,
            adminUid: admin.uid,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Approved! Students can now play this topic.'),
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Approve failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _reject() async {
    final admin = ref.read(currentUserProfileProvider).value;
    if (admin == null) return;

    final noteCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject Material'),
        content: SizedBox(
          width: 420,
          child: TextField(
            controller: noteCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Reason for rejection (shown to Teacher)',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              final text = noteCtrl.text.trim();
              if (text.isEmpty) return;
              Navigator.pop(dialogContext, text);
            },
            child: const Text('Confirm Reject'),
          ),
        ],
      ),
    );
    noteCtrl.dispose();

    if (reason == null || !mounted) return;
    setState(() => _isSubmitting = true);
    try {
      await ref.read(adminReviewRepositoryProvider).rejectTopic(
            topicId: widget.topic.id,
            adminUid: admin.uid,
            reviewNote: reason,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Material rejected with feedback.')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reject failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topic = widget.topic;
    final questionsAsync = ref.watch(adminTopicQuestionsProvider(topic.id));

    return Scaffold(
      appBar: AppBar(title: const Text('Inspect Teacher Submission')),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Colors.grey.shade200)),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isSubmitting ? null : _reject,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.close),
                  label: const Text('Reject'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _isSubmitting ? null : _approve,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.green.shade600,
                    padding: const EdgeInsets.symmetric(vertical: 14),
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
              Text(
                topic.title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  Chip(label: Text(topic.discipline)),
                  Chip(label: Text(topic.difficulty.toUpperCase())),
                  Chip(label: Text('Status: ${topic.status.name.toUpperCase()}')),
                ],
              ),
              const SizedBox(height: 20),
              const Text(
                'Summary Notes',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Text(
                  topic.summaryMarkdown.isEmpty
                      ? '(No summary provided)'
                      : topic.summaryMarkdown,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Flashcards (${topic.flashcards.length})',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              if (topic.flashcards.isEmpty)
                const Text(
                  'No flashcards attached.',
                  style: TextStyle(color: Colors.black54),
                )
              else
                ...topic.flashcards.map(
                  (c) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(
                        c.front,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(c.back),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              const Text(
                'Quiz Questions',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              questionsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text('Failed to load questions: $e'),
                data: (questions) {
                  if (questions.isEmpty) {
                    return const Text(
                      'No quiz questions attached yet.',
                      style: TextStyle(color: Colors.black54),
                    );
                  }
                  return Column(
                    children: List.generate(questions.length, (i) {
                      final q = questions[i];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Q${i + 1}. ${q.prompt}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              ...List.generate(q.options.length, (optIdx) {
                                final isCorrect = optIdx == q.correctIndex;
                                return Text(
                                  '${String.fromCharCode(65 + optIdx)}. ${q.options[optIdx]}'
                                  '${isCorrect ? '  ✓' : ''}',
                                  style: TextStyle(
                                    color: isCorrect
                                        ? Colors.green.shade800
                                        : Colors.black87,
                                    fontWeight: isCorrect
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                );
                              }),
                              if (q.explanation.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Explanation: ${q.explanation}',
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
                    }),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}