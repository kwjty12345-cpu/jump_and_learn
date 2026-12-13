import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../jump_learn_game.dart';

class GameHudOverlay extends StatefulWidget {
  final JumpLearnGame game;
  const GameHudOverlay({super.key, required this.game});

  @override
  State<GameHudOverlay> createState() => _GameHudOverlayState();
}

class _GameHudOverlayState extends State<GameHudOverlay> {
  static final ui.ImageFilter _glassBlur =
      ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12);

  static const Color _inkColor = Color(0xFF1F2540);
  static const Color _primaryPink = Color(0xFFFF4D8D);
  static const Color _warmAmber = Color(0xFFF59E0B);
  static const Color _errorRed = Color(0xFFE11D48);

  String _formatMs(int ms) {
    final int s = ms ~/ 1000;
    final String mStr = (s ~/ 60).toString().padLeft(2, '0');
    final String sStr = (s % 60).toString().padLeft(2, '0');
    return '$mStr:$sStr.${(ms % 1000) ~/ 100}';
  }

  @override
  Widget build(BuildContext context) {
    final GameStrings strings = GameStrings(widget.game.locale);
    final double width = MediaQuery.sizeOf(context).width;
    final bool isNarrow = width < 560;
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: isNarrow ? 12 : 20,
          vertical: isNarrow ? 10 : 14,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 48,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  // Left: Show clear high-contrast Perfect Streak pill ONLY when streak >= 2
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IgnorePointer(
                      child: ValueListenableBuilder<int>(
                        valueListenable: widget.game.perfectStreakNotifier,
                        builder: (_, streak, __) {
                          if (streak < 2 || isNarrow) {
                            return const SizedBox.shrink();
                          }
                          return _GlassPill(
                            blur: _glassBlur,
                            tint: const Color(0xFFFEF3C7),
                            borderColor: _warmAmber.withValues(alpha: 0.85),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 7),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.local_fire_department_rounded,
                                  size: 17,
                                  color: Color(0xFFEA580C),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  strings.streakBadge(streak),
                                  style: const TextStyle(
                                    color: Color(0xFF7C2D12),
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  // Center (or Left on narrow screens): Clear Checkpoint Progress Stepper
                  IgnorePointer(
                    child: Align(
                      alignment:
                          isNarrow ? Alignment.centerLeft : Alignment.center,
                      child: ValueListenableBuilder<int>(
                        valueListenable: widget.game.progressNotifier,
                        builder: (_, completed, __) =>
                            ValueListenableBuilder<int>(
                          valueListenable:
                              widget.game.penaltyFlashCountNotifier,
                          builder: (_, flashToken, __) => _AdaptiveProgress(
                            blur: _glassBlur,
                            total: widget.game.totalPlatforms,
                            completed: completed,
                            isEndless: widget.game.isEndless,
                            flashToken: flashToken,
                            isNarrow: isNarrow,
                            reduceMotion: reduceMotion,
                            strings: strings,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Right: Monospace Stopwatch + "+Xs" toast + unmistakable ON/OFF audio toggle
                  Align(
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            ValueListenableBuilder<int>(
                              valueListenable: widget.game.elapsedMsNotifier,
                              builder: (_, ms, __) =>
                                  ValueListenableBuilder<int>(
                                valueListenable:
                                    widget.game.penaltyFlashCountNotifier,
                                builder: (_, flashToken, __) {
                                  final int targetMs =
                                      widget.game.stats.threeStarMaxSeconds *
                                          1000;
                                  final bool isCritical = ms > targetMs;
                                  final bool isWarning =
                                      !isCritical && ms > targetMs * 0.8;
                                  final Color timeColor = isCritical
                                      ? _errorRed
                                      : (isWarning
                                          ? const Color(0xFFB45309)
                                          : _inkColor);

                                  return _ShakeOnToken(
                                    token: flashToken,
                                    enabled: !reduceMotion,
                                    child: _GlassPill(
                                      blur: _glassBlur,
                                      borderColor: isCritical
                                          ? _errorRed.withValues(alpha: 0.65)
                                          : Colors.white.withValues(alpha: 0.88),
                                      padding: EdgeInsets.symmetric(
                                        horizontal: isNarrow ? 10 : 14,
                                        vertical: 8,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.timer_rounded,
                                            size: 18,
                                            color: isCritical
                                                ? _errorRed
                                                : _primaryPink,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            _formatMs(ms),
                                            style: TextStyle(
                                              color: timeColor,
                                              fontWeight: FontWeight.w800,
                                              fontSize: isNarrow ? 14 : 15.5,
                                              fontFamily: 'monospace',
                                              fontFeatures: const [
                                                FontFeature.tabularFigures()
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            Positioned(
                              top: 44,
                              child: ValueListenableBuilder<int>(
                                valueListenable:
                                    widget.game.penaltyToastEventNotifier,
                                builder: (_, token, __) {
                                  if (token == 0) {
                                    return const SizedBox.shrink();
                                  }
                                  return _TimerPenaltyToast(
                                    key: ValueKey(token),
                                    seconds:
                                        widget.game.lastPenaltyDeltaMs ~/ 1000,
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 8),
                        _AudioToggleButton(
                          blur: _glassBlur,
                          isMuted: widget.game.isMuted,
                          tooltip: widget.game.isMuted
                              ? strings.unmuteTooltip
                              : strings.muteTooltip,
                          onTap: () => setState(
                            () => widget.game.isMuted = !widget.game.isMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            // Always show clear hold-to-jump guidance on START platform before first jump
            ValueListenableBuilder<int>(
              valueListenable: widget.game.progressNotifier,
              builder: (_, progress, __) {
                if (progress > 0) return const SizedBox.shrink();
                return ValueListenableBuilder<GamePhase>(
                  valueListenable: widget.game.phaseNotifier,
                  builder: (_, phase, __) {
                    if (phase != GamePhase.readyToJump) {
                      return const SizedBox.shrink();
                    }
                    return IgnorePointer(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: _FirstJumpHint(
                          blur: _glassBlur,
                          label: strings.holdHint,
                          reduceMotion: reduceMotion,
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _AudioToggleButton extends StatelessWidget {
  final ui.ImageFilter blur;
  final bool isMuted;
  final String tooltip;
  final VoidCallback onTap;

  const _AudioToggleButton({
    required this.blur,
    required this.isMuted,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: !isMuted,
      label: tooltip,
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF334155).withValues(alpha: 0.14),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipOval(
          child: BackdropFilter(
            filter: blur,
            child: Material(
              color: isMuted
                  ? const Color(0xFFFFE4E6)
                  : Colors.white.withValues(alpha: 0.88),
              shape: CircleBorder(
                side: BorderSide(
                  color: isMuted
                      ? const Color(0xFFE11D48)
                      : Colors.white,
                  width: isMuted ? 1.8 : 1.4,
                ),
              ),
              child: SizedBox(
                width: 44,
                height: 44,
                child: IconButton(
                  iconSize: 22,
                  padding: EdgeInsets.zero,
                  tooltip: tooltip,
                  icon: Icon(
                    isMuted
                        ? Icons.volume_off_rounded
                        : Icons.volume_up_rounded,
                    color: isMuted
                        ? const Color(0xFFE11D48)
                        : const Color(0xFF1F2540),
                  ),
                  onPressed: onTap,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  final ui.ImageFilter blur;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color tint;
  final Color? borderColor;

  const _GlassPill({
    required this.blur,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    this.tint = Colors.white,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF334155).withValues(alpha: 0.13),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: blur,
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.86),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: borderColor ?? Colors.white,
                width: 1.3,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _ShakeOnToken extends StatefulWidget {
  final int token;
  final bool enabled;
  final Widget child;
  const _ShakeOnToken({
    required this.token,
    required this.enabled,
    required this.child,
  });

  @override
  State<_ShakeOnToken> createState() => _ShakeOnTokenState();
}

class _ShakeOnTokenState extends State<_ShakeOnToken>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void didUpdateWidget(covariant _ShakeOnToken oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && widget.token != oldWidget.token && widget.token > 0) {
      _c.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final double dx = _c.isAnimating
            ? math.sin(_c.value * math.pi * 6) * 5.0 * (1.0 - _c.value)
            : 0.0;
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: widget.child,
    );
  }
}

class _AdaptiveProgress extends StatefulWidget {
  final ui.ImageFilter blur;
  final int total;
  final int completed;
  final bool isEndless;
  final int flashToken;
  final bool isNarrow;
  final bool reduceMotion;
  final GameStrings strings;

  const _AdaptiveProgress({
    required this.blur,
    required this.total,
    required this.completed,
    required this.isEndless,
    required this.flashToken,
    required this.isNarrow,
    required this.reduceMotion,
    required this.strings,
  });

  @override
  State<_AdaptiveProgress> createState() => _AdaptiveProgressState();
}

class _AdaptiveProgressState extends State<_AdaptiveProgress>
    with TickerProviderStateMixin {
  late final AnimationController _pulse;
  late final AnimationController _flash;

  static const Color _inkColor = Color(0xFF1F2540);
  static const Color _primaryPink = Color(0xFFFF4D8D);
  static const Color _successGreen = Color(0xFF16A34A);
  static const Color _errorRed = Color(0xFFE11D48);
  static const Color _warmGold = Color(0xFFD97706);

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );
    if (!widget.reduceMotion) _pulse.repeat(reverse: true);
    _flash = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

  @override
  void didUpdateWidget(covariant _AdaptiveProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.flashToken != oldWidget.flashToken && widget.flashToken > 0) {
      _flash.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    _flash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isEndless || widget.total <= 0) {
      return _GlassPill(
        blur: widget.blur,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Text(
          widget.strings.endlessQuestionLabel(widget.completed + 1),
          style: const TextStyle(
            color: _inkColor,
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }

    // Long courses or narrow screens with 8+ stages: clean progress bar + stage fraction
    if (widget.total >= 11 || (widget.isNarrow && widget.total >= 7)) {
      final double ratio = (widget.completed / widget.total).clamp(0.0, 1.0);
      return AnimatedBuilder(
        animation: _flash,
        builder: (_, __) {
          final bool flashing =
              _flash.isAnimating && math.sin(_flash.value * math.pi * 6) > 0;
          return _GlassPill(
            blur: widget.blur,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.flag_rounded, size: 15, color: _primaryPink),
                const SizedBox(width: 7),
                SizedBox(
                  width: widget.isNarrow ? 76 : 136,
                  height: 8,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Stack(
                      children: [
                        Container(color: const Color(0xFFCBD5E1)),
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: ratio,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: flashing
                                    ? const [_errorRed, _errorRed]
                                    : const [_primaryPink, Color(0xFFFF7BAC)],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Text(
                  '${widget.completed} / ${widget.total}',
                  style: TextStyle(
                    color: flashing ? _errorRed : _inkColor,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          );
        },
      );
    }

    // High-contrast checkpoint stepper: ✓ done · ? active quiz · crisp numbers · Flag finish
    final bool compact = widget.total >= 8 || widget.isNarrow;

    return _GlassPill(
      blur: widget.blur,
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14, vertical: 6),
      child: AnimatedBuilder(
        animation: Listenable.merge([_pulse, _flash]),
        builder: (_, __) {
          final double pulseScale =
              widget.reduceMotion ? 1.0 : (1.0 + _pulse.value * 0.11);
          final bool flashOn =
              _flash.isAnimating && math.sin(_flash.value * math.pi * 6) > 0;

          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < widget.total; i++) ...[
                _buildNode(
                  index: i,
                  isLast: i == widget.total - 1,
                  isDone: i < widget.completed,
                  isCurrent:
                      i == widget.completed && widget.completed < widget.total,
                  compact: compact,
                  pulseScale: pulseScale,
                  flashOn: flashOn,
                ),
                if (i < widget.total - 1)
                  Container(
                    width: compact ? 7 : 11,
                    height: 2.2,
                    color: i < widget.completed
                        ? _successGreen.withValues(alpha: 0.70)
                        : const Color(0xFF94A3B8).withValues(alpha: 0.45),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildNode({
    required int index,
    required bool isLast,
    required bool isDone,
    required bool isCurrent,
    required bool compact,
    required double pulseScale,
    required bool flashOn,
  }) {
    final double size = compact ? 22.0 : 25.0;
    final Color activeColor = flashOn ? _errorRed : _primaryPink;

    if (isDone) {
      return Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: _successGreen,
        ),
        child: Icon(
          Icons.check_rounded,
          size: compact ? 14 : 16,
          color: Colors.white,
        ),
      );
    }

    if (isCurrent) {
      return Transform.scale(
        scale: flashOn ? 1.16 : pulseScale,
        child: Container(
          width: size + 3,
          height: size + 3,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: activeColor,
            boxShadow: [
              BoxShadow(
                color: activeColor.withValues(alpha: 0.45),
                blurRadius: 8,
                spreadRadius: 1,
              ),
            ],
          ),
          child: isLast
              ? const Icon(Icons.flag_rounded, size: 15, color: Colors.white)
              : const Text(
                  '?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
        ),
      );
    }

    // Upcoming quiz checkpoint or finish flag
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isLast ? const Color(0xFFFEF3C7) : Colors.white,
        border: Border.all(
          color: isLast ? _warmGold : const Color(0xFF64748B),
          width: 1.5,
        ),
      ),
      child: isLast
          ? const Icon(Icons.flag_rounded, size: 14, color: _warmGold)
          : Text(
              '${index + 1}',
              style: const TextStyle(
                color: _inkColor,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
    );
  }
}

class _TimerPenaltyToast extends StatefulWidget {
  final int seconds;
  const _TimerPenaltyToast({super.key, required this.seconds});

  @override
  State<_TimerPenaltyToast> createState() => _TimerPenaltyToastState();
}

class _TimerPenaltyToastState extends State<_TimerPenaltyToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final double t = _c.value;
          final double op = t < 0.25 ? t / 0.25 : (1.0 - (t - 0.25) / 0.75);
          return Transform.translate(
            offset: Offset(0, -14.0 * t),
            child: Opacity(
              opacity: op.clamp(0.0, 1.0),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE11D48)),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFE11D48).withValues(alpha: 0.2),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Text(
                  '+${widget.seconds}s',
                  style: const TextStyle(
                    color: Color(0xFFBE123C),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FirstJumpHint extends StatefulWidget {
  final ui.ImageFilter blur;
  final String label;
  final bool reduceMotion;
  const _FirstJumpHint({
    required this.blur,
    required this.label,
    required this.reduceMotion,
  });

  @override
  State<_FirstJumpHint> createState() => _FirstJumpHintState();
}

class _FirstJumpHintState extends State<_FirstJumpHint>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    if (!widget.reduceMotion) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final bool holding = !widget.reduceMotion && _c.value < 0.65;
          final double p = holding ? _c.value / 0.65 : 0.0;
          return _GlassPill(
            blur: widget.blur,
            borderColor: const Color(0xFFFF4D8D).withValues(alpha: 0.45),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 26,
                  height: 26,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (holding)
                        Transform.scale(
                          scale: 0.75 + p * 0.65,
                          child: Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFFF4D8D)
                                    .withValues(alpha: (1.0 - p).clamp(0.0, 1.0)),
                                width: 2.2,
                              ),
                            ),
                          ),
                        ),
                      Icon(
                        Icons.touch_app_rounded,
                        size: holding ? 18 : 20,
                        color: const Color(0xFFFF4D8D),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  widget.label,
                  style: const TextStyle(
                    color: Color(0xFF1F2540),
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}