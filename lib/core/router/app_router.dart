import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/presentation/admin_dashboard_screen.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/profile_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/reset_password_screen.dart';
import '../../features/auth/presentation/widgets/auth_scaffold.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/leaderboard/presentation/leaderboard_screen.dart';
import '../../features/leaderboard/presentation/result_screen.dart';
import '../../features/lobby/presentation/lobby_screen.dart';
import '../../features/multiplayer/presentation/room_lobby_screen.dart';
import '../../features/multiplayer/providers/multiplayer_providers.dart';
import '../../features/teacher/presentation/teacher_dashboard_screen.dart';
import '../../features/warmup/presentation/warmup_screen.dart';
import '../../game/game_page.dart';
import '../constants/app_enums.dart';
import '../motion.dart';
import '../providers/game_session_provider.dart';
import '../widgets/role_loading_screen.dart';

class AppRoutes {
  static const loading = '/loading';
  static const login = '/login';
  static const register = '/register';
  static const forgot = '/forgot';
  static const resetPassword = '/reset-password';
  static const profile = '/profile';
  static const lobby = '/lobby';
  static const room = '/room';
  static const warmup = '/warmup';
  static const play = '/play';
  static const result = '/result';
  static const leaderboard = '/leaderboard';
  static const teacher = '/teacher';
  static const admin = '/admin';
}

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

