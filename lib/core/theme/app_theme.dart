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

/// Reusable button style factories aligned with the design system.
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
        ),
      ),
      foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.disabled)) return tokens.textMuted;
        return tokens.onPrimary;
      }),
      backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.disabled)) return tokens.surfaceSubtle;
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
          return BorderSide(color: tokens.borderStrong, width: 1.0);
        }
        return BorderSide(color: tokens.border, width: 1.0);
      }),
      backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.pressed)) return tokens.surfaceSubtle;
        if (states.contains(WidgetState.hovered)) return tokens.bg;
        return tokens.surface;
      }),
      foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.disabled)) return tokens.textMuted;
        return tokens.text;
      }),
    );
  }

  static ButtonStyle tonal(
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
      backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.disabled)) return tokens.surfaceSubtle;
        if (states.contains(WidgetState.pressed)) return tokens.primaryRing;
        return tokens.primarySoft;
      }),
      foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.disabled)) return tokens.textMuted;
        return tokens.primaryText;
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
          return tokens.surfaceSubtle;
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
        ),
      ),
      backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.disabled)) return tokens.surfaceSubtle;
        if (states.contains(WidgetState.pressed)) {
          return tokens.error.withValues(alpha: 0.86);
        }
        return tokens.error;
      }),
      foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.disabled)) return tokens.textMuted;
        return tokens.onPrimary;
      }),
    );
  }
}

/// Standard surface card: `surface` + 1px `border`, no shadow at rest,
/// lifts to neutral `e2` shadow on pointer hover.
class AppSurfaceCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const AppSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
  });

  @override
  State<AppSurfaceCard> createState() => _AppSurfaceCardState();
}

class _AppSurfaceCardState extends State<AppSurfaceCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final bool interactive = widget.onTap != null;

    return MouseRegion(
      cursor: interactive ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(
            color: _hovered ? tokens.borderStrong : tokens.border,
            width: 1.0,
          ),
          boxShadow: _hovered ? AppShadows.e2 : const <BoxShadow>[],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(AppRadii.card),
            child: Padding(
              padding: widget.padding,
              child: widget.child,
            ),
          ),
        ),
      ),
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
      onPrimaryContainer: tokens.primaryText,
      secondary: tokens.accentMint,
      onSecondary: tokens.text,
      secondaryContainer: tokens.surfaceSubtle,
      onSecondaryContainer: tokens.text,
      tertiary: tokens.accentSun,
      onTertiary: tokens.text,
      tertiaryContainer: tokens.warningSoft,
      onTertiaryContainer: tokens.text,
      error: tokens.error,
      onError: tokens.onPrimary,
      errorContainer: tokens.errorSoft,
      onErrorContainer: tokens.error,
      surface: tokens.surface,
      onSurface: tokens.text,
      onSurfaceVariant: tokens.textSecondary,
      surfaceContainerLowest: tokens.surface,
      surfaceContainerLow: tokens.bg,
      surfaceContainer: tokens.surfaceSubtle,
      surfaceContainerHigh: tokens.surfaceSubtle,
      surfaceContainerHighest: tokens.border,
      outline: tokens.borderStrong,
      outlineVariant: tokens.border,
      shadow: tokens.text,
      scrim: tokens.text,
      inverseSurface: isDark ? AppTokens.light.surface : AppTokens.dark.surface,
      onInverseSurface: isDark ? AppTokens.light.text : AppTokens.dark.text,
      inversePrimary: tokens.primaryText,
      surfaceTint: Colors.transparent,
    );

    TextStyle jakarta({
      required double size,
      required double lineHeight,
      required FontWeight weight,
      required Color color,
      double? letterSpacing,
    }) {
      return GoogleFonts.plusJakartaSans(
        fontSize: size,
        height: lineHeight / size,
        fontWeight: weight,
        color: color,
        letterSpacing: letterSpacing,
      ).copyWith(fontFamilyFallback: _fontFallback);
    }

    final TextTheme baseTextTheme = GoogleFonts.plusJakartaSansTextTheme().apply(
      bodyColor: tokens.text,
      displayColor: tokens.text,
      fontFamilyFallback: _fontFallback,
    );

    // Typography scale:
    // Display 40/48, H1 32/40, H2 24/32, Title 18/26, Body 16/24, Small 14/20, Caption 12/16
    final TextTheme textTheme = baseTextTheme.copyWith(
      displaySmall: jakarta(
        size: 40,
        lineHeight: 48,
        weight: FontWeight.w700,
        color: tokens.text,
        letterSpacing: -0.8,
      ),
      headlineLarge: jakarta(
        size: 32,
        lineHeight: 40,
        weight: FontWeight.w700,
        color: tokens.text,
        letterSpacing: -0.6,
      ),
      headlineMedium: jakarta(
        size: 24,
        lineHeight: 32,
        weight: FontWeight.w700,
        color: tokens.text,
        letterSpacing: -0.4,
      ),
      titleLarge: jakarta(
        size: 18,
        lineHeight: 26,
        weight: FontWeight.w600,
        color: tokens.text,
        letterSpacing: -0.2,
      ),
      titleMedium: jakarta(
        size: 16,
        lineHeight: 24,
        weight: FontWeight.w600,
        color: tokens.text,
      ),
      bodyLarge: jakarta(
        size: 16,
        lineHeight: 24,
        weight: FontWeight.w400,
        color: tokens.text,
      ),
      bodyMedium: jakarta(
        size: 14,
        lineHeight: 20,
        weight: FontWeight.w400,
        color: tokens.text,
      ),
      bodySmall: jakarta(
        size: 12,
        lineHeight: 16,
        weight: FontWeight.w400,
        color: tokens.textSecondary,
      ),
      labelLarge: jakarta(
        size: 16,
        lineHeight: 24,
        weight: FontWeight.w600,
        color: tokens.onPrimary,
      ),
      labelMedium: jakarta(
        size: 14,
        lineHeight: 20,
        weight: FontWeight.w600,
        color: tokens.text,
      ),
      labelSmall: jakarta(
        size: 12,
        lineHeight: 16,
        weight: FontWeight.w600,
        color: tokens.textSecondary,
      ),
    );

    OutlineInputBorder inputBorder(BorderSide side) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.input),
        borderSide: side,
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
        color: tokens.textSecondary,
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
          side: BorderSide(color: tokens.border, width: 1.0),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.sheetTop),
          ),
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
        fillColor: WidgetStateColor.resolveWith((states) {
          if (states.contains(WidgetState.focused)) return tokens.surface;
          return tokens.surfaceSubtle;
        }),
        constraints: const BoxConstraints(minHeight: 56),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: textTheme.bodyLarge?.copyWith(color: tokens.textMuted),
        errorStyle: textTheme.bodySmall?.copyWith(
          color: tokens.error,
          fontWeight: FontWeight.w500,
        ),
        border: inputBorder(BorderSide.none),
        enabledBorder: inputBorder(BorderSide.none),
        disabledBorder: inputBorder(BorderSide.none),
        focusedBorder: inputBorder(BorderSide(color: tokens.primary, width: 2)),
        errorBorder: inputBorder(BorderSide(color: tokens.error, width: 1.5)),
        focusedErrorBorder:
            inputBorder(BorderSide(color: tokens.error, width: 2)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: tokens.surfaceSubtle,
        selectedColor: tokens.primarySoft,
        labelStyle: textTheme.labelSmall?.copyWith(color: tokens.text),
        side: BorderSide(color: tokens.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.border,
        thickness: 1,
        space: 1,
      ),
    );
  }
}