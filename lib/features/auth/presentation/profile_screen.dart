import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_enums.dart';
import '../../../core/models/app_models.dart';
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

  Future<void> _editProfile(BuildContext context, UserProfile profile) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _EditProfileDialog(profile: profile),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile updated.')));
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
                                return const Text(
                                  'Your profile document is missing.',
                                );
                              }

                              final (
                                badgeColor,
                                badgeBg,
                              ) = switch (profile.role) {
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
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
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
                                  const SizedBox(height: 16),
                                  if (profile.uid == authUser.uid)
                                    FilledButton.tonalIcon(
                                      onPressed: () =>
                                          _editProfile(context, profile),
                                      icon: const Icon(Icons.edit_outlined),
                                      label: const Text('Edit profile'),
                                    ),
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

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({required this.profile});

  final UserProfile profile;

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  String _displayName = '';
  String _major = '';
  bool _saving = false;
  String? _error;

  String? _required(String? value) =>
      (value ?? '').trim().isEmpty ? 'This field is required.' : null;

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    if (FirebaseAuth.instance.currentUser?.uid != widget.profile.uid) {
      setState(() => _error = 'Your session changed. Reopen your profile.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.profile.uid)
          .update({'displayName': _displayName, 'major': _major});
      if (mounted) Navigator.of(context).pop(true);
    } on FirebaseException {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save your profile. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: const Text('Edit profile'),
        scrollable: true,
        content: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: widget.profile.displayName,
                enabled: !_saving,
                decoration: const InputDecoration(labelText: 'Display name'),
                validator: _required,
                onSaved: (value) => _displayName = value!.trim(),
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: widget.profile.major,
                enabled: !_saving,
                decoration: const InputDecoration(
                  labelText: 'Programme / Major',
                ),
                validator: _required,
                onSaved: (value) => _major = value!.trim(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save changes'),
          ),
        ],
      ),
    );
  }
}
