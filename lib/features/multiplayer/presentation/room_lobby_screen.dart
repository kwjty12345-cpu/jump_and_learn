import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/game_session_provider.dart';
import '../../../core/router/app_router.dart';
import '../domain/multiplayer_models.dart';
import '../providers/multiplayer_providers.dart';

class _ArenaColors {
  static const background = Color(0xFF0B0D12);
  static const surface = Color(0xFF141824);
  static const surfaceElevated = Color(0xFF1B2132);
  static const border = Color(0xFF283149);
  static const neonPink = Color(0xFFF43F8E);
  static const electricCyan = Color(0xFF26C6DA);
  static const emerald = Color(0xFF4ADE80);
  static const amber = Color(0xFFFBBF24);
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
          backgroundColor: _ArenaColors.surfaceElevated,
          content: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: _ArenaColors.emerald,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'Room code $code copied to clipboard',
                style: const TextStyle(color: Colors.white),
              ),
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
                  backgroundColor: _ArenaColors.surfaceElevated,
                  content: Text(
                    'The room was closed by the host.',
                    style: TextStyle(color: Colors.white),
                  ),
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
      backgroundColor: _ArenaColors.background,
      appBar: AppBar(
        backgroundColor: _ArenaColors.surface,
        foregroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: _ArenaColors.border,
          ),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.sports_esports_rounded,
              size: 20,
              color: _ArenaColors.neonPink,
            ),
            const SizedBox(width: 8),
            Text(
              activeCode == null ? 'Multiplayer Arena' : 'Room #$activeCode',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: Colors.white,
              ),
            ),
          ],
        ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _MatchConfigBanner(
          discipline: session.discipline,
          topicId: session.topicId,
          difficulty: session.difficulty,
        ),
        const SizedBox(height: 18),
        if (identity.isGuestFallback) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _ArenaColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _ArenaColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.badge_outlined,
                  color: _ArenaColors.electricCyan,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _nameController,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Player Display Name',
                      labelStyle: const TextStyle(color: Colors.white60),
                      isDense: true,
                      filled: true,
                      fillColor: _ArenaColors.background,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: _ArenaColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: _ArenaColors.electricCyan,
                          width: 1.5,
                        ),
                      ),
                    ),
                    onChanged: (value) => ref
                        .read(multiplayerIdentityProvider.notifier)
                        .setDisplayName(value),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (actionState.errorMessage != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF3B151E),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFFB7185).withValues(alpha: 0.5),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Color(0xFFFB7185),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    actionState.errorMessage!,
                    style: const TextStyle(
                      color: Color(0xFFFFCCD5),
                      fontWeight: FontWeight.w600,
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
                _ArenaColors.neonPink.withValues(alpha: 0.16),
                _ArenaColors.surface,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _ArenaColors.neonPink.withValues(alpha: 0.45),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: _ArenaColors.neonPink.withValues(alpha: 0.08),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: _ArenaColors.neonPink.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.add_circle_outline_rounded,
                      color: _ArenaColors.neonPink,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Host a New Race',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Generate a 6-digit room code and invite a classmate to race head-to-head on this topic.',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13.5,
                  height: 1.4,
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
                  backgroundColor: _ArenaColors.neonPink,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor:
                      _ArenaColors.neonPink.withValues(alpha: 0.4),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: actionState.isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.meeting_room_outlined),
                label: const Text(
                  'Create 6-Digit Room',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            const Expanded(child: Divider(color: _ArenaColors.border)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'OR JOIN EXISTING',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 11.5,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const Expanded(child: Divider(color: _ArenaColors.border)),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: _ArenaColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _ArenaColors.electricCyan.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: _ArenaColors.electricCyan.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.login_rounded,
                      color: _ArenaColors.electricCyan,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Join by Room Code',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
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
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  letterSpacing: 10,
                  fontWeight: FontWeight.w900,
                ),
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  hintText: '000000',
                  hintStyle: TextStyle(
                    color: Colors.white.withValues(alpha: 0.2),
                    letterSpacing: 10,
                  ),
                  counterText: '',
                  filled: true,
                  fillColor: _ArenaColors.background,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: _ArenaColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: _ArenaColors.electricCyan,
                      width: 1.8,
                    ),
                  ),
                ),
                onSubmitted: (_) => _submitJoin(),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: actionState.isLoading ? null : _submitJoin,
                icon: const Icon(Icons.group_add_outlined),
                label: const Text(
                  'Join Room',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _ArenaColors.electricCyan,
                  side: BorderSide(
                    color: _ArenaColors.electricCyan.withValues(alpha: 0.65),
                    width: 1.4,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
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

    return roomAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 64),
        child: Center(
          child: CircularProgressIndicator(color: _ArenaColors.neonPink),
        ),
      ),
      error: (error, _) => Column(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 48,
            color: Color(0xFFFB7185),
          ),
          const SizedBox(height: 12),
          Text(
            'Connection error: $error',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: _handleBackToLobby,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: _ArenaColors.border),
            ),
            child: const Text('Return to Lobby'),
          ),
        ],
      ),
      data: (room) {
        if (room == null) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(
              child: Text(
                'Room closed.',
                style: TextStyle(color: Colors.white70),
              ),
            ),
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
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    _ArenaColors.neonPink.withValues(alpha: 0.16),
                    _ArenaColors.surface,
                    _ArenaColors.electricCyan.withValues(alpha: 0.12),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: _ArenaColors.neonPink.withValues(alpha: 0.45),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _ArenaColors.neonPink.withValues(alpha: 0.12),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.vpn_key_rounded,
                        size: 15,
                        color: _ArenaColors.neonPink,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'INVITE ROOM CODE',
                        style: TextStyle(
                          letterSpacing: 1.6,
                          color: Color(0xFFFF7EB6),
                          fontSize: 11.5,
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
                              height: 54,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _ArenaColors.background,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: i < 3
                                      ? _ArenaColors.neonPink
                                          .withValues(alpha: 0.55)
                                      : _ArenaColors.electricCyan
                                          .withValues(alpha: 0.55),
                                  width: 1.5,
                                ),
                              ),
                              child: Text(
                                digits[i],
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () => _copyRoomCode(room.roomCode),
                    style: FilledButton.styleFrom(
                      backgroundColor: _copiedRecently
                          ? const Color(0xFF16A34A)
                          : _ArenaColors.surfaceElevated,
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: _copiedRecently
                            ? _ArenaColors.emerald
                            : _ArenaColors.border,
                      ),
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
                        color: _copiedRecently
                            ? Colors.white
                            : _ArenaColors.electricCyan,
                      ),
                    ),
                    label: Text(
                      _copiedRecently ? 'Copied!' : 'Copy Invite Code',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: (room.isFull
                              ? _ArenaColors.emerald
                              : _ArenaColors.electricCyan)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      room.isFull
                          ? '2/2 players joined \u2014 toggle Ready to launch Warm-Up'
                          : 'Waiting for opponent to join (1/2)...',
                      style: TextStyle(
                        fontSize: 12,
                        color: room.isFull
                            ? _ArenaColors.emerald
                            : _ArenaColors.electricCyan,
                        fontWeight: FontWeight.w700,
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
              accentColor: _ArenaColors.neonPink,
              isHostSlot: true,
            ),
            const SizedBox(height: 12),
            _PlayerSlotCard(
              label: 'Challenger',
              player: guest,
              isCurrentUser: guest?.uid == identity.uid,
              accentColor: _ArenaColors.electricCyan,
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
                backgroundColor: isMeReady
                    ? const Color(0xFF16A34A)
                    : _ArenaColors.neonPink,
                foregroundColor: Colors.white,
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
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
            if (isHost && room.allPlayersReady) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => ref
                    .read(multiplayerControllerProvider.notifier)
                    .startWarmup(room.roomCode),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text(
                  'Start Warm-Up Now',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _ArenaColors.emerald,
                  side: BorderSide(
                    color: _ArenaColors.emerald.withValues(alpha: 0.6),
                  ),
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
              style: TextButton.styleFrom(
                foregroundColor: Colors.white60,
              ),
              icon: const Icon(Icons.exit_to_app_rounded, size: 18),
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
    final progress = ((3 - secondsRemaining) / 3).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _ArenaColors.emerald.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _ArenaColors.emerald.withValues(alpha: 0.55),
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
                decoration: const BoxDecoration(
                  color: Color(0xFF16A34A),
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
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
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
                      style: const TextStyle(
                        color: _ArenaColors.emerald,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      secondsRemaining > 0
                          ? 'Entering Warm-Up arena in $secondsRemaining second${secondsRemaining == 1 ? '' : 's'}...'
                          : 'Syncing timers now',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.rocket_launch_rounded,
                color: _ArenaColors.emerald,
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
                  backgroundColor: Colors.white.withValues(alpha: 0.12),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    _ArenaColors.emerald,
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
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        _ConfigPill(
          icon: Icons.school_outlined,
          label: discipline,
          color: _ArenaColors.neonPink,
        ),
        _ConfigPill(
          icon: Icons.topic_outlined,
          label: topicId,
          color: _ArenaColors.electricCyan,
        ),
        _ConfigPill(
          icon: Icons.speed_rounded,
          label: difficulty.toUpperCase(),
          color: _ArenaColors.amber,
        ),
      ],
    );
  }
}

class _ConfigPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _ConfigPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: _ArenaColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayerSlotCard extends StatelessWidget {
  final String label;
  final MultiplayerPlayer? player;
  final bool isCurrentUser;
  final Color accentColor;
  final bool isHostSlot;

  const _PlayerSlotCard({
    required this.label,
    required this.player,
    required this.isCurrentUser,
    required this.accentColor,
    required this.isHostSlot,
  });

  @override
  Widget build(BuildContext context) {
    final occupied = player != null;
    final isReady = player?.isReady ?? false;
    final isConnected = player?.connected ?? false;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: occupied
            ? (isReady
                ? _ArenaColors.emerald.withValues(alpha: 0.09)
                : _ArenaColors.surface)
            : _ArenaColors.surface.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isReady
              ? _ArenaColors.emerald.withValues(alpha: 0.7)
              : (occupied
                  ? accentColor.withValues(alpha: 0.45)
                  : _ArenaColors.border),
          width: isReady ? 1.6 : 1.1,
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
                    ? accentColor.withValues(alpha: 0.18)
                    : _ArenaColors.surfaceElevated,
                child: Icon(
                  occupied
                      ? (isHostSlot
                          ? Icons.workspace_premium_rounded
                          : Icons.bolt_rounded)
                      : Icons.hourglass_empty_rounded,
                  color: occupied ? accentColor : Colors.white38,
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
                          ? _ArenaColors.emerald
                          : _ArenaColors.amber,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _ArenaColors.surface,
                        width: 2,
                      ),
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
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: occupied ? Colors.white : Colors.white54,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  occupied
                      ? '$label \u00B7 ${isConnected ? 'Online' : 'Reconnecting...'}'
                      : '$label slot open',
                  style: TextStyle(
                    fontSize: 12,
                    color: occupied && !isConnected
                        ? _ArenaColors.amber
                        : Colors.white60,
                    fontWeight:
                        occupied && !isConnected ? FontWeight.w700 : null,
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
                    ? const Color(0xFF16A34A)
                    : _ArenaColors.surfaceElevated,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isReady ? _ArenaColors.emerald : _ArenaColors.border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isReady ? Icons.check_rounded : Icons.schedule_rounded,
                    size: 14,
                    color: isReady ? Colors.white : Colors.white60,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isReady ? 'READY' : 'WAITING',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: isReady ? Colors.white : Colors.white70,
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
