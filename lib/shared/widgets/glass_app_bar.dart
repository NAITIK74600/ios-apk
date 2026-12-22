import 'dart:ui';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

typedef PremiumAppBar = GlassAppBar;

class GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GlassAppBar({
    super.key,
    this.title,
    this.titleWidget,
    this.eyebrow,
    this.actions,
    this.leading,
    this.leadingWidth,
    this.bottom,
    this.centerTitle = false,
  });

  final String? title;
  final Widget? titleWidget;
  final String? eyebrow;
  final List<Widget>? actions;
  final Widget? leading;
  final double? leadingWidth;
  final PreferredSizeWidget? bottom;
  final bool centerTitle;

  @override
  Size get preferredSize => Size.fromHeight(
        (eyebrow != null ? 64 : kToolbarHeight) +
            (bottom?.preferredSize.height ?? 0),
      );

  static String _formatContextLabel(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final isAllUpper =
        trimmed == trimmed.toUpperCase() && trimmed != trimmed.toLowerCase();
    if (!isAllUpper) return trimmed;
    final lower = trimmed.toLowerCase();
    return '${lower[0].toUpperCase()}${lower.substring(1)}';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final subtitle = eyebrow != null ? _formatContextLabel(eyebrow!) : null;
    final barBg = tokens.isDark
        ? const Color(0xD9062124)
        : const Color(0xC7FBFAF7);

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: barBg,
            border: Border(
              bottom: BorderSide(
                color: tokens.isDark
                    ? tokens.subtleBorder
                    : const Color(0x0D053336),
                width: 1,
              ),
            ),
          ),
          child: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: centerTitle,
            leading: leading,
            leadingWidth: leadingWidth,
            actions: actions,
            bottom: bottom,
            title: titleWidget ??
                (subtitle != null && subtitle.isNotEmpty
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            title ?? '',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: tokens.textMuted,
                            ),
                          ),
                        ],
                      )
                    : Text(title ?? '')),
          ),
        ),
      ),
    );
  }
}
