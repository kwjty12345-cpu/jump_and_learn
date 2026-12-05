import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/app_models.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/teacher_provider.dart';

class QuestionEditorScreen extends ConsumerWidget {
  final TopicModel topic;

  const QuestionEditorScreen({super.key, required this.topic});

  Future<void> _openQuestionDialog(
    BuildContext context,
    WidgetRef ref, {
    QuestionModel? existing,
  }) async {
    final profile = ref.read(currentUserProfileProvider).value;
    if (profile == null) return;

    final promptCtrl = TextEditingController(text: existing?.prompt ?? '');
    final optionCtrls = List.generate(
      4,
      (i) => TextEditingController(
        text: (existing != null && i < existing.options.length)
            ? existing.options[i]
            : '',
      ),
    );
    final explanationCtrl =
        TextEditingController(text: existing?.explanation ?? '');
    int correctIndex = existing?.correctIndex ?? 0;
    String difficulty = existing?.difficulty ?? topic.difficulty;

    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              title: Text(
                existing == null ? 'Add Quiz Question' : 'Edit Quiz Question',
              ),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: promptCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Question Prompt',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: difficulty,
                        decoration: const InputDecoration(
                          labelText: 'Difficulty',
                          border: OutlineInputBorder(),
                        ),
                        items: const ['easy', 'medium', 'hard']
                            .map(
                              (d) => DropdownMenuItem(
                                value: d,
                                child: Text(d.toUpperCase()),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => difficulty = v);
                        },
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Options (tap letter chip to mark correct answer):',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...List.generate(4, (i) {
                        final letter = String.fromCharCode(65 + i);
                        final isSelected = correctIndex == i;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              ChoiceChip(
                                label: Text(letter),
                                selected: isSelected,
                                selectedColor: Colors.green.shade100,
                                onSelected: (_) =>
                                    setModalState(() => correctIndex = i),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: optionCtrls[i],
                                  decoration: InputDecoration(
                                    labelText: 'Option $letter',
                                    isDense: true,
                                    border: const OutlineInputBorder(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 8),
                      TextField(
                        controller: explanationCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Answer Explanation (optional)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    final prompt = promptCtrl.text.trim();
                    final options =
                        optionCtrls.map((c) => c.text.trim()).toList();
                    if (prompt.isEmpty || options.any((o) => o.isEmpty)) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Please fill in the question and all 4 options.',
                          ),
                        ),
                      );
                      return;
                    }

                    try {
                      await ref
                          .read(teacherMaterialRepositoryProvider)
                          .saveQuestion(
                            topicId: topic.id,
                            teacherUid: profile.uid,
                            existingQuestionId: existing?.id,
                            prompt: prompt,
                            options: options,
                            correctIndex: correctIndex,
                            difficulty: difficulty,
                            explanation: explanationCtrl.text,
                          );
                      if (dialogContext.mounted) {
                        Navigator.pop(dialogContext, true);
                      }
                    } catch (e) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text('Save failed: $e')),
                        );
                      }
                    }
                  },
                  child: const Text('Save Question'),
                ),
              ],
            );
          },
        );
      },
    );

    promptCtrl.dispose();
    for (final c in optionCtrls) {
      c.dispose();
    }
    explanationCtrl.dispose();

    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Question saved. Topic status set to Pending review.'),
        ),
      );
    }
  }

  Future<void> _deleteQuestion(
    BuildContext context,
    WidgetRef ref,
    QuestionModel q,
  ) async {
    try {
      await ref.read(teacherMaterialRepositoryProvider).deleteQuestion(
            topicId: topic.id,
            questionId: q.id,
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Question deleted.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final questionsAsync = ref.watch(teacherTopicQuestionsProvider(topic.id));

    return Scaffold(
      appBar: AppBar(
        title: Text('Questions · ${topic.title}'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFFF06292),
        foregroundColor: Colors.white,
        onPressed: () => _openQuestionDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add Question'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: questionsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error loading questions: $e')),
            data: (questions) {
              if (questions.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No quiz questions yet.\nTap "Add Question" to create checkpoint challenges.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54),
                    ),
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                itemCount: questions.length,
                itemBuilder: (context, index) {
                  final q = questions[index];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Chip(
                                label: Text(
                                  'Q${index + 1} · ${q.difficulty.toUpperCase()}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                              const Spacer(),
                              IconButton(
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => _openQuestionDialog(
                                  context,
                                  ref,
                                  existing: q,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.red,
                                ),
                                onPressed: () =>
                                    _deleteQuestion(context, ref, q),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            q.prompt,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...List.generate(q.options.length, (optIdx) {
                            final isCorrect = optIdx == q.correctIndex;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                children: [
                                  Icon(
                                    isCorrect
                                        ? Icons.check_circle
                                        : Icons.circle_outlined,
                                    size: 16,
                                    color:
                                        isCorrect ? Colors.green : Colors.grey,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      '${String.fromCharCode(65 + optIdx)}. ${q.options[optIdx]}',
                                      style: TextStyle(
                                        fontWeight: isCorrect
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                        color: isCorrect
                                            ? Colors.green.shade800
                                            : Colors.black87,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}