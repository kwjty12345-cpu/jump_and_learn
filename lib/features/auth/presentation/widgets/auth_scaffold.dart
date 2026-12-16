import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import 'auth_illustration_controller.dart';
import 'jump_mascot_widget.dart';

/// Per-page scroll & centering container used inside each auth route so
/// GoRouter's [ShellRoute] Navigator always receives bounded constraints.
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

/// Shared Neo-Arcade responsive layout shell for `/login`, `/register`,
/// `/forgot`, and `/reset-password`.
/// Left panel: flat `sun` (#FFD23F) + 2px `outline` border + radius 32.
class AuthScaffold extends StatefulWidget {
  final Widget child;

  const AuthScaffold({
    super.key,
    required this.child,
  });

  @override
  State<AuthScaffold> createState() => _AuthScaffoldState();
}

class _AuthScaffoldState extends State<AuthScaffold> {
  final GlobalKey _illustrationKey = GlobalKey();
  late final AuthIllustrationController _illustrationController;

  @override
  void initState() {
    super.initState();
    _illustrationController = AuthIllustrationController();
  }

  @override
  void dispose() {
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
        backgroundColor: tokens.bg,
        body: SizedBox.expand(
          child: ColoredBox(
            color: tokens.bg,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final double width = constraints.maxWidth;
                if (width >= 1024) {
                  return _buildDesktopLayout(sharedAnimation);
                }
                if (width >= 600) {
                  return _buildTabletLayout(sharedAnimation);
                }
                return SafeArea(child: widget.child);
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopLayout(Widget sharedAnimation) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SafeArea(
            right: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s16),
              child: _NeoArcadeLeftPanel(
                borderRadius: AppRadii.authPanel,
                heightFraction: 0.72,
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

  Widget _buildTabletLayout(Widget sharedAnimation) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SizedBox(
                  height: 152,
                  child: _NeoArcadeLeftPanel(
                    borderRadius: AppRadii.panel,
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
}

class _NeoArcadeLeftPanel extends StatelessWidget {
  final double borderRadius;
  final double heightFraction;
  final Widget child;

  const _NeoArcadeLeftPanel({
    required this.borderRadius,
    required this.heightFraction,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return IgnorePointer(
      child: Container(
        decoration: BoxDecoration(
          color: tokens.sun,
          borderRadius: BorderRadius.circular(borderRadius),
          border: Border.all(color: tokens.outline, width: 2.0),
          boxShadow: tokens.hardShadow,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius - 2),
          child: LayoutBuilder(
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
        ),
      ),
    );
  }
}