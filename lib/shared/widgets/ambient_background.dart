import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import 'edufyi_motion.dart';

/// Multi-layer Stitch Liquid Glass ambient mesh on Warm Alabaster or Obsidian Emerald.
class EdufyiAmbientBackground extends StatelessWidget {
  const EdufyiAmbientBackground({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final isDark = tokens.isDark;

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? const <Color>[
                      Color(0xFF051C20),
                      Color(0xFF062124),
                      Color(0xFF092A2E),
                    ]
                  : const <Color>[
                      AppColors.canvasAlabaster,
                      AppColors.canvasMid,
                      AppColors.canvasWarm,
                    ],
            ),
          ),
        ),
        // Champagne top-left ambient orb
        Positioned(
          top: -90,
          left: -70,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      isDark
                          ? const Color(0x280D9488)
                          : const Color(0x29D9B372),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        // Emerald right-center orb
        Positioned(
          top: 120,
          right: -90,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      isDark
                          ? const Color(0x1FD9B372)
                          : const Color(0x14005455),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        // Warm sand lower orb
        Positioned(
          bottom: -100,
          left: -40,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      isDark
                          ? const Color(0x1A14B8A6)
                          : const Color(0x21C4A478),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class StaggeredEntrance extends StatelessWidget {
  const StaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = const Duration(milliseconds: 280),
  });

  final Widget child;
  final int index;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (EdufyiMotion.reduceMotion(context)) {
      return child;
    }
    final cappedIndex = index.clamp(0, 6);
    final delayFraction = cappedIndex * 0.055;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(
        milliseconds: duration.inMilliseconds + (cappedIndex * 35),
      ),
      curve: Interval(
        delayFraction.clamp(0.0, 0.42),
        1.0,
        curve: Curves.easeOutCubic,
      ),
      builder: (BuildContext context, double value, Widget? builtChild) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 12),
            child: builtChild,
          ),
        );
      },
      child: child,
    );
  }
}
