import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import 'widgets/auth_illustration_controller.dart';
import 'widgets/auth_widgets.dart';

class ResetPasswordScreen extends StatefulWidget {
  /// Optional callback hook for future backend integration (e.g. confirmPasswordReset).
  final Future<void> Function(String newPassword)? onResetPassword;

  const ResetPasswordScreen({
    super.key,
    this.onResetPassword,
  });

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();

  late final AnimationController _shakeCtrl;

  bool _showPassword = false;
  bool _showConfirm = false;
  bool _isSubmitting = false;
  AuthSubmitState _submitState = AuthSubmitState.idle;
  bool _resetSuccess = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: AppMotion.errorShakeDuration,
    );
  }

  @override
  void dispose() {
    _shakeCtrl.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  bool get _hasMinLength => _password.text.length >= 8;
  bool get _hasDigit => RegExp(r'\d').hasMatch(_password.text);
  bool get _hasLetter => RegExp(r'[A-Za-z]').hasMatch(_password.text);
  bool get _hasExtraComplexity =>
      _password.text.length >= 10 ||
      (RegExp(r'[A-Z]').hasMatch(_password.text) &&
          RegExp(r'[a-z]').hasMatch(_password.text)) ||
      RegExp(r'[^A-Za-z0-9]').hasMatch(_password.text);

  int get _passwordStrengthLevel {
    if (_password.text.isEmpty) return 0;
    int score = 0;
    if (_hasMinLength) score++;
    if (_hasDigit) score++;
    if (_hasLetter) score++;
    if (_hasMinLength && _hasDigit && _hasLetter && _hasExtraComplexity) {
      score++;
    }
    return score.clamp(1, 4);
  }

  bool get _passwordsMatch =>
      _confirmPassword.text.isNotEmpty &&
      _confirmPassword.text == _password.text;

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) {
      if (!AppMotion.reduceMotion(context)) {
        _shakeCtrl.forward(from: 0.0);
      }
      AuthIllustrationScope.maybeOf(context)?.triggerError();
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _submitState = AuthSubmitState.loading;
      _errorMessage = null;
    });

    try {
      if (widget.onResetPassword != null) {
        await widget.onResetPassword!(_password.text);
      } else {
        // UI placeholder simulation (no backend call added)
        await Future<void>.delayed(const Duration(milliseconds: 450));
      }

      if (!mounted) return;
      setState(() => _submitState = AuthSubmitState.success);
      AuthIllustrationScope.maybeOf(context)?.triggerSuccess();

      await Future<void>.delayed(const Duration(milliseconds: 520));
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _submitState = AuthSubmitState.idle;
        _resetSuccess = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _submitState = AuthSubmitState.idle;
        _errorMessage = 'Could not update your password. Please try again.';
      });
      if (!AppMotion.reduceMotion(context)) {
        _shakeCtrl.forward(from: 0.0);
      }
      AuthIllustrationScope.maybeOf(context)?.triggerError();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final illustration = AuthIllustrationScope.maybeOf(context);

    final Widget content = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: AnimatedSwitcher(
        duration: reduceMotion
            ? AppMotion.reducedMotionFade
            : const Duration(milliseconds: 280),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: _resetSuccess
            ? _buildSuccessView(tokens, textTheme, illustration)
            : _buildFormView(tokens, textTheme, reduceMotion, illustration),
      ),
    );

    if (reduceMotion) {
      return content.animate().fadeIn(duration: AppMotion.reducedMotionFade);
    }

    return content
        .animate()
        .fadeIn(
          duration: AppMotion.pageEnterDuration,
          curve: AppMotion.pageEnterCurve,
        )
        .moveY(
          begin: AppMotion.pageEnterOffsetY,
          end: 0,
          duration: AppMotion.pageEnterDuration,
          curve: AppMotion.pageEnterCurve,
        );
  }

  Widget _buildFormView(
    AppTokens tokens,
    TextTheme textTheme,
    bool reduceMotion,
    AuthIllustrationController? illustration,
  ) {
    final bool inputsEnabled =
        !_isSubmitting && _submitState == AuthSubmitState.idle;

    final List<Widget> items = <Widget>[
      Align(
        alignment: Alignment.centerLeft,
        child: Semantics(
          button: true,
          label: 'Back to sign in',
          child: IconButton(
            tooltip: 'Back to sign in',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            padding: EdgeInsets.zero,
            onPressed: inputsEnabled
                ? () {
                    illustration?.setIdle();
                    context.go('/login');
                  }
                : null,
            style: IconButton.styleFrom(
              backgroundColor: tokens.surfaceSubtle,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.button),
              ),
            ),
            icon: Icon(
              Symbols.arrow_back_rounded,
              weight: 500,
              size: 22,
              color: tokens.text,
            ),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.s16),

      Text(
        'Set a new password',
        style: textTheme.headlineLarge?.copyWith(
          color: tokens.text,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: AppSpacing.s8),
      Text(
        'Choose a strong password you have not used before.',
        style: textTheme.bodyLarge?.copyWith(
          color: tokens.textSecondary,
        ),
      ),
      const SizedBox(height: AppSpacing.s32),

      AuthInlineBanner(message: _errorMessage),

      AuthTextField(
        controller: _password,
        focusNode: _passwordFocus,
        enabled: inputsEnabled,
        label: 'New password',
        hintText: 'Create a new password',
        obscureText: !_showPassword,
        autofillHints: const <String>[AutofillHints.newPassword],
        textInputAction: TextInputAction.next,
        onChanged: (_) => setState(() {}),
        onFocusChanged: (focused) {
          if (focused) {
            illustration?.setPasswordHidden(!_showPassword);
          } else if (!_confirmFocus.hasFocus) {
            illustration?.setIdle();
          }
        },
        onFieldSubmitted: (_) => _confirmFocus.requestFocus(),
        validator: (value) =>
            (value ?? '').length < 6 ? 'Use at least 6 characters.' : null,
        suffixIcon: Semantics(
          button: true,
          label: _showPassword ? 'Hide password' : 'Show password',
          child: IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: _showPassword ? 'Hide password' : 'Show password',
            onPressed: inputsEnabled
                ? () {
                    setState(() => _showPassword = !_showPassword);
                    if (_passwordFocus.hasFocus) {
                      illustration?.setPasswordHidden(!_showPassword);
                    }
                  }
                : null,
            icon: Icon(
              _showPassword
                  ? Symbols.visibility_off_rounded
                  : Symbols.visibility_rounded,
              weight: 500,
              size: 20,
              color: tokens.textSecondary,
            ),
          ),
        ),
      ),

      AnimatedSize(
        duration: reduceMotion
            ? AppMotion.reducedMotionFade
            : AppMotion.strengthBarDuration,
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: _password.text.isNotEmpty
            ? Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s12),
                child: _buildStrengthSection(tokens, textTheme, reduceMotion),
              )
            : const SizedBox.shrink(),
      ),
      const SizedBox(height: AppSpacing.s16),

      AuthTextField(
        controller: _confirmPassword,
        focusNode: _confirmFocus,
        enabled: inputsEnabled,
        label: 'Confirm password',
        hintText: 'Re-enter your new password',
        obscureText: !_showConfirm,
        autofillHints: const <String>[AutofillHints.newPassword],
        textInputAction: TextInputAction.done,
        onChanged: (_) => setState(() {}),
        onFocusChanged: (focused) {
          if (focused) {
            illustration?.setPasswordHidden(!_showConfirm);
          } else if (!_passwordFocus.hasFocus) {
            illustration?.setIdle();
          }
        },
        onFieldSubmitted: (_) {
          if (inputsEnabled) _submit();
        },
        validator: (value) =>
            value == _password.text ? null : 'Passwords do not match.',
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSwitcher(
              duration: reduceMotion
                  ? AppMotion.reducedMotionFade
                  : const Duration(milliseconds: 200),
              child: _passwordsMatch
                  ? Padding(
                      key: const ValueKey<String>('reset_match_ok'),
                      padding: const EdgeInsets.only(right: 2),
                      child: Icon(
                        Symbols.check_circle_rounded,
                        weight: 500,
                        fill: 1,
                        color: tokens.success,
                        size: 20,
                      ),
                    )
                  : const SizedBox.shrink(
                      key: ValueKey<String>('reset_match_no'),
                    ),
            ),
            Semantics(
              button: true,
              label: _showConfirm
                  ? 'Hide password confirmation'
                  : 'Show password confirmation',
              child: IconButton(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                tooltip: _showConfirm
                    ? 'Hide password confirmation'
                    : 'Show password confirmation',
                onPressed: inputsEnabled
                    ? () {
                        setState(() => _showConfirm = !_showConfirm);
                        if (_confirmFocus.hasFocus) {
                          illustration?.setPasswordHidden(!_showConfirm);
                        }
                      }
                    : null,
                icon: Icon(
                  _showConfirm
                      ? Symbols.visibility_off_rounded
                      : Symbols.visibility_rounded,
                  weight: 500,
                  size: 20,
                  color: tokens.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.s24),

      AuthSubmitButton(
        label: 'Update password',
        state: _submitState,
        onPressed: inputsEnabled ? _submit : null,
      ),
    ];

    final List<Widget> animatedChildren = reduceMotion
        ? items
        : items
            .animate(interval: AppMotion.staggerInterval)
            .fadeIn(
              duration: const Duration(milliseconds: 300),
              curve: AppMotion.pageEnterCurve,
            )
            .slideY(
              begin: 0.05,
              end: 0,
              duration: const Duration(milliseconds: 300),
              curve: AppMotion.pageEnterCurve,
            );

    return AuthShakeWrapper(
      key: const ValueKey<String>('reset_form'),
      animation: _shakeCtrl,
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: animatedChildren,
          ),
        ),
      ),
    );
  }

  Widget _buildStrengthSection(
    AppTokens tokens,
    TextTheme textTheme,
    bool reduceMotion,
  ) {
    final int level = _passwordStrengthLevel;
    final Duration animDuration = reduceMotion
        ? AppMotion.reducedMotionFade
        : AppMotion.strengthBarDuration;

    final Color activeColor = switch (level) {
      1 => tokens.error,
      2 => tokens.warning,
      3 => tokens.info,
      _ => tokens.success,
    };

    final String label = switch (level) {
      1 => 'Weak',
      2 => 'Fair',
      3 => 'Good',
      _ => 'Strong',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            AnimatedDefaultTextStyle(
              duration: animDuration,
              style: (textTheme.bodySmall ?? const TextStyle()).copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: activeColor,
              ),
              child: Text('Strength: $label'),
            ),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Row(
                children: List<Widget>.generate(4, (index) {
                  final bool filled = index < level;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: index < 3 ? 6 : 0),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        child: Container(
                          height: 6,
                          color: tokens.border,
                          alignment: Alignment.centerLeft,
                          child: AnimatedFractionallySizedBox(
                            duration: animDuration,
                            curve: Curves.easeOutCubic,
                            widthFactor: filled ? 1.0 : 0.0,
                            child: AnimatedContainer(
                              duration: animDuration,
                              height: 6,
                              color: activeColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s8),
        Wrap(
          spacing: AppSpacing.s16,
          runSpacing: 6,
          children: [
            _ResetRuleItem(label: '8+ chars', satisfied: _hasMinLength),
            _ResetRuleItem(label: 'Number', satisfied: _hasDigit),
            _ResetRuleItem(label: 'Letter', satisfied: _hasLetter),
          ],
        ),
      ],
    );
  }

  Widget _buildSuccessView(
    AppTokens tokens,
    TextTheme textTheme,
    AuthIllustrationController? illustration,
  ) {
    return Column(
      key: const ValueKey<String>('reset_success'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: tokens.successSoft,
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            child: Icon(
              Symbols.check_circle_rounded,
              weight: 500,
              fill: 1,
              size: 28,
              color: tokens.success,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s20),

        Text(
          'Password updated',
          style: textTheme.headlineLarge?.copyWith(
            color: tokens.text,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          'Your new password is ready. Sign in with your updated credentials.',
          style: textTheme.bodyLarge?.copyWith(
            color: tokens.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.s32),

        SizedBox(
          width: double.infinity,
          height: 56,
          child: FilledButton(
            onPressed: () {
              illustration?.setIdle();
              context.go('/login');
            },
            style: AppButtonStyles.primary(tokens, size: AppButtonSize.large),
            child: const Text('Back to sign in'),
          ),
        ),
      ],
    );
  }
}

class _ResetRuleItem extends StatelessWidget {
  final String label;
  final bool satisfied;

  const _ResetRuleItem({
    required this.label,
    required this.satisfied,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final Color color = satisfied ? tokens.success : tokens.textSecondary;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          satisfied
              ? Symbols.check_circle_rounded
              : Symbols.radio_button_unchecked_rounded,
          weight: 500,
          fill: satisfied ? 1 : 0,
          size: 15,
          color: color,
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(
            fontSize: 13,
            color: color,
            fontWeight: satisfied ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ],
    );
  }
}