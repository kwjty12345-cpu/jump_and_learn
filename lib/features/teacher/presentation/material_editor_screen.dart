import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/app_models.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/teacher_provider.dart';

class MaterialEditorScreen extends ConsumerStatefulWidget {
  final TopicModel? existingTopic;

  const MaterialEditorScreen({super.key, this.existingTopic});

  @override
  ConsumerState<MaterialEditorScreen> createState() =>
      _MaterialEditorScreenState();
}

class _MaterialEditorScreenState extends ConsumerState<MaterialEditorScreen> {
  static const List<String> _disciplines = [
    'Computer Science',
    'Business',
    'Engineering',
    'Mathematics',
  ];
  static const List<String> _difficulties = ['easy', 'medium', 'hard'];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _summaryController;
  late String _selectedDiscipline;
  late String _selectedDifficulty;
  late List<FlashcardItem> _flashcards;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingTopic;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _summaryController =
        TextEditingController(text: existing?.summaryMarkdown ?? '');
    _selectedDiscipline =
        (existing != null && _disciplines.contains(existing.discipline))
            ? existing.discipline
            : _disciplines.first;
    _selectedDifficulty =
        (existing != null && _difficulties.contains(existing.difficulty))
            ? existing.difficulty
            : 'medium';
    _flashcards = List<FlashcardItem>.from(existing?.flashcards ?? const []);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _summaryController.dispose();
    super.dispose();
  }

  Future<void> _openFlashcardDialog({int? editIndex}) async {
    final current = editIndex != null ? _flashcards[editIndex] : null;
    final frontCtrl = TextEditingController(text: current?.front ?? '');
    final backCtrl = TextEditingController(text: current?.back ?? '');

    final result = await showDialog<FlashcardItem>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(editIndex == null ? 'Add Flashcard' : 'Edit Flashcard'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: frontCtrl,
                decoration: const InputDecoration(
                  labelText: 'Front (Term / Concept)',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: backCtrl,
                decoration: const InputDecoration(
                  labelText: 'Back (Definition / Explanation)',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final f = frontCtrl.text.trim();
              final b = backCtrl.text.trim();
              if (f.isEmpty || b.isEmpty) return;
              Navigator.pop(dialogContext, FlashcardItem(front: f, back: b));
            },
            child: const Text('Save Card'),
          ),
        ],
      ),
    );

    frontCtrl.dispose();
    backCtrl.dispose();

    if (result == null) return;
    setState(() {
      if (editIndex == null) {
        _flashcards.add(result);
      } else {
        _flashcards[editIndex] = result;
      }
    });
  }

  Future<void> _saveMaterial() async {
    if (!_formKey.currentState!.validate()) return;
    final profile = ref.read(currentUserProfileProvider).value;
    if (profile == null) return;

    setState(() => _isSaving = true);
    try {
      await ref.read(teacherMaterialRepositoryProvider).saveTopic(
            existingTopicId: widget.existingTopic?.id,
            teacherUid: profile.uid,
            discipline: _selectedDiscipline,
            title: _titleController.text,
            difficulty: _selectedDifficulty,
            summaryMarkdown: _summaryController.text,
            flashcards: _flashcards,
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Submitted for Admin approval (Status: Pending).'),
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save material: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existingTopic != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Material' : 'Create New Material'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (isEdit)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.amber.shade300),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline, color: Colors.orange),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Saving edits resets this material to Pending until '
                            'an Admin re-approves it.',
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                DropdownButtonFormField<String>(
                  initialValue: _selectedDiscipline,
                  decoration: const InputDecoration(
                    labelText: 'Discipline',
                    border: OutlineInputBorder(),
                  ),
                  items: _disciplines
                      .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedDiscipline = v);
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Topic Title',
                    hintText: 'e.g., Sorting Algorithms & Big-O',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Title is required' : null,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _selectedDifficulty,
                  decoration: const InputDecoration(
                    labelText: 'Default Difficulty',
                    border: OutlineInputBorder(),
                  ),
                  items: _difficulties
                      .map(
                        (d) => DropdownMenuItem(
                          value: d,
                          child: Text(d.toUpperCase()),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedDifficulty = v);
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _summaryController,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Warm-Up Summary Notes',
                    hintText:
                        'Key concepts students study during the 3-minute warm-up phase...',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Summary notes are required'
                      : null,
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Warm-Up Flashcards (${_flashcards.length})',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => _openFlashcardDialog(),
                      icon: const Icon(Icons.add),
                      label: const Text('Add Card'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_flashcards.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'No flashcards added yet. Tap "Add Card" to create study cards.',
                      style: TextStyle(color: Colors.black54),
                    ),
                  )
                else
                  ...List.generate(_flashcards.length, (index) {
                    final card = _flashcards[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text(
                          card.front,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          card.back,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () =>
                                  _openFlashcardDialog(editIndex: index),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.red,
                              ),
                              onPressed: () =>
                                  setState(() => _flashcards.removeAt(index)),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 28),
                FilledButton.icon(
                  onPressed: _isSaving ? null : _saveMaterial,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFF06292),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.publish),
                  label: Text(
                    isEdit
                        ? 'Save & Resubmit for Approval'
                        : 'Submit Material for Approval',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}