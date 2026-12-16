import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/motion.dart';
import '../../../core/theme/app_tokens.dart';
import 'widgets/auth_illustration_controller.dart';
import 'widgets/auth_widgets.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with SingleTickerProviderStateMixin {
  static const List<String> _knownProgrammes = <String>[
    'Computer Science',
    'Software Engineering',
    'Data Science',
    'Artificial Intelligence',
    'Cybersecurity',
    'Information Technology',
    'Information Systems',
    'Business Analytics',
    'Electrical Engineering',
    'Mechanical Engineering',
    'Digital Media',
    'Mathematics',
  ];

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _major = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();

  final _nameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _majorFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();

  late final AnimationController _shakeCtrl;

  User? _createdUser;
  bool _saving = false;
  AuthSubmitState _submitState = AuthSubmitState.idle;
  bool _fadingOut = false;
  bool _showPassword = false;
  bool _showConfirmation = false;
  String? _error;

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
    _name.dispose();
    _email.dispose();
    _major.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    _nameFocus.dispose();
    _emailFocus.dispose();
    _majorFocus.dispose();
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

  /// 0 (empty) .. 4 (Weak / Fair / Good / Strong)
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

  String? _required(String? value) {
    return (value ?? '').trim().isEmpty ? 'This field is required.' : null;
  }

  void _onTextFocusChanged(bool focused) {
    final illustration = AuthIllustrationScope.maybeOf(context);
    if (focused) {
      illustration?.setTyping();
    } else if (!_nameFocus.hasFocus &&
        !_majorFocus.hasFocus &&
        !_emailFocus.hasFocus &&
        !_passwordFocus.hasFocus &&
        !_confirmFocus.hasFocus) {
      illustration?.setIdle();
    }
  }

  void _triggerErrorVisuals(String message) {
    setState(() {
      _error = message;
      _submitState = AuthSubmitState.idle;
    });
    if (!AppMotion.reduceMotion(context)) {
      _shakeCtrl.forward(from: 0.0);
    }
    AuthIllustrationScope.maybeOf(context)?.triggerError();
  }

  Future<void> _register() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) {
      if (!AppMotion.reduceMotion(context)) {
        _shakeCtrl.forward(from: 0.0);
      }
      AuthIllustrationScope.maybeOf(context)?.triggerError();
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _submitState = AuthSubmitState.loading;
      _error = null;
    });

    final name = _name.text.trim();
    final email = _email.text.trim();
    final major = _major.text.trim();
    final password = _password.text;

    try {
      var user = _createdUser;
      if (user == null) {
        final credential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: password);
        user = credential.user!;
        _createdUser = user;
      }

      final currentUser = user;
      await currentUser.updateDisplayName(name);

      final profile = FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid);
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final existing = await transaction.get(profile);
        if (existing.exists) return;

        transaction.set(profile, {
          'displayName': name,
          'email': currentUser.email ?? email,
          'major': major,
          'role': 'student',
          'createdAt': FieldValue.serverTimestamp(),
        });
      });

      if (!mounted) return;
      setState(() => _submitState = AuthSubmitState.success);
      AuthIllustrationScope.maybeOf(context)?.triggerSuccess();

      if (!AppMotion.reduceMotion(context)) {
        await Future<void>.delayed(const Duration(milliseconds: 380));
        if (!mounted) return;
        setState(() => _fadingOut = true);
        await Future<void>.delayed(const Duration(milliseconds: 180));
      }
      if (mounted) context.go('/lobby');
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      final message = switch (error.code) {
        'email-already-in-use' => 'This email already has an account.',
        'invalid-email' => 'Enter a valid email address.',
        'weak-password' => 'Choose a stronger password.',
        'operation-not-allowed' => 'Email registration is unavailable.',
        _ => 'Could not create your account. Please try again.',
      };
      _triggerErrorVisuals(message);
    } on FirebaseException {
      if (!mounted) return;
      _triggerErrorVisuals(
        'Your account was created, but your profile could not be saved. '
        'Tap Retry profile save.',
      );
    } finally {
      if (mounted && _submitState != AuthSubmitState.success) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final bool accountCreated = _createdUser != null;
    final bool inputsEnabled =
        !_saving && _submitState == AuthSubmitState.idle;
    final illustration = AuthIllustrationScope.maybeOf(context);

    final Widget formBody = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: LayoutBuilder(
        builder: (context, formConstraints) {
          final bool sideBySide = formConstraints.maxWidth >= 500;

          final Widget nameField = AuthTextField(
            controller: _name,
            focusNode: _nameFocus,
            enabled: inputsEnabled,
            label: 'Display name',
            hintText: 'Alex Tan',
            autofillHints: const <String>[AutofillHints.name],
            textInputAction: TextInputAction.next,
            onFocusChanged: _onTextFocusChanged,
            onFieldSubmitted: (_) => _majorFocus.requestFocus(),
            validator: _required,
          );

          final Widget programmeField = _buildProgrammeAutocomplete(
            enabled: inputsEnabled,
            nextFocus: _emailFocus,
          );

          final Widget emailField = AuthTextField(
            controller: _email,
            focusNode: _emailFocus,
            enabled: inputsEnabled && !accountCreated,
            label: 'Email',
            hintText: 'name@school.edu',
            autofillHints: const <String>[AutofillHints.email],
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            onFocusChanged: _onTextFocusChanged,
            onFieldSubmitted: (_) {
              if (!accountCreated) {
                _passwordFocus.requestFocus();
              } else {
                _register();
              }
            },
            validator: (value) {
              final email = value?.trim() ?? '';
              if (email.isEmpty) return 'Enter your email.';
              if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
                return 'Enter a valid email address.';
              }
              return null;
            },
          );

          final List<Widget> items = <Widget>[
            // Top-left back arrow on its own row (48x48 touch target)
            Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                button: true,
                label: 'Back to sign in',
                child: IconButton(
                  tooltip: 'Back to sign in',
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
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
              'Create your account',
              style: textTheme.headlineLarge?.copyWith(
                color: tokens.text,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.s4),

            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Already have an account? ',
                  style: textTheme.bodyLarge?.copyWith(
                    color: tokens.textSecondary,
                  ),
                ),
                InkWell(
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
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Align(
                        widthFactor: 1,
                        alignment: Alignment.center,
                        child: Text(
                          'Sign in',
                          style: textTheme.bodyLarge?.copyWith(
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
            const SizedBox(height: AppSpacing.s20),

            AuthInlineBanner(message: _error),

            if (sideBySide) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: nameField),
                  const SizedBox(width: AppSpacing.s16),
                  Expanded(child: programmeField),
                ],
              ),
              const SizedBox(height: AppSpacing.s16),
              emailField,
            ] else ...[
              nameField,
              const SizedBox(height: AppSpacing.s16),
              programmeField,
              const SizedBox(height: AppSpacing.s16),
              emailField,
            ],

            if (!accountCreated) ...[
              const SizedBox(height: AppSpacing.s16),
              AuthTextField(
                controller: _password,
                focusNode: _passwordFocus,
                enabled: inputsEnabled,
                label: 'Password',
                hintText: 'Create a password',
                obscureText: !_showPassword,
                autofillHints: const <String>[AutofillHints.newPassword],
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {}),
                onFocusChanged: (focused) {
                  if (focused) {
                    illustration?.setPasswordHidden(!_showPassword);
                  } else if (!_confirmFocus.hasFocus) {
                    _onTextFocusChanged(false);
                  }
                },
                onFieldSubmitted: (_) => _confirmFocus.requestFocus(),
                validator: (value) => (value ?? '').length < 6
                    ? 'Use at least 6 characters.'
                    : null,
                suffixIcon: _visibilityToggle(
                  label: 'password',
                  visible: _showPassword,
                  enabled: inputsEnabled,
                  onToggle: () {
                    setState(() => _showPassword = !_showPassword);
                    if (_passwordFocus.hasFocus) {
                      illustration?.setPasswordHidden(!_showPassword);
                    }
                  },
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
                        child: _buildPasswordStrengthSection(
                          tokens,
                          textTheme,
                          reduceMotion,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: AppSpacing.s16),

              AuthTextField(
                controller: _confirmPassword,
                focusNode: _confirmFocus,
                enabled: inputsEnabled,
                label: 'Confirm password',
                hintText: 'Re-enter your password',
                obscureText: !_showConfirmation,
                autofillHints: const <String>[AutofillHints.newPassword],
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
                onFocusChanged: (focused) {
                  if (focused) {
                    illustration?.setPasswordHidden(!_showConfirmation);
                  } else if (!_passwordFocus.hasFocus) {
                    _onTextFocusChanged(false);
                  }
                },
                onFieldSubmitted: (_) {
                  if (inputsEnabled) _register();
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
                              key: const ValueKey<String>('match_ok'),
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
                              key: ValueKey<String>('match_no'),
                            ),
                    ),
                    _visibilityToggle(
                      label: 'password confirmation',
                      visible: _showConfirmation,
                      enabled: inputsEnabled,
                      onToggle: () {
                        setState(
                          () => _showConfirmation = !_showConfirmation,
                        );
                        if (_confirmFocus.hasFocus) {
                          illustration?.setPasswordHidden(!_showConfirmation);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: AppSpacing.s24),

            AuthSubmitButton(
              label: accountCreated ? 'Retry profile save' : 'Create account',
              state: _submitState,
              onPressed: inputsEnabled ? _register : null,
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
          );
        },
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

  Widget _buildProgrammeAutocomplete({
    required bool enabled,
    required FocusNode nextFocus,
  }) {
    final tokens = context.tokens;
    final textTheme = Theme.of(context).textTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        return RawAutocomplete<String>(
          textEditingController: _major,
          focusNode: _majorFocus,
          optionsBuilder: (TextEditingValue value) {
            final query = value.text.trim().toLowerCase();
            if (query.isEmpty) return _knownProgrammes;
            return _knownProgrammes.where(
              (item) => item.toLowerCase().contains(query),
            );
          },
          onSelected: (selection) {
            _major.text = selection;
            nextFocus.requestFocus();
          },
          fieldViewBuilder:
              (context, textController, focusNode, onFieldSubmitted) {
            return AuthTextField(
              controller: textController,
              focusNode: focusNode,
              enabled: enabled,
              label: 'Programme / Major',
              hintText: 'Select programme',
              textInputAction: TextInputAction.next,
              onFocusChanged: _onTextFocusChanged,
              onFieldSubmitted: (_) {
                onFieldSubmitted();
                nextFocus.requestFocus();
              },
              validator: _required,
              suffixIcon: Icon(
                Symbols.keyboard_arrow_down_rounded,
                weight: 500,
                size: 20,
                color: tokens.textMuted,
              ),
            );
          },
          optionsViewBuilder: (context, onSelected, options) {
            final List<String> items = options.toList();
            if (items.isEmpty) return const SizedBox.shrink();

            return Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Material(
                  color: tokens.surface,
                  borderRadius: BorderRadius.circular(AppRadii.input),
                  child: Container(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth,
                      maxHeight: 220,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.surface,
                      borderRadius: BorderRadius.circular(AppRadii.input),
                      border: Border.all(color: tokens.border),
                      boxShadow: AppShadows.e2,
                    ),
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        color: tokens.border,
                      ),
                      itemBuilder: (context, index) {
                        final option = items[index];
                        return InkWell(
                          onTap: () => onSelected(option),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  option,
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: tokens.text,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPasswordStrengthSection(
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
            _RuleCheckItem(label: '8+ chars', satisfied: _hasMinLength),
            _RuleCheckItem(label: 'Number', satisfied: _hasDigit),
            _RuleCheckItem(label: 'Letter', satisfied: _hasLetter),
          ],
        ),
      ],
    );
  }

  Widget _visibilityToggle({
    required String label,
    required bool visible,
    required bool enabled,
    required VoidCallback onToggle,
  }) {
    final tokens = context.tokens;
    return Semantics(
      button: true,
      label: visible ? 'Hide $label' : 'Show $label',
      child: IconButton(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        tooltip: visible ? 'Hide $label' : 'Show $label',
        onPressed: enabled ? onToggle : null,
        icon: Icon(
          visible
              ? Symbols.visibility_off_rounded
              : Symbols.visibility_rounded,
          weight: 500,
          size: 20,
          color: tokens.textSecondary,
        ),
      ),
    );
  }
}

class _RuleCheckItem extends StatelessWidget {
  final String label;
  final bool satisfied;

  const _RuleCheckItem({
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