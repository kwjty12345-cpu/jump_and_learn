import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/constants/app_enums.dart';
import '../../../core/models/app_models.dart';
import '../../../core/motion.dart';
import '../../../core/providers/app_preferences_provider.dart';
import '../../../core/providers/game_session_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/arcade_widgets.dart';
import '../providers/auth_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _signingOut = false;

  void _navigateBack(UserProfile? profile) {
    if (context.canPop()) {
      context.pop();
      return;
    }
    final fallbackRoute = switch (profile?.role) {
      UserRole.teacher => AppRoutes.teacher,
      UserRole.admin => AppRoutes.admin,
      _ => AppRoutes.lobby,
    };
    context.go(fallbackRoute);
  }

  String _backLabel(UserProfile? profile) {
    return switch (profile?.role) {
      UserRole.teacher => 'Back to dashboard',
      UserRole.admin => 'Back to console',
      _ => 'Back to lobby',
    };
  }

  Future<void> _confirmAndSignOut() async {
    if (_signingOut) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => const _SignOutConfirmDialog(),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _signingOut = true);
    try {
      ref.read(gameSessionProvider.notifier).reset();
      await FirebaseAuth.instance.signOut();
    } finally {
      if (mounted) {
        setState(() => _signingOut = false);
      }
    }
  }

  Future<void> _openEditProfileDialog(
    UserProfile profile, {
    bool focusProgramme = false,
  }) async {
    final bool? updated = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _EditProfileDialog(
        profile: profile,
        focusProgramme: focusProgramme,
      ),
    );

    if (updated == true && mounted) {
      final tokens = context.tokens;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: tokens.ink,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.input),
            ),
            content: Text(
              'Profile updated.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: tokens.surface,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final profileAsync = ref.watch(currentUserProfileProvider);
    final prefs = ref.watch(appPreferencesProvider);
    final prefsNotifier = ref.read(appPreferencesProvider.notifier);
    final profile = profileAsync.value;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final bool isDesktop = width >= 1024;
        final bool isMobile = width < 600;

        final double containerMaxWidth = isMobile ? double.infinity : 680.0;
        final double horizontalPadding = isMobile ? 16.0 : 24.0;
        final bool showMobileNav = isMobile &&
            (profile == null || profile.role == UserRole.student);

        return Scaffold(
          backgroundColor: tokens.bg,
          bottomNavigationBar: showMobileNav
              ? _ProfileMobileBottomNav(
                  onPlayTap: () => context.go(AppRoutes.lobby),
                  onLeaderboardTap: () => context.push(AppRoutes.leaderboard),
                )
              : null,
          body: SafeArea(
            bottom: !showMobileNav,
            child: Column(
              children: [
                _ProfileTopBar(
                  maxWidth: containerMaxWidth,
                  horizontalPadding: horizontalPadding,
                  isDesktop: isDesktop,
                  isMobile: isMobile,
                  backLabel: _backLabel(profile),
                  onBackTap: () => _navigateBack(profile),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.only(
                      top: isMobile ? 16 : 20,
                      bottom: 24,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: containerMaxWidth),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPadding,
                          ),
                          child: profileAsync.when(
                            loading: () => const SkeletonBox(
                              height: 460,
                              borderRadius: AppRadii.card,
                            ),
                            error: (_, _) => ArcadeEmptyState(
                              icon: Symbols.error_rounded,
                              isError: true,
                              title: 'Unable to load profile',
                              subtitle:
                                  'Please check your connection and try again.',
                              actionLabel: 'Retry',
                              onAction: () => ref.invalidate(
                                currentUserProfileProvider,
                              ),
                            ),
                            data: (data) {
                              if (data == null) {
                                return ArcadeEmptyState(
                                  icon: Symbols.person_off_rounded,
                                  title: 'Profile not found',
                                  subtitle:
                                      'Sign out and sign in again to refresh your account.',
                                  actionLabel: 'Sign out',
                                  onAction: _confirmAndSignOut,
                                );
                              }
                              return _buildContent(
                                context,
                                profile: data,
                                prefs: prefs,
                                prefsNotifier: prefsNotifier,
                                isMobile: isMobile,
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildContent(
    BuildContext context, {
    required UserProfile profile,
    required AppPreferences prefs,
    required AppPreferencesNotifier prefsNotifier,
    required bool isMobile,
  }) {
    final bool reduceMotion = AppMotion.reduceMotion(context);

    final Widget card = _SingleProfileCard(
      profile: profile,
      prefs: prefs,
      prefsNotifier: prefsNotifier,
      signingOut: _signingOut,
      showHaptics: isMobile,
      onEditProfileTap: () => _openEditProfileDialog(profile),
      onEditProgrammeTap: () =>
          _openEditProfileDialog(profile, focusProgramme: true),
      onSignOutTap: _confirmAndSignOut,
    );

    if (reduceMotion) {
      return card.animate().fadeIn(duration: AppMotion.reducedMotionFade);
    }

    return card
        .animate()
        .fadeIn(
          duration: AppMotion.pageEnterDuration,
          curve: Curves.easeOut,
        )
        .scale(
          begin: const Offset(0.96, 0.96),
          end: const Offset(1, 1),
          duration: AppMotion.pageEnterDuration,
          curve: AppMotion.pageEnterCurve,
        );
  }
}

/// Top bar sharing the exact same centered container width & horizontal padding
/// as the profile card below.
class _ProfileTopBar extends StatelessWidget {
  final double maxWidth;
  final double horizontalPadding;
  final bool isDesktop;
  final bool isMobile;
  final String backLabel;
  final VoidCallback onBackTap;

  const _ProfileTopBar({
    required this.maxWidth,
    required this.horizontalPadding,
    required this.isDesktop,
    required this.isMobile,
    required this.backLabel,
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
                  label: backLabel,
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
                                    backLabel,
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

/// Single centered Neo-Arcade settings card containing a compact identity bar,
/// Details, Preferences (without Language), and Account.
class _SingleProfileCard extends StatelessWidget {
  final UserProfile profile;
  final AppPreferences prefs;
  final AppPreferencesNotifier prefsNotifier;
  final bool signingOut;
  final bool showHaptics;
  final VoidCallback onEditProfileTap;
  final VoidCallback onEditProgrammeTap;
  final VoidCallback onSignOutTap;

  const _SingleProfileCard({
    required this.profile,
    required this.prefs,
    required this.prefsNotifier,
    required this.signingOut,
    required this.showHaptics,
    required this.onEditProfileTap,
    required this.onEditProgrammeTap,
    required this.onSignOutTap,
  });

  String _roleLabel(UserRole role) {
    return switch (role) {
      UserRole.student => 'Student',
      UserRole.teacher => 'Teacher',
      UserRole.admin => 'Admin',
    };
  }

  Color _roleFill(AppTokens tokens, UserRole role) {
    return switch (role) {
      UserRole.student => tokens.limeSoft,
      UserRole.teacher => tokens.skySoft,
      UserRole.admin => tokens.sunSoft,
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool effectiveReduceMotion = prefs.resolveReduceMotion(context);

    final String name = profile.displayName.trim().isNotEmpty
        ? profile.displayName.trim()
        : 'Student';
    final String initial = name.substring(0, 1).toUpperCase();

    void feedback() {
      if (prefs.hapticsEnabled) {
        HapticFeedback.selectionClick();
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: tokens.line, width: 2.0),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.card - 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Compact identity strip at top of card
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: tokens.sun,
                      shape: BoxShape.circle,
                      border: Border.all(color: tokens.outline, width: 2.0),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initial,
                      style: textTheme.titleLarge?.copyWith(
                        color: tokens.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleLarge?.copyWith(
                            color: tokens.text,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _roleFill(tokens, profile.role),
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                            border: Border.all(
                              color: tokens.outline,
                              width: 1.5,
                            ),
                          ),
                          child: Text(
                            _roleLabel(profile.role),
                            style: textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                              color: tokens.text,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _OutlinedSecondaryButton(
                    label: 'Edit',
                    icon: Symbols.edit_rounded,
                    height: 40,
                    fullWidth: false,
                    onPressed: onEditProfileTap,
                  ),
                ],
              ),
            ),

            const _ThinDivider(),

            // DETAILS
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Text(
                'DETAILS',
                style: textTheme.labelSmall?.copyWith(color: tokens.textMuted),
              ),
            ),
            _EmailDetailRow(
              email: profile.email.trim(),
              hapticsEnabled: prefs.hapticsEnabled,
            ),
            const _ThinDivider(indent: 20, endIndent: 20),
            _ProgrammeDetailRow(
              major: profile.major.trim(),
              onTap: onEditProgrammeTap,
            ),

            const SizedBox(height: 12),
            const _ThinDivider(),

            // PREFERENCES (Language removed)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Text(
                'PREFERENCES',
                style: textTheme.labelSmall?.copyWith(color: tokens.textMuted),
              ),
            ),
            _SwitchPreferenceRow(
              icon: Symbols.volume_up_rounded,
              label: 'Sound',
              value: prefs.soundEnabled,
              semanticsLabel: 'Sound effects',
              onChanged: (v) {
                feedback();
                prefsNotifier.setSoundEnabled(v);
              },
            ),
            const _ThinDivider(indent: 20, endIndent: 20),
            _SegmentedPreferenceRow<ThemeMode>(
              icon: Symbols.contrast_rounded,
              label: 'Theme',
              value: prefs.themeMode,
              controlWidth: 228,
              onChanged: (mode) {
                feedback();
                prefsNotifier.setThemeMode(mode);
              },
              options: const <ArcadeSegmentOption<ThemeMode>>[
                ArcadeSegmentOption<ThemeMode>(
                  value: ThemeMode.light,
                  label: 'Light',
                ),
                ArcadeSegmentOption<ThemeMode>(
                  value: ThemeMode.dark,
                  label: 'Dark',
                ),
                ArcadeSegmentOption<ThemeMode>(
                  value: ThemeMode.system,
                  label: 'System',
                ),
              ],
            ),
            const _ThinDivider(indent: 20, endIndent: 20),
            _SwitchPreferenceRow(
              icon: Symbols.motion_photos_off_rounded,
              label: 'Reduce motion',
              value: effectiveReduceMotion,
              semanticsLabel: 'Reduce motion',
              onChanged: (v) {
                feedback();
                prefsNotifier.setReduceMotion(v);
              },
            ),
            if (showHaptics) ...[
              const _ThinDivider(indent: 20, endIndent: 20),
              _SwitchPreferenceRow(
                icon: Symbols.vibration_rounded,
                label: 'Haptics',
                value: prefs.hapticsEnabled,
                semanticsLabel: 'Haptic feedback',
                onChanged: (v) {
                  if (v) HapticFeedback.selectionClick();
                  prefsNotifier.setHapticsEnabled(v);
                },
              ),
            ],

            const SizedBox(height: 12),
            const _ThinDivider(),

            // ACCOUNT
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Text(
                'ACCOUNT',
                style: textTheme.labelSmall?.copyWith(color: tokens.textMuted),
              ),
            ),
            _SignOutListRow(
              signingOut: signingOut,
              onTap: onSignOutTap,
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

class _ThinDivider extends StatelessWidget {
  final double indent;
  final double endIndent;

  const _ThinDivider({this.indent = 0, this.endIndent = 0});

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: indent,
      endIndent: endIndent,
      color: context.tokens.line,
    );
  }
}

/// White `surface` 40x40 rounded icon box with `1.5px line` border.
class _RowIconFrame extends StatelessWidget {
  final IconData icon;

  const _RowIconFrame({required this.icon});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.line, width: 1.5),
      ),
      child: Icon(
        icon,
        weight: 500,
        size: 20,
        color: tokens.textSecondary,
      ),
    );
  }
}

class _EmailDetailRow extends StatefulWidget {
  final String email;
  final bool hapticsEnabled;

  const _EmailDetailRow({
    required this.email,
    required this.hapticsEnabled,
  });

  @override
  State<_EmailDetailRow> createState() => _EmailDetailRowState();
}

class _EmailDetailRowState extends State<_EmailDetailRow> {
  bool _copied = false;
  bool _hovered = false;
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  Future<void> _copyEmail() async {
    if (widget.email.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: widget.email));
    if (widget.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    if (!mounted) return;
    setState(() => _copied = true);
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool hasEmail = widget.email.isNotEmpty;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 12, 6),
        child: Row(
          children: [
            const _RowIconFrame(icon: Symbols.mail_rounded),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Email',
                    style: textTheme.bodySmall?.copyWith(
                      color: tokens.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Tooltip(
                    message: hasEmail ? widget.email : 'Not available',
                    child: Text(
                      hasEmail ? widget.email : 'Not available',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyLarge?.copyWith(
                        color: hasEmail ? tokens.text : tokens.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (hasEmail)
              Tooltip(
                message: _copied ? 'Copied' : 'Copy email',
                child: Semantics(
                  button: true,
                  label: _copied ? 'Email copied' : 'Copy email',
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    onEnter: (_) => setState(() => _hovered = true),
                    onExit: (_) => setState(() => _hovered = false),
                    child: InkWell(
                      onTap: _copyEmail,
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Center(
                          child: AnimatedContainer(
                            duration: AppMotion.reduceMotion(context)
                                ? AppMotion.reducedMotionFade
                                : const Duration(milliseconds: 150),
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: _copied
                                  ? tokens.limeSoft
                                  : (_hovered
                                      ? tokens.surfaceAlt
                                      : tokens.surface),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _copied || _hovered
                                    ? tokens.outline
                                    : tokens.line,
                                width: 1.5,
                              ),
                            ),
                            child: AnimatedSwitcher(
                              duration: AppMotion.reduceMotion(context)
                                  ? AppMotion.reducedMotionFade
                                  : const Duration(milliseconds: 180),
                              child: _copied
                                  ? Icon(
                                      Symbols.check_rounded,
                                      key: const ValueKey<String>('copied'),
                                      weight: 700,
                                      size: 20,
                                      color: tokens.success,
                                    )
                                  : Icon(
                                      Symbols.content_copy_rounded,
                                      key: const ValueKey<String>('copy'),
                                      weight: 500,
                                      size: 18,
                                      color: tokens.textSecondary,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProgrammeDetailRow extends StatelessWidget {
  final String major;
  final VoidCallback onTap;

  const _ProgrammeDetailRow({
    required this.major,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool hasMajor = major.isNotEmpty;

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 16, 6),
          child: Row(
            children: [
              const _RowIconFrame(icon: Symbols.school_rounded),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Programme / Major',
                      style: textTheme.bodySmall?.copyWith(
                        color: tokens.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      hasMajor ? major : 'Add your programme',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyLarge?.copyWith(
                        color: hasMajor ? tokens.text : tokens.primaryText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Symbols.chevron_right_rounded,
                weight: 500,
                size: 20,
                color: tokens.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwitchPreferenceRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool value;
  final String semanticsLabel;
  final ValueChanged<bool> onChanged;

  const _SwitchPreferenceRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.semanticsLabel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: () => onChanged(!value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 3, 16, 3),
          child: Row(
            children: [
              _RowIconFrame(icon: icon),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: textTheme.bodyLarge?.copyWith(
                    color: tokens.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              _ProfileArcadeSwitch(
                value: value,
                semanticsLabel: semanticsLabel,
                onChanged: onChanged,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileArcadeSwitch extends StatelessWidget {
  final bool value;
  final String semanticsLabel;
  final ValueChanged<bool> onChanged;

  const _ProfileArcadeSwitch({
    required this.value,
    required this.semanticsLabel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final bool reduceMotion = AppMotion.reduceMotion(context);

    return Semantics(
      toggled: value,
      enabled: true,
      label: semanticsLabel,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(!value),
          child: SizedBox(
            width: 52,
            height: 48,
            child: Center(
              child: AnimatedContainer(
                duration: reduceMotion
                    ? AppMotion.reducedMotionFade
                    : const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                width: 48,
                height: 28,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: value ? tokens.lime : tokens.surfaceAlt,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(color: tokens.outline, width: 2.0),
                ),
                child: AnimatedAlign(
                  duration: reduceMotion
                      ? AppMotion.reducedMotionFade
                      : const Duration(milliseconds: 200),
                  curve: reduceMotion ? Curves.linear : Curves.easeOutBack,
                  alignment:
                      value ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: tokens.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: tokens.outline, width: 2.0),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SegmentedPreferenceRow<T> extends StatelessWidget {
  final IconData icon;
  final String label;
  final T value;
  final double controlWidth;
  final ValueChanged<T> onChanged;
  final List<ArcadeSegmentOption<T>> options;

  const _SegmentedPreferenceRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.controlWidth,
    required this.onChanged,
    required this.options,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool stackVertically = constraints.maxWidth < 430;

        if (stackVertically) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _RowIconFrame(icon: icon),
                    const SizedBox(width: 14),
                    Text(
                      label,
                      style: textTheme.bodyLarge?.copyWith(
                        color: tokens.text,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ArcadeSegmented<T>(
                  height: 44,
                  value: value,
                  onChanged: onChanged,
                  options: options,
                ),
              ],
            ),
          );
        }

        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 7, 16, 7),
            child: Row(
              children: [
                _RowIconFrame(icon: icon),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: textTheme.bodyLarge?.copyWith(
                      color: tokens.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: controlWidth,
                  child: ArcadeSegmented<T>(
                    height: 40,
                    value: value,
                    onChanged: onChanged,
                    options: options,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SignOutListRow extends StatelessWidget {
  final bool signingOut;
  final VoidCallback onTap;

  const _SignOutListRow({
    required this.signingOut,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: signingOut ? null : onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 16, 6),
          child: Row(
            children: [
              SizedBox(
                width: 40,
                height: 40,
                child: Center(
                  child: signingOut
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(tokens.error),
                          ),
                        )
                      : Icon(
                          Symbols.logout_rounded,
                          weight: 600,
                          size: 22,
                          color: tokens.error,
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  signingOut ? 'Signing out…' : 'Sign out',
                  style: textTheme.bodyLarge?.copyWith(
                    color: tokens.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OutlinedSecondaryButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;
  final bool fullWidth;
  final bool autofocus;

  const _OutlinedSecondaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 48,
    this.fullWidth = true,
    this.autofocus = false,
  });

  @override
  State<_OutlinedSecondaryButton> createState() =>
      _OutlinedSecondaryButtonState();
}

class _OutlinedSecondaryButtonState extends State<_OutlinedSecondaryButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool enabled = widget.onPressed != null;

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: Focus(
        autofocus: widget.autofocus,
        onKeyEvent: (_, event) {
          if (enabled &&
              event is KeyDownEvent &&
              (event.logicalKey == LogicalKeyboardKey.enter ||
                  event.logicalKey == LogicalKeyboardKey.space)) {
            widget.onPressed?.call();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() {
            _hovered = false;
            _pressed = false;
          }),
          child: GestureDetector(
            onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
            onTapUp: enabled
                ? (_) {
                    setState(() => _pressed = false);
                    HapticFeedback.selectionClick();
                    widget.onPressed?.call();
                  }
                : null,
            onTapCancel:
                enabled ? () => setState(() => _pressed = false) : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Center(
                widthFactor: widget.fullWidth ? null : 1.0,
                child: AnimatedContainer(
                  duration: AppMotion.reduceMotion(context)
                      ? AppMotion.reducedMotionFade
                      : AppMotion.buttonPressDuration,
                  width: widget.fullWidth ? double.infinity : null,
                  height: widget.height,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: !enabled
                        ? tokens.surfaceAlt
                        : _pressed
                            ? tokens.surfaceAlt
                            : _hovered
                                ? tokens.sunSoft
                                : tokens.surface,
                    borderRadius: BorderRadius.circular(AppRadii.button),
                    border: Border.all(
                      color: enabled ? tokens.outline : tokens.line,
                      width: 2.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize:
                        widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.icon != null) ...[
                        Icon(
                          widget.icon,
                          weight: 600,
                          size: 17,
                          color: enabled ? tokens.text : tokens.textMuted,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        widget.label,
                        style: textTheme.labelMedium?.copyWith(
                          fontSize: 14,
                          color: enabled ? tokens.text : tokens.textMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TactileSunButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  const _TactileSunButton({
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  @override
  State<_TactileSunButton> createState() => _TactileSunButtonState();
}

class _TactileSunButtonState extends State<_TactileSunButton> {
  bool _pressed = false;

  bool get _enabled => !widget.loading && widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final bool depressed = _pressed && _enabled;

    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.label,
      child: MouseRegion(
        cursor: _enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: _enabled
              ? (_) {
                  setState(() => _pressed = false);
                  HapticFeedback.selectionClick();
                  widget.onPressed?.call();
                }
              : null,
          onTapCancel:
              _enabled ? () => setState(() => _pressed = false) : null,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: AnimatedContainer(
              duration: reduceMotion
                  ? AppMotion.reducedMotionFade
                  : AppMotion.buttonPressDuration,
              transform: Matrix4.translationValues(
                0,
                (depressed && !reduceMotion) ? 4.0 : 0.0,
                0,
              ),
              height: 48,
              decoration: BoxDecoration(
                color: _enabled || widget.loading
                    ? tokens.sun
                    : tokens.surfaceAlt,
                borderRadius: BorderRadius.circular(AppRadii.button),
                border: Border.all(
                  color: _enabled || widget.loading
                      ? tokens.outline
                      : tokens.line,
                  width: 2.0,
                ),
                boxShadow: (_enabled || widget.loading) && !depressed
                    ? tokens.buttonShadow
                    : const <BoxShadow>[],
              ),
              alignment: Alignment.center,
              child: widget.loading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        valueColor: AlwaysStoppedAnimation<Color>(tokens.ink),
                      ),
                    )
                  : Text(
                      widget.label,
                      style: textTheme.labelMedium?.copyWith(
                        fontSize: 15,
                        color: _enabled ? tokens.ink : tokens.textMuted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileMobileBottomNav extends StatelessWidget {
  final VoidCallback onPlayTap;
  final VoidCallback onLeaderboardTap;

  const _ProfileMobileBottomNav({
    required this.onPlayTap,
    required this.onLeaderboardTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    Widget item({
      required IconData icon,
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: InkWell(
            onTap: onTap,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    weight: selected ? 700 : 500,
                    size: 20,
                    color:
                        selected ? tokens.primaryText : tokens.textSecondary,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                      color: selected ? tokens.text : tokens.textSecondary,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          color: tokens.surface,
          border: Border(top: BorderSide(color: tokens.outline, width: 2.0)),
        ),
        child: Row(
          children: [
            item(
              icon: Symbols.play_arrow_rounded,
              label: 'Play',
              selected: false,
              onTap: onPlayTap,
            ),
            item(
              icon: Symbols.emoji_events_rounded,
              label: 'Leaderboard',
              selected: false,
              onTap: onLeaderboardTap,
            ),
            item(
              icon: Symbols.person_rounded,
              label: 'Profile',
              selected: true,
              onTap: () {},
            ),
          ],
        ),
      ),
    );
  }
}

class _SignOutConfirmDialog extends StatelessWidget {
  const _SignOutConfirmDialog();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return FocusScope(
      autofocus: true,
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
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
                  'Sign out of Jump & Learn?',
                  style: textTheme.titleLarge?.copyWith(
                    color: tokens.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'You can sign back in anytime with your account email.',
                  style: textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.s24),
                Row(
                  children: [
                    Expanded(
                      child: _OutlinedSecondaryButton(
                        label: 'Cancel',
                        height: 48,
                        autofocus: true,
                        onPressed: () => Navigator.of(context).pop(false),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Semantics(
                        button: true,
                        label: 'Confirm sign out',
                        child: Material(
                          color: tokens.tomatoSoft,
                          borderRadius: BorderRadius.circular(AppRadii.button),
                          child: InkWell(
                            onTap: () => Navigator.of(context).pop(true),
                            borderRadius:
                                BorderRadius.circular(AppRadii.button),
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                borderRadius:
                                    BorderRadius.circular(AppRadii.button),
                                border: Border.all(
                                  color: tokens.error,
                                  width: 2.0,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'Sign out',
                                style: textTheme.labelMedium?.copyWith(
                                  fontSize: 15,
                                  color: tokens.error,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  final UserProfile profile;
  final bool focusProgramme;

  const _EditProfileDialog({
    required this.profile,
    this.focusProgramme = false,
  });

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _majorController;
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _majorFocus = FocusNode();

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.profile.displayName);
    _majorController = TextEditingController(text: widget.profile.major);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.focusProgramme) {
        _majorFocus.requestFocus();
        _majorController.selection = TextSelection.collapsed(
          offset: _majorController.text.length,
        );
      } else {
        _nameFocus.requestFocus();
        _nameController.selection = TextSelection.collapsed(
          offset: _nameController.text.length,
        );
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _majorController.dispose();
    _nameFocus.dispose();
    _majorFocus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final major = _majorController.text.trim();

    if (name.isEmpty) {
      setState(() => _error = 'Display name cannot be empty.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await user.updateDisplayName(name);
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.profile.uid)
          .update(<String, dynamic>{
        'displayName': name,
        'major': major,
      });

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on FirebaseException {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save changes. Please try again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Something went wrong. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return FocusScope(
      autofocus: true,
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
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
                  'Edit profile',
                  style: textTheme.titleLarge?.copyWith(
                    color: tokens.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Update your display name and programme.',
                  style: textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.s20),
                if (_error != null) ...[
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: AppSpacing.s16),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.tomatoSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: tokens.error, width: 1.5),
                      ),
                      child: Text(
                        _error!,
                        style: textTheme.bodySmall?.copyWith(
                          color: tokens.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
                Text(
                  'Display name',
                  style: textTheme.labelMedium?.copyWith(color: tokens.text),
                ),
                const SizedBox(height: 6),
                ArcadeInput(
                  controller: _nameController,
                  focusNode: _nameFocus,
                  enabled: !_saving,
                  hintText: 'Your name',
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _majorFocus.requestFocus(),
                  hasError:
                      _error != null && _nameController.text.trim().isEmpty,
                ),
                const SizedBox(height: AppSpacing.s16),
                Text(
                  'Programme / Major',
                  style: textTheme.labelMedium?.copyWith(color: tokens.text),
                ),
                const SizedBox(height: 6),
                ArcadeInput(
                  controller: _majorController,
                  focusNode: _majorFocus,
                  enabled: !_saving,
                  hintText: 'e.g. Computer Science',
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) {
                    if (!_saving) _save();
                  },
                ),
                const SizedBox(height: AppSpacing.s24),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _OutlinedSecondaryButton(
                        label: 'Cancel',
                        height: 48,
                        onPressed:
                            _saving ? null : () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _TactileSunButton(
                        label: 'Save',
                        loading: _saving,
                        onPressed: _saving ? null : _save,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}