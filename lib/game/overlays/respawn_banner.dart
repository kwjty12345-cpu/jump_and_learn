import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../jump_learn_game.dart';

class RespawnBanner extends StatefulWidget {
  final int penaltySeconds;
  final GameLocale locale;

  const RespawnBanner({
    super.key,
    this.penaltySeconds = 3,
    this.locale = GameLocale.en,
  });

  @override
  State<RespawnBanner> createState() => _RespawnBannerState();
}

class _RespawnBannerState extends State<RespawnBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter;
  late final Animation<double> _scale;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..forward();
    _scale = Tween<double>(begin: 0.90, end: 1.0).animate(
      CurvedAnimation(parent: _enter, curve: Curves.easeOutBack),
    );
    _fade = CurvedAnimation(parent: _enter, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final GameStrings strings = GameStrings(widget.locale);
    final double screenW = MediaQuery.sizeOf(context).width;
    final bool isNarrow = screenW < 460;
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);

    final Widget card = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: isNarrow ? screenW - 36 : 360),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isNarrow ? 20 : 24,
          vertical: isNarrow ? 18 : 20,
        ),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: tokens.outline, width: 2.0),
          boxShadow: tokens.hardShadow,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: tokens.tomato,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: tokens.outline, width: 2.0),
              ),
              child: Icon(
                Icons.refresh_rounded,
                color: tokens.ink,
                size: 24,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              strings.fellTitle,
              style: textTheme.titleMedium?.copyWith(
                color: tokens.text,
                fontWeight: FontWeight.w800,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              strings.fellSubtitle(widget.penaltySeconds),
              style: textTheme.bodySmall?.copyWith(
                color: tokens.textSecondary,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );

    return IgnorePointer(
      child: Center(
        child: reduceMotion
            ? card
            : FadeTransition(
                opacity: _fade,
                child: ScaleTransition(scale: _scale, child: card),
              ),
      ),
    );
  }
}