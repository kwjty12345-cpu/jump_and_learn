import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers/app_preferences_provider.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

class JumpAndLearnApp extends ConsumerWidget {
  const JumpAndLearnApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final prefs = ref.watch(appPreferencesProvider);

    return MaterialApp.router(
      title: 'Jump & Learn',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: prefs.themeMode,
      routerConfig: router,
      builder: (context, child) {
        final content = child ?? const SizedBox.shrink();
        if (prefs.reduceMotionOverride == null) return content;
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(disableAnimations: prefs.reduceMotionOverride),
          child: content,
        );
      },
    );
  }
}