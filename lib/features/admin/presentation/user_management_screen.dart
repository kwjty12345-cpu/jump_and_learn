import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_enums.dart';
import '../../../core/models/app_models.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/admin_provider.dart';

class UserManagementScreen extends ConsumerStatefulWidget {
  const UserManagementScreen({super.key});

  @override
  ConsumerState<UserManagementScreen> createState() =>
      _UserManagementScreenState();
}

class _UserManagementScreenState extends ConsumerState<UserManagementScreen> {
  String _search = '';
  UserRole? _roleFilter;
  String? _updatingUid;

  String _roleLabel(UserRole role) => switch (role) {
    UserRole.student => 'Student',
    UserRole.teacher => 'Teacher',
    UserRole.admin => 'Admin',
  };

  Future<void> _confirmRoleChange(UserProfile user, UserRole newRole) async {
    final actorUid = ref.read(firebaseAuthStateProvider).value?.uid;
    if (actorUid == null || user.uid == actorUid || _updatingUid != null) {
      return;
    }

    final name = user.displayName.isEmpty ? user.email : user.displayName;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Change user role?'),
        content: Text(
          'Change $name from ${_roleLabel(user.role)} to ${_roleLabel(newRole)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Change role'),
          ),
        ],
      ),
    );

    if (!mounted ||
        confirmed != true ||
        ref.read(firebaseAuthStateProvider).value?.uid != actorUid) {
      return;
    }
    setState(() => _updatingUid = user.uid);
    try {
      await ref
          .read(adminReviewRepositoryProvider)
          .updateUserRole(targetUid: user.uid, newRole: newRole);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$name is now ${_roleLabel(newRole)}.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update the role. Try again.')),
      );
    } finally {
      if (mounted) setState(() => _updatingUid = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = ref.watch(firebaseAuthStateProvider).value?.uid;
    final usersAsync = ref.watch(adminAllUsersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('User Role Management')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: TextField(
                  decoration: const InputDecoration(
                    labelText: 'Search by name or email',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (value) =>
                      setState(() => _search = value.trim().toLowerCase()),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _filterChip('All', null),
                    for (final role in UserRole.values)
                      _filterChip(_roleLabel(role), role),
                  ],
                ),
              ),
              Expanded(
                child: usersAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) =>
                      const Center(child: Text('Could not load users.')),
                  data: (users) {
                    final visibleUsers = users.where((user) {
                      return (_roleFilter == null ||
                              user.role == _roleFilter) &&
                          (user.displayName.toLowerCase().contains(_search) ||
                              user.email.toLowerCase().contains(_search));
                    }).toList();

                    if (visibleUsers.isEmpty) {
                      return Center(
                        child: Text(
                          users.isEmpty
                              ? 'No registered users found.'
                              : 'No users match your search and filters.',
                        ),
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: visibleUsers.length,
                      itemBuilder: (context, index) {
                        final user = visibleUsers[index];
                        final isSelf = user.uid == currentUid;
                        final name = user.displayName.isEmpty
                            ? user.email
                            : user.displayName;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            title: Text(
                              isSelf ? '$name (You)' : name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              user.major.isEmpty
                                  ? user.email
                                  : '${user.email} · ${user.major}',
                            ),
                            trailing: _updatingUid == user.uid
                                ? const SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : DropdownButton<UserRole>(
                                    value: user.role,
                                    items: [
                                      for (final role in UserRole.values)
                                        DropdownMenuItem(
                                          value: role,
                                          child: Text(_roleLabel(role)),
                                        ),
                                    ],
                                    onChanged:
                                        isSelf ||
                                            currentUid == null ||
                                            _updatingUid != null
                                        ? null
                                        : (role) {
                                            if (role != null &&
                                                role != user.role) {
                                              _confirmRoleChange(user, role);
                                            }
                                          },
                                  ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filterChip(String label, UserRole? role) {
    return ChoiceChip(
      label: Text(label),
      selected: _roleFilter == role,
      onSelected: (_) => setState(() => _roleFilter = role),
    );
  }
}
