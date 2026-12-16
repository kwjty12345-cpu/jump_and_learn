import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jump_and_learn/core/models/app_models.dart';
import 'package:jump_and_learn/core/motion.dart';
import 'package:jump_and_learn/core/theme/app_tokens.dart';

enum _CheckpointPenaltyType { retreat1, retreat2, freeze }

class QuizOverlayDialog extends StatefulWidget {
  final List<QuestionModel> questions;
  final bool isPenaltyReanswer;
  final int currentPlatformIndex;
  final VoidCallback onQuizCompleted;
  final VoidCallback? onReviveFailed;

  /// Triggered on wrong checkpoint answer when retreating 1 or 2 tiles.
  final ValueChanged<int>? onRetreatPenalty;

  /// Triggered immediately when frozen for 5–10s so the race timer resumes.
  final ValueChanged<int>? onFreezePenaltyStarted;

  /// Triggered after freeze countdown expires and the player clicks Continue.
  final VoidCallback? onFreezePenaltyCompleted;

  /// Triggered whenever the player picks an option (isCorrect).
  final ValueChanged<bool>? onAnswerSubmitted;

  const QuizOverlayDialog({
    super.key,
    required this.questions,
    this.isPenaltyReanswer = false,
    this.currentPlatformIndex = 0,
    required this.onQuizCompleted,
    this.onReviveFailed,
    this.onRetreatPenalty,
    this.onFreezePenaltyStarted,
    this.onFreezePenaltyCompleted,
    this.onAnswerSubmitted,
  });

  @override
  State<QuizOverlayDialog> createState() => _QuizOverlayDialogState();
}

