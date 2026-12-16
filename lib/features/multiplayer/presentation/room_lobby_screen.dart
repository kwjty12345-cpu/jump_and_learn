import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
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
import '../../lobby/providers/lobby_provider.dart';
import '../domain/multiplayer_models.dart';
import '../providers/multiplayer_providers.dart';

enum _RoomEntryTab {
  host('Create room'),
  join('Join room');

  final String label;
  const _RoomEntryTab(this.label);
}

class RoomLobbyScreen extends ConsumerStatefulWidget {
  final VoidCallback? onEnterWarmup;
  final VoidCallback? onExitToLobby;

  const RoomLobbyScreen({
    super.key,
    this.onEnterWarmup,
    this.onExitToLobby,
  });

  @override
  ConsumerState<RoomLobbyScreen> createState() => _RoomLobbyScreenState();
}

class _RoomLobbyScreenState extends ConsumerState<RoomLobbyScreen> {
  final TextEditingController _nameController = TextEditingController();

  _RoomEntryTab _entryTab = _RoomEntryTab.host;
  String _roomCodeInput = '';
  int _codeShakeToken = 0;

  Timer? _countdownTimer;
  int? _countdownSeconds;
  bool _hasNavigatedToWarmup = false;

  @override
  void initState() {
    super.initState();
    final identity = ref.read(multiplayerIdentityProvider);
    _nameController.text = identity.displayName;

    // If the student already entered a 6-digit code in Lobby, pre-fill Join tab.
    final sessionCode = ref.read(gameSessionProvider).roomCode?.trim() ?? '';
    if (sessionCode.length == 6 && RegExp(r'^\d{6}$').hasMatch(sessionCode)) {
      _entryTab = _RoomEntryTab.join;
      _roomCodeInput = sessionCode;
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _nameController.dispose();
    super.dispose();
  }

  void _cancelCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    if (_countdownSeconds != null && mounted) {
      setState(() => _countdownSeconds = null);
    }
  }

