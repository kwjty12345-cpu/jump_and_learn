import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../motion.dart';
import '../theme/app_tokens.dart';

/// Pure text brand mark ("JUMP & LEARN" with "&" in primary color, zero logo).
class BrandWordmark extends StatelessWidget {
  final double fontSize;

  const BrandWordmark({
    super.key,
    this.fontSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final baseStyle = Theme.of(context).textTheme.titleLarge?.copyWith(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
          color: tokens.text,
        );

    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: <InlineSpan>[
          const TextSpan(text: 'JUMP '),
          TextSpan(
            text: '&',
            style: TextStyle(color: tokens.primary),
          ),
          const TextSpan(text: ' LEARN'),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// Neo-Arcade card:
/// - Default: `surface` fill + 2px `line` border, no shadow
/// - Hover: border transitions to `outline`
/// - Selected: `selectedFill` + 2px `outline` border + `hardShadow` (4,4,0)
///   with subtle 1 -> 1.02 -> 1 pop animation (240ms easeOutBack)
class ArcadeCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool selected;
  final Color? selectedFill;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final double? height;
  final List<BoxShadow>? selectedShadow;
  final String? semanticsLabel;
  final bool inRadioGroup;

  const ArcadeCard({
    super.key,
    required this.child,
    this.onTap,
    this.selected = false,
    this.selectedFill,
    this.borderRadius = AppRadii.card,
    this.padding = const EdgeInsets.all(16),
    this.height,
    this.selectedShadow,
    this.semanticsLabel,
    this.inRadioGroup = false,
  });

  @override
  State<ArcadeCard> createState() => _ArcadeCardState();
}

class _ArcadeCardState extends State<ArcadeCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _popCtrl;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _popCtrl = AnimationController(
      vsync: this,
      duration: AppMotion.stagePopDuration,
    );
  }

  @override
  void didUpdateWidget(covariant ArcadeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected && !oldWidget.selected) {
      if (!AppMotion.reduceMotion(context)) {
        _popCtrl.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _popCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final bool interactive = widget.onTap != null;

    final Color bgColor = widget.selected
        ? (widget.selectedFill ?? tokens.sunSoft)
        : tokens.surface;
    final Color borderColor = widget.selected || (_hovered && interactive)
        ? tokens.outline
        : tokens.line;

    final Widget cardBody = AnimatedContainer(
      duration: reduceMotion
          ? AppMotion.reducedMotionFade
          : AppMotion.tierFillDuration,
      curve: Curves.easeOut,
      height: widget.height,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.all(color: borderColor, width: 2.0),
        boxShadow: widget.selected
            ? (widget.selectedShadow ?? tokens.hardShadow)
            : const <BoxShadow>[],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(widget.borderRadius - 2),
        child: InkWell(
          onTap: interactive
              ? () {
                  HapticFeedback.selectionClick();
                  widget.onTap?.call();
                }
              : null,
          borderRadius: BorderRadius.circular(widget.borderRadius - 2),
          child: Padding(
            padding: widget.padding,
            child: widget.child,
          ),
        ),
      ),
    );

    return Semantics(
      button: !widget.inRadioGroup && interactive,
      inMutuallyExclusiveGroup: widget.inRadioGroup,
      selected: widget.selected,
      checked: widget.inRadioGroup ? widget.selected : null,
      enabled: interactive,
      label: widget.semanticsLabel,
      child: MouseRegion(
        cursor:
            interactive ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) {
          if (!_hovered) setState(() => _hovered = true);
        },
        onExit: (_) {
          if (_hovered) setState(() => _hovered = false);
        },
        child: reduceMotion
            ? cardBody
            : AnimatedBuilder(
                animation: _popCtrl,
                builder: (_, child) {
                  final double t = _popCtrl.value;
                  // Smooth pulse 1.0 -> 1.02 -> 1.0
                  final double scale = t == 0.0 || t == 1.0
                      ? 1.0
                      : 1.0 + 0.02 * math.sin(t * math.pi);
                  return Transform.scale(scale: scale, child: child);
                },
                child: cardBody,
              ),
      ),
    );
  }
}

