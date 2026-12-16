import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_tokens.dart';
import '../domain/multiplayer_models.dart';
import '../providers/multiplayer_providers.dart';

class RaceProgressHud extends ConsumerWidget {
  final String roomCode;
  final int totalPlatforms;
  final String? currentUid;

  const RaceProgressHud({
    super.key,
    required this.roomCode,
    required this.totalPlatforms,
    this.currentUid,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final uid = currentUid ?? ref.watch(multiplayerIdentityProvider).uid;
    final roomAsync = ref.watch(roomStreamProvider(roomCode));

    return IgnorePointer(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: tokens.outline, width: 2.0),
              boxShadow: tokens.chipHardShadow,
            ),
            child: roomAsync.when(
              loading: () => _buildLoadingRow(context),
              error: (_, _) => _buildOfflineRow(context),
              data: (room) {
                if (room == null) return _buildOfflineRow(context);
                final me = room.playerByUid(uid);
                final opponent = room.opponentOf(uid);
                return _buildRaceContent(context, room, me, opponent);
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingRow(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            valueColor: AlwaysStoppedAnimation<Color>(tokens.primary),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'Syncing Room #$roomCode…',
          style: textTheme.bodySmall?.copyWith(
            color: tokens.text,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildOfflineRow(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Symbols.wifi_off_rounded,
          weight: 600,
          size: 16,
          color: tokens.warning,
        ),
        const SizedBox(width: 8),
        Text(
          'Room #$roomCode · Waiting for live sync',
          style: textTheme.bodySmall?.copyWith(
            color: tokens.text,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildRaceContent(
    BuildContext context,
    MultiplayerRoom room,
    MultiplayerPlayer? me,
    MultiplayerPlayer? opponent,
  ) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final safeTotal = totalPlatforms <= 0 ? 1 : totalPlatforms;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: tokens.sun,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: tokens.outline, width: 1.5),
              ),
              child: Text(
                'ROOM #${room.roomCode}',
                style: textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: tokens.ink,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            const Spacer(),
            Icon(
              Symbols.flag_rounded,
              weight: 600,
              size: 14,
              color: tokens.textSecondary,
            ),
            const SizedBox(width: 4),
            Text(
              '$safeTotal tiles',
              style: textTheme.bodySmall?.copyWith(
                fontSize: 12,
                color: tokens.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _PixelPlayerProgressRow(
          label: me != null ? '${me.displayName} (You)' : 'You',
          player: me,
          totalPlatforms: safeTotal,
          barColor: tokens.primary,
        ),
        const SizedBox(height: 6),
        _PixelPlayerProgressRow(
          label: opponent?.displayName ?? 'Opponent',
          player: opponent,
          totalPlatforms: safeTotal,
          barColor: tokens.sky,
        ),
      ],
    );
  }
}

class _PixelPlayerProgressRow extends StatelessWidget {
  final String label;
  final MultiplayerPlayer? player;
  final int totalPlatforms;
  final Color barColor;

  const _PixelPlayerProgressRow({
    required this.label,
    required this.player,
    required this.totalPlatforms,
    required this.barColor,
  });

  String _formatMs(int ms) {
    final totalSeconds = ms / 1000;
    final minutes = totalSeconds ~/ 60;
    final seconds = (totalSeconds % 60).toStringAsFixed(1).padLeft(4, '0');
    return minutes > 0 ? '$minutes:$seconds' : '${seconds}s';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final index = (player?.platformIndex ?? 0).clamp(0, totalPlatforms);
    final progress = (index / totalPlatforms).clamp(0.0, 1.0);
    final isRespawning = player?.isRespawning ?? false;
    final finishMs = player?.finishTimeMs;
    final isConnected = player?.connected ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: isConnected ? barColor : tokens.surfaceAlt,
                borderRadius: BorderRadius.circular(3),
                border: Border.all(
                  color: isConnected ? tokens.outline : tokens.line,
                  width: 1.5,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 12.5,
                  color: tokens.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (finishMs != null)
              _PixelStatusBadge(
                text: 'FINISHED ${_formatMs(finishMs)}',
                bg: tokens.lime,
                fg: tokens.ink,
                border: tokens.outline,
              )
            else if (isRespawning)
              _PixelStatusBadge(
                text: 'RESPAWNING',
                bg: tokens.tomato,
                fg: tokens.ink,
                border: tokens.outline,
              )
            else if (player != null && !isConnected)
              _PixelStatusBadge(
                text: 'OFFLINE',
                bg: tokens.surfaceAlt,
                fg: tokens.textMuted,
                border: tokens.line,
              ),
            const SizedBox(width: 8),
            Text(
              '$index/$totalPlatforms',
              style: textTheme.bodySmall?.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: tokens.text,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Container(
          height: 9,
          decoration: BoxDecoration(
            color: tokens.surfaceAlt,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: tokens.outline, width: 1.5),
          ),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: progress),
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            builder: (_, animatedValue, _) {
              return Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: animatedValue,
                  child: Container(
                    decoration: BoxDecoration(
                      color: isRespawning ? tokens.tomato : barColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _PixelStatusBadge extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;
  final Color border;

  const _PixelStatusBadge({
    required this.text,
    required this.bg,
    required this.fg,
    required this.border,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: border, width: 1.4),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: fg,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
      ),
    );
  }
}