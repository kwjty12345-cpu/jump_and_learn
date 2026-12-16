import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/motion.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/arcade_widgets.dart';

/// Auth form field built directly on Neo-Arcade [ArcadeInput]:
/// External label above + 2px `line` -> 2px `outline` + 4px `primaryRing` on focus.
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
    if (_isFocused != focused) setState(() => _isFocused = focused);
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

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedDefaultTextStyle(
              duration: animDuration,
              style: (textTheme.labelMedium ?? const TextStyle()).copyWith(
                color: labelColor,
                fontWeight: FontWeight.w700,
              ),
              child: Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
            ArcadeInput(
              controller: widget.controller,
              focusNode: _effectiveFocusNode,
              enabled: widget.enabled,
              hintText: widget.hintText,
              obscureText: widget.obscureText,
              keyboardType: widget.keyboardType,
              textInputAction: widget.textInputAction,
              autofillHints: widget.autofillHints,
              suffixIcon: widget.suffixIcon,
              hasError: hasError,
              height: 54,
              onChanged: (value) {
                field.didChange(value);
                if (_hasBlurredOnce && field.hasError) {
                  field.validate();
                }
                widget.onChanged?.call(value);
              },
              onSubmitted: widget.onFieldSubmitted,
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
                                weight: 600,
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
                                  fontWeight: FontWeight.w600,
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

/// Neo-Arcade primary submit button wrapping [ArcadeButton].
class AuthSubmitButton extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return ArcadeButton(
      label: label,
      height: 56,
      variant: ArcadeButtonVariant.primary,
      loading: state == AuthSubmitState.loading,
      success: state == AuthSubmitState.success,
      onPressed: state == AuthSubmitState.idle ? onPressed : null,
    );
  }
}

/// Top inline error / info banner.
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
    final Color bg = isInfo ? tokens.skySoft : tokens.tomatoSoft;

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
            ? Semantics(
                liveRegion: true,
                child: Container(
                  margin: const EdgeInsets.only(bottom: AppSpacing.s20),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(AppRadii.input),
                    border: Border.all(color: accent, width: 2.0),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Icon(
                          isInfo ? Symbols.info_rounded : Symbols.error_rounded,
                          weight: 600,
                          size: 18,
                          color: accent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          message!,
                          style: textTheme.bodySmall?.copyWith(
                            color: isInfo ? tokens.text : tokens.error,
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
    );
  }
}

/// Horizontal shake wrapper for auth failure feedback (3 cycles, 360ms).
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