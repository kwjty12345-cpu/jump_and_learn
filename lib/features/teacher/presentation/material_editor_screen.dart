import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/models/app_models.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/arcade_widgets.dart';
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

  void _showToast(String message, {bool isError = false}) {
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

  Future<void> _openFlashcardDialog({int? editIndex}) async {
    final current = editIndex != null ? _flashcards[editIndex] : null;
    final result = await showDialog<FlashcardItem>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _FlashcardEditorDialog(existing: current),
    );

    if (result == null || !mounted) return;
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
      _showToast('Submitted for Admin approval (Status: Pending).');
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      _showToast('Failed to save material: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  InputDecoration _fieldDecoration(
    AppTokens tokens, {
    required String hintText,
  }) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: BorderSide(color: color, width: 2.0),
        );

    return InputDecoration(
      hintText: hintText,
      filled: true,
      fillColor: tokens.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border(tokens.line),
      enabledBorder: border(tokens.line),
      focusedBorder: border(tokens.outline),
      errorBorder: border(tokens.error),
      focusedErrorBorder: border(tokens.error),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final isEdit = widget.existingTopic != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final bool isDesktop = width >= 860;
        final bool isMobile = width < 600;
        const double maxWidth = 820.0;
        final double horizontalPadding =
            isDesktop ? 28.0 : (isMobile ? 16.0 : 24.0);

        return Scaffold(
          backgroundColor: tokens.bg,
          bottomNavigationBar: SafeArea(
            top: false,
            child: Container(
              decoration: BoxDecoration(
                color: tokens.surface,
                border: Border(
                  top: BorderSide(color: tokens.outline, width: 2.0),
                ),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: 12,
              ),
              child: Center(
                heightFactor: 1.0,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: maxWidth),
                  child: Row(
                    children: [
                      if (!isMobile) ...[
                        Expanded(
                          flex: 4,
                          child: ArcadeButton(
                            label: 'Cancel',
                            variant: ArcadeButtonVariant.secondary,
                            height: 50,
                            onPressed: _isSaving
                                ? null
                                : () => Navigator.of(context).pop(),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        flex: 8,
                        child: ArcadeButton(
                          label: isEdit
                              ? 'Save & Resubmit for Approval'
                              : 'Submit Material for Approval',
                          height: 50,
                          leadingIcon: Icons.publish_rounded,
                          loading: _isSaving,
                          onPressed: _isSaving ? null : _saveMaterial,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _EditorTopBar(
                  maxWidth: maxWidth,
                  horizontalPadding: horizontalPadding,
                  isDesktop: isDesktop,
                  isMobile: isMobile,
                  backLabel: 'Back to studio',
                  onBackTap: () => Navigator.of(context).pop(),
                ),
                Expanded(
                  child: Form(
                    key: _formKey,
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        isMobile ? 16 : 22,
                        horizontalPadding,
                        28,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: maxWidth),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                isEdit ? 'EDIT MATERIAL' : 'NEW MATERIAL',
                                style: textTheme.labelSmall?.copyWith(
                                  color: tokens.textMuted,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isEdit
                                    ? 'Edit Study Material'
                                    : 'Create Study Material',
                                style: textTheme.displaySmall?.copyWith(
                                  fontSize: isMobile ? 25 : 30,
                                  color: tokens.text,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.s16),

                              if (isEdit) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: tokens.sunSoft,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: tokens.outline,
                                      width: 1.8,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Symbols.info_rounded,
                                        weight: 600,
                                        size: 19,
                                        color: tokens.ink,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          'Saving edits resets this material to Pending until an Admin re-approves it.',
                                          style: textTheme.bodySmall?.copyWith(
                                            color: tokens.ink,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.s16),
                              ],

                              // Card 1: Topic Details
                              _EditorSectionCard(
                                kicker: 'STEP 1',
                                title: 'Topic Details',
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Topic Title',
                                      style: textTheme.labelMedium?.copyWith(
                                        color: tokens.text,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    TextFormField(
                                      controller: _titleController,
                                      enabled: !_isSaving,
                                      style: textTheme.bodyLarge?.copyWith(
                                        color: tokens.text,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      decoration: _fieldDecoration(
                                        tokens,
                                        hintText:
                                            'e.g., Sorting Algorithms & Big-O',
                                      ),
                                      validator: (v) =>
                                          (v == null || v.trim().isEmpty)
                                              ? 'Title is required'
                                              : null,
                                    ),
                                    const SizedBox(height: AppSpacing.s16),
                                    if (isMobile) ...[
                                      _buildDisciplineField(tokens, textTheme),
                                      const SizedBox(height: AppSpacing.s16),
                                      _buildDifficultyField(tokens, textTheme),
                                    ] else
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            flex: 5,
                                            child: _buildDisciplineField(
                                              tokens,
                                              textTheme,
                                            ),
                                          ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            flex: 6,
                                            child: _buildDifficultyField(
                                              tokens,
                                              textTheme,
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: AppSpacing.s16),

                              // Card 2: Warm-Up Summary Notes
                              _EditorSectionCard(
                                kicker: 'STEP 2',
                                title: 'Warm-Up Summary Notes',
                                subtitle:
                                    'Displayed during the 3-minute warm-up. Supports # headings, - bullet lists, and **bold**.',
                                child: TextFormField(
                                  controller: _summaryController,
                                  enabled: !_isSaving,
                                  maxLines: 7,
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: tokens.text,
                                    height: 1.5,
                                  ),
                                  decoration: _fieldDecoration(
                                    tokens,
                                    hintText:
                                        '# Key Concepts\n- **Stack**: LIFO (Last In, First Out)\n- **Queue**: FIFO (First In, First Out)',
                                  ),
                                  validator: (v) =>
                                      (v == null || v.trim().isEmpty)
                                          ? 'Summary notes are required'
                                          : null,
                                ),
                              ),

                              const SizedBox(height: AppSpacing.s16),

                              // Card 3: Warm-Up Flashcards
                              _EditorSectionCard(
                                kicker: 'STEP 3',
                                title: 'Warm-Up Flashcards',
                                subtitle: _flashcards.isEmpty
                                    ? 'Optional active-recall flip cards for students.'
                                    : (_flashcards.length == 1
                                        ? '1 flip card ready'
                                        : '${_flashcards.length} flip cards ready'),
                                trailing: Container(
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: tokens.sun,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: tokens.outline,
                                      width: 2.0,
                                    ),
                                    boxShadow: tokens.chipHardShadow,
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                    child: InkWell(
                                      onTap: _isSaving
                                          ? null
                                          : () => _openFlashcardDialog(),
                                      borderRadius: BorderRadius.circular(8),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Symbols.add_rounded,
                                              weight: 700,
                                              size: 18,
                                              color: tokens.ink,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              'Add Card',
                                              style: textTheme.bodySmall
                                                  ?.copyWith(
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
                                child: _flashcards.isEmpty
                                    ? Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(20),
                                        decoration: BoxDecoration(
                                          color: tokens.surfaceAlt,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: tokens.line,
                                            width: 1.5,
                                          ),
                                        ),
                                        child: Text(
                                          'No flashcards added yet. Tap "Add Card" to create study cards.',
                                          style: textTheme.bodySmall?.copyWith(
                                            color: tokens.textSecondary,
                                          ),
                                        ),
                                      )
                                    : Column(
                                        children: List<Widget>.generate(
                                          _flashcards.length,
                                          (index) {
                                            final card = _flashcards[index];
                                            return Padding(
                                              padding: EdgeInsets.only(
                                                bottom: index <
                                                        _flashcards.length - 1
                                                    ? 10
                                                    : 0,
                                              ),
                                              child: _EditableFlashcardRow(
                                                index: index + 1,
                                                card: card,
                                                isMobile: isMobile,
                                                onEdit: () =>
                                                    _openFlashcardDialog(
                                                  editIndex: index,
                                                ),
                                                onDelete: () => setState(
                                                  () => _flashcards
                                                      .removeAt(index),
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDisciplineField(AppTokens tokens, TextTheme textTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Discipline',
          style: textTheme.labelMedium?.copyWith(
            color: tokens.text,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(AppRadii.input),
            border: Border.all(color: tokens.line, width: 2.0),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedDiscipline,
              isExpanded: true,
              dropdownColor: tokens.surface,
              borderRadius: BorderRadius.circular(AppRadii.card),
              icon: Icon(
                Symbols.keyboard_arrow_down_rounded,
                color: tokens.textSecondary,
                size: 20,
              ),
              style: textTheme.bodyMedium?.copyWith(
                color: tokens.text,
                fontWeight: FontWeight.w600,
              ),
              items: _disciplines
                  .map(
                    (d) => DropdownMenuItem<String>(
                      value: d,
                      child: Text(d, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: _isSaving
                  ? null
                  : (v) {
                      if (v != null) setState(() => _selectedDiscipline = v);
                    },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDifficultyField(AppTokens tokens, TextTheme textTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Default Difficulty',
          style: textTheme.labelMedium?.copyWith(
            color: tokens.text,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        ArcadeSegmented<String>(
          height: 48,
          value: _selectedDifficulty,
          enabled: !_isSaving,
          onChanged: (v) => setState(() => _selectedDifficulty = v),
          options: const <ArcadeSegmentOption<String>>[
            ArcadeSegmentOption<String>(value: 'easy', label: 'Easy'),
            ArcadeSegmentOption<String>(value: 'medium', label: 'Medium'),
            ArcadeSegmentOption<String>(value: 'hard', label: 'Hard'),
          ],
        ),
      ],
    );
  }
}

class _EditorTopBar extends StatelessWidget {
  final double maxWidth;
  final double horizontalPadding;
  final bool isDesktop;
  final bool isMobile;
  final String backLabel;
  final VoidCallback onBackTap;

  const _EditorTopBar({
    required this.maxWidth,
    required this.horizontalPadding,
    required this.isDesktop,
    required this.isMobile,
    required this.backLabel,
    required this.onBackTap,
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
                  label: backLabel,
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
                                    backLabel,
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
                BrandWordmark(fontSize: isMobile ? 16 : 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EditorSectionCard extends StatelessWidget {
  final String kicker;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  const _EditorSectionCard({
    required this.kicker,
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: tokens.line, width: 2.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kicker,
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 11,
                        color: tokens.textMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      title,
                      style: textTheme.titleMedium?.copyWith(
                        fontSize: 18,
                        color: tokens.text,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        style: textTheme.bodySmall?.copyWith(
                          color: tokens.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 12),
                trailing!,
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.s16),
          child,
        ],
      ),
    );
  }
}

class _EditableFlashcardRow extends StatelessWidget {
  final int index;
  final FlashcardItem card;
  final bool isMobile;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _EditableFlashcardRow({
    required this.index,
    required this.card,
    required this.isMobile,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    Widget sideBlock(String tag, Color bg, String text) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: tokens.outline, width: 1.2),
            ),
            child: Text(
              tag,
              style: textTheme.labelSmall?.copyWith(
                fontSize: 10,
                color: tokens.ink,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            text,
            style: textTheme.bodyMedium?.copyWith(
              color: tokens.text,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.line, width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: isMobile
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      sideBlock(
                        'CARD $index · FRONT',
                        tokens.sunSoft,
                        card.front,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Divider(height: 1, color: tokens.line),
                      ),
                      sideBlock('BACK', tokens.limeSoft, card.back),
                    ],
                  )
                : IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: sideBlock(
                            'CARD $index · FRONT',
                            tokens.sunSoft,
                            card.front,
                          ),
                        ),
                        VerticalDivider(
                          width: 24,
                          thickness: 1,
                          color: tokens.line,
                        ),
                        Expanded(
                          child: sideBlock('BACK', tokens.limeSoft, card.back),
                        ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(width: 10),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _SmallIconButton(
                icon: Symbols.edit_rounded,
                tooltip: 'Edit card',
                onTap: onEdit,
              ),
              const SizedBox(height: 6),
              _SmallIconButton(
                icon: Icons.delete_outline_rounded,
                tooltip: 'Remove card',
                isDanger: true,
                onTap: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SmallIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool isDanger;
  final VoidCallback onTap;

  const _SmallIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.isDanger = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: isDanger ? tokens.tomatoSoft : tokens.surface,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isDanger ? tokens.error : tokens.line,
                width: 1.5,
              ),
            ),
            child: Icon(
              icon,
              size: 18,
              color: isDanger ? tokens.error : tokens.text,
            ),
          ),
        ),
      ),
    );
  }
}

class _FlashcardEditorDialog extends StatefulWidget {
  final FlashcardItem? existing;

  const _FlashcardEditorDialog({this.existing});

  @override
  State<_FlashcardEditorDialog> createState() => _FlashcardEditorDialogState();
}

class _FlashcardEditorDialogState extends State<_FlashcardEditorDialog> {
  late final TextEditingController _frontCtrl;
  late final TextEditingController _backCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _frontCtrl = TextEditingController(text: widget.existing?.front ?? '');
    _backCtrl = TextEditingController(text: widget.existing?.back ?? '');
  }

  @override
  void dispose() {
    _frontCtrl.dispose();
    _backCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final f = _frontCtrl.text.trim();
    final b = _backCtrl.text.trim();
    if (f.isEmpty || b.isEmpty) {
      setState(() => _error = 'Please fill in both Front and Back sides.');
      return;
    }
    Navigator.pop(context, FlashcardItem(front: f, back: b));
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
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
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
                isEdit ? 'Edit Flashcard' : 'Add Flashcard',
                style: textTheme.titleLarge?.copyWith(
                  color: tokens.text,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              if (_error != null) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                'Front (Term / Concept)',
                style: textTheme.labelMedium?.copyWith(
                  color: tokens.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _frontCtrl,
                autofocus: true,
                maxLines: 2,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                style: textTheme.bodyMedium?.copyWith(color: tokens.text),
                decoration: InputDecoration(
                  hintText: 'e.g., What principle does a Stack follow?',
                  filled: true,
                  fillColor: tokens.surface,
                  border: border(tokens.line),
                  enabledBorder: border(tokens.line),
                  focusedBorder: border(tokens.outline),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Back (Definition / Answer)',
                style: textTheme.labelMedium?.copyWith(
                  color: tokens.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _backCtrl,
                maxLines: 3,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                style: textTheme.bodyMedium?.copyWith(color: tokens.text),
                decoration: InputDecoration(
                  hintText: 'e.g., LIFO — Last In, First Out',
                  filled: true,
                  fillColor: tokens.surface,
                  border: border(tokens.line),
                  enabledBorder: border(tokens.line),
                  focusedBorder: border(tokens.outline),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: ArcadeButton(
                      label: 'Cancel',
                      variant: ArcadeButtonVariant.secondary,
                      height: 46,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ArcadeButton(
                      label: 'Save Card',
                      height: 46,
                      onPressed: _save,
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