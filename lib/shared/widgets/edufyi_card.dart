import 'package:flutter/material.dart';

import 'glass_card.dart';

class EdufyiCard extends StatelessWidget {
  const EdufyiCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.backgroundColor,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: padding,
      backgroundColor: backgroundColor,
      borderColor: borderColor,
      blurSigma: backgroundColor != null ? 0 : 10,
      onTap: onTap,
      child: child,
    );
  }
}
