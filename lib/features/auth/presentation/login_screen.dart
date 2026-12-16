import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../core/widgets/arcade_widgets.dart';
import '../../../core/motion.dart';
import '../../../core/theme/app_tokens.dart';
import 'widgets/auth_illustration_controller.dart';
import 'widgets/auth_widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  final _formKey = GlobalKey<FormState>();
  late final AnimationController _shakeCtrl;

  bool _showPassword = false;
  bool _rememberMe = true;
  bool _passwordFocused = false;
  bool _capsLockOn = false;

  bool _isSigningIn = false;
  AuthSubmitState _submitState = AuthSubmitState.idle;
  bool _fadingOut = false;
  String? _bannerMessage;

  @override
  void initState() {
    super.initState();
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: AppMotion.errorShakeDuration,
    );
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    _syncCapsLock();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    _shakeCtrl.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  bool _handleHardwareKey(KeyEvent event) {
    _syncCapsLock();
    return false;
  }

  void _syncCapsLock() {
    final bool caps = HardwareKeyboard.instance.lockModesEnabled
        .contains(KeyboardLockMode.capsLock);
    if (caps != _capsLockOn && mounted) {
      setState(() => _capsLockOn = caps);
    }
  }

  void _triggerErrorVisuals(String message) {
    setState(() {
      _bannerMessage = message;
      _submitState = AuthSubmitState.idle;
    });
    if (!AppMotion.reduceMotion(context)) {
      _shakeCtrl.forward(from: 0.0);
    }
    AuthIllustrationScope.maybeOf(context)?.triggerError();
  }

  Future<void> _signIn() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (_isSigningIn) return;
    if (!_formKey.currentState!.validate()) {
      if (!AppMotion.reduceMotion(context)) {
        _shakeCtrl.forward(from: 0.0);
      }
      AuthIllustrationScope.maybeOf(context)?.triggerError();
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSigningIn = true;
      _submitState = AuthSubmitState.loading;
      _bannerMessage = null;
    });

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      // The router chooses the destination after resolving the user's role.
      if (!mounted) return;
      setState(() => _submitState = AuthSubmitState.success);
      AuthIllustrationScope.maybeOf(context)?.triggerSuccess();
      Future<void>.delayed(const Duration(milliseconds: 360), () {
        if (mounted) setState(() => _fadingOut = true);
      });
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;

      // Never expose whether an account exists; unify credential failures.
      final message = switch (error.code) {
        'network-request-failed' =>
          'Check your internet connection and try again.',
        'too-many-requests' => 'Too many attempts. Please try again later.',
        _ => 'Email or password is incorrect',
      };

      _triggerErrorVisuals(message);
    } finally {
      if (mounted && _submitState != AuthSubmitState.success) {
        setState(() => _isSigningIn = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final bool inputsEnabled =
        !_isSigningIn && _submitState == AuthSubmitState.idle;
    final bool showCapsHint = _passwordFocused && _capsLockOn;
    final illustration = AuthIllustrationScope.maybeOf(context);

    final List<Widget> items = <Widget>[
      Text(
        'Jump & Learn',
        style: textTheme.labelMedium?.copyWith(
          color: tokens.primaryText,
          letterSpacing: 0.1,
        ),
      ),
      const SizedBox(height: AppSpacing.s12),
      Text(
        'Welcome back',
        style: textTheme.headlineLarge?.copyWith(
          color: tokens.text,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: AppSpacing.s8),
      Text(
        'Sign in to continue your learning streak.',
        style: textTheme.bodyLarge?.copyWith(
          color: tokens.textSecondary,
        ),
      ),
      const SizedBox(height: AppSpacing.s32),

      AuthInlineBanner(message: _bannerMessage),

      // Email field (label above, no prefix icon)
      AuthTextField(
        controller: _emailController,
        focusNode: _emailFocus,
        enabled: inputsEnabled,
        label: 'Email',
        hintText: 'name@school.edu',
        autofillHints: const <String>[AutofillHints.email],
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        onFocusChanged: (focused) {
          if (focused) {
            illustration?.setTyping();
          } else if (!_passwordFocus.hasFocus) {
            illustration?.setIdle();
          }
        },
        onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
        validator: (value) {
          final email = value?.trim() ?? '';
          if (email.isEmpty) return 'Enter your email.';
          if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
            return 'Enter a valid email address.';
          }
          return null;
        },
      ),
      const SizedBox(height: AppSpacing.s20),

      // Password field (label above, no prefix icon, 48x48 visibility toggle)
      AuthTextField(
        controller: _passwordController,
        focusNode: _passwordFocus,
        enabled: inputsEnabled,
        label: 'Password',
        hintText: 'Enter your password',
        obscureText: !_showPassword,
        autofillHints: const <String>[AutofillHints.password],
        textInputAction: TextInputAction.done,
        onFocusChanged: (focused) {
          setState(() => _passwordFocused = focused);
          if (focused) {
            _syncCapsLock();
            illustration?.setPasswordHidden(!_showPassword);
          } else if (!_emailFocus.hasFocus) {
            illustration?.setIdle();
          }
        },
        onFieldSubmitted: (_) {
          if (inputsEnabled) _signIn();
        },
        validator: (value) =>
            (value ?? '').isEmpty ? 'Enter your password.' : null,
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

      // Caps Lock hint
      AnimatedSize(
        duration: reduceMotion
            ? AppMotion.reducedMotionFade
            : AppMotion.errorExpandDuration,
        curve: Curves.easeOutCubic,
        alignment: Alignment.topLeft,
        child: showCapsHint
            ? Padding(
                padding: const EdgeInsets.only(top: 8, left: 2),
                child: Row(
                  children: [
                    Icon(
                      Symbols.keyboard_capslock_rounded,
                      weight: 500,
                      size: 16,
                      color: tokens.warning,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Caps Lock is on',
                      style: textTheme.bodySmall?.copyWith(
                        color: tokens.warning,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              )
            : const SizedBox.shrink(),
      ),
      const SizedBox(height: AppSpacing.s8),

      // Remember me (flush-left with input box) + Forgot password?
      Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                checked: _rememberMe,
                label: 'Remember me',
                child: InkWell(
                  onTap: inputsEnabled
                      ? () => setState(() => _rememberMe = !_rememberMe)
                      : null,
                  borderRadius: BorderRadius.circular(8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: _rememberMe
                                ? tokens.primary
                                : tokens.surface,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: _rememberMe
                                  ? tokens.primary
                                  : tokens.borderStrong,
                              width: 1.5,
                            ),
                          ),
                          child: _rememberMe
                              ? Icon(
                                  Symbols.check_rounded,
                                  weight: 600,
                                  size: 15,
                                  color: tokens.onPrimary,
                                )
                              : null,
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Remember me',
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              color: tokens.text,
                              fontWeight: FontWeight.w500,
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
          TextButton(
            onPressed: inputsEnabled
                ? () {
                    illustration?.setIdle();
                    context.go('/forgot');
                  }
                : null,
            style: TextButton.styleFrom(
              foregroundColor: tokens.primaryText,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Text(
              'Forgot password?',
              style: textTheme.bodyMedium?.copyWith(
                color: tokens.primaryText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.s20),

      // Solid Primary Sign in button (height 56)
      AuthSubmitButton(
        label: 'Sign in',
        state: _submitState,
        onPressed: inputsEnabled ? _signIn : null,
      ),
      const SizedBox(height: AppSpacing.s20),

      // Centered registration link
      Center(
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'New here? ',
              style: textTheme.bodyMedium?.copyWith(
                color: tokens.textSecondary,
              ),
            ),
            InkWell(
              onTap: inputsEnabled
                  ? () {
                      illustration?.setIdle();
                      context.go('/register');
                    }
                  : null,
              borderRadius: BorderRadius.circular(8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Align(
                    widthFactor: 1,
                    alignment: Alignment.center,
                    child: Text(
                      'Create a student account',
                      style: textTheme.bodyMedium?.copyWith(
                        color: tokens.primaryText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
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

    final Widget formBody = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: AuthShakeWrapper(
        animation: _shakeCtrl,
        child: AnimatedOpacity(
          opacity: _fadingOut ? 0.0 : 1.0,
          duration: reduceMotion
              ? AppMotion.reducedMotionFade
              : const Duration(milliseconds: 240),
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
        ),
      ),
    );

    if (reduceMotion) {
      return formBody.animate().fadeIn(duration: AppMotion.reducedMotionFade);
    }

    return formBody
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
}