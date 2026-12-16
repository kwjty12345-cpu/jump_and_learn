import 'package:flutter/material.dart';

/// Neo-Arcade radii tokens.
abstract final class AppRadii {
  static const double authPanel = 32.0;
  static const double panel = 24.0;
  static const double card = 16.0;
  static const double input = 14.0;
  static const double button = 14.0;
  static const double tile = 4.0;
  static const double pill = 999.0;
  static const double sheetTop = 24.0;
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

/// Backward-compatible neutral shadow aliases (zero blur hard shadows in Neo-Arcade).
abstract final class AppShadows {
  static const List<BoxShadow> e1 = <BoxShadow>[
    BoxShadow(
      color: Color(0xFF17151F),
      offset: Offset(0, 4),
      blurRadius: 0,
    ),
  ];

  static const List<BoxShadow> e2 = <BoxShadow>[
    BoxShadow(
      color: Color(0xFF17151F),
      offset: Offset(4, 4),
      blurRadius: 0,
    ),
  ];

  static const List<BoxShadow> e3 = <BoxShadow>[
    BoxShadow(
      color: Color(0xFF17151F),
      offset: Offset(6, 6),
      blurRadius: 0,
    ),
  ];
}

/// Centralized Light / Dark Neo-Arcade tokens via [ThemeExtension].
/// Semantic names from previous versions are preserved so untouched pages
/// migrate automatically without breakage.
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color line;
  final Color ink;
  final Color outline;

  final Color text;
  final Color textSecondary;
  final Color textMuted;

  final Color primary;
  final Color primaryHover;
  final Color primaryPressed;
  final Color primarySoft;
  final Color onPrimary;
  final Color primaryRing;
  final Color primaryText;

  // Flat Neo-Arcade palette
  final Color sun;
  final Color sunSoft;
  final Color lime;
  final Color limeSoft;
  final Color tomato;
  final Color tomatoSoft;
  final Color sky;
  final Color skySoft;

  // High-contrast semantic text colors
  final Color success;
  final Color error;
  final Color info;
  final Color warning;

  final Color rankGold;
  final Color rankSilver;
  final Color rankBronze;
  final List<Color> chartPalette;

  const AppTokens({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.line,
    required this.ink,
    required this.outline,
    required this.text,
    required this.textSecondary,
    required this.textMuted,
    required this.primary,
    required this.primaryHover,
    required this.primaryPressed,
    required this.primarySoft,
    required this.onPrimary,
    required this.primaryRing,
    required this.primaryText,
    required this.sun,
    required this.sunSoft,
    required this.lime,
    required this.limeSoft,
    required this.tomato,
    required this.tomatoSoft,
    required this.sky,
    required this.skySoft,
    required this.success,
    required this.error,
    required this.info,
    required this.warning,
    required this.rankGold,
    required this.rankSilver,
    required this.rankBronze,
    required this.chartPalette,
  });

  // --- Backward-compatible semantic aliases ---
  Color get surfaceSubtle => surfaceAlt;
  Color get border => line;
  Color get borderStrong => outline;

  Color get difficultyEasy => lime;
  Color get difficultyEasySoft => limeSoft;
  Color get difficultyMedium => sun;
  Color get difficultyMediumSoft => sunSoft;
  Color get difficultyHard => tomato;
  Color get difficultyHardSoft => tomatoSoft;

  Color get successSoft => limeSoft;
  Color get warningSoft => sunSoft;
  Color get errorSoft => tomatoSoft;
  Color get infoSoft => skySoft;
  Color get streak => primary;
  Color get accentMint => lime;
  Color get accentSun => sun;
  Color get accentCoral => tomato;

  // --- Hard Arcade Shadows (zero blur, crisp outline color) ---
  List<BoxShadow> get hardShadow => <BoxShadow>[
        BoxShadow(
          color: outline,
          offset: const Offset(4, 4),
          blurRadius: 0,
        ),
      ];

  List<BoxShadow> get chipHardShadow => <BoxShadow>[
        BoxShadow(
          color: outline,
          offset: const Offset(3, 3),
          blurRadius: 0,
        ),
      ];

