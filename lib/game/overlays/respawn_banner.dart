import 'package:flutter/material.dart';
import '../jump_learn_game.dart';

class RespawnBanner extends StatelessWidget {
  final int penaltySeconds;
  final GameLocale locale;

  const RespawnBanner({
    super.key,
    this.penaltySeconds = 3,
    this.locale = GameLocale.en,
  });

  @override
  Widget build(BuildContext context) {
    final GameStrings strings = GameStrings(locale);
    return IgnorePointer(
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
          decoration: BoxDecoration(
            color: const Color(0xFF161A23).withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFFF43F8E).withValues(alpha: 0.45),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.48),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF43F8E).withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.refresh_rounded,
                  color: Color(0xFFF43F8E),
                  size: 28,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                strings.fellTitle,
                style: const TextStyle(
                  color: Color(0xFFF9FAFB),
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                strings.fellSubtitle(penaltySeconds),
                style: const TextStyle(
                  color: Color(0xFFCBD5E1),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}