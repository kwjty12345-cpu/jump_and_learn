import 'package:flutter/material.dart';
import 'package:rive/rive.dart' as rive;

import '../../../../core/motion.dart';
import '../../../../core/theme/app_tokens.dart';
import 'auth_illustration_controller.dart';

/// Adapts the existing `assets/animations/jump_mascot.riv` onto the flat `sun`
/// Neo-Arcade panel, recoloring purple/pink/blue fills to `ink`, `primary`, and
/// `surface`, with reduced-motion snapshot and silent fallback.
class JumpMascotWidget extends StatefulWidget {
  static const String assetPath = 'assets/animations/jump_mascot.riv';

  final AuthIllustrationController? controller;

  const JumpMascotWidget({
    super.key,
    this.controller,
  });

  @override
  State<JumpMascotWidget> createState() => _JumpMascotWidgetState();
}

class _JumpMascotWidgetState extends State<JumpMascotWidget>
    with WidgetsBindingObserver {
  rive.Artboard? _artboard;
  final List<rive.RiveAnimationController<dynamic>> _riveControllers =
      <rive.RiveAnimationController<dynamic>>[];

  rive.SMIBool? _smIsTyping;
  rive.SMIBool? _smIsPasswordHidden;
  rive.SMIBool? _smIsPeeking;
  rive.SMITrigger? _smSuccessTrigger;
  rive.SMIBool? _smSuccessBool;
  rive.SMITrigger? _smErrorTrigger;
  rive.SMIBool? _smErrorBool;

  bool _isReady = false;
  bool _loadFailed = false;
  bool _appPaused = false;
  bool _recoloredOnce = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller?.addListener(_onIllustrationStateChanged);
    _loadRiveAsset();
  }

  Future<void> _loadRiveAsset() async {
    try {
      final rive.RiveFile file =
          await rive.RiveFile.asset(JumpMascotWidget.assetPath);
      final rive.Artboard artboard = file.mainArtboard.instance();

      final List<rive.RiveAnimationController<dynamic>> attached =
          <rive.RiveAnimationController<dynamic>>[];

      if (artboard.stateMachines.isNotEmpty) {
        final rive.StateMachineController? sm =
            rive.StateMachineController.fromArtboard(
          artboard,
          artboard.stateMachines.first.name,
        );
        if (sm != null) {
          attached.add(sm);
          _bindStateMachineInputs(sm);
        }
      }

      final List<rive.LinearAnimation> linearAnims =
          artboard.animations.whereType<rive.LinearAnimation>().toList();

      if (attached.isEmpty && linearAnims.isNotEmpty) {
        final rive.LinearAnimation? appearing =
            _findAnimByName(linearAnims, 'appearing');
        final rive.LinearAnimation? floating =
            _findAnimByName(linearAnims, 'floating');

        if (appearing != null && floating != null) {
          attached.add(rive.SimpleAnimation(appearing.name));
          attached.add(rive.SimpleAnimation(floating.name));
        } else {
          final rive.LinearAnimation primary = linearAnims.firstWhere(
            (a) => a.loop == rive.Loop.loop || a.loop == rive.Loop.pingPong,
            orElse: () => linearAnims.first,
          );
          attached.add(rive.SimpleAnimation(primary.name));
        }
      }

      if (attached.isEmpty) {
        if (!mounted) return;
        setState(() => _loadFailed = true);
        return;
      }

      for (final controller in attached) {
        artboard.addController(controller);
      }

      artboard.advance(0.016, nested: true);

      if (!mounted) {
        for (final controller in attached) {
          controller.dispose();
        }
        return;
      }

      _disposeRiveControllers();
      _riveControllers.addAll(attached);
      _artboard = artboard;
      _recoloredOnce = false;

      _applyNeoArcadeRecoloring();
      _pushStateToRive();

      setState(() {
        _isReady = true;
        _loadFailed = false;
      });
      _syncPlayback();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _artboard = null;
        _loadFailed = true;
      });
    }
  }

  void _bindStateMachineInputs(rive.StateMachineController sm) {
    _smIsTyping = null;
    _smIsPasswordHidden = null;
    _smIsPeeking = null;
    _smSuccessTrigger = null;
    _smSuccessBool = null;
    _smErrorTrigger = null;
    _smErrorBool = null;

    for (final rive.SMIInput<dynamic> input in sm.inputs) {
      switch (input.name) {
        case 'isTyping':
          if (input is rive.SMIBool) _smIsTyping = input;
        case 'isPasswordHidden':
          if (input is rive.SMIBool) _smIsPasswordHidden = input;
        case 'isPeeking':
          if (input is rive.SMIBool) _smIsPeeking = input;
        case 'isSuccess':
          if (input is rive.SMITrigger) {
            _smSuccessTrigger = input;
          } else if (input is rive.SMIBool) {
            _smSuccessBool = input;
          }
        case 'isError':
          if (input is rive.SMITrigger) {
            _smErrorTrigger = input;
          } else if (input is rive.SMIBool) {
            _smErrorBool = input;
          }
      }
    }
  }

  /// Recolors purple/pink/indigo fills to Neo-Arcade (`ink` / `primary` / `surface`).
  void _applyNeoArcadeRecoloring() {
    final rive.Artboard? artboard = _artboard;
    if (artboard == null || _recoloredOnce || !mounted) return;
    _recoloredOnce = true;

    final AppTokens tokens = context.tokens;

    artboard.forEachComponent((component) {
      if (component is rive.Fill) {
        final Color c = component.paint.color;
        if (c.a <= 0.01) return;

        final HSLColor hsl = HSLColor.fromColor(c);
        final bool isPurplePinkOrIndigo =
            hsl.saturation > 0.14 && hsl.hue >= 220.0 && hsl.hue <= 355.0;

        if (isPurplePinkOrIndigo) {
          final Color mapped = hsl.lightness > 0.78
              ? tokens.surface
              : hsl.lightness >= 0.42
                  ? tokens.primary
                  : tokens.ink;
          component.paint.color = mapped.withValues(alpha: c.a);
        }
      }
    });
  }

  rive.LinearAnimation? _findAnimByName(
    List<rive.LinearAnimation> list,
    String targetLower,
  ) {
    for (final anim in list) {
      if (anim.name.trim().toLowerCase() == targetLower) {
        return anim;
      }
    }
    return null;
  }

  void _disposeRiveControllers() {
    for (final controller in _riveControllers) {
      controller.dispose();
    }
    _riveControllers.clear();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _applyNeoArcadeRecoloring();
    _syncPlayback();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appPaused = state != AppLifecycleState.resumed;
    _syncPlayback();
  }

  @override
  void didUpdateWidget(covariant JumpMascotWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onIllustrationStateChanged);
      widget.controller?.addListener(_onIllustrationStateChanged);
      _pushStateToRive();
    }
  }

  void _onIllustrationStateChanged() => _pushStateToRive();

  void _pushStateToRive() {
    final AuthIllustrationState state =
        widget.controller?.value ?? AuthIllustrationState.idle;

    _smIsTyping?.value = state == AuthIllustrationState.typing;
    _smIsPasswordHidden?.value = state == AuthIllustrationState.passwordHidden;
    _smIsPeeking?.value = state == AuthIllustrationState.typing;
    _smSuccessBool?.value = state == AuthIllustrationState.success;
    _smErrorBool?.value = state == AuthIllustrationState.error;

    if (state == AuthIllustrationState.success) {
      _smSuccessTrigger?.fire();
    } else if (state == AuthIllustrationState.error) {
      _smErrorTrigger?.fire();
    }
  }

  void _syncPlayback() {
    final bool reduce = AppMotion.reduceMotion(context);
    final bool tickersEnabled = TickerMode.of(context);
    final bool shouldAnimate = !reduce && tickersEnabled && !_appPaused;

    for (final controller in _riveControllers) {
      controller.isActive = shouldAnimate;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller?.removeListener(_onIllustrationStateChanged);
    _disposeRiveControllers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loadFailed) {
      return const SizedBox.shrink();
    }

    final AppTokens tokens = context.tokens;
    final bool reduceMotion = AppMotion.reduceMotion(context);
    final rive.Artboard? artboard = _artboard;

    return IgnorePointer(
      child: Semantics(
        excludeSemantics: true,
        child: RepaintBoundary(
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Clean crisp pedestal circle on the flat sun panel
              FractionallySizedBox(
                widthFactor: 0.80,
                heightFactor: 0.80,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: tokens.sunSoft.withValues(alpha: 0.65),
                    border: Border.all(
                      color: tokens.outline.withValues(alpha: 0.16),
                      width: 2.0,
                    ),
                  ),
                ),
              ),
              AnimatedOpacity(
                opacity: _isReady ? 1.0 : 0.0,
                duration: reduceMotion
                    ? AppMotion.reducedMotionFade
                    : AppMotion.assetFadeInDuration,
                curve: Curves.easeOut,
                child: artboard != null
                    ? rive.Rive(
                        artboard: artboard,
                        fit: BoxFit.contain,
                        antialiasing: true,
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}