  List<BoxShadow> get buttonShadow => <BoxShadow>[
        BoxShadow(
          color: outline,
          offset: const Offset(0, 4),
          blurRadius: 0,
        ),
      ];

  Color difficultyColor(String difficulty) {
    return switch (difficulty.toLowerCase()) {
      'easy' => difficultyEasy,
      'hard' => difficultyHard,
      _ => difficultyMedium,
    };
  }

  Color difficultySoftColor(String difficulty) {
    return switch (difficulty.toLowerCase()) {
      'easy' => difficultyEasySoft,
      'hard' => difficultyHardSoft,
      _ => difficultyMediumSoft,
    };
  }

  static const List<Color> _neoChartPalette = <Color>[
    Color(0xFFFF6B2C),
    Color(0xFFB8F34B),
    Color(0xFFFFD23F),
    Color(0xFF5CC8FF),
    Color(0xFFFF5A47),
    Color(0xFF17151F),
  ];

  static const AppTokens light = AppTokens(
    bg: Color(0xFFFFF9EC),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF5EEDD),
    line: Color(0xFFE6DCC6),
    ink: Color(0xFF17151F),
    outline: Color(0xFF17151F),
    text: Color(0xFF17151F),
    textSecondary: Color(0xFF4A4658),
    textMuted: Color(0xFF6B6678),
    primary: Color(0xFFFF6B2C),
    primaryHover: Color(0xFFF55F1E),
    primaryPressed: Color(0xFFE5561A),
    primarySoft: Color(0xFFFFE3D3),
    onPrimary: Color(0xFF17151F),
    primaryRing: Color.fromRGBO(255, 107, 44, 0.35),
    primaryText: Color(0xFFC2410C), // >= 5.2:1 contrast on #FFF9EC & #FFFFFF
    sun: Color(0xFFFFD23F),
    sunSoft: Color(0xFFFFF1BF),
    lime: Color(0xFFB8F34B),
    limeSoft: Color(0xFFEAFBC4),
    tomato: Color(0xFFFF5A47),
    tomatoSoft: Color(0xFFFFE0DC),
    sky: Color(0xFF5CC8FF),
    skySoft: Color(0xFFDDF3FF),
    success: Color(0xFF2F7A12),
    error: Color(0xFFC42B1C),
    info: Color(0xFF0B6FA4),
    warning: Color(0xFFB45309),
    rankGold: Color(0xFFF5B301),
    rankSilver: Color(0xFFB8C0D0),
    rankBronze: Color(0xFFD9894B),
    chartPalette: _neoChartPalette,
  );

  static const AppTokens dark = AppTokens(
    bg: Color(0xFF14121B),
    surface: Color(0xFF1E1B29),
    surfaceAlt: Color(0xFF292536),
    line: Color(0xFF3A3550),
    ink: Color(0xFF17151F),
    outline: Color(0xFFF6F1E7),
    text: Color(0xFFF6F1E7),
    textSecondary: Color(0xFFBDB7C9),
    textMuted: Color(0xFF928CA3),
    primary: Color(0xFFFF6B2C),
    primaryHover: Color(0xFFF55F1E),
    primaryPressed: Color(0xFFE5561A),
    primarySoft: Color(0xFF3D251C),
    onPrimary: Color(0xFF17151F),
    primaryRing: Color.fromRGBO(255, 107, 44, 0.35),
    primaryText: Color(0xFFFF8F5E),
    sun: Color(0xFFFFD23F),
    sunSoft: Color(0xFF3A3219),
    lime: Color(0xFFB8F34B),
    limeSoft: Color(0xFF263416),
    tomato: Color(0xFFFF5A47),
    tomatoSoft: Color(0xFF3D1E1C),
    sky: Color(0xFF5CC8FF),
    skySoft: Color(0xFF183040),
    success: Color(0xFF8BE25C),
    error: Color(0xFFFF8275),
    info: Color(0xFF7AD4FF),
    warning: Color(0xFFFFD23F),
    rankGold: Color(0xFFF5B301),
    rankSilver: Color(0xFFB8C0D0),
    rankBronze: Color(0xFFD9894B),
    chartPalette: _neoChartPalette,
  );

  @override
  AppTokens copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceAlt,
    Color? line,
    Color? ink,
    Color? outline,
    Color? text,
    Color? textSecondary,
    Color? textMuted,
    Color? primary,
    Color? primaryHover,
    Color? primaryPressed,
    Color? primarySoft,
    Color? onPrimary,
    Color? primaryRing,
    Color? primaryText,
    Color? sun,
    Color? sunSoft,
    Color? lime,
    Color? limeSoft,
    Color? tomato,
    Color? tomatoSoft,
    Color? sky,
    Color? skySoft,
    Color? success,
    Color? error,
    Color? info,
    Color? warning,
    Color? rankGold,
    Color? rankSilver,
    Color? rankBronze,
    List<Color>? chartPalette,
  }) {
    return AppTokens(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      line: line ?? this.line,
      ink: ink ?? this.ink,
      outline: outline ?? this.outline,
      text: text ?? this.text,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      primary: primary ?? this.primary,
      primaryHover: primaryHover ?? this.primaryHover,
      primaryPressed: primaryPressed ?? this.primaryPressed,
      primarySoft: primarySoft ?? this.primarySoft,
      onPrimary: onPrimary ?? this.onPrimary,
      primaryRing: primaryRing ?? this.primaryRing,
      primaryText: primaryText ?? this.primaryText,
      sun: sun ?? this.sun,
      sunSoft: sunSoft ?? this.sunSoft,
      lime: lime ?? this.lime,
      limeSoft: limeSoft ?? this.limeSoft,
      tomato: tomato ?? this.tomato,
      tomatoSoft: tomatoSoft ?? this.tomatoSoft,
      sky: sky ?? this.sky,
      skySoft: skySoft ?? this.skySoft,
      success: success ?? this.success,
      error: error ?? this.error,
      info: info ?? this.info,
      warning: warning ?? this.warning,
      rankGold: rankGold ?? this.rankGold,
      rankSilver: rankSilver ?? this.rankSilver,
      rankBronze: rankBronze ?? this.rankBronze,
      chartPalette: chartPalette ?? this.chartPalette,
    );
  }

  @override
  AppTokens lerp(ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) return this;
    final int len = chartPalette.length;
    return AppTokens(
      bg: Color.lerp(bg, other.bg, t) ?? bg,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t) ?? surfaceAlt,
      line: Color.lerp(line, other.line, t) ?? line,
      ink: Color.lerp(ink, other.ink, t) ?? ink,
      outline: Color.lerp(outline, other.outline, t) ?? outline,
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
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t) ?? onPrimary,
      primaryRing: Color.lerp(primaryRing, other.primaryRing, t) ?? primaryRing,
      primaryText: Color.lerp(primaryText, other.primaryText, t) ?? primaryText,
      sun: Color.lerp(sun, other.sun, t) ?? sun,
      sunSoft: Color.lerp(sunSoft, other.sunSoft, t) ?? sunSoft,
      lime: Color.lerp(lime, other.lime, t) ?? lime,
      limeSoft: Color.lerp(limeSoft, other.limeSoft, t) ?? limeSoft,
      tomato: Color.lerp(tomato, other.tomato, t) ?? tomato,
      tomatoSoft: Color.lerp(tomatoSoft, other.tomatoSoft, t) ?? tomatoSoft,
      sky: Color.lerp(sky, other.sky, t) ?? sky,
      skySoft: Color.lerp(skySoft, other.skySoft, t) ?? skySoft,
      success: Color.lerp(success, other.success, t) ?? success,
      error: Color.lerp(error, other.error, t) ?? error,
      info: Color.lerp(info, other.info, t) ?? info,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      rankGold: Color.lerp(rankGold, other.rankGold, t) ?? rankGold,
      rankSilver: Color.lerp(rankSilver, other.rankSilver, t) ?? rankSilver,
      rankBronze: Color.lerp(rankBronze, other.rankBronze, t) ?? rankBronze,
      chartPalette: List<Color>.generate(
        len,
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