  void _syncCountdown(MultiplayerRoom room, String currentUid) {
    if (room.status != RoomStatus.waiting || !room.allPlayersReady) {
      _cancelCountdown();
      return;
    }

    if (_countdownTimer != null) return;

    setState(() => _countdownSeconds = 3);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      final next = (_countdownSeconds ?? 1) - 1;
      if (next <= 0) {
        timer.cancel();
        _countdownTimer = null;
        setState(() => _countdownSeconds = 0);
        if (room.hostUid == currentUid) {
          ref
              .read(multiplayerControllerProvider.notifier)
              .startWarmup(room.roomCode);
        }
      } else {
        setState(() => _countdownSeconds = next);
      }
    });
  }

  void _navigateToWarmup() {
    if (_hasNavigatedToWarmup || !mounted) return;
    _hasNavigatedToWarmup = true;
    _cancelCountdown();

    if (widget.onEnterWarmup != null) {
      widget.onEnterWarmup!();
    } else {
      context.go(AppRoutes.warmup);
    }
  }

  Future<void> _handleBackToLobby() async {
    _cancelCountdown();
    await ref.read(multiplayerControllerProvider.notifier).leaveRoom();
    if (!mounted) return;
    if (widget.onExitToLobby != null) {
      widget.onExitToLobby!();
    } else {
      context.go(AppRoutes.lobby);
    }
  }

  Future<void> _submitCreate() async {
    _hasNavigatedToWarmup = false;
    await ref.read(multiplayerControllerProvider.notifier).createRoom();
  }

  Future<void> _submitJoin() async {
    if (_roomCodeInput.length < 6) {
      setState(() => _codeShakeToken++);
      return;
    }
    _hasNavigatedToWarmup = false;
    final ok = await ref
        .read(multiplayerControllerProvider.notifier)
        .joinRoom(_roomCodeInput);
    if (!ok && mounted) {
      setState(() => _codeShakeToken++);
    }
  }

  String _resolveTopicTitle(String topicId, List<TopicModel> topics) {
    for (final t in topics) {
      if (t.id == topicId && t.title.trim().isNotEmpty) {
        return t.title.trim();
      }
    }
    // Clean fallback if topic list hasn't resolved yet (never show raw snake_case)
    final cleaned = topicId
        .replaceAll(RegExp(r'^[a-z]{2,4}_'), '')
        .replaceAll(RegExp(r'_(easy|medium|hard)$', caseSensitive: false), '')
        .replaceAll('_', ' ')
        .trim();
    if (cleaned.isEmpty) return 'Selected Stage';
    return cleaned
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final session = ref.watch(gameSessionProvider);
    final identity = ref.watch(multiplayerIdentityProvider);
    final actionState = ref.watch(multiplayerControllerProvider);
    final topics = ref.watch(approvedTopicsProvider).value ?? const [];
    final activeCode = actionState.activeRoomCode;

    if (activeCode != null) {
      ref.listen<AsyncValue<MultiplayerRoom?>>(
        roomStreamProvider(activeCode),
        (_, next) {
          next.whenData((room) {
            if (!mounted) return;
            if (room == null) {
              _cancelCountdown();
              ref
                  .read(multiplayerControllerProvider.notifier)
                  .clearActiveRoom();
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
                      'The room was closed by the host.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: tokens.surface,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                );
              return;
            }

            if (room.status == RoomStatus.warmup ||
                room.status == RoomStatus.playing) {
              _navigateToWarmup();
              return;
            }

            _syncCountdown(room, identity.uid);
          });
        },
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final bool isDesktop = width >= 900;
        final bool isMobile = width < 600;
        final double horizontalPadding = isMobile ? 16.0 : 24.0;
        const double maxWidth = 600.0;

        return Scaffold(
          backgroundColor: tokens.bg,
          body: SafeArea(
            child: Column(
              children: [
                _RoomTopBar(
                  maxWidth: maxWidth,
                  horizontalPadding: horizontalPadding,
                  isDesktop: isDesktop,
                  isMobile: isMobile,
                  enabled: !actionState.isLoading,
                  onBackTap: _handleBackToLobby,
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      isMobile ? 16 : 24,
                      horizontalPadding,
                      28,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: maxWidth),
                        child: activeCode == null
                            ? _buildEntryView(
                                context,
                                session: session,
                                identity: identity,
                                actionState: actionState,
                                topicTitle:
                                    _resolveTopicTitle(session.topicId, topics),
                              )
                            : _buildWaitingRoomView(
                                context,
                                roomCode: activeCode,
                                identity: identity,
                                topics: topics,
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

  Widget _buildEntryView(
    BuildContext context, {
    required GameSession session,
    required MultiplayerIdentity identity,
    required MultiplayerActionState actionState,
    required String topicTitle,
  }) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final bool isJoin = _entryTab == _RoomEntryTab.join;

    final Widget card = Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(AppRadii.panel),
        border: Border.all(color: tokens.outline, width: 2.0),
        boxShadow: tokens.hardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'MULTIPLAYER',
            style: textTheme.labelSmall?.copyWith(color: tokens.textMuted),
          ),
          const SizedBox(height: 2),
          Text(
            'Head-to-Head Room',
            style: textTheme.headlineMedium?.copyWith(
              color: tokens.text,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.s16),

          // Compact match summary (resolved human title, zero raw DB IDs)
          _MatchSummaryStrip(
            discipline: session.discipline,
            topicTitle: topicTitle,
            difficulty: session.difficulty,
          ),

          if (identity.isGuestFallback) ...[
            const SizedBox(height: AppSpacing.s16),
            Text(
              'Player name',
              style: textTheme.labelMedium?.copyWith(color: tokens.text),
            ),
            const SizedBox(height: 6),
            ArcadeInput(
              controller: _nameController,
              height: 48,
              hintText: 'Your display name',
              prefixIcon: Symbols.person_rounded,
              onChanged: (value) => ref
                  .read(multiplayerIdentityProvider.notifier)
                  .setDisplayName(value),
            ),
          ],

          const SizedBox(height: AppSpacing.s20),

          // Single clean 2-tab switch replacing two stacked redundant cards
          ArcadeSegmented<_RoomEntryTab>(
            value: _entryTab,
            enabled: !actionState.isLoading,
            onChanged: (tab) {
              ref.read(multiplayerControllerProvider.notifier).clearError();
              setState(() => _entryTab = tab);
            },
            options: const <ArcadeSegmentOption<_RoomEntryTab>>[
              ArcadeSegmentOption<_RoomEntryTab>(
                value: _RoomEntryTab.host,
                label: 'Create room',
                icon: Symbols.add_rounded,
              ),
              ArcadeSegmentOption<_RoomEntryTab>(
                value: _RoomEntryTab.join,
                label: 'Join with code',
                icon: Symbols.login_rounded,
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.s20),

          AnimatedSwitcher(
            duration: reduceMotion
                ? AppMotion.reducedMotionFade
                : const Duration(milliseconds: 180),
            child: isJoin
                ? Column(
                    key: const ValueKey<String>('join'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Enter the 6-digit code shared by the host.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: tokens.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s12),
                      _SixDigitCodeInput(
                        code: _roomCodeInput,
                        hasError: actionState.errorMessage != null,
                        shakeToken: _codeShakeToken,
                        onChanged: (code) {
                          if (actionState.errorMessage != null) {
                            ref
                                .read(multiplayerControllerProvider.notifier)
                                .clearError();
                          }
                          setState(() => _roomCodeInput = code);
                        },
                        onCompleted:
                            actionState.isLoading ? null : _submitJoin,
                      ),
                    ],
                  )
                : Text(
                    key: const ValueKey<String>('host'),
                    'Creates a private 6-digit room for this stage so a classmate can join and race you live.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: tokens.textSecondary,
                    ),
                  ),
          ),

          if (actionState.errorMessage != null) ...[
            const SizedBox(height: AppSpacing.s16),
            Semantics(
              liveRegion: true,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: tokens.tomatoSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: tokens.error, width: 1.5),
                ),
                child: Row(
                  children: [
                    Icon(
                      Symbols.error_rounded,
                      weight: 600,
                      size: 18,
                      color: tokens.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        actionState.errorMessage!,
                        style: textTheme.bodySmall?.copyWith(
                          color: tokens.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: AppSpacing.s20),

          ArcadeButton(
            label: isJoin ? 'Join Room' : 'Create Room',
            height: 56,
            leadingIcon:
                isJoin ? Symbols.group_add_rounded : Symbols.play_arrow_rounded,
            loading: actionState.isLoading,
            onPressed: actionState.isLoading
                ? null
                : (isJoin
                    ? (_roomCodeInput.length == 6 ? _submitJoin : null)
                    : _submitCreate),
          ),
        ],
      ),
    );

    if (reduceMotion) return card;
    return card
        .animate()
        .fadeIn(duration: AppMotion.pageEnterDuration, curve: Curves.easeOut)
        .scale(
          begin: const Offset(
            AppMotion.pageEnterScaleFrom,
            AppMotion.pageEnterScaleFrom,
          ),
          end: const Offset(1, 1),
          duration: AppMotion.pageEnterDuration,
          curve: AppMotion.pageEnterCurve,
        );
  }

  Widget _buildWaitingRoomView(
    BuildContext context, {
    required String roomCode,
    required MultiplayerIdentity identity,
    required List<TopicModel> topics,
  }) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final roomAsync = ref.watch(roomStreamProvider(roomCode));

    return roomAsync.when(
      loading: () => const SkeletonBox(
        height: 400,
        borderRadius: AppRadii.panel,
      ),
      error: (_, _) => ArcadeEmptyState(
        icon: Symbols.cloud_off_rounded,
        isError: true,
        title: 'Connection error',
        subtitle: 'Could not connect to the room. Please return to the lobby.',
        actionLabel: 'Back to lobby',
        onAction: _handleBackToLobby,
      ),
      data: (room) {
        if (room == null) {
          return ArcadeEmptyState(
            icon: Symbols.meeting_room_rounded,
            title: 'Room closed',
            subtitle: 'This room is no longer available.',
            actionLabel: 'Back to lobby',
            onAction: _handleBackToLobby,
          );
        }

        final me = room.playerByUid(identity.uid);
        final host = room.hostPlayer;
        final guest = room.guestPlayer;
        final bool isMeReady = me?.isReady ?? false;
        final bool isHost = room.hostUid == identity.uid;
        final String resolvedTitle = _resolveTopicTitle(room.topicId, topics);

        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(AppRadii.panel),
            border: Border.all(color: tokens.outline, width: 2.0),
            boxShadow: tokens.hardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Room code ticket
              _RoomCodeTicket(
                code: room.roomCode,
                playerCount: room.players.length,
                isFull: room.isFull,
              ),

              const SizedBox(height: AppSpacing.s16),

              // Compact resolved match bar
              _MatchSummaryStrip(
                discipline: room.discipline,
                topicTitle: resolvedTitle,
                difficulty: room.difficulty,
              ),

              const SizedBox(height: AppSpacing.s20),

              // Two player slots (side-by-side on wider viewports, stacked on mobile)
              LayoutBuilder(
                builder: (context, slotConstraints) {
                  final bool sideBySide = slotConstraints.maxWidth >= 460;
                  final hostCard = _PlayerSlotCard(
                    roleLabel: 'Host',
                    player: host,
                    isCurrentUser: host?.uid == identity.uid,
                    avatarFill: tokens.sun,
                  );
                  final guestCard = _PlayerSlotCard(
                    roleLabel: 'Challenger',
                    player: guest,
                    isCurrentUser: guest?.uid == identity.uid,
                    avatarFill: tokens.sky,
                  );

                  if (sideBySide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: hostCard),
                        const SizedBox(width: 12),
                        Expanded(child: guestCard),
                      ],
                    );
                  }

                  return Column(
                    children: [
                      hostCard,
                      const SizedBox(height: 10),
                      guestCard,
                    ],
                  );
                },
              ),

              if (_countdownSeconds != null) ...[
                const SizedBox(height: AppSpacing.s16),
                Semantics(
                  liveRegion: true,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.lime,
                      borderRadius: BorderRadius.circular(AppRadii.input),
                      border: Border.all(color: tokens.outline, width: 2.0),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Symbols.rocket_launch_rounded,
                          weight: 600,
                          size: 18,
                          color: tokens.ink,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _countdownSeconds! > 0
                              ? 'Starting Warm-Up in $_countdownSeconds…'
                              : 'Launching Warm-Up…',
                          style: textTheme.labelMedium?.copyWith(
                            color: tokens.ink,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: AppSpacing.s20),

              // Ready toggle button
              if (!isMeReady)
                ArcadeButton(
                  label: "I'm Ready",
                  height: 54,
                  leadingIcon: Symbols.check_circle_rounded,
                  onPressed: me == null
                      ? null
                      : () => ref
                          .read(multiplayerControllerProvider.notifier)
                          .toggleReady(room),
                )
              else
                _ReadyCancelButton(
                  onPressed: me == null
                      ? null
                      : () => ref
                          .read(multiplayerControllerProvider.notifier)
                          .toggleReady(room),
                ),

              if (isHost && room.allPlayersReady) ...[
                const SizedBox(height: 10),
                ArcadeButton(
                  label: 'Start Warm-Up Now',
                  height: 48,
                  variant: ArcadeButtonVariant.secondary,
                  leadingIcon: Symbols.play_arrow_rounded,
                  onPressed: () => ref
                      .read(multiplayerControllerProvider.notifier)
                      .startWarmup(room.roomCode),
                ),
              ],

              const SizedBox(height: 8),

              Center(
                child: TextButton.icon(
                  onPressed: () async {
                    _cancelCountdown();
                    await ref
                        .read(multiplayerControllerProvider.notifier)
                        .leaveRoom();
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: tokens.error,
                    minimumSize: const Size(48, 44),
                  ),
                  icon: Icon(
                    Symbols.logout_rounded,
                    weight: 600,
                    size: 18,
                    color: tokens.error,
                  ),
                  label: Text(
                    isHost ? 'Close Room' : 'Leave Room',
                    style: textTheme.labelMedium?.copyWith(
                      color: tokens.error,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RoomTopBar extends StatelessWidget {
  final double maxWidth;
  final double horizontalPadding;
  final bool isDesktop;
  final bool isMobile;
  final bool enabled;
  final VoidCallback onBackTap;

  const _RoomTopBar({
    required this.maxWidth,
    required this.horizontalPadding,
    required this.isDesktop,
    required this.isMobile,
    required this.enabled,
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
                  enabled: enabled,
                  label: 'Back to lobby',
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: enabled ? onBackTap : null,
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

/// Compact, human-readable match strip: Stage title + Subject + StarRating & Tier.
class _MatchSummaryStrip extends StatelessWidget {
  final String discipline;
  final String topicTitle;
  final String difficulty;

  const _MatchSummaryStrip({
    required this.discipline,
    required this.topicTitle,
    required this.difficulty,
  });

  int _starsFor(String diff) {
    return switch (diff.toLowerCase()) {
      'easy' => 1,
      'hard' => 3,
      _ => 2,
    };
  }

  String _formatDifficulty(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower.isEmpty) return 'Medium';
    return '${lower[0].toUpperCase()}${lower.substring(1)}';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: tokens.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadii.input),
        border: Border.all(color: tokens.line, width: 1.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  topicTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelLarge?.copyWith(
                    color: tokens.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (discipline.trim().isNotEmpty)
                  Text(
                    discipline.trim(),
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(AppRadii.pill),
              border: Border.all(color: tokens.line, width: 1.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                StarRating(
                  filledStars: _starsFor(difficulty),
                  fillColor: tokens.difficultyColor(difficulty),
                  size: 14,
                ),
                const SizedBox(width: 6),
                Text(
                  _formatDifficulty(difficulty),
                  style: textTheme.bodySmall?.copyWith(
                    color: tokens.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shareable room code display with 1.5s inline copy checkmark feedback.
class _RoomCodeTicket extends StatefulWidget {
  final String code;
  final int playerCount;
  final bool isFull;

  const _RoomCodeTicket({
    required this.code,
    required this.playerCount,
    required this.isFull,
  });

  @override
  State<_RoomCodeTicket> createState() => _RoomCodeTicketState();
}

class _RoomCodeTicketState extends State<_RoomCodeTicket> {
  bool _copied = false;
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  Future<void> _copyCode() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    HapticFeedback.selectionClick();
    if (!mounted) return;
    setState(() => _copied = true);
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  String _formattedCode(String raw) {
    if (raw.length == 6) {
      return '${raw.substring(0, 3)} ${raw.substring(3)}';
    }
    return raw;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
      decoration: BoxDecoration(
        color: tokens.sunSoft,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: tokens.outline, width: 2.0),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'ROOM CODE',
                      style: textTheme.labelSmall?.copyWith(
                        color: tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: widget.isFull ? tokens.lime : tokens.surface,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        border: Border.all(color: tokens.outline, width: 1.5),
                      ),
                      child: Text(
                        '${widget.playerCount}/2',
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 11,
                          color: tokens.ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                SelectableText(
                  _formattedCode(widget.code),
                  style: textTheme.displaySmall?.copyWith(
                    fontSize: 34,
                    letterSpacing: 3,
                    color: tokens.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Tooltip(
            message: _copied ? 'Copied' : 'Copy room code',
            child: Semantics(
              button: true,
              label: _copied ? 'Room code copied' : 'Copy room code',
              child: InkWell(
                onTap: _copyCode,
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: AnimatedContainer(
                      duration: AppMotion.reduceMotion(context)
                          ? AppMotion.reducedMotionFade
                          : const Duration(milliseconds: 160),
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: _copied ? tokens.lime : tokens.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: tokens.outline, width: 2.0),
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
                                color: tokens.ink,
                              )
                            : Icon(
                                Symbols.content_copy_rounded,
                                key: const ValueKey<String>('copy'),
                                weight: 600,
                                size: 18,
                                color: tokens.ink,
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
    );
  }
}

/// Tactile 6-box numeric room code input with auto-advance, paste & shake.
class _SixDigitCodeInput extends StatefulWidget {
  final String code;
  final bool hasError;
  final int shakeToken;
  final ValueChanged<String> onChanged;
  final VoidCallback? onCompleted;

  const _SixDigitCodeInput({
    required this.code,
    required this.onChanged,
    this.hasError = false,
    this.shakeToken = 0,
    this.onCompleted,
  });

  @override
  State<_SixDigitCodeInput> createState() => _SixDigitCodeInputState();
}

class _SixDigitCodeInputState extends State<_SixDigitCodeInput>
    with SingleTickerProviderStateMixin {
  late final List<TextEditingController> _controllers;
  late final List<FocusNode> _nodes;
  late final AnimationController _shakeCtrl;

  @override
  void initState() {
    super.initState();
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: AppMotion.errorShakeDuration,
    );
    _controllers = List<TextEditingController>.generate(6, (i) {
      final ch = i < widget.code.length ? widget.code[i] : '';
      return TextEditingController(text: ch);
    });
    _nodes = List<FocusNode>.generate(6, (_) => FocusNode());

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.code.isEmpty) {
        _nodes.first.requestFocus();
      }
    });
  }

  @override
  void didUpdateWidget(covariant _SixDigitCodeInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shakeToken != oldWidget.shakeToken &&
        !AppMotion.reduceMotion(context)) {
      _shakeCtrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _shakeCtrl.dispose();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  String _currentCode() => _controllers.map((c) => c.text).join();

  void _applyInput(int index, String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      _controllers[index].clear();
      widget.onChanged(_currentCode());
      return;
    }

    if (digits.length > 1) {
      final int start = digits.length >= 6 ? 0 : index;
      for (int o = 0; o < digits.length && start + o < 6; o++) {
        _controllers[start + o].text = digits[o];
      }
      final nextIdx = (start + digits.length).clamp(0, 5);
      _nodes[nextIdx].requestFocus();
      final full = _currentCode();
      widget.onChanged(full);
      if (full.length == 6) widget.onCompleted?.call();
      return;
    }

    _controllers[index].text = digits;
    _controllers[index].selection = const TextSelection.collapsed(offset: 1);
    if (index < 5) _nodes[index + 1].requestFocus();
    final full = _currentCode();
    widget.onChanged(full);
    if (full.length == 6) widget.onCompleted?.call();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return AnimatedBuilder(
      animation: _shakeCtrl,
      builder: (_, child) {
        final double t = _shakeCtrl.value;
        final double dx = (t <= 0 || t >= 1)
            ? 0.0
            : math.sin(t * math.pi * 2 * AppMotion.errorShakeOscillations) *
                7.0 *
                (1.0 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: Row(
        children: List<Widget>.generate(6, (index) {
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: index < 5 ? 8 : 0),
              child: Focus(
                onKeyEvent: (_, event) {
                  if (event is KeyDownEvent &&
                      event.logicalKey == LogicalKeyboardKey.backspace &&
                      _controllers[index].text.isEmpty &&
                      index > 0) {
                    _controllers[index - 1].clear();
                    _nodes[index - 1].requestFocus();
                    widget.onChanged(_currentCode());
                    return KeyEventResult.handled;
                  }
                  return KeyEventResult.ignored;
                },
                child: SizedBox(
                  height: 56,
                  child: TextField(
                    controller: _controllers[index],
                    focusNode: _nodes[index],
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    textInputAction: index == 5
                        ? TextInputAction.done
                        : TextInputAction.next,
                    style: textTheme.headlineMedium?.copyWith(
                      fontSize: 22,
                      color: tokens.text,
                      fontWeight: FontWeight.w800,
                    ),
                    onChanged: (v) => _applyInput(index, v),
                    onSubmitted: (_) {
                      if (_currentCode().length == 6) {
                        widget.onCompleted?.call();
                      }
                    },
                    decoration: InputDecoration(
                      counterText: '',
                      filled: true,
                      fillColor: tokens.surface,
                      contentPadding: EdgeInsets.zero,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: widget.hasError ? tokens.error : tokens.line,
                          width: 2.0,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: widget.hasError ? tokens.error : tokens.line,
                          width: 2.0,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color:
                              widget.hasError ? tokens.error : tokens.outline,
                          width: 2.0,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _PlayerSlotCard extends StatelessWidget {
  final String roleLabel;
  final MultiplayerPlayer? player;
  final bool isCurrentUser;
  final Color avatarFill;

  const _PlayerSlotCard({
    required this.roleLabel,
    required this.player,
    required this.isCurrentUser,
    required this.avatarFill,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool occupied = player != null;
    final bool isReady = player?.isReady ?? false;
    final bool isConnected = player?.connected ?? false;

    final String name = occupied ? player!.displayName.trim() : '';
    final String initial =
        name.isNotEmpty ? name.substring(0, 1).toUpperCase() : '?';

    return AnimatedContainer(
      duration: AppMotion.reduceMotion(context)
          ? AppMotion.reducedMotionFade
          : const Duration(milliseconds: 180),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isReady
            ? tokens.limeSoft
            : (occupied ? tokens.surface : tokens.surfaceAlt),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(
          color: isReady ? tokens.outline : tokens.line,
          width: 2.0,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: occupied ? avatarFill : tokens.surface,
              shape: BoxShape.circle,
              border: Border.all(
                color: occupied ? tokens.outline : tokens.line,
                width: 2.0,
              ),
            ),
            alignment: Alignment.center,
            child: occupied
                ? Text(
                    initial,
                    style: textTheme.labelLarge?.copyWith(
                      color: tokens.ink,
                      fontWeight: FontWeight.w800,
                    ),
                  )
                : Icon(
                    Symbols.hourglass_empty_rounded,
                    weight: 500,
                    size: 18,
                    color: tokens.textMuted,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  occupied
                      ? '$name${isCurrentUser ? ' (You)' : ''}'
                      : 'Waiting for opponent…',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium?.copyWith(
                    color: occupied ? tokens.text : tokens.textMuted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  occupied
                      ? '$roleLabel · ${isConnected ? 'Online' : 'Reconnecting…'}'
                      : '$roleLabel slot',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    color: occupied && !isConnected
                        ? tokens.warning
                        : tokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (occupied) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: isReady ? tokens.lime : tokens.surfaceAlt,
                borderRadius: BorderRadius.circular(AppRadii.pill),
                border: Border.all(
                  color: isReady ? tokens.outline : tokens.line,
                  width: 1.5,
                ),
              ),
              child: Text(
                isReady ? 'Ready' : 'Waiting',
                style: textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  color: isReady ? tokens.ink : tokens.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Calm lime-filled toggle button shown once the current player is Ready.
class _ReadyCancelButton extends StatelessWidget {
  final VoidCallback? onPressed;

  const _ReadyCancelButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: 'Ready. Tap to cancel',
      child: Material(
        color: tokens.lime,
        borderRadius: BorderRadius.circular(AppRadii.button),
        child: InkWell(
          onTap: onPressed == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onPressed!();
                },
          borderRadius: BorderRadius.circular(AppRadii.button),
          child: Container(
            height: 54,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.button),
              border: Border.all(color: tokens.outline, width: 2.0),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Symbols.check_circle_rounded,
                  weight: 700,
                  size: 20,
                  color: tokens.ink,
                ),
                const SizedBox(width: 8),
                Text(
                  'Ready · Tap to cancel',
                  style: textTheme.labelLarge?.copyWith(
                    color: tokens.ink,
                    fontWeight: FontWeight.w700,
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