import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import 'widgets/auth_illustration_controller.dart';
import 'widgets/auth_widgets.dart';

class ForgotPasswordScreen extends StatefulWidget {
  /// Optional callback hook for future backend integration (e.g. sendPasswordResetEmail).
  final Future<void> Function(String email)? onSendResetLink;

  const ForgotPasswordScreen({
    super.key,
    this.onSendResetLink,
  });

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _emailFocus = FocusNode();

  late final AnimationController _shakeCtrl;

  bool _isSubmitting = false;
  AuthSubmitState _submitState = AuthSubmitState.idle;
  bool _sentSuccess = false;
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
    _emailController.dispose();
    _emailFocus.dispose();
    super.dispose();
  }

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
      final email = _emailController.text.trim();
      if (widget.onSendResetLink != null) {
        await widget.onSendResetLink!(email);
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
        _sentSuccess = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _submitState = AuthSubmitState.idle;
        _errorMessage = 'Could not send reset link. Please try again.';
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
        child: _sentSuccess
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
        'Forgot password?',
        style: textTheme.headlineLarge?.copyWith(
          color: tokens.text,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: AppSpacing.s8),
      Text(
        'Enter your school email and we will send you a link to reset your password.',
        style: textTheme.bodyLarge?.copyWith(
          color: tokens.textSecondary,
        ),
      ),
      const SizedBox(height: AppSpacing.s32),

      AuthInlineBanner(message: _errorMessage),

      AuthTextField(
        controller: _emailController,
        focusNode: _emailFocus,
        enabled: inputsEnabled,
        label: 'Email',
        hintText: 'name@school.edu',
        autofillHints: const <String>[AutofillHints.email],
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.done,
        onFocusChanged: (focused) {
          if (focused) {
            illustration?.setTyping();
          } else {
            illustration?.setIdle();
          }
        },
        onFieldSubmitted: (_) {
          if (inputsEnabled) _submit();
        },
        validator: (value) {
          final email = value?.trim() ?? '';
          if (email.isEmpty) return 'Enter your email.';
          if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
            return 'Enter a valid email address.';
          }
          return null;
        },
      ),
      const SizedBox(height: AppSpacing.s24),

      AuthSubmitButton(
        label: 'Send reset link',
        state: _submitState,
        onPressed: inputsEnabled ? _submit : null,
      ),
      const SizedBox(height: AppSpacing.s20),

      Center(
        child: InkWell(
          onTap: inputsEnabled
              ? () {
                  illustration?.setIdle();
                  context.go('/login');
                }
              : null,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Align(
                widthFactor: 1,
                alignment: Alignment.center,
                child: Text(
                  'Back to sign in',
                  style: textTheme.bodyMedium?.copyWith(
                    color: tokens.primaryText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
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
      key: const ValueKey<String>('forgot_form'),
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

  Widget _buildSuccessView(
    AppTokens tokens,
    TextTheme textTheme,
    AuthIllustrationController? illustration,
  ) {
    final String sentEmail = _emailController.text.trim();

    return Column(
      key: const ValueKey<String>('forgot_success'),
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
              Symbols.mark_email_read_rounded,
              weight: 500,
              size: 28,
              color: tokens.success,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s20),

        Text(
          'Check your email',
          style: textTheme.headlineLarge?.copyWith(
            color: tokens.text,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          'We sent password reset instructions to $sentEmail.',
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
        const SizedBox(height: AppSpacing.s12),

        SizedBox(
          width: double.infinity,
          height: 48,
          child: TextButton(
            onPressed: () {
              illustration?.setIdle();
              setState(() => _sentSuccess = false);
            },
            style: AppButtonStyles.ghost(tokens, size: AppButtonSize.medium),
            child: const Text('Try a different email'),
          ),
        ),
      ],
    );
  }
}