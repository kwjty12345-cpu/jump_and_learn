import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/arcade_widgets.dart';

class _ChallengeTier {
  final String value;
  final String title;
  final String description;
  final int stars;

  const _ChallengeTier({
    required this.value,
    required this.title,
    required this.description,
    required this.stars,
  });
}

class DifficultySheet extends StatelessWidget {
  final String selectedDifficulty;
  final String? recommendedDifficulty;
  final ValueChanged<String> onDifficultyChanged;
  final int stepNumber;
  final bool isMobile;

  const DifficultySheet({
    super.key,
    required this.selectedDifficulty,
    required this.onDifficultyChanged,
    this.recommendedDifficulty,
    this.stepNumber = 3,
    this.isMobile = false,
  });

  static const List<_ChallengeTier> _tiers = <_ChallengeTier>[
    _ChallengeTier(
      value: 'easy',
      title: 'Easy',
      description: 'Core concepts at a comfortable pace.',
      stars: 1,
    ),
    _ChallengeTier(
      value: 'medium',
      title: 'Medium',
      description: 'Balanced review with applied questions.',
      stars: 2,
    ),
    _ChallengeTier(
      value: 'hard',
      title: 'Hard',
      description: 'Tougher questions for full mastery.',
      stars: 3,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final String normalized = selectedDifficulty.toLowerCase();
    final String? normalizedRecommended =
        recommendedDifficulty?.trim().toLowerCase();

    final _ChallengeTier activeTier = _tiers.firstWhere(
      (t) => t.value == normalized,
      orElse: () => _tiers[1],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepHeader(
          stepNumber: stepNumber,
          title: 'Challenge tier',
          isCompleted: _tiers.any((t) => t.value == normalized),
        ),
        const SizedBox(height: AppSpacing.s12),
        Focus(
          onKeyEvent: (_, event) {
            if (event is! KeyDownEvent) return KeyEventResult.ignored;
            final int currentIdx =
                _tiers.indexWhere((t) => t.value == normalized);
            final int safeIdx = currentIdx == -1 ? 1 : currentIdx;

            if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
                event.logicalKey == LogicalKeyboardKey.arrowDown) {
              HapticFeedback.selectionClick();
              onDifficultyChanged(_tiers[(safeIdx + 1) % _tiers.length].value);
              return KeyEventResult.handled;
            }
            if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
                event.logicalKey == LogicalKeyboardKey.arrowUp) {
              HapticFeedback.selectionClick();
              onDifficultyChanged(
                _tiers[(safeIdx - 1 + _tiers.length) % _tiers.length].value,
              );
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List<Widget>.generate(_tiers.length, (i) {
              final tier = _tiers[i];
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: i < 2 ? (isMobile ? 8 : 14) : 0,
                  ),
                  child: _buildTierCard(
                    context,
                    tier: tier,
                    isSelected: tier.value == normalized,
                    isRecommended: normalizedRecommended == tier.value,
                  ),
                ),
              );
            }),
          ),
        ),
        if (isMobile) ...[
          const SizedBox(height: 8),
          Text(
            '${activeTier.title}: ${activeTier.description}',
            style: textTheme.bodySmall?.copyWith(
              color: tokens.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTierCard(
    BuildContext context, {
    required _ChallengeTier tier,
    required bool isSelected,
    required bool isRecommended,
  }) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final Color tierColor = tokens.difficultyColor(tier.value);

    // Selected: full difficulty fill + outline + hardShadow, ALL text = ink
    final Color titleColor = isSelected ? tokens.ink : tokens.text;
    final Color descColor = isSelected ? tokens.ink : tokens.textSecondary;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        ArcadeCard(
          selected: isSelected,
          inRadioGroup: true,
          selectedFill: tierColor,
          height: isMobile ? 90 : 126,
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 12 : 14,
            vertical: 12,
          ),
          semanticsLabel:
              '${tier.title} tier, ${tier.stars} stars. ${tier.description}',
          onTap: () => onDifficultyChanged(tier.value),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment:
                isMobile ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              StarRating(
                filledStars: tier.stars,
                fillColor: isSelected ? tokens.surface : tierColor,
                size: isMobile ? 16 : 20,
                animateOnSelect: isSelected,
              ),
              SizedBox(height: isMobile ? 8 : 10),
              Text(
                tier.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleMedium?.copyWith(
                  fontSize: isMobile ? 15 : 17,
                  color: titleColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (!isMobile) ...[
                const SizedBox(height: 2),
                Text(
                  tier.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: descColor,
                    fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (isRecommended && !isMobile)
          Positioned(
            top: -10,
            right: 10,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: tokens.ink,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(color: tokens.outline, width: 1.5),
                ),
                child: Text(
                  'Recommended',
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: tokens.sun,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}