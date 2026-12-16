import 'package:flame/components.dart';

class IsometricMath {
  static const double cos30 = 0.86602540378;
  static const double sin30 = 0.5;

  /// Projects 3D world ground (wx, wy) + height (wz) onto 2.5D screen space.
  static Vector2 worldToScreen(double wx, double wy, [double wz = 0.0]) {
    return Vector2((wx - wy) * cos30, -(wx + wy) * sin30 - wz);
  }

  /// Painter's algorithm depth priority: further back renders first.
  static int depthPriority(double wx, double wy, {int bias = 0}) {
    return 50000 - (wx + wy).round() + bias;
  }

  /// Direct 1:1 linear charge-to-distance mapping.
  static double chargeDistance({
    required double charge01,
    required double minDistance,
    required double maxDistance,
  }) {
    return minDistance + charge01.clamp(0.0, 1.0) * (maxDistance - minDistance);
  }

  /// Parabolic jump arc height at normalized flight progress [t] in [0..1].
  static double parabolaZ(double t, double peakHeight) {
    final double c = t.clamp(0.0, 1.0);
    return 4.0 * peakHeight * c * (1.0 - c);
  }
}