import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../../../core/motion.dart';
import '../../../../core/theme/app_tokens.dart';
import 'auth_illustration_controller.dart';
import 'jump_mascot_widget.dart';

/// Per-page scroll & centering container used inside each auth route so
/// GoRouter's [ShellRoute] Navigator always receives bounded viewport
/// constraints (preventing intrinsic-size crashes with [LayoutBuilder] and
/// web [MouseTracker] hit-test assertions).
class AuthPageScrollContainer extends StatelessWidget {
  final double maxWidth;
  final Widget child;

  const AuthPageScrollContainer({
    super.key,
    required this.maxWidth,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.sizeOf(context).width;
    final EdgeInsets padding = screenWidth >= 1024
        ? const EdgeInsets.symmetric(horizontal: 40, vertical: 32)
        : screenWidth >= 600
            ? const EdgeInsets.fromLTRB(24, 20, 24, 32)
            : const EdgeInsets.all(24);

    return LayoutBuilder(
      builder: (context, constraints) {
        final double minHeight = math.max(
          0.0,
          constraints.maxHeight - padding.vertical,
        );
        return SingleChildScrollView(
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: SizedBox(
                  width: double.infinity,
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Shared responsive layout shell for `/login`, `/register`, `/forgot`, and
/// `/reset-password`.
///
/// Hosts a single [AuthIllustrationController] and [JumpMascotWidget] instance
/// so switching routes keeps the left panel stationary without rebuilding.
class AuthScaffold extends StatefulWidget {
  final Widget child;

  const AuthScaffold({
    super.key,
    required this.child,
  });

  @override
  State<AuthScaffold> createState() => _AuthScaffoldState();
}

class _AuthScaffoldState extends State<AuthScaffold>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final GlobalKey _illustrationKey = GlobalKey();
  late final AnimationController _glowCtrl;
  late final AuthIllustrationController _illustrationController;
  bool _appPaused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _illustrationController = AuthIllustrationController();
    _glowCtrl = AnimationController(
      vsync: this,
      duration: AppMotion.glowDriftDuration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncGlowAnimation();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appPaused = state != AppLifecycleState.resumed;
    _syncGlowAnimation();
  }

  void _syncGlowAnimation() {
    final bool shouldAnimate =
        !AppMotion.reduceMotion(context) && TickerMode.of(context) && !_appPaused;
    if (shouldAnimate) {
      if (!_glowCtrl.isAnimating) {
        _glowCtrl.repeat();
      }
    } else {
      _glowCtrl.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _glowCtrl.dispose();
    _illustrationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final Widget sharedAnimation = JumpMascotWidget(
      key: _illustrationKey,
      controller: _illustrationController,
    );

    return AuthIllustrationScope(
      controller: _illustrationController,
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: tokens.surface,
        body: SizedBox.expand(
          child: ColoredBox(
            color: tokens.surface,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final double width = constraints.maxWidth;
                if (width >= 1024) {
                  return _buildDesktopLayout(sharedAnimation);
                }
                if (width >= 600) {
                  return _buildTabletLayout(sharedAnimation);
                }
                return _buildMobileLayout();
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Desktop (>= 1024): 50% fixed left animation panel + 50% bounded right pane
  Widget _buildDesktopLayout(Widget sharedAnimation) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SafeArea(
            right: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s16),
              child: _AnimationGradientPanel(
                glowController: _glowCtrl,
                borderRadius: AppRadii.panel,
                heightFraction: 0.70,
                child: sharedAnimation,
              ),
            ),
          ),
        ),
        Expanded(
          child: SafeArea(
            left: false,
            child: widget.child,
          ),
        ),
      ],
    );
  }

  /// Tablet (600–1023): 160px gradient animation banner above bounded form pane
  Widget _buildTabletLayout(Widget sharedAnimation) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SizedBox(
                  height: 160,
                  child: _AnimationGradientPanel(
                    glowController: _glowCtrl,
                    borderRadius: 24,
                    heightFraction: 0.84,
                    child: sharedAnimation,
                  ),
                ),
              ),
            ),
          ),
          Expanded(child: widget.child),
        ],
      ),
    );
  }

  /// Mobile (< 600): no banner, no card, full-page bounded surface
  Widget _buildMobileLayout() {
    return SafeArea(child: widget.child);
  }
}

/// Brand gradient panel containing ONLY subtle drifting glows (alpha <= 0.12)
/// and the centered `AspectRatio + FittedBox(contain)` animation.
class _AnimationGradientPanel extends StatelessWidget {
  final AnimationController glowController;
  final double borderRadius;
  final double heightFraction;
  final Widget child;

  const _AnimationGradientPanel({
    required this.glowController,
    required this.borderRadius,
    required this.heightFraction,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final bool reduceMotion = AppMotion.reduceMotion(context);

    return IgnorePointer(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: tokens.panelGradient),
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: AnimatedBuilder(
                  animation: glowController,
                  builder: (_, _) {
                    final double phase =
                        reduceMotion ? 0.0 : glowController.value * math.pi * 2;
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned(
                          top: -80,
                          left: -60,
                          child: Transform.translate(
                            offset: Offset(
                              math.sin(phase) * 22,
                              math.cos(phase) * 16,
                            ),
                            child: _FaintCircleGlow(
                              size: 280,
                              color: tokens.panelGlow,
                              opacity: 0.11,
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: -100,
                          right: -70,
                          child: Transform.translate(
                            offset: Offset(
                              math.cos(phase + 1.4) * 26,
                              math.sin(phase + 0.9) * 18,
                            ),
                            child: _FaintCircleGlow(
                              size: 320,
                              color: tokens.panelGlow,
                              opacity: 0.10,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 90,
                          right: -40,
                          child: Transform.translate(
                            offset: Offset(
                              math.sin(phase + 2.6) * 16,
                              math.cos(phase + 2.0) * 20,
                            ),
                            child: _FaintCircleGlow(
                              size: 200,
                              color: tokens.accentMint,
                              opacity: 0.09,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              LayoutBuilder(
                builder: (context, panelConstraints) {
                  final double maxW = panelConstraints.maxWidth * 0.86;
                  final double maxH = panelConstraints.maxHeight * heightFraction;
                  final double side = math.max(0.0, math.min(maxW, maxH));

                  return Center(
                    child: SizedBox(
                      width: side,
                      height: side,
                      child: AspectRatio(
                        aspectRatio: 1.0,
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: SizedBox(
                            width: 360,
                            height: 360,
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FaintCircleGlow extends StatelessWidget {
  final double size;
  final Color color;
  final double opacity;

  const _FaintCircleGlow({
    required this.size,
    required this.color,
    required this.opacity,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: <Color>[
            color.withValues(alpha: opacity),
            color.withValues(alpha: opacity * 0.35),
            color.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.55, 1.0],
        ),
      ),
    );
  }
}