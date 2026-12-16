import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/motion.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/arcade_widgets.dart';
import '../../multiplayer/presentation/warmup_sync_overlay.dart';
import '../providers/warmup_provider.dart';
import 'countdown_banner.dart';
import 'flashcard_deck.dart';

class WarmupScreen extends ConsumerStatefulWidget {
  final String topicId;
  final void Function(int warmupTimeMs) onComplete;
  final VoidCallback onQuit;

  /// Multiplayer room code; null when playing solo.
  final String? roomCode;

  const WarmupScreen({
    super.key,
    required this.topicId,
    required this.onComplete,
    required this.onQuit,
    this.roomCode,
  });

  @override
  ConsumerState<WarmupScreen> createState() => _WarmupScreenState();
}

class _WarmupScreenState extends ConsumerState<WarmupScreen> {
  static const int _initialSeconds = 180;

  int remainingSeconds = _initialSeconds;
  Timer? timer;
  final Stopwatch stopwatch = Stopwatch();
  bool isPaused = false;
  int flashcardResetKey = 0;

  /// Locked warm-up duration (ms) in multiplayer while waiting for opponent sync.
  int? _lockedMultiplayerWarmupMs;

  void startTimer() {
    timer?.cancel();
    timer = Timer.periodic(
      const Duration(seconds: 1),
      (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        if (!isPaused && remainingSeconds > 0) {
          setState(() {
            remainingSeconds--;
          });
          if (remainingSeconds <= 0) {
            showTimeUpDialog();
          }
        } else if (remainingSeconds <= 0) {
          showTimeUpDialog();
        }
      },
    );
  }

  @override
  void initState() {
    super.initState();
    stopwatch.start();
    startTimer();
  }

  @override
  void dispose() {
    timer?.cancel();
    stopwatch.stop();
    super.dispose();
  }

  String get formattedTime {
    final minutes = remainingSeconds ~/ 60;
    final seconds = remainingSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String get studyTime {
    final totalSeconds = stopwatch.elapsedMilliseconds ~/ 1000;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  void _finishAndStartGame() {
    timer?.cancel();
    stopwatch.stop();
    final elapsedMs = stopwatch.elapsedMilliseconds;
    if (widget.roomCode != null) {
      setState(() => _lockedMultiplayerWarmupMs = elapsedMs);
    } else {
      widget.onComplete(elapsedMs);
    }
  }

  void showTimeUpDialog() {
    stopwatch.stop();
    timer?.cancel();

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _WarmupDialogShell(
          icon: Symbols.alarm_rounded,
          iconFill: context.tokens.sun,
          title: "Time's Up!",
          subtitle: 'The 3-minute warm-up session has ended.',
          usedTime: '03:00',
          remainingTime: '00:00',
          primaryLabel: 'Start Game',
          onPrimaryTap: () {
            Navigator.pop(dialogContext);
            _finishAndStartGame();
          },
          secondaryLabel: 'Study Again',
          onSecondaryTap: () {
            Navigator.pop(dialogContext);
            setState(() {
              remainingSeconds = _initialSeconds;
              isPaused = false;
              flashcardResetKey++;
            });
            stopwatch
              ..reset()
              ..start();
            startTimer();
          },
        );
      },
    );
  }

