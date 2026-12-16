import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local_prefs_storage_io.dart'
    if (dart.library.js_interop) 'local_prefs_storage_web.dart';

enum AppLanguage {
  en('EN'),
  zh('中文'),
  bm('BM');

  final String label;
  const AppLanguage(this.label);

  static AppLanguage fromName(String? raw) {
    return AppLanguage.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => AppLanguage.en,
    );
  }
}

@immutable
class AppPreferences {
  final bool soundEnabled;
  final AppLanguage language;
  final ThemeMode themeMode;

  /// `null` follows the OS setting (`MediaQuery.disableAnimations`).
  final bool? reduceMotionOverride;
  final bool hapticsEnabled;

  const AppPreferences({
    this.soundEnabled = false,
    this.language = AppLanguage.en,
    this.themeMode = ThemeMode.light,
    this.reduceMotionOverride,
    this.hapticsEnabled = true,
  });

  bool resolveReduceMotion(BuildContext context) {
    return reduceMotionOverride ?? MediaQuery.disableAnimationsOf(context);
  }

  AppPreferences copyWith({
    bool? soundEnabled,
    AppLanguage? language,
    ThemeMode? themeMode,
    bool? reduceMotionOverride,
    bool clearReduceMotionOverride = false,
    bool? hapticsEnabled,
  }) {
    return AppPreferences(
      soundEnabled: soundEnabled ?? this.soundEnabled,
      language: language ?? this.language,
      themeMode: themeMode ?? this.themeMode,
      reduceMotionOverride: clearReduceMotionOverride
          ? null
          : (reduceMotionOverride ?? this.reduceMotionOverride),
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
    );
  }
}

class AppPreferencesNotifier extends Notifier<AppPreferences> {
  static const String _kSound = 'jl_pref_sound';
  static const String _kLang = 'jl_pref_lang';
  static const String _kTheme = 'jl_pref_theme';
  static const String _kReduceMotion = 'jl_pref_reduce_motion';
  static const String _kHaptics = 'jl_pref_haptics';

  @override
  AppPreferences build() {
    final soundRaw = LocalPrefsStorage.read(_kSound);
    final langRaw = LocalPrefsStorage.read(_kLang);
    final themeRaw = LocalPrefsStorage.read(_kTheme);
    final motionRaw = LocalPrefsStorage.read(_kReduceMotion);
    final hapticsRaw = LocalPrefsStorage.read(_kHaptics);

    final ThemeMode themeMode = switch (themeRaw) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      'light' => ThemeMode.light,
      _ => ThemeMode.light,
    };

    final bool? reduceOverride = switch (motionRaw) {
      'true' => true,
      'false' => false,
      _ => null,
    };

    return AppPreferences(
      soundEnabled: soundRaw == 'true',
      language: AppLanguage.fromName(langRaw),
      themeMode: themeMode,
      reduceMotionOverride: reduceOverride,
      hapticsEnabled: hapticsRaw != 'false',
    );
  }

  void setSoundEnabled(bool value) {
    state = state.copyWith(soundEnabled: value);
    LocalPrefsStorage.write(_kSound, value.toString());
  }

  void setLanguage(AppLanguage language) {
    state = state.copyWith(language: language);
    LocalPrefsStorage.write(_kLang, language.name);
  }

  void setThemeMode(ThemeMode mode) {
    state = state.copyWith(themeMode: mode);
    LocalPrefsStorage.write(_kTheme, mode.name);
  }

  void setReduceMotion(bool value) {
    state = state.copyWith(reduceMotionOverride: value);
    LocalPrefsStorage.write(_kReduceMotion, value.toString());
  }

  void setHapticsEnabled(bool value) {
    state = state.copyWith(hapticsEnabled: value);
    LocalPrefsStorage.write(_kHaptics, value.toString());
  }
}

final appPreferencesProvider =
    NotifierProvider<AppPreferencesNotifier, AppPreferences>(
  AppPreferencesNotifier.new,
);