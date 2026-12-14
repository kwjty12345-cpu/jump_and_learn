import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:jump_and_learn/core/models/app_models.dart';

enum _RandomPenaltyType {
  stepBack1,
  stepBack2,
  stun5to10s,
}

class QuizOverlayDialog extends StatefulWidget {
  final List<QuestionModel> questions;
  final bool isPenaltyReanswer;
  final VoidCallback onQuizCompleted;
  final VoidCallback? onReviveFailed;
  final ValueChanged<bool>? onAnswerSubmitted;
  final ValueChanged<int>? onKnockbackPenalty;

  const QuizOverlayDialog({
    super.key,
    required this.questions,
    this.isPenaltyReanswer = false,
    required this.onQuizCompleted,
    this.onReviveFailed,
    this.onAnswerSubmitted,
    this.onKnockbackPenalty,
  });

  @override
  State<QuizOverlayDialog> createState() => _QuizOverlayDialogState();
}

class _QuizOverlayDialogState extends State<QuizOverlayDialog> {
  static const Color _pink = Color(0xFFF06292);
  static const Color _darkPink = Color(0xFFDB3975);

  final Random _random = Random();

  int _currentIndex = 0;
  int? _selectedIndex;
  bool _hasSubmitted = false;
  bool _isCorrect = false;

  // Random penalty state (for normal checkpoint wrong answers)
  _RandomPenaltyType? _activePenalty;
  Timer? _stunTimer;
  int _stunSecondsRemaining = 0;
  int _totalStunSeconds = 0;
  int _knockbackSteps = 0;

  bool get _isStunned =>
      _activePenalty == _RandomPenaltyType.stun5to10s &&
      _stunSecondsRemaining > 0;

  QuestionModel get _currentQuestion => widget.questions[_currentIndex];
  bool get _isLastQuestion => _currentIndex >= widget.questions.length - 1;

  @override
  void dispose() {
    _stunTimer?.cancel();
    super.dispose();
  }

