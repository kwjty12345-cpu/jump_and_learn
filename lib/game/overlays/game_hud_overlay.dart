import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_tokens.dart';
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
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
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
                  // Left: Crisp Neo-Arcade Perfect Streak badge (when streak >= 2)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IgnorePointer(
                      child: ValueListenableBuilder<int>(
                        valueListenable: widget.game.perfectStreakNotifier,
                        builder: (_, streak, _) {
                          if (streak < 2 || isNarrow) {
                            return const SizedBox.shrink();
                          }
                          return _PixelHudBox(
                            fillColor: tokens.sun,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.local_fire_department_rounded,
                                  size: 17,
                                  color: tokens.ink,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  strings.streakBadge(streak),
                                  style: textTheme.labelMedium?.copyWith(
                                    color: tokens.ink,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  // Center (or Left on narrow): Pixel Checkpoint Stepper
                  IgnorePointer(
                    child: Align(
                      alignment:
                          isNarrow ? Alignment.centerLeft : Alignment.center,
                      child: ValueListenableBuilder<int>(
                        valueListenable: widget.game.progressNotifier,
                        builder: (_, completed, _) =>
                            ValueListenableBuilder<int>(
                          valueListenable:
                              widget.game.penaltyFlashCountNotifier,
                          builder: (_, flashToken, _) => _AdaptivePixelProgress(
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

                  // Right: Monospace Stopwatch + "+Xs" pixel toast + square audio toggle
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
                              builder: (_, ms, _) =>
                                  ValueListenableBuilder<int>(
                                valueListenable:
                                    widget.game.penaltyFlashCountNotifier,
                                builder: (_, flashToken, _) {
                                  final int targetMs =
                                      widget.game.stats.threeStarMaxSeconds *
                                          1000;
                                  final bool isCritical = ms > targetMs;
                                  final bool isWarning =
                                      !isCritical && ms > targetMs * 0.8;

                                  final Color boxBg = isCritical
                                      ? tokens.tomatoSoft
                                      : (isWarning
                                          ? tokens.sunSoft
                                          : tokens.surface);
                                  final Color timeColor = isCritical
                                      ? tokens.error
                                      : tokens.text;

                                  return _ShakeOnToken(
                                    token: flashToken,
                                    enabled: !reduceMotion,
                                    child: _PixelHudBox(
                                      fillColor: boxBg,
                                      borderColor: isCritical
                                          ? tokens.error
                                          : tokens.outline,
                                      padding: EdgeInsets.symmetric(
                                        horizontal: isNarrow ? 10 : 12,
                                        vertical: 8,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.timer_rounded,
                                            size: 17,
                                            color: isCritical
                                                ? tokens.error
                                                : tokens.primary,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            _formatMs(ms),
                                            style: textTheme.titleMedium
                                                ?.copyWith(
                                              color: timeColor,
                                              fontWeight: FontWeight.w800,
                                              fontSize: isNarrow ? 14 : 15,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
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
                                builder: (_, token, _) {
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
                        _PixelAudioButton(
                          isMuted: widget.game.isMuted,
                          tooltip: widget.game.isMuted
                              ? strings.unmuteTooltip
                              : strings.muteTooltip,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(
                              () => widget.game.isMuted = !widget.game.isMuted,
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            // Hold-to-jump guidance on START platform before first jump
            ValueListenableBuilder<int>(
              valueListenable: widget.game.progressNotifier,
              builder: (_, progress, _) {
                if (progress > 0) return const SizedBox.shrink();
                return ValueListenableBuilder<GamePhase>(
                  valueListenable: widget.game.phaseNotifier,
                  builder: (_, phase, _) {
                    if (phase != GamePhase.readyToJump) {
                      return const SizedBox.shrink();
                    }
                    return IgnorePointer(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _FirstJumpHint(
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

/// Crisp Pixel × Neo-Arcade HUD box: flat fill + 2px `outline` + hard shadow.
class _PixelHudBox extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? fillColor;
  final Color? borderColor;

  const _PixelHudBox({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    this.fillColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: fillColor ?? tokens.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor ?? tokens.outline, width: 2.0),
        boxShadow: tokens.chipHardShadow,
      ),
      child: child,
    );
  }
}

class _PixelAudioButton extends StatelessWidget {
  final bool isMuted;
  final String tooltip;
  final VoidCallback onTap;

  const _PixelAudioButton({
    required this.isMuted,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        toggled: !isMuted,
        label: tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isMuted ? tokens.tomatoSoft : tokens.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isMuted ? tokens.error : tokens.outline,
                  width: 2.0,
                ),
                boxShadow: tokens.chipHardShadow,
              ),
              child: Icon(
                isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                size: 20,
                color: isMuted ? tokens.error : tokens.text,
              ),
            ),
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

/// Pixel-block checkpoint progress stepper matching `TileStrip`.
class _AdaptivePixelProgress extends StatefulWidget {
  final int total;
  final int completed;
  final bool isEndless;
  final int flashToken;
  final bool isNarrow;
  final bool reduceMotion;
  final GameStrings strings;

  const _AdaptivePixelProgress({
    required this.total,
    required this.completed,
    required this.isEndless,
    required this.flashToken,
    required this.isNarrow,
    required this.reduceMotion,
    required this.strings,
  });

  @override
  State<_AdaptivePixelProgress> createState() => _AdaptivePixelProgressState();
}

class _AdaptivePixelProgressState extends State<_AdaptivePixelProgress>
    with TickerProviderStateMixin {
  late final AnimationController _pulse;
  late final AnimationController _flash;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (!widget.reduceMotion) _pulse.repeat(reverse: true);
    _flash = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

  @override
  void didUpdateWidget(covariant _AdaptivePixelProgress oldWidget) {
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
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    if (widget.isEndless || widget.total <= 0) {
      return _PixelHudBox(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Text(
          widget.strings.endlessQuestionLabel(widget.completed + 1),
          style: textTheme.labelMedium?.copyWith(
            color: tokens.text,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }

    // Long courses or narrow screens: chunky pixel bar + stage counter
    if (widget.total >= 11 || (widget.isNarrow && widget.total >= 7)) {
      final double ratio = (widget.completed / widget.total).clamp(0.0, 1.0);
      return AnimatedBuilder(
        animation: _flash,
        builder: (_, _) {
          final bool flashing =
              _flash.isAnimating && math.sin(_flash.value * math.pi * 6) > 0;
          return _PixelHudBox(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.flag_rounded,
                  size: 16,
                  color: flashing ? tokens.error : tokens.primary,
                ),
                const SizedBox(width: 7),
                Container(
                  width: widget.isNarrow ? 76 : 132,
                  height: 10,
                  decoration: BoxDecoration(
                    color: tokens.surfaceAlt,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: tokens.outline, width: 1.5),
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: ratio,
                      child: Container(
                        decoration: BoxDecoration(
                          color: flashing ? tokens.tomato : tokens.lime,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${widget.completed}/${widget.total}',
                  style: textTheme.labelMedium?.copyWith(
                    color: flashing ? tokens.error : tokens.text,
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

    final bool compact = widget.total >= 8 || widget.isNarrow;

    return _PixelHudBox(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: 6,
      ),
      child: AnimatedBuilder(
        animation: Listenable.merge([_pulse, _flash]),
        builder: (_, _) {
          final double pulseScale =
              widget.reduceMotion ? 1.0 : (1.0 + _pulse.value * 0.08);
          final bool flashOn =
              _flash.isAnimating && math.sin(_flash.value * math.pi * 6) > 0;

          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < widget.total; i++) ...[
                _buildPixelNode(
                  tokens: tokens,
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
                    width: compact ? 5 : 8,
                    height: 3,
                    color: i < widget.completed ? tokens.outline : tokens.line,
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildPixelNode({
    required AppTokens tokens,
    required int index,
    required bool isLast,
    required bool isDone,
    required bool isCurrent,
    required bool compact,
    required double pulseScale,
    required bool flashOn,
  }) {
    final double size = compact ? 22.0 : 24.0;

    if (isDone) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: tokens.lime,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: tokens.outline, width: 1.8),
        ),
        child: Icon(
          Icons.check_rounded,
          size: compact ? 14 : 15,
          color: tokens.ink,
        ),
      );
    }

    if (isCurrent) {
      return Transform.scale(
        scale: flashOn ? 1.14 : pulseScale,
        child: Container(
          width: size + 2,
          height: size + 2,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: flashOn ? tokens.tomato : tokens.primary,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: tokens.outline, width: 2.0),
          ),
          child: isLast
              ? Icon(Icons.flag_rounded, size: 14, color: tokens.ink)
              : Text(
                  '?',
                  style: TextStyle(
                    color: tokens.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isLast ? tokens.sun : tokens.surfaceAlt,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: isLast ? tokens.outline : tokens.line,
          width: 1.6,
        ),
      ),
      child: isLast
          ? Icon(Icons.flag_rounded, size: 13, color: tokens.ink)
          : Text(
              '${index + 1}',
              style: TextStyle(
                color: tokens.textSecondary,
                fontSize: 11,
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
    final tokens = context.tokens;

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) {
          final double t = _c.value;
          final double op = t < 0.25 ? t / 0.25 : (1.0 - (t - 0.25) / 0.75);
          return Transform.translate(
            offset: Offset(0, -14.0 * t),
            child: Opacity(
              opacity: op.clamp(0.0, 1.0),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: tokens.tomato,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: tokens.outline, width: 1.8),
                  boxShadow: tokens.chipHardShadow,
                ),
                child: Text(
                  '+${widget.seconds}s',
                  style: TextStyle(
                    color: tokens.ink,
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
  final String label;
  final bool reduceMotion;
  const _FirstJumpHint({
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
      duration: const Duration(milliseconds: 1500),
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
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) {
          final bool holding = !widget.reduceMotion && _c.value < 0.60;
          return _PixelHudBox(
            fillColor: tokens.surface,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: holding ? tokens.primary : tokens.sun,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: tokens.outline, width: 1.8),
                  ),
                  child: Icon(
                    Icons.touch_app_rounded,
                    size: 16,
                    color: tokens.ink,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  widget.label,
                  style: textTheme.labelMedium?.copyWith(
                    color: tokens.text,
                    fontWeight: FontWeight.w700,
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