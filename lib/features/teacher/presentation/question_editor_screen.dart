import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/app_models.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/teacher_provider.dart';

class QuestionEditorScreen extends ConsumerStatefulWidget {
  final TopicModel topic;

  const QuestionEditorScreen({super.key, required this.topic});

  @override
  ConsumerState<QuestionEditorScreen> createState() =>
      _QuestionEditorScreenState();
}

class _QuestionEditorScreenState extends ConsumerState<QuestionEditorScreen> {
  static const Color _pink = Color(0xFFF06292);
  static const Color _darkPink = Color(0xFFDB3975);

  String _difficultyFilter = 'all';

  Future<void> _openQuestionDialog({QuestionModel? existing}) async {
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
    String difficulty = existing?.difficulty ?? widget.topic.difficulty;
    bool isSaving = false;
    int addedCount = 0;

    final result = await showDialog<int>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            Future<void> submit({required bool addAnother}) async {
              final prompt = promptCtrl.text.trim();
              final options = optionCtrls.map((c) => c.text.trim()).toList();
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

              setModalState(() => isSaving = true);
              try {
                await ref
                    .read(teacherMaterialRepositoryProvider)
                    .saveQuestion(
                      topicId: widget.topic.id,
                      teacherUid: profile.uid,
                      existingQuestionId: existing?.id,
                      prompt: prompt,
                      options: options,
                      correctIndex: correctIndex,
                      difficulty: difficulty,
                      explanation: explanationCtrl.text,
                    );
                addedCount++;

                if (addAnother && existing == null) {
                  promptCtrl.clear();
                  for (final c in optionCtrls) {
                    c.clear();
                  }
                  explanationCtrl.clear();
                  setModalState(() {
                    correctIndex = 0;
                    isSaving = false;
                  });
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        content: Text('Saved! Ready for the next question.'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  }
                } else if (dialogContext.mounted) {
                  Navigator.pop(dialogContext, addedCount);
                }
              } catch (e) {
                setModalState(() => isSaving = false);
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text('Save failed: $e')),
                  );
                }
              }
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  Icon(
                    existing == null ? Icons.add_circle_outline : Icons.edit_note,
                    color: _darkPink,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    existing == null
                        ? 'Add Quiz Question'
                        : 'Edit Quiz Question',
                  ),
                ],
              ),
              content: SizedBox(
                width: 500,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: promptCtrl,
                        enabled: !isSaving,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: 'Question Prompt',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        key: ValueKey('diff_$difficulty'),
                        initialValue: difficulty,
                        decoration: InputDecoration(
                          labelText: 'Difficulty',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: const ['easy', 'medium', 'hard']
                            .map(
                              (d) => DropdownMenuItem(
                                value: d,
                                child: Text(d.toUpperCase()),
                              ),
                            )
                            .toList(),
                        onChanged: isSaving
                            ? null
                            : (v) {
                                if (v != null) {
                                  setModalState(() => difficulty = v);
                                }
                              },
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Options (tap letter chip to mark the correct answer):',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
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
                                label: Text(
                                  letter,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.black87,
                                  ),
                                ),
                                selected: isSelected,
                                selectedColor: Colors.green.shade600,
                                onSelected: isSaving
                                    ? null
                                    : (_) =>
                                        setModalState(() => correctIndex = i),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: optionCtrls[i],
                                  enabled: !isSaving,
                                  decoration: InputDecoration(
                                    labelText: 'Option $letter',
                                    isDense: true,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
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
                        enabled: !isSaving,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText: 'Answer Explanation (optional)',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.pop(dialogContext, addedCount),
                  child: const Text('Close'),
                ),
                if (existing == null)
                  OutlinedButton(
                    onPressed:
                        isSaving ? null : () => submit(addAnother: true),
                    child: const Text('Save & Add Another'),
                  ),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: _pink),
                  onPressed:
                      isSaving ? null : () => submit(addAnother: false),
                  child: Text(isSaving ? 'Saving...' : 'Save Question'),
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

    if ((result ?? 0) > 0 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saved $result question(s). Topic status reset to Pending review.',
          ),
        ),
      );
    }
  }

  Future<void> _deleteQuestion(QuestionModel q) async {
    try {
      await ref.read(teacherMaterialRepositoryProvider).deleteQuestion(
            topicId: widget.topic.id,
            questionId: q.id,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Question deleted.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final questionsAsync =
        ref.watch(teacherTopicQuestionsProvider(widget.topic.id));

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8FA),
      appBar: AppBar(
        title: Text('Questions · ${widget.topic.title}'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _pink,
        foregroundColor: Colors.white,
        onPressed: () => _openQuestionDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Question'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: questionsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error loading questions: $e')),
            data: (questions) {
              final filtered = _difficultyFilter == 'all'
                  ? questions
                  : questions
                      .where((q) => q.difficulty == _difficultyFilter)
                      .toList();

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  // Summary & filter bar
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFF8BBD0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.quiz_outlined, color: _darkPink),
                            const SizedBox(width: 8),
                            Text(
                              'Total Questions: ${questions.length}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              widget.topic.discipline,
                              style: const TextStyle(
                                color: Colors.black54,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          children: ['all', 'easy', 'medium', 'hard'].map((d) {
                            return ChoiceChip(
                              label: Text(d.toUpperCase()),
                              selected: _difficultyFilter == d,
                              selectedColor: const Color(0xFFFCE4EC),
                              onSelected: (_) =>
                                  setState(() => _difficultyFilter = d),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (filtered.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(36),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: const Column(
                        children: [
                          Icon(
                            Icons.help_outline_rounded,
                            size: 44,
                            color: Colors.black38,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'No questions match this filter.',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Tap "Add Question" below to create checkpoint challenges.',
                            textAlign: TextAlign.center,
                            style:
                                TextStyle(color: Colors.black54, fontSize: 13),
                          ),
                        ],
                      ),
                    )
                  else
                    ...List.generate(filtered.length, (index) {
                      final q = filtered[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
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
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFCE4EC),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      'Q${index + 1} · ${q.difficulty.toUpperCase()}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: _darkPink,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    tooltip: 'Edit question',
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () =>
                                        _openQuestionDialog(existing: q),
                                  ),
                                  IconButton(
                                    tooltip: 'Delete question',
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: Colors.red,
                                    ),
                                    onPressed: () => _deleteQuestion(q),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                q.prompt,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15.5,
                                ),
                              ),
                              const SizedBox(height: 10),
                              ...List.generate(q.options.length, (optIdx) {
                                final isCorrect = optIdx == q.correctIndex;
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 6),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isCorrect
                                        ? Colors.green.shade50
                                        : Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isCorrect
                                          ? Colors.green.shade300
                                          : Colors.grey.shade200,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        isCorrect
                                            ? Icons.check_circle_rounded
                                            : Icons.radio_button_unchecked,
                                        size: 17,
                                        color: isCorrect
                                            ? Colors.green.shade700
                                            : Colors.grey,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '${String.fromCharCode(65 + optIdx)}. ${q.options[optIdx]}',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: isCorrect
                                                ? FontWeight.w600
                                                : FontWeight.normal,
                                            color: isCorrect
                                                ? Colors.green.shade900
                                                : Colors.black87,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                              if (q.explanation.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Explanation: ${q.explanation}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Colors.black54,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}