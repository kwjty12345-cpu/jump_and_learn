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
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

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

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.62),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 410),
            child: Card(
              elevation: 8,
              margin: const EdgeInsets.all(24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(
                  color: colorScheme.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'ROOM #${widget.roomCode} \u00B7 ARENA SYNC',
                        style: textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colorScheme.primary,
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
                                color: Colors.green.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.rocket_launch_rounded,
                                color: Colors.green.shade600,
                                size: 28,
                              ),
                            )
                          : SizedBox(
                              key: const ValueKey('loading_icon'),
                              width: 48,
                              height: 48,
                              child: CircularProgressIndicator(
                                strokeWidth: 3.5,
                                color: colorScheme.primary,
                              ),
                            ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      opponentReady
                          ? 'Both ready \u2014 launching arena!'
                          : 'Waiting for ${opponent?.displayName ?? 'opponent'}...',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Both players enter the 2.5D course at the exact same moment.',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    _SyncStatusTile(
                      name: '${identity.displayName} (You)',
                      subtitle: 'Warm-up locked at ${lockedSeconds}s',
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
                      isDone: opponentReady,
                      isOffline: !opponentConnected,
                    ),
                  ],
                ),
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
  final bool isDone;
  final bool isOffline;

  const _SyncStatusTile({
    required this.name,
    required this.subtitle,
    required this.isDone,
    required this.isOffline,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isOffline
            ? Colors.orange.withValues(alpha: 0.1)
            : (isDone
                ? Colors.green.withValues(alpha: 0.09)
                : colorScheme.surfaceContainerLow),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isOffline
              ? Colors.orange.shade400
              : (isDone
                  ? Colors.green.shade400
                  : colorScheme.outlineVariant),
        ),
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
            color: isOffline
                ? Colors.orange.shade700
                : (isDone ? Colors.green.shade600 : colorScheme.primary),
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
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  style: textTheme.bodySmall?.copyWith(
                    color: isOffline
                        ? Colors.orange.shade800
                        : colorScheme.onSurfaceVariant,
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
