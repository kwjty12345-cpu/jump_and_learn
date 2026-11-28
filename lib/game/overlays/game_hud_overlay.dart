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
    final int totalSeconds = ms ~/ 1000;
    final int minutes = totalSeconds ~/ 60;
    final int seconds = totalSeconds % 60;
    final int tenths = (ms % 1000) ~/ 100;
    final String mStr = minutes.toString().padLeft(2, '0');
    final String sStr = seconds.toString().padLeft(2, '0');
    return '$mStr:$sStr.$tenths';
  }

  @override
  Widget build(BuildContext context) {
    final GameStrings strings = GameStrings(widget.game.locale);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top bar: minimalist centered progress dots + right-aligned timer & volume
            SizedBox(
              height: 44,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Minimalist progress dots (centered, zero text clutter)
                  IgnorePointer(
                    child: ValueListenableBuilder<int>(
                      valueListenable: widget.game.progressNotifier,
                      builder: (context, progress, _) {
                        return _ProgressDots(
                          total: widget.game.totalPlatforms,
                          completed: progress,
                        );
                      },
                    ),
                  ),

                  // Right-side timer + mute toggle
                  Align(
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ValueListenableBuilder<int>(
                          valueListenable: widget.game.elapsedMsNotifier,
                          builder: (context, ms, _) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: const Color(0xFFE5E7EB),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.05),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.timer_outlined,
                                    size: 16,
                                    color: Color(0xFF4B5563),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _formatMs(ms),
                                    style: const TextStyle(
                                      color: Color(0xFF1F2937),
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 8),
                        Material(
                          color: Colors.white.withValues(alpha: 0.94),
                          shape: const CircleBorder(
                            side: BorderSide(color: Color(0xFFE5E7EB)),
                          ),
                          elevation: 1,
                          shadowColor: Colors.black12,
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
                                  ? const Color(0xFF9CA3AF)
                                  : const Color(0xFF1F2937),
                            ),
                            onPressed: () {
                              setState(() {
                                widget.game.isMuted = !widget.game.isMuted;
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const Spacer(),

            // Brief animated first-jump gesture guide (auto-hides forever after 1st jump)
            ValueListenableBuilder<int>(
              valueListenable: widget.game.progressNotifier,
              builder: (context, progress, _) {
                if (progress > 0) return const SizedBox.shrink();
                return ValueListenableBuilder<GamePhase>(
                  valueListenable: widget.game.phaseNotifier,
                  builder: (context, phase, _) {
                    if (phase != GamePhase.readyToJump) {
                      return const SizedBox.shrink();
                    }
                    return IgnorePointer(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: _FirstJumpGestureHint(label: strings.holdHint),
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

class _ProgressDots extends StatelessWidget {
  final int total;
  final int completed;

  const _ProgressDots({
    required this.total,
    required this.completed,
  });

  @override
  Widget build(BuildContext context) {
    final int dotCount = total.clamp(1, 15);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(dotCount, (i) {
          final bool isDone = i < completed;
          final bool isCurrentTarget = i == completed;

          return AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: isCurrentTarget ? 11 : 8,
            height: isCurrentTarget ? 11 : 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDone
                  ? const Color(0xFFE91E63)
                  : (isCurrentTarget
                      ? Colors.white
                      : const Color(0xFFD1D5DB)),
              border: isCurrentTarget
                  ? Border.all(color: const Color(0xFFE91E63), width: 2.4)
                  : null,
            ),
          );
        }),
      ),
    );
  }
}

/// Compact animated "press & hold -> release" ripple badge for first-time players.
class _FirstJumpGestureHint extends StatefulWidget {
  final String label;

  const _FirstJumpGestureHint({required this.label});

  @override
  State<_FirstJumpGestureHint> createState() => _FirstJumpGestureHintState();
}

class _FirstJumpGestureHintState extends State<_FirstJumpGestureHint>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final double t = _controller.value;
          final bool isHolding = t < 0.65;
          final double holdProgress = isHolding ? (t / 0.65) : 0.0;
          final double ringScale = 0.75 + holdProgress * 0.65;

          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFE5E7EB)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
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
                      if (isHolding)
                        Transform.scale(
                          scale: ringScale,
                          child: Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFE91E63).withValues(
                                  alpha: (1.0 - holdProgress).clamp(0.0, 1.0),
                                ),
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                      Icon(
                        Icons.touch_app_rounded,
                        size: isHolding ? 18 : 20,
                        color: const Color(0xFFE91E63),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  widget.label,
                  style: const TextStyle(
                    color: Color(0xFF374151),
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