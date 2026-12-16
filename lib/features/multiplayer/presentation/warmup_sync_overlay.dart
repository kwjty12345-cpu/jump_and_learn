import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_tokens.dart';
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
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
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

    return ColoredBox(
      color: tokens.ink.withValues(alpha: 0.72),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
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
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: opponentReady ? tokens.lime : tokens.sun,
                      shape: BoxShape.circle,
                      border: Border.all(color: tokens.outline, width: 2.0),
                    ),
                    child: opponentReady
                        ? Icon(
                            Symbols.check_rounded,
                            weight: 700,
                            size: 26,
                            color: tokens.ink,
                          )
                        : Padding(
                            padding: const EdgeInsets.all(14),
                            child: CircularProgressIndicator(
                              strokeWidth: 2.8,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(tokens.ink),
                            ),
                          ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    opponentReady
                        ? 'Opponent is ready — launching race!'
                        : 'Waiting for ${opponent?.displayName ?? 'opponent'}…',
                    style: textTheme.titleLarge?.copyWith(
                      color: tokens.text,
                      fontWeight: FontWeight.w800,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.surfaceAlt,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      border: Border.all(color: tokens.line, width: 1.5),
                    ),
                    child: Text(
                      'Warm-up locked: ${(widget.myWarmupTimeMs / 1000).toStringAsFixed(1)}s',
                      style: textTheme.bodySmall?.copyWith(
                        color: tokens.text,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Both players will jump into the arena at the exact same moment.',
                    style: textTheme.bodySmall?.copyWith(
                      color: tokens.textSecondary,
                    ),
                    textAlign: TextAlign.center,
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