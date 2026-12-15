import 'dart:async';
import 'package:flutter/widgets.dart';

/// High-level reactive states sent by auth forms to the illustration stage.
enum AuthIllustrationState {
  idle,
  typing,
  passwordHidden,
  success,
  error,
}

/// Decoupled [ValueNotifier] controller so auth forms only emit states
/// without knowing whether the underlying asset is Rive, Lottie, or static.
class AuthIllustrationController extends ValueNotifier<AuthIllustrationState> {
  Timer? _resetTimer;

  AuthIllustrationController([super.value = AuthIllustrationState.idle]);

  void setIdle() => _update(AuthIllustrationState.idle);

  void setTyping() => _update(AuthIllustrationState.typing);

  void setPasswordHidden(bool hidden) {
    _update(
      hidden
          ? AuthIllustrationState.passwordHidden
          : AuthIllustrationState.typing,
    );
  }

  void triggerSuccess() {
    _resetTimer?.cancel();
    value = AuthIllustrationState.success;
  }

  void triggerError() {
    _resetTimer?.cancel();
    value = AuthIllustrationState.error;
    _resetTimer = Timer(const Duration(milliseconds: 1100), () {
      if (value == AuthIllustrationState.error) {
        value = AuthIllustrationState.idle;
      }
    });
  }

  void _update(AuthIllustrationState next) {
    if (value == AuthIllustrationState.success) return;
    _resetTimer?.cancel();
    if (value != next) {
      value = next;
    }
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }
}

/// Exposes the shared [AuthIllustrationController] hosted in [AuthScaffold].
class AuthIllustrationScope
    extends InheritedNotifier<AuthIllustrationController> {
  const AuthIllustrationScope({
    super.key,
    required AuthIllustrationController controller,
    required super.child,
  }) : super(notifier: controller);

  static AuthIllustrationController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AuthIllustrationScope>()
        ?.notifier;
  }
}