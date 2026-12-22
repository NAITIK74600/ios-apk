import 'package:flutter/material.dart';

import 'premium_buttons.dart';

enum EdufyiButtonVariant {
  primary,
  secondary,
  danger,
}

class EdufyiButton extends StatelessWidget {
  const EdufyiButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.variant = EdufyiButtonVariant.primary,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final EdufyiButtonVariant variant;

  @override
  Widget build(BuildContext context) {
    final mapped = switch (variant) {
      EdufyiButtonVariant.primary => PremiumButtonVariant.primary,
      EdufyiButtonVariant.secondary => PremiumButtonVariant.secondary,
      EdufyiButtonVariant.danger => PremiumButtonVariant.danger,
    };
    return PremiumButton(
      label: label,
      onPressed: onPressed,
      icon: icon,
      isLoading: isLoading,
      variant: mapped,
    );
  }
}
