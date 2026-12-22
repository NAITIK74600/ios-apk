import 'dart:ui';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

class GlassCard extends StatefulWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 22,
    this.blurSigma = 0,
    this.useBlur = false,
    this.backgroundColor,
    this.borderColor,
    this.gradient,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double blurSigma;
  final bool useBlur;
  final Color? backgroundColor;
  final Color? borderColor;
  final Gradient? gradient;
  final VoidCallback? onTap;

  @override
  State<GlassCard> createState() => _GlassCardState();
}

class _GlassCardState extends State<GlassCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final radius = BorderRadius.circular(widget.borderRadius);
    final resolvedBorder = widget.borderColor ??
        (tokens.isDark ? tokens.glassBorder : const Color(0xFFFFFFFF));
    final resolvedBg = widget.backgroundColor ?? tokens.glassSurface;

    Widget cardBody = Container(
      decoration: BoxDecoration(
        color: widget.gradient == null ? resolvedBg : null,
        gradient: widget.gradient ??
            (widget.backgroundColor == null && !tokens.isDark
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      Color(0xEBFFFFFF),
                      Color(0xD6FFFFFF),
                    ],
                  )
                : null),
        borderRadius: radius,
        border: Border.all(color: resolvedBorder, width: 1),
        boxShadow: tokens.isDark || widget.gradient != null
            ? <BoxShadow>[
                BoxShadow(
                  color: tokens.shadowColor,
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x0D053336),
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onTap,
          onTapDown: widget.onTap != null
              ? (_) => setState(() => _pressed = true)
              : null,
          onTapCancel: widget.onTap != null
              ? () => setState(() => _pressed = false)
              : null,
          onTapUp: widget.onTap != null
              ? (_) => setState(() => _pressed = false)
              : null,
          borderRadius: radius,
          child: Padding(
            padding: widget.padding,
            child: widget.child,
          ),
        ),
      ),
    );

    final effectiveBlur = widget.useBlur && widget.blurSigma > 0
        ? widget.blurSigma
        : (widget.useBlur ? 16.0 : 0.0);

    if (effectiveBlur > 0) {
      cardBody = ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: effectiveBlur,
            sigmaY: effectiveBlur,
          ),
          child: cardBody,
        ),
      );
    }

    if (widget.onTap == null) {
      return cardBody;
    }

    return AnimatedScale(
      scale: _pressed ? 0.985 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: cardBody,
    );
  }
}
