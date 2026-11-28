import 'package:flame/components.dart';

class IsometricMath {
  /// Standard 30-degree isometric projection ratios.
  static const double cos30 = 0.86602540378;
  static const double sin30 = 0.5;

  /// Projects 3D world ground coordinates (wx, wy) and vertical height (wz)
  /// onto 2.5D screen coordinates.
  static Vector2 worldToScreen(double wx, double wy, [double wz = 0.0]) {
    final double sx = (wx - wy) * cos30;
    final double sy = -(wx + wy) * sin30 - wz;
    return Vector2(sx, sy);
  }

  /// Painter's algorithm render priority: objects further back render first.
  static int depthPriority(double wx, double wy, {int bias = 0}) {
    return 50000 - (wx + wy).round() + bias;
  }

  /// Direct 1:1 linear mapping from normalized charge [charge01] to distance.
  static double chargeDistance({
    required double charge01,
    required double minDistance,
    required double maxDistance,
  }) {
    final double clamped = charge01.clamp(0.0, 1.0);
    return minDistance + clamped * (maxDistance - minDistance);
  }

  /// Parabolic jump arc height at normalized flight progress [t] in [0..1].
  static double parabolaZ(double t, double peakHeight) {
    final double clamped = t.clamp(0.0, 1.0);
    return 4.0 * peakHeight * clamped * (1.0 - clamped);
  }
}