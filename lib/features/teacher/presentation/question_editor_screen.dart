import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/models/app_models.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/arcade_widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/teacher_provider.dart';

class QuestionEditorScreen extends ConsumerWidget {
  final TopicModel topic;

  const QuestionEditorScreen({super.key, required this.topic});

  void _showToast(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    final tokens = context.tokens;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: isError ? tokens.error : tokens.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.input),
          ),
          content: Text(
            message,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: tokens.surface,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
      );
  }

  Future<void> _openQuestionDialog(
    BuildContext context,
    WidgetRef ref, {
    QuestionModel? existing,
  }) async {
    final profile = ref.read(currentUserProfileProvider).value;
    if (profile == null) return;

    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _QuestionEditorDialog(
        topic: topic,
        teacherUid: profile.uid,
        existing: existing,
      ),
    );

    if (saved == true && context.mounted) {
      _showToast(context, 'Question saved. Topic status set to Pending review.');
    }
  }

  Future<void> _confirmAndDeleteQuestion(
    BuildContext context,
    WidgetRef ref,
    QuestionModel q,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => const _DeleteQuestionDialog(),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(teacherMaterialRepositoryProvider).deleteQuestion(
            topicId: topic.id,
            questionId: q.id,
          );
      if (context.mounted) {
        _showToast(context, 'Question deleted.');
      }
    } catch (e) {
      if (context.mounted) {
        _showToast(context, 'Delete failed: $e', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final questionsAsync = ref.watch(teacherTopicQuestionsProvider(topic.id));

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final bool isDesktop = width >= 860;
        final bool isMobile = width < 600;
        const double maxWidth = 860.0;
        final double horizontalPadding =
            isDesktop ? 28.0 : (isMobile ? 16.0 : 24.0);

        return Scaffold(
          backgroundColor: tokens.bg,
          body: SafeArea(
            child: Column(
              children: [
                _QuestionTopBar(
                  maxWidth: maxWidth,
                  horizontalPadding: horizontalPadding,
                  isDesktop: isDesktop,
                  isMobile: isMobile,
                  onBackTap: () => Navigator.of(context).pop(),
                  onAddTap: () => _openQuestionDialog(context, ref),
                ),
                Expanded(
                  child: questionsAsync.when(
                    loading: () => SingleChildScrollView(
                      padding: EdgeInsets.all(horizontalPadding),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: maxWidth),
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SkeletonBox(height: 36, width: 220),
                              SizedBox(height: 16),
                              SkeletonBox(height: 160, borderRadius: 16),
                              SizedBox(height: 12),
                              SkeletonBox(height: 160, borderRadius: 16),
                            ],
                          ),
                        ),
                      ),
                    ),
                    error: (e, _) => Center(
                      child: Padding(
                        padding: EdgeInsets.all(horizontalPadding),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: ArcadeEmptyState(
                            icon: Symbols.error_rounded,
                            isError: true,
                            title: 'Error loading questions',
                            subtitle: '$e',
                            actionLabel: 'Retry',
                            onAction: () => ref.invalidate(
                              teacherTopicQuestionsProvider(topic.id),
                            ),
                          ),
                        ),
                      ),
                    ),
                    data: (questions) {
                      return SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          isMobile ? 16 : 22,
                          horizontalPadding,
                          32,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: maxWidth),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'QUIZ QUESTION BANK',
                                            style:
                                                textTheme.labelSmall?.copyWith(
                                              color: tokens.textMuted,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            topic.title,
                                            style: textTheme.displaySmall
                                                ?.copyWith(
                                              fontSize: isMobile ? 24 : 28,
                                              color: tokens.text,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: tokens.surfaceAlt,
                                        borderRadius: BorderRadius.circular(
                                          AppRadii.pill,
                                        ),
                                        border: Border.all(
                                          color: tokens.line,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Text(
                                        questions.length == 1
                                            ? '1 question'
                                            : '${questions.length} questions',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: tokens.textSecondary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.s16),

                                if (questions.isEmpty)
                                  ArcadeEmptyState(
                                    icon: Symbols.quiz_rounded,
                                    title: 'No quiz questions yet',
                                    subtitle:
                                        'Add checkpoint questions so students can test their understanding while jumping.',
                                    actionLabel: 'Add Question',
                                    onAction: () =>
                                        _openQuestionDialog(context, ref),
                                  )
                                else
                                  ...List<Widget>.generate(
                                    questions.length,
                                    (index) {
                                      final q = questions[index];
                                      return Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 12),
                                        child: _QuestionBankCard(
                                          number: index + 1,
                                          question: q,
                                          onEdit: () => _openQuestionDialog(
                                            context,
                                            ref,
                                            existing: q,
                                          ),
                                          onDelete: () =>
                                              _confirmAndDeleteQuestion(
                                            context,
                                            ref,
                                            q,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _QuestionTopBar extends StatelessWidget {
  final double maxWidth;
  final double horizontalPadding;
  final bool isDesktop;
  final bool isMobile;
  final VoidCallback onBackTap;
  final VoidCallback onAddTap;

  const _QuestionTopBar({
    required this.maxWidth,
    required this.horizontalPadding,
    required this.isDesktop,
    required this.isMobile,
    required this.onBackTap,
    required this.onAddTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      height: isMobile ? 56 : 64,
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border(bottom: BorderSide(color: tokens.outline, width: 2.0)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Row(
              children: [
                Semantics(
                  button: true,
                  label: 'Back to studio',
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onBackTap,
                      borderRadius: BorderRadius.circular(12),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          widthFactor: 1.0,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: tokens.surfaceAlt,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: tokens.outline,
                                    width: 2.0,
                                  ),
                                ),
                                child: Icon(
                                  Symbols.arrow_back_rounded,
                                  weight: 600,
                                  size: 18,
                                  color: tokens.text,
                                ),
                              ),
                              if (isDesktop) ...[
                                const SizedBox(width: 10),
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: Text(
                                    'Back to studio',
                                    style: textTheme.labelMedium?.copyWith(
                                      color: tokens.text,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  height: 40,
                  decoration: BoxDecoration(
                    color: tokens.primary,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: tokens.outline, width: 2.0),
                    boxShadow: tokens.chipHardShadow,
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onAddTap();
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: isMobile ? 12 : 14,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Symbols.add_rounded,
                              weight: 700,
                              size: 19,
                              color: tokens.ink,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Add Question',
                              style: textTheme.bodySmall?.copyWith(
                                color: tokens.ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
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

class _QuestionBankCard extends StatelessWidget {
  final int number;
  final QuestionModel question;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _QuestionBankCard({
    required this.number,
    required this.question,
    required this.onEdit,
    required this.onDelete,
  });

  String _titleCase(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Medium';
    return '${trimmed[0].toUpperCase()}${trimmed.substring(1).toLowerCase()}';
  }

  int _starsFor(String diff) {
    return switch (diff.toLowerCase()) {
      'easy' => 1,
      'hard' => 3,
      _ => 2,
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: tokens.line, width: 2.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: tokens.sun,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: tokens.outline, width: 1.6),
                ),
                child: Text(
                  'Q$number',
                  style: textTheme.bodySmall?.copyWith(
                    color: tokens.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: tokens.difficultySoftColor(question.difficulty),
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(color: tokens.outline, width: 1.4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    StarRating(
                      filledStars: _starsFor(question.difficulty),
                      fillColor: tokens.difficultyColor(question.difficulty),
                      size: 13,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _titleCase(question.difficulty),
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        color: tokens.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Tooltip(
                message: 'Edit question',
                child: Material(
                  color: tokens.surfaceAlt,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    onTap: onEdit,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: tokens.line, width: 1.5),
                      ),
                      child: Icon(
                        Symbols.edit_rounded,
                        size: 18,
                        color: tokens.text,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: 'Delete question',
                child: Material(
                  color: tokens.tomatoSoft,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    onTap: onDelete,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: tokens.error, width: 1.5),
                      ),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: tokens.error,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            question.prompt,
            style: textTheme.bodyLarge?.copyWith(
              color: tokens.text,
              fontWeight: FontWeight.w800,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          ...List<Widget>.generate(question.options.length, (optIdx) {
            final bool isCorrect = optIdx == question.correctIndex;
            final String letter = String.fromCharCode(65 + optIdx);

            return Container(
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: isCorrect ? tokens.limeSoft : tokens.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isCorrect ? tokens.outline : tokens.line,
                  width: isCorrect ? 1.8 : 1.3,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isCorrect ? tokens.lime : tokens.surface,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isCorrect ? tokens.outline : tokens.line,
                        width: 1.3,
                      ),
                    ),
                    child: Text(
                      letter,
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        color: isCorrect ? tokens.ink : tokens.textSecondary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      question.options[optIdx],
                      style: textTheme.bodyMedium?.copyWith(
                        color: tokens.text,
                        fontWeight:
                            isCorrect ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (isCorrect)
                    Icon(
                      Symbols.check_circle_rounded,
                      weight: 600,
                      size: 18,
                      color: tokens.success,
                    ),
                ],
              ),
            );
          }),
          if (question.explanation.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tokens.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: tokens.line, width: 1.2),
              ),
              child: Text.rich(
                TextSpan(
                  style: textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                    height: 1.45,
                  ),
                  children: [
                    TextSpan(
                      text: 'Explanation: ',
                      style: TextStyle(
                        color: tokens.text,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextSpan(text: question.explanation.trim()),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuestionEditorDialog extends ConsumerStatefulWidget {
  final TopicModel topic;
  final String teacherUid;
  final QuestionModel? existing;

  const _QuestionEditorDialog({
    required this.topic,
    required this.teacherUid,
    this.existing,
  });

  @override
  ConsumerState<_QuestionEditorDialog> createState() =>
      _QuestionEditorDialogState();
}

class _QuestionEditorDialogState extends ConsumerState<_QuestionEditorDialog> {
  late final TextEditingController _promptCtrl;
  late final List<TextEditingController> _optionCtrls;
  late final TextEditingController _explanationCtrl;
  late int _correctIndex;
  late String _difficulty;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _promptCtrl = TextEditingController(text: existing?.prompt ?? '');
    _optionCtrls = List<TextEditingController>.generate(
      4,
      (i) => TextEditingController(
        text: (existing != null && i < existing.options.length)
            ? existing.options[i]
            : '',
      ),
    );
    _explanationCtrl =
        TextEditingController(text: existing?.explanation ?? '');
    _correctIndex = existing?.correctIndex ?? 0;
    const allowed = ['easy', 'medium', 'hard'];
    final initialDiff = (existing?.difficulty ?? widget.topic.difficulty)
        .toLowerCase();
    _difficulty = allowed.contains(initialDiff) ? initialDiff : 'medium';
  }

  @override
  void dispose() {
    _promptCtrl.dispose();
    for (final c in _optionCtrls) {
      c.dispose();
    }
    _explanationCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final prompt = _promptCtrl.text.trim();
    final options = _optionCtrls.map((c) => c.text.trim()).toList();

    if (prompt.isEmpty || options.any((o) => o.isEmpty)) {
      setState(() => _error = 'Please fill in the question and all 4 options.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref.read(teacherMaterialRepositoryProvider).saveQuestion(
            topicId: widget.topic.id,
            teacherUid: widget.teacherUid,
            existingQuestionId: widget.existing?.id,
            prompt: prompt,
            options: options,
            correctIndex: _correctIndex,
            difficulty: _difficulty,
            explanation: _explanationCtrl.text,
          );
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Save failed: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final isEdit = widget.existing != null;

    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: BorderSide(color: color, width: 2.0),
        );

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(AppRadii.panel),
            border: Border.all(color: tokens.outline, width: 2.0),
            boxShadow: tokens.hardShadow,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isEdit ? 'Edit Quiz Question' : 'Add Quiz Question',
                style: textTheme.titleLarge?.copyWith(
                  color: tokens.text,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_error != null) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.tomatoSoft,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: tokens.error, width: 1.5),
                          ),
                          child: Text(
                            _error!,
                            style: textTheme.bodySmall?.copyWith(
                              color: tokens.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      Text(
                        'Question Prompt',
                        style: textTheme.labelMedium?.copyWith(
                          color: tokens.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _promptCtrl,
                        enabled: !_saving,
                        maxLines: 3,
                        onChanged: (_) {
                          if (_error != null) setState(() => _error = null);
                        },
                        style:
                            textTheme.bodyMedium?.copyWith(color: tokens.text),
                        decoration: InputDecoration(
                          hintText: 'Write a clear multiple-choice question…',
                          filled: true,
                          fillColor: tokens.surface,
                          border: border(tokens.line),
                          enabledBorder: border(tokens.line),
                          focusedBorder: border(tokens.outline),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Difficulty',
                        style: textTheme.labelMedium?.copyWith(
                          color: tokens.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ArcadeSegmented<String>(
                        height: 44,
                        value: _difficulty,
                        enabled: !_saving,
                        onChanged: (v) => setState(() => _difficulty = v),
                        options: const <ArcadeSegmentOption<String>>[
                          ArcadeSegmentOption<String>(
                            value: 'easy',
                            label: 'Easy',
                          ),
                          ArcadeSegmentOption<String>(
                            value: 'medium',
                            label: 'Medium',
                          ),
                          ArcadeSegmentOption<String>(
                            value: 'hard',
                            label: 'Hard',
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Options (tap A–D to mark the correct answer)',
                        style: textTheme.labelMedium?.copyWith(
                          color: tokens.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...List<Widget>.generate(4, (i) {
                        final letter = String.fromCharCode(65 + i);
                        final isSelected = _correctIndex == i;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Tooltip(
                                message: 'Mark $letter as correct',
                                child: Semantics(
                                  button: true,
                                  selected: isSelected,
                                  label: 'Option $letter correct answer',
                                  child: Material(
                                    color: isSelected
                                        ? tokens.lime
                                        : tokens.surfaceAlt,
                                    borderRadius: BorderRadius.circular(10),
                                    child: InkWell(
                                      onTap: _saving
                                          ? null
                                          : () {
                                              HapticFeedback.selectionClick();
                                              setState(() => _correctIndex = i);
                                            },
                                      borderRadius: BorderRadius.circular(10),
                                      child: Container(
                                        width: 44,
                                        height: 46,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: isSelected
                                                ? tokens.outline
                                                : tokens.line,
                                            width: 2.0,
                                          ),
                                        ),
                                        child: isSelected
                                            ? Icon(
                                                Symbols.check_rounded,
                                                weight: 700,
                                                size: 20,
                                                color: tokens.ink,
                                              )
                                            : Text(
                                                letter,
                                                style: textTheme.labelMedium
                                                    ?.copyWith(
                                                  color: tokens.text,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _optionCtrls[i],
                                  enabled: !_saving,
                                  onChanged: (_) {
                                    if (_error != null) {
                                      setState(() => _error = null);
                                    }
                                  },
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: tokens.text,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'Option $letter',
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 13,
                                    ),
                                    filled: true,
                                    fillColor: isSelected
                                        ? tokens.limeSoft
                                        : tokens.surface,
                                    border: border(
                                      isSelected
                                          ? tokens.outline
                                          : tokens.line,
                                    ),
                                    enabledBorder: border(
                                      isSelected
                                          ? tokens.outline
                                          : tokens.line,
                                    ),
                                    focusedBorder: border(tokens.outline),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 8),
                      Text(
                        'Answer Explanation (optional)',
                        style: textTheme.labelMedium?.copyWith(
                          color: tokens.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _explanationCtrl,
                        enabled: !_saving,
                        maxLines: 2,
                        style:
                            textTheme.bodyMedium?.copyWith(color: tokens.text),
                        decoration: InputDecoration(
                          hintText:
                              'Shown to students after they answer this question…',
                          filled: true,
                          fillColor: tokens.surface,
                          border: border(tokens.line),
                          enabledBorder: border(tokens.line),
                          focusedBorder: border(tokens.outline),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: ArcadeButton(
                      label: 'Cancel',
                      variant: ArcadeButtonVariant.secondary,
                      height: 46,
                      onPressed:
                          _saving ? null : () => Navigator.pop(context, false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ArcadeButton(
                      label: 'Save Question',
                      height: 46,
                      loading: _saving,
                      onPressed: _saving ? null : _save,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeleteQuestionDialog extends StatelessWidget {
  const _DeleteQuestionDialog();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(AppRadii.panel),
            border: Border.all(color: tokens.outline, width: 2.0),
            boxShadow: tokens.hardShadow,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Delete Question?',
                style: textTheme.titleLarge?.copyWith(
                  color: tokens.text,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Remove this quiz question from the topic? This cannot be undone.',
                style: textTheme.bodyMedium?.copyWith(
                  color: tokens.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.s24),
              Row(
                children: [
                  Expanded(
                    child: ArcadeButton(
                      label: 'Cancel',
                      variant: ArcadeButtonVariant.secondary,
                      height: 46,
                      onPressed: () => Navigator.pop(context, false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Material(
                      color: tokens.tomatoSoft,
                      borderRadius: BorderRadius.circular(AppRadii.button),
                      child: InkWell(
                        onTap: () => Navigator.pop(context, true),
                        borderRadius: BorderRadius.circular(AppRadii.button),
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            borderRadius:
                                BorderRadius.circular(AppRadii.button),
                            border: Border.all(
                              color: tokens.error,
                              width: 2.0,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Delete',
                            style: textTheme.labelLarge?.copyWith(
                              color: tokens.error,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}