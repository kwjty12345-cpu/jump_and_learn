import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/models/app_models.dart';
import '../../../core/providers/game_session_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/leaderboard_provider.dart';

class ResultScreen extends ConsumerStatefulWidget {
  // Time information
  final int warmupTimeMs;
  final int gameplayTimeMs;

  // Game information
  final String discipline;
  final String topicId;
  final String difficulty;
  final String mode;

  // Navigation callbacks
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
  static const Color _inkColor = Color(0xFF1F2540);
  static const Color _mutedInk = Color(0xFF475569);
  static const Color _primaryPink = Color(0xFFFF4D8D);
  static const Color _primaryPinkLight = Color(0xFFFF7BAC);
  static const Color _accentPurple = Color(0xFF6C5CE7);
  static const Color _mintGreen = Color(0xFF00C2A8);
  static const Color _warmGold = Color(0xFFFFB84D);
  static const Color _successGreen = Color(0xFF16A34A);
  static const Color _errorCoral = Color(0xFFF43F5E);

  late Future<void> _saveFuture;

  int get totalTimeMs => widget.warmupTimeMs + widget.gameplayTimeMs;

  @override
  void initState() {
    super.initState();
    _saveFuture = _saveResult();
  }

  /// Unified MM:SS.d format matching in-game HUD stopwatch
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
    Color trophyColor,
    Color haloColor,
    IconData icon,
  }) _resolvePerformanceTier(double accuracyPct, int falls) {
    if (accuracyPct >= 80.0 && falls == 0) {
      return (
        stars: 3,
        title: 'Outstanding!',
        subtitle: 'Flawless jumps and sharp answers from start to finish.',
        trophyColor: _warmGold,
        haloColor: const Color(0xFFFEF3C7),
        icon: Icons.emoji_events_rounded,
      );
    }
    if (accuracyPct >= 50.0) {
      return (
        stars: 2,
        title: 'Well Done!',
        subtitle: 'Solid run — push for 80%+ accuracy with zero misses for 3 stars.',
        trophyColor: _accentPurple,
        haloColor: const Color(0xFFEDE9FE),
        icon: Icons.military_tech_rounded,
      );
    }
    return (
      stars: 1,
      title: 'Keep Going!',
      subtitle: 'Good practice! Review the flashcards and try another run.',
      trophyColor: _primaryPink,
      haloColor: const Color(0xFFFFE4EF),
      icon: Icons.auto_awesome_rounded,
    );
  }

  Widget _buildSaveBadge() {
    return FutureBuilder<void>(
      future: _saveFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _StatusPill(
            bg: Colors.white.withValues(alpha: 0.85),
            border: const Color(0xFFCBD5E1),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _primaryPink,
                  ),
                ),
                SizedBox(width: 7),
                Text(
                  'Saving…',
                  style: TextStyle(
                    color: _inkColor,
                    fontSize: 12.5,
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
            borderRadius: BorderRadius.circular(20),
            child: _StatusPill(
              bg: const Color(0xFFFFF1F2),
              border: _errorCoral.withValues(alpha: 0.55),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.refresh_rounded, size: 15, color: _errorCoral),
                  SizedBox(width: 5),
                  Text(
                    'Save failed · Retry',
                    style: TextStyle(
                      color: Color(0xFFBE123C),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return _StatusPill(
          bg: const Color(0xFFECFDF5),
          border: const Color(0xFF86EFAC),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_circle_rounded, size: 15, color: _successGreen),
              SizedBox(width: 5),
              Text(
                'Result Saved',
                style: TextStyle(
                  color: Color(0xFF166534),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTag(String text, Color bg, Color fg) {
    if (text.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _buildKpiTile({
    required String label,
    required String value,
    required IconData icon,
    required Color accent,
    bool monospace = false,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 19, color: accent),
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  color: _inkColor,
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  fontFamily: monospace ? 'monospace' : null,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _mutedInk,
                fontSize: 12.5,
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
    final session = ref.watch(gameSessionProvider);
    final rawAccuracy = session.accuracy;
    final double accuracyPct =
        (rawAccuracy <= 1 ? rawAccuracy * 100 : rawAccuracy).clamp(0.0, 100.0);
    final tier = _resolvePerformanceTier(accuracyPct, session.falls);
    final bool isNarrow = MediaQuery.sizeOf(context).width < 500;

    final Color accuracyAccent = accuracyPct >= 80
        ? _successGreen
        : (accuracyPct >= 50 ? _accentPurple : _errorCoral);
    final Color missAccent =
        session.falls == 0 ? _mintGreen : const Color(0xFFD97706);

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFCFE8FF),
              Color(0xFFEAF4FF),
              Color(0xFFFFF3E6),
            ],
            stops: [0.0, 0.58, 1.0],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: isNarrow ? 16 : 24,
                  vertical: 14,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 28,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Integrated Top Header (never overlaps content)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Game Results',
                                style: TextStyle(
                                  color: _inkColor,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              _buildSaveBadge(),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Main Elevated White Summary Card
                          Container(
                            padding: EdgeInsets.all(isNarrow ? 18 : 24),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.9),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF334155)
                                      .withValues(alpha: 0.12),
                                  blurRadius: 28,
                                  offset: const Offset(0, 12),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Tier Badge + 1-3 Stars
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: tier.haloColor,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        tier.icon,
                                        size: 38,
                                        color: tier.trophyColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: List.generate(3, (i) {
                                    final bool earned = i < tier.stars;
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 3),
                                      child: Icon(
                                        earned
                                            ? Icons.star_rounded
                                            : Icons.star_outline_rounded,
                                        size: 28,
                                        color: earned
                                            ? _warmGold
                                            : const Color(0xFFCBD5E1),
                                      ),
                                    );
                                  }),
                                ),
                                const SizedBox(height: 8),

                                // Performance Title & Subtitle
                                Text(
                                  tier.title,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: _inkColor,
                                    fontSize: 25,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  tier.subtitle,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: _mutedInk,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 12),

                                // Discipline / Difficulty / Mode Chips
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    _buildTag(
                                      widget.discipline,
                                      const Color(0xFFEEF2FF),
                                      _accentPurple,
                                    ),
                                    _buildTag(
                                      _capitalize(widget.difficulty),
                                      const Color(0xFFFFF0F6),
                                      const Color(0xFFBE185D),
                                    ),
                                    _buildTag(
                                      _capitalize(widget.mode),
                                      const Color(0xFFECFDF5),
                                      const Color(0xFF0F766E),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 18),

                                // Primary 3-Column KPI Strip (fits cleanly in one view)
                                Row(
                                  children: [
                                    _buildKpiTile(
                                      label: 'Accuracy',
                                      value: '${accuracyPct.toStringAsFixed(0)}%',
                                      icon: Icons.track_changes_rounded,
                                      accent: accuracyAccent,
                                    ),
                                    const SizedBox(width: 10),
                                    _buildKpiTile(
                                      label: 'Total Time',
                                      value: formatTime(totalTimeMs),
                                      icon: Icons.timer_rounded,
                                      accent: _primaryPink,
                                      monospace: true,
                                    ),
                                    const SizedBox(width: 10),
                                    _buildKpiTile(
                                      label: 'Missed Jumps',
                                      value: '${session.falls}',
                                      icon: session.falls == 0
                                          ? Icons.verified_rounded
                                          : Icons.warning_amber_rounded,
                                      accent: missAccent,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),

                                // Compact Time Breakdown Strip
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 14,
                                    runSpacing: 4,
                                    children: [
                                      _BreakdownItem(
                                        icon: Icons.menu_book_rounded,
                                        label: 'Warm-Up',
                                        value: formatTime(widget.warmupTimeMs),
                                      ),
                                      const Text(
                                        '·',
                                        style: TextStyle(
                                          color: Color(0xFF94A3B8),
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      _BreakdownItem(
                                        icon: Icons.sports_esports_rounded,
                                        label: 'Gameplay',
                                        value:
                                            formatTime(widget.gameplayTimeMs),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 18),

                                // Clear Primary / Secondary Action Buttons (52px high)
                                _buildActionButtons(isNarrow),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildActionButtons(bool isNarrow) {
    final Widget leaderboardBtn = Semantics(
      button: true,
      label: 'View Leaderboard',
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [_primaryPink, _primaryPinkLight],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: _primaryPink.withValues(alpha: 0.32),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onViewLeaderboard,
            borderRadius: BorderRadius.circular(16),
            child: const Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.leaderboard_rounded, size: 20, color: Colors.white),
                  SizedBox(width: 8),
                  Text(
                    'Leaderboard',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final Widget lobbyBtn = Semantics(
      button: true,
      label: 'Return to Lobby',
      child: SizedBox(
        height: 52,
        child: OutlinedButton.icon(
          onPressed: widget.onReturnToLobby,
          icon: const Icon(Icons.home_rounded, size: 20, color: _inkColor),
          label: const Text(
            'Return to Lobby',
            style: TextStyle(
              color: _inkColor,
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      ),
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
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border, width: 1.2),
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
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: const Color(0xFF64748B)),
        const SizedBox(width: 5),
        Text(
          '$label ',
          style: const TextStyle(
            color: Color(0xFF475569),
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF1F2540),
            fontSize: 13,
            fontWeight: FontWeight.w800,
            fontFamily: 'monospace',
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}