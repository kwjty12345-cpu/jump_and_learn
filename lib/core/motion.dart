import 'package:flutter/material.dart';

/// Centralized motion constants for Jump & Learn.
abstract final class AppMotion {
  // 1. Page entrance & stagger
  static const Duration pageEnterDuration = Duration(milliseconds: 400);
  static const Curve pageEnterCurve = Curves.easeOutCubic;
  static const double pageEnterOffsetY = 16.0;
  static const Duration staggerInterval = Duration(milliseconds: 50);

  // 2. Route transitions (/login <-> /register <-> /forgot)
  static const Duration routeTransitionDuration = Duration(milliseconds: 350);
  static const Curve routeTransitionCurve = Curves.fastOutSlowIn;

  // 3 & 7. Controls, hover & focus micro-interactions
  static const Duration fieldFocusDuration = Duration(milliseconds: 200);
  static const Duration buttonHoverDuration = Duration(milliseconds: 150);
  static const Duration buttonPressDuration = Duration(milliseconds: 120);
  static const double buttonPressScale = 0.98;
  static const Duration strengthBarDuration = Duration(milliseconds: 250);
  static const Duration errorExpandDuration = Duration(milliseconds: 220);

  // 4, 5 & 6. Submit switcher, drawn checkmark & failure shake
  static const Duration submitSwitchDuration = Duration(milliseconds: 200);
  static const Duration successCheckDuration = Duration(milliseconds: 500);
  static const Duration errorShakeDuration = Duration(milliseconds: 360);
  static const int errorShakeOscillations = 3;

  // 8, 11 & Illustration fade-in
  static const Duration glowDriftDuration = Duration(seconds: 16);
  static const Duration shimmerDuration = Duration(milliseconds: 1200);
  static const Duration assetFadeInDuration = Duration(milliseconds: 400);

  // 9. Reduced motion fallback
  static const Duration reducedMotionFade = Duration(milliseconds: 100);

  static bool reduceMotion(BuildContext context) {
    return MediaQuery.disableAnimationsOf(context);
  }
}