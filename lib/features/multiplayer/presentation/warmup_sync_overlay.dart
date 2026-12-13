import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/router/app_router.dart';
import '../domain/multiplayer_models.dart';
import '../providers/multiplayer_providers.dart';

class WarmupSyncOverlay extends ConsumerStatefulWidget {
  final String roomCode;
  final int myWarmupTimeMs;
  final VoidCallback? onStartGameplay;

  const WarmupSyncOverlay({
    super.key,
    required this.roomCode,
    required this.myWarmupTimeMs,
    this.onStartGameplay,
  });

  @override
  ConsumerState<WarmupSyncOverlay> createState() => _WarmupSyncOverlayState();
}

class _WarmupSyncOverlayState extends ConsumerState<WarmupSyncOverlay> {
  bool _hasTransitioned = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(multiplayerControllerProvider.notifier).markWarmupDone(
            roomCode: widget.roomCode,
            warmupTimeMs: widget.myWarmupTimeMs,
          );
    });
  }

  void _enterGameplay() {
    if (_hasTransitioned || !mounted) return;
    _hasTransitioned = true;
    if (widget.onStartGameplay != null) {
      widget.onStartGameplay!();
    } else {
      context.go(AppRoutes.play);
    }
  }

  @override
  Widget build(BuildContext context) {
    final identity = ref.watch(multiplayerIdentityProvider);
    final roomAsync = ref.watch(roomStreamProvider(widget.roomCode));

    ref.listen<AsyncValue<MultiplayerRoom?>>(
      roomStreamProvider(widget.roomCode),
      (_, next) {
        next.whenData((room) {
          if (room != null && room.status == RoomStatus.playing) {
            _enterGameplay();
          }
        });
      },
    );

    final room = switch (roomAsync) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final opponent = room?.opponentOf(identity.uid);
    final opponentReady = opponent?.warmupDone ?? false;
    final opponentConnected = opponent?.connected ?? true;
    final lockedSeconds = (widget.myWarmupTimeMs / 1000).toStringAsFixed(1);

    const surfaceColor = Color(0xFF141824);
    const neonPink = Color(0xFFF43F8E);
    const electricCyan = Color(0xFF26C6DA);
    const emerald = Color(0xFF4ADE80);

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
      child: ColoredBox(
        color: const Color(0xFF0B0D12).withValues(alpha: 0.78),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 410),
            child: Container(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: neonPink.withValues(alpha: 0.45),
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: neonPink.withValues(alpha: 0.14),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: neonPink.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: neonPink.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      'ROOM #${widget.roomCode} \u00B7 ARENA SYNC',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFFF7EB6),
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: opponentReady
                        ? Container(
                            key: const ValueKey('ready_icon'),
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              color: emerald.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: emerald.withValues(alpha: 0.55),
                              ),
                            ),
                            child: const Icon(
                              Icons.rocket_launch_rounded,
                              color: emerald,
                              size: 28,
                            ),
                          )
                        : const SizedBox(
                            key: ValueKey('loading_icon'),
                            width: 48,
                            height: 48,
                            child: CircularProgressIndicator(
                              strokeWidth: 3.5,
                              color: neonPink,
                            ),
                          ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    opponentReady
                        ? 'Both ready \u2014 launching arena!'
                        : 'Waiting for ${opponent?.displayName ?? 'opponent'}...',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Both players enter the 2.5D course at the exact same moment.',
                    style: TextStyle(
                      color: Colors.white60,
                      fontSize: 12.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  _SyncStatusTile(
                    name: '${identity.displayName} (You)',
                    subtitle: 'Warm-up locked at ${lockedSeconds}s',
                    accentColor: neonPink,
                    isDone: true,
                    isOffline: false,
                  ),
                  const SizedBox(height: 8),
                  _SyncStatusTile(
                    name: opponent?.displayName ?? 'Opponent',
                    subtitle: !opponentConnected
                        ? 'Connection lost \u2014 waiting to reconnect...'
                        : (opponentReady
                            ? 'Warm-up complete!'
                            : 'Reviewing study notes & flashcards...'),
                    accentColor: electricCyan,
                    isDone: opponentReady,
                    isOffline: !opponentConnected,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SyncStatusTile extends StatelessWidget {
  final String name;
  final String subtitle;
  final Color accentColor;
  final bool isDone;
  final bool isOffline;

  const _SyncStatusTile({
    required this.name,
    required this.subtitle,
    required this.accentColor,
    required this.isDone,
    required this.isOffline,
  });

  @override
  Widget build(BuildContext context) {
    const emerald = Color(0xFF4ADE80);
    const amber = Color(0xFFFBBF24);

    final borderColor = isOffline
        ? amber.withValues(alpha: 0.6)
        : (isDone
            ? emerald.withValues(alpha: 0.55)
            : accentColor.withValues(alpha: 0.4));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isOffline
            ? amber.withValues(alpha: 0.1)
            : (isDone
                ? emerald.withValues(alpha: 0.1)
                : const Color(0xFF1B2132)),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(
            isOffline
                ? Icons.wifi_off_rounded
                : (isDone
                    ? Icons.check_circle_rounded
                    : Icons.hourglass_top_rounded),
            size: 20,
            color: isOffline ? amber : (isDone ? emerald : accentColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isOffline ? amber : Colors.white70,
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