enum ArcadeButtonVariant { primary, secondary, ghost }

/// Tactile Neo-Arcade button:
/// - `primary`: `primary` fill + 2px `outline` border + `buttonShadow` (0,4,0)
///   + `onPrimary` ink text; depresses translateY(4) with shadow 0 on press (120ms)
/// - `disabled`: `surfaceAlt` fill + `textMuted` text + no shadow
/// - Optional idle play-icon hop every 5s (600ms, translateY -6px)
class ArcadeButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final ArcadeButtonVariant variant;
  final double height;
  final bool loading;
  final bool success;
  final IconData? leadingIcon;
  final bool enableIdleIconHop;
  final bool fullWidth;

  const ArcadeButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = ArcadeButtonVariant.primary,
    this.height = 56,
    this.loading = false,
    this.success = false,
    this.leadingIcon,
    this.enableIdleIconHop = false,
    this.fullWidth = true,
  });

  @override
  State<ArcadeButton> createState() => _ArcadeButtonState();
}

class _ArcadeButtonState extends State<ArcadeButton>
    with TickerProviderStateMixin {
  late final AnimationController _hopCtrl;
  late final AnimationController _checkCtrl;
  bool _hovered = false;
  bool _pressed = false;

  bool get _enabled =>
      !widget.loading && !widget.success && widget.onPressed != null;

  @override
  void initState() {
    super.initState();
    _hopCtrl = AnimationController(
      vsync: this,
      duration: AppMotion.startHopPeriod,
    );
    _checkCtrl = AnimationController(
      vsync: this,
      duration: AppMotion.successCheckDuration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncHop();
  }

  @override
  void didUpdateWidget(covariant ArcadeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.success && !oldWidget.success) {
      if (AppMotion.reduceMotion(context)) {
        _checkCtrl.value = 1.0;
      } else {
        _checkCtrl.forward(from: 0.0);
      }
    } else if (!widget.success && oldWidget.success) {
      _checkCtrl.reset();
    }
    _syncHop();
  }

  void _syncHop() {
    final bool shouldHop = widget.enableIdleIconHop &&
        widget.leadingIcon != null &&
        _enabled &&
        !AppMotion.reduceMotion(context) &&
        TickerMode.of(context);
    if (shouldHop) {
      if (!_hopCtrl.isAnimating) _hopCtrl.repeat();
    } else {
      _hopCtrl.stop();
      _hopCtrl.value = 0.0;
    }
  }

  @override
  void dispose() {
    _hopCtrl.dispose();
    _checkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final bool isPrimary = widget.variant == ArcadeButtonVariant.primary;
    final bool isSecondary = widget.variant == ArcadeButtonVariant.secondary;
    final bool isGhost = widget.variant == ArcadeButtonVariant.ghost;

    final bool hasShadow =
        isPrimary && (_enabled || widget.loading || widget.success);
    final bool depressed = _pressed && _enabled && isPrimary;

    final Color bgColor;
    final Color fgColor;
    final Color borderColor;

    if (widget.success) {
      bgColor = tokens.lime;
      fgColor = tokens.ink;
      borderColor = tokens.outline;
    } else if (!_enabled && !widget.loading) {
      bgColor = isGhost ? Colors.transparent : tokens.surfaceAlt;
      fgColor = tokens.textMuted;
      borderColor = isGhost ? Colors.transparent : tokens.line;
    } else if (isPrimary) {
      bgColor = _pressed
          ? tokens.primaryPressed
          : _hovered
              ? tokens.primaryHover
              : tokens.primary;
      fgColor = tokens.onPrimary;
      borderColor = tokens.outline;
    } else if (isSecondary) {
      bgColor = _pressed ? tokens.surfaceAlt : tokens.surface;
      fgColor = tokens.text;
      borderColor = _hovered ? tokens.outline : tokens.line;
    } else {
      bgColor = _hovered || _pressed ? tokens.surfaceAlt : Colors.transparent;
      fgColor = tokens.primaryText;
      borderColor = Colors.transparent;
    }

    final double offsetY =
        (depressed && !reduceMotion) ? AppMotion.buttonPressSinkY : 0.0;

    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.label,
      child: MouseRegion(
        cursor: _enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: GestureDetector(
          onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: _enabled
              ? (_) {
                  setState(() => _pressed = false);
                  HapticFeedback.selectionClick();
                  widget.onPressed?.call();
                }
              : null,
          onTapCancel:
              _enabled ? () => setState(() => _pressed = false) : null,
          child: Padding(
            padding: EdgeInsets.only(bottom: isPrimary ? 4.0 : 0.0),
            child: AnimatedContainer(
              duration: reduceMotion
                  ? AppMotion.reducedMotionFade
                  : AppMotion.buttonPressDuration,
              curve: AppMotion.buttonPressCurve,
              transform: Matrix4.translationValues(0, offsetY, 0),
              width: widget.fullWidth ? double.infinity : null,
              height: widget.height,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(AppRadii.button),
                border: isGhost
                    ? null
                    : Border.all(color: borderColor, width: 2.0),
                boxShadow: hasShadow && !depressed
                    ? tokens.buttonShadow
                    : const <BoxShadow>[],
              ),
              alignment: Alignment.center,
              child: AnimatedSwitcher(
                duration: reduceMotion
                    ? AppMotion.reducedMotionFade
                    : AppMotion.submitSwitchDuration,
                child: widget.loading
                    ? SizedBox(
                        key: const ValueKey<String>('loading'),
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.6,
                          valueColor: AlwaysStoppedAnimation<Color>(fgColor),
                        ),
                      )
                    : widget.success
                        ? SizedBox(
                            key: const ValueKey<String>('success'),
                            width: 26,
                            height: 26,
                            child: AnimatedBuilder(
                              animation: _checkCtrl,
                              builder: (_, _) => CustomPaint(
                                painter: _ArcadeCheckPainter(
                                  progress: Curves.easeOutCubic
                                      .transform(_checkCtrl.value),
                                  color: fgColor,
                                ),
                              ),
                            ),
                          )
                        : Row(
                            key: ValueKey<String>(widget.label),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (widget.leadingIcon != null) ...[
                                _buildLeadingIcon(fgColor, reduceMotion),
                                const SizedBox(width: 8),
                              ],
                              Flexible(
                                child: Text(
                                  widget.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelLarge?.copyWith(
                                    color: fgColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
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

  Widget _buildLeadingIcon(Color color, bool reduceMotion) {
    final Widget icon = Icon(
      widget.leadingIcon,
      weight: 600,
      size: 20,
      color: color,
    );
    if (!widget.enableIdleIconHop || !_enabled || reduceMotion) {
      return icon;
    }

    // 600ms hop arc every 5000ms (0.0 .. 0.12 of controller cycle)
    return AnimatedBuilder(
      animation: _hopCtrl,
      builder: (_, child) {
        final double v = _hopCtrl.value;
        double dy = 0.0;
        if (v < 0.12) {
          final double t = v / 0.12;
          dy = -AppMotion.startHopOffsetY * math.sin(t * math.pi);
        }
        return Transform.translate(offset: Offset(0, dy), child: child);
      },
      child: icon,
    );
  }
}

class _ArcadeCheckPainter extends CustomPainter {
  final double progress;
  final Color color;
  const _ArcadeCheckPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final Offset p1 = Offset(size.width * 0.18, size.height * 0.54);
    final Offset p2 = Offset(size.width * 0.42, size.height * 0.78);
    final Offset p3 = Offset(size.width * 0.84, size.height * 0.28);

    final Path path = Path()..moveTo(p1.dx, p1.dy);
    if (progress < 0.42) {
      final double t = progress / 0.42;
      path.lineTo(p1.dx + (p2.dx - p1.dx) * t, p1.dy + (p2.dy - p1.dy) * t);
    } else {
      path.lineTo(p2.dx, p2.dy);
      final double t = ((progress - 0.42) / 0.58).clamp(0.0, 1.0);
      path.lineTo(p2.dx + (p3.dx - p2.dx) * t, p2.dy + (p3.dy - p2.dy) * t);
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ArcadeCheckPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

class ArcadeSegmentOption<T> {
  final T value;
  final String label;
  final IconData? icon;

  const ArcadeSegmentOption({
    required this.value,
    required this.label,
    this.icon,
  });
}

/// 2~3 segment arcade switcher:
/// Outer 2px `line` border, selected segment = 2px `outline` border + `sun` fill
/// with `ink` text, zero hard shadow so it never competes with card elevation.
class ArcadeSegmented<T> extends StatelessWidget {
  final List<ArcadeSegmentOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;
  final double height;
  final bool enabled;

  const ArcadeSegmented({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.height = 48,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);

    return Container(
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: tokens.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadii.button),
        border: Border.all(color: tokens.line, width: 2.0),
      ),
      child: Row(
        children: options.map((option) {
          final bool isSelected = option.value == value;
          return Expanded(
            child: Semantics(
              button: true,
              selected: isSelected,
              enabled: enabled,
              label: option.label,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: enabled
                      ? () {
                          HapticFeedback.selectionClick();
                          onChanged(option.value);
                        }
                      : null,
                  borderRadius: BorderRadius.circular(AppRadii.button - 4),
                  child: AnimatedContainer(
                    duration: reduceMotion
                        ? AppMotion.reducedMotionFade
                        : const Duration(milliseconds: 160),
                    curve: Curves.easeOut,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected ? tokens.sun : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadii.button - 4),
                      border: isSelected
                          ? Border.all(color: tokens.outline, width: 2.0)
                          : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (option.icon != null) ...[
                          Icon(
                            option.icon,
                            weight: 600,
                            size: 16,
                            color: isSelected
                                ? tokens.ink
                                : tokens.textSecondary,
                          ),
                          const SizedBox(width: 5),
                        ],
                        Flexible(
                          child: Text(
                            option.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelMedium?.copyWith(
                              fontSize: 13.5,
                              color: isSelected
                                  ? tokens.ink
                                  : tokens.textSecondary,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Neo-Arcade text field: `surface` fill, 2px `line` border; focus -> 2px `outline`
/// border + 4px `primaryRing` outer ring.
class ArcadeInput extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? hintText;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final bool enabled;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<bool>? onFocusChanged;
  final bool hasError;
  final double height;

  const ArcadeInput({
    super.key,
    required this.controller,
    this.focusNode,
    this.hintText,
    this.prefixIcon,
    this.suffixIcon,
    this.enabled = true,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onChanged,
    this.onSubmitted,
    this.onFocusChanged,
    this.hasError = false,
    this.height = 52,
  });

  @override
  State<ArcadeInput> createState() => _ArcadeInputState();
}

class _ArcadeInputState extends State<ArcadeInput> {
  FocusNode? _internalFocus;
  bool _focused = false;
  bool _hovered = false;

  FocusNode get _effectiveFocus =>
      widget.focusNode ?? (_internalFocus ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _effectiveFocus.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant ArcadeInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _internalFocus)?.removeListener(_onFocusChange);
      _effectiveFocus.addListener(_onFocusChange);
    }
  }

  @override
  void dispose() {
    _effectiveFocus.removeListener(_onFocusChange);
    _internalFocus?.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    final bool next = _effectiveFocus.hasFocus;
    if (next != _focused) setState(() => _focused = next);
    widget.onFocusChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);

    final Color borderColor = widget.hasError
        ? tokens.error
        : (_focused || (_hovered && widget.enabled))
            ? tokens.outline
            : tokens.line;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: reduceMotion
            ? AppMotion.reducedMotionFade
            : AppMotion.fieldFocusDuration,
        height: widget.height,
        decoration: BoxDecoration(
          color: widget.enabled ? tokens.surface : tokens.surfaceAlt,
          borderRadius: BorderRadius.circular(AppRadii.input),
          border: Border.all(color: borderColor, width: 2.0),
          boxShadow: _focused
              ? <BoxShadow>[
                  BoxShadow(
                    color: widget.hasError
                        ? tokens.tomato.withValues(alpha: 0.35)
                        : tokens.primaryRing,
                    blurRadius: 0,
                    spreadRadius: 4,
                  ),
                ]
              : const <BoxShadow>[],
        ),
        alignment: Alignment.center,
        child: TextField(
          controller: widget.controller,
          focusNode: _effectiveFocus,
          enabled: widget.enabled,
          obscureText: widget.obscureText,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          autofillHints: widget.autofillHints,
          onChanged: widget.onChanged,
          onSubmitted: widget.onSubmitted,
          style: textTheme.bodyLarge?.copyWith(
            color: widget.enabled ? tokens.text : tokens.textMuted,
          ),
          decoration: InputDecoration(
            hintText: widget.hintText,
            hintStyle: textTheme.bodyLarge?.copyWith(color: tokens.textMuted),
            filled: false,
            isDense: true,
            contentPadding: EdgeInsets.fromLTRB(
              widget.prefixIcon != null ? 0 : 16,
              14,
              widget.suffixIcon != null ? 4 : 16,
              14,
            ),
            prefixIcon: widget.prefixIcon != null
                ? Icon(
                    widget.prefixIcon,
                    weight: 500,
                    size: 20,
                    color: _focused ? tokens.text : tokens.textSecondary,
                  )
                : null,
            suffixIcon: widget.suffixIcon,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
          ),
        ),
      ),
    );
  }
}

/// Neo-Arcade progress bar: height 10, pill radius, `line` track, `sun` or `lime`
/// fill, crisp 2px `outline` border.
class ArcadeProgress extends StatelessWidget {
  final double progress;
  final bool isXp;

  const ArcadeProgress({
    super.key,
    required this.progress,
    this.isXp = true,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final double clamped = progress.clamp(0.0, 1.0);

    return Container(
      height: 12,
      decoration: BoxDecoration(
        color: tokens.line,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: tokens.outline, width: 2.0),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(
            begin: reduceMotion ? clamped : 0.0,
            end: clamped,
          ),
          duration: reduceMotion
              ? AppMotion.reducedMotionFade
              : AppMotion.xpRollDuration,
          curve: Curves.easeOutCubic,
          builder: (_, value, _) => Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: value,
              child: ColoredBox(
                color: isXp ? tokens.sun : tokens.lime,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Row of N 14x14 course tiles (radius 4, gap 4).
/// - Unplayed / no progress data: neutral `line` squares
/// - Completed tiles: `lime` + 1.5px `outline`
/// - When [highlightOnSelect] flips true, lights up sequentially (20ms/tile)
class TileStrip extends StatefulWidget {
  final int totalTiles;
  final int? completedTiles;
  final bool highlightOnSelect;

  const TileStrip({
    super.key,
    this.totalTiles = 10,
    this.completedTiles,
    this.highlightOnSelect = false,
  });

  @override
  State<TileStrip> createState() => _TileStripState();
}

class _TileStripState extends State<TileStrip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweepCtrl;

  @override
  void initState() {
    super.initState();
    _sweepCtrl = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: math.max(120, widget.totalTiles * 20 + 80),
      ),
    );
    if (widget.highlightOnSelect) {
      _sweepCtrl.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant TileStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.highlightOnSelect && !oldWidget.highlightOnSelect) {
      if (AppMotion.reduceMotion(context)) {
        _sweepCtrl.value = 1.0;
      } else {
        _sweepCtrl.forward(from: 0.0);
      }
    } else if (!widget.highlightOnSelect && oldWidget.highlightOnSelect) {
      _sweepCtrl.reset();
    }
  }

  @override
  void dispose() {
    _sweepCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final int doneCount = widget.completedTiles ?? 0;

    return AnimatedBuilder(
      animation: _sweepCtrl,
      builder: (_, _) {
        final double litProgress = _sweepCtrl.value * widget.totalTiles;

        return Wrap(
          spacing: 4,
          runSpacing: 4,
          children: List<Widget>.generate(widget.totalTiles, (index) {
            final bool isCompleted = index < doneCount;
            final bool isSelectedLit =
                widget.highlightOnSelect && index < litProgress;

            final Color fill = isCompleted
                ? tokens.lime
                : isSelectedLit
                    ? tokens.sun
                    : tokens.line;
            final bool hasBorder = isCompleted || isSelectedLit;

            return Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(AppRadii.tile),
                border: hasBorder
                    ? Border.all(color: tokens.outline, width: 1.5)
                    : null,
              ),
            );
          }),
        );
      },
    );
  }
}

/// 1..3 crisp outlined Neo-Arcade stars with optional staggered 80ms bounce.
class StarRating extends StatefulWidget {
  final int filledStars;
  final int maxStars;
  final Color fillColor;
  final double size;
  final bool animateOnSelect;

  const StarRating({
    super.key,
    required this.filledStars,
    required this.fillColor,
    this.maxStars = 3,
    this.size = 20,
    this.animateOnSelect = false,
  });

  @override
  State<StarRating> createState() => _StarRatingState();
}

class _StarRatingState extends State<StarRating>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounceCtrl;

  @override
  void initState() {
    super.initState();
    _bounceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void didUpdateWidget(covariant StarRating oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animateOnSelect && !oldWidget.animateOnSelect) {
      if (!AppMotion.reduceMotion(context)) {
        _bounceCtrl.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _bounceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final bool reduceMotion = AppMotion.reduceMotion(context);

    return AnimatedBuilder(
      animation: _bounceCtrl,
      builder: (_, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List<Widget>.generate(widget.maxStars, (i) {
            final bool filled = i < widget.filledStars;
            double dy = 0.0;
            if (!reduceMotion && filled && _bounceCtrl.isAnimating) {
              // Stagger each star by 80ms (~0.19 of 420ms)
              final double start = i * 0.19;
              final double localT =
                  ((_bounceCtrl.value - start) / 0.55).clamp(0.0, 1.0);
              dy = -AppMotion.starBounceOffsetY * math.sin(localT * math.pi);
            }

            return Padding(
              padding: EdgeInsets.only(right: i < widget.maxStars - 1 ? 3 : 0),
              child: Transform.translate(
                offset: Offset(0, dy),
                child: SizedBox(
                  width: widget.size,
                  height: widget.size,
                  child: CustomPaint(
                    painter: _OutlinedStarPainter(
                      fillColor: filled ? widget.fillColor : Colors.transparent,
                      strokeColor: tokens.outline,
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class _OutlinedStarPainter extends CustomPainter {
  final Color fillColor;
  final Color strokeColor;

  const _OutlinedStarPainter({
    required this.fillColor,
    required this.strokeColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double cx = size.width / 2;
    final double cy = size.height / 2;
    final double outerR = size.width * 0.44;
    final double innerR = outerR * 0.46;

    final Path path = Path();
    for (int i = 0; i < 10; i++) {
      final double r = i.isEven ? outerR : innerR;
      final double angle = -math.pi / 2 + i * (math.pi / 5);
      final double x = cx + r * math.cos(angle);
      final double y = cy + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    if (fillColor.a > 0) {
      canvas.drawPath(path, Paint()..color = fillColor);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _OutlinedStarPainter oldDelegate) =>
      oldDelegate.fillColor != fillColor ||
      oldDelegate.strokeColor != strokeColor;
}

/// Step section header:
/// Circular number badge (`ink` solid white text / completed `lime` + `ink` check)
/// + uppercase Kicker "STEP n" + Title + optional trailing info.
class StepHeader extends StatelessWidget {
  final int stepNumber;
  final String title;
  final bool isCompleted;
  final Widget? trailing;

  const StepHeader({
    super.key,
    required this.stepNumber,
    required this.title,
    required this.isCompleted,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        AnimatedContainer(
          duration: reduceMotion
              ? AppMotion.reducedMotionFade
              : const Duration(milliseconds: 180),
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: isCompleted ? tokens.lime : tokens.ink,
            shape: BoxShape.circle,
            border: Border.all(color: tokens.outline, width: 2.0),
          ),
          alignment: Alignment.center,
          child: isCompleted
              ? Icon(
                  Symbols.check_rounded,
                  weight: 700,
                  size: 18,
                  color: tokens.ink,
                )
              : Text(
                  '$stepNumber',
                  style: textTheme.labelMedium?.copyWith(
                    color: tokens.surface,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
        ),
        const SizedBox(width: AppSpacing.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'STEP $stepNumber',
                style: textTheme.labelSmall?.copyWith(
                  color: tokens.textMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                title,
                style: textTheme.titleLarge?.copyWith(
                  color: tokens.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: AppSpacing.s12),
          trailing!,
        ],
      ],
    );
  }
}

/// Compact pill chip for real metrics (streak / XP when backend provides them).
class StatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color fillColor;
  final String? tooltip;

  const StatChip({
    super.key,
    required this.icon,
    required this.label,
    required this.fillColor,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    final Widget chip = Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: tokens.outline, width: 2.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, weight: 600, color: tokens.ink),
          const SizedBox(width: 4),
          Text(
            label,
            style: textTheme.labelMedium?.copyWith(
              fontSize: 13,
              color: tokens.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );

    if (tooltip == null) return chip;
    return Tooltip(message: tooltip!, child: chip);
  }
}

/// Standardized Neo-Arcade empty / error state card.
class ArcadeEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isError;

  const ArcadeEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
    this.isError = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(
          color: isError ? tokens.error : tokens.line,
          width: 2.0,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: isError ? tokens.tomatoSoft : tokens.surfaceAlt,
              shape: BoxShape.circle,
              border: Border.all(
                color: isError ? tokens.error : tokens.outline,
                width: 2.0,
              ),
            ),
            child: Icon(
              icon,
              weight: 500,
              size: 22,
              color: isError ? tokens.error : tokens.text,
            ),
          ),
          const SizedBox(height: AppSpacing.s12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: textTheme.titleMedium?.copyWith(color: tokens.text),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: tokens.textSecondary),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.s16),
            SizedBox(
              width: 160,
              child: ArcadeButton(
                label: actionLabel!,
                variant: ArcadeButtonVariant.secondary,
                height: 44,
                onPressed: onAction,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 1.2s `surfaceAlt` shimmer skeleton box (RepaintBoundary isolated).
class SkeletonBox extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const SkeletonBox({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.borderRadius = AppRadii.input,
  });

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: AppMotion.shimmerDuration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool shouldRun =
        !AppMotion.reduceMotion(context) && TickerMode.of(context);
    if (shouldRun) {
      if (!_ctrl.isAnimating) _ctrl.repeat();
    } else {
      _ctrl.stop();
      _ctrl.value = 0.5;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, _) {
          final double slide = -1.0 + 3.0 * _ctrl.value;
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: Border.all(color: tokens.line, width: 1.5),
              gradient: LinearGradient(
                begin: Alignment(slide - 1.0, -0.1),
                end: Alignment(slide, 0.1),
                colors: <Color>[
                  tokens.surfaceAlt,
                  tokens.surface,
                  tokens.surfaceAlt,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}