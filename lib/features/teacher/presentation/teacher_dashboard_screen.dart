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
import '../providers/teacher_provider.dart';
import 'material_editor_screen.dart';
import 'question_editor_screen.dart';

class TeacherDashboardScreen extends ConsumerStatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  ConsumerState<TeacherDashboardScreen> createState() =>
      _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState
    extends ConsumerState<TeacherDashboardScreen> {
  ContentStatus? _selectedStatus;
  String? _selectedDiscipline;
  String _searchQuery = '';

  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      _searchQuery.trim().isNotEmpty || _selectedDiscipline != null;

  void _resetFilters() {
    HapticFeedback.selectionClick();
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedDiscipline = null;
      _selectedStatus = null;
    });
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

  void _openCreateMaterial() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const MaterialEditorScreen(),
      ),
    );
  }

  Future<void> _confirmDelete(TopicModel topic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _DeleteMaterialDialog(topicTitle: topic.title),
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref.read(teacherMaterialRepositoryProvider).deleteTopic(topic.id);
      if (!mounted) return;
      _showToast('Material deleted.');
    } catch (e) {
      if (!mounted) return;
      _showToast('Failed to delete: $e', isError: true);
    }
  }

  String _queueTitle() {
    return switch (_selectedStatus) {
      ContentStatus.pending => 'Pending Review',
      ContentStatus.approved => 'Approved Materials',
      ContentStatus.rejected => 'Needs Revision',
      null => 'Your Materials',
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final profile = ref.watch(currentUserProfileProvider).value;
    final topicsAsync = ref.watch(teacherTopicsProvider);

    final String teacherName =
        (profile?.displayName.trim().isNotEmpty == true)
            ? profile!.displayName.trim()
            : 'Teacher';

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
                _TeacherTopBar(
                  maxWidth: maxWidth,
                  horizontalPadding: horizontalPadding,
                  isDesktop: isDesktop,
                  isMobile: isMobile,
                  profile: profile,
                  onNewMaterialTap: _openCreateMaterial,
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
                            title: 'Error loading your materials',
                            subtitle: '$e',
                            actionLabel: 'Retry',
                            onAction: () =>
                                ref.invalidate(teacherTopicsProvider),
                          ),
                        ),
                      ),
                    ),
                    data: (topics) {
                      final pendingCount = topics
                          .where((t) => t.status == ContentStatus.pending)
                          .length;
                      final approvedCount = topics
                          .where((t) => t.status == ContentStatus.approved)
                          .length;
                      final rejectedCount = topics
                          .where((t) => t.status == ContentStatus.rejected)
                          .length;

                      final disciplines = topics
                          .map((t) => t.discipline.trim())
                          .where((d) => d.isNotEmpty)
                          .toSet()
                          .toList()
                        ..sort();

                      final effectiveDiscipline =
                          disciplines.contains(_selectedDiscipline)
                              ? _selectedDiscipline
                              : null;

                      final query = _searchQuery.toLowerCase().trim();
                      final filteredTopics = topics.where((topic) {
                        final matchesStatus = _selectedStatus == null ||
                            topic.status == _selectedStatus;
                        final matchesDiscipline = effectiveDiscipline == null ||
                            topic.discipline == effectiveDiscipline;
                        final matchesSearch = query.isEmpty ||
                            topic.title.toLowerCase().contains(query) ||
                            topic.discipline.toLowerCase().contains(query) ||
                            topic.difficulty.toLowerCase().contains(query);
                        return matchesStatus &&
                            matchesDiscipline &&
                            matchesSearch;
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
                                Text(
                                  'TEACHER STUDIO',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: tokens.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Welcome, $teacherName',
                                  style: textTheme.displaySmall?.copyWith(
                                    fontSize: isMobile ? 26 : 30,
                                    color: tokens.text,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Author study notes, flashcards, and quiz questions. Admin approval is required before students can play.',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: tokens.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.s16),

                                _buildStatusStrip(
                                  isMobile: isMobile,
                                  totalCount: topics.length,
                                  pendingCount: pendingCount,
                                  approvedCount: approvedCount,
                                  rejectedCount: rejectedCount,
                                ),
                                const SizedBox(height: AppSpacing.s16),

                                if (topics.isNotEmpty) ...[
                                  _buildFilterToolbar(
                                    context,
                                    isMobile: isMobile,
                                    disciplines: disciplines,
                                    selectedDiscipline: effectiveDiscipline,
                                  ),
                                  const SizedBox(height: AppSpacing.s20),
                                ],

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
                                        filteredTopics.length == 1
                                            ? '1 material'
                                            : '${filteredTopics.length} materials',
                                        style: textTheme.bodySmall?.copyWith(
                                          fontSize: 12,
                                          color: tokens.textSecondary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    if (_hasActiveFilters ||
                                        _selectedStatus != null)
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

                                if (topics.isEmpty)
                                  ArcadeEmptyState(
                                    icon: Symbols.menu_book_rounded,
                                    title: 'No materials created yet',
                                    subtitle:
                                        'Create your first topic with warm-up notes, flashcards, and quiz questions.',
                                    actionLabel: 'New Material',
                                    onAction: _openCreateMaterial,
                                  )
                                else if (filteredTopics.isEmpty)
                                  ArcadeEmptyState(
                                    icon: Symbols.inbox_rounded,
                                    title: 'No matching materials',
                                    subtitle:
                                        'No materials match your current status, subject, or search filter.',
                                    actionLabel: 'Show all materials',
                                    onAction: _resetFilters,
                                  )
                                else
                                  ...filteredTopics.map(
                                    (topic) => Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 12),
                                      child: _TeacherTopicCard(
                                        topic: topic,
                                        isMobile: isMobile,
                                        onEditMaterial: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  MaterialEditorScreen(
                                                existingTopic: topic,
                                              ),
                                            ),
                                          );
                                        },
                                        onManageQuestions: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  QuestionEditorScreen(
                                                topic: topic,
                                              ),
                                            ),
                                          );
                                        },
                                        onDelete: topic.status ==
                                                ContentStatus.approved
                                            ? null
                                            : () => _confirmDelete(topic),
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

  Widget _buildStatusStrip({
    required bool isMobile,
    required int totalCount,
    required int pendingCount,
    required int approvedCount,
    required int rejectedCount,
  }) {
    final tokens = context.tokens;

    final cards = <Widget>[
      _StatusMetricCard(
        label: 'All',
        count: totalCount,
        icon: Symbols.inventory_2_rounded,
        accentBg: tokens.skySoft,
        badgeFill: tokens.sky,
        selected: _selectedStatus == null,
        onTap: () => setState(() => _selectedStatus = null),
      ),
      _StatusMetricCard(
        label: 'Pending',
        count: pendingCount,
        icon: Symbols.schedule_rounded,
        accentBg: tokens.sunSoft,
        badgeFill: tokens.sun,
        selected: _selectedStatus == ContentStatus.pending,
        onTap: () => setState(() => _selectedStatus = ContentStatus.pending),
      ),
      _StatusMetricCard(
        label: 'Approved',
        count: approvedCount,
        icon: Symbols.check_circle_rounded,
        accentBg: tokens.limeSoft,
        badgeFill: tokens.lime,
        selected: _selectedStatus == ContentStatus.approved,
        onTap: () => setState(() => _selectedStatus = ContentStatus.approved),
      ),
      _StatusMetricCard(
        label: 'Rejected',
        count: rejectedCount,
        icon: Symbols.cancel_rounded,
        accentBg: tokens.tomatoSoft,
        badgeFill: tokens.tomato,
        selected: _selectedStatus == ContentStatus.rejected,
        onTap: () => setState(() => _selectedStatus = ContentStatus.rejected),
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
      hintText: 'Search your materials by title, subject, or tier…',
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

    if (disciplines.isEmpty) return searchField;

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
            setState(() => _selectedDiscipline = value);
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
              const SizedBox(height: 10),
              const SkeletonBox(height: 36, width: 220, borderRadius: 10),
              const SizedBox(height: 16),
              if (isMobile)
                const Column(
                  children: [
                    SkeletonBox(height: 78, borderRadius: AppRadii.card),
                    SizedBox(height: 10),
                    SkeletonBox(height: 78, borderRadius: AppRadii.card),
                  ],
                )
              else
                const Row(
                  children: [
                    Expanded(
                      child:
                          SkeletonBox(height: 80, borderRadius: AppRadii.card),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child:
                          SkeletonBox(height: 80, borderRadius: AppRadii.card),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child:
                          SkeletonBox(height: 80, borderRadius: AppRadii.card),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child:
                          SkeletonBox(height: 80, borderRadius: AppRadii.card),
                    ),
                  ],
                ),
              const SizedBox(height: 16),
              const SkeletonBox(height: 48, borderRadius: AppRadii.input),
              const SizedBox(height: 20),
              const SkeletonBox(height: 124, borderRadius: AppRadii.card),
              const SizedBox(height: 12),
              const SkeletonBox(height: 124, borderRadius: AppRadii.card),
            ],
          ),
        ),
      ),
    );
  }
}

