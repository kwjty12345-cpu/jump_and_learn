import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/models/app_models.dart';
import '../../../core/motion.dart';
import '../../../core/providers/game_session_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/arcade_widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/lobby_provider.dart';
import 'difficulty_sheet.dart';
import 'subject_selector.dart';
import 'widgets/lobby_widgets.dart';

typedef LobbyConfigCallback = void Function({
  required String discipline,
  required String topicId,
  required String difficulty,
  required bool isMultiplayer,
});

class LobbyScreen extends ConsumerStatefulWidget {
  final LobbyConfigCallback onStartGame;
  final VoidCallback onLeaderboardTap;

  const LobbyScreen({
    super.key,
    required this.onStartGame,
    required this.onLeaderboardTap,
  });

  @override
  ConsumerState<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends ConsumerState<LobbyScreen> {
  String _selectedDiscipline = '';
  String _selectedTopicId = '';
  String _selectedDifficulty = 'medium';
  LobbyMatchMode _matchMode = LobbyMatchMode.solo;
  String _roomCode = '';

  bool _showMobileBottomNav = true;

  bool _isLaunching = false;
  String? _countdownLabel;
  bool _countdownIsGo = false;
  String? _matchError;
  int _codeShakeToken = 0;

  @override
  void initState() {
    super.initState();
    final session = ref.read(gameSessionProvider);
    _selectedDiscipline = session.discipline;
    _selectedTopicId = session.topicId;
    _selectedDifficulty = session.difficulty.toLowerCase();
    _roomCode = session.roomCode ?? '';
    if (!session.isMultiplayer) {
      _matchMode = LobbyMatchMode.solo;
    } else if (_roomCode.length == 6) {
      _matchMode = LobbyMatchMode.join;
    } else {
      _matchMode = LobbyMatchMode.host;
    }
  }

  void _changeDiscipline(String discipline, List<TopicModel> topics) {
    final matching = topics.where((t) => t.discipline == discipline).toList();
    setState(() {
      _selectedDiscipline = discipline;
      _selectedTopicId = matching.isNotEmpty ? matching.first.id : '';
      _matchError = null;
    });
  }

  Future<void> _handleStartMatch({
    required String discipline,
    required TopicModel? topic,
  }) async {
    if (_isLaunching || topic == null) return;

    if (_matchMode == LobbyMatchMode.join && _roomCode.length < 6) {
      setState(() {
        _matchError = 'Enter a valid 6-digit room code.';
        _codeShakeToken++;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isLaunching = true;
      _matchError = null;
    });

    final bool reduceMotion = AppMotion.reduceMotion(context);
    final Duration stepDuration = reduceMotion
        ? AppMotion.reducedMotionFade
        : AppMotion.countdownStepDuration;

    try {
      for (int count = 3; count >= 1; count--) {
        if (!mounted) return;
        setState(() {
          _countdownLabel = '$count';
          _countdownIsGo = false;
        });
        await Future<void>.delayed(stepDuration);
      }

      if (!mounted) return;
      setState(() {
        _countdownLabel = 'GO!';
        _countdownIsGo = true;
      });
      await Future<void>.delayed(
        reduceMotion
            ? AppMotion.reducedMotionFade
            : AppMotion.countdownGoDuration,
      );

      if (!mounted) return;
      final bool isMultiplayer = _matchMode != LobbyMatchMode.solo;
      if (_matchMode == LobbyMatchMode.join && _roomCode.length == 6) {
        ref.read(gameSessionProvider.notifier).setRoomCode(_roomCode);
      }

      widget.onStartGame(
        discipline: discipline,
        topicId: topic.id,
        difficulty: _selectedDifficulty,
        isMultiplayer: isMultiplayer,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLaunching = false;
        _countdownLabel = null;
        _countdownIsGo = false;
        _matchError = 'Unable to launch match. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLaunching = false;
          _countdownLabel = null;
          _countdownIsGo = false;
        });
      }
    }
  }

