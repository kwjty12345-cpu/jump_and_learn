import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/models/app_models.dart';
import '../../../core/motion.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/arcade_widgets.dart';

class FlashcardDeck extends StatefulWidget {
  final List<FlashcardItem> flashcards;
  final double? cardHeight;

  const FlashcardDeck({
    super.key,
    required this.flashcards,
    this.cardHeight,
  });

  @override
  State<FlashcardDeck> createState() => _FlashcardDeckState();
}

class _FlashcardDeckState extends State<FlashcardDeck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flipCtrl;
  int _currentIndex = 0;
  bool _showBack = false;

  @override
  void initState() {
    super.initState();
    _flipCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
  }

  @override
  void didUpdateWidget(covariant FlashcardDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.flashcards != widget.flashcards) {
      _currentIndex = 0;
      _showBack = false;
      _flipCtrl.value = 0.0;
    }
  }

  @override
  void dispose() {
    _flipCtrl.dispose();
    super.dispose();
  }

  void _toggleFlip() {
    HapticFeedback.selectionClick();
    final bool nextBack = !_showBack;
    setState(() => _showBack = nextBack);

    if (AppMotion.reduceMotion(context)) {
      _flipCtrl.value = nextBack ? 1.0 : 0.0;
    } else if (nextBack) {
      _flipCtrl.forward();
    } else {
      _flipCtrl.reverse();
    }
  }

  void _previousCard() {
    if (_currentIndex <= 0) return;
    HapticFeedback.selectionClick();
    setState(() {
      _currentIndex--;
      _showBack = false;
      _flipCtrl.value = 0.0;
    });
  }

  void _nextCard() {
    if (_currentIndex >= widget.flashcards.length - 1) return;
    HapticFeedback.selectionClick();
    setState(() {
      _currentIndex++;
      _showBack = false;
      _flipCtrl.value = 0.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);

    if (widget.flashcards.isEmpty) {
      return const ArcadeEmptyState(
        icon: Symbols.style_rounded,
        title: 'No flashcards yet',
        subtitle: 'Review the summary notes on the left before starting.',
      );
    }

    final FlashcardItem card = widget.flashcards[_currentIndex];
    final bool canPrev = _currentIndex > 0;
    final bool canNext = _currentIndex < widget.flashcards.length - 1;
    final double resolvedHeight = widget.cardHeight ?? 272;

    Widget buildFace({required bool isBack}) {
      final Color cardBg = isBack ? tokens.limeSoft : tokens.surface;
      final Color pillBg = isBack ? tokens.lime : tokens.sun;
      final String pillText = isBack ? 'ANSWER' : 'TERM / CONCEPT';
      final String bodyText = isBack ? card.back : card.front;
      final String hintText =
          isBack ? 'Tap to show term' : 'Tap card to reveal answer';

      return Container(
        height: resolvedHeight,
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppRadii.panel),
          border: Border.all(color: tokens.outline, width: 2.0),
          boxShadow: tokens.hardShadow,
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: pillBg,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    border: Border.all(color: tokens.outline, width: 1.5),
                  ),
                  child: Text(
                    pillText,
                    style: textTheme.labelSmall?.copyWith(
                      fontSize: 11,
                      color: tokens.ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  'Card ${_currentIndex + 1} of ${widget.flashcards.length}',
                  style: textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: Text(
                    bodyText,
                    textAlign: TextAlign.center,
                    style: textTheme.titleLarge?.copyWith(
                      fontSize: 20,
                      height: 1.4,
                      color: tokens.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Symbols.flip_rounded,
                  weight: 500,
                  size: 16,
                  color: tokens.textMuted,
                ),
                const SizedBox(width: 6),
                Text(
                  hintText,
                  style: textTheme.bodySmall?.copyWith(
                    color: tokens.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Focus(
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.space ||
            event.logicalKey == LogicalKeyboardKey.enter) {
          _toggleFlip();
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
          _previousCard();
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
          _nextCard();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            label: _showBack
                ? 'Flashcard answer: ${card.back}. Activate to flip back.'
                : 'Flashcard term: ${card.front}. Activate to flip for answer.',
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: _toggleFlip,
                child: Padding(
                  padding: const EdgeInsets.only(right: 4, bottom: 4),
                  child: reduceMotion
                      ? AnimatedSwitcher(
                          duration: AppMotion.reducedMotionFade,
                          child: KeyedSubtree(
                            key: ValueKey<bool>(_showBack),
                            child: buildFace(isBack: _showBack),
                          ),
                        )
                      : AnimatedBuilder(
                          animation: _flipCtrl,
                          builder: (_, _) {
                            final double t =
                                Curves.easeInOutCubic.transform(_flipCtrl.value);
                            final double angle = t * math.pi;
                            final bool showingBack = angle > math.pi / 2;

                            return Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.identity()
                                ..setEntry(3, 2, 0.0012)
                                ..rotateY(angle),
                              child: showingBack
                                  ? Transform(
                                      alignment: Alignment.center,
                                      transform: Matrix4.rotationY(math.pi),
                                      child: buildFace(isBack: true),
                                    )
                                  : buildFace(isBack: false),
                            );
                          },
                        ),
                ),
              ),
            ),
          ),

          const SizedBox(height: AppSpacing.s16),

          // High-contrast navigation controls
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _DeckNavButton(
                icon: Symbols.chevron_left_rounded,
                tooltip: 'Previous card',
                enabled: canPrev,
                onTap: _previousCard,
              ),
              const SizedBox(width: 12),
              Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: tokens.surface,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(color: tokens.line, width: 2.0),
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${_currentIndex + 1} / ${widget.flashcards.length}',
                      style: textTheme.labelMedium?.copyWith(
                        color: tokens.text,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (widget.flashcards.length <= 10) ...[
                      const SizedBox(width: 10),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List<Widget>.generate(
                          widget.flashcards.length,
                          (i) {
                            final bool active = i == _currentIndex;
                            return Container(
                              width: active ? 14 : 7,
                              height: 7,
                              margin: EdgeInsets.only(
                                right:
                                    i < widget.flashcards.length - 1 ? 4 : 0,
                              ),
                              decoration: BoxDecoration(
                                color: active ? tokens.primary : tokens.line,
                                borderRadius:
                                    BorderRadius.circular(AppRadii.pill),
                                border: active
                                    ? Border.all(
                                        color: tokens.outline,
                                        width: 1.2,
                                      )
                                    : null,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _DeckNavButton(
                icon: Symbols.chevron_right_rounded,
                tooltip: 'Next card',
                enabled: canNext,
                onTap: _nextCard,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DeckNavButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  const _DeckNavButton({
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: tooltip,
        child: Material(
          color: enabled ? tokens.surface : tokens.surfaceAlt,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 48,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: enabled ? tokens.outline : tokens.line,
                  width: 2.0,
                ),
              ),
              child: Icon(
                icon,
                weight: 600,
                size: 22,
                color: enabled ? tokens.text : tokens.textMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}