import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    final uid = currentUid ?? ref.watch(multiplayerIdentityProvider).uid;
    final roomAsync = ref.watch(roomStreamProvider(roomCode));

    return IgnorePointer(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: roomAsync.when(
            loading: () => _buildCardShell(
              borderColor: Colors.white.withValues(alpha: 0.14),
              child: _buildLoadingRow(),
            ),
            error: (_, _) => _buildCardShell(
              borderColor: Colors.orangeAccent.withValues(alpha: 0.6),
              child: _buildOfflineRow(),
            ),
            data: (room) {
              if (room == null) {
                return _buildCardShell(
                  borderColor: Colors.orangeAccent.withValues(alpha: 0.6),
                  child: _buildOfflineRow(),
                );
              }
              final me = room.playerByUid(uid);
              final opponent = room.opponentOf(uid);
              final opponentDisconnected =
                  opponent != null && !opponent.connected;

              return _buildCardShell(
                borderColor: opponentDisconnected
                    ? Colors.amberAccent.withValues(alpha: 0.55)
                    : Colors.white.withValues(alpha: 0.15),
                child: _buildRaceContent(context, room, me, opponent),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildCardShell({
    required Color borderColor,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF141824).withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildLoadingRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: Color(0xFF26C6DA),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'Syncing Room #$roomCode...',
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildOfflineRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(
          Icons.wifi_off_rounded,
          size: 16,
          color: Colors.orangeAccent,
        ),
        const SizedBox(width: 8),
        Text(
          'ROOM #$roomCode \u00B7 LIVE SYNC INTERRUPTED',
          style: const TextStyle(
            color: Colors.orangeAccent,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }

  _LeadStatus _computeLeadStatus(
    MultiplayerPlayer? me,
    MultiplayerPlayer? opponent,
    int safeTotal,
  ) {
    final myFinish = me?.finishTimeMs;
    final oppFinish = opponent?.finishTimeMs;

    if (myFinish != null && oppFinish != null) {
      final deltaMs = oppFinish - myFinish;
      if (deltaMs > 0) {
        return _LeadStatus(
          label: 'Won by ${(deltaMs / 1000).toStringAsFixed(1)}s',
          icon: Icons.emoji_events_rounded,
          color: const Color(0xFF4ADE80),
        );
      } else if (deltaMs < 0) {
        return _LeadStatus(
          label: 'Behind by ${(deltaMs.abs() / 1000).toStringAsFixed(1)}s',
          icon: Icons.flag_outlined,
          color: const Color(0xFFFBBF24),
        );
      }
      return const _LeadStatus(
        label: 'Photo-finish tie',
        icon: Icons.compare_arrows_rounded,
        color: Color(0xFF38BDF8),
      );
    }

    if (myFinish != null) {
      return const _LeadStatus(
        label: 'Finished! Waiting on rival',
        icon: Icons.emoji_events_rounded,
        color: Color(0xFF4ADE80),
      );
    }

    if (oppFinish != null) {
      return const _LeadStatus(
        label: 'Rival finished! Sprint to goal',
        icon: Icons.local_fire_department_rounded,
        color: Color(0xFFFB7185),
      );
    }

    final myIndex = (me?.platformIndex ?? 0).clamp(0, safeTotal);
    final oppIndex = (opponent?.platformIndex ?? 0).clamp(0, safeTotal);
    final diff = myIndex - oppIndex;

    if (diff > 0) {
      return _LeadStatus(
        label: '+$diff platform${diff == 1 ? '' : 's'} ahead',
        icon: Icons.trending_up_rounded,
        color: const Color(0xFF4ADE80),
      );
    }
    if (diff < 0) {
      final behind = diff.abs();
      return _LeadStatus(
        label: '$behind platform${behind == 1 ? '' : 's'} behind',
        icon: Icons.trending_down_rounded,
        color: const Color(0xFFFB923C),
      );
    }
    return const _LeadStatus(
      label: 'Tied',
      icon: Icons.compare_arrows_rounded,
      color: Color(0xFF38BDF8),
    );
  }

  Widget _buildRaceContent(
    BuildContext context,
    MultiplayerRoom room,
    MultiplayerPlayer? me,
    MultiplayerPlayer? opponent,
  ) {
    final safeTotal = totalPlatforms <= 0 ? 1 : totalPlatforms;
    final leadStatus = _computeLeadStatus(me, opponent, safeTotal);
    final opponentDisconnected = opponent != null && !opponent.connected;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFF43F8E).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFFF43F8E).withValues(alpha: 0.45),
                ),
              ),
              child: Text(
                'ROOM #${room.roomCode}',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFFF7EB6),
                  letterSpacing: 0.6,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: leadStatus.color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: leadStatus.color.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(leadStatus.icon, size: 13, color: leadStatus.color),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        leadStatus.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: leadStatus.color,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.flag_rounded,
                  size: 14,
                  color: Colors.white60,
                ),
                const SizedBox(width: 3),
                Text(
                  '$safeTotal',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.white70,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
        if (opponentDisconnected) ...[
          const SizedBox(height: 7),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: Colors.amberAccent.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.wifi_off_rounded,
                  size: 13,
                  color: Colors.amberAccent,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${opponent.displayName} disconnected \u2014 waiting for reconnect',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.amberAccent,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        _PlayerProgressRow(
          label: me != null ? '${me.displayName} (You)' : 'You',
          player: me,
          totalPlatforms: safeTotal,
          barColor: const Color(0xFFF43F8E),
        ),
        const SizedBox(height: 6),
        _PlayerProgressRow(
          label: opponent?.displayName ?? 'Opponent',
          player: opponent,
          totalPlatforms: safeTotal,
          barColor: const Color(0xFF26C6DA),
        ),
      ],
    );
  }
}

