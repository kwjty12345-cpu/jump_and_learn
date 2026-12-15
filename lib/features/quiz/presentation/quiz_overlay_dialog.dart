import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jump_and_learn/core/models/app_models.dart';

enum _CheckpointPenaltyType { retreat1, retreat2, freeze }

class QuizOverlayDialog extends StatefulWidget {
  final List<QuestionModel> questions;
  final bool isPenaltyReanswer;
  final int currentPlatformIndex;
  final VoidCallback onQuizCompleted;
  final VoidCallback? onReviveFailed;

  /// 普通跳格答错抽中“退回 1 格 / 2 格”时触发（参数：退回格数 1 或 2）。
  final ValueChanged<int>? onRetreatPenalty;

  /// 普通跳格答错抽中“原地硬控 5–10 秒”时立即触发（参数：冰冻秒数），
  /// 用于在冰冻期间恢复后台比赛计时器走秒。
  final ValueChanged<int>? onFreezePenaltyStarted;

  /// 冰冻倒计时结束且玩家点击继续后触发。
  final VoidCallback? onFreezePenaltyCompleted;

  /// 玩家每次选择答案时触发（参数：是否答对）。
  /// 普通检查点和惩罚重答都会触发，可用 [isPenaltyReanswer] 在外部区分。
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
  static final ui.ImageFilter _backdropBlur =
      ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8);

  static const Color _inkColor = Color(0xFF1F2540);
  static const Color _mutedInk = Color(0xFF475569);
  static const Color _primaryPink = Color(0xFFFF4D8D);
  static const Color _primaryPinkLight = Color(0xFFFF7BAC);
  static const Color _successGreen = Color(0xFF22C55E);
  static const Color _successDark = Color(0xFF166534);
  static const Color _errorCoral = Color(0xFFF43F5E);
  static const Color _errorRed = Color(0xFFDC2626);
  static const Color _errorDark = Color(0xFF9F1239);
  static const Color _retreatOrange = Color(0xFFF97316);
  static const Color _retreatOrangeLight = Color(0xFFFB923C);
  static const Color _freezeBlue = Color(0xFF0284C7);
  static const Color _freezeCyan = Color(0xFF38BDF8);

  final math.Random _random = math.Random();

  late final AnimationController _enterCtrl;
  late final AnimationController _shakeCtrl;
  late final AnimationController _confettiCtrl;
  late final FocusNode _focusNode;

  int _currentIndex = 0;
  int? _selectedIndex;
  bool _hasSubmitted = false;
  bool _isCorrect = false;

  // 普通跳格答错 -> 随机 3 选 1 惩罚状态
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
      duration: const Duration(milliseconds: 420),
    );
    _confettiCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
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

    // 普通跳格答错 -> 随机抽取 3 种惩罚之一（退回 1 格 / 退回 2 格 / 原地硬控 5–10 秒）
    if (!isCorrect && !widget.isPenaltyReanswer) {
      final int roll = _random.nextInt(3);
      if (roll == 0) {
        penalty = _CheckpointPenaltyType.retreat1;
      } else if (roll == 1) {
        penalty = _CheckpointPenaltyType.retreat2;
      } else {
        penalty = _CheckpointPenaltyType.freeze;
        freezeSec = 5 + _random.nextInt(6); // 5 ~ 10 秒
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
    // 立即通知游戏引擎：硬控期间后台比赛计时器继续走秒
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

    // 1. 踩空掉落复活挑战
    if (widget.isPenaltyReanswer) {
      if (_isCorrect) {
        widget.onQuizCompleted();
      } else {
        widget.onReviveFailed?.call();
      }
      return;
    }

    // 2. 普通检查点答错 -> 执行对应随机惩罚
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

    // 3. 普通检查点答对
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
    if (!_hasSubmitted) {
      return 'Select an answer';
    }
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
            return 'Frozen (${secCeil}s)...';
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

    final size = MediaQuery.sizeOf(context);
    final bool isMobile = size.width < 520;
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    final String correctLetter =
        String.fromCharCode(65 + _currentQuestion.correctIndex);

    final Color? cardBorderColor = widget.isPenaltyReanswer
        ? _errorRed.withValues(alpha: 0.85)
        : _isFrozenPenalty
            ? _freezeCyan.withValues(alpha: 0.90)
            : null;

    final Widget dialogCard = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: isMobile ? size.width : 540,
        maxHeight: size.height * (isMobile ? 0.86 : 0.88),
      ),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        margin: isMobile
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: isMobile
              ? const BorderRadius.vertical(top: Radius.circular(28))
              : BorderRadius.circular(24),
          border: cardBorderColor != null
              ? Border.all(color: cardBorderColor, width: 2.2)
              : null,
          boxShadow: [
            BoxShadow(
              color: (widget.isPenaltyReanswer
                      ? _errorRed
                      : _isFrozenPenalty
                          ? _freezeBlue
                          : const Color(0xFF1F2540))
                  .withValues(alpha: 0.22),
              blurRadius: 36,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: isMobile
              ? const BorderRadius.vertical(top: Radius.circular(26))
              : BorderRadius.circular(22),
          child: Stack(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Gradient Top Header Bar
                  _buildHeaderBanner(),

                  // Scrollable Question, Options & Feedback
                  Flexible(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        isMobile ? 18 : 24,
                        20,
                        isMobile ? 18 : 24,
                        16,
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
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFFCA5A5),
                                  width: 1.3,
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.warning_amber_rounded,
                                    size: 20,
                                    color: _errorRed,
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Answer correctly to keep your progress and revive on your previous platform — wrong answer resets you to Tile 1!',
                                      style: TextStyle(
                                        color: Color(0xFF991B1B),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          // Question prompt (20px bold, line height 1.45)
                          Text(
                            _currentQuestion.prompt,
                            style: const TextStyle(
                              color: _inkColor,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Large option cards (min 58px height)
                          ...List.generate(_currentQuestion.options.length,
                              (index) {
                            final bool isSelected = _selectedIndex == index;
                            final bool isCorrectOption =
                                index == _currentQuestion.correctIndex;
                            final bool shouldShake = _hasSubmitted &&
                                isSelected &&
                                !_isCorrect &&
                                !reduceMotion;

                            Widget tile = _QuizOptionTile(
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

                          // Random Penalty Card (Retreat 1/2 or Blue Freeze Countdown)
                          if (_hasSubmitted &&
                              !_isCorrect &&
                              !widget.isPenaltyReanswer &&
                              _rolledPenalty != null) ...[
                            const SizedBox(height: 4),
                            _buildPenaltyCard(),
                            const SizedBox(height: 10),
                          ],

                          // Rich Feedback Card (Answer & Explanation)
                          if (_hasSubmitted) ...[
                            if (_isCorrect || widget.isPenaltyReanswer)
                              const SizedBox(height: 6),
                            _buildFeedbackCard(correctLetter),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // Bottom Action Button (always visible, 52px high)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      isMobile ? 18 : 24,
                      4,
                      isMobile ? 18 : 24,
                      isMobile ? 20 : 22,
                    ),
                    child: _buildPrimaryActionButton(),
                  ),
                ],
              ),

              // Celebratory confetti burst on correct answer
              if (!reduceMotion)
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _confettiCtrl,
                      builder: (_, __) {
                        if (!_confettiCtrl.isAnimating &&
                            _confettiCtrl.value == 0.0) {
                          return const SizedBox.shrink();
                        }
                        return CustomPaint(
                          painter: _MiniConfettiPainter(_confettiCtrl.value),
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
                  scale: isMobile ? 1.0 : (0.92 + 0.08 * curved),
                  child: Transform.translate(
                    offset: Offset(0, isMobile ? (1.0 - curved) * 40 : 0),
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
        child: BackdropFilter(
          filter: _backdropBlur,
          child: Container(
            color: (widget.isPenaltyReanswer
                    ? const Color(0xFF450A0A)
                    : const Color(0xFFEAF4FF))
                .withValues(alpha: widget.isPenaltyReanswer ? 0.42 : 0.36),
            child: SafeArea(
              bottom: !isMobile,
              child: Align(
                alignment:
                    isMobile ? Alignment.bottomCenter : Alignment.center,
                child: animatedCard,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderBanner() {
    final bool isRevive = widget.isPenaltyReanswer;
    final bool showCounter = widget.questions.length > 1;

    final List<Color> gradientColors = isRevive
        ? const [Color(0xFFDC2626), Color(0xFFF43F5E)]
        : _isFrozenPenalty
            ? const [_freezeBlue, _freezeCyan]
            : const [_primaryPink, _primaryPinkLight];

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
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              headerIcon,
              color: Colors.white,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              headerTitle,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
            ),
          ),
          if (showCounter)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.24),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                '${_currentIndex + 1} / ${widget.questions.length}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPenaltyCard() {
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
            color: const Color(0xFFFFF7ED),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _retreatOrange.withValues(alpha: 0.75),
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _retreatOrange.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.undo_rounded,
                  color: _retreatOrange,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Random Penalty',
                          style: TextStyle(
                            color: Color(0xFF9A3412),
                            fontSize: 13.5,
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
                            color: _retreatOrange,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            badgeText,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      detail,
                      style: const TextStyle(
                        color: Color(0xFF9A3412),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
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
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFE0F2FE), Color(0xFFF0F9FF)],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _freezeCyan,
              width: 1.6,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: _freezeBlue.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.ac_unit_rounded,
                      color: _freezeBlue,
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
                          style: const TextStyle(
                            color: Color(0xFF075985),
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isFreezeLocked
                              ? 'Continue is locked while the race timer keeps running.'
                              : 'Ice thawed — tap Continue to get back in the race.',
                          style: const TextStyle(
                            color: Color(0xFF0369A1),
                            fontSize: 12.5,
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
                        color: _freezeBlue,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${secText}s',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 9,
                  backgroundColor: _freezeBlue.withValues(alpha: 0.16),
                  valueColor: const AlwaysStoppedAnimation<Color>(_freezeBlue),
                ),
              ),
            ],
          ),
        );
    }
  }

  Widget _buildFeedbackCard(String correctLetter) {
    final bool isReviveFail = widget.isPenaltyReanswer && !_isCorrect;
    final Color bg = _isCorrect
        ? const Color(0xFFECFDF5)
        : isReviveFail
            ? const Color(0xFFFEF2F2)
            : const Color(0xFFF8FAFC);
    final Color border = _isCorrect
        ? const Color(0xFF86EFAC)
        : isReviveFail
            ? const Color(0xFFFCA5A5)
            : const Color(0xFFCBD5E1);
    final Color titleColor = _isCorrect
        ? _successDark
        : isReviveFail
            ? const Color(0xFF991B1B)
            : _errorDark;
    final IconData icon = _isCorrect
        ? Icons.check_circle_rounded
        : isReviveFail
            ? Icons.restart_alt_rounded
            : Icons.info_rounded;
    final Color iconColor = _isCorrect
        ? _successGreen
        : isReviveFail
            ? _errorRed
            : _errorCoral;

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
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border, width: 1.3),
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
                  style: TextStyle(
                    color: titleColor,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (_currentQuestion.explanation.trim().isNotEmpty) ...[
                  const SizedBox(height: 5),
                  RichText(
                    text: TextSpan(
                      style: const TextStyle(
                        color: _inkColor,
                        fontSize: 13.5,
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

  Widget _buildPrimaryActionButton() {
    final bool enabled = _hasSubmitted && !_isFreezeLocked;
    final bool isDanger = widget.isPenaltyReanswer && !_isCorrect && enabled;
    final bool isRetreat = !_isCorrect &&
        !widget.isPenaltyReanswer &&
        (_rolledPenalty == _CheckpointPenaltyType.retreat1 ||
            _rolledPenalty == _CheckpointPenaltyType.retreat2);

    final List<Color> gradientColors = _isFreezeLocked
        ? const [Color(0xFFBAE6FD), Color(0xFF7DD3FC)]
        : !enabled
            ? const [Color(0xFFE2E8F0), Color(0xFFE2E8F0)]
            : isDanger
                ? const [_errorRed, _errorCoral]
                : isRetreat
                    ? const [_retreatOrange, _retreatOrangeLight]
                    : _isFrozenPenalty
                        ? const [_freezeBlue, _freezeCyan]
                        : const [_primaryPink, _primaryPinkLight];

    final Color shadowColor = isDanger
        ? _errorRed
        : isRetreat
            ? _retreatOrange
            : _isFrozenPenalty
                ? _freezeBlue
                : _primaryPink;

    final Color textColor = _isFreezeLocked
        ? const Color(0xFF075985)
        : enabled
            ? Colors.white
            : _mutedInk;

    return Semantics(
      button: true,
      enabled: enabled,
      label: _getButtonText(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        height: 52,
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: gradientColors),
          borderRadius: BorderRadius.circular(16),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: shadowColor.withValues(alpha: 0.34),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : const [],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: enabled ? _onActionPressed : null,
            borderRadius: BorderRadius.circular(16),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_isFreezeLocked) ...[
                    const Icon(
                      Icons.ac_unit_rounded,
                      size: 18,
                      color: Color(0xFF075985),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    _getButtonText(),
                    style: TextStyle(
                      color: textColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                  if (enabled) ...[
                    const SizedBox(width: 8),
                    Icon(
                      isRetreat
                          ? Icons.undo_rounded
                          : isDanger
                              ? Icons.restart_alt_rounded
                              : Icons.arrow_forward_rounded,
                      size: 19,
                      color: Colors.white,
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

class _QuizOptionTile extends StatefulWidget {
  final String letter;
  final String text;
  final bool locked;
  final bool isSelected;
  final bool isCorrectOption;
  final bool userAnsweredCorrectly;
  final bool reduceMotion;
  final VoidCallback onTap;

  const _QuizOptionTile({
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
  State<_QuizOptionTile> createState() => _QuizOptionTileState();
}

class _QuizOptionTileState extends State<_QuizOptionTile> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  void didUpdateWidget(covariant _QuizOptionTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Clear hover/pressed states immediately when options lock (prevents stuck highlight)
    if (widget.locked && (_hovered || _pressed)) {
      _hovered = false;
      _pressed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool showCorrect = widget.locked && widget.isCorrectOption;
    final bool showWrong =
        widget.locked && widget.isSelected && !widget.userAnsweredCorrectly;
    final bool isDimmed = widget.locked && !showCorrect && !showWrong;

    Color bgColor = Colors.white;
    Color borderColor = const Color(0xFFCBD5E1);
    Color badgeBg = const Color(0xFFF1F5F9);
    Color badgeFg = const Color(0xFF1F2540);
    double borderWidth = 1.4;

    if (showCorrect) {
      bgColor = const Color(0xFFECFDF5);
      borderColor = const Color(0xFF22C55E);
      badgeBg = const Color(0xFF22C55E);
      badgeFg = Colors.white;
      borderWidth = 2.0;
    } else if (showWrong) {
      bgColor = const Color(0xFFFFF1F2);
      borderColor = const Color(0xFFF43F5E);
      badgeBg = const Color(0xFFF43F5E);
      badgeFg = Colors.white;
      borderWidth = 2.0;
    } else if (isDimmed) {
      bgColor = const Color(0xFFF8FAFC);
      borderColor = const Color(0xFFE2E8F0);
      badgeBg = const Color(0xFFE2E8F0);
      badgeFg = const Color(0xFF64748B);
    } else if (_hovered) {
      bgColor = const Color(0xFFFFF5F9);
      borderColor = const Color(0xFFFF4D8D);
      badgeBg = const Color(0xFFFF4D8D);
      badgeFg = Colors.white;
      borderWidth = 1.8;
    }

    final double scale = widget.reduceMotion
        ? 1.0
        : (_pressed ? 0.98 : (showCorrect ? 1.01 : 1.0));
    final double liftY =
        (!widget.locked && _hovered && !widget.reduceMotion) ? -1.5 : 0.0;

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
          onTapDown: widget.locked
              ? null
              : (_) => setState(() => _pressed = true),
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
            duration: const Duration(milliseconds: 180),
            opacity: isDimmed ? 0.50 : 1.0,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              transform: Matrix4.identity()
                ..translate(0.0, liftY)
                ..scale(scale, scale),
              transformAlignment: Alignment.center,
              constraints: const BoxConstraints(minHeight: 58),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor, width: borderWidth),
                boxShadow: (!widget.locked && _hovered)
                    ? [
                        BoxShadow(
                          color: const Color(0xFFFF4D8D).withValues(alpha: 0.14),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : const [],
              ),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: badgeBg,
                      shape: BoxShape.circle,
                    ),
                    child: showCorrect
                        ? const Icon(Icons.check_rounded,
                            size: 18, color: Colors.white)
                        : showWrong
                            ? const Icon(Icons.close_rounded,
                                size: 18, color: Colors.white)
                            : Text(
                                widget.letter,
                                style: TextStyle(
                                  color: badgeFg,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.text,
                      style: const TextStyle(
                        color: Color(0xFF1F2540),
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  ),
                  if (showCorrect)
                    const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: Icon(
                        Icons.check_circle_rounded,
                        color: Color(0xFF22C55E),
                        size: 22,
                      ),
                    )
                  else if (showWrong)
                    const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: Icon(
                        Icons.cancel_rounded,
                        color: Color(0xFFF43F5E),
                        size: 22,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniConfettiPainter extends CustomPainter {
  final double progress;
  _MiniConfettiPainter(this.progress);

  static const List<Color> _colors = [
    Color(0xFFFF4D8D),
    Color(0xFF6C5CE7),
    Color(0xFF00C2A8),
    Color(0xFFFFB84D),
    Color(0xFF22C55E),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.0 || progress >= 1.0) return;
    final double alpha = (1.0 - progress).clamp(0.0, 1.0);
    final Paint paint = Paint();

    for (int i = 0; i < 20; i++) {
      final double seed = (i * 0.6180339887) % 1.0;
      final double startX = size.width * (0.12 + seed * 0.76);
      final double angle = -math.pi * 0.2 - seed * math.pi * 0.6;
      final double speed = 90 + (i % 5) * 28;
      final double x = startX + math.cos(angle) * speed * progress;
      final double y =
          44 + math.sin(angle) * speed * progress + 190 * progress * progress;
      paint.color = _colors[i % _colors.length].withValues(alpha: alpha);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(progress * (i.isEven ? 6.0 : -6.0));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 7, height: 4),
          const Radius.circular(1.5),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _MiniConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}