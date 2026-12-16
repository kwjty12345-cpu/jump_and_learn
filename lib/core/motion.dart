import 'package:flutter/material.dart';

/// Centralized motion constants for Neo-Arcade Jump & Learn.
abstract final class AppMotion {
  // Page entrance & stagger
  static const Duration pageEnterDuration = Duration(milliseconds: 350);
  static const Curve pageEnterCurve = Curves.easeOutBack;
  static const double pageEnterScaleFrom = 0.96;
  static const double pageEnterOffsetY = 16.0;
  static const Duration staggerInterval = Duration(milliseconds: 50);

  // Route transitions
  static const Duration routeTransitionDuration = Duration(milliseconds: 350);
  static const Curve routeTransitionCurve = Curves.fastOutSlowIn;

  // Neo-Arcade tactile interactions
  static const Duration buttonPressDuration = Duration(milliseconds: 120);
  static const Curve buttonPressCurve = Curves.easeOut;
  static const double buttonPressSinkY = 4.0;
  static const Duration buttonHoverDuration = Duration(milliseconds: 150);

  static const Duration stagePopDuration = Duration(milliseconds: 240);
  static const Curve stagePopCurve = Curves.easeOutBack;
  static const Duration tileLightStagger = Duration(milliseconds: 20);

  static const Duration tierFillDuration = Duration(milliseconds: 160);
  static const Duration starBounceStagger = Duration(milliseconds: 80);
  static const double starBounceOffsetY = 6.0;

  static const Duration fieldFocusDuration = Duration(milliseconds: 180);
  static const Duration modeExpandDuration = Duration(milliseconds: 240);
  static const Duration errorExpandDuration = Duration(milliseconds: 200);
  static const Duration strengthBarDuration = Duration(milliseconds: 240);

  // Submit, idle hop, countdown, XP roll & error shake
  static const Duration submitSwitchDuration = Duration(milliseconds: 200);
  static const Duration successCheckDuration = Duration(milliseconds: 500);
  static const Duration errorShakeDuration = Duration(milliseconds: 360);
  static const int errorShakeOscillations = 3;

  static const Duration startHopPeriod = Duration(seconds: 5);
  static const Duration startHopDuration = Duration(milliseconds: 600);
  static const double startHopOffsetY = 6.0;

  static const Duration countdownStepDuration = Duration(milliseconds: 700);
  static const Duration countdownGoDuration = Duration(milliseconds: 520);
  static const Duration xpRollDuration = Duration(milliseconds: 600);

  // Placeholders & reduced motion
  static const Duration shimmerDuration = Duration(milliseconds: 1200);
  static const Duration assetFadeInDuration = Duration(milliseconds: 400);
  static const Duration reducedMotionFade = Duration(milliseconds: 100);

  static bool reduceMotion(BuildContext context) {
    return MediaQuery.disableAnimationsOf(context);
  }
}