import 'package:flutter/material.dart';

/// Radii tokens (shared across light & dark themes).
abstract final class AppRadii {
  static const double panel = 32.0;
  static const double card = 20.0;
  static const double input = 14.0;
  static const double button = 14.0;
  static const double pill = 999.0;
  static const double sheetTop = 28.0;
}

/// 4/8 spacing grid tokens.
abstract final class AppSpacing {
  static const double s4 = 4.0;
  static const double s8 = 8.0;
  static const double s12 = 12.0;
  static const double s16 = 16.0;
  static const double s20 = 20.0;
  static const double s24 = 24.0;
  static const double s32 = 32.0;
}

/// Neutral gray elevation shadows (no colored glow).
abstract final class AppShadows {
  static const List<BoxShadow> e1 = <BoxShadow>[
    BoxShadow(
      color: Color.fromRGBO(16, 24, 40, 0.06),
      offset: Offset(0, 1),
      blurRadius: 2,
    ),
  ];

  static const List<BoxShadow> e2 = <BoxShadow>[
    BoxShadow(
      color: Color.fromRGBO(16, 24, 40, 0.12),
      offset: Offset(0, 8),
      blurRadius: 24,
      spreadRadius: -8,
    ),
  ];

  static const List<BoxShadow> e3 = <BoxShadow>[
    BoxShadow(
      color: Color.fromRGBO(16, 24, 40, 0.18),
      offset: Offset(0, 24),
      blurRadius: 48,
      spreadRadius: -12,
    ),
  ];
}

