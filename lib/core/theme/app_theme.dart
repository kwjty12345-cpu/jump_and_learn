import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_tokens.dart';

enum AppButtonSize {
  large(56.0),
  medium(48.0),
  small(40.0);

  final double height;
  const AppButtonSize(this.height);
}

/// Button style factories aligned with Neo-Arcade v3 (onPrimary = ink on primary).
abstract final class AppButtonStyles {
  static ButtonStyle primary(
    AppTokens tokens, {
    AppButtonSize size = AppButtonSize.large,
  }) {
    return ButtonStyle(
      elevation: const WidgetStatePropertyAll<double>(0),
      shadowColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
      minimumSize: WidgetStatePropertyAll<Size>(Size(48, size.height)),
      tapTargetSize: MaterialTapTargetSize.padded,
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
      shape: WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.button),
          side: BorderSide(color: tokens.outline, width: 2.0),
        ),
      ),
      foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.disabled)) return tokens.textMuted;
        return tokens.onPrimary;
      }),
      backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.disabled)) return tokens.surfaceAlt;
        if (states.contains(WidgetState.pressed)) return tokens.primaryPressed;
        if (states.contains(WidgetState.hovered)) return tokens.primaryHover;
        return tokens.primary;
      }),
    );
  }

  static ButtonStyle secondary(
    AppTokens tokens, {
    AppButtonSize size = AppButtonSize.medium,
  }) {
    return ButtonStyle(
      elevation: const WidgetStatePropertyAll<double>(0),
      minimumSize: WidgetStatePropertyAll<Size>(Size(48, size.height)),
      tapTargetSize: MaterialTapTargetSize.padded,
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      ),
      shape: WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.button),
        ),
      ),
      side: WidgetStateProperty.resolveWith<BorderSide>((states) {
        if (states.contains(WidgetState.hovered)) {
          return BorderSide(color: tokens.outline, width: 2.0);
        }
        return BorderSide(color: tokens.line, width: 2.0);
      }),
      backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.pressed)) return tokens.surfaceAlt;
        return tokens.surface;
      }),
      foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.disabled)) return tokens.textMuted;
        return tokens.text;
      }),
    );
  }

  static ButtonStyle ghost(
    AppTokens tokens, {
    AppButtonSize size = AppButtonSize.medium,
  }) {
    return ButtonStyle(
      elevation: const WidgetStatePropertyAll<double>(0),
      minimumSize: WidgetStatePropertyAll<Size>(Size(48, size.height)),
      tapTargetSize: MaterialTapTargetSize.padded,
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
      shape: WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.button),
        ),
      ),
      backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.pressed) ||
            states.contains(WidgetState.hovered)) {
          return tokens.surfaceAlt;
        }
        return Colors.transparent;
      }),
      foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.disabled)) return tokens.textMuted;
        return tokens.primaryText;
      }),
    );
  }

  static ButtonStyle danger(
    AppTokens tokens, {
    AppButtonSize size = AppButtonSize.medium,
  }) {
    return ButtonStyle(
      elevation: const WidgetStatePropertyAll<double>(0),
      minimumSize: WidgetStatePropertyAll<Size>(Size(48, size.height)),
      tapTargetSize: MaterialTapTargetSize.padded,
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      ),
      shape: WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.button),
          side: BorderSide(color: tokens.outline, width: 2.0),
        ),
      ),
      backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.disabled)) return tokens.surfaceAlt;
        return tokens.tomato;
      }),
      foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.disabled)) return tokens.textMuted;
        return tokens.ink;
      }),
    );
  }
}

abstract final class AppTheme {
  static const List<String> _fontFallback = <String>[
    'Noto Sans SC',
    'PingFang SC',
    'Microsoft YaHei',
    'sans-serif',
  ];

  static ThemeData get light => _buildTheme(
        brightness: Brightness.light,
        tokens: AppTokens.light,
      );

  static ThemeData get dark => _buildTheme(
        brightness: Brightness.dark,
        tokens: AppTokens.dark,
      );

