import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/app_models.dart';
import '../../../core/motion.dart';
import '../../../core/providers/game_session_provider.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/arcade_widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/leaderboard_provider.dart';

class ResultScreen extends ConsumerStatefulWidget {
  final int warmupTimeMs;
  final int gameplayTimeMs;

  final String discipline;
  final String topicId;
  final String difficulty;
  final String mode;

  final VoidCallback onViewLeaderboard;
  final VoidCallback onReturnToLobby;

  const ResultScreen({
    super.key,
    required this.warmupTimeMs,
    required this.gameplayTimeMs,
    required this.discipline,
    required this.topicId,
    required this.difficulty,
    required this.mode,
    required this.onViewLeaderboard,
    required this.onReturnToLobby,
  });

  @override
  ConsumerState<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends ConsumerState<ResultScreen> {
  late Future<void> _saveFuture;

  int get totalTimeMs => widget.warmupTimeMs + widget.gameplayTimeMs;

  @override
  void initState() {
    super.initState();
    _saveFuture = _saveResult();
  }

  /// Unified MM:SS.d format matching in-game HUD stopwatch.
  String formatTime(int milliseconds) {
    final safeMs = milliseconds < 0 ? 0 : milliseconds;
    final seconds = safeMs ~/ 1000;
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    final tenths = (safeMs % 1000) ~/ 100;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${remainingSeconds.toString().padLeft(2, '0')}.$tenths';
  }

  String _capitalize(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    return '${trimmed[0].toUpperCase()}${trimmed.substring(1).toLowerCase()}';
  }

  Future<void> _saveResult() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('User is not logged in.');
    }

    final profile = ref.read(currentUserProfileProvider).value;
    final session = ref.read(gameSessionProvider);

    final resolvedName = (profile?.displayName.trim().isNotEmpty == true)
        ? profile!.displayName.trim()
        : (user.displayName?.trim().isNotEmpty == true
            ? user.displayName!.trim()
            : (user.email?.split('@').first ?? 'Player'));

    final entry = LeaderboardEntry(
      uid: user.uid,
      displayName: resolvedName,
      discipline: widget.discipline,
      topicId: widget.topicId,
      difficulty: widget.difficulty.toLowerCase(),
      mode: widget.mode.toLowerCase(),
      warmupTimeMs: widget.warmupTimeMs,
      gameplayTimeMs: widget.gameplayTimeMs,
      falls: session.falls,
      accuracy: session.accuracy,
    );

