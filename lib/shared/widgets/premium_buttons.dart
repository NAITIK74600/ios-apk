import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_colors.dart';

enum PremiumButtonVariant { primary, secondary, danger, ghost, glass }

class PremiumButton extends StatefulWidget {
  const PremiumButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.isSuccess = false,
    this.variant = PremiumButtonVariant.primary,
    this.height = 48,
    this.fullWidth = true,
    this.gradient,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final bool isSuccess;
  final PremiumButtonVariant variant;
  final double height;
  final bool fullWidth;
  final Gradient? gradient;

  @override
  State<PremiumButton> createState() => _PremiumButtonState();
}

class _PremiumButtonState extends State<PremiumButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final enabled = !widget.isLoading && widget.onPressed != null;

    final (Gradient? grad, Color? bg, Color fg, Border? border, Color? shadow) =
        switch (widget.variant) {
      PremiumButtonVariant.primary => (
          widget.isSuccess
              ? const LinearGradient(
                  colors: <Color>[AppColors.liveGreen, Color(0xFF059669)],
                )
              : (widget.gradient ?? AppColors.primaryGradient),
          null,
          Colors.white,
          null,
          widget.isSuccess
              ? const Color(0x3D10B981)
              : const Color(0x3D006E6F),
        ),
      PremiumButtonVariant.danger => (
          widget.gradient ??
              const LinearGradient(
                colors: <Color>[Color(0xFFDC2E3F), Color(0xFFB91C2B)],
              ),
          null,
          Colors.white,
          null,
          const Color(0x33DC2E3F),
        ),
      PremiumButtonVariant.secondary => (
          widget.gradient,
          widget.gradient == null ? tokens.glassSurface : null,
          tokens.textPrimary,
          Border.all(color: tokens.glassBorder, width: 1.2),
          null,
        ),
      PremiumButtonVariant.glass => (
          null,
          tokens.isDark ? const Color(0x30FFFFFF) : const Color(0xCCF4FAFA),
          tokens.isDark ? Colors.white : AppColors.primaryDark,
          Border.all(
            color: tokens.isDark ? const Color(0x4DFFFFFF) : tokens.glassBorder,
            width: 1.1,
          ),
          null,
        ),
      PremiumButtonVariant.ghost => (
          null,
          Colors.transparent,
          tokens.accent,
          null,
          null,
        ),
    };

    final childRow = AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: widget.isLoading
          ? SizedBox(
              key: const ValueKey<String>('loading'),
              width: 19,
              height: 19,
              child: CircularProgressIndicator(
                strokeWidth: 2.3,
                valueColor: AlwaysStoppedAnimation<Color>(fg),
              ),
            )
          : Row(
              key: ValueKey<String>(widget.isSuccess ? 'ok' : widget.label),
              mainAxisSize:
                  widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (widget.isSuccess) ...<Widget>[
                  Icon(Icons.check_circle_rounded, size: 18, color: fg),
                  const SizedBox(width: 8),
                ] else if (widget.icon != null) ...<Widget>[
                  Icon(widget.icon, size: 18, color: fg),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                    ),
                  ),
                ),
              ],
            ),
    );

    final radius = BorderRadius.circular(14);
    final buttonStyle = ElevatedButton.styleFrom(
      backgroundColor: Colors.transparent,
      disabledBackgroundColor: Colors.transparent,
      foregroundColor: fg,
      disabledForegroundColor: fg.withValues(alpha: 0.72),
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      minimumSize: Size(widget.fullWidth ? double.infinity : 0, widget.height),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(borderRadius: radius),
    );

    Widget buttonShell = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: widget.fullWidth ? double.infinity : null,
      height: widget.height,
      decoration: BoxDecoration(
        color: grad == null ? bg : null,
        gradient: grad,
        borderRadius: radius,
        border: border,
        boxShadow: enabled && shadow != null
            ? <BoxShadow>[
                BoxShadow(
                  color: shadow,
                  blurRadius: _pressed ? 6 : 14,
                  offset: Offset(0, _pressed ? 2 : 5),
                ),
              ]
            : null,
      ),
      child: ElevatedButton(
        style: buttonStyle,
        onPressed: enabled
            ? () {
                HapticFeedback.lightImpact();
                widget.onPressed?.call();
              }
            : null,
        child: childRow,
      ),
    );

    if (widget.variant == PremiumButtonVariant.glass) {
      buttonShell = ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: buttonShell,
        ),
      );
    }

    return AnimatedOpacity(
      opacity: enabled ? 1.0 : 0.62,
      duration: const Duration(milliseconds: 150),
      child: AnimatedScale(
        scale: _pressed && enabled ? 0.972 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: Listener(
          onPointerDown:
              enabled ? (_) => setState(() => _pressed = true) : null,
          onPointerUp:
              enabled ? (_) => setState(() => _pressed = false) : null,
          onPointerCancel:
              enabled ? (_) => setState(() => _pressed = false) : null,
          child: buttonShell,
        ),
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.height = 48,
    this.fullWidth = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final double height;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    return PremiumButton(
      label: label,
      onPressed: onPressed,
      icon: icon,
      isLoading: isLoading,
      variant: PremiumButtonVariant.primary,
      height: height,
      fullWidth: fullWidth,
    );
  }
}