  static ThemeData _buildTheme({
    required Brightness brightness,
    required AppTokens tokens,
  }) {
    final bool isDark = brightness == Brightness.dark;

    // Explicit ColorScheme mapping (no ColorScheme.fromSeed)
    final ColorScheme colorScheme = ColorScheme(
      brightness: brightness,
      primary: tokens.primary,
      onPrimary: tokens.onPrimary,
      primaryContainer: tokens.primarySoft,
      onPrimaryContainer: tokens.text,
      secondary: tokens.sun,
      onSecondary: tokens.ink,
      secondaryContainer: tokens.sunSoft,
      onSecondaryContainer: tokens.text,
      tertiary: tokens.lime,
      onTertiary: tokens.ink,
      tertiaryContainer: tokens.limeSoft,
      onTertiaryContainer: tokens.text,
      error: tokens.error,
      onError: tokens.surface,
      errorContainer: tokens.tomatoSoft,
      onErrorContainer: tokens.error,
      surface: tokens.surface,
      onSurface: tokens.text,
      onSurfaceVariant: tokens.textSecondary,
      surfaceContainerLowest: tokens.surface,
      surfaceContainerLow: tokens.bg,
      surfaceContainer: tokens.surfaceAlt,
      surfaceContainerHigh: tokens.surfaceAlt,
      surfaceContainerHighest: tokens.line,
      outline: tokens.outline,
      outlineVariant: tokens.line,
      shadow: tokens.outline,
      scrim: tokens.ink,
      inverseSurface: isDark ? AppTokens.light.surface : AppTokens.dark.surface,
      onInverseSurface: isDark ? AppTokens.light.text : AppTokens.dark.text,
      inversePrimary: tokens.primary,
      surfaceTint: Colors.transparent,
    );

    TextStyle displayFont({
      required double size,
      required double lineHeight,
      required FontWeight weight,
      required Color color,
      double? letterSpacing,
      bool tabular = true,
    }) {
      return GoogleFonts.bricolageGrotesque(
        fontSize: size,
        height: lineHeight / size,
        fontWeight: weight,
        color: color,
        letterSpacing: letterSpacing,
      ).copyWith(
        fontFamilyFallback: _fontFallback,
        fontFeatures:
            tabular ? const <FontFeature>[FontFeature.tabularFigures()] : null,
      );
    }

    TextStyle bodyFont({
      required double size,
      required double lineHeight,
      required FontWeight weight,
      required Color color,
      double? letterSpacing,
    }) {
      return GoogleFonts.dmSans(
        fontSize: size,
        height: lineHeight / size,
        fontWeight: weight,
        color: color,
        letterSpacing: letterSpacing,
      ).copyWith(fontFamilyFallback: _fontFallback);
    }

    final TextTheme baseTextTheme = GoogleFonts.dmSansTextTheme().apply(
      bodyColor: tokens.text,
      displayColor: tokens.text,
      fontFamilyFallback: _fontFallback,
    );

    // Neo-Arcade Typography Scale:
    // Display 32/36 w800; Title 20/26 w700; Kicker 12/16 w700 uppercase 0.08em;
    // Body 15/22; Small 13/18; Min 12 (tags only)
    final TextTheme textTheme = baseTextTheme.copyWith(
      displaySmall: displayFont(
        size: 32,
        lineHeight: 36,
        weight: FontWeight.w800,
        color: tokens.text,
        letterSpacing: -0.6,
      ),
      headlineLarge: displayFont(
        size: 32,
        lineHeight: 36,
        weight: FontWeight.w800,
        color: tokens.text,
        letterSpacing: -0.6,
      ),
      headlineMedium: displayFont(
        size: 24,
        lineHeight: 30,
        weight: FontWeight.w700,
        color: tokens.text,
        letterSpacing: -0.4,
      ),
      titleLarge: displayFont(
        size: 20,
        lineHeight: 26,
        weight: FontWeight.w700,
        color: tokens.text,
        letterSpacing: -0.2,
      ),
      titleMedium: displayFont(
        size: 18,
        lineHeight: 24,
        weight: FontWeight.w700,
        color: tokens.text,
        letterSpacing: -0.1,
      ),
      bodyLarge: bodyFont(
        size: 15,
        lineHeight: 22,
        weight: FontWeight.w400,
        color: tokens.text,
      ),
      bodyMedium: bodyFont(
        size: 15,
        lineHeight: 22,
        weight: FontWeight.w400,
        color: tokens.text,
      ),
      bodySmall: bodyFont(
        size: 13,
        lineHeight: 18,
        weight: FontWeight.w400,
        color: tokens.textSecondary,
      ),
      labelLarge: displayFont(
        size: 16,
        lineHeight: 22,
        weight: FontWeight.w700,
        color: tokens.onPrimary,
      ),
      labelMedium: bodyFont(
        size: 14,
        lineHeight: 20,
        weight: FontWeight.w700,
        color: tokens.text,
      ),
      // Kicker 12/16 w700 uppercase 0.08em (~0.96px)
      labelSmall: bodyFont(
        size: 12,
        lineHeight: 16,
        weight: FontWeight.w700,
        color: tokens.textSecondary,
        letterSpacing: 0.96,
      ),
    );

    OutlineInputBorder inputBorder(Color color) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.input),
        borderSide: BorderSide(color: color, width: 2.0),
      );
    }

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: tokens.bg,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[tokens],
      iconTheme: IconThemeData(
        color: tokens.text,
        size: 22,
        weight: 500,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
        foregroundColor: tokens.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: tokens.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: BorderSide(color: tokens.line, width: 2.0),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadii.sheetTop),
          ),
          side: BorderSide(color: tokens.outline, width: 2.0),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: AppButtonStyles.primary(tokens, size: AppButtonSize.large)
            .copyWith(textStyle: WidgetStatePropertyAll(textTheme.labelLarge)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: AppButtonStyles.primary(tokens, size: AppButtonSize.large)
            .copyWith(textStyle: WidgetStatePropertyAll(textTheme.labelLarge)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: AppButtonStyles.secondary(tokens, size: AppButtonSize.medium)
            .copyWith(textStyle: WidgetStatePropertyAll(textTheme.labelMedium)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: AppButtonStyles.ghost(tokens, size: AppButtonSize.medium)
            .copyWith(textStyle: WidgetStatePropertyAll(textTheme.labelMedium)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surface,
        constraints: const BoxConstraints(minHeight: 54),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: textTheme.bodyLarge?.copyWith(color: tokens.textMuted),
        errorStyle: textTheme.bodySmall?.copyWith(
          color: tokens.error,
          fontWeight: FontWeight.w600,
        ),
        border: inputBorder(tokens.line),
        enabledBorder: inputBorder(tokens.line),
        disabledBorder: inputBorder(tokens.line.withValues(alpha: 0.7)),
        focusedBorder: inputBorder(tokens.outline),
        errorBorder: inputBorder(tokens.error),
        focusedErrorBorder: inputBorder(tokens.error),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.line,
        thickness: 2,
        space: 2,
      ),
    );
  }
}