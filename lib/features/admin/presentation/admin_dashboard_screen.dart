import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/constants/app_enums.dart';
import '../../../core/models/app_models.dart';
import '../../../core/motion.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/arcade_widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../quiz/data/firestore_seeder.dart';
import '../providers/admin_provider.dart';
import 'content_review_screen.dart';
import 'user_management_screen.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  ContentStatus? _filterStatus = ContentStatus.pending;
  String _searchQuery = '';
  String? _filterDiscipline;
  bool _isSeeding = false;

  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      _searchQuery.trim().isNotEmpty || _filterDiscipline != null;

  void _resetFilters() {
    HapticFeedback.selectionClick();
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _filterDiscipline = null;
      _filterStatus = null;
    });
  }

  Future<void> _runSeeder() async {
    final profile = ref.read(currentUserProfileProvider).value;
    if (profile == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => const _SeedConfirmDialog(),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isSeeding = true);

    try {
      await FirestoreSeeder.uploadSeedData(adminUid: profile.uid);
      if (!mounted) return;
      _showToast('Demo seed data uploaded successfully.');
    } catch (e) {
      if (!mounted) return;
      _showToast('Seeder failed: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isSeeding = false);
      }
    }
  }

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

  List<TopicModel> _filterTopics(List<TopicModel> topics) {
    final query = _searchQuery.toLowerCase().trim();
    return topics.where((topic) {
      final matchesStatus =
          _filterStatus == null || topic.status == _filterStatus;
      final matchesDiscipline =
          _filterDiscipline == null || topic.discipline == _filterDiscipline;
      final matchesSearch = query.isEmpty ||
          topic.title.toLowerCase().contains(query) ||
          topic.discipline.toLowerCase().contains(query) ||
          topic.difficulty.toLowerCase().contains(query);

      return matchesStatus && matchesDiscipline && matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final profile = ref.watch(currentUserProfileProvider).value;
    final topicsAsync = ref.watch(adminAllTopicsProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final bool isDesktop = width >= 900;
        final bool isMobile = width < 600;
        const double maxWidth = 1000.0;
        final double horizontalPadding =
            isDesktop ? 28.0 : (isMobile ? 16.0 : 24.0);

        return Scaffold(
          backgroundColor: tokens.bg,
          body: SafeArea(
            child: Column(
              children: [
                _AdminTopBar(
                  maxWidth: maxWidth,
                  horizontalPadding: horizontalPadding,
                  isDesktop: isDesktop,
                  isMobile: isMobile,
                  isSeeding: _isSeeding,
                  profile: profile,
                  onSeedTap: _runSeeder,
                  onUsersTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const UserManagementScreen(),
                      ),
                    );
                  },
                  onProfileTap: () => context.push(AppRoutes.profile),
                ),
                Expanded(
                  child: topicsAsync.when(
                    loading: () => _buildLoadingState(
                      maxWidth: maxWidth,
                      horizontalPadding: horizontalPadding,
                      isMobile: isMobile,
                    ),
                    error: (e, _) => Center(
                      child: Padding(
                        padding: EdgeInsets.all(horizontalPadding),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 460),
                          child: ArcadeEmptyState(
                            icon: Symbols.error_rounded,
                            isError: true,
                            title: 'Failed to load moderation queue',
                            subtitle: '$e',
                            actionLabel: 'Retry',
                            onAction: () =>
                                ref.invalidate(adminAllTopicsProvider),
                          ),
                        ),
                      ),
                    ),
                    data: (allTopics) {
                      final pendingCount = allTopics
                          .where((t) => t.status == ContentStatus.pending)
                          .length;
                      final approvedCount = allTopics
                          .where((t) => t.status == ContentStatus.approved)
                          .length;
                      final rejectedCount = allTopics
                          .where((t) => t.status == ContentStatus.rejected)
                          .length;

                      final disciplines = allTopics
                          .map((t) => t.discipline.trim())
                          .where((d) => d.isNotEmpty)
                          .toSet()
                          .toList()
                        ..sort();

                      final effectiveDiscipline =
                          disciplines.contains(_filterDiscipline)
                              ? _filterDiscipline
                              : null;

                      final visibleTopics = _filterTopics(allTopics);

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
                                // Page header
                                Text(
                                  'ADMIN CONSOLE',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: tokens.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Content Moderation',
                                  style: textTheme.displaySmall?.copyWith(
                                    fontSize: isMobile ? 26 : 30,
                                    color: tokens.text,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.s16),

                                // Interactive status cards (replaces redundant status chips)
                                _buildStatusStrip(
                                  isMobile: isMobile,
                                  pendingCount: pendingCount,
                                  approvedCount: approvedCount,
                                  rejectedCount: rejectedCount,
                                  totalCount: allTopics.length,
                                ),
                                const SizedBox(height: AppSpacing.s16),

                                // Compact search + discipline toolbar
                                _buildFilterToolbar(
                                  context,
                                  isMobile: isMobile,
                                  disciplines: disciplines,
                                  selectedDiscipline: effectiveDiscipline,
                                ),
                                const SizedBox(height: AppSpacing.s20),

                                // Queue header
                                Row(
                                  children: [
                                    Text(
                                      _queueTitle(),
                                      style: textTheme.titleMedium?.copyWith(
                                        color: tokens.text,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 2,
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
                                        visibleTopics.length == 1
                                            ? '1 topic'
                                            : '${visibleTopics.length} topics',
                                        style: textTheme.bodySmall?.copyWith(
                                          fontSize: 12,
                                          color: tokens.textSecondary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    if (_hasActiveFilters)
                                      TextButton(
                                        onPressed: _resetFilters,
                                        style: TextButton.styleFrom(
                                          foregroundColor: tokens.primaryText,
                                          minimumSize: const Size(48, 36),
                                        ),
                                        child: Text(
                                          'Clear filters',
                                          style: textTheme.bodySmall?.copyWith(
                                            color: tokens.primaryText,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.s12),

                                // Topic list or empty state
                                if (visibleTopics.isEmpty)
                                  ArcadeEmptyState(
                                    icon: Symbols.inbox_rounded,
                                    title: 'No materials found',
                                    subtitle: _hasActiveFilters ||
                                            _filterStatus != null
                                        ? 'No submissions match your current status or search filter.'
                                        : 'Teacher submissions will appear here for review.',
                                    actionLabel: _hasActiveFilters ||
                                            _filterStatus != null
                                        ? 'Show all materials'
                                        : null,
                                    onAction: _hasActiveFilters ||
                                            _filterStatus != null
                                        ? _resetFilters
                                        : null,
                                  )
                                else
                                  ...visibleTopics.map(
                                    (topic) => Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 10),
                                      child: _AdminTopicCard(
                                        topic: topic,
                                        onInspect: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  ContentReviewScreen(
                                                topic: topic,
                                              ),
                                            ),
                                          );
                                        },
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

  String _queueTitle() {
    return switch (_filterStatus) {
      ContentStatus.pending => 'Pending Review',
      ContentStatus.approved => 'Approved Materials',
      ContentStatus.rejected => 'Rejected Materials',
      null => 'All Submissions',
    };
  }

  Widget _buildStatusStrip({
    required bool isMobile,
    required int pendingCount,
    required int approvedCount,
    required int rejectedCount,
    required int totalCount,
  }) {
    final tokens = context.tokens;

    final cards = <Widget>[
      _StatusMetricCard(
        label: 'Pending',
        count: pendingCount,
        icon: Symbols.schedule_rounded,
        accentBg: tokens.sunSoft,
        badgeFill: tokens.sun,
        selected: _filterStatus == ContentStatus.pending,
        onTap: () => setState(() => _filterStatus = ContentStatus.pending),
      ),
      _StatusMetricCard(
        label: 'Approved',
        count: approvedCount,
        icon: Symbols.check_circle_rounded,
        accentBg: tokens.limeSoft,
        badgeFill: tokens.lime,
        selected: _filterStatus == ContentStatus.approved,
        onTap: () => setState(() => _filterStatus = ContentStatus.approved),
      ),
      _StatusMetricCard(
        label: 'Rejected',
        count: rejectedCount,
        icon: Symbols.cancel_rounded,
        accentBg: tokens.tomatoSoft,
        badgeFill: tokens.tomato,
        selected: _filterStatus == ContentStatus.rejected,
        onTap: () => setState(() => _filterStatus = ContentStatus.rejected),
      ),
      _StatusMetricCard(
        label: 'All',
        count: totalCount,
        icon: Symbols.inventory_2_rounded,
        accentBg: tokens.skySoft,
        badgeFill: tokens.sky,
        selected: _filterStatus == null,
        onTap: () => setState(() => _filterStatus = null),
      ),
    ];

    if (isMobile) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 10),
              Expanded(child: cards[1]),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: cards[2]),
              const SizedBox(width: 10),
              Expanded(child: cards[3]),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        for (int i = 0; i < cards.length; i++) ...[
          Expanded(child: cards[i]),
          if (i < cards.length - 1) const SizedBox(width: 12),
        ],
      ],
    );
  }

  Widget _buildFilterToolbar(
    BuildContext context, {
    required bool isMobile,
    required List<String> disciplines,
    required String? selectedDiscipline,
  }) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    final Widget searchField = ArcadeInput(
      controller: _searchController,
      height: 48,
      hintText: 'Search by topic title, subject, or tier…',
      prefixIcon: Symbols.search_rounded,
      onChanged: (value) => setState(() => _searchQuery = value),
      suffixIcon: _searchQuery.isNotEmpty
          ? IconButton(
              tooltip: 'Clear search',
              icon: Icon(
                Symbols.close_rounded,
                size: 18,
                color: tokens.textSecondary,
              ),
              onPressed: () {
                _searchController.clear();
                setState(() => _searchQuery = '');
              },
            )
          : null,
    );

    final Widget disciplineDropdown = Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(AppRadii.input),
        border: Border.all(
          color: selectedDiscipline != null ? tokens.outline : tokens.line,
          width: 2.0,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: selectedDiscipline,
          isExpanded: true,
          dropdownColor: tokens.surface,
          borderRadius: BorderRadius.circular(AppRadii.card),
          icon: Icon(
            Symbols.keyboard_arrow_down_rounded,
            color: tokens.textSecondary,
            size: 20,
          ),
          style: textTheme.bodyMedium?.copyWith(
            color: tokens.text,
            fontWeight: FontWeight.w600,
          ),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('All disciplines', overflow: TextOverflow.ellipsis),
            ),
            ...disciplines.map(
              (d) => DropdownMenuItem<String?>(
                value: d,
                child: Text(d, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
          onChanged: (value) {
            HapticFeedback.selectionClick();
            setState(() => _filterDiscipline = value);
          },
        ),
      ),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          searchField,
          const SizedBox(height: 10),
          disciplineDropdown,
        ],
      );
    }

    return Row(
      children: [
        Expanded(flex: 7, child: searchField),
        const SizedBox(width: 12),
        Expanded(flex: 4, child: disciplineDropdown),
      ],
    );
  }

  Widget _buildLoadingState({
    required double maxWidth,
    required double horizontalPadding,
    required bool isMobile,
  }) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(horizontalPadding),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              const SkeletonBox(height: 36, width: 240, borderRadius: 10),
              const SizedBox(height: 16),
              if (isMobile)
                const Column(
                  children: [
                    SkeletonBox(height: 82, borderRadius: AppRadii.card),
                    SizedBox(height: 10),
                    SkeletonBox(height: 82, borderRadius: AppRadii.card),
                  ],
                )
              else
                const Row(
                  children: [
                    Expanded(
                      child:
                          SkeletonBox(height: 84, borderRadius: AppRadii.card),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child:
                          SkeletonBox(height: 84, borderRadius: AppRadii.card),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child:
                          SkeletonBox(height: 84, borderRadius: AppRadii.card),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child:
                          SkeletonBox(height: 84, borderRadius: AppRadii.card),
                    ),
                  ],
                ),
              const SizedBox(height: 16),
              const SkeletonBox(height: 48, borderRadius: AppRadii.input),
              const SizedBox(height: 20),
              const SkeletonBox(height: 76, borderRadius: AppRadii.card),
              const SizedBox(height: 10),
              const SkeletonBox(height: 76, borderRadius: AppRadii.card),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminTopBar extends StatelessWidget {
  final double maxWidth;
  final double horizontalPadding;
  final bool isDesktop;
  final bool isMobile;
  final bool isSeeding;
  final UserProfile? profile;
  final VoidCallback onSeedTap;
  final VoidCallback onUsersTap;
  final VoidCallback onProfileTap;

  const _AdminTopBar({
    required this.maxWidth,
    required this.horizontalPadding,
    required this.isDesktop,
    required this.isMobile,
    required this.isSeeding,
    required this.profile,
    required this.onSeedTap,
    required this.onUsersTap,
    required this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final name = profile?.displayName.trim() ?? '';
    final initial = name.isNotEmpty ? name.substring(0, 1).toUpperCase() : 'A';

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
                BrandWordmark(fontSize: isMobile ? 16 : 18),
                if (!isMobile) ...[
                  const SizedBox(width: 10),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: tokens.sunSoft,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      border: Border.all(color: tokens.outline, width: 1.5),
                    ),
                    child: Text(
                      'ADMIN',
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: tokens.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                _TopBarActionButton(
                  icon: Symbols.cloud_upload_rounded,
                  label: isDesktop ? 'Seed Data' : null,
                  tooltip: 'Import Demo Seed Data',
                  loading: isSeeding,
                  onTap: isSeeding ? null : onSeedTap,
                ),
                const SizedBox(width: 8),
                _TopBarActionButton(
                  icon: Symbols.manage_accounts_rounded,
                  label: isDesktop ? 'Users' : null,
                  tooltip: 'Manage User Roles',
                  onTap: onUsersTap,
                ),
                const SizedBox(width: 10),
                Tooltip(
                  message: 'Profile',
                  child: Semantics(
                    button: true,
                    label: 'Open profile',
                    child: InkWell(
                      onTap: onProfileTap,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: tokens.sun,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: tokens.outline,
                                width: 2.0,
                              ),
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
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBarActionButton extends StatelessWidget {
  final IconData icon;
  final String? label;
  final String tooltip;
  final bool loading;
  final VoidCallback? onTap;

  const _TopBarActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.label,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: tokens.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 40,
            padding: EdgeInsets.symmetric(horizontal: label != null ? 12 : 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tokens.outline, width: 2.0),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (loading)
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      valueColor: AlwaysStoppedAnimation<Color>(tokens.text),
                    ),
                  )
                else
                  Icon(icon, weight: 600, size: 18, color: tokens.text),
                if (label != null) ...[
                  const SizedBox(width: 7),
                  Text(
                    label!,
                    style: textTheme.bodySmall?.copyWith(
                      color: tokens.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusMetricCard extends StatelessWidget {
  final String label;
  final int count;
  final IconData icon;
  final Color accentBg;
  final Color badgeFill;
  final bool selected;
  final VoidCallback onTap;

  const _StatusMetricCard({
    required this.label,
    required this.count,
    required this.icon,
    required this.accentBg,
    required this.badgeFill,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);

    return Semantics(
      button: true,
      selected: selected,
      label: '$label: $count topics',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: AnimatedContainer(
            duration: reduceMotion
                ? AppMotion.reducedMotionFade
                : const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: selected ? accentBg : tokens.surface,
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(
                color: selected ? tokens.outline : tokens.line,
                width: 2.0,
              ),
              boxShadow:
                  selected ? tokens.chipHardShadow : const <BoxShadow>[],
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: selected ? badgeFill : tokens.surfaceAlt,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected ? tokens.outline : tokens.line,
                      width: 1.8,
                    ),
                  ),
                  child: Icon(
                    icon,
                    weight: 600,
                    size: 19,
                    color: selected ? tokens.ink : tokens.textSecondary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$count',
                        style: textTheme.headlineMedium?.copyWith(
                          fontSize: 22,
                          height: 1.05,
                          color: tokens.text,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 12.5,
                          color:
                              selected ? tokens.text : tokens.textSecondary,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminTopicCard extends StatefulWidget {
  final TopicModel topic;
  final VoidCallback onInspect;

  const _AdminTopicCard({
    required this.topic,
    required this.onInspect,
  });

  @override
  State<_AdminTopicCard> createState() => _AdminTopicCardState();
}

class _AdminTopicCardState extends State<_AdminTopicCard> {
  bool _hovered = false;

  String _titleCase(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Medium';
    return '${trimmed[0].toUpperCase()}${trimmed.substring(1).toLowerCase()}';
  }

  int _starsFor(String diff) {
    return switch (diff.toLowerCase()) {
      'easy' => 1,
      'hard' => 3,
      _ => 2,
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final topic = widget.topic;
    final int cardCount = topic.flashcards.length;
    final String cardsLabel = cardCount == 1 ? '1 card' : '$cardCount cards';

    final (Color statusBg, Color statusBorder, String statusLabel) =
        switch (topic.status) {
      ContentStatus.pending => (tokens.sunSoft, tokens.outline, 'Pending'),
      ContentStatus.approved => (tokens.limeSoft, tokens.outline, 'Approved'),
      ContentStatus.rejected => (tokens.tomatoSoft, tokens.error, 'Rejected'),
    };

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onInspect,
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: AnimatedContainer(
            duration: AppMotion.reduceMotion(context)
                ? AppMotion.reducedMotionFade
                : const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(
                color: _hovered ? tokens.outline : tokens.line,
                width: 2.0,
              ),
              boxShadow:
                  _hovered ? tokens.chipHardShadow : const <BoxShadow>[],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        topic.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontSize: 16.5,
                          color: tokens.text,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.surfaceAlt,
                              borderRadius:
                                  BorderRadius.circular(AppRadii.pill),
                              border:
                                  Border.all(color: tokens.line, width: 1.2),
                            ),
                            child: Text(
                              topic.discipline,
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 12,
                                color: tokens.text,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              StarRating(
                                filledStars: _starsFor(topic.difficulty),
                                fillColor:
                                    tokens.difficultyColor(topic.difficulty),
                                size: 13,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _titleCase(topic.difficulty),
                                style: textTheme.bodySmall?.copyWith(
                                  fontSize: 12,
                                  color: tokens.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '·  $cardsLabel',
                            style: textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                              color: tokens.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    border: Border.all(color: statusBorder, width: 1.5),
                  ),
                  child: Text(
                    statusLabel,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                      color: topic.status == ContentStatus.rejected
                          ? tokens.error
                          : tokens.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Symbols.chevron_right_rounded,
                  weight: 500,
                  size: 20,
                  color: _hovered ? tokens.text : tokens.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SeedConfirmDialog extends StatelessWidget {
  const _SeedConfirmDialog();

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
                'Import Demo Seed Data',
                style: textTheme.titleLarge?.copyWith(
                  color: tokens.text,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Upload demo topics, flashcards, and quiz questions from assets/seed_data/seed_data.json as Approved?',
                style: textTheme.bodySmall?.copyWith(
                  color: tokens.textSecondary,
                  height: 1.5,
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
                      onPressed: () => Navigator.pop(context, false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ArcadeButton(
                      label: 'Import Now',
                      height: 46,
                      onPressed: () => Navigator.pop(context, true),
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