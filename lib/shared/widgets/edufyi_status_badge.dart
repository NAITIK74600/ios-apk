import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import 'edufyi_motion.dart';

enum BadgeTone {
  success,
  warning,
  danger,
  info,
  neutral,
}

typedef AnimatedStatusBadge = EdufyiStatusBadge;

class EdufyiStatusBadge extends StatelessWidget {
  const EdufyiStatusBadge({
    super.key,
    required this.label,
    this.tone = BadgeTone.neutral,
    this.icon,
    this.showPulseDot = false,
  });

  final String label;
  final BadgeTone tone;
  final IconData? icon;
  final bool showPulseDot;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final isDark = tokens.isDark;

    final (Color bg, Color fg, Color border) = switch (tone) {
      BadgeTone.success => isDark
          ? (
              const Color(0x2B10B981),
              const Color(0xFF6EE7B7),
              const Color(0x5510B981),
            )
          : (
              AppColors.successSoft,
              const Color(0xFF146C43),
              const Color(0xFFB7E4CD),
            ),
      BadgeTone.warning => isDark
          ? (
              const Color(0x2BF0A13E),
              const Color(0xFFFCD34D),
              const Color(0x55F0A13E),
            )
          : (
              AppColors.warningSoft,
              AppColors.warningText,
              const Color(0xFFF6D99C),
            ),
      BadgeTone.danger => isDark
          ? (
              const Color(0x2BDC2E3F),
              const Color(0xFFFCA5A5),
              const Color(0x55DC2E3F),
            )
          : (
              AppColors.dangerSoft,
              const Color(0xFFB42318),
              const Color(0xFFF7C1C7),
            ),
      BadgeTone.info => isDark
          ? (
              const Color(0x2B00B4D8),
              const Color(0xFF7DD3FC),
              const Color(0x5500B4D8),
            )
          : (
              AppColors.infoSoft,
              const Color(0xFF0369A1),
              const Color(0xFFBAE6FD),
            ),
      BadgeTone.neutral => isDark
          ? (
              tokens.surfaceSunken,
              tokens.textSecondary,
              tokens.subtleBorder,
            )
          : (
              AppColors.surfaceSunken,
              AppColors.muted,
              AppColors.border,
            ),
    };

    return AnimatedContainer(
      duration: EdufyiMotion.quick,
      curve: EdufyiMotion.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (showPulseDot) ...<Widget>[
            PulseDot(color: fg, size: 7),
            const SizedBox(width: 6),
          ] else if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: fg,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}
