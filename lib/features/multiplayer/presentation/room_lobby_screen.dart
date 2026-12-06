import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/game_session_provider.dart';
import '../../../core/router/app_router.dart';
import '../domain/multiplayer_models.dart';
import '../providers/multiplayer_providers.dart';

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
  final _codeController = TextEditingController();
  final _nameController = TextEditingController();
  Timer? _countdownTimer;
  Timer? _copyFeedbackTimer;
  int? _countdownSeconds;
  bool _hasNavigatedToWarmup = false;
  bool _copiedRecently = false;

  @override
  void initState() {
    super.initState();
    final identity = ref.read(multiplayerIdentityProvider);
    _nameController.text = identity.displayName;
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _copyFeedbackTimer?.cancel();
    _codeController.dispose();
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

  Future<void> _copyRoomCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    await HapticFeedback.lightImpact();
    if (!mounted) return;

    _copyFeedbackTimer?.cancel();
    setState(() => _copiedRecently = true);
    _copyFeedbackTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _copiedRecently = false);
      }
    });

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Text('Room code $code copied to clipboard'),
            ],
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(gameSessionProvider);
    final identity = ref.watch(multiplayerIdentityProvider);
    final actionState = ref.watch(multiplayerControllerProvider);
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
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('The room was closed by the host.'),
                  behavior: SnackBarBehavior.floating,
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

    return Scaffold(
      appBar: AppBar(
        title: Text(activeCode == null ? 'Multiplayer Room' : 'Room #$activeCode'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Back to Lobby',
          onPressed: actionState.isLoading ? null : _handleBackToLobby,
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: activeCode == null
                  ? _buildEntryView(context, session, identity, actionState)
                  : _buildWaitingRoomView(context, activeCode, identity),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEntryView(
    BuildContext context,
    GameSession session,
    MultiplayerIdentity identity,
    MultiplayerActionState actionState,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _MatchConfigBanner(
          discipline: session.discipline,
          topicId: session.topicId,
          difficulty: session.difficulty,
        ),
        const SizedBox(height: 16),
        if (identity.isGuestFallback) ...[
          Card(
            elevation: 0,
            color: colorScheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(Icons.badge_outlined, color: colorScheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Player Display Name',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (value) => ref
                          .read(multiplayerIdentityProvider.notifier)
                          .setDisplayName(value),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (actionState.errorMessage != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.error_outline, color: colorScheme.onErrorContainer),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    actionState.errorMessage!,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                colorScheme.primaryContainer.withValues(alpha: 0.5),
                colorScheme.secondaryContainer.withValues(alpha: 0.35),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: colorScheme.primary.withValues(alpha: 0.3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.add_circle_outline_rounded,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Host a New Race',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Generate a 6-digit room code and invite a classmate to race head-to-head on this topic.',
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: actionState.isLoading
                    ? null
                    : () async {
                        _hasNavigatedToWarmup = false;
                        await ref
                            .read(multiplayerControllerProvider.notifier)
                            .createRoom();
                      },
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: actionState.isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.meeting_room_outlined),
                label: const Text('Create 6-Digit Room'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'OR JOIN EXISTING',
                style: textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  letterSpacing: 1.0,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: 18),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.login_rounded, color: colorScheme.primary),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Join by Room Code',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _codeController,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  textAlign: TextAlign.center,
                  style: textTheme.headlineSmall?.copyWith(
                    letterSpacing: 10,
                    fontWeight: FontWeight.w800,
                  ),
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    hintText: '000000',
                    counterText: '',
                    filled: true,
                    fillColor: colorScheme.surfaceContainerLowest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onSubmitted: (_) => _submitJoin(),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: actionState.isLoading ? null : _submitJoin,
                  icon: const Icon(Icons.group_add_outlined),
                  label: const Text('Join Room'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _submitJoin() async {
    _hasNavigatedToWarmup = false;
    await ref
        .read(multiplayerControllerProvider.notifier)
        .joinRoom(_codeController.text);
  }

  Widget _buildWaitingRoomView(
    BuildContext context,
    String roomCode,
    MultiplayerIdentity identity,
  ) {
    final roomAsync = ref.watch(roomStreamProvider(roomCode));
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return roomAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 64),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Column(
        children: [
          Icon(Icons.cloud_off, size: 48, color: colorScheme.error),
          const SizedBox(height: 12),
          Text('Connection error: $error', textAlign: TextAlign.center),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: _handleBackToLobby,
            child: const Text('Return to Lobby'),
          ),
        ],
      ),
      data: (room) {
        if (room == null) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: Text('Room closed.')),
          );
        }

        final me = room.playerByUid(identity.uid);
        final host = room.hostPlayer;
        final guest = room.guestPlayer;
        final isMeReady = me?.isReady ?? false;
        final isHost = room.hostUid == identity.uid;
        final digits = room.roomCode.padRight(6, ' ').split('');

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _MatchConfigBanner(
              discipline: room.discipline,
              topicId: room.topicId,
              difficulty: room.difficulty,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    colorScheme.primaryContainer.withValues(alpha: 0.65),
                    colorScheme.secondaryContainer.withValues(alpha: 0.45),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: colorScheme.primary.withValues(alpha: 0.35),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: colorScheme.primary.withValues(alpha: 0.1),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.vpn_key_rounded,
                        size: 16,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'INVITE ROOM CODE',
                        style: textTheme.labelMedium?.copyWith(
                          letterSpacing: 1.5,
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  InkWell(
                    onTap: () => _copyRoomCode(room.roomCode),
                    borderRadius: BorderRadius.circular(14),
                    child: Semantics(
                      label: 'Room code ${room.roomCode}',
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (int i = 0; i < digits.length; i++) ...[
                            if (i == 3) const SizedBox(width: 10),
                            Container(
                              width: 42,
                              height: 52,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: colorScheme.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: colorScheme.primary.withValues(alpha: 0.35),
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.05),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Text(
                                digits[i],
                                style: textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.tonalIcon(
                    onPressed: () => _copyRoomCode(room.roomCode),
                    style: FilledButton.styleFrom(
                      backgroundColor: _copiedRecently
                          ? Colors.green.shade600
                          : colorScheme.surface.withValues(alpha: 0.9),
                      foregroundColor: _copiedRecently
                          ? Colors.white
                          : colorScheme.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: Icon(
                        _copiedRecently
                            ? Icons.check_circle_rounded
                            : Icons.copy_rounded,
                        key: ValueKey(_copiedRecently),
                        size: 18,
                      ),
                    ),
                    label: Text(
                      _copiedRecently ? 'Copied!' : 'Copy Invite Code',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: (room.isFull ? Colors.green : colorScheme.primary)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      room.isFull
                          ? '2/2 players joined \u2014 toggle Ready to launch Warm-Up'
                          : 'Waiting for opponent to join (1/2)...',
                      style: textTheme.bodySmall?.copyWith(
                        color: room.isFull
                            ? Colors.green.shade800
                            : colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _PlayerSlotCard(
              label: 'Host',
              player: host,
              isCurrentUser: host?.uid == identity.uid,
              isHostSlot: true,
            ),
            const SizedBox(height: 12),
            _PlayerSlotCard(
              label: 'Challenger',
              player: guest,
              isCurrentUser: guest?.uid == identity.uid,
              isHostSlot: false,
            ),
            const SizedBox(height: 20),
            AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              child: _countdownSeconds != null
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _ReadyCountdownBanner(
                        secondsRemaining: _countdownSeconds!,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            FilledButton.icon(
              onPressed: me == null
                  ? null
                  : () => ref
                      .read(multiplayerControllerProvider.notifier)
                      .toggleReady(room),
              style: FilledButton.styleFrom(
                backgroundColor:
                    isMeReady ? Colors.green.shade600 : colorScheme.primary,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: Icon(
                isMeReady
                    ? Icons.check_circle_rounded
                    : Icons.pan_tool_alt_outlined,
              ),
              label: Text(
                isMeReady ? 'Ready! (Tap to Cancel)' : 'I am Ready',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            if (isHost && room.allPlayersReady) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => ref
                    .read(multiplayerControllerProvider.notifier)
                    .startWarmup(room.roomCode),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Start Warm-Up Now'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: () async {
                _cancelCountdown();
                await ref
                    .read(multiplayerControllerProvider.notifier)
                    .leaveRoom();
              },
              icon: const Icon(Icons.exit_to_app_rounded),
              label: Text(isHost ? 'Close Room' : 'Leave Room'),
            ),
          ],
        );
      },
    );
  }
}

class _ReadyCountdownBanner extends StatelessWidget {
  final int secondsRemaining;

  const _ReadyCountdownBanner({required this.secondsRemaining});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final progress = ((3 - secondsRemaining) / 3).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.green.shade600.withValues(alpha: 0.16),
            Colors.teal.shade500.withValues(alpha: 0.12),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.green.shade500.withValues(alpha: 0.55),
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.green.shade600,
                  shape: BoxShape.circle,
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: CurvedAnimation(
                      parent: animation,
                      curve: Curves.elasticOut,
                    ),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: Text(
                    secondsRemaining > 0 ? '$secondsRemaining' : 'GO',
                    key: ValueKey(secondsRemaining),
                    style: textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      secondsRemaining > 0
                          ? 'Both players ready!'
                          : 'Launching Warm-Up...',
                      style: textTheme.titleSmall?.copyWith(
                        color: Colors.green.shade900,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      secondsRemaining > 0
                          ? 'Entering Warm-Up arena in $secondsRemaining second${secondsRemaining == 1 ? '' : 's'}...'
                          : 'Syncing timers now',
                      style: textTheme.bodySmall?.copyWith(
                        color: Colors.green.shade800,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.rocket_launch_rounded,
                color: Colors.green.shade700,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: progress),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOut,
              builder: (context, value, _) {
                return LinearProgressIndicator(
                  value: value,
                  minHeight: 6,
                  backgroundColor: Colors.green.withValues(alpha: 0.18),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    Colors.green.shade600,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchConfigBanner extends StatelessWidget {
  final String discipline;
  final String topicId;
  final String difficulty;

  const _MatchConfigBanner({
    required this.discipline,
    required this.topicId,
    required this.difficulty,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        Chip(
          avatar:
              Icon(Icons.school_outlined, size: 18, color: colorScheme.primary),
          label: Text(discipline),
        ),
        Chip(
          avatar:
              Icon(Icons.topic_outlined, size: 18, color: colorScheme.primary),
          label: Text(topicId),
        ),
        Chip(
          avatar:
              Icon(Icons.speed_rounded, size: 18, color: colorScheme.primary),
          label: Text(difficulty.toUpperCase()),
        ),
      ],
    );
  }
}

class _PlayerSlotCard extends StatelessWidget {
  final String label;
  final MultiplayerPlayer? player;
  final bool isCurrentUser;
  final bool isHostSlot;

  const _PlayerSlotCard({
    required this.label,
    required this.player,
    required this.isCurrentUser,
    required this.isHostSlot,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final occupied = player != null;
    final isReady = player?.isReady ?? false;
    final isConnected = player?.connected ?? false;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: occupied
            ? (isReady
                ? Colors.green.withValues(alpha: 0.08)
                : colorScheme.surface)
            : colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isReady
              ? Colors.green.shade400
              : (occupied
                  ? colorScheme.outlineVariant
                  : colorScheme.outlineVariant.withValues(alpha: 0.5)),
          width: isReady ? 1.6 : 1,
        ),
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
                radius: 23,
                backgroundColor: occupied
                    ? (isReady
                        ? Colors.green.withValues(alpha: 0.16)
                        : colorScheme.primaryContainer)
                    : colorScheme.surfaceContainerHigh,
                child: Icon(
                  occupied
                      ? (isHostSlot
                          ? Icons.workspace_premium_rounded
                          : Icons.bolt_rounded)
                      : Icons.hourglass_empty_rounded,
                  color: occupied
                      ? (isReady ? Colors.green.shade700 : colorScheme.primary)
                      : colorScheme.outline,
                ),
              ),
              if (occupied)
                Positioned(
                  right: -1,
                  bottom: -1,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: isConnected
                          ? Colors.green.shade500
                          : Colors.orange.shade600,
                      shape: BoxShape.circle,
                      border: Border.all(color: colorScheme.surface, width: 2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  occupied
                      ? '${player!.displayName}${isCurrentUser ? ' (You)' : ''}'
                      : 'Waiting for opponent...',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: occupied
                        ? colorScheme.onSurface
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  occupied
                      ? '$label \u00B7 ${isConnected ? 'Online' : 'Reconnecting...'}'
                      : '$label slot open',
                  style: textTheme.bodySmall?.copyWith(
                    color: occupied && !isConnected
                        ? Colors.orange.shade800
                        : colorScheme.onSurfaceVariant,
                    fontWeight:
                        occupied && !isConnected ? FontWeight.w600 : null,
                  ),
                ),
              ],
            ),
          ),
          if (occupied)
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isReady
                    ? Colors.green.shade600
                    : colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isReady
                        ? Icons.check_rounded
                        : Icons.schedule_rounded,
                    size: 14,
                    color: isReady ? Colors.white : colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isReady ? 'READY' : 'WAITING',
                    style: textTheme.labelSmall?.copyWith(
                      color:
                          isReady ? Colors.white : colorScheme.onSurfaceVariant,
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
}
