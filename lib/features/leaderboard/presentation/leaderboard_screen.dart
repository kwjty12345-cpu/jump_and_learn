import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/models/app_models.dart';
import '../../../core/motion.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/arcade_widgets.dart';
import '../providers/leaderboard_provider.dart';

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  static const List<String> _defaultDisciplines = <String>[
    'All',
    'Computer Science',
    'Business',
    'Engineering',
    'Mathematics',
  ];

  static const List<String> _difficultyOptions = <String>[
    'All',
    'Easy',
    'Medium',
    'Hard',
  ];

  static const List<String> _modeOptions = <String>[
    'All',
    'Solo',
    'Multiplayer',
  ];

  String _discipline = 'All';
  String _difficulty = 'All';
  String _mode = 'All';

  String? get currentUserId => FirebaseAuth.instance.currentUser?.uid;

  /// Unified MM:SS.d tabular time format matching the in-game stopwatch & ResultScreen.
  String formatTime(int milliseconds) {
    final safeMs = milliseconds < 0 ? 0 : milliseconds;
    final totalSeconds = safeMs ~/ 1000;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    final tenths = (safeMs % 1000) ~/ 100;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}.$tenths';
  }

  String _titleCase(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    return '${trimmed[0].toUpperCase()}${trimmed.substring(1).toLowerCase()}';
  }

  void _navigateBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.lobby);
    }
  }

  void _resetFilters() {
    HapticFeedback.selectionClick();
    setState(() {
      _discipline = 'All';
      _difficulty = 'All';
      _mode = 'All';
    });
  }

  bool get _hasActiveFilters =>
      _discipline != 'All' || _difficulty != 'All' || _mode != 'All';

  List<String> _mergeDisciplines(List<LeaderboardEntry> allRecords) {
    final set = <String>{..._defaultDisciplines};
    for (final entry in allRecords) {
      final d = entry.discipline.trim();
      if (d.isNotEmpty) set.add(d);
    }
    final extras = set.where((d) => !_defaultDisciplines.contains(d)).toList()
      ..sort();
    return <String>[..._defaultDisciplines, ...extras];
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final repository = ref.watch(leaderboardRepositoryProvider);
    final leaderboardStream = repository.getLeaderboard();

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final bool isDesktop = width >= 900;
        final bool isMobile = width < 600;
        const double maxWidth = 880.0;
        final double horizontalPadding =
            isDesktop ? 28.0 : (isMobile ? 16.0 : 24.0);

        return Scaffold(
          backgroundColor: tokens.bg,
          body: SafeArea(
            child: Column(
              children: [
                _LeaderboardTopBar(
                  maxWidth: maxWidth,
                  horizontalPadding: horizontalPadding,
                  isDesktop: isDesktop,
                  isMobile: isMobile,
                  onBackTap: _navigateBack,
                ),
                Expanded(
                  child: StreamBuilder<List<LeaderboardEntry>>(
                    stream: leaderboardStream,
                    builder: (context, snapshot) {
                      final allRecords = snapshot.data ?? const [];
                      final disciplines = _mergeDisciplines(allRecords);

                      final filteredRecords = allRecords.where((record) {
                        final matchesDiscipline = _discipline == 'All' ||
                            record.discipline == _discipline;
                        final matchesDifficulty = _difficulty == 'All' ||
                            record.difficulty.toLowerCase() ==
                                _difficulty.toLowerCase();
                        final matchesMode = _mode == 'All' ||
                            record.mode.toLowerCase() == _mode.toLowerCase();
                        return matchesDiscipline &&
                            matchesDifficulty &&
                            matchesMode;
                      }).toList()
                        ..sort(
                          (a, b) => a.totalTimeMs.compareTo(b.totalTimeMs),
                        );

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
                                // Page Heading
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'FASTEST RUNS',
                                            style:
                                                textTheme.labelSmall?.copyWith(
                                              color: tokens.textMuted,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Leaderboard',
                                            style: textTheme.displaySmall
                                                ?.copyWith(
                                              color: tokens.text,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (!snapshot.hasError &&
                                        snapshot.connectionState !=
                                            ConnectionState.waiting)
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
                                          filteredRecords.length == 1
                                              ? '1 run'
                                              : '${filteredRecords.length} runs',
                                          style: textTheme.bodySmall?.copyWith(
                                            color: tokens.textSecondary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.s16),

                                // Filter Bar Card
                                _buildFilterCard(
                                  context,
                                  disciplines: disciplines,
                                  isMobile: isMobile,
                                ),
                                const SizedBox(height: AppSpacing.s20),

                                // Content body
                                if (snapshot.connectionState ==
                                    ConnectionState.waiting)
                                  _buildLoadingSkeleton()
                                else if (snapshot.hasError)
                                  ArcadeEmptyState(
                                    icon: Symbols.error_rounded,
                                    isError: true,
                                    title: 'Failed to load leaderboard',
                                    subtitle: '${snapshot.error}',
                                    actionLabel: 'Back to lobby',
                                    onAction: _navigateBack,
                                  )
                                else if (filteredRecords.isEmpty)
                                  ArcadeEmptyState(
                                    icon: Symbols.emoji_events_rounded,
                                    title: 'No runs recorded yet',
                                    subtitle: _hasActiveFilters
                                        ? 'No runs match the current filters.'
                                        : 'Complete a course to claim the top spot on the podium.',
                                    actionLabel: _hasActiveFilters
                                        ? 'Clear filters'
                                        : null,
                                    onAction: _hasActiveFilters
                                        ? _resetFilters
                                        : null,
                                  )
                                else
                                  _buildLeaderboardData(
                                    context,
                                    records: filteredRecords,
                                    isMobile: isMobile,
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

  Widget _buildFilterCard(
    BuildContext context, {
    required List<String> disciplines,
    required bool isMobile,
  }) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);

    final Widget difficultyControl = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'DIFFICULTY',
          style: textTheme.labelSmall?.copyWith(
            fontSize: 11,
            color: tokens.textMuted,
          ),
        ),
        const SizedBox(height: 6),
        ArcadeSegmented<String>(
          height: 42,
          value: _difficulty,
          onChanged: (v) => setState(() => _difficulty = v),
          options: _difficultyOptions
              .map(
                (opt) => ArcadeSegmentOption<String>(value: opt, label: opt),
              )
              .toList(),
        ),
      ],
    );

    final Widget modeControl = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'MODE',
          style: textTheme.labelSmall?.copyWith(
            fontSize: 11,
            color: tokens.textMuted,
          ),
        ),
        const SizedBox(height: 6),
        ArcadeSegmented<String>(
          height: 42,
          value: _mode,
          onChanged: (v) => setState(() => _mode = v),
          options: _modeOptions
              .map(
                (opt) => ArcadeSegmentOption<String>(value: opt, label: opt),
              )
              .toList(),
        ),
      ],
    );

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: tokens.line, width: 2.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'SUBJECT',
                style: textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  color: tokens.textMuted,
                ),
              ),
              const Spacer(),
              if (_hasActiveFilters)
                GestureDetector(
                  onTap: _resetFilters,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: Text(
                      'Reset',
                      style: textTheme.bodySmall?.copyWith(
                        color: tokens.primaryText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(bottom: 3),
            child: Row(
              children: disciplines.map((name) {
                final bool selected = name == _discipline;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Semantics(
                    button: true,
                    selected: selected,
                    label: 'Filter subject $name',
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _discipline = name);
                      },
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      child: AnimatedContainer(
                        duration: reduceMotion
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
                          boxShadow: selected
                              ? tokens.chipHardShadow
                              : const <BoxShadow>[],
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          name,
                          style: textTheme.bodySmall?.copyWith(
                            color: selected ? tokens.ink : tokens.text,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          if (isMobile) ...[
            difficultyControl,
            const SizedBox(height: AppSpacing.s12),
            modeControl,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: difficultyControl),
                const SizedBox(width: 14),
                Expanded(flex: 5, child: modeControl),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildLeaderboardData(
    BuildContext context, {
    required List<LeaderboardEntry> records,
    required bool isMobile,
  }) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);

    final Widget podium = _buildPodiumCard(context, records, isMobile);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (reduceMotion)
          podium
        else
          podium
              .animate()
              .fadeIn(
                duration: AppMotion.pageEnterDuration,
                curve: Curves.easeOut,
              )
              .scale(
                begin: const Offset(
                  AppMotion.pageEnterScaleFrom,
                  AppMotion.pageEnterScaleFrom,
                ),
                end: const Offset(1, 1),
                duration: AppMotion.pageEnterDuration,
                curve: AppMotion.pageEnterCurve,
              ),
        const SizedBox(height: AppSpacing.s24),
        Row(
          children: [
            Text(
              'ALL RANKINGS',
              style: textTheme.labelSmall?.copyWith(color: tokens.textMuted),
            ),
            const Spacer(),
            Text(
              'Total Time (Warm-Up + Gameplay)',
              style: textTheme.bodySmall?.copyWith(
                fontSize: 12,
                color: tokens.textMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s12),
        ...List<Widget>.generate(
          records.length,
          (index) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildRankingRow(context, records[index], index),
          ),
        ),
      ],
    );
  }

  Widget _buildPodiumCard(
    BuildContext context,
    List<LeaderboardEntry> records,
    bool isMobile,
  ) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final topThree = records.take(3).toList();

    return Container(
      padding: EdgeInsets.fromLTRB(
        isMobile ? 14 : 24,
        20,
        isMobile ? 14 : 24,
        18,
      ),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(AppRadii.panel),
        border: Border.all(color: tokens.outline, width: 2.0),
        boxShadow: tokens.hardShadow,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tokens.sun,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: tokens.outline, width: 2.0),
                ),
                child: Icon(
                  Symbols.emoji_events_rounded,
                  weight: 600,
                  size: 18,
                  color: tokens.ink,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TOP 3 PODIUM',
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 11,
                        color: tokens.textMuted,
                      ),
                    ),
                    Text(
                      'Fastest Completion Times',
                      style: textTheme.titleMedium?.copyWith(
                        color: tokens.text,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 196,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (topThree.length >= 2)
                  _buildPodiumStep(
                    context,
                    player: topThree[1],
                    rank: 2,
                    blockHeight: 74,
                    fillColor: tokens.rankSilver,
                  )
                else
                  const Expanded(child: SizedBox.shrink()),
                const SizedBox(width: 8),
                _buildPodiumStep(
                  context,
                  player: topThree[0],
                  rank: 1,
                  blockHeight: 100,
                  fillColor: tokens.rankGold,
                ),
                const SizedBox(width: 8),
                if (topThree.length >= 3)
                  _buildPodiumStep(
                    context,
                    player: topThree[2],
                    rank: 3,
                    blockHeight: 58,
                    fillColor: tokens.rankBronze,
                  )
                else
                  const Expanded(child: SizedBox.shrink()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPodiumStep(
    BuildContext context, {
    required LeaderboardEntry player,
    required int rank,
    required double blockHeight,
    required Color fillColor,
  }) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool isCurrentUser = player.uid == currentUserId;
    final String ordinal = rank == 1 ? '1ST' : (rank == 2 ? '2ND' : '3RD');

    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          SizedBox(
            height: 26,
            child: rank == 1
                ? Icon(
                    Symbols.crown_rounded,
                    weight: 600,
                    size: 24,
                    color: tokens.rankGold,
                  )
                : null,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              isCurrentUser ? '${player.displayName} (You)' : player.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: textTheme.labelMedium?.copyWith(
                fontSize: 13,
                color: isCurrentUser ? tokens.primaryText : tokens.text,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: isCurrentUser ? tokens.limeSoft : tokens.surfaceAlt,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: isCurrentUser ? tokens.outline : tokens.line,
                width: 1.5,
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatTime(player.totalTimeMs),
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: tokens.text,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            height: blockHeight,
            decoration: BoxDecoration(
              color: fillColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              border: Border.all(color: tokens.outline, width: 2.0),
              boxShadow: isCurrentUser
                  ? tokens.chipHardShadow
                  : const <BoxShadow>[],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$rank',
                  style: textTheme.headlineMedium?.copyWith(
                    fontSize: rank == 1 ? 28 : 24,
                    height: 1.0,
                    color: tokens.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  ordinal,
                  style: textTheme.labelSmall?.copyWith(
                    fontSize: 10.5,
                    color: tokens.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRankingRow(
    BuildContext context,
    LeaderboardEntry result,
    int index,
  ) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final int rank = index + 1;
    final bool isCurrentUser = result.uid == currentUserId;
    final bool isTopThree = rank <= 3;

    final Color badgeBg = switch (rank) {
      1 => tokens.rankGold,
      2 => tokens.rankSilver,
      3 => tokens.rankBronze,
      _ => tokens.surfaceAlt,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isCurrentUser ? tokens.limeSoft : tokens.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(
          color: isCurrentUser ? tokens.outline : tokens.line,
          width: 2.0,
        ),
        boxShadow: isCurrentUser ? tokens.chipHardShadow : const <BoxShadow>[],
      ),
      child: Row(
        children: [
          // Square pixel rank badge
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: isTopThree ? tokens.outline : tokens.line,
                width: isTopThree ? 2.0 : 1.5,
              ),
            ),
            child: Text(
              '$rank',
              style: textTheme.labelLarge?.copyWith(
                fontSize: 15,
                color: isTopThree ? tokens.ink : tokens.textSecondary,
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
                        result.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontSize: 16,
                          color: tokens.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (isCurrentUser) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.lime,
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          border: Border.all(color: tokens.outline, width: 1.4),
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
                const SizedBox(height: 3),
                Text(
                  '${result.discipline} · ${_titleCase(result.difficulty)} · ${_titleCase(result.mode)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: tokens.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                formatTime(result.totalTimeMs),
                style: textTheme.titleMedium?.copyWith(
                  fontSize: 16.5,
                  color: tokens.text,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                'Total Time',
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  color: tokens.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingSkeleton() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SkeletonBox(height: 250, borderRadius: AppRadii.panel),
        SizedBox(height: 20),
        SkeletonBox(height: 68, borderRadius: AppRadii.card),
        SizedBox(height: 10),
        SkeletonBox(height: 68, borderRadius: AppRadii.card),
        SizedBox(height: 10),
        SkeletonBox(height: 68, borderRadius: AppRadii.card),
      ],
    );
  }
}

class _LeaderboardTopBar extends StatelessWidget {
  final double maxWidth;
  final double horizontalPadding;
  final bool isDesktop;
  final bool isMobile;
  final VoidCallback onBackTap;

  const _LeaderboardTopBar({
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
                  label: 'Back to lobby',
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
                                    'Back to lobby',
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