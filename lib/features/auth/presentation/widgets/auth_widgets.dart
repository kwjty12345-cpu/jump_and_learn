import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/motion.dart';
import '../../../../core/theme/app_tokens.dart';

/// Auth text input following the v2 design system:
/// - External label above the field (14/600), label color transitions 200ms on focus
/// - No prefix icon
/// - 56px height, 16px text, 14px radius
/// - Default: `surfaceSubtle` fill, no border
/// - Hover: 1px `borderStrong`
/// - Focus: `surface` fill + 2px `primary` border + 4px `primaryRing` (200ms)
/// - Error: `error` border + animated inline error below with Material Symbol icon
class AuthTextField extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String label;
  final String? hintText;
  final Widget? suffixIcon;
  final bool obscureText;
  final bool enabled;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final ValueChanged<bool>? onFocusChanged;

  const AuthTextField({
    super.key,
    required this.controller,
    required this.label,
    this.focusNode,
    this.hintText,
    this.suffixIcon,
    this.obscureText = false,
    this.enabled = true,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.validator,
    this.onChanged,
    this.onFieldSubmitted,
    this.onFocusChanged,
  });

  @override
  State<AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends State<AuthTextField> {
  final GlobalKey<FormFieldState<String>> _fieldKey =
      GlobalKey<FormFieldState<String>>();

  FocusNode? _internalFocusNode;
  bool _isFocused = false;
  bool _isHovered = false;
  bool _hasBlurredOnce = false;

  FocusNode get _effectiveFocusNode =>
      widget.focusNode ?? (_internalFocusNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _effectiveFocusNode.addListener(_handleFocusChange);
    widget.controller.addListener(_handleControllerChange);
  }

  @override
  void didUpdateWidget(covariant AuthTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _internalFocusNode)
          ?.removeListener(_handleFocusChange);
      _effectiveFocusNode.addListener(_handleFocusChange);
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChange);
      widget.controller.addListener(_handleControllerChange);
    }
  }

  @override
  void dispose() {
    _effectiveFocusNode.removeListener(_handleFocusChange);
    widget.controller.removeListener(_handleControllerChange);
    _internalFocusNode?.dispose();
    super.dispose();
  }

  void _handleControllerChange() {
    final state = _fieldKey.currentState;
    if (state != null && state.value != widget.controller.text) {
      state.didChange(widget.controller.text);
      if (_hasBlurredOnce && state.hasError) {
        state.validate();
      }
    }
  }

  void _handleFocusChange() {
    final bool focused = _effectiveFocusNode.hasFocus;
    if (_isFocused != focused) {
      setState(() => _isFocused = focused);
    }
    widget.onFocusChanged?.call(focused);

    if (focused) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Scrollable.ensureVisible(
          context,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: 0.35,
        );
      });
    } else {
      _hasBlurredOnce = true;
      _fieldKey.currentState?.validate();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final Duration animDuration = reduceMotion
        ? AppMotion.reducedMotionFade
        : AppMotion.fieldFocusDuration;

    return FormField<String>(
      key: _fieldKey,
      initialValue: widget.controller.text,
      validator: (_) => widget.validator?.call(widget.controller.text),
      builder: (field) {
        final bool hasError = field.hasError;

        final Color labelColor = hasError
            ? tokens.error
            : _isFocused
                ? tokens.primaryText
                : tokens.text;

        final Color fillColor = !widget.enabled
            ? tokens.surfaceSubtle.withValues(alpha: 0.65)
            : _isFocused
                ? tokens.surface
                : tokens.surfaceSubtle;

        final BorderSide borderSide = hasError
            ? BorderSide(
                color: tokens.error,
                width: _isFocused ? 2.0 : 1.5,
              )
            : _isFocused
                ? BorderSide(color: tokens.primary, width: 2.0)
                : (_isHovered && widget.enabled)
                    ? BorderSide(color: tokens.borderStrong, width: 1.0)
                    : BorderSide.none;

        final List<BoxShadow> focusRing = _isFocused
            ? <BoxShadow>[
                BoxShadow(
                  color: hasError
                      ? tokens.error.withValues(alpha: 0.20)
                      : tokens.primaryRing,
                  blurRadius: 0,
                  spreadRadius: 4,
                ),
              ]
            : const <BoxShadow>[];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedDefaultTextStyle(
              duration: animDuration,
              curve: Curves.easeOut,
              style: (textTheme.labelMedium ?? const TextStyle()).copyWith(
                color: labelColor,
                fontWeight: FontWeight.w600,
              ),
              child: Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            MouseRegion(
              onEnter: (_) {
                if (!_isHovered) setState(() => _isHovered = true);
              },
              onExit: (_) {
                if (_isHovered) setState(() => _isHovered = false);
              },
              child: AnimatedContainer(
                duration: animDuration,
                curve: Curves.easeOut,
                height: 56,
                decoration: BoxDecoration(
                  color: fillColor,
                  borderRadius: BorderRadius.circular(AppRadii.input),
                  border: Border.fromBorderSide(borderSide),
                  boxShadow: focusRing,
                ),
                alignment: Alignment.center,
                child: TextField(
                  controller: widget.controller,
                  focusNode: _effectiveFocusNode,
                  enabled: widget.enabled,
                  obscureText: widget.obscureText,
                  keyboardType: widget.keyboardType,
                  textInputAction: widget.textInputAction,
                  autofillHints: widget.autofillHints,
                  style: textTheme.bodyLarge?.copyWith(
                    color: widget.enabled ? tokens.text : tokens.textMuted,
                  ),
                  onChanged: (value) {
                    field.didChange(value);
                    if (_hasBlurredOnce && field.hasError) {
                      field.validate();
                    }
                    widget.onChanged?.call(value);
                  },
                  onSubmitted: widget.onFieldSubmitted,
                  decoration: InputDecoration(
                    hintText: widget.hintText,
                    hintStyle: textTheme.bodyLarge?.copyWith(
                      color: tokens.textMuted,
                    ),
                    filled: false,
                    isDense: true,
                    constraints: const BoxConstraints(minHeight: 56),
                    contentPadding: EdgeInsets.fromLTRB(
                      16,
                      16,
                      widget.suffixIcon != null ? 4 : 16,
                      16,
                    ),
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
            ),
            AnimatedSize(
              duration: reduceMotion
                  ? AppMotion.reducedMotionFade
                  : AppMotion.errorExpandDuration,
              curve: Curves.easeOutCubic,
              alignment: Alignment.topLeft,
              child: AnimatedOpacity(
                opacity: hasError ? 1.0 : 0.0,
                duration: reduceMotion
                    ? AppMotion.reducedMotionFade
                    : AppMotion.errorExpandDuration,
                child: hasError
                    ? Padding(
                        padding: const EdgeInsets.only(top: 6, left: 2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: Icon(
                                Symbols.error_rounded,
                                weight: 500,
                                size: 15,
                                color: tokens.error,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                field.errorText ?? '',
                                style: textTheme.bodySmall?.copyWith(
                                  color: tokens.error,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ],
        );
      },
    );
  }
}

enum AuthSubmitState { idle, loading, success }

/// Solid Primary button following Section VII motion rules:
/// - Full width preserved across idle / loading / success
/// - Hover background transition: 150ms
/// - Press scale: 0.98 (120ms)
/// - Loading: label fades out -> spinner fades in (AnimatedSwitcher 200ms)
/// - Success: drawn checkmark via CustomPainter (500ms)
class AuthSubmitButton extends StatefulWidget {
  final String label;
  final AuthSubmitState state;
  final VoidCallback? onPressed;

  const AuthSubmitButton({
    super.key,
    required this.label,
    required this.state,
    required this.onPressed,
  });

  @override
  State<AuthSubmitButton> createState() => _AuthSubmitButtonState();
}

class _AuthSubmitButtonState extends State<AuthSubmitButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _checkCtrl;
  bool _hovered = false;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _checkCtrl = AnimationController(
      vsync: this,
      duration: AppMotion.successCheckDuration,
    );
  }

  @override
  void didUpdateWidget(covariant AuthSubmitButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state == AuthSubmitState.success &&
        oldWidget.state != AuthSubmitState.success) {
      if (AppMotion.reduceMotion(context)) {
        _checkCtrl.value = 1.0;
      } else {
        _checkCtrl.forward(from: 0.0);
      }
    } else if (widget.state != AuthSubmitState.success &&
        oldWidget.state == AuthSubmitState.success) {
      _checkCtrl.reset();
    }
  }

  @override
  void dispose() {
    _checkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final bool isIdle = widget.state == AuthSubmitState.idle;
    final bool enabled = isIdle && widget.onPressed != null;

    final Color bgColor = switch (widget.state) {
      AuthSubmitState.success => tokens.success,
      AuthSubmitState.loading => tokens.primary,
      AuthSubmitState.idle => !enabled
          ? tokens.surfaceSubtle
          : _pressed
              ? tokens.primaryPressed
              : _hovered
                  ? tokens.primaryHover
                  : tokens.primary,
    };

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: MouseRegion(
        cursor:
            enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: GestureDetector(
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
          child: AnimatedScale(
            scale: (!reduceMotion && _pressed && enabled)
                ? AppMotion.buttonPressScale
                : 1.0,
            duration: reduceMotion
                ? AppMotion.reducedMotionFade
                : AppMotion.buttonPressDuration,
            curve: Curves.easeOut,
            child: AnimatedContainer(
              duration: reduceMotion
                  ? AppMotion.reducedMotionFade
                  : AppMotion.buttonHoverDuration,
              curve: Curves.easeOut,
              width: double.infinity,
              height: 56,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(AppRadii.button),
                boxShadow: enabled || !isIdle
                    ? AppShadows.e1
                    : const <BoxShadow>[],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: enabled ? widget.onPressed : null,
                  borderRadius: BorderRadius.circular(AppRadii.button),
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: reduceMotion
                          ? AppMotion.reducedMotionFade
                          : AppMotion.submitSwitchDuration,
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      child: switch (widget.state) {
                        AuthSubmitState.idle => Text(
                            widget.label,
                            key: ValueKey<String>('idle_${widget.label}'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelLarge?.copyWith(
                              color: enabled
                                  ? tokens.onPrimary
                                  : tokens.textMuted,
                            ),
                          ),
                        AuthSubmitState.loading => SizedBox(
                            key: const ValueKey<String>('loading'),
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                tokens.onPrimary,
                              ),
                            ),
                          ),
                        AuthSubmitState.success => SizedBox(
                            key: const ValueKey<String>('success'),
                            width: 26,
                            height: 26,
                            child: AnimatedBuilder(
                              animation: _checkCtrl,
                              builder: (_, _) => CustomPaint(
                                painter: _DrawnCheckPainter(
                                  progress: Curves.easeOutCubic
                                      .transform(_checkCtrl.value),
                                  color: tokens.onPrimary,
                                ),
                              ),
                            ),
                          ),
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DrawnCheckPainter extends CustomPainter {
  final double progress;
  final Color color;
  const _DrawnCheckPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final Offset p1 = Offset(size.width * 0.18, size.height * 0.54);
    final Offset p2 = Offset(size.width * 0.42, size.height * 0.78);
    final Offset p3 = Offset(size.width * 0.84, size.height * 0.28);

    final Path path = Path()..moveTo(p1.dx, p1.dy);
    if (progress < 0.42) {
      final double t = progress / 0.42;
      path.lineTo(
        p1.dx + (p2.dx - p1.dx) * t,
        p1.dy + (p2.dy - p1.dy) * t,
      );
    } else {
      path.lineTo(p2.dx, p2.dy);
      final double t = ((progress - 0.42) / 0.58).clamp(0.0, 1.0);
      path.lineTo(
        p2.dx + (p3.dx - p2.dx) * t,
        p2.dy + (p3.dy - p2.dy) * t,
      );
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _DrawnCheckPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}

/// Top inline error / info banner with smooth AnimatedSize + FadeTransition.
class AuthInlineBanner extends StatelessWidget {
  final String? message;
  final bool isInfo;

  const AuthInlineBanner({
    super.key,
    required this.message,
    this.isInfo = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final bool visible = message != null && message!.trim().isNotEmpty;

    final Color accent = isInfo ? tokens.info : tokens.error;
    final Color bg = isInfo ? tokens.infoSoft : tokens.errorSoft;

    return AnimatedSize(
      duration: reduceMotion
          ? AppMotion.reducedMotionFade
          : AppMotion.errorExpandDuration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedOpacity(
        opacity: visible ? 1.0 : 0.0,
        duration: reduceMotion
            ? AppMotion.reducedMotionFade
            : AppMotion.errorExpandDuration,
        child: visible
            ? Container(
                margin: const EdgeInsets.only(bottom: AppSpacing.s20),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(AppRadii.input),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.30),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        isInfo ? Symbols.info_rounded : Symbols.error_rounded,
                        weight: 500,
                        size: 18,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        message!,
                        style: textTheme.bodyMedium?.copyWith(
                          color: isInfo ? tokens.text : tokens.error,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : const SizedBox.shrink(),
      ),
    );
  }
}

/// Horizontal shake animation wrapper for form failure feedback (3 cycles, 360ms).
class AuthShakeWrapper extends StatelessWidget {
  final Animation<double> animation;
  final Widget child;

  const AuthShakeWrapper({
    super.key,
    required this.animation,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduceMotion(context)) return child;

    return AnimatedBuilder(
      animation: animation,
      builder: (_, child) {
        final double t = animation.value;
        final double dx = (t <= 0 || t >= 1)
            ? 0.0
            : math.sin(t * math.pi * 2 * AppMotion.errorShakeOscillations) *
                8.0 *
                (1.0 - t);
        return Transform.translate(
          offset: Offset(dx, 0),
          child: child,
        );
      },
      child: child,
    );
  }
}

/// Tokenized 1.2s skeleton shimmer placeholder for data-loading regions.
class SkeletonShimmer extends StatefulWidget {
  final double width;
  final double height;
  final BorderRadius borderRadius;

  const SkeletonShimmer({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(AppRadii.input)),
  });

  @override
  State<SkeletonShimmer> createState() => _SkeletonShimmerState();
}

class _SkeletonShimmerState extends State<SkeletonShimmer>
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
    if (AppMotion.reduceMotion(context)) {
      _ctrl.stop();
      _ctrl.value = 0.5;
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat();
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
              borderRadius: widget.borderRadius,
              gradient: LinearGradient(
                begin: Alignment(slide - 1.0, -0.1),
                end: Alignment(slide, 0.1),
                colors: <Color>[
                  tokens.surfaceSubtle,
                  tokens.surface,
                  tokens.surfaceSubtle,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}