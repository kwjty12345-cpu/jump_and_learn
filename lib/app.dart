import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

class JumpAndLearnApp extends ConsumerWidget {
  const JumpAndLearnApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Jump & Learn',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      // Switch to ThemeMode.system once legacy game/dashboard screens finish migrating to context.tokens
      themeMode: ThemeMode.light,
      routerConfig: router,
    );
  }
}