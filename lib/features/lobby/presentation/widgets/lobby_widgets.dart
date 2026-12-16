import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/models/app_models.dart';
import '../../../../core/motion.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/arcade_widgets.dart';

enum LobbyMatchMode {
  solo('Solo'),
  host('Host'),
  join('Join');

  final String label;
  const LobbyMatchMode(this.label);
}

/// Neo-Arcade top bar (64px desktop/tablet, 56px mobile):
/// - Left: pure text "JUMP & LEARN" ("&" in primary)
/// - Right: Leaderboard icon button (desktop/tablet) + Avatar PopupMenu
///   (header with displayName + programme, Profile / Settings / Sound toggle / Sign out)
class LobbyTopBar extends StatelessWidget {
  final UserProfile? profile;
  final bool isMobile;
  final VoidCallback onLeaderboardTap;
  final VoidCallback onProfileTap;

  const LobbyTopBar({
    super.key,
    required this.profile,
    required this.isMobile,
    required this.onLeaderboardTap,
    required this.onProfileTap,
  });

  String _displayName() {
    final name = profile?.displayName.trim() ?? '';
    return name.isEmpty ? 'Student' : name;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final String name = _displayName();
    final String major = profile?.major.trim() ?? '';
    final String initial = name.substring(0, 1).toUpperCase();

    return Container(
      height: isMobile ? 56 : 64,
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border(bottom: BorderSide(color: tokens.outline, width: 2.0)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
            child: Row(
              children: [
                BrandWordmark(fontSize: isMobile ? 18 : 20),
                const Spacer(),
                if (!isMobile) ...[
                  Tooltip(
                    message: 'Leaderboard',
                    child: Material(
                      color: tokens.surfaceAlt,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        onTap: onLeaderboardTap,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 48,
                          height: 44,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: tokens.outline,
                              width: 2.0,
                            ),
                          ),
                          child: Icon(
                            Symbols.emoji_events_rounded,
                            weight: 600,
                            size: 20,
                            color: tokens.text,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                PopupMenuButton<String>(
                  tooltip: 'Account menu',
                  offset: const Offset(0, 52),
                  color: tokens.surface,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    side: BorderSide(color: tokens.outline, width: 2.0),
                  ),
                  onSelected: (value) {
                    if (value == 'profile') {
                      onProfileTap();
                    }
                  },
                  itemBuilder: (_) => <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(
                      enabled: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelMedium?.copyWith(
                              color: tokens.text,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (major.isNotEmpty)
                            Text(
                              major,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                color: tokens.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                    PopupMenuItem<String>(
                      value: 'profile',
                      child: _MenuRow(
                        icon: Symbols.person_rounded,
                        label: 'Profile',
                        color: tokens.text,
                      ),
                    ),
                  ],
                  child: Semantics(
                    button: true,
                    label: 'Open account menu',
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: Center(
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: tokens.sun,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: tokens.outline,
                              width: 2.0,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            initial,
                            style: textTheme.labelMedium?.copyWith(
                              color: tokens.ink,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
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

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _MenuRow({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, weight: 500, size: 18, color: color),
        const SizedBox(width: 10),
        Text(
          label,
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: color),
        ),
      ],
    );
  }
}

/// 6-digit numeric room code boxes (up to 48x56), auto-focus, auto-advance,
/// 6-digit paste support, and horizontal shake on error.
class ArcadeRoomCodeInput extends StatefulWidget {
  final String code;
  final bool hasError;
  final int shakeToken;
  final ValueChanged<String> onChanged;
  final VoidCallback? onCompleted;

  const ArcadeRoomCodeInput({
    super.key,
    required this.code,
    required this.onChanged,
    this.hasError = false,
    this.shakeToken = 0,
    this.onCompleted,
  });

  @override
  State<ArcadeRoomCodeInput> createState() => _ArcadeRoomCodeInputState();
}

class _ArcadeRoomCodeInputState extends State<ArcadeRoomCodeInput>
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
  void didUpdateWidget(covariant ArcadeRoomCodeInput oldWidget) {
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
              padding: EdgeInsets.only(right: index < 5 ? 6 : 0),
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
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 48,
                    minHeight: 56,
                    maxHeight: 56,
                  ),
                  child: TextField(
                    controller: _controllers[index],
                    focusNode: _nodes[index],
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    textInputAction: index == 5
                        ? TextInputAction.done
                        : TextInputAction.next,
                    style: textTheme.titleLarge?.copyWith(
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

/// Desktop sticky right-column LoadoutPanel:
/// - Rounded 24, 2px `outline` border + `hardShadow` (4,4,0), padding 20
/// - Zero gradient header or decorative tiles
/// - 3-segment mode control: Solo | Host | Join + Join 6-digit code + 60px Start button
class LobbyLoadoutPanel extends StatelessWidget {
  final String discipline;
  final TopicModel? selectedTopic;
  final String difficulty;
  final LobbyMatchMode matchMode;
  final String roomCode;
  final String? errorMessage;
  final int codeShakeToken;
  final bool isLaunching;
  final ValueChanged<LobbyMatchMode> onModeChanged;
  final ValueChanged<String> onRoomCodeChanged;
  final VoidCallback onStartPressed;
  final bool embeddedInSheet;

  const LobbyLoadoutPanel({
    super.key,
    required this.discipline,
    required this.selectedTopic,
    required this.difficulty,
    required this.matchMode,
    required this.roomCode,
    required this.errorMessage,
    required this.codeShakeToken,
    required this.isLaunching,
    required this.onModeChanged,
    required this.onRoomCodeChanged,
    required this.onStartPressed,
    this.embeddedInSheet = false,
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

  String _startLabel() {
    return switch (matchMode) {
      LobbyMatchMode.solo => 'Start run',
      LobbyMatchMode.host => 'Create room',
      LobbyMatchMode.join => 'Join room',
    };
  }

  String? _disabledHint() {
    if (selectedTopic == null) return 'Pick a stage to start';
    if (matchMode == LobbyMatchMode.join && roomCode.length < 6) {
      return 'Enter 6-digit room code to join';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final String? hint = _disabledHint();
    final bool canStart = hint == null && !isLaunching;

    final Widget content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'YOUR LOADOUT',
          style: textTheme.labelSmall?.copyWith(color: tokens.textMuted),
        ),
        const SizedBox(height: 6),
        Text(
          selectedTopic?.title ?? 'No stage selected',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleLarge?.copyWith(
            fontSize: 22,
            height: 28 / 22,
            fontWeight: FontWeight.w700,
            color: selectedTopic != null ? tokens.text : tokens.textMuted,
          ),
        ),
        if (discipline.isNotEmpty) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: tokens.surfaceAlt,
                borderRadius: BorderRadius.circular(AppRadii.pill),
                border: Border.all(color: tokens.line, width: 1.5),
              ),
              child: Text(
                discipline,
                style: textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: tokens.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.s12),

        // TileStrip + "10 tiles"
        Row(
          children: [
            Expanded(
              child: TileStrip(
                totalTiles: 10,
                highlightOnSelect: selectedTopic != null,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '10 tiles',
              style: textTheme.bodySmall?.copyWith(
                color: tokens.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),

        const SizedBox(height: AppSpacing.s16),
        Divider(color: tokens.line),
        const SizedBox(height: AppSpacing.s12),

        // Tier row
        Row(
          children: [
            Text(
              'Tier',
              style: textTheme.bodyMedium?.copyWith(
                color: tokens.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            StarRating(
              filledStars: _starsFor(difficulty),
              fillColor: tokens.difficultyColor(difficulty),
              size: 18,
            ),
            const SizedBox(width: 8),
            Text(
              _formatDifficulty(difficulty),
              style: textTheme.labelMedium?.copyWith(
                color: tokens.text,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),

        const SizedBox(height: AppSpacing.s12),
        Divider(color: tokens.line),
        const SizedBox(height: AppSpacing.s16),

        // 3-segment mode control: Solo | Host | Join
        ArcadeSegmented<LobbyMatchMode>(
          value: matchMode,
          enabled: !isLaunching,
          onChanged: onModeChanged,
          options: const <ArcadeSegmentOption<LobbyMatchMode>>[
            ArcadeSegmentOption<LobbyMatchMode>(
              value: LobbyMatchMode.solo,
              label: 'Solo',
            ),
            ArcadeSegmentOption<LobbyMatchMode>(
              value: LobbyMatchMode.host,
              label: 'Host',
            ),
            ArcadeSegmentOption<LobbyMatchMode>(
              value: LobbyMatchMode.join,
              label: 'Join',
            ),
          ],
        ),

        // Join 6-digit code input (AnimatedSize)
        AnimatedSize(
          duration: reduceMotion
              ? AppMotion.reducedMotionFade
              : AppMotion.modeExpandDuration,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: matchMode == LobbyMatchMode.join
              ? Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.s12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Room code',
                        style: textTheme.bodySmall?.copyWith(
                          color: tokens.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ArcadeRoomCodeInput(
                        code: roomCode,
                        hasError: errorMessage != null,
                        shakeToken: codeShakeToken,
                        onChanged: onRoomCodeChanged,
                        onCompleted: canStart ? onStartPressed : null,
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),

        // Inline error bar (liveRegion)
        AnimatedSize(
          duration: reduceMotion
              ? AppMotion.reducedMotionFade
              : AppMotion.errorExpandDuration,
          curve: Curves.easeOutCubic,
          child: errorMessage != null && errorMessage!.isNotEmpty
              ? Semantics(
                  liveRegion: true,
                  child: Container(
                    margin: const EdgeInsets.only(top: AppSpacing.s12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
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
                          size: 16,
                          color: tokens.error,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            errorMessage!,
                            style: textTheme.bodySmall?.copyWith(
                              color: tokens.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),

        const SizedBox(height: AppSpacing.s16),

        if (hint != null) ...[
          Text(
            hint,
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: tokens.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
        ],

        ArcadeButton(
          label: _startLabel(),
          height: 60,
          leadingIcon: Symbols.play_arrow_rounded,
          enableIdleIconHop: true,
          loading: isLaunching,
          onPressed: canStart ? onStartPressed : null,
        ),
      ],
    );

    if (embeddedInSheet) return content;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(AppRadii.panel),
        border: Border.all(color: tokens.outline, width: 2.0),
        boxShadow: tokens.hardShadow,
      ),
      child: content,
    );
  }
}

/// Mobile / Tablet sticky bottom Dock:
/// Left: Stage name + StarRating (taps to open Loadout modal sheet)
/// Right: 52px ArcadeButton primary Start
class LobbyBottomDock extends StatelessWidget {
  final TopicModel? selectedTopic;
  final String difficulty;
  final LobbyMatchMode matchMode;
  final String roomCode;
  final bool isLaunching;
  final VoidCallback onOpenLoadoutSheet;
  final VoidCallback onStartPressed;

  const LobbyBottomDock({
    super.key,
    required this.selectedTopic,
    required this.difficulty,
    required this.matchMode,
    required this.roomCode,
    required this.isLaunching,
    required this.onOpenLoadoutSheet,
    required this.onStartPressed,
  });

  int _starsFor(String diff) {
    return switch (diff.toLowerCase()) {
      'easy' => 1,
      'hard' => 3,
      _ => 2,
    };
  }

  String _startLabel() {
    return switch (matchMode) {
      LobbyMatchMode.solo => 'Start run',
      LobbyMatchMode.host => 'Create room',
      LobbyMatchMode.join => 'Join room',
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool needsCode =
        matchMode == LobbyMatchMode.join && roomCode.length < 6;
    final bool canStart = selectedTopic != null && !needsCode && !isLaunching;

    return Container(
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border(top: BorderSide(color: tokens.outline, width: 2.0)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  label: 'Open loadout options',
                  child: InkWell(
                    onTap: onOpenLoadoutSheet,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 4,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  selectedTopic?.title ??
                                      'Pick a stage to start',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelMedium?.copyWith(
                                    color: selectedTopic != null
                                        ? tokens.text
                                        : tokens.textMuted,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Symbols.keyboard_arrow_up_rounded,
                                weight: 600,
                                size: 18,
                                color: tokens.textSecondary,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              StarRating(
                                filledStars: _starsFor(difficulty),
                                fillColor: tokens.difficultyColor(difficulty),
                                size: 14,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  needsCode
                                      ? 'Tap to enter code'
                                      : matchMode.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: tokens.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 158,
                child: ArcadeButton(
                  label: _startLabel(),
                  height: 52,
                  leadingIcon: Symbols.play_arrow_rounded,
                  enableIdleIconHop: true,
                  loading: isLaunching,
                  onPressed: canStart
                      ? onStartPressed
                      : (needsCode ? onOpenLoadoutSheet : null),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-screen `ink` Neo-Arcade countdown overlay:
/// 3-2-1 (Display size, scale 1.4->1 + tilt -4°->0°, 700ms each) -> "GO!" in `sun`.
class LobbyCountdownOverlay extends StatelessWidget {
  final String label;
  final bool isGo;

  const LobbyCountdownOverlay({
    super.key,
    required this.label,
    required this.isGo,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);

    return Positioned.fill(
      child: Semantics(
        liveRegion: true,
        label: isGo ? 'Go!' : 'Starting in $label',
        child: ColoredBox(
          color: tokens.ink,
          child: Center(
            child: AnimatedSwitcher(
              duration: reduceMotion
                  ? AppMotion.reducedMotionFade
                  : const Duration(milliseconds: 380),
              transitionBuilder: (child, animation) {
                if (reduceMotion) {
                  return FadeTransition(opacity: animation, child: child);
                }
                final curved = CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutBack,
                );
                return FadeTransition(
                  opacity: animation,
                  child: AnimatedBuilder(
                    animation: curved,
                    builder: (_, inner) {
                      final double v = curved.value;
                      final double scale = 1.4 - 0.4 * v;
                      final double radians = (-4.0 * math.pi / 180.0) * (1 - v);
                      return Transform.rotate(
                        angle: radians,
                        child: Transform.scale(scale: scale, child: inner),
                      );
                    },
                    child: child,
                  ),
                );
              },
              child: Text(
                label,
                key: ValueKey<String>(label),
                style: textTheme.displaySmall?.copyWith(
                  fontSize: isGo ? 88 : 96,
                  height: 1.0,
                  fontWeight: FontWeight.w800,
                  color: isGo ? tokens.sun : tokens.surface,
                  letterSpacing: isGo ? 2.0 : -1.0,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}