import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

class EdufyiBrandMark extends StatelessWidget {
  const EdufyiBrandMark({
    super.key,
    this.size = 52,
    this.onDark = false,
    this.showFullBanner = false,
  });

  final double size;
  final bool onDark;
  final bool showFullBanner;

  @override
  Widget build(BuildContext context) {
    final effectiveSize = showFullBanner ? size * 1.32 : size;
    return _iconBadge(effectiveSize: effectiveSize);
  }

  Widget _iconBadge({double? effectiveSize}) {
    final resolvedSize = effectiveSize ?? size;
    return Container(
      width: resolvedSize,
      height: resolvedSize,
      padding: EdgeInsets.all(resolvedSize * 0.08),
      decoration: BoxDecoration(
        color: onDark ? const Color(0xFF062124) : const Color(0xFFF6FBFC),
        borderRadius: BorderRadius.circular(resolvedSize * 0.28),
        border: Border.all(
          color: onDark ? const Color(0x592DD4BF) : const Color(0x40005455),
          width: showFullBanner ? 1.5 : 1.1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: onDark ? const Color(0x4D0D9488) : const Color(0x28005455),
            blurRadius: showFullBanner ? 24 : 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(resolvedSize * 0.2),
        child: Image.asset(
          'assets/images/edufyi_icon.png',
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => Icon(
            Icons.hub_rounded,
            color: onDark ? Colors.white : AppColors.primary,
            size: resolvedSize * 0.56,
          ),
        ),
      ),
    );
  }
}

/// Official Stitch Edufyi HR ONE horizontal brand mark (`assets/images/edufyi_hr_logo.png`).
class EdufyiHorizontalLogo extends StatelessWidget {
  const EdufyiHorizontalLogo({
    super.key,
    this.height = 36,
    this.onDark = false,
  });

  final double height;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final logo = Image.asset(
      'assets/images/edufyi_hr_logo.png',
      height: height,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          EdufyiBrandMark(size: height, onDark: onDark),
          const SizedBox(width: 8),
          Text(
            'EduFyi HR',
            style: TextStyle(
              fontSize: height * 0.5,
              fontWeight: FontWeight.w800,
              color: onDark ? Colors.white : AppColors.primaryDeep,
              letterSpacing: -0.4,
            ),
          ),
        ],
      ),
    );

    if (!onDark) return logo;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xF2FFFFFF),
        borderRadius: BorderRadius.circular(14),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x28000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: logo,
    );
  }
}
