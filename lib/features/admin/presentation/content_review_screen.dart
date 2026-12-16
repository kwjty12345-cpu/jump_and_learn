import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/constants/app_enums.dart';
import '../../../core/models/app_models.dart';
import '../../../core/motion.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/arcade_widgets.dart';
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

class _ContentReviewScreenState extends ConsumerState<ContentReviewScreen> {
  bool _isSubmitting = false;
  String _searchQuery = '';

  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasSearch => _searchQuery.trim().isNotEmpty;

  bool _matches(String value) {
    return value.toLowerCase().contains(_searchQuery.trim().toLowerCase());
  }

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

  Future<void> _approve() async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _ApproveConfirmDialog(topicTitle: widget.topic.title),
    );

    if (confirmed != true || !mounted) return;

    final admin = ref.read(currentUserProfileProvider).value;
    if (admin == null) {
      _showToast('Unable to identify admin account.', isError: true);
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      await ref.read(adminReviewRepositoryProvider).approveTopic(
            topicId: widget.topic.id,
            adminUid: admin.uid,
          );

      if (!mounted) return;
      _showToast('Approved! Students can now access this topic.');
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      _showToast('Approve failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _reject() async {
    final reason = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _RejectReasonDialog(topicTitle: widget.topic.title),
    );

    if (reason == null || !mounted) return;

    final admin = ref.read(currentUserProfileProvider).value;
    if (admin == null) {
      _showToast('Unable to identify admin account.', isError: true);
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      await ref.read(adminReviewRepositoryProvider).rejectTopic(
            topicId: widget.topic.id,
            adminUid: admin.uid,
            reviewNote: reason,
          );

      if (!mounted) return;
      _showToast('Material rejected and feedback saved.');
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      _showToast('Reject failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final topic = widget.topic;
    final questionsAsync = ref.watch(adminTopicQuestionsProvider(topic.id));

    final notesMatch = !_hasSearch || _matches(topic.summaryMarkdown);
    final filteredFlashcards = topic.flashcards.where((card) {
      return !_hasSearch || _matches(card.front) || _matches(card.back);
    }).toList();

    final (Color statusBg, Color statusBorder, String statusLabel) =
        switch (topic.status) {
      ContentStatus.pending => (tokens.sunSoft, tokens.outline, 'Pending'),
      ContentStatus.approved => (tokens.limeSoft, tokens.outline, 'Approved'),
      ContentStatus.rejected => (tokens.tomatoSoft, tokens.error, 'Rejected'),
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final bool isDesktop = width >= 860;
        final bool isMobile = width < 600;
        const double maxWidth = 920.0;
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
                      Expanded(
                        child: _RejectOutlinedButton(
                          loading: _isSubmitting,
                          onPressed: _isSubmitting ? null : _reject,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: isMobile ? 1 : 2,
                        child: _ApproveTactileButton(
                          loading: _isSubmitting,
                          onPressed: _isSubmitting ? null : _approve,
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
                _ReviewTopBar(
                  maxWidth: maxWidth,
                  horizontalPadding: horizontalPadding,
                  isDesktop: isDesktop,
                  isMobile: isMobile,
                  statusLabel: statusLabel,
                  statusBg: statusBg,
                  statusBorder: statusBorder,
                  isRejected: topic.status == ContentStatus.rejected,
                  onBackTap: () => Navigator.of(context).pop(),
                ),
                Expanded(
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
                            // Topic overview focal card
                            Container(
                              padding: EdgeInsets.all(isMobile ? 18 : 22),
                              decoration: BoxDecoration(
                                color: tokens.surface,
                                borderRadius:
                                    BorderRadius.circular(AppRadii.panel),
                                border: Border.all(
                                  color: tokens.outline,
                                  width: 2.0,
                                ),
                                boxShadow: tokens.hardShadow,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'SUBMISSION REVIEW',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: tokens.textMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    topic.title,
                                    style: textTheme.headlineMedium?.copyWith(
                                      fontSize: isMobile ? 22 : 26,
                                      color: tokens.text,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      _MetaPill(
                                        icon: Symbols.category_rounded,
                                        label: topic.discipline,
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: tokens.difficultySoftColor(
                                            topic.difficulty,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            AppRadii.pill,
                                          ),
                                          border: Border.all(
                                            color: tokens.outline,
                                            width: 1.5,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            StarRating(
                                              filledStars:
                                                  _starsFor(topic.difficulty),
                                              fillColor: tokens.difficultyColor(
                                                topic.difficulty,
                                              ),
                                              size: 13,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              _titleCase(topic.difficulty),
                                              style:
                                                  textTheme.bodySmall?.copyWith(
                                                fontSize: 12,
                                                color: tokens.ink,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      _MetaPill(
                                        icon: Symbols.style_rounded,
                                        label: topic.flashcards.length == 1
                                            ? '1 flashcard'
                                            : '${topic.flashcards.length} flashcards',
                                      ),
                                      if (questionsAsync.value != null)
                                        _MetaPill(
                                          icon: Symbols.quiz_rounded,
                                          label:
                                              questionsAsync.value!.length == 1
                                                  ? '1 question'
                                                  : '${questionsAsync.value!.length} questions',
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: AppSpacing.s16),

                            // Filter within submission
                            ArcadeInput(
                              controller: _searchController,
                              height: 46,
                              hintText:
                                  'Search inside notes, flashcards, or questions…',
                              prefixIcon: Symbols.search_rounded,
                              onChanged: (value) =>
                                  setState(() => _searchQuery = value),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear search',
                                      icon: Icon(
                                        Symbols.close_rounded,
                                        size: 18,
                                        color: tokens.textSecondary,
                                      ),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _searchQuery = '');
                                      },
                                    )
                                  : null,
                            ),

                            const SizedBox(height: AppSpacing.s16),

                            // 1. Notes section
                            _ReviewAccordionCard(
                              icon: Symbols.menu_book_rounded,
                              title: 'Summary Notes',
                              subtitle: 'Study sheet shown during warm-up',
                              initiallyExpanded: true,
                              child: notesMatch &&
                                      topic.summaryMarkdown.trim().isNotEmpty
                                  ? _LightweightMarkdownView(
                                      markdown: topic.summaryMarkdown,
                                    )
                                  : Text(
                                      _hasSearch
                                          ? 'No matching notes found.'
                                          : 'No summary notes provided.',
                                      style: textTheme.bodyMedium?.copyWith(
                                        color: tokens.textMuted,
                                      ),
                                    ),
                            ),

                            const SizedBox(height: AppSpacing.s12),

                            // 2. Flashcards section
                            _ReviewAccordionCard(
                              icon: Symbols.style_rounded,
                              title: 'Flashcards',
                              subtitle: _hasSearch
                                  ? '${filteredFlashcards.length} matching / ${topic.flashcards.length} total'
                                  : (topic.flashcards.length == 1
                                      ? '1 study card'
                                      : '${topic.flashcards.length} study cards'),
                              initiallyExpanded: true,
                              child: filteredFlashcards.isEmpty
                                  ? Text(
                                      _hasSearch
                                          ? 'No matching flashcards found.'
                                          : 'No flashcards added to this topic.',
                                      style: textTheme.bodyMedium?.copyWith(
                                        color: tokens.textMuted,
                                      ),
                                    )
                                  : Column(
                                      children: List<Widget>.generate(
                                        filteredFlashcards.length,
                                        (i) => Padding(
                                          padding: EdgeInsets.only(
                                            bottom:
                                                i < filteredFlashcards.length - 1
                                                    ? 10
                                                    : 0,
                                          ),
                                          child: _FlashcardReviewItem(
                                            index: i + 1,
                                            card: filteredFlashcards[i],
                                            isMobile: isMobile,
                                          ),
                                        ),
                                      ),
                                    ),
                            ),

                            const SizedBox(height: AppSpacing.s12),

                            // 3. Quiz questions section
                            _ReviewAccordionCard(
                              icon: Symbols.quiz_rounded,
                              title: 'Quiz Questions',
                              subtitle: questionsAsync.when(
                                loading: () => 'Loading questions…',
                                error: (_, _) => 'Error loading questions',
                                data: (qs) => qs.length == 1
                                    ? '1 checkpoint question'
                                    : '${qs.length} checkpoint questions',
                              ),
                              initiallyExpanded: true,
                              child: questionsAsync.when(
                                loading: () => const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(16),
                                    child: CircularProgressIndicator(),
                                  ),
                                ),
                                error: (e, _) => Text(
                                  'Failed to load questions: $e',
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: tokens.error,
                                  ),
                                ),
                                data: (questions) {
                                  final filteredQuestions = questions.where((q) {
                                    return !_hasSearch ||
                                        _matches(q.prompt) ||
                                        q.options.any(_matches) ||
                                        _matches(q.explanation);
                                  }).toList();

                                  if (filteredQuestions.isEmpty) {
                                    return Text(
                                      _hasSearch
                                          ? 'No matching quiz questions found.'
                                          : 'No quiz questions submitted yet.',
                                      style: textTheme.bodyMedium?.copyWith(
                                        color: tokens.textMuted,
                                      ),
                                    );
                                  }

                                  return Column(
                                    children: List<Widget>.generate(
                                      filteredQuestions.length,
                                      (i) => Padding(
                                        padding: EdgeInsets.only(
                                          bottom:
                                              i < filteredQuestions.length - 1
                                                  ? 12
                                                  : 0,
                                        ),
                                        child: _QuestionReviewItem(
                                          number: i + 1,
                                          question: filteredQuestions[i],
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
}

class _ReviewTopBar extends StatelessWidget {
  final double maxWidth;
  final double horizontalPadding;
  final bool isDesktop;
  final bool isMobile;
  final String statusLabel;
  final Color statusBg;
  final Color statusBorder;
  final bool isRejected;
  final VoidCallback onBackTap;

  const _ReviewTopBar({
    required this.maxWidth,
    required this.horizontalPadding,
    required this.isDesktop,
    required this.isMobile,
    required this.statusLabel,
    required this.statusBg,
    required this.statusBorder,
    required this.isRejected,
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
                  label: 'Back to queue',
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
                                    'Back to queue',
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    border: Border.all(color: statusBorder, width: 1.5),
                  ),
                  child: Text(
                    statusLabel,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                      color: isRejected ? tokens.error : tokens.ink,
                      fontWeight: FontWeight.w700,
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

class _MetaPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetaPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: tokens.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: tokens.line, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, weight: 500, size: 15, color: tokens.textSecondary),
          const SizedBox(width: 5),
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(
              fontSize: 12,
              color: tokens.text,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewAccordionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool initiallyExpanded;
  final Widget child;

  const _ReviewAccordionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.initiallyExpanded,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: tokens.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: BorderSide(color: tokens.line, width: 2.0),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          iconColor: tokens.text,
          collapsedIconColor: tokens.textSecondary,
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: tokens.surfaceAlt,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tokens.line, width: 1.5),
            ),
            child: Icon(icon, weight: 600, size: 19, color: tokens.text),
          ),
          title: Text(
            title,
            style: textTheme.titleMedium?.copyWith(
              color: tokens.text,
              fontWeight: FontWeight.w800,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: textTheme.bodySmall?.copyWith(
              color: tokens.textSecondary,
            ),
          ),
          children: [
            Divider(height: 1, thickness: 1, color: tokens.line),
            const SizedBox(height: 14),
            Align(alignment: Alignment.centerLeft, child: child),
          ],
        ),
      ),
    );
  }
}

class _FlashcardReviewItem extends StatelessWidget {
  final int index;
  final FlashcardItem card;
  final bool isMobile;

  const _FlashcardReviewItem({
    required this.index,
    required this.card,
    required this.isMobile,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    Widget sideBlock(String tag, Color tagBg, String body) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: tagBg,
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
            body,
            style: textTheme.bodyMedium?.copyWith(
              color: tokens.text,
              fontWeight: FontWeight.w600,
              height: 1.45,
            ),
          ),
        ],
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.line, width: 1.5),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                sideBlock('CARD $index · FRONT', tokens.sunSoft, card.front),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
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
                  VerticalDivider(width: 24, thickness: 1, color: tokens.line),
                  Expanded(
                    child: sideBlock('BACK', tokens.limeSoft, card.back),
                  ),
                ],
              ),
            ),
    );
  }
}

class _QuestionReviewItem extends StatelessWidget {
  final int number;
  final QuestionModel question;

  const _QuestionReviewItem({
    required this.number,
    required this.question,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tokens.line, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Q$number. ${question.prompt}',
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
                color: isCorrect ? tokens.limeSoft : tokens.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isCorrect ? tokens.outline : tokens.line,
                  width: isCorrect ? 1.8 : 1.3,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isCorrect ? tokens.lime : tokens.surfaceAlt,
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
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tokens.surface,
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

class _LightweightMarkdownView extends StatelessWidget {
  final String markdown;

  const _LightweightMarkdownView({required this.markdown});

  List<InlineSpan> _parseInline(String line, TextStyle base, AppTokens tokens) {
    final List<InlineSpan> spans = <InlineSpan>[];
    final RegExp pattern = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`)');
    int lastEnd = 0;

    for (final match in pattern.allMatches(line)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: line.substring(lastEnd, match.start)));
      }
      final token = match.group(0)!;
      if (token.startsWith('**') && token.endsWith('**')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: base.copyWith(
              fontWeight: FontWeight.w700,
              color: tokens.text,
            ),
          ),
        );
      } else if (token.startsWith('`') && token.endsWith('`')) {
        spans.add(
          TextSpan(
            text: ' ${token.substring(1, token.length - 1)} ',
            style: base.copyWith(
              fontWeight: FontWeight.w600,
              backgroundColor: tokens.surfaceAlt,
              color: tokens.text,
            ),
          ),
        );
      }
      lastEnd = match.end;
    }

    if (lastEnd < line.length) {
      spans.add(TextSpan(text: line.substring(lastEnd)));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final TextStyle bodyStyle = (textTheme.bodyMedium ?? const TextStyle())
        .copyWith(color: tokens.textSecondary, height: 1.55);

    final lines = markdown.replaceAll('\r\n', '\n').split('\n');
    final List<Widget> blocks = <Widget>[];

    for (final raw in lines) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) {
        blocks.add(const SizedBox(height: 6));
        continue;
      }
      if (trimmed.startsWith('### ')) {
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Text(
              trimmed.substring(4).trim(),
              style: textTheme.labelLarge?.copyWith(
                color: tokens.text,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );
      } else if (trimmed.startsWith('## ')) {
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 4),
            child: Text(
              trimmed.substring(3).trim(),
              style: textTheme.titleMedium?.copyWith(
                color: tokens.text,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );
      } else if (trimmed.startsWith('# ')) {
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 8),
            child: Text(
              trimmed.substring(2).trim(),
              style: textTheme.titleLarge?.copyWith(
                color: tokens.text,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        );
      } else if (trimmed.startsWith('- ') || trimmed.startsWith('* ')) {
        final content = trimmed.substring(2).trim();
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8, right: 10),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: tokens.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: bodyStyle,
                      children: _parseInline(content, bodyStyle, tokens),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text.rich(
              TextSpan(
                style: bodyStyle,
                children: _parseInline(trimmed, bodyStyle, tokens),
              ),
            ),
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks,
    );
  }
}

class _RejectOutlinedButton extends StatelessWidget {
  final bool loading;
  final VoidCallback? onPressed;

  const _RejectOutlinedButton({
    required this.loading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: 'Reject submission',
      child: Material(
        color: tokens.tomatoSoft,
        borderRadius: BorderRadius.circular(AppRadii.button),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppRadii.button),
          child: Container(
            height: 50,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.button),
              border: Border.all(color: tokens.error, width: 2.0),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (loading)
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      valueColor: AlwaysStoppedAnimation<Color>(tokens.error),
                    ),
                  )
                else ...[
                  Icon(
                    Symbols.close_rounded,
                    weight: 700,
                    size: 19,
                    color: tokens.error,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Reject',
                    style: textTheme.labelLarge?.copyWith(
                      color: tokens.error,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ApproveTactileButton extends StatefulWidget {
  final bool loading;
  final VoidCallback? onPressed;

  const _ApproveTactileButton({
    required this.loading,
    required this.onPressed,
  });

  @override
  State<_ApproveTactileButton> createState() => _ApproveTactileButtonState();
}

class _ApproveTactileButtonState extends State<_ApproveTactileButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final bool enabled = !widget.loading && widget.onPressed != null;
    final bool depressed = _pressed && enabled;

    return Semantics(
      button: true,
      enabled: enabled,
      label: 'Approve and publish submission',
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: enabled
              ? (_) {
                  setState(() => _pressed = false);
                  HapticFeedback.selectionClick();
                  widget.onPressed?.call();
                }
              : null,
          onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: AnimatedContainer(
              duration: reduceMotion
                  ? AppMotion.reducedMotionFade
                  : AppMotion.buttonPressDuration,
              transform: Matrix4.translationValues(
                0,
                (depressed && !reduceMotion) ? 4.0 : 0.0,
                0,
              ),
              height: 50,
              decoration: BoxDecoration(
                color: enabled || widget.loading
                    ? tokens.lime
                    : tokens.surfaceAlt,
                borderRadius: BorderRadius.circular(AppRadii.button),
                border: Border.all(
                  color: enabled || widget.loading
                      ? tokens.outline
                      : tokens.line,
                  width: 2.0,
                ),
                boxShadow: (enabled || widget.loading) && !depressed
                    ? tokens.buttonShadow
                    : const <BoxShadow>[],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.loading)
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor: AlwaysStoppedAnimation<Color>(tokens.ink),
                      ),
                    )
                  else ...[
                    Icon(
                      Symbols.check_rounded,
                      weight: 700,
                      size: 20,
                      color: tokens.ink,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Approve & Publish',
                      style: textTheme.labelLarge?.copyWith(
                        color: tokens.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ApproveConfirmDialog extends StatelessWidget {
  final String topicTitle;

  const _ApproveConfirmDialog({required this.topicTitle});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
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
                'Approve & Publish?',
                style: textTheme.titleLarge?.copyWith(
                  color: tokens.text,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Publish "$topicTitle" so students can immediately play this stage in the lobby?',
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
                    child: _ApproveTactileButton(
                      loading: false,
                      onPressed: () => Navigator.pop(context, true),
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

class _RejectReasonDialog extends StatefulWidget {
  final String topicTitle;

  const _RejectReasonDialog({required this.topicTitle});

  @override
  State<_RejectReasonDialog> createState() => _RejectReasonDialogState();
}

class _RejectReasonDialogState extends State<_RejectReasonDialog> {
  final TextEditingController _noteCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _noteCtrl.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Please enter a rejection reason.');
      return;
    }
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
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
                'Reject Material',
                style: textTheme.titleLarge?.copyWith(
                  color: tokens.text,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Explain what needs to be improved in "${widget.topicTitle}".',
                style: textTheme.bodySmall?.copyWith(
                  color: tokens.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              TextField(
                controller: _noteCtrl,
                maxLines: 4,
                autofocus: true,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                style: textTheme.bodyMedium?.copyWith(color: tokens.text),
                decoration: InputDecoration(
                  hintText: 'e.g. Clarify question 3 options or add summary notes…',
                  filled: true,
                  fillColor: tokens.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.input),
                    borderSide: BorderSide(
                      color: _error != null ? tokens.error : tokens.line,
                      width: 2.0,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.input),
                    borderSide: BorderSide(
                      color: _error != null ? tokens.error : tokens.line,
                      width: 2.0,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.input),
                    borderSide: BorderSide(
                      color: _error != null ? tokens.error : tokens.outline,
                      width: 2.0,
                    ),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: textTheme.bodySmall?.copyWith(
                    color: tokens.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.s20),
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
                    child: _RejectOutlinedButton(
                      loading: false,
                      onPressed: _submit,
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