CustomTransitionPage<void> _buildAuthTransitionPage({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
  double maxWidth = 480,
}) {
  final reduceMotion = AppMotion.reduceMotion(context);
  final duration = reduceMotion
      ? AppMotion.reducedMotionFade
      : AppMotion.routeTransitionDuration;

  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: AuthPageScrollContainer(
      maxWidth: maxWidth,
      child: child,
    ),
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final bool isTransitioning =
          animation.status != AnimationStatus.completed ||
          secondaryAnimation.status != AnimationStatus.dismissed;

      final Widget transitionChild = AppMotion.reduceMotion(context)
          ? FadeTransition(opacity: animation, child: child)
          : SharedAxisTransition(
              animation: animation,
              secondaryAnimation: secondaryAnimation,
              transitionType: SharedAxisTransitionType.horizontal,
              fillColor: Colors.transparent,
              child: child,
            );

      return IgnorePointer(
        ignoring: isTransitioning,
        child: transitionChild,
      );
    },
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.onDispose(refreshNotifier.dispose);

  // Trigger GoRouter redirect re-evaluation whenever auth or role changes
  ref.listen(firebaseAuthStateProvider, (_, _) => refreshNotifier.refresh());
  ref.listen(currentUserProfileProvider, (_, _) => refreshNotifier.refresh());

  return GoRouter(
    initialLocation: AppRoutes.loading,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final authAsync = ref.read(firebaseAuthStateProvider);
      final profileAsync = ref.read(currentUserProfileProvider);

      final firebaseUser = authAsync.value;
      final hasStaleProfile = firebaseUser != null &&
          profileAsync.value != null &&
          profileAsync.value!.uid != firebaseUser.uid;

      // 1. Wait until FirebaseAuth & matching Firestore role finish loading
      if (authAsync.isLoading ||
          (firebaseUser != null &&
              (profileAsync.isLoading || hasStaleProfile))) {
        return loc == AppRoutes.loading ? null : AppRoutes.loading;
      }

      final isAuthPage = loc == AppRoutes.login ||
          loc == AppRoutes.register ||
          loc == AppRoutes.forgot ||
          loc == AppRoutes.resetPassword;

      // 2. Unauthenticated -> force /login
      if (firebaseUser == null) {
        return isAuthPage ? null : AppRoutes.login;
      }

      // 3. Authenticated: resolve role (fallback student if doc missing)
      final role = profileAsync.value?.role ?? UserRole.student;
      final homeRoute = switch (role) {
        UserRole.student => AppRoutes.lobby,
        UserRole.teacher => AppRoutes.teacher,
        UserRole.admin => AppRoutes.admin,
      };

      // Leave auth/loading pages once signed in
      if (isAuthPage || loc == AppRoutes.loading) {
        return homeRoute;
      }

      // 4. Role-based route guards
      if (loc.startsWith(AppRoutes.admin) && role != UserRole.admin) {
        return homeRoute;
      }
      if (loc.startsWith(AppRoutes.teacher) &&
          role != UserRole.teacher &&
          role != UserRole.admin) {
        return homeRoute;
      }

      final isStudentOnlyRoute = loc == AppRoutes.lobby ||
          loc == AppRoutes.room ||
          loc == AppRoutes.warmup ||
          loc == AppRoutes.play ||
          loc == AppRoutes.result;
      if (isStudentOnlyRoute && role != UserRole.student) {
        return homeRoute;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.loading,
        builder: (context, state) => const RoleLoadingScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => AuthScaffold(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.login,
            pageBuilder: (context, state) => _buildAuthTransitionPage(
              context: context,
              state: state,
              child: const LoginScreen(),
            ),
          ),
          GoRoute(
            path: AppRoutes.register,
            pageBuilder: (context, state) => _buildAuthTransitionPage(
              context: context,
              state: state,
              maxWidth: 520,
              child: const RegisterScreen(),
            ),
          ),
          GoRoute(
            path: AppRoutes.forgot,
            pageBuilder: (context, state) => _buildAuthTransitionPage(
              context: context,
              state: state,
              child: const ForgotPasswordScreen(),
            ),
          ),
          GoRoute(
            path: AppRoutes.resetPassword,
            pageBuilder: (context, state) => _buildAuthTransitionPage(
              context: context,
              state: state,
              child: const ResetPasswordScreen(),
            ),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.profile,
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.lobby,
        builder: (context, state) {
          return Stack(
            children: [
              LobbyScreen(
                onStartGame: ({
                  required discipline,
                  required topicId,
                  required difficulty,
                  required isMultiplayer,
                }) {
                  ref.read(gameSessionProvider.notifier).setConfig(
                        discipline: discipline,
                        topicId: topicId,
                        difficulty: difficulty,
                        isMultiplayer: isMultiplayer,
                      );
                  context.go(isMultiplayer ? AppRoutes.room : AppRoutes.warmup);
                },
                onLeaderboardTap: () => context.push(AppRoutes.leaderboard),
              ),
              Positioned(
                right: 16,
                bottom: 16,
                child: SafeArea(
                  child: FloatingActionButton.extended(
                    heroTag: 'profile_fab',
                    onPressed: () => context.push(AppRoutes.profile),
                    icon: const Icon(Icons.person_outline),
                    label: const Text('Profile'),
                  ),
                ),
              ),
            ],
          );
        },
      ),
      GoRoute(
        path: AppRoutes.room,
        builder: (context, state) {
          return RoomLobbyScreen(
            onEnterWarmup: () {
              final activeCode =
                  ref.read(multiplayerControllerProvider).activeRoomCode;
              if (activeCode != null) {
                ref.read(gameSessionProvider.notifier).setRoomCode(activeCode);
              }
              context.go(AppRoutes.warmup);
            },
            onExitToLobby: () => context.go(AppRoutes.lobby),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.warmup,
        builder: (context, state) {
          final session = ref.read(gameSessionProvider);
          return WarmupScreen(
            topicId: session.topicId,
            roomCode: session.roomCode,
            onComplete: (warmupTimeMs) {
              ref.read(gameSessionProvider.notifier).setWarmupTime(warmupTimeMs);
              context.go(AppRoutes.play);
            },
            onQuit: () {
              ref.read(gameSessionProvider.notifier).reset();
              context.go(AppRoutes.lobby);
            },
          );
        },
      ),
      GoRoute(
        path: AppRoutes.play,
        builder: (context, state) {
          final session = ref.read(gameSessionProvider);
          return GamePage(
            topicId: session.topicId,
            difficulty: session.difficulty,
            roomCode: session.roomCode,
            onGameCompleted: (gameplayTimeMs) {
              ref
                  .read(gameSessionProvider.notifier)
                  .setGameplayTime(gameplayTimeMs);
              context.go(AppRoutes.result);
            },
          );
        },
      ),
      GoRoute(
        path: AppRoutes.result,
        builder: (context, state) {
          final session = ref.read(gameSessionProvider);
          return ResultScreen(
            warmupTimeMs: session.warmupTimeMs,
            gameplayTimeMs: session.gameplayTimeMs,
            discipline: session.discipline,
            topicId: session.topicId,
            difficulty: session.difficulty,
            mode: session.mode,
            onViewLeaderboard: () => context.go(AppRoutes.leaderboard),
            onReturnToLobby: () {
              ref.read(gameSessionProvider.notifier).reset();
              context.go(AppRoutes.lobby);
            },
          );
        },
      ),
      GoRoute(
        path: AppRoutes.leaderboard,
        builder: (context, state) => const LeaderboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.teacher,
        builder: (context, state) => const TeacherDashboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.admin,
        builder: (context, state) => const AdminDashboardScreen(),
      ),
    ],
  );
});