class _QuizOverlayDialogState extends State<QuizOverlayDialog>
    with TickerProviderStateMixin {
  final math.Random _random = math.Random();

  late final AnimationController _enterCtrl;
  late final AnimationController _shakeCtrl;
  late final AnimationController _confettiCtrl;
  late final FocusNode _focusNode;

  int _currentIndex = 0;
  int? _selectedIndex;
  bool _hasSubmitted = false;
  bool _isCorrect = false;

  _CheckpointPenaltyType? _rolledPenalty;
  int _freezeTotalSeconds = 0;
  int _freezeRemainingMs = 0;
  Timer? _freezeTimer;

  QuestionModel get _currentQuestion => widget.questions[_currentIndex];
  bool get _isLastQuestion => _currentIndex >= widget.questions.length - 1;
  bool get _isFrozenPenalty => _rolledPenalty == _CheckpointPenaltyType.freeze;
  bool get _isFreezeLocked => _isFrozenPenalty && _freezeRemainingMs > 0;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..forward();
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _confettiCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
  }

  @override
  void dispose() {
    _freezeTimer?.cancel();
    _enterCtrl.dispose();
    _shakeCtrl.dispose();
    _confettiCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onSelectOption(int index) {
    if (_hasSubmitted || index < 0 || index >= _currentQuestion.options.length) {
      return;
    }

    final isCorrect = index == _currentQuestion.correctIndex;
    _CheckpointPenaltyType? penalty;
    int freezeSec = 0;

    if (!isCorrect && !widget.isPenaltyReanswer) {
      final int roll = _random.nextInt(3);
      if (roll == 0) {
        penalty = _CheckpointPenaltyType.retreat1;
      } else if (roll == 1) {
        penalty = _CheckpointPenaltyType.retreat2;
      } else {
        penalty = _CheckpointPenaltyType.freeze;
        freezeSec = 5 + _random.nextInt(6); // 5 ~ 10s
      }
    }

    setState(() {
      _selectedIndex = index;
      _hasSubmitted = true;
      _isCorrect = isCorrect;
      _rolledPenalty = penalty;
      if (penalty == _CheckpointPenaltyType.freeze) {
        _freezeTotalSeconds = freezeSec;
        _freezeRemainingMs = freezeSec * 1000;
      }
    });

    if (isCorrect) {
      HapticFeedback.lightImpact();
      _confettiCtrl.forward(from: 0.0);
    } else {
      HapticFeedback.mediumImpact();
      _shakeCtrl.forward(from: 0.0);
    }

    widget.onAnswerSubmitted?.call(isCorrect);

    if (penalty == _CheckpointPenaltyType.freeze) {
      _startFreezeCountdown(freezeSec);
    }
  }

  void _startFreezeCountdown(int seconds) {
    _freezeTimer?.cancel();
    widget.onFreezePenaltyStarted?.call(seconds);

    final Stopwatch sw = Stopwatch()..start();
    final int totalMs = seconds * 1000;

    _freezeTimer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final int remaining = math.max(0, totalMs - sw.elapsedMilliseconds);
      setState(() => _freezeRemainingMs = remaining);
      if (remaining <= 0) {
        timer.cancel();
      }
    });
  }

  void _onActionPressed() {
    if (!_hasSubmitted || _isFreezeLocked) return;

    if (widget.isPenaltyReanswer) {
      if (_isCorrect) {
        widget.onQuizCompleted();
      } else {
        widget.onReviveFailed?.call();
      }
      return;
    }

    if (!_isCorrect && _rolledPenalty != null) {
      switch (_rolledPenalty!) {
        case _CheckpointPenaltyType.retreat1:
          if (widget.onRetreatPenalty != null) {
            widget.onRetreatPenalty!(1);
          } else {
            widget.onQuizCompleted();
          }
          return;
        case _CheckpointPenaltyType.retreat2:
          if (widget.onRetreatPenalty != null) {
            widget.onRetreatPenalty!(2);
          } else {
            widget.onQuizCompleted();
          }
          return;
        case _CheckpointPenaltyType.freeze:
          if (widget.onFreezePenaltyCompleted != null) {
            widget.onFreezePenaltyCompleted!();
          } else {
            widget.onQuizCompleted();
          }
          return;
      }
    }

    if (!_isLastQuestion) {
      _freezeTimer?.cancel();
      _confettiCtrl.reset();
      _shakeCtrl.reset();
      setState(() {
        _currentIndex++;
        _selectedIndex = null;
        _hasSubmitted = false;
        _isCorrect = false;
        _rolledPenalty = null;
        _freezeTotalSeconds = 0;
        _freezeRemainingMs = 0;
      });
    } else {
      widget.onQuizCompleted();
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;

    if (!_hasSubmitted) {
      int? optionIdx;
      if (key == LogicalKeyboardKey.digit1 ||
          key == LogicalKeyboardKey.numpad1 ||
          key == LogicalKeyboardKey.keyA) {
        optionIdx = 0;
      } else if (key == LogicalKeyboardKey.digit2 ||
          key == LogicalKeyboardKey.numpad2 ||
          key == LogicalKeyboardKey.keyB) {
        optionIdx = 1;
      } else if (key == LogicalKeyboardKey.digit3 ||
          key == LogicalKeyboardKey.numpad3 ||
          key == LogicalKeyboardKey.keyC) {
        optionIdx = 2;
      } else if (key == LogicalKeyboardKey.digit4 ||
          key == LogicalKeyboardKey.numpad4 ||
          key == LogicalKeyboardKey.keyD) {
        optionIdx = 3;
      }
      if (optionIdx != null && optionIdx < _currentQuestion.options.length) {
        _onSelectOption(optionIdx);
        return KeyEventResult.handled;
      }
    } else if (!_isFreezeLocked &&
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter ||
            key == LogicalKeyboardKey.space)) {
      _onActionPressed();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  String _getButtonText() {
    if (!_hasSubmitted) return 'Select an answer';
    if (widget.isPenaltyReanswer) {
      return _isCorrect ? 'Revive & Continue' : 'Restart from Start';
    }
    if (!_isCorrect && _rolledPenalty != null) {
      switch (_rolledPenalty!) {
        case _CheckpointPenaltyType.retreat1:
          return 'Step Back 1 Tile';
        case _CheckpointPenaltyType.retreat2:
          return 'Step Back 2 Tiles';
        case _CheckpointPenaltyType.freeze:
          if (_isFreezeLocked) {
            final int secCeil = (_freezeRemainingMs / 1000.0).ceil();
            return 'Frozen (${secCeil}s)…';
          }
          return 'Unfrozen · Continue';
      }
    }
    return _isLastQuestion
        ? 'Continue'
        : 'Next Question (${_currentIndex + 2}/${widget.questions.length})';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.questions.isEmpty) return const SizedBox.shrink();

    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final size = MediaQuery.sizeOf(context);
    final bool isMobile = size.width < 520;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final String correctLetter =
        String.fromCharCode(65 + _currentQuestion.correctIndex);

    final Widget dialogCard = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: isMobile ? size.width : 540,
        maxHeight: size.height * (isMobile ? 0.86 : 0.88),
      ),
      child: Container(
        margin: isMobile
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: isMobile
              ? const BorderRadius.vertical(top: Radius.circular(24))
              : BorderRadius.circular(20),
          border: Border.all(color: tokens.outline, width: 2.0),
          boxShadow: isMobile ? const <BoxShadow>[] : tokens.hardShadow,
        ),
        child: ClipRRect(
          borderRadius: isMobile
              ? const BorderRadius.vertical(top: Radius.circular(22))
              : BorderRadius.circular(18),
          child: Stack(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeaderBanner(tokens, textTheme),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        isMobile ? 16 : 22,
                        18,
                        isMobile ? 16 : 22,
                        14,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (widget.isPenaltyReanswer)
                            Container(
                              margin: const EdgeInsets.only(bottom: 14),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: tokens.tomatoSoft,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: tokens.error,
                                  width: 1.8,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.warning_amber_rounded,
                                    size: 20,
                                    color: tokens.error,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Answer correctly to keep your progress and revive on your previous platform — wrong answer resets you to Tile 1!',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: tokens.error,
                                        fontWeight: FontWeight.w700,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          Text(
                            _currentQuestion.prompt,
                            style: textTheme.titleLarge?.copyWith(
                              fontSize: 19,
                              color: tokens.text,
                              fontWeight: FontWeight.w800,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 16),

                          ...List.generate(_currentQuestion.options.length,
                              (index) {
                            final bool isSelected = _selectedIndex == index;
                            final bool isCorrectOption =
                                index == _currentQuestion.correctIndex;
                            final bool shouldShake = _hasSubmitted &&
                                isSelected &&
                                !_isCorrect &&
                                !reduceMotion;

                            Widget tile = _PixelQuizOptionTile(
                              letter: String.fromCharCode(65 + index),
                              text: _currentQuestion.options[index],
                              locked: _hasSubmitted,
                              isSelected: isSelected,
                              isCorrectOption: isCorrectOption,
                              userAnsweredCorrectly: _isCorrect,
                              reduceMotion: reduceMotion,
                              onTap: () => _onSelectOption(index),
                            );

                            if (shouldShake) {
                              tile = AnimatedBuilder(
                                animation: _shakeCtrl,
                                builder: (_, child) {
                                  final dx = math.sin(
                                          _shakeCtrl.value * math.pi * 6) *
                                      7.0 *
                                      (1.0 - _shakeCtrl.value);
                                  return Transform.translate(
                                    offset: Offset(dx, 0),
                                    child: child,
                                  );
                                },
                                child: tile,
                              );
                            }

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: tile,
                            );
                          }),

                          if (_hasSubmitted &&
                              !_isCorrect &&
                              !widget.isPenaltyReanswer &&
                              _rolledPenalty != null) ...[
                            const SizedBox(height: 4),
                            _buildPenaltyCard(tokens, textTheme),
                            const SizedBox(height: 10),
                          ],

                          if (_hasSubmitted) ...[
                            if (_isCorrect || widget.isPenaltyReanswer)
                              const SizedBox(height: 4),
                            _buildFeedbackCard(
                              tokens,
                              textTheme,
                              correctLetter,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      isMobile ? 16 : 22,
                      4,
                      isMobile ? 16 : 22,
                      isMobile ? 18 : 20,
                    ),
                    child: _buildPrimaryActionButton(tokens, textTheme),
                  ),
                ],
              ),

              // Square pixel confetti burst on correct answer
              if (!reduceMotion)
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _confettiCtrl,
                      builder: (_, _) {
                        if (!_confettiCtrl.isAnimating &&
                            _confettiCtrl.value == 0.0) {
                          return const SizedBox.shrink();
                        }
                        return CustomPaint(
                          painter: _PixelConfettiPainter(_confettiCtrl.value),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    final Widget animatedCard = reduceMotion
        ? dialogCard
        : AnimatedBuilder(
            animation: _enterCtrl,
            builder: (_, child) {
              final curved = Curves.easeOutCubic.transform(_enterCtrl.value);
              return Opacity(
                opacity: curved,
                child: Transform.scale(
                  scale: isMobile ? 1.0 : (0.94 + 0.06 * curved),
                  child: Transform.translate(
                    offset: Offset(0, isMobile ? (1.0 - curved) * 36 : 0),
                    child: child,
                  ),
                ),
              );
            },
            child: dialogCard,
          );

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Material(
        color: Colors.transparent,
        child: ColoredBox(
          color: tokens.ink.withValues(
            alpha: widget.isPenaltyReanswer ? 0.66 : 0.56,
          ),
          child: SafeArea(
            bottom: !isMobile,
            child: Align(
              alignment: isMobile ? Alignment.bottomCenter : Alignment.center,
              child: animatedCard,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderBanner(AppTokens tokens, TextTheme textTheme) {
    final bool isRevive = widget.isPenaltyReanswer;
    final bool showCounter = widget.questions.length > 1;

    final Color headerBg = isRevive
        ? tokens.tomato
        : _isFrozenPenalty
            ? tokens.sky
            : tokens.sun;

    final IconData headerIcon = isRevive
        ? Icons.warning_amber_rounded
        : _isFrozenPenalty
            ? Icons.ac_unit_rounded
            : Icons.quiz_rounded;

    final String headerTitle = isRevive
        ? 'FALL REVIVE CHALLENGE'
        : _isFrozenPenalty
            ? 'FROZEN PENALTY'
            : 'CHECKPOINT QUIZ';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
      decoration: BoxDecoration(
        color: headerBg,
        border: Border(bottom: BorderSide(color: tokens.outline, width: 2.0)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: tokens.outline, width: 1.8),
            ),
            child: Icon(headerIcon, color: tokens.ink, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              headerTitle,
              style: textTheme.labelLarge?.copyWith(
                color: tokens.ink,
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
              ),
            ),
          ),
          if (showCounter)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: tokens.surface,
                borderRadius: BorderRadius.circular(AppRadii.pill),
                border: Border.all(color: tokens.outline, width: 1.5),
              ),
              child: Text(
                '${_currentIndex + 1} / ${widget.questions.length}',
                style: textTheme.labelSmall?.copyWith(
                  color: tokens.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPenaltyCard(AppTokens tokens, TextTheme textTheme) {
    switch (_rolledPenalty!) {
      case _CheckpointPenaltyType.retreat1:
      case _CheckpointPenaltyType.retreat2:
        final int tiles =
            _rolledPenalty == _CheckpointPenaltyType.retreat1 ? 1 : 2;
        final int targetTile = math.max(0, widget.currentPlatformIndex - tiles);
        final int actualSteps = widget.currentPlatformIndex - targetTile;
        final String badgeText = tiles == 1 ? '-1 Tile' : '-2 Tiles';
        final String detail = actualSteps < tiles
            ? 'Knocked back to the starting platform (Tile 0).'
            : 'Your character will hop back $tiles ${tiles == 1 ? 'platform' : 'platforms'}.';

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: tokens.primarySoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tokens.outline, width: 2.0),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tokens.primary,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: tokens.outline, width: 1.8),
                ),
                child: Icon(Icons.undo_rounded, color: tokens.ink, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Random Penalty',
                          style: textTheme.labelMedium?.copyWith(
                            color: tokens.text,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.primary,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: tokens.outline,
                              width: 1.5,
                            ),
                          ),
                          child: Text(
                            badgeText,
                            style: textTheme.labelSmall?.copyWith(
                              fontSize: 11,
                              color: tokens.ink,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      detail,
                      style: textTheme.bodySmall?.copyWith(
                        color: tokens.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

      case _CheckpointPenaltyType.freeze:
        final double progress = _freezeTotalSeconds > 0
            ? (_freezeRemainingMs / (_freezeTotalSeconds * 1000))
                .clamp(0.0, 1.0)
            : 0.0;
        final String secText = (_freezeRemainingMs / 1000.0).toStringAsFixed(1);

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: tokens.skySoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tokens.outline, width: 2.0),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: tokens.sky,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: tokens.outline, width: 1.8),
                    ),
                    child: Icon(
                      Icons.ac_unit_rounded,
                      color: tokens.ink,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isFreezeLocked
                              ? 'Frozen for ${_freezeTotalSeconds}s!'
                              : 'Freeze Expired!',
                          style: textTheme.labelMedium?.copyWith(
                            color: tokens.text,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isFreezeLocked
                              ? 'Continue is locked while the race timer keeps running.'
                              : 'Ice thawed — tap Continue to get back in the race.',
                          style: textTheme.bodySmall?.copyWith(
                            color: tokens.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_isFreezeLocked)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.sky,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: tokens.outline, width: 1.8),
                      ),
                      child: Text(
                        '${secText}s',
                        style: textTheme.labelLarge?.copyWith(
                          color: tokens.ink,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                height: 12,
                decoration: BoxDecoration(
                  color: tokens.surface,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: tokens.outline, width: 1.8),
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: progress,
                    child: Container(
                      decoration: BoxDecoration(
                        color: tokens.sky,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
    }
  }

  Widget _buildFeedbackCard(
    AppTokens tokens,
    TextTheme textTheme,
    String correctLetter,
  ) {
    final bool isReviveFail = widget.isPenaltyReanswer && !_isCorrect;
    final Color bg = _isCorrect
        ? tokens.limeSoft
        : isReviveFail
            ? tokens.tomatoSoft
            : tokens.surfaceAlt;
    final Color border = _isCorrect
        ? tokens.outline
        : isReviveFail
            ? tokens.error
            : tokens.line;
    final Color titleColor = _isCorrect
        ? tokens.success
        : isReviveFail
            ? tokens.error
            : tokens.text;
    final IconData icon = _isCorrect
        ? Icons.check_circle_rounded
        : isReviveFail
            ? Icons.restart_alt_rounded
            : Icons.info_rounded;
    final Color iconColor = _isCorrect
        ? tokens.success
        : isReviveFail
            ? tokens.error
            : tokens.textSecondary;

    final String headline = _isCorrect
        ? (widget.isPenaltyReanswer
            ? 'Revived! Your progress is saved.'
            : 'Great job! Spot on.')
        : isReviveFail
            ? 'Revive failed — correct answer is $correctLetter. Returning to Tile 1.'
            : 'The correct answer is $correctLetter.';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border, width: 1.8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  headline,
                  style: textTheme.labelMedium?.copyWith(
                    color: titleColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (_currentQuestion.explanation.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text.rich(
                    TextSpan(
                      style: textTheme.bodySmall?.copyWith(
                        color: tokens.text,
                        height: 1.45,
                      ),
                      children: [
                        const TextSpan(
                          text: 'Why: ',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        TextSpan(text: _currentQuestion.explanation.trim()),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrimaryActionButton(AppTokens tokens, TextTheme textTheme) {
    final bool enabled = _hasSubmitted && !_isFreezeLocked;
    final bool isDanger = widget.isPenaltyReanswer && !_isCorrect && enabled;
    final bool isRetreat = !_isCorrect &&
        !widget.isPenaltyReanswer &&
        (_rolledPenalty == _CheckpointPenaltyType.retreat1 ||
            _rolledPenalty == _CheckpointPenaltyType.retreat2);

    final Color bgColor = _isFreezeLocked
        ? tokens.skySoft
        : !enabled
            ? tokens.surfaceAlt
            : isDanger
                ? tokens.tomato
                : _isFrozenPenalty
                    ? tokens.sky
                    : tokens.primary;

    final Color fgColor = _isFreezeLocked
        ? tokens.text
        : enabled
            ? tokens.ink
            : tokens.textMuted;

    final Color borderColor =
        enabled || _isFreezeLocked ? tokens.outline : tokens.line;

    return _QuizTactileButton(
      label: _getButtonText(),
      enabled: enabled,
      bgColor: bgColor,
      fgColor: fgColor,
      borderColor: borderColor,
      leadingIcon: _isFreezeLocked ? Icons.ac_unit_rounded : null,
      trailingIcon: enabled
          ? (isRetreat
              ? Icons.undo_rounded
              : isDanger
                  ? Icons.restart_alt_rounded
                  : Icons.arrow_forward_rounded)
          : null,
      onPressed: enabled ? _onActionPressed : null,
    );
  }
}

class _QuizTactileButton extends StatefulWidget {
  final String label;
  final bool enabled;
  final Color bgColor;
  final Color fgColor;
  final Color borderColor;
  final IconData? leadingIcon;
  final IconData? trailingIcon;
  final VoidCallback? onPressed;

  const _QuizTactileButton({
    required this.label,
    required this.enabled,
    required this.bgColor,
    required this.fgColor,
    required this.borderColor,
    this.leadingIcon,
    this.trailingIcon,
    this.onPressed,
  });

  @override
  State<_QuizTactileButton> createState() => _QuizTactileButtonState();
}

class _QuizTactileButtonState extends State<_QuizTactileButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final bool depressed = _pressed && widget.enabled;

    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.label,
      child: MouseRegion(
        cursor:
            widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onExit: (_) {
          if (_pressed) setState(() => _pressed = false);
        },
        child: GestureDetector(
          onTapDown:
              widget.enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: widget.enabled
              ? (_) {
                  setState(() => _pressed = false);
                  HapticFeedback.selectionClick();
                  widget.onPressed?.call();
                }
              : null,
          onTapCancel:
              widget.enabled ? () => setState(() => _pressed = false) : null,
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
              height: 52,
              decoration: BoxDecoration(
                color: widget.bgColor,
                borderRadius: BorderRadius.circular(AppRadii.button),
                border: Border.all(color: widget.borderColor, width: 2.0),
                boxShadow: widget.enabled && !depressed
                    ? tokens.buttonShadow
                    : const <BoxShadow>[],
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.leadingIcon != null) ...[
                    Icon(widget.leadingIcon, size: 18, color: widget.fgColor),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    widget.label,
                    style: textTheme.labelLarge?.copyWith(
                      color: widget.fgColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (widget.trailingIcon != null) ...[
                    const SizedBox(width: 8),
                    Icon(widget.trailingIcon, size: 19, color: widget.fgColor),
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

class _PixelQuizOptionTile extends StatefulWidget {
  final String letter;
  final String text;
  final bool locked;
  final bool isSelected;
  final bool isCorrectOption;
  final bool userAnsweredCorrectly;
  final bool reduceMotion;
  final VoidCallback onTap;

  const _PixelQuizOptionTile({
    required this.letter,
    required this.text,
    required this.locked,
    required this.isSelected,
    required this.isCorrectOption,
    required this.userAnsweredCorrectly,
    required this.reduceMotion,
    required this.onTap,
  });

  @override
  State<_PixelQuizOptionTile> createState() => _PixelQuizOptionTileState();
}

class _PixelQuizOptionTileState extends State<_PixelQuizOptionTile> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  void didUpdateWidget(covariant _PixelQuizOptionTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.locked && (_hovered || _pressed)) {
      _hovered = false;
      _pressed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    final bool showCorrect = widget.locked && widget.isCorrectOption;
    final bool showWrong =
        widget.locked && widget.isSelected && !widget.userAnsweredCorrectly;
    final bool isDimmed = widget.locked && !showCorrect && !showWrong;

    Color bgColor = tokens.surface;
    Color borderColor = tokens.line;
    Color badgeBg = tokens.surfaceAlt;
    Color badgeBorder = tokens.line;
    Color badgeFg = tokens.text;
    List<BoxShadow> shadows = const <BoxShadow>[];

    if (showCorrect) {
      bgColor = tokens.limeSoft;
      borderColor = tokens.outline;
      badgeBg = tokens.lime;
      badgeBorder = tokens.outline;
      badgeFg = tokens.ink;
      shadows = tokens.chipHardShadow;
    } else if (showWrong) {
      bgColor = tokens.tomatoSoft;
      borderColor = tokens.error;
      badgeBg = tokens.tomato;
      badgeBorder = tokens.outline;
      badgeFg = tokens.ink;
    } else if (isDimmed) {
      bgColor = tokens.surfaceAlt;
      borderColor = tokens.line;
      badgeBg = tokens.surface;
      badgeBorder = tokens.line;
      badgeFg = tokens.textMuted;
    } else if (_hovered || _pressed) {
      bgColor = tokens.sunSoft;
      borderColor = tokens.outline;
      badgeBg = tokens.sun;
      badgeBorder = tokens.outline;
      badgeFg = tokens.ink;
      if (!_pressed) shadows = tokens.chipHardShadow;
    }

    final double dy = (!widget.locked && _pressed && !widget.reduceMotion)
        ? 2.0
        : ((!widget.locked && _hovered && !widget.reduceMotion) ? -1.5 : 0.0);

    return Semantics(
      button: !widget.locked,
      selected: widget.isSelected,
      label: 'Option ${widget.letter}: ${widget.text}',
      child: MouseRegion(
        cursor: widget.locked
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
        onEnter: (_) {
          if (!widget.locked) setState(() => _hovered = true);
        },
        onExit: (_) {
          if (_hovered || _pressed) {
            setState(() {
              _hovered = false;
              _pressed = false;
            });
          }
        },
        child: GestureDetector(
          onTapDown:
              widget.locked ? null : (_) => setState(() => _pressed = true),
          onTapUp: widget.locked
              ? null
              : (_) {
                  setState(() => _pressed = false);
                  widget.onTap();
                },
          onTapCancel: () {
            if (_pressed) setState(() => _pressed = false);
          },
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 160),
            opacity: isDimmed ? 0.52 : 1.0,
            child: Transform.translate(
              offset: Offset(0, dy),
              child: AnimatedContainer(
                duration: widget.reduceMotion
                    ? AppMotion.reducedMotionFade
                    : const Duration(milliseconds: 140),
                curve: Curves.easeOut,
                constraints: const BoxConstraints(minHeight: 56),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor, width: 2.0),
                  boxShadow: shadows,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: badgeBorder, width: 1.8),
                      ),
                      child: showCorrect
                          ? Icon(Icons.check_rounded, size: 18, color: badgeFg)
                          : showWrong
                              ? Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: badgeFg,
                                )
                              : Text(
                                  widget.letter,
                                  style: textTheme.labelMedium?.copyWith(
                                    color: badgeFg,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.text,
                        style: textTheme.bodyLarge?.copyWith(
                          color: tokens.text,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                    ),
                    if (showCorrect)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Icon(
                          Icons.check_circle_rounded,
                          color: tokens.success,
                          size: 22,
                        ),
                      )
                    else if (showWrong)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Icon(
                          Icons.cancel_rounded,
                          color: tokens.error,
                          size: 22,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PixelConfettiPainter extends CustomPainter {
  final double progress;
  _PixelConfettiPainter(this.progress);

  static const Color _ink = Color(0xFF17151F);
  static const List<Color> _colors = [
    Color(0xFFFF6B2C),
    Color(0xFFFFD23F),
    Color(0xFFB8F34B),
    Color(0xFF5CC8FF),
    Color(0xFFFF5A47),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.0 || progress >= 1.0) return;
    final double alpha = (1.0 - progress).clamp(0.0, 1.0);
    final Paint fill = Paint();
    final Paint stroke = Paint()
      ..color = _ink.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;

    for (int i = 0; i < 20; i++) {
      final double seed = (i * 0.6180339887) % 1.0;
      final double startX = size.width * (0.12 + seed * 0.76);
      final double angle = -math.pi * 0.2 - seed * math.pi * 0.6;
      final double speed = 90 + (i % 5) * 28;
      final double x = startX + math.cos(angle) * speed * progress;
      final double y =
          44 + math.sin(angle) * speed * progress + 190 * progress * progress;
      fill.color = _colors[i % _colors.length].withValues(alpha: alpha);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(progress * (i.isEven ? 6.0 : -6.0));
      const Rect sq = Rect.fromLTWH(-3.5, -3.5, 7, 7);
      canvas.drawRect(sq, fill);
      canvas.drawRect(sq, stroke);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _PixelConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}