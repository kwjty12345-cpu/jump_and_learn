import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/motion.dart';
import '../../../core/theme/app_tokens.dart';

/// Compact Neo-Arcade countdown pill with tabular timer and smooth progress bar.
/// Switches from `sun` to `tomato` when [isUrgent] is true (e.g. <= 30s left).
class CountdownBanner extends StatelessWidget {
  final String time;
  final double progress;
  final bool isUrgent;
  final bool compact;

  const CountdownBanner({
    super.key,
    required this.time,
    this.progress = 1.0,
    this.isUrgent = false,
    this.compact = true,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final double clamped = progress.clamp(0.0, 1.0);

    final Color pillBg = isUrgent ? tokens.tomatoSoft : tokens.sunSoft;
    final Color barFill = isUrgent ? tokens.tomato : tokens.primary;
    final Color accentIcon = isUrgent ? tokens.error : tokens.ink;

    if (compact) {
      return Semantics(
        label: 'Time remaining $time',
        child: AnimatedContainer(
          duration: reduceMotion
              ? AppMotion.reducedMotionFade
              : const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: pillBg,
            borderRadius: BorderRadius.circular(AppRadii.input),
            border: Border.all(
              color: isUrgent ? tokens.error : tokens.outline,
              width: 2.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Symbols.timer_rounded,
                weight: 600,
                size: 18,
                color: accentIcon,
              ),
              const SizedBox(width: 6),
              Text(
                time,
                style: textTheme.titleMedium?.copyWith(
                  fontSize: 16,
                  color: isUrgent ? tokens.error : tokens.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 84,
                height: 8,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: tokens.surface,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      border: Border.all(color: tokens.outline, width: 1.2),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AnimatedFractionallySizedBox(
                        duration: reduceMotion
                            ? AppMotion.reducedMotionFade
                            : const Duration(milliseconds: 280),
                        curve: Curves.easeOut,
                        widthFactor: clamped,
                        child: ColoredBox(
                          color: barFill,
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Full-width strip for narrow mobile screens
    return Semantics(
      label: 'Time remaining $time',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: pillBg,
          border: Border(
            bottom: BorderSide(color: tokens.line, width: 1.5),
          ),
        ),
        child: Row(
          children: [
            Icon(
              Symbols.timer_rounded,
              weight: 600,
              size: 18,
              color: accentIcon,
            ),
            const SizedBox(width: 6),
            Text(
              'Time left',
              style: textTheme.bodySmall?.copyWith(
                color: tokens.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              time,
              style: textTheme.titleMedium?.copyWith(
                fontSize: 16,
                color: isUrgent ? tokens.error : tokens.ink,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                height: 10,
                decoration: BoxDecoration(
                  color: tokens.surface,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(color: tokens.outline, width: 1.5),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: AnimatedFractionallySizedBox(
                      duration: reduceMotion
                          ? AppMotion.reducedMotionFade
                          : const Duration(milliseconds: 280),
                      curve: Curves.easeOut,
                      widthFactor: clamped,
                      child: ColoredBox(
                        color: barFill,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}