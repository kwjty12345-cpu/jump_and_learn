import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_enums.dart';
import '../../../core/providers/game_session_provider.dart';
import '../../../core/router/app_router.dart';
import '../../multiplayer/providers/multiplayer_providers.dart';
import '../providers/auth_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(multiplayerControllerProvider.notifier).leaveRoom();
    } catch (_) {
      ref.read(multiplayerControllerProvider.notifier).clearActiveRoom();
    }
    ref.read(gameSessionProvider.notifier).reset();

    try {
      await ref.read(authRepositoryProvider).signOut();
      if (context.mounted) context.go(AppRoutes.login);
    } on FirebaseAuthException {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not sign out. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authUser = ref.watch(firebaseAuthStateProvider).value;
    final profileAsync = ref.watch(currentUserProfileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('My Profile')),
      body: authUser == null
          ? Center(
              child: FilledButton(
                onPressed: () => context.go(AppRoutes.login),
                child: const Text('Go to sign in'),
              ),
            )
          : Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          profileAsync.when(
                            loading: () => const Center(
                              child: Padding(
                                padding: EdgeInsets.symmetric(vertical: 16),
                                child: CircularProgressIndicator(),
                              ),
                            ),
                            error: (_, _) =>
                                const Text('Could not load your profile.'),
                            data: (profile) {
                              if (profile == null) {
                                return const Text('Your profile document is missing.');
                              }

                              final (badgeColor, badgeBg) = switch (profile.role) {
                                UserRole.admin => (
                                    Colors.deepPurple.shade800,
                                    Colors.deepPurple.shade50,
                                  ),
                                UserRole.teacher => (
                                    Colors.teal.shade800,
                                    Colors.teal.shade50,
                                  ),
                                UserRole.student => (
                                    const Color(0xFFDB3975),
                                    const Color(0xFFFCE4EC),
                                  ),
                              };

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          profile.displayName,
                                          style: Theme.of(context)
                                              .textTheme
                                              .headlineSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: badgeBg,
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          profile.role.name.toUpperCase(),
                                          style: TextStyle(
                                            color: badgeColor,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Email: ${profile.email.isNotEmpty ? profile.email : (authUser.email ?? '')}',
                                  ),
                                  const SizedBox(height: 4),
                                  Text('Programme: ${profile.major}'),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 24),
                          OutlinedButton.icon(
                            onPressed: () => _signOut(context, ref),
                            icon: const Icon(Icons.logout),
                            label: const Text('Sign out'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}