class _LeadStatus {
  final String label;
  final IconData icon;
  final Color color;

  const _LeadStatus({
    required this.label,
    required this.icon,
    required this.color,
  });
}

class _PlayerProgressRow extends StatelessWidget {
  final String label;
  final MultiplayerPlayer? player;
  final int totalPlatforms;
  final Color barColor;

  const _PlayerProgressRow({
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
    final index = (player?.platformIndex ?? 0).clamp(0, totalPlatforms);
    final progress = (index / totalPlatforms).clamp(0.0, 1.0);
    final isRespawning = player?.isRespawning ?? false;
    final finishMs = player?.finishTimeMs;
    final isConnected = player?.connected ?? false;
    final isOffline = player != null && !isConnected;
    final effectiveColor = isOffline ? Colors.blueGrey.shade400 : barColor;

    return Opacity(
      opacity: isOffline ? 0.68 : 1.0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: effectiveColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isOffline ? Colors.white60 : Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (finishMs != null)
                _StatusBadge(
                  text: 'FINISHED ${_formatMs(finishMs)}',
                  color: const Color(0xFF4ADE80),
                )
              else if (isOffline)
                const _StatusBadge(
                  text: 'DISCONNECTED',
                  color: Colors.amberAccent,
                  icon: Icons.wifi_off_rounded,
                )
              else if (isRespawning)
                const _StatusBadge(
                  text: 'RESPAWNING',
                  color: Color(0xFFFF8A65),
                  icon: Icons.refresh_rounded,
                ),
              const SizedBox(width: 8),
              Text(
                '$index / $totalPlatforms',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: effectiveColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: progress),
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              builder: (context, animatedValue, _) {
                return LinearProgressIndicator(
                  value: animatedValue,
                  minHeight: 7,
                  backgroundColor: Colors.white.withValues(alpha: 0.12),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isOffline
                        ? Colors.blueGrey.shade400
                        : (isRespawning
                            ? const Color(0xFFFF7043)
                            : effectiveColor),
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

class _StatusBadge extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;

  const _StatusBadge({
    required this.text,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 10, color: color),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}
