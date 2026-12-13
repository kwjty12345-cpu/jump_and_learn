import 'dart:ui' as ui;
import 'package:flutter/material.dart';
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
  static final ui.ImageFilter _cardBlur =
      ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14);

  late final AnimationController _enter;
  late final Animation<double> _scale;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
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
    final GameStrings strings = GameStrings(widget.locale);
    final double screenW = MediaQuery.sizeOf(context).width;
    final bool isNarrow = screenW < 460;
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);

    final Widget card = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: isNarrow ? screenW - 36 : 360),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF475569).withValues(alpha: 0.18),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: _cardBlur,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: isNarrow ? 20 : 26,
                vertical: isNarrow ? 16 : 20,
              ),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: const Color(0xFFF43F5E).withValues(alpha: 0.30),
                  width: 1.4,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFFFF1F2), Color(0xFFFFE4E6)],
                      ),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFF43F5E).withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Icon(
                      Icons.refresh_rounded,
                      color: Color(0xFFF43F5E),
                      size: 26,
                    ),
                  ),
                  const SizedBox(height: 11),
                  Text(
                    strings.fellTitle,
                    style: const TextStyle(
                      color: Color(0xFF1F2540),
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    strings.fellSubtitle(widget.penaltySeconds),
                    style: const TextStyle(
                      color: Color(0xFF475569),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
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