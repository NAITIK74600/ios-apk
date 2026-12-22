import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_colors.dart';
import 'edufyi_motion.dart';

typedef FloatingGlassNavigation = GlassNavigationBar;

class GlassNavDestination {
  const GlassNavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final int badgeCount;
}

/// iPhone Liquid Glass Water-Drop Dock matching Edufyi Web (`appleTheme.css`).
/// Features translucent 28px backdrop glass, spring-physics sliding water droplet,
/// dynamic horizontal morph stretch during transitions, top meniscus sheen & water ripple.
class GlassNavigationBar extends StatefulWidget {
  const GlassNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<GlassNavDestination> destinations;

  @override
  State<GlassNavigationBar> createState() => _GlassNavigationBarState();
}

class _GlassNavigationBarState extends State<GlassNavigationBar>
    with TickerProviderStateMixin {
  late final AnimationController _bubbleCtrl;
  late final AnimationController _rippleCtrl;

  double _fromSlot = 0;
  double _toSlot = 0;
  int _rippleSlot = 0;
  int? _pressedIndex;

  @override
  void initState() {
    super.initState();
    _fromSlot = widget.selectedIndex.toDouble();
    _toSlot = widget.selectedIndex.toDouble();
    _rippleSlot = widget.selectedIndex;

    _bubbleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..value = 1.0;

    _rippleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
  }

  @override
  void didUpdateWidget(covariant GlassNavigationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final safeCount = widget.destinations.isEmpty ? 1 : widget.destinations.length;
    final target = widget.selectedIndex.clamp(0, safeCount - 1).toDouble();
    if ((target - _toSlot).abs() > 0.01) {
      final currentT = Curves.easeOutBack.transform(_bubbleCtrl.value);
      _fromSlot = lerpDouble(_fromSlot, _toSlot, currentT) ?? _toSlot;
      _toSlot = target;
      _rippleSlot = widget.selectedIndex.clamp(0, safeCount - 1);
      _bubbleCtrl.forward(from: 0);
      _rippleCtrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _bubbleCtrl.dispose();
    _rippleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final reduceMotion = EdufyiMotion.reduceMotion(context);
    final safeCount = widget.destinations.isEmpty ? 1 : widget.destinations.length;
    final safeIndex = widget.selectedIndex.clamp(0, safeCount - 1);

    return RepaintBoundary(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          12,
          0,
          12,
          bottomInset > 0 ? bottomInset : 10,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(31),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
              child: Container(
                height: 62,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: tokens.isDark
                        ? const <Color>[
                            Color(0xEB0B262B),
                            Color(0xE8071B1F),
                          ]
                        : const <Color>[
                            Color(0xCCFFFFFF),
                            Color(0xB8F2F7F7),
                          ],
                  ),
                  borderRadius: BorderRadius.circular(31),
                  border: Border.all(
                    color: tokens.isDark
                        ? const Color(0x47FFFFFF)
                        : const Color(0xE6FFFFFF),
                    width: 1.1,
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: tokens.isDark
                          ? const Color(0x52000000)
                          : const Color(0x26062326),
                      blurRadius: 34,
                      offset: const Offset(0, 14),
                    ),
                    if (!tokens.isDark)
                      const BoxShadow(
                        color: Color(0x100F172A),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                  ],
                ),
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final slotWidth = constraints.maxWidth / safeCount;
                    return Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        // Water ripple burst overlay when changing tabs
                        if (!reduceMotion)
                          AnimatedBuilder(
                            animation: _rippleCtrl,
                            builder: (BuildContext context, Widget? _) {
                              if (!_rippleCtrl.isAnimating &&
                                  _rippleCtrl.value == 0) {
                                return const SizedBox.shrink();
                              }
                              final t = Curves.easeOutCubic
                                  .transform(_rippleCtrl.value);
                              final centerX =
                                  (_rippleSlot + 0.5) * slotWidth;
                              return Positioned.fill(
                                child: IgnorePointer(
                                  child: CustomPaint(
                                    painter: _WaterRipplePainter(
                                      center: Offset(
                                        centerX,
                                        constraints.maxHeight / 2,
                                      ),
                                      progress: t,
                                      color: tokens.isDark
                                          ? const Color(0x662DD4BF)
                                          : const Color(0x55006E6F),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),

                        // Morphing iPhone Liquid Water-Drop Bubble (.iphone-dock-bubble)
                        AnimatedBuilder(
                          animation: _bubbleCtrl,
                          builder: (BuildContext context, Widget? _) {
                            final t = reduceMotion ? 1.0 : _bubbleCtrl.value;
                            final springVal = Curves.easeOutBack.transform(t);
                            final currentSlot = reduceMotion
                                ? safeIndex.toDouble()
                                : (lerpDouble(_fromSlot, _toSlot, springVal) ??
                                    _toSlot);
                            final moving = !reduceMotion &&
                                _bubbleCtrl.isAnimating &&
                                (_toSlot - _fromSlot).abs() > 0.01;
                            // Fluid droplet elongation & slight vertical compression mid-slide
                            final wave = moving
                                ? math.sin(t.clamp(0.0, 1.0) * math.pi)
                                : 0.0;
                            final extraWidth = wave * (slotWidth * 0.22);
                            final verticalInset = wave * 2.4;
                            final bubbleWidth = slotWidth + extraWidth;
                            final bubbleLeft = (currentSlot * slotWidth) -
                                (extraWidth * 0.5);

                            return Positioned(
                              left: bubbleLeft.clamp(
                                0.0,
                                math.max(0.0, constraints.maxWidth - bubbleWidth),
                              ),
                              top: verticalInset,
                              bottom: verticalInset,
                              width: bubbleWidth,
                              child: IgnorePointer(
                                child: _WaterDropLens(
                                  isDark: tokens.isDark,
                                ),
                              ),
                            );
                          },
                        ),

                        // Destination Icons & Labels
                        Row(
                          children: List<Widget>.generate(
                              widget.destinations.length, (int i) {
                            final item = widget.destinations[i];
                            final selected = i == safeIndex;
                            final isPressed = _pressedIndex == i;

                            return Expanded(
                              child: Semantics(
                                button: true,
                                selected: selected,
                                label: item.label,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTapDown: (_) =>
                                      setState(() => _pressedIndex = i),
                                  onTapCancel: () =>
                                      setState(() => _pressedIndex = null),
                                  onTapUp: (_) =>
                                      setState(() => _pressedIndex = null),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    if (!reduceMotion) {
                                      _rippleSlot = i;
                                      _rippleCtrl.forward(from: 0);
                                    }
                                    widget.onDestinationSelected(i);
                                  },
                                  child: AnimatedScale(
                                    scale: isPressed ? 0.88 : 1.0,
                                    duration: reduceMotion
                                        ? Duration.zero
                                        : const Duration(milliseconds: 140),
                                    curve: Curves.easeOutBack,
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: <Widget>[
                                        Stack(
                                          clipBehavior: Clip.none,
                                          children: <Widget>[
                                            AnimatedScale(
                                              scale: selected ? 1.12 : 1.0,
                                              duration: reduceMotion
                                                  ? Duration.zero
                                                  : const Duration(
                                                      milliseconds: 220),
                                              curve: Curves.easeOutBack,
                                              child: Icon(
                                                selected
                                                    ? item.selectedIcon
                                                    : item.icon,
                                                size: 20,
                                                color: selected
                                                    ? tokens.accent
                                                    : (tokens.isDark
                                                        ? tokens.textMuted
                                                        : const Color(
                                                            0xFF4B5563)),
                                              ),
                                            ),
                                            if (item.badgeCount > 0)
                                              Positioned(
                                                right: -8,
                                                top: -4,
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 4.5,
                                                    vertical: 1.5,
                                                  ),
                                                  decoration:
                                                      const BoxDecoration(
                                                    color: AppColors.danger,
                                                    shape: BoxShape.circle,
                                                  ),
                                                  child: Text(
                                                    item.badgeCount > 9
                                                        ? '9+'
                                                        : '${item.badgeCount}',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 8.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 2.5),
                                        AnimatedDefaultTextStyle(
                                          duration: reduceMotion
                                              ? Duration.zero
                                              : EdufyiMotion.quick,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: selected
                                                ? FontWeight.w700
                                                : FontWeight.w600,
                                            color: selected
                                                ? tokens.accent
                                                : (tokens.isDark
                                                    ? tokens.textMuted
                                                    : const Color(0xFF4B5563)),
                                          ),
                                          child: Text(
                                            item.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Visual liquid-glass water droplet surface replicating `.iphone-dock-bubble`
/// and `.iphone-dock-bubble::after` specular meniscus reflection.
class _WaterDropLens extends StatelessWidget {
  const _WaterDropLens({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const <double>[0.0, 0.56, 1.0],
          colors: isDark
              ? const <Color>[
                  Color(0x522DD4BF),
                  Color(0x380D9488),
                  Color(0x47005455),
                ]
              : const <Color>[
                  Color(0xFAFFFFFF),
                  Color(0xE0E5F6F5),
                  Color(0xF0CEEFED),
                ],
        ),
        border: Border.all(
          color: isDark ? const Color(0x665EEAD4) : const Color(0xFAFFFFFF),
          width: 1.2,
        ),
        boxShadow: isDark
            ? const <BoxShadow>[
                BoxShadow(
                  color: Color(0x400D9488),
                  blurRadius: 14,
                  offset: Offset(0, 4),
                ),
              ]
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x2E006E6F),
                  blurRadius: 14,
                  offset: Offset(0, 4),
                ),
                BoxShadow(
                  color: Color(0x140F172A),
                  blurRadius: 3,
                  offset: Offset(0, 1),
                ),
              ],
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          return Stack(
            children: <Widget>[
              // Specular top water-drop light reflection (.iphone-dock-bubble::after)
              Positioned(
                top: 3,
                left: box.maxWidth * 0.16,
                right: box.maxWidth * 0.16,
                height: box.maxHeight * 0.36,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        isDark
                            ? const Color(0x4DFFFFFF)
                            : const Color(0xEBFFFFFF),
                        const Color(0x00FFFFFF),
                      ],
                    ),
                  ),
                ),
              ),
              // Subtle lower teal refraction arc
              Positioned(
                bottom: 2,
                left: box.maxWidth * 0.22,
                right: box.maxWidth * 0.22,
                height: 3,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: isDark
                        ? const Color(0x4D2DD4BF)
                        : const Color(0x24006E6F),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _WaterRipplePainter extends CustomPainter {
  const _WaterRipplePainter({
    required this.center,
    required this.progress,
    required this.color,
  });

  final Offset center;
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final opacity = (1.0 - progress).clamp(0.0, 1.0);
    final radius = 14.0 + (progress * 34.0);
    final paint = Paint()
      ..color = color.withValues(alpha: opacity * 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * (1.0 - (progress * 0.6));
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _WaterRipplePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.center != center;
  }
}
