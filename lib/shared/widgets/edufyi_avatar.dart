import 'package:flutter/material.dart';

import 'stat_and_attendance_cards.dart';

class EdufyiAvatar extends StatelessWidget {
  const EdufyiAvatar({
    super.key,
    required this.initials,
    this.avatarUrl,
    this.radius = 24,
    this.backgroundColor,
    this.foregroundColor,
    this.showOnlineIndicator = false,
    this.isOnline = false,
    this.showGlowRing = false,
    this.heroTag,
  });

  final String initials;
  final String? avatarUrl;
  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final bool showOnlineIndicator;
  final bool isOnline;
  final bool showGlowRing;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    return ProfileAvatar(
      initials: initials,
      avatarUrl: avatarUrl,
      radius: radius,
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      showOnlineIndicator: showOnlineIndicator,
      isOnline: isOnline,
      showGlowRing: showGlowRing,
      heroTag: heroTag,
    );
  }
}