  void _startStunCountdown(int seconds) {
    _stunTimer?.cancel();
    _totalStunSeconds = seconds;
    _stunSecondsRemaining = seconds;

    _stunTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_stunSecondsRemaining <= 1) {
        timer.cancel();
        setState(() {
          _stunSecondsRemaining = 0;
        });
      } else {
        setState(() {
          _stunSecondsRemaining--;
        });
      }
    });
  }

  void _rollRandomPenalty() {
    const pool = _RandomPenaltyType.values;
    final picked = pool[_random.nextInt(pool.length)];
    _activePenalty = picked;

    switch (picked) {
      case _RandomPenaltyType.stepBack1:
        _knockbackSteps = 1;
      case _RandomPenaltyType.stepBack2:
        _knockbackSteps = 2;
      case _RandomPenaltyType.stun5to10s:
        _knockbackSteps = 0;
        final randomSeconds = 5 + _random.nextInt(6); // 5 to 10 seconds
        _startStunCountdown(randomSeconds);
    }
  }

  void _onSelectOption(int index) {
    if (_hasSubmitted) return;

    final isCorrect = index == _currentQuestion.correctIndex;
    final shouldTriggerRandomPenalty = !widget.isPenaltyReanswer && !isCorrect;

    setState(() {
      _selectedIndex = index;
      _hasSubmitted = true;
      _isCorrect = isCorrect;
      if (shouldTriggerRandomPenalty) {
        _rollRandomPenalty();
      }
    });

    widget.onAnswerSubmitted?.call(isCorrect);
  }

  void _onActionPressed() {
    if (_isStunned) return;

    // 1. 跳下格子复活挑战：答对回到上一个，答错回到起点
    if (widget.isPenaltyReanswer) {
      if (_isCorrect) {
        widget.onQuizCompleted();
      } else {
        widget.onReviveFailed?.call();
      }
      return;
    }

    // 2. 正常跳上平台答错：如果抽中退回 1-2 格，先通知游戏角色后退
    if (_knockbackSteps > 0) {
      widget.onKnockbackPenalty?.call(_knockbackSteps);
      _knockbackSteps = 0;
    }

    if (!_isLastQuestion) {
      _stunTimer?.cancel();
      setState(() {
        _currentIndex++;
        _selectedIndex = null;
        _hasSubmitted = false;
        _isCorrect = false;
        _activePenalty = null;
        _stunSecondsRemaining = 0;
        _totalStunSeconds = 0;
      });
    } else {
      widget.onQuizCompleted();
    }
  }

  String _getPenaltyBannerTitle() {
    return switch (_activePenalty) {
      _RandomPenaltyType.stepBack1 =>
        'Random Penalty: Knocked back 1 platform!',
      _RandomPenaltyType.stepBack2 =>
        'Random Penalty: Knocked back 2 platforms!',
      _RandomPenaltyType.stun5to10s => _isStunned
          ? 'Random Penalty: Stunned for $_stunSecondsRemaining s...'
          : 'Stun finished ($_totalStunSeconds s). You may continue!',
      null => 'Not quite right',
    };
  }

  String _getButtonText() {
    if (widget.isPenaltyReanswer) {
      return _isCorrect
          ? 'Return to Previous Platform'
          : 'Restart from Beginning';
    }
    if (_isStunned) {
      return 'Stunned (${_stunSecondsRemaining}s)...';
    }
    if (_knockbackSteps > 0) {
      return 'Step Back $_knockbackSteps ${_knockbackSteps == 1 ? 'Tile' : 'Tiles'} & Continue';
    }
    return _isLastQuestion
        ? 'Continue & Jump'
        : 'Next Question (${_currentIndex + 2}/${widget.questions.length})';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.questions.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final isPenalty = widget.isPenaltyReanswer;
    final accentColor = isPenalty ? const Color(0xFFE11D48) : _darkPink;
    final isKnockback = _knockbackSteps > 0;

    return Material(
      color: Colors.black.withValues(alpha: 0.62),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Container(
            margin: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top status header banner
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isPenalty
                              ? const [Color(0xFFBE123C), Color(0xFFE11D48)]
                              : const [_darkPink, _pink],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              isPenalty
                                  ? Icons.local_fire_department_rounded
                                  : Icons.quiz_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isPenalty
                                      ? 'FALL REVIVE CHALLENGE'
                                      : 'CHECKPOINT QUIZ',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isPenalty
                                      ? 'Right = previous tile · Wrong = restart'
                                      : 'Wrong answer: step back 1–2 tiles or 5–10s stun!',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!isPenalty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${_currentIndex + 1} / ${widget.questions.length}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _currentQuestion.prompt,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              height: 1.4,
                              color: const Color(0xFF1F2937),
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Options list
                          ...List.generate(_currentQuestion.options.length,
                              (index) {
                            final optionText = _currentQuestion.options[index];
                            final letter = String.fromCharCode(65 + index);
                            final isSelected = _selectedIndex == index;
                            final isCorrectOption =
                                index == _currentQuestion.correctIndex;

                            Color cardBg = const Color(0xFFFFF8FA);
                            Color borderColor = const Color(0xFFF8BBD0);
                            Color badgeBg = const Color(0xFFFCE4EC);
                            Color badgeFg = _darkPink;
                            IconData? statusIcon;

                            if (_hasSubmitted) {
                              if (isCorrectOption) {
                                cardBg = const Color(0xFFECFDF5);
                                borderColor = const Color(0xFF10B981);
                                badgeBg = const Color(0xFF10B981);
                                badgeFg = Colors.white;
                                statusIcon = Icons.check_circle_rounded;
                              } else if (isSelected && !_isCorrect) {
                                cardBg = const Color(0xFFFFF1F2);
                                borderColor = const Color(0xFFF43F5E);
                                badgeBg = const Color(0xFFF43F5E);
                                badgeFg = Colors.white;
                                statusIcon = Icons.cancel_rounded;
                              } else {
                                cardBg = Colors.grey.shade50;
                                borderColor = Colors.grey.shade200;
                                badgeBg = Colors.grey.shade200;
                                badgeFg = Colors.grey.shade600;
                              }
                            }

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: _hasSubmitted
                                    ? null
                                    : () => _onSelectOption(index),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 13,
                                  ),
                                  decoration: BoxDecoration(
                                    color: cardBg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: borderColor,
                                      width: (_hasSubmitted &&
                                              (isCorrectOption || isSelected))
                                          ? 2
                                          : 1.2,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 30,
                                        height: 30,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: badgeBg,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Text(
                                          letter,
                                          style: TextStyle(
                                            color: badgeFg,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          optionText,
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w500,
                                            color: Color(0xFF1F2937),
                                          ),
                                        ),
                                      ),
                                      if (statusIcon != null) ...[
                                        const SizedBox(width: 8),
                                        Icon(
                                          statusIcon,
                                          color: borderColor,
                                          size: 22,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),

                          // Feedback & random penalty card
                          if (_hasSubmitted) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: _isCorrect
                                    ? const Color(0xFFECFDF5)
                                    : isPenalty
                                        ? const Color(0xFFFFF1F2)
                                        : isKnockback
                                            ? const Color(0xFFFFFBEB)
                                            : const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: _isCorrect
                                      ? const Color(0xFFA7F3D0)
                                      : isPenalty
                                          ? const Color(0xFFFECDD3)
                                          : isKnockback
                                              ? const Color(0xFFFDE68A)
                                              : const Color(0xFF93C5FD),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        _isCorrect
                                            ? Icons.verified_rounded
                                            : isPenalty
                                                ? Icons.info_rounded
                                                : isKnockback
                                                    ? Icons.undo_rounded
                                                    : Icons.ac_unit_rounded,
                                        size: 19,
                                        color: _isCorrect
                                            ? const Color(0xFF047857)
                                            : isPenalty
                                                ? const Color(0xFFBE123C)
                                                : isKnockback
                                                    ? const Color(0xFFB45309)
                                                    : const Color(0xFF1D4ED8),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          _isCorrect
                                              ? (isPenalty
                                                  ? 'Correct! Returning to previous platform.'
                                                  : 'Spot on!')
                                              : isPenalty
                                                  ? 'Wrong answer! Restarting from the beginning.'
                                                  : _getPenaltyBannerTitle(),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                            color: _isCorrect
                                                ? const Color(0xFF047857)
                                                : isPenalty
                                                    ? const Color(0xFFBE123C)
                                                    : isKnockback
                                                        ? const Color(
                                                            0xFFB45309,
                                                          )
                                                        : const Color(
                                                            0xFF1D4ED8,
                                                          ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (_isStunned) ...[
                                    const SizedBox(height: 10),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: LinearProgressIndicator(
                                        value: _totalStunSeconds > 0
                                            ? _stunSecondsRemaining /
                                                _totalStunSeconds
                                            : 0,
                                        minHeight: 6,
                                        backgroundColor:
                                            const Color(0xFFDBEAFE),
                                        color: const Color(0xFF2563EB),
                                      ),
                                    ),
                                  ],
                                  if (_currentQuestion
                                      .explanation.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      _currentQuestion.explanation,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        height: 1.4,
                                        color: Color(0xFF374151),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: _isStunned ? null : _onActionPressed,
                              style: FilledButton.styleFrom(
                                backgroundColor: isKnockback
                                    ? const Color(0xFFD97706)
                                    : (isPenalty && !_isCorrect)
                                        ? const Color(0xFFE11D48)
                                        : accentColor,
                                disabledBackgroundColor:
                                    const Color(0xFF93C5FD),
                                disabledForegroundColor: Colors.white,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 15),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              icon: Icon(
                                _isStunned
                                    ? Icons.ac_unit_rounded
                                    : isKnockback
                                        ? Icons.undo_rounded
                                        : (isPenalty && !_isCorrect)
                                            ? Icons.restart_alt_rounded
                                            : Icons.arrow_forward_rounded,
                              ),
                              label: Text(
                                _getButtonText(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
                        ],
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