  void showWarmupCompleteDialog() {
    stopwatch.stop();
    setState(() {
      isPaused = true;
    });

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _WarmupDialogShell(
          icon: Symbols.check_circle_rounded,
          iconFill: context.tokens.lime,
          title: 'Ready to Jump?',
          subtitle: 'You finished studying early. Launch your run whenever you are set.',
          usedTime: studyTime,
          remainingTime: formattedTime,
          primaryLabel: 'Start Game',
          onPrimaryTap: () {
            Navigator.pop(dialogContext);
            _finishAndStartGame();
          },
          secondaryLabel: 'Keep Studying',
          onSecondaryTap: () {
            Navigator.pop(dialogContext);
            stopwatch.start();
            setState(() {
              isPaused = false;
            });
          },
          quitLabel: 'Quit to Lobby',
          onQuitTap: () {
            Navigator.pop(dialogContext);
            timer?.cancel();
            widget.onQuit();
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final topicAsync = ref.watch(warmupTopicProvider(widget.topicId));
    final topic = topicAsync.value;
    final String topicTitle =
        topic?.title.isNotEmpty == true ? topic!.title : 'Warm-Up Phase';
    final String notesText =
        (topic != null && topic.summaryMarkdown.trim().isNotEmpty)
            ? topic.summaryMarkdown
            : 'No summary notes available for this topic yet.';
    final double progress = remainingSeconds / _initialSeconds;
    final bool isUrgent = remainingSeconds <= 30;

    return Stack(
      fit: StackFit.expand,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final double width = constraints.maxWidth;
            final bool isDesktop = width >= 900;
            final bool isMobile = width < 600;
            final double horizontalPadding =
                isDesktop ? 24.0 : (isMobile ? 16.0 : 20.0);

            return Scaffold(
              backgroundColor: tokens.bg,
              bottomNavigationBar: _WarmupBottomBar(
                isDesktop: isDesktop,
                isMobile: isMobile,
                horizontalPadding: horizontalPadding,
                studyTime: studyTime,
                isMultiplayer: widget.roomCode != null,
                enabled: !topicAsync.isLoading,
                onReadyPressed: showWarmupCompleteDialog,
              ),
              body: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    _WarmupTopBar(
                      title: topicTitle,
                      isDesktop: isDesktop,
                      isMobile: isMobile,
                      horizontalPadding: horizontalPadding,
                      time: formattedTime,
                      progress: progress,
                      isUrgent: isUrgent,
                      onQuit: widget.onQuit,
                    ),
                    if (!isDesktop)
                      CountdownBanner(
                        time: formattedTime,
                        progress: progress,
                        isUrgent: isUrgent,
                        compact: false,
                      ),
                    Expanded(
                      child: topicAsync.when(
                        loading: () => _buildLoadingState(
                          isDesktop: isDesktop,
                          horizontalPadding: horizontalPadding,
                        ),
                        error: (_, _) => Center(
                          child: Padding(
                            padding: EdgeInsets.all(horizontalPadding),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 480),
                              child: ArcadeEmptyState(
                                icon: Symbols.error_rounded,
                                isError: true,
                                title: 'Unable to load study materials',
                                subtitle:
                                    'Please check your connection and try again.',
                                actionLabel: 'Retry',
                                onAction: () => ref.invalidate(
                                  warmupTopicProvider(widget.topicId),
                                ),
                              ),
                            ),
                          ),
                        ),
                        data: (loadedTopic) => _buildWorkspace(
                          context,
                          notesText: notesText,
                          flashcardDeck: FlashcardDeck(
                            key: ValueKey<int>(flashcardResetKey),
                            flashcards: loadedTopic?.flashcards ?? const [],
                            cardHeight: isDesktop ? 286 : 236,
                          ),
                          flashcardCount: loadedTopic?.flashcards.length ?? 0,
                          isDesktop: isDesktop,
                          horizontalPadding: horizontalPadding,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        if (widget.roomCode != null && _lockedMultiplayerWarmupMs != null)
          WarmupSyncOverlay(
            roomCode: widget.roomCode!,
            myWarmupTimeMs: _lockedMultiplayerWarmupMs!,
            onStartGameplay: () => widget.onComplete(
              _lockedMultiplayerWarmupMs!,
            ),
          ),
      ],
    );
  }

  Widget _buildWorkspace(
    BuildContext context, {
    required String notesText,
    required Widget flashcardDeck,
    required int flashcardCount,
    required bool isDesktop,
    required double horizontalPadding,
  }) {
    final bool reduceMotion = AppMotion.reduceMotion(context);

    final Widget notesColumn = _SectionFrame(
      icon: Symbols.menu_book_rounded,
      kicker: 'STUDY SHEET',
      title: 'Summary Notes',
      expandBody: isDesktop,
      child: _SummaryNotesCard(
        markdown: notesText,
        fixedHeight: isDesktop ? null : 240,
      ),
    );

    final Widget flashcardsColumn = _SectionFrame(
      icon: Symbols.style_rounded,
      kicker: 'ACTIVE RECALL',
      title: 'Flashcards',
      trailingText: flashcardCount == 1 ? '1 card' : '$flashcardCount cards',
      expandBody: false,
      child: flashcardDeck,
    );

    if (isDesktop) {
      final Widget desktopRow = Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              20,
              horizontalPadding,
              20,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 5, child: notesColumn),
                const SizedBox(width: AppSpacing.s24),
                Expanded(
                  flex: 7,
                  child: SingleChildScrollView(
                    child: flashcardsColumn,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      if (reduceMotion) return desktopRow;
      return desktopRow.animate().fadeIn(
            duration: AppMotion.pageEnterDuration,
            curve: Curves.easeOut,
          );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        16,
        horizontalPadding,
        24,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              notesColumn,
              const SizedBox(height: AppSpacing.s24),
              flashcardsColumn,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingState({
    required bool isDesktop,
    required double horizontalPadding,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: Padding(
          padding: EdgeInsets.all(horizontalPadding),
          child: isDesktop
              ? const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: SkeletonBox(height: 360, borderRadius: 20),
                    ),
                    SizedBox(width: 24),
                    Expanded(
                      flex: 7,
                      child: SkeletonBox(height: 290, borderRadius: 24),
                    ),
                  ],
                )
              : const Column(
                  children: [
                    SkeletonBox(height: 220, borderRadius: 20),
                    SizedBox(height: 20),
                    SkeletonBox(height: 230, borderRadius: 24),
                  ],
                ),
        ),
      ),
    );
  }
}

class _WarmupTopBar extends StatelessWidget {
  final String title;
  final bool isDesktop;
  final bool isMobile;
  final double horizontalPadding;
  final String time;
  final double progress;
  final bool isUrgent;
  final VoidCallback onQuit;

  const _WarmupTopBar({
    required this.title,
    required this.isDesktop,
    required this.isMobile,
    required this.horizontalPadding,
    required this.time,
    required this.progress,
    required this.isUrgent,
    required this.onQuit,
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
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Row(
              children: [
                Tooltip(
                  message: 'Exit warm-up',
                  child: Semantics(
                    button: true,
                    label: 'Exit warm-up',
                    child: Material(
                      color: tokens.surfaceAlt,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        onTap: onQuit,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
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
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!isMobile)
                        Text(
                          'WARM-UP PHASE',
                          style: textTheme.labelSmall?.copyWith(
                            fontSize: 11,
                            color: tokens.textMuted,
                          ),
                        ),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontSize: isMobile ? 16 : 18,
                          color: tokens.text,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isDesktop) ...[
                  const SizedBox(width: 16),
                  CountdownBanner(
                    time: time,
                    progress: progress,
                    isUrgent: isUrgent,
                    compact: true,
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

class _WarmupBottomBar extends StatelessWidget {
  final bool isDesktop;
  final bool isMobile;
  final double horizontalPadding;
  final String studyTime;
  final bool isMultiplayer;
  final bool enabled;
  final VoidCallback onReadyPressed;

  const _WarmupBottomBar({
    required this.isDesktop,
    required this.isMobile,
    required this.horizontalPadding,
    required this.studyTime,
    required this.isMultiplayer,
    required this.enabled,
    required this.onReadyPressed,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: tokens.surface,
          border: Border(top: BorderSide(color: tokens.outline, width: 2.0)),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: 12,
        ),
        child: Center(
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Row(
              children: [
                if (!isMobile) ...[
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.surfaceAlt,
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                            border: Border.all(color: tokens.line, width: 1.5),
                          ),
                          child: Text(
                            'Studied $studyTime',
                            style: textTheme.bodySmall?.copyWith(
                              color: tokens.text,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            isMultiplayer
                                ? 'Finish early to lock your warm-up time and sync with your opponent.'
                                : 'Review your notes and flip the flashcards, then start your run.',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: tokens.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 220,
                    child: ArcadeButton(
                      label: "I'm Ready",
                      height: 48,
                      leadingIcon: Symbols.play_arrow_rounded,
                      enableIdleIconHop: true,
                      onPressed: enabled ? onReadyPressed : null,
                    ),
                  ),
                ] else
                  Expanded(
                    child: ArcadeButton(
                      label: "I'm Ready",
                      height: 52,
                      leadingIcon: Symbols.play_arrow_rounded,
                      enableIdleIconHop: true,
                      onPressed: enabled ? onReadyPressed : null,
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

class _SectionFrame extends StatelessWidget {
  final IconData icon;
  final String kicker;
  final String title;
  final String? trailingText;
  final bool expandBody;
  final Widget child;

  const _SectionFrame({
    required this.icon,
    required this.kicker,
    required this.title,
    required this.expandBody,
    required this.child,
    this.trailingText,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: expandBody ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: tokens.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: tokens.outline, width: 2.0),
              ),
              child: Icon(icon, weight: 600, size: 18, color: tokens.text),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    kicker,
                    style: textTheme.labelSmall?.copyWith(
                      fontSize: 11,
                      color: tokens.textMuted,
                    ),
                  ),
                  Text(
                    title,
                    style: textTheme.titleLarge?.copyWith(
                      color: tokens.text,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            if (trailingText != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: tokens.surfaceAlt,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(color: tokens.line, width: 1.5),
                ),
                child: Text(
                  trailingText!,
                  style: textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.s12),
        if (expandBody) Expanded(child: child) else child,
      ],
    );
  }
}

/// Clean lightweight Markdown card rendering `#` headings, `-` / `*` bullets,
/// `**bold**`, and `` `inline code` `` without external packages.
class _SummaryNotesCard extends StatelessWidget {
  final String markdown;
  final double? fixedHeight;

  const _SummaryNotesCard({
    required this.markdown,
    this.fixedHeight,
  });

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

  List<Widget> _buildBlocks(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final TextStyle bodyStyle = (textTheme.bodyLarge ?? const TextStyle()).copyWith(
      color: tokens.textSecondary,
      height: 1.55,
    );

    final lines = markdown.replaceAll('\r\n', '\n').split('\n');
    final List<Widget> widgets = <Widget>[];

    for (final raw in lines) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) {
        widgets.add(const SizedBox(height: 8));
        continue;
      }

      if (trimmed.startsWith('### ')) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 4),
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
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 6),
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
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 10),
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
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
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
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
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

    return widgets;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Container(
      height: fixedHeight,
      width: double.infinity,
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: tokens.line, width: 2.0),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.card - 2),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: _buildBlocks(context),
          ),
        ),
      ),
    );
  }
}

/// Neo-Arcade modal shell shared by "Ready to Jump?" and "Time's Up!" dialogs.
class _WarmupDialogShell extends StatelessWidget {
  final IconData icon;
  final Color iconFill;
  final String title;
  final String subtitle;
  final String usedTime;
  final String remainingTime;
  final String primaryLabel;
  final VoidCallback onPrimaryTap;
  final String secondaryLabel;
  final VoidCallback onSecondaryTap;
  final String? quitLabel;
  final VoidCallback? onQuitTap;

  const _WarmupDialogShell({
    required this.icon,
    required this.iconFill,
    required this.title,
    required this.subtitle,
    required this.usedTime,
    required this.remainingTime,
    required this.primaryLabel,
    required this.onPrimaryTap,
    required this.secondaryLabel,
    required this.onSecondaryTap,
    this.quitLabel,
    this.onQuitTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    Widget statBox(String label, String value) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: tokens.surfaceAlt,
            borderRadius: BorderRadius.circular(AppRadii.input),
            border: Border.all(color: tokens.line, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: tokens.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: textTheme.titleLarge?.copyWith(
                  color: tokens.text,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      );
    }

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
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: iconFill,
                      shape: BoxShape.circle,
                      border: Border.all(color: tokens.outline, width: 2.0),
                    ),
                    child: Icon(icon, weight: 600, size: 22, color: tokens.ink),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      title,
                      style: textTheme.titleLarge?.copyWith(
                        fontSize: 22,
                        color: tokens.text,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                subtitle,
                style: textTheme.bodyMedium?.copyWith(
                  color: tokens.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              Row(
                children: [
                  statBox('Study Time Used', usedTime),
                  const SizedBox(width: 10),
                  statBox('Time Remaining', remainingTime),
                ],
              ),
              const SizedBox(height: AppSpacing.s20),
              ArcadeButton(
                label: primaryLabel,
                height: 52,
                leadingIcon: Symbols.play_arrow_rounded,
                onPressed: onPrimaryTap,
              ),
              const SizedBox(height: 10),
              ArcadeButton(
                label: secondaryLabel,
                height: 46,
                variant: ArcadeButtonVariant.secondary,
                onPressed: onSecondaryTap,
              ),
              if (quitLabel != null && onQuitTap != null) ...[
                const SizedBox(height: 6),
                Center(
                  child: TextButton(
                    onPressed: onQuitTap,
                    style: TextButton.styleFrom(
                      foregroundColor: tokens.error,
                      minimumSize: const Size(48, 44),
                    ),
                    child: Text(
                      quitLabel!,
                      style: textTheme.labelMedium?.copyWith(
                        color: tokens.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}