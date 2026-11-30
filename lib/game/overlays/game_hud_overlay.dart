import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../jump_learn_game.dart';

class GameHudOverlay extends StatefulWidget {
  final JumpLearnGame game;
  const GameHudOverlay({super.key, required this.game});

  @override
  State<GameHudOverlay> createState() => _GameHudOverlayState();
}

class _GameHudOverlayState extends State<GameHudOverlay> {
  String _formatMs(int ms) {
    final int s = ms ~/ 1000;
    final String mStr = (s ~/ 60).toString().padLeft(2, '0');
    final String sStr = (s % 60).toString().padLeft(2, '0');
    return '$mStr:$sStr.${(ms % 1000) ~/ 100}';
  }

  @override
  Widget build(BuildContext context) {
    final GameStrings strings = GameStrings(widget.game.locale);
    final bool isNarrow = MediaQuery.sizeOf(context).width < 460;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 46,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  // Adaptive progress indicator (dots / sliding window / bar / endless)
                  IgnorePointer(
                    child: Align(
                      alignment: isNarrow ? Alignment.centerLeft : Alignment.center,
                      child: ValueListenableBuilder<int>(
                        valueListenable: widget.game.progressNotifier,
                        builder: (_, completed, __) => ValueListenableBuilder<int>(
                          valueListenable: widget.game.penaltyFlashCountNotifier,
                          builder: (_, flashToken, __) => _AdaptiveProgress(
                            total: widget.game.totalPlatforms,
                            completed: completed,
                            isEndless: widget.game.isEndless,
                            flashToken: flashToken,
                            isNarrow: isNarrow,
                            strings: strings,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Stopwatch + floating "+3s" penalty toast + mute button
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
                              builder: (_, ms, __) => Container(
                                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF161A23).withValues(alpha: 0.88),
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.timer_outlined, size: 16, color: Color(0xFFCBD5E1)),
                                    const SizedBox(width: 6),
                                    Text(
                                      _formatMs(ms),
                                      style: const TextStyle(
                                        color: Color(0xFFF8FAFC),
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                        fontFeatures: [FontFeature.tabularFigures()],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Positioned(
                              top: 40,
                              child: ValueListenableBuilder<int>(
                                valueListenable: widget.game.penaltyToastEventNotifier,
                                builder: (_, token, __) {
                                  if (token == 0) return const SizedBox.shrink();
                                  return _TimerPenaltyToast(
                                    key: ValueKey(token),
                                    seconds: widget.game.lastPenaltyDeltaMs ~/ 1000,
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 8),
                        Material(
                          color: const Color(0xFF161A23).withValues(alpha: 0.88),
                          shape: CircleBorder(
                            side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                          ),
                          child: IconButton(
                            iconSize: 20,
                            tooltip: widget.game.isMuted
                                ? strings.unmuteTooltip
                                : strings.muteTooltip,
                            icon: Icon(
                              widget.game.isMuted
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                              color: widget.game.isMuted
                                  ? const Color(0xFF64748B)
                                  : const Color(0xFFF8FAFC),
                            ),
                            onPressed: () =>
                                setState(() => widget.game.isMuted = !widget.game.isMuted),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            // First-run only animated hold-and-release guide
            ValueListenableBuilder<int>(
              valueListenable: widget.game.progressNotifier,
              builder: (_, progress, __) {
                if (progress > 0 || JumpLearnGame.hasCompletedOnboardingHint) {
                  return const SizedBox.shrink();
                }
                return ValueListenableBuilder<GamePhase>(
                  valueListenable: widget.game.phaseNotifier,
                  builder: (_, phase, __) {
                    if (phase != GamePhase.readyToJump) return const SizedBox.shrink();
                    return IgnorePointer(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: _FirstJumpHint(label: strings.holdHint),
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

class _AdaptiveProgress extends StatefulWidget {
  final int total;
  final int completed;
  final bool isEndless;
  final int flashToken;
  final bool isNarrow;
  final GameStrings strings;

  const _AdaptiveProgress({
    required this.total,
    required this.completed,
    required this.isEndless,
    required this.flashToken,
    required this.isNarrow,
    required this.strings,
  });

  @override
  State<_AdaptiveProgress> createState() => _AdaptiveProgressState();
}

class _AdaptiveProgressState extends State<_AdaptiveProgress>
    with TickerProviderStateMixin {
  late final AnimationController _pulse;
  late final AnimationController _flash;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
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
    final BoxDecoration pill = BoxDecoration(
      color: const Color(0xFF161A23).withValues(alpha: 0.88),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
    );

    // Endless mode: counter only
    if (widget.isEndless || widget.total <= 0) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: pill,
        child: Text(
          widget.strings.endlessQuestionLabel(widget.completed + 1),
          style: const TextStyle(
            color: Color(0xFFF8FAFC),
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    // 16+ questions: thin progress bar + "7 / 20"
    if (widget.total >= 16) {
      final double ratio = (widget.completed / widget.total).clamp(0.0, 1.0);
      return AnimatedBuilder(
        animation: _flash,
        builder: (_, __) {
          final bool flashing =
              _flash.isAnimating && math.sin(_flash.value * math.pi * 6) > 0;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: pill,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: widget.isNarrow ? 82 : 124,
                  height: 6,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Stack(
                      children: [
                        Container(color: Colors.white.withValues(alpha: 0.14)),
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: ratio,
                          child: Container(
                            color: flashing
                                ? const Color(0xFFFF4D6D)
                                : const Color(0xFFF43F8E),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${widget.completed} / ${widget.total}',
                  style: TextStyle(
                    color: flashing
                        ? const Color(0xFFFF4D6D)
                        : const Color(0xFFF8FAFC),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          );
        },
      );
    }

    // 1–8 full dots; 9–15 compact dots (auto 7-dot sliding window on narrow screens)
    final bool compact = widget.total >= 9;
    final bool sliding = widget.isNarrow && widget.total > 9;
    final int activeIdx = widget.completed.clamp(0, widget.total - 1);

    int start = 0;
    int end = widget.total - 1;
    if (sliding) {
      start = (activeIdx - 3).clamp(0, math.max(0, widget.total - 7));
      end = math.min(widget.total - 1, start + 6);
      start = math.max(0, end - 6);
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12, vertical: 8),
      decoration: pill,
      child: AnimatedBuilder(
        animation: Listenable.merge([_pulse, _flash]),
        builder: (_, __) {
          final double pulseScale = 1.0 + _pulse.value * 0.18;
          final bool flashOn =
              _flash.isAnimating && math.sin(_flash.value * math.pi * 6) > 0;

          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = start; i <= end; i++)
                _buildDot(
                  isDone: i < widget.completed,
                  isCurrent: i == widget.completed && widget.completed < widget.total,
                  compact: compact,
                  pulseScale: pulseScale,
                  flashOn: flashOn,
                  edgeFade: sliding &&
                      ((i == start && start > 0) ||
                          (i == end && end < widget.total - 1)),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDot({
    required bool isDone,
    required bool isCurrent,
    required bool compact,
    required double pulseScale,
    required bool flashOn,
    required bool edgeFade,
  }) {
    final double base = compact ? 7.5 : 9.0;
    final double active = compact ? 11.5 : 13.0;
    final Color curColor =
        flashOn ? const Color(0xFFFF4D6D) : const Color(0xFFF43F8E);

    final Widget dot = isDone
        ? Container(
            width: base,
            height: base,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFF43F8E),
            ),
          )
        : isCurrent
            ? Transform.scale(
                scale: flashOn ? 1.25 : pulseScale,
                child: Container(
                  width: active,
                  height: active,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: flashOn
                        ? const Color(0xFFFF4D6D).withValues(alpha: 0.35)
                        : const Color(0xFF161A23),
                    border: Border.all(color: curColor, width: 2.3),
                    boxShadow: [
                      BoxShadow(
                        color: curColor.withValues(alpha: 0.55),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              )
            : Container(
                width: base,
                height: base,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFF64748B).withValues(alpha: 0.85),
                    width: 1.5,
                  ),
                ),
              );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: compact ? 2.8 : 4.2),
      child: Opacity(opacity: edgeFade ? 0.38 : 1.0, child: dot),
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
            offset: Offset(0, -12.0 * t),
            child: Opacity(
              opacity: op.clamp(0.0, 1.0),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF4D6D).withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFF4D6D).withValues(alpha: 0.7)),
                ),
                child: Text(
                  '+${widget.seconds}s',
                  style: const TextStyle(
                    color: Color(0xFFFF6B81),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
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
  final String label;
  const _FirstJumpHint({required this.label});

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
    )..repeat();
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
          final bool holding = _c.value < 0.65;
          final double p = holding ? _c.value / 0.65 : 0.0;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF161A23).withValues(alpha: 0.90),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            ),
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
                                color: const Color(0xFFF43F8E)
                                    .withValues(alpha: (1.0 - p).clamp(0.0, 1.0)),
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                      Icon(
                        Icons.touch_app_rounded,
                        size: holding ? 18 : 20,
                        color: const Color(0xFFF43F8E),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  widget.label,
                  style: const TextStyle(
                    color: Color(0xFFF1F5F9),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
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