  void _openLoadoutBottomSheet({
    required String discipline,
    required TopicModel? topic,
  }) {
    final tokens = context.tokens;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: tokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.sheetTop),
        ),
        side: BorderSide(color: tokens.outline, width: 2.0),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final bottomInset = MediaQuery.viewInsetsOf(sheetContext).bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: tokens.line,
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                        ),
                      ),
                      const SizedBox(height: 16),
                      LobbyLoadoutPanel(
                        embeddedInSheet: true,
                        discipline: discipline,
                        selectedTopic: topic,
                        difficulty: _selectedDifficulty,
                        matchMode: _matchMode,
                        roomCode: _roomCode,
                        errorMessage: _matchError,
                        codeShakeToken: _codeShakeToken,
                        isLaunching: _isLaunching,
                        onModeChanged: (mode) {
                          setState(() {
                            _matchMode = mode;
                            _matchError = null;
                          });
                          setSheetState(() {});
                        },
                        onRoomCodeChanged: (code) {
                          setState(() {
                            _roomCode = code;
                            _matchError = null;
                          });
                          setSheetState(() {});
                        },
                        onStartPressed: () {
                          Navigator.of(sheetContext).pop();
                          _handleStartMatch(
                            discipline: discipline,
                            topic: topic,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }


  TopicModel? _resolveActiveTopic(
    List<TopicModel> topics,
    String activeDiscipline,
  ) {
    final filtered =
        topics.where((t) => t.discipline == activeDiscipline).toList();
    if (filtered.isEmpty) return null;
    for (final t in filtered) {
      if (t.id == _selectedTopicId) return t;
    }
    return filtered.first;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final topicsAsync = ref.watch(approvedTopicsProvider);
    final profileAsync = ref.watch(currentUserProfileProvider);
    final UserProfile? profile = profileAsync.value;

    final List<TopicModel> loadedTopics = topicsAsync.value ?? const [];
    final List<String> disciplines =
        loadedTopics.map((t) => t.discipline).toSet().toList()..sort();
    final String activeDiscipline = disciplines.contains(_selectedDiscipline)
        ? _selectedDiscipline
        : (disciplines.isNotEmpty ? disciplines.first : '');
    final TopicModel? activeTopic =
        _resolveActiveTopic(loadedTopics, activeDiscipline);

    final bool canEnterStart = activeTopic != null &&
        !_isLaunching &&
        (_matchMode != LobbyMatchMode.join || _roomCode.length == 6);

    return Focus(
      autofocus: false,
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            (event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.numpadEnter) &&
            canEnterStart) {
          final focusedWidget =
              FocusManager.instance.primaryFocus?.context?.widget;
          if (focusedWidget is! EditableText) {
            _handleStartMatch(
              discipline: activeDiscipline,
              topic: activeTopic,
            );
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double width = constraints.maxWidth;
          final bool isDesktop = width >= 1024;
          final bool isTablet = width >= 600 && width < 1024;
          final bool isMobile = width < 600;

          return Stack(
            children: [
              Scaffold(
                backgroundColor: tokens.bg,
                resizeToAvoidBottomInset: true,
                bottomNavigationBar: !isDesktop
                    ? _buildCompactBottomDock(
                        isMobile: isMobile,
                        activeDiscipline: activeDiscipline,
                        activeTopic: activeTopic,
                      )
                    : null,
                body: SizedBox.expand(
                  child: ColoredBox(
                    color: tokens.bg,
                    child: SafeArea(
                      bottom: isDesktop,
                      child: Column(
                        children: [
                          LobbyTopBar(
                                profile: profile,
                                isMobile: isMobile,
                                onLeaderboardTap: widget.onLeaderboardTap,
                                onProfileTap: () => context.push(AppRoutes.profile),
                              ),
                          Expanded(
                            child: isDesktop
                                ? _buildDesktopBody(
                                    topicsAsync: topicsAsync,
                                    activeDiscipline: activeDiscipline,
                                    activeTopic: activeTopic,
                                    hasMultipleDisciplines:
                                        disciplines.length > 1,
                                  )
                                : _buildSingleColumnBody(
                                    isTablet: isTablet,
                                    isMobile: isMobile,
                                    topicsAsync: topicsAsync,
                                    activeDiscipline: activeDiscipline,
                                    activeTopic: activeTopic,
                                    hasMultipleDisciplines:
                                        disciplines.length > 1,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (_countdownLabel != null)
                LobbyCountdownOverlay(
                  label: _countdownLabel!,
                  isGo: _countdownIsGo,
                ),
            ],
          );
        },
      ),
    );
  }

  /// Desktop (>= 1024): Centered 1240px, 8:4 columns, gap 32, plain `bg`.
  /// Left column scrolls independently; right LoadoutPanel stays pinned.
  Widget _buildDesktopBody({
    required AsyncValue<List<TopicModel>> topicsAsync,
    required String activeDiscipline,
    required TopicModel? activeTopic,
    required bool hasMultipleDisciplines,
  }) {
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final int tierStep = hasMultipleDisciplines ? 3 : 2;

    final Widget leftCol = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(0, 24, 4, 36),
      child: _buildStepsContent(
        topicsAsync: topicsAsync,
        activeDiscipline: activeDiscipline,
        activeTopic: activeTopic,
        tierStep: tierStep,
        isMobile: false,
      ),
    );

    final Widget rightCol = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(0, 24, 4, 28),
      child: LobbyLoadoutPanel(
        discipline: activeDiscipline,
        selectedTopic: activeTopic,
        difficulty: _selectedDifficulty,
        matchMode: _matchMode,
        roomCode: _roomCode,
        errorMessage: _matchError,
        codeShakeToken: _codeShakeToken,
        isLaunching: _isLaunching,
        onModeChanged: (mode) => setState(() {
          _matchMode = mode;
          _matchError = null;
        }),
        onRoomCodeChanged: (code) => setState(() {
          _roomCode = code;
          _matchError = null;
        }),
        onStartPressed: () => _handleStartMatch(
          discipline: activeDiscipline,
          topic: activeTopic,
        ),
      ),
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1240),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 8, child: leftCol),
              const SizedBox(width: 32),
              Expanded(
                flex: 4,
                child: reduceMotion
                    ? rightCol
                        .animate()
                        .fadeIn(duration: AppMotion.reducedMotionFade)
                    : rightCol
                        .animate(delay: AppMotion.staggerInterval * 2)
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
            ],
          ),
        ),
      ),
    );
  }

  /// Tablet (600–1023, maxWidth 680) & Mobile (<600, padding 16).
  Widget _buildSingleColumnBody({
    required bool isTablet,
    required bool isMobile,
    required AsyncValue<List<TopicModel>> topicsAsync,
    required String activeDiscipline,
    required TopicModel? activeTopic,
    required bool hasMultipleDisciplines,
  }) {
    final int tierStep = hasMultipleDisciplines ? 3 : 2;

    return NotificationListener<UserScrollNotification>(
      onNotification: (notification) {
        if (!isMobile) return false;
        if (notification.direction == ScrollDirection.reverse &&
            _showMobileBottomNav) {
          setState(() => _showMobileBottomNav = false);
        } else if (notification.direction == ScrollDirection.forward &&
            !_showMobileBottomNav) {
          setState(() => _showMobileBottomNav = true);
        }
        return false;
      },
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          isMobile ? 16 : 24,
          16,
          isMobile ? 16 : 24,
          28,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isTablet ? 680 : double.infinity,
            ),
            child: _buildStepsContent(
              topicsAsync: topicsAsync,
              activeDiscipline: activeDiscipline,
              activeTopic: activeTopic,
              tierStep: tierStep,
              isMobile: isMobile,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepsContent({
    required AsyncValue<List<TopicModel>> topicsAsync,
    required String activeDiscipline,
    required TopicModel? activeTopic,
    required int tierStep,
    required bool isMobile,
  }) {
    final bool reduceMotion = AppMotion.reduceMotion(context);

    return topicsAsync.when(
      loading: () => _buildLoadingSkeleton(isMobile),
      error: (_, _) => ArcadeEmptyState(
        icon: Symbols.error_rounded,
        isError: true,
        title: 'Unable to load stages',
        subtitle: 'Please check your connection and try again.',
        actionLabel: 'Retry',
        onAction: () => ref.invalidate(approvedTopicsProvider),
      ),
      data: (topics) {
        final List<Widget> sections = <Widget>[
          SubjectSelector(
            topics: topics,
            selectedDiscipline: activeDiscipline,
            selectedTopicId: activeTopic?.id ?? '',
            isMobile: isMobile,
            onDisciplineChanged: (d) => _changeDiscipline(d, topics),
            onTopicChanged: (topicId) => setState(() {
              _selectedDiscipline = activeDiscipline;
              _selectedTopicId = topicId;
              _matchError = null;
            }),
          ),
          const SizedBox(height: AppSpacing.s24),
          DifficultySheet(
            stepNumber: tierStep,
            isMobile: isMobile,
            selectedDifficulty: _selectedDifficulty,
            recommendedDifficulty: activeTopic?.difficulty,
            onDifficultyChanged: (difficulty) => setState(() {
              _selectedDifficulty = difficulty.toLowerCase();
            }),
          ),
        ];

        if (reduceMotion) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: sections,
          ).animate().fadeIn(duration: AppMotion.reducedMotionFade);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: sections
              .animate(interval: AppMotion.staggerInterval)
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
        );
      },
    );
  }

  Widget _buildCompactBottomDock({
    required bool isMobile,
    required String activeDiscipline,
    required TopicModel? activeTopic,
  }) {
    final tokens = context.tokens;
    final bool reduceMotion = AppMotion.reduceMotion(context);

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LobbyBottomDock(
            selectedTopic: activeTopic,
            difficulty: _selectedDifficulty,
            matchMode: _matchMode,
            roomCode: _roomCode,
            isLaunching: _isLaunching,
            onOpenLoadoutSheet: () => _openLoadoutBottomSheet(
              discipline: activeDiscipline,
              topic: activeTopic,
            ),
            onStartPressed: () => _handleStartMatch(
              discipline: activeDiscipline,
              topic: activeTopic,
            ),
          ),
          if (isMobile)
            AnimatedSize(
              duration: reduceMotion
                  ? AppMotion.reducedMotionFade
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: _showMobileBottomNav
                  ? Container(
                      height: 56,
                      decoration: BoxDecoration(
                        color: tokens.surface,
                        border: Border(
                          top: BorderSide(color: tokens.line, width: 2.0),
                        ),
                      ),
                      child: Row(
                        children: [
                          _MobileNavItem(
                            icon: Symbols.play_arrow_rounded,
                            label: 'Play',
                            selected: true,
                            onTap: () {},
                          ),
                          _MobileNavItem(
                            icon: Symbols.emoji_events_rounded,
                            label: 'Leaderboard',
                            selected: false,
                            onTap: widget.onLeaderboardTap,
                          ),
                          _MobileNavItem(
                            icon: Symbols.person_rounded,
                            label: 'Profile',
                            selected: false,
                            onTap: () => context.push(AppRoutes.profile),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }

  Widget _buildLoadingSkeleton(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SkeletonBox(width: 140, height: 28, borderRadius: 8),
        const SizedBox(height: 12),
        const Row(
          children: [
            SkeletonBox(width: 112, height: 44, borderRadius: 999),
            SizedBox(width: 10),
            SkeletonBox(width: 148, height: 44, borderRadius: 999),
            SizedBox(width: 10),
            SkeletonBox(width: 108, height: 44, borderRadius: 999),
          ],
        ),
        const SizedBox(height: 24),
        const SkeletonBox(height: 48),
        const SizedBox(height: 16),
        if (isMobile)
          const Column(
            children: [
              SkeletonBox(height: 88, borderRadius: 16),
              SizedBox(height: 12),
              SkeletonBox(height: 88, borderRadius: 16),
            ],
          )
        else
          const Row(
            children: [
              Expanded(child: SkeletonBox(height: 112, borderRadius: 16)),
              SizedBox(width: 14),
              Expanded(child: SkeletonBox(height: 112, borderRadius: 16)),
            ],
          ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: SkeletonBox(
                height: isMobile ? 88 : 112,
                borderRadius: 16,
              ),
            ),
            SizedBox(width: isMobile ? 8 : 14),
            Expanded(
              child: SkeletonBox(
                height: isMobile ? 88 : 112,
                borderRadius: 16,
              ),
            ),
            SizedBox(width: isMobile ? 8 : 14),
            Expanded(
              child: SkeletonBox(
                height: isMobile ? 88 : 112,
                borderRadius: 16,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MobileNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MobileNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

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
                  color: selected ? tokens.primaryText : tokens.textSecondary,
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    color: selected ? tokens.text : tokens.textSecondary,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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