class _TeacherTopBar extends StatelessWidget {
  final double maxWidth;
  final double horizontalPadding;
  final bool isDesktop;
  final bool isMobile;
  final UserProfile? profile;
  final VoidCallback onNewMaterialTap;
  final VoidCallback onProfileTap;

  const _TeacherTopBar({
    required this.maxWidth,
    required this.horizontalPadding,
    required this.isDesktop,
    required this.isMobile,
    required this.profile,
    required this.onNewMaterialTap,
    required this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final name = profile?.displayName.trim() ?? '';
    final initial = name.isNotEmpty ? name.substring(0, 1).toUpperCase() : 'T';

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
                      color: tokens.skySoft,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      border: Border.all(color: tokens.outline, width: 1.5),
                    ),
                    child: Text(
                      'TEACHER',
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: tokens.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                Tooltip(
                  message: 'Create New Material',
                  child: Semantics(
                    button: true,
                    label: 'Create new material',
                    child: Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color: tokens.primary,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: tokens.outline,
                          width: 2.0,
                        ),
                        boxShadow: tokens.chipHardShadow,
                      ),
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            onNewMaterialTap();
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 10 : 14,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Symbols.add_rounded,
                                  weight: 700,
                                  size: 19,
                                  color: tokens.ink,
                                ),
                                if (!isMobile) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    'New Material',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: tokens.ink,
                                      fontWeight: FontWeight.w800,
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
      label: '$label:$count materials',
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
                          color: selected ? tokens.text : tokens.textSecondary,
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

class _TeacherTopicCard extends StatefulWidget {
  final TopicModel topic;
  final bool isMobile;
  final VoidCallback onEditMaterial;
  final VoidCallback onManageQuestions;
  final VoidCallback? onDelete;

  const _TeacherTopicCard({
    required this.topic,
    required this.isMobile,
    required this.onEditMaterial,
    required this.onManageQuestions,
    this.onDelete,
  });

  @override
  State<_TeacherTopicCard> createState() => _TeacherTopicCardState();
}

class _TeacherTopicCardState extends State<_TeacherTopicCard> {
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

    final (Color badgeBg, Color badgeBorder, Color badgeText, String label) =
        switch (topic.status) {
      ContentStatus.approved => (
          tokens.limeSoft,
          tokens.outline,
          tokens.ink,
          'Approved',
        ),
      ContentStatus.rejected => (
          tokens.tomatoSoft,
          tokens.error,
          tokens.error,
          'Rejected',
        ),
      ContentStatus.pending => (
          tokens.sunSoft,
          tokens.outline,
          tokens.ink,
          'Pending Review',
        ),
    };

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: AppMotion.reduceMotion(context)
            ? AppMotion.reducedMotionFade
            : const Duration(milliseconds: 140),
        padding: EdgeInsets.all(widget.isMobile ? 16 : 18),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(
            color: _hovered ? tokens.outline : tokens.line,
            width: 2.0,
          ),
          boxShadow: _hovered ? tokens.chipHardShadow : const <BoxShadow>[],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        topic.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontSize: 17,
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
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    border: Border.all(color: badgeBorder, width: 1.5),
                  ),
                  child: Text(
                    label,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                      color: badgeText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),

            if (topic.status == ContentStatus.rejected &&
                topic.reviewNote != null &&
                topic.reviewNote!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: tokens.tomatoSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: tokens.error, width: 1.5),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.feedback_outlined,
                      size: 18,
                      color: tokens.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          style: textTheme.bodySmall?.copyWith(
                            color: tokens.error,
                            height: 1.4,
                          ),
                          children: [
                            const TextSpan(
                              text: 'Admin feedback: ',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            TextSpan(text: topic.reviewNote!.trim()),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 14),
            Divider(height: 1, thickness: 1, color: tokens.line),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      _CardActionChip(
                        icon: Symbols.menu_book_rounded,
                        label: 'Notes & Flashcards',
                        fillColor: tokens.surface,
                        onTap: widget.onEditMaterial,
                      ),
                      _CardActionChip(
                        icon: Symbols.quiz_rounded,
                        label: 'Quiz Questions',
                        fillColor: tokens.sunSoft,
                        onTap: widget.onManageQuestions,
                      ),
                    ],
                  ),
                ),
                if (widget.onDelete != null) ...[
                  const SizedBox(width: 10),
                  Tooltip(
                    message: 'Delete material',
                    child: Semantics(
                      button: true,
                      label: 'Delete ${topic.title}',
                      child: Material(
                        color: tokens.tomatoSoft,
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          onTap: widget.onDelete,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: tokens.error,
                                width: 1.6,
                              ),
                            ),
                            child: Icon(
                              Icons.delete_outline_rounded,
                              size: 19,
                              color: tokens.error,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CardActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color fillColor;
  final VoidCallback onTap;

  const _CardActionChip({
    required this.icon,
    required this.label,
    required this.fillColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: fillColor,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: tokens.outline, width: 1.8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, weight: 600, size: 17, color: tokens.ink),
              const SizedBox(width: 7),
              Text(
                label,
                style: textTheme.bodySmall?.copyWith(
                  color: tokens.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeleteMaterialDialog extends StatelessWidget {
  final String topicTitle;

  const _DeleteMaterialDialog({required this.topicTitle});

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
                'Delete Material?',
                style: textTheme.titleLarge?.copyWith(
                  color: tokens.text,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Delete "$topicTitle" and all of its quiz questions? This action cannot be undone.',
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
                      onPressed: () => Navigator.pop(context, false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Material(
                      color: tokens.tomatoSoft,
                      borderRadius: BorderRadius.circular(AppRadii.button),
                      child: InkWell(
                        onTap: () => Navigator.pop(context, true),
                        borderRadius: BorderRadius.circular(AppRadii.button),
                        child: Container(
                          height: 46,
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
                            'Delete',
                            style: textTheme.labelLarge?.copyWith(
                              color: tokens.error,
                              fontWeight: FontWeight.w800,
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
    );
  }
}