class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.height = 46,
    this.fullWidth = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final double height;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    return PremiumButton(
      label: label,
      onPressed: onPressed,
      icon: icon,
      isLoading: isLoading,
      variant: PremiumButtonVariant.secondary,
      height: height,
      fullWidth: fullWidth,
    );
  }
}

class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.height = 46,
    this.fullWidth = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final double height;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    return PremiumButton(
      label: label,
      onPressed: onPressed,
      icon: icon,
      isLoading: isLoading,
      variant: PremiumButtonVariant.glass,
      height: height,
      fullWidth: fullWidth,
    );
  }
}

class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.height = 48,
    this.fullWidth = true,
    this.gradient,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final double height;
  final bool fullWidth;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    return PremiumButton(
      label: label,
      onPressed: onPressed,
      icon: icon,
      isLoading: isLoading,
      variant: PremiumButtonVariant.primary,
      height: height,
      fullWidth: fullWidth,
      gradient: gradient,
    );
  }
}

class LoadingButton extends StatelessWidget {
  const LoadingButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.isLoading,
    this.isSuccess = false,
    this.icon,
    this.height = 48,
    this.fullWidth = true,
    this.gradient,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isSuccess;
  final IconData? icon;
  final double height;
  final bool fullWidth;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    return PremiumButton(
      label: label,
      onPressed: onPressed,
      icon: icon,
      isLoading: isLoading,
      isSuccess: isSuccess,
      height: height,
      fullWidth: fullWidth,
      gradient: gradient,
    );
  }
}

class PremiumIconButton extends StatefulWidget {
  const PremiumIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.badgeCount = 0,
    this.color,
    this.size = 40,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final int badgeCount;
  final Color? color;
  final double size;

  @override
  State<PremiumIconButton> createState() => _PremiumIconButtonState();
}

class _PremiumIconButtonState extends State<PremiumIconButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final iconColor = widget.color ?? tokens.textPrimary;

    final button = Listener(
      onPointerDown: widget.onPressed != null
          ? (_) => setState(() => _pressed = true)
          : null,
      onPointerUp: widget.onPressed != null
          ? (_) => setState(() => _pressed = false)
          : null,
      onPointerCancel: widget.onPressed != null
          ? (_) => setState(() => _pressed = false)
          : null,
      child: AnimatedScale(
        scale: _pressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 100),
        child: InkWell(
          onTap: widget.onPressed,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              color: tokens.surfaceSunken.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: tokens.subtleBorder, width: 1),
            ),
            child: Center(
              child: Badge(
                isLabelVisible: widget.badgeCount > 0,
                backgroundColor: AppColors.danger,
                label: Text('${widget.badgeCount}'),
                child: Icon(widget.icon, size: 20, color: iconColor),
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip != null) {
      return Tooltip(message: widget.tooltip!, child: button);
    }
    return button;
  }
}