    final repository = ref.read(leaderboardRepositoryProvider);
    await repository.saveResult(entry);
  }

  void retrySaving() {
    setState(() {
      _saveFuture = _saveResult();
    });
  }

  ({
    int stars,
    String title,
    String subtitle,
    Color badgeFill,
    IconData icon,
  }) _resolvePerformanceTier(AppTokens tokens, double accuracyPct, int falls) {
    if (accuracyPct >= 80.0 && falls == 0) {
      return (
        stars: 3,
        title: 'Outstanding!',
        subtitle: 'Flawless jumps and sharp answers from start to finish.',
        badgeFill: tokens.sun,
        icon: Icons.emoji_events_rounded,
      );
    }
    if (accuracyPct >= 50.0) {
      return (
        stars: 2,
        title: 'Well Done!',
        subtitle:
            'Solid run — push for 80%+ accuracy with zero misses for 3 stars.',
        badgeFill: tokens.lime,
        icon: Icons.military_tech_rounded,
      );
    }
    return (
      stars: 1,
      title: 'Keep Going!',
      subtitle: 'Good practice! Review the flashcards and try another run.',
      badgeFill: tokens.sky,
      icon: Icons.auto_awesome_rounded,
    );
  }

  Widget _buildSaveBadge(AppTokens tokens, TextTheme textTheme) {
    return FutureBuilder<void>(
      future: _saveFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _StatusPill(
            bg: tokens.surfaceAlt,
            border: tokens.line,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    valueColor: AlwaysStoppedAnimation<Color>(tokens.primary),
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  'Saving…',
                  style: textTheme.bodySmall?.copyWith(
                    color: tokens.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          );
        }

        if (snapshot.hasError) {
          return InkWell(
            onTap: retrySaving,
            borderRadius: BorderRadius.circular(AppRadii.pill),
            child: _StatusPill(
              bg: tokens.tomatoSoft,
              border: tokens.error,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.refresh_rounded, size: 15, color: tokens.error),
                  const SizedBox(width: 5),
                  Text(
                    'Save failed · Retry',
                    style: textTheme.bodySmall?.copyWith(
                      color: tokens.error,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return _StatusPill(
          bg: tokens.limeSoft,
          border: tokens.outline,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_circle_rounded, size: 15, color: tokens.success),
              const SizedBox(width: 5),
              Text(
                'Result Saved',
                style: textTheme.bodySmall?.copyWith(
                  color: tokens.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTag(
    String text, {
    required Color bg,
    required Color border,
    required Color fg,
    required TextTheme textTheme,
  }) {
    if (text.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: border, width: 1.5),
      ),
      child: Text(
        text,
        style: textTheme.bodySmall?.copyWith(
          fontSize: 12,
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildKpiTile({
    required AppTokens tokens,
    required TextTheme textTheme,
    required String label,
    required String value,
    required IconData icon,
    required Color badgeFill,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: tokens.surfaceAlt,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: tokens.line, width: 2.0),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: badgeFill,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: tokens.outline, width: 1.8),
              ),
              child: Icon(icon, size: 18, color: tokens.ink),
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: textTheme.headlineMedium?.copyWith(
                  fontSize: 21,
                  color: tokens.text,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                fontSize: 12,
                color: tokens.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final session = ref.watch(gameSessionProvider);
    final rawAccuracy = session.accuracy;
    final double accuracyPct =
        (rawAccuracy <= 1 ? rawAccuracy * 100 : rawAccuracy).clamp(0.0, 100.0);
    final tier = _resolvePerformanceTier(tokens, accuracyPct, session.falls);

    final double screenW = MediaQuery.sizeOf(context).width;
    final bool isNarrow = screenW < 520;
    const double maxWidth = 620.0;
    final double horizontalPadding = isNarrow ? 16.0 : 24.0;

    final Color accuracyBadge = accuracyPct >= 80
        ? tokens.lime
        : (accuracyPct >= 50 ? tokens.sun : tokens.tomato);
    final Color missBadge = session.falls == 0 ? tokens.lime : tokens.sun;

    final Widget summaryCard = Container(
      padding: EdgeInsets.all(isNarrow ? 18 : 22),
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
          // Pixel-arcade trophy medallion + Neo-Arcade StarRating
          Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: tier.badgeFill,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: tokens.outline, width: 2.0),
                boxShadow: tokens.chipHardShadow,
              ),
              child: Icon(tier.icon, size: 30, color: tokens.ink),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: StarRating(
              filledStars: tier.stars,
              fillColor: tokens.sun,
              size: 26,
            ),
          ),
          const SizedBox(height: 8),

          Text(
            tier.title,
            textAlign: TextAlign.center,
            style: textTheme.headlineMedium?.copyWith(
              fontSize: 26,
              color: tokens.text,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            tier.subtitle,
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: tokens.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),

          // Context chips (zero pink/purple)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              _buildTag(
                widget.discipline,
                bg: tokens.surfaceAlt,
                border: tokens.line,
                fg: tokens.text,
                textTheme: textTheme,
              ),
              _buildTag(
                _capitalize(widget.difficulty),
                bg: tokens.difficultySoftColor(widget.difficulty),
                border: tokens.outline,
                fg: tokens.text,
                textTheme: textTheme,
              ),
              _buildTag(
                _capitalize(widget.mode),
                bg: tokens.skySoft,
                border: tokens.outline,
                fg: tokens.text,
                textTheme: textTheme,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 3-Column KPI Strip
          Row(
            children: [
              _buildKpiTile(
                tokens: tokens,
                textTheme: textTheme,
                label: 'Accuracy',
                value: '${accuracyPct.toStringAsFixed(0)}%',
                icon: Icons.track_changes_rounded,
                badgeFill: accuracyBadge,
              ),
              const SizedBox(width: 10),
              _buildKpiTile(
                tokens: tokens,
                textTheme: textTheme,
                label: 'Total Time',
                value: formatTime(totalTimeMs),
                icon: Icons.timer_rounded,
                badgeFill: tokens.primary,
              ),
              const SizedBox(width: 10),
              _buildKpiTile(
                tokens: tokens,
                textTheme: textTheme,
                label: 'Missed Jumps',
                value: '${session.falls}',
                icon: session.falls == 0
                    ? Icons.verified_rounded
                    : Icons.warning_amber_rounded,
                badgeFill: missBadge,
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Compact Time Breakdown Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: tokens.surfaceAlt,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tokens.line, width: 1.5),
            ),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 14,
              runSpacing: 4,
              children: [
                _BreakdownItem(
                  icon: Icons.menu_book_rounded,
                  label: 'Warm-Up',
                  value: formatTime(widget.warmupTimeMs),
                ),
                Text(
                  '·',
                  style: TextStyle(
                    color: tokens.textMuted,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                _BreakdownItem(
                  icon: Icons.sports_esports_rounded,
                  label: 'Gameplay',
                  value: formatTime(widget.gameplayTimeMs),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          _buildActionButtons(isNarrow),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: tokens.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Dedicated top bar prevents header clipping on compact viewports
            Container(
              height: isNarrow ? 56 : 60,
              decoration: BoxDecoration(
                color: tokens.surface,
                border: Border(
                  bottom: BorderSide(color: tokens.outline, width: 2.0),
                ),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: maxWidth),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPadding,
                    ),
                    child: Row(
                      children: [
                        Text(
                          'Game Results',
                          style: textTheme.titleLarge?.copyWith(
                            fontSize: isNarrow ? 18 : 20,
                            color: tokens.text,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        _buildSaveBadge(tokens, textTheme),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPadding,
                      vertical: 16,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - 32).clamp(
                          0.0,
                          double.infinity,
                        ),
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: maxWidth),
                          child: reduceMotion
                              ? summaryCard
                              : summaryCard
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
  }

  Widget _buildActionButtons(bool isNarrow) {
    final Widget lobbyBtn = ArcadeButton(
      label: 'Return to Lobby',
      variant: ArcadeButtonVariant.secondary,
      height: 52,
      leadingIcon: Icons.home_rounded,
      onPressed: widget.onReturnToLobby,
    );

    final Widget leaderboardBtn = ArcadeButton(
      label: 'Leaderboard',
      variant: ArcadeButtonVariant.primary,
      height: 52,
      leadingIcon: Icons.leaderboard_rounded,
      onPressed: widget.onViewLeaderboard,
    );

    if (isNarrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          leaderboardBtn,
          const SizedBox(height: 10),
          lobbyBtn,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 5, child: lobbyBtn),
        const SizedBox(width: 12),
        Expanded(flex: 6, child: leaderboardBtn),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  final Color bg;
  final Color border;
  final Widget child;
  const _StatusPill({
    required this.bg,
    required this.border,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: border, width: 1.5),
      ),
      child: child,
    );
  }
}

class _BreakdownItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _BreakdownItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: tokens.textSecondary),
        const SizedBox(width: 5),
        Text(
          '$label ',
          style: textTheme.bodySmall?.copyWith(
            color: tokens.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          value,
          style: textTheme.labelMedium?.copyWith(
            color: tokens.text,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}