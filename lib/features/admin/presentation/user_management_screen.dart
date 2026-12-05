import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_enums.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/admin_provider.dart';

class UserManagementScreen extends ConsumerWidget {
  const UserManagementScreen({super.key});

  Future<void> _changeRole(
    BuildContext context,
    WidgetRef ref,
    String targetUid,
    String displayName,
    UserRole newRole,
  ) async {
    try {
      await ref.read(adminReviewRepositoryProvider).updateUserRole(
            targetUid: targetUid,
            newRole: newRole,
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$displayName updated to ${newRole.name.toUpperCase()}.'),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update role: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUid = ref.watch(currentUserProfileProvider).value?.uid;
    final usersAsync = ref.watch(adminAllUsersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('User Role Management')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: usersAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error loading users: $e')),
            data: (users) {
              if (users.isEmpty) {
                return const Center(child: Text('No registered users found.'));
              }

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: users.length,
                itemBuilder: (context, index) {
                  final u = users[index];
                  final isSelf = u.uid == currentUid;

                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFFCE4EC),
                        child: Text(
                          u.displayName.isNotEmpty
                              ? u.displayName[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                            color: Color(0xFFDB3975),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(
                        '${u.displayName}${isSelf ? ' (You)' : ''}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text('${u.email} · ${u.major}'),
                      trailing: SizedBox(
                        width: 132,
                        child: DropdownButtonFormField<UserRole>(
                          key: ValueKey('${u.uid}_${u.role.name}'),
                          initialValue: u.role,
                          decoration: const InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            border: OutlineInputBorder(),
                          ),
                          items: UserRole.values
                              .map(
                                (r) => DropdownMenuItem(
                                  value: r,
                                  child: Text(
                                    r.name.toUpperCase(),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: isSelf
                              ? null
                              : (newRole) {
                                  if (newRole != null && newRole != u.role) {
                                    _changeRole(
                                      context,
                                      ref,
                                      u.uid,
                                      u.displayName,
                                      newRole,
                                    );
                                  }
                                },
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}