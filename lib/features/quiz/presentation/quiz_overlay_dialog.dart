import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jump_and_learn/core/models/app_models.dart';

class QuizOverlayDialog extends StatefulWidget {
  final List<QuestionModel> questions;
  final bool isPenaltyReanswer;
  final VoidCallback onQuizCompleted;
  final VoidCallback? onReviveFailed;

  /// 玩家每次选择答案时触发（参数：是否答对）。
  /// 普通检查点和惩罚重答都会触发，可用 [isPenaltyReanswer] 在外部区分。
  final ValueChanged<bool>? onAnswerSubmitted;

  const QuizOverlayDialog({
    super.key,
    required this.questions,
    this.isPenaltyReanswer = false,
    required this.onQuizCompleted,
    this.onReviveFailed,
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
  static const Color _errorDark = Color(0xFF9F1239);

  late final AnimationController _enterCtrl;
  late final AnimationController _shakeCtrl;
  late final AnimationController _confettiCtrl;
  late final FocusNode _focusNode;

  int _currentIndex = 0;
  int? _selectedIndex;
  bool _hasSubmitted = false;
  bool _isCorrect = false;

  QuestionModel get _currentQuestion => widget.questions[_currentIndex];
  bool get _isLastQuestion => _currentIndex >= widget.questions.length - 1;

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
    setState(() {
      _selectedIndex = index;
      _hasSubmitted = true;
      _isCorrect = isCorrect;
    });

    if (isCorrect) {
      HapticFeedback.lightImpact();
      _confettiCtrl.forward(from: 0.0);
    } else {
      HapticFeedback.mediumImpact();
      _shakeCtrl.forward(from: 0.0);
    }

    widget.onAnswerSubmitted?.call(isCorrect);
  }

  void _onActionPressed() {
    if (!_hasSubmitted) return;

    if (widget.isPenaltyReanswer) {
      if (_isCorrect) {
        widget.onQuizCompleted();
      } else {
        widget.onReviveFailed?.call();
      }
      return;
    }

    if (!_isLastQuestion) {
      _confettiCtrl.reset();
      _shakeCtrl.reset();
      setState(() {
        _currentIndex++;
        _selectedIndex = null;
        _hasSubmitted = false;
        _isCorrect = false;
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
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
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

    final Widget dialogCard = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: isMobile ? size.width : 540,
        maxHeight: size.height * (isMobile ? 0.86 : 0.88),
      ),
      child: Container(
        margin: isMobile
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: isMobile
              ? const BorderRadius.vertical(top: Radius.circular(28))
              : BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1F2540).withValues(alpha: 0.16),
              blurRadius: 36,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: isMobile
              ? const BorderRadius.vertical(top: Radius.circular(28))
              : BorderRadius.circular(24),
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
                                color: const Color(0xFFFFF7ED),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFFDBA74),
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.shield_rounded,
                                    size: 18,
                                    color: Color(0xFFEA580C),
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Answer correctly to revive on your platform, or restart from the beginning.',
                                      style: TextStyle(
                                        color: Color(0xFF9A3412),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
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

                          // Large option cards (min 56px height)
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

                          // Rich Feedback Card
                          if (_hasSubmitted) ...[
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
            color: const Color(0xFFEAF4FF).withValues(alpha: 0.36),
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

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isRevive
              ? const [Color(0xFFF43F5E), Color(0xFFFB923C)]
              : const [_primaryPink, _primaryPinkLight],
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
              isRevive
                  ? Icons.favorite_rounded
                  : Icons.quiz_rounded,
              color: Colors.white,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isRevive ? 'Fall Revive Challenge' : 'Checkpoint Quiz',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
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

  Widget _buildFeedbackCard(String correctLetter) {
    final bool isReviveFail = widget.isPenaltyReanswer && !_isCorrect;
    final Color bg = _isCorrect
        ? const Color(0xFFECFDF5)
        : const Color(0xFFFFF7ED);
    final Color border = _isCorrect
        ? const Color(0xFF86EFAC)
        : const Color(0xFFFDBA74);
    final Color titleColor = _isCorrect ? _successDark : _errorDark;
    final IconData icon = _isCorrect
        ? Icons.check_circle_rounded
        : Icons.info_rounded;
    final Color iconColor = _isCorrect ? _successGreen : _errorCoral;

    final String headline = _isCorrect
        ? 'Great job! Spot on.'
        : isReviveFail
            ? 'Revive missed — correct answer is $correctLetter.'
            : 'Keep going! The correct answer is $correctLetter.';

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
    final bool enabled = _hasSubmitted;
    final bool isDanger = widget.isPenaltyReanswer && !_isCorrect && enabled;
    final List<Color> gradientColors = !enabled
        ? const [Color(0xFFE2E8F0), Color(0xFFE2E8F0)]
        : isDanger
            ? const [Color(0xFFF43F5E), Color(0xFFE11D48)]
            : const [_primaryPink, _primaryPinkLight];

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
                    color: (isDanger ? _errorCoral : _primaryPink)
                        .withValues(alpha: 0.34),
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
                  Text(
                    _getButtonText(),
                    style: TextStyle(
                      color: enabled ? Colors.white : _mutedInk,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                  if (enabled) ...[
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.arrow_forward_rounded,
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