/// Centralized Light / Dark design tokens via [ThemeExtension].
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  final Color bg;
  final Color surface;
  final Color surfaceSubtle;
  final Color border;
  final Color borderStrong;
  final Color text;
  final Color textSecondary;
  final Color textMuted;

  final Color primary;
  final Color primaryHover;
  final Color primaryPressed;
  final Color primarySoft;
  final Color primaryRing;
  final Color primaryText;
  final Color onPrimary;

  final LinearGradient panelGradient;
  final Color panelGlow;

  final Color accentMint;
  final Color accentSun;
  final Color accentCoral;

  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color streak;
  final Color error;
  final Color errorSoft;
  final Color info;
  final Color infoSoft;

  final Color rankGold;
  final Color rankSilver;
  final Color rankBronze;
  final List<Color> chartPalette;

  const AppTokens({
    required this.bg,
    required this.surface,
    required this.surfaceSubtle,
    required this.border,
    required this.borderStrong,
    required this.text,
    required this.textSecondary,
    required this.textMuted,
    required this.primary,
    required this.primaryHover,
    required this.primaryPressed,
    required this.primarySoft,
    required this.primaryRing,
    required this.primaryText,
    required this.onPrimary,
    required this.panelGradient,
    required this.panelGlow,
    required this.accentMint,
    required this.accentSun,
    required this.accentCoral,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.streak,
    required this.error,
    required this.errorSoft,
    required this.info,
    required this.infoSoft,
    required this.rankGold,
    required this.rankSilver,
    required this.rankBronze,
    required this.chartPalette,
  });

  /// 160° linear gradient: #3730A3 -> #4F46E5 -> #7C3AED
  static const LinearGradient _brandPanelGradient = LinearGradient(
    begin: Alignment(-0.342, -0.940),
    end: Alignment(0.342, 0.940),
    stops: <double>[0.0, 0.52, 1.0],
    colors: <Color>[
      Color(0xFF3730A3),
      Color(0xFF4F46E5),
      Color(0xFF7C3AED),
    ],
  );

  static const List<Color> _sharedChartPalette = <Color>[
    Color(0xFF4F46E5),
    Color(0xFF2DD4BF),
    Color(0xFFFBBF24),
    Color(0xFFFB7185),
    Color(0xFF38BDF8),
    Color(0xFFA78BFA),
  ];

  static const AppTokens light = AppTokens(
    bg: Color(0xFFF9FAFB),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFF2F4F7),
    border: Color(0xFFE4E7EC),
    borderStrong: Color(0xFFD0D5DD),
    text: Color(0xFF101828),
    textSecondary: Color(0xFF475467),
    textMuted: Color(0xFF667085),
    primary: Color(0xFF4F46E5),
    primaryHover: Color(0xFF4338CA),
    primaryPressed: Color(0xFF3730A3),
    primarySoft: Color(0xFFEEF2FF),
    primaryRing: Color.fromRGBO(79, 70, 229, 0.24),
    primaryText: Color(0xFF4F46E5),
    onPrimary: Color(0xFFFFFFFF),
    panelGradient: _brandPanelGradient,
    panelGlow: Color(0xFFFFFFFF),
    accentMint: Color(0xFF2DD4BF),
    accentSun: Color(0xFFFBBF24),
    accentCoral: Color(0xFFFB7185),
    success: Color(0xFF12B76A),
    successSoft: Color(0xFFECFDF3),
    warning: Color(0xFFF79009),
    warningSoft: Color(0xFFFFFAEB),
    streak: Color(0xFFFF8A3D),
    error: Color(0xFFD92D20),
    errorSoft: Color(0xFFFEF3F2),
    info: Color(0xFF2E90FA),
    infoSoft: Color(0xFFEFF8FF),
    rankGold: Color(0xFFF5B301),
    rankSilver: Color(0xFFB8C0D0),
    rankBronze: Color(0xFFD9894B),
    chartPalette: _sharedChartPalette,
  );

  static const AppTokens dark = AppTokens(
    bg: Color(0xFF0B0F1A),
    surface: Color(0xFF111627),
    surfaceSubtle: Color(0xFF1A2036),
    border: Color(0xFF2A3150),
    borderStrong: Color(0xFF3D476E),
    text: Color(0xFFF2F4F7),
    textSecondary: Color(0xFFA6AEC4),
    textMuted: Color(0xFF7C86A2),
    primary: Color(0xFF6366F1),
    primaryHover: Color(0xFF818CF8),
    primaryPressed: Color(0xFF4F46E5),
    primarySoft: Color.fromRGBO(99, 102, 241, 0.16),
    primaryRing: Color.fromRGBO(99, 102, 241, 0.30),
    primaryText: Color(0xFFA5B4FC),
    onPrimary: Color(0xFFFFFFFF),
    panelGradient: _brandPanelGradient,
    panelGlow: Color(0xFFFFFFFF),
    accentMint: Color(0xFF2DD4BF),
    accentSun: Color(0xFFFBBF24),
    accentCoral: Color(0xFFFB7185),
    success: Color(0xFF12B76A),
    successSoft: Color.fromRGBO(18, 183, 106, 0.14),
    warning: Color(0xFFF79009),
    warningSoft: Color.fromRGBO(247, 144, 9, 0.14),
    streak: Color(0xFFFF8A3D),
    error: Color(0xFFD92D20),
    errorSoft: Color.fromRGBO(217, 45, 32, 0.16),
    info: Color(0xFF2E90FA),
    infoSoft: Color.fromRGBO(46, 144, 250, 0.16),
    rankGold: Color(0xFFF5B301),
    rankSilver: Color(0xFFB8C0D0),
    rankBronze: Color(0xFFD9894B),
    chartPalette: _sharedChartPalette,
  );

  @override
  AppTokens copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceSubtle,
    Color? border,
    Color? borderStrong,
    Color? text,
    Color? textSecondary,
    Color? textMuted,
    Color? primary,
    Color? primaryHover,
    Color? primaryPressed,
    Color? primarySoft,
    Color? primaryRing,
    Color? primaryText,
    Color? onPrimary,
    LinearGradient? panelGradient,
    Color? panelGlow,
    Color? accentMint,
    Color? accentSun,
    Color? accentCoral,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? warningSoft,
    Color? streak,
    Color? error,
    Color? errorSoft,
    Color? info,
    Color? infoSoft,
    Color? rankGold,
    Color? rankSilver,
    Color? rankBronze,
    List<Color>? chartPalette,
  }) {
    return AppTokens(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      text: text ?? this.text,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      primary: primary ?? this.primary,
      primaryHover: primaryHover ?? this.primaryHover,
      primaryPressed: primaryPressed ?? this.primaryPressed,
      primarySoft: primarySoft ?? this.primarySoft,
      primaryRing: primaryRing ?? this.primaryRing,
      primaryText: primaryText ?? this.primaryText,
      onPrimary: onPrimary ?? this.onPrimary,
      panelGradient: panelGradient ?? this.panelGradient,
      panelGlow: panelGlow ?? this.panelGlow,
      accentMint: accentMint ?? this.accentMint,
      accentSun: accentSun ?? this.accentSun,
      accentCoral: accentCoral ?? this.accentCoral,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      streak: streak ?? this.streak,
      error: error ?? this.error,
      errorSoft: errorSoft ?? this.errorSoft,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
      rankGold: rankGold ?? this.rankGold,
      rankSilver: rankSilver ?? this.rankSilver,
      rankBronze: rankBronze ?? this.rankBronze,
      chartPalette: chartPalette ?? this.chartPalette,
    );
  }

  @override
  AppTokens lerp(ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) return this;
    final int paletteLen = chartPalette.length;
    return AppTokens(
      bg: Color.lerp(bg, other.bg, t) ?? bg,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceSubtle:
          Color.lerp(surfaceSubtle, other.surfaceSubtle, t) ?? surfaceSubtle,
      border: Color.lerp(border, other.border, t) ?? border,
      borderStrong:
          Color.lerp(borderStrong, other.borderStrong, t) ?? borderStrong,
      text: Color.lerp(text, other.text, t) ?? text,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textMuted: Color.lerp(textMuted, other.textMuted, t) ?? textMuted,
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      primaryHover:
          Color.lerp(primaryHover, other.primaryHover, t) ?? primaryHover,
      primaryPressed:
          Color.lerp(primaryPressed, other.primaryPressed, t) ?? primaryPressed,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t) ?? primarySoft,
      primaryRing: Color.lerp(primaryRing, other.primaryRing, t) ?? primaryRing,
      primaryText: Color.lerp(primaryText, other.primaryText, t) ?? primaryText,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t) ?? onPrimary,
      panelGradient:
          LinearGradient.lerp(panelGradient, other.panelGradient, t) ??
              panelGradient,
      panelGlow: Color.lerp(panelGlow, other.panelGlow, t) ?? panelGlow,
      accentMint: Color.lerp(accentMint, other.accentMint, t) ?? accentMint,
      accentSun: Color.lerp(accentSun, other.accentSun, t) ?? accentSun,
      accentCoral: Color.lerp(accentCoral, other.accentCoral, t) ?? accentCoral,
      success: Color.lerp(success, other.success, t) ?? success,
      successSoft: Color.lerp(successSoft, other.successSoft, t) ?? successSoft,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t) ?? warningSoft,
      streak: Color.lerp(streak, other.streak, t) ?? streak,
      error: Color.lerp(error, other.error, t) ?? error,
      errorSoft: Color.lerp(errorSoft, other.errorSoft, t) ?? errorSoft,
      info: Color.lerp(info, other.info, t) ?? info,
      infoSoft: Color.lerp(infoSoft, other.infoSoft, t) ?? infoSoft,
      rankGold: Color.lerp(rankGold, other.rankGold, t) ?? rankGold,
      rankSilver: Color.lerp(rankSilver, other.rankSilver, t) ?? rankSilver,
      rankBronze: Color.lerp(rankBronze, other.rankBronze, t) ?? rankBronze,
      chartPalette: List<Color>.generate(
        paletteLen,
        (i) =>
            Color.lerp(
              chartPalette[i],
              i < other.chartPalette.length
                  ? other.chartPalette[i]
                  : chartPalette[i],
              t,
            ) ??
            chartPalette[i],
      ),
    );
  }
}

extension AppTokensContext on BuildContext {
  AppTokens get tokens =>
      Theme.of(this).extension<AppTokens>() ?? AppTokens.light;
}