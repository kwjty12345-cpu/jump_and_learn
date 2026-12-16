import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/constants/app_enums.dart';
import '../../../core/models/app_models.dart';
import '../../../core/motion.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/arcade_widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/admin_provider.dart';

class UserManagementScreen extends ConsumerStatefulWidget {
  const UserManagementScreen({super.key});

  @override
  ConsumerState<UserManagementScreen> createState() =>
      _UserManagementScreenState();
}

class _UserManagementScreenState extends ConsumerState<UserManagementScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _search = '';
  UserRole? _roleFilter;
  String? _updatingUid;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _roleLabel(UserRole role) => switch (role) {
        UserRole.student => 'Student',
        UserRole.teacher => 'Teacher',
        UserRole.admin => 'Admin',
      };

  Color _roleFill(AppTokens tokens, UserRole role) => switch (role) {
        UserRole.student => tokens.limeSoft,
        UserRole.teacher => tokens.skySoft,
        UserRole.admin => tokens.sunSoft,
      };

  Color _avatarFill(AppTokens tokens, UserRole role) => switch (role) {
        UserRole.student => tokens.lime,
        UserRole.teacher => tokens.sky,
        UserRole.admin => tokens.sun,
      };

  void _showToast(String message, {bool isError = false}) {
    final tokens = context.tokens;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: isError ? tokens.error : tokens.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.input),
          ),
          content: Text(
            message,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: tokens.surface,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
      );
  }

  Future<void> _confirmRoleChange(UserProfile user, UserRole newRole) async {
    final actorUid = ref.read(firebaseAuthStateProvider).value?.uid;
    if (actorUid == null || user.uid == actorUid || _updatingUid != null) {
      return;
    }

    final name = user.displayName.trim().isEmpty
        ? user.email
        : user.displayName.trim();
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _RoleChangeConfirmDialog(
        userName: name,
        fromRole: _roleLabel(user.role),
        toRole: _roleLabel(newRole),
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
      _showToast('$name is now ${_roleLabel(newRole)}.');
    } catch (_) {
      if (!mounted) return;
      _showToast('Could not update the role. Try again.', isError: true);
    } finally {
      if (mounted) setState(() => _updatingUid = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final currentUid = ref.watch(firebaseAuthStateProvider).value?.uid;
    final usersAsync = ref.watch(adminAllUsersProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final bool isDesktop = width >= 860;
        final bool isMobile = width < 600;
        const double maxWidth = 920.0;
        final double horizontalPadding =
            isDesktop ? 28.0 : (isMobile ? 16.0 : 24.0);

        return Scaffold(
          backgroundColor: tokens.bg,
          body: SafeArea(
            child: Column(
              children: [
                _UserManagementTopBar(
                  maxWidth: maxWidth,
                  horizontalPadding: horizontalPadding,
                  isDesktop: isDesktop,
                  isMobile: isMobile,
                  onBackTap: () => Navigator.of(context).pop(),
                ),
                Expanded(
                  child: usersAsync.when(
                    loading: () => SingleChildScrollView(
                      padding: EdgeInsets.all(horizontalPadding),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: maxWidth),
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SkeletonBox(height: 48, borderRadius: 12),
                              SizedBox(height: 16),
                              SkeletonBox(height: 68, borderRadius: 16),
                              SizedBox(height: 10),
                              SkeletonBox(height: 68, borderRadius: 16),
                              SizedBox(height: 10),
                              SkeletonBox(height: 68, borderRadius: 16),
                            ],
                          ),
                        ),
                      ),
                    ),
                    error: (_, _) => Center(
                      child: Padding(
                        padding: EdgeInsets.all(horizontalPadding),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: ArcadeEmptyState(
                            icon: Symbols.error_rounded,
                            isError: true,
                            title: 'Could not load users',
                            subtitle: 'Please check your connection and retry.',
                            actionLabel: 'Retry',
                            onAction: () =>
                                ref.invalidate(adminAllUsersProvider),
                          ),
                        ),
                      ),
                    ),
                    data: (users) {
                      final studentCount =
                          users.where((u) => u.role == UserRole.student).length;
                      final teacherCount =
                          users.where((u) => u.role == UserRole.teacher).length;
                      final adminCount =
                          users.where((u) => u.role == UserRole.admin).length;

                      final visibleUsers = users.where((user) {
                        final matchesRole =
                            _roleFilter == null || user.role == _roleFilter;
                        final matchesQuery = _search.isEmpty ||
                            user.displayName.toLowerCase().contains(_search) ||
                            user.email.toLowerCase().contains(_search);
                        return matchesRole && matchesQuery;
                      }).toList();

                      return SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          isMobile ? 16 : 22,
                          horizontalPadding,
                          32,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: maxWidth),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'ADMIN CONSOLE',
                                            style:
                                                textTheme.labelSmall?.copyWith(
                                              color: tokens.textMuted,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'User Role Management',
                                            style: textTheme.displaySmall
                                                ?.copyWith(
                                              fontSize: isMobile ? 25 : 30,
                                              color: tokens.text,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: tokens.surfaceAlt,
                                        borderRadius: BorderRadius.circular(
                                          AppRadii.pill,
                                        ),
                                        border: Border.all(
                                          color: tokens.line,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Text(
                                        '${visibleUsers.length} / ${users.length} users',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: tokens.textSecondary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.s16),

                                // Compact search + role filter bar
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: tokens.surface,
                                    borderRadius:
                                        BorderRadius.circular(AppRadii.card),
                                    border: Border.all(
                                      color: tokens.line,
                                      width: 2.0,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      ArcadeInput(
                                        controller: _searchController,
                                        height: 46,
                                        hintText: 'Search by name or email…',
                                        prefixIcon: Symbols.search_rounded,
                                        onChanged: (value) => setState(
                                          () => _search =
                                              value.trim().toLowerCase(),
                                        ),
                                        suffixIcon: _search.isNotEmpty
                                            ? IconButton(
                                                tooltip: 'Clear search',
                                                icon: Icon(
                                                  Symbols.close_rounded,
                                                  size: 18,
                                                  color: tokens.textSecondary,
                                                ),
                                                onPressed: () {
                                                  _searchController.clear();
                                                  setState(() => _search = '');
                                                },
                                              )
                                            : null,
                                      ),
                                      const SizedBox(height: 12),
                                      SingleChildScrollView(
                                        scrollDirection: Axis.horizontal,
                                        padding:
                                            const EdgeInsets.only(bottom: 2),
                                        child: Row(
                                          children: [
                                            _buildRoleFilterPill(
                                              label: 'All',
                                              count: users.length,
                                              role: null,
                                            ),
                                            const SizedBox(width: 8),
                                            _buildRoleFilterPill(
                                              label: 'Student',
                                              count: studentCount,
                                              role: UserRole.student,
                                            ),
                                            const SizedBox(width: 8),
                                            _buildRoleFilterPill(
                                              label: 'Teacher',
                                              count: teacherCount,
                                              role: UserRole.teacher,
                                            ),
                                            const SizedBox(width: 8),
                                            _buildRoleFilterPill(
                                              label: 'Admin',
                                              count: adminCount,
                                              role: UserRole.admin,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.s16),

                                if (visibleUsers.isEmpty)
                                  ArcadeEmptyState(
                                    icon: Symbols.person_search_rounded,
                                    title: users.isEmpty
                                        ? 'No registered users'
                                        : 'No matching users',
                                    subtitle: users.isEmpty
                                        ? 'New accounts will appear here automatically.'
                                        : 'Try clearing the search query or role filter.',
                                    actionLabel: _search.isNotEmpty ||
                                            _roleFilter != null
                                        ? 'Reset filters'
                                        : null,
                                    onAction: _search.isNotEmpty ||
                                            _roleFilter != null
                                        ? () {
                                            _searchController.clear();
                                            setState(() {
                                              _search = '';
                                              _roleFilter = null;
                                            });
                                          }
                                        : null,
                                  )
                                else
                                  Container(
                                    decoration: BoxDecoration(
                                      color: tokens.surface,
                                      borderRadius:
                                          BorderRadius.circular(AppRadii.card),
                                      border: Border.all(
                                        color: tokens.line,
                                        width: 2.0,
                                      ),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(
                                        AppRadii.card - 2,
                                      ),
                                      child: Column(
                                        children: List<Widget>.generate(
                                          visibleUsers.length,
                                          (index) {
                                            final user = visibleUsers[index];
                                            return Column(
                                              children: [
                                                _buildUserRow(
                                                  context,
                                                  user: user,
                                                  currentUid: currentUid,
                                                  isMobile: isMobile,
                                                ),
                                                if (index <
                                                    visibleUsers.length - 1)
                                                  Divider(
                                                    height: 1,
                                                    thickness: 1,
                                                    indent: 20,
                                                    endIndent: 20,
                                                    color: tokens.line,
                                                  ),
                                              ],
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildRoleFilterPill({
    required String label,
    required int count,
    required UserRole? role,
  }) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool selected = _roleFilter == role;

    return Semantics(
      button: true,
      selected: selected,
      label: 'Filter $label ($count)',
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _roleFilter = role);
        },
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: AnimatedContainer(
          duration: AppMotion.reduceMotion(context)
              ? AppMotion.reducedMotionFade
              : const Duration(milliseconds: 140),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? tokens.sun : tokens.surfaceAlt,
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(
              color: selected ? tokens.outline : tokens.line,
              width: 2.0,
            ),
            boxShadow: selected ? tokens.chipHardShadow : const <BoxShadow>[],
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: textTheme.bodySmall?.copyWith(
                  color: selected ? tokens.ink : tokens.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$count',
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 11.5,
                  color: selected ? tokens.ink : tokens.textMuted,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUserRow(
    BuildContext context, {
    required UserProfile user,
    required String? currentUid,
    required bool isMobile,
  }) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool isSelf = user.uid == currentUid;
    final String name = user.displayName.trim().isEmpty
        ? user.email
        : user.displayName.trim();
    final String initial =
        name.isNotEmpty ? name.substring(0, 1).toUpperCase() : '?';

    // Cleanly omit empty or placeholder "-" majors
    final String major = user.major.trim();
    final bool hasMajor = major.isNotEmpty && major != '-';
    final String subtitle = hasMajor ? '${user.email} · $major' : user.email;
    final bool canEdit =
        !isSelf && currentUid != null && _updatingUid == null;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 20,
        vertical: 12,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _avatarFill(tokens, user.role),
              shape: BoxShape.circle,
              border: Border.all(color: tokens.outline, width: 2.0),
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: textTheme.labelMedium?.copyWith(
                color: tokens.ink,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyLarge?.copyWith(
                          color: tokens.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (isSelf) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.sunSoft,
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          border:
                              Border.all(color: tokens.outline, width: 1.4),
                        ),
                        child: Text(
                          'You',
                          style: textTheme.labelSmall?.copyWith(
                            fontSize: 10.5,
                            color: tokens.ink,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (_updatingUid == user.uid)
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                valueColor: AlwaysStoppedAnimation<Color>(tokens.primary),
              ),
            )
          else
            Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: isSelf
                    ? tokens.surfaceAlt
                    : _roleFill(tokens, user.role),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isSelf ? tokens.line : tokens.outline,
                  width: 1.8,
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<UserRole>(
                  value: user.role,
                  isDense: true,
                  dropdownColor: tokens.surface,
                  borderRadius: BorderRadius.circular(12),
                  icon: Icon(
                    Symbols.keyboard_arrow_down_rounded,
                    size: 18,
                    color: isSelf ? tokens.textMuted : tokens.ink,
                  ),
                  style: textTheme.bodySmall?.copyWith(
                    color: isSelf ? tokens.textMuted : tokens.ink,
                    fontWeight: FontWeight.w700,
                  ),
                  items: [
                    for (final role in UserRole.values)
                      DropdownMenuItem<UserRole>(
                        value: role,
                        child: Text(
                          _roleLabel(role),
                          style: textTheme.bodySmall?.copyWith(
                            color: tokens.text,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                  onChanged: canEdit
                      ? (role) {
                          if (role != null && role != user.role) {
                            _confirmRoleChange(user, role);
                          }
                        }
                      : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _UserManagementTopBar extends StatelessWidget {
  final double maxWidth;
  final double horizontalPadding;
  final bool isDesktop;
  final bool isMobile;
  final VoidCallback onBackTap;

  const _UserManagementTopBar({
    required this.maxWidth,
    required this.horizontalPadding,
    required this.isDesktop,
    required this.isMobile,
    required this.onBackTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      height: isMobile ? 56 : 64,
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border(bottom: BorderSide(color: tokens.outline, width: 2.0)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Row(
              children: [
                Semantics(
                  button: true,
                  label: 'Back to moderation',
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onBackTap,
                      borderRadius: BorderRadius.circular(12),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          widthFactor: 1.0,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: tokens.surfaceAlt,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: tokens.outline,
                                    width: 2.0,
                                  ),
                                ),
                                child: Icon(
                                  Symbols.arrow_back_rounded,
                                  weight: 600,
                                  size: 18,
                                  color: tokens.text,
                                ),
                              ),
                              if (isDesktop) ...[
                                const SizedBox(width: 10),
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: Text(
                                    'Back to moderation',
                                    style: textTheme.labelMedium?.copyWith(
                                      color: tokens.text,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                BrandWordmark(fontSize: isMobile ? 16 : 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleChangeConfirmDialog extends StatelessWidget {
  final String userName;
  final String fromRole;
  final String toRole;

  const _RoleChangeConfirmDialog({
    required this.userName,
    required this.fromRole,
    required this.toRole,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(AppRadii.panel),
            border: Border.all(color: tokens.outline, width: 2.0),
            boxShadow: tokens.hardShadow,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Change user role?',
                style: textTheme.titleLarge?.copyWith(
                  color: tokens.text,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Change $userName from $fromRole to $toRole?',
                style: textTheme.bodyMedium?.copyWith(
                  color: tokens.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.s24),
              Row(
                children: [
                  Expanded(
                    child: ArcadeButton(
                      label: 'Cancel',
                      variant: ArcadeButtonVariant.secondary,
                      height: 46,
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ArcadeButton(
                      label: 'Change role',
                      height: 46,
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}