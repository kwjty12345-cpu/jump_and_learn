import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/router/app_router.dart';

class JumpAndLearnApp extends ConsumerWidget {
  const JumpAndLearnApp({super.key});

  static const Color _primaryPink = Color(0xFFFF4D8D);
  static const Color _secondaryPurple = Color(0xFF6C5CE7);
  static const Color _mintAccent = Color(0xFF00C2A8);
  static const Color _inkColor = Color(0xFF1F2540);
  static const Color _mutedInk = Color(0xFF475569);
  static const Color _errorRed = Color(0xFFF43F5E);
  static const Color _borderColor = Color(0xFFCBD5E1);
  static const Color _subtleBorder = Color(0xFFE2E8F0);
  static const Color _softBg = Color(0xFFF4F8FF);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    final colorScheme = ColorScheme.fromSeed(
      seedColor: _primaryPink,
      brightness: Brightness.light,
    ).copyWith(
      primary: _primaryPink,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFFFE4EF),
      onPrimaryContainer: const Color(0xFF9D174D),
      secondary: _secondaryPurple,
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFEDE9FE),
      onSecondaryContainer: const Color(0xFF4C1D95),
      tertiary: _mintAccent,
      onTertiary: Colors.white,
      error: _errorRed,
      onError: Colors.white,
      surface: Colors.white,
      onSurface: _inkColor,
      onSurfaceVariant: _mutedInk,
      surfaceTint: Colors.transparent,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Colors.white,
      surfaceContainer: const Color(0xFFF8FAFC),
      surfaceContainerHigh: const Color(0xFFF1F5F9),
      surfaceContainerHighest: const Color(0xFFE2E8F0),
      outline: _borderColor,
      outlineVariant: _subtleBorder,
    );

    return MaterialApp.router(
      title: 'Jump & Learn',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: _softBg,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          foregroundColor: _inkColor,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: _inkColor,
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
          ),
        ),
        textTheme: const TextTheme(
          headlineMedium: TextStyle(
            color: _inkColor,
            fontSize: 24,
            fontWeight: FontWeight.w900,
          ),
          titleLarge: TextStyle(
            color: _inkColor,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
          titleMedium: TextStyle(
            color: _inkColor,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
          bodyLarge: TextStyle(
            color: _inkColor,
            fontSize: 16,
            height: 1.45,
          ),
          bodyMedium: TextStyle(
            color: _inkColor,
            fontSize: 14,
            height: 1.45,
          ),
          bodySmall: TextStyle(
            color: _mutedInk,
            fontSize: 13,
            height: 1.4,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: _primaryPink,
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFFE2E8F0),
            disabledForegroundColor: _mutedInk,
            elevation: 0,
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            textStyle: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _primaryPink,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            textStyle: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: _inkColor,
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            side: const BorderSide(color: _borderColor, width: 1.4),
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _borderColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _primaryPink, width: 2),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: const Color(0xFFF1F5F9),
          selectedColor: const Color(0xFFFFE4EF),
          labelStyle: const TextStyle(
            color: _inkColor,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
          side: const BorderSide(color: _subtleBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      routerConfig: router,
    );
  }
}