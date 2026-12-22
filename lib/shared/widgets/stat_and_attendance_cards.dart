import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_colors.dart';
import 'edufyi_motion.dart';
import 'edufyi_status_badge.dart';
import 'glass_card.dart';

enum StatCardTone { teal, cyan, gold }

typedef ProfileAvatar = EdufyiAvatar;

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.subtitle,
    this.tone = StatCardTone.teal,
    this.progress,
    this.onTap,
  });

  final String label;
  final String value;
  final String? subtitle;
  final StatCardTone tone;
  final double? progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final accent = switch (tone) {
      StatCardTone.teal => tokens.accent,
      StatCardTone.cyan => AppColors.secondary,
      StatCardTone.gold => AppColors.accentGold,
    };
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: tokens.textMuted,
                  fontWeight: FontWeight.w600,
                ),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: tokens.textMuted,
                  ),
            ),
          if (progress != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress!.clamp(0.0, 1.0),
                minHeight: 5,
                backgroundColor: tokens.surfaceSunken,
                valueColor: AlwaysStoppedAnimation<Color>(accent),
              ),
            ),
        ],
      ),
    );
  }
}

class DashboardStatCard extends StatelessWidget {
  const DashboardStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.subtitle,
    this.accentColor,
    this.numericTarget,
    this.numericFormatter,
    this.onTap,
  });

  final String title;
  final String value;
  final IconData icon;
  final String? subtitle;
  final Color? accentColor;
  final double? numericTarget;
  final String Function(double val)? numericFormatter;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final accent = accentColor ?? tokens.accent;
    final disableAnim = EdufyiMotion.reduceMotion(context);

    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: tokens.isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 17, color: accent),
              ),
              const Spacer(),
              if (onTap != null)
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 13,
                  color: tokens.textMuted,
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (numericTarget != null)
            TweenAnimationBuilder<double>(
              tween: Tween<double>(
                begin: disableAnim ? numericTarget! : 0,
                end: numericTarget!,
              ),
              duration: disableAnim
                  ? Duration.zero
                  : const Duration(milliseconds: 520),
              curve: Curves.easeOutCubic,
              builder: (BuildContext context, double animVal, Widget? _) {
                final text = numericFormatter != null
                    ? numericFormatter!(animVal)
                    : animVal.round().toString();
                return Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                );
              },
            )
          else
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
            ),
          const SizedBox(height: 3),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: tokens.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: tokens.textMuted,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}

class EdufyiAvatar extends StatelessWidget {
  const EdufyiAvatar({
    super.key,
    required this.initials,
    this.avatarUrl,
    this.radius = 22,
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

  Uint8List? _decodeDataUri(String? raw) {
    if (raw == null || raw.isEmpty || !raw.startsWith('data:image')) {
      return null;
    }
    final commaIdx = raw.indexOf(',');
    if (commaIdx == -1 || commaIdx + 1 >= raw.length) {
      return null;
    }
    try {
      return base64Decode(raw.substring(commaIdx + 1));
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final bg = backgroundColor ?? AppColors.primaryDeep;
    final fg = foregroundColor ?? Colors.white;
    final url = avatarUrl?.trim() ?? '';
    final bytes = _decodeDataUri(url);

    Widget initialsFallback() => Text(
          initials.isEmpty ? 'E' : initials,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: radius * 0.68,
            color: fg,
          ),
        );

    Widget? imageWidget;
    if (bytes != null) {
      imageWidget = Image.memory(
        bytes,
        width: radius * 2,
        height: radius * 2,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => initialsFallback(),
      );
    } else if (url.startsWith('http://') || url.startsWith('https://')) {
      imageWidget = Image.network(
        url,
        width: radius * 2,
        height: radius * 2,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => initialsFallback(),
      );
    }

    Widget circle = CircleAvatar(
      radius: radius,
      backgroundColor: bg,
      foregroundColor: fg,
      child:
          imageWidget != null ? ClipOval(child: imageWidget) : initialsFallback(),
    );

    if (showGlowRing) {
      circle = Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: tokens.accent.withValues(alpha: 0.45),
            width: 1.8,
          ),
        ),
        child: circle,
      );
    }

    if (showOnlineIndicator) {
      final dotSize = math.max(9.0, radius * 0.45);
      circle = Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          circle,
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                color: isOnline ? AppColors.liveGreen : tokens.textMuted,
                shape: BoxShape.circle,
                border: Border.all(color: tokens.canvasBg, width: 2),
              ),
            ),
          ),
        ],
      );
    }

    if (heroTag != null) {
      circle = Hero(tag: heroTag!, child: circle);
    }

    return circle;
  }
}

/// Stitch Slide-to-Punch-In + 1600ms Hold-to-Punch-Out anti-accidental-click control.
class SlideToPunchControl extends StatefulWidget {
  const SlideToPunchControl({
    super.key,
    required this.isClockedIn,
    required this.isSubmitting,
    required this.onPunchIn,
    required this.onPunchOut,
  });

  final bool isClockedIn;
  final bool isSubmitting;
  final VoidCallback? onPunchIn;
  final VoidCallback? onPunchOut;

  @override
  State<SlideToPunchControl> createState() => _SlideToPunchControlState();
}

class _SlideToPunchControlState extends State<SlideToPunchControl>
    with SingleTickerProviderStateMixin {
  double _dragPercent = 0;
  late final AnimationController _holdCtrl;
  bool _holdTriggered = false;

  @override
  void initState() {
    super.initState();
    _holdCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..addStatusListener((AnimationStatus status) {
        if (status == AnimationStatus.completed && !_holdTriggered) {
          _holdTriggered = true;
          HapticFeedback.heavyImpact();
          widget.onPunchOut?.call();
          _holdCtrl.reset();
        }
      });
  }

  @override
  void dispose() {
    _holdCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isClockedIn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: widget.isSubmitting || widget.onPunchOut == null
                ? null
                : (_) {
                    _holdTriggered = false;
                    HapticFeedback.selectionClick();
                    _holdCtrl.forward(from: 0);
                  },
            onPointerUp: (_) {
              if (!_holdTriggered && _holdCtrl.isAnimating) {
                _holdCtrl.reset();
              }
            },
            onPointerCancel: (_) {
              if (_holdCtrl.isAnimating) {
                _holdCtrl.reset();
              }
            },
            child: AnimatedBuilder(
              animation: _holdCtrl,
              builder: (BuildContext context, Widget? _) {
                final pct = _holdCtrl.value;
                return Container(
                  height: 50,
                  decoration: BoxDecoration(
                    color: const Color(0x28DC2626),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: const Color(0x88F87171),
                      width: 1.2,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: pct.clamp(0.0, 1.0),
                          heightFactor: 1,
                          child: Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: <Color>[
                                  Color(0xFFDC2626),
                                  Color(0xFFEF4444),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          if (widget.isSubmitting)
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          else
                            const Icon(
                              Icons.touch_app_rounded,
                              size: 18,
                              color: Colors.white,
                            ),
                          const SizedBox(width: 8),
                          Text(
                            pct > 0.04
                                ? 'Keep holding to Punch Out (${(pct * 100).round()}%)'
                                : 'Hold 1.6s to Punch Out safely',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      );
    }

    // Slide to Punch In (also supports accessible tap for VoiceOver/TalkBack & tests)
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const knobSize = 44.0;
        final maxTravel = math.max(1.0, constraints.maxWidth - knobSize - 8);
        return Semantics(
          button: true,
          label: 'Check In',
          child: Container(
            height: 52,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0x24FFFFFF),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0x40FFFFFF)),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    const SizedBox(width: 24),
                    Text(
                      widget.isSubmitting
                          ? 'Verifying Location & Punching In...'
                          : 'Slide to Punch In',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.keyboard_double_arrow_right_rounded,
                      size: 18,
                      color: Color(0xB3FFFFFF),
                    ),
                  ],
                ),
                Positioned(
                  left: _dragPercent * maxTravel,
                  child: GestureDetector(
                    onTap: widget.isSubmitting ? null : widget.onPunchIn,
                    onHorizontalDragUpdate: widget.isSubmitting
                        ? null
                        : (DragUpdateDetails details) {
                            setState(() {
                              _dragPercent = (_dragPercent +
                                      (details.delta.dx / maxTravel))
                                  .clamp(0.0, 1.0);
                            });
                          },
                    onHorizontalDragEnd: widget.isSubmitting
                        ? null
                        : (_) {
                            if (_dragPercent >= 0.72) {
                              HapticFeedback.heavyImpact();
                              setState(() => _dragPercent = 0);
                              widget.onPunchIn?.call();
                            } else {
                              setState(() => _dragPercent = 0);
                            }
                          },
                    child: Container(
                      width: knobSize,
                      height: knobSize,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: <Color>[AppColors.liveGreen, Color(0xFF0D9488)],
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: Color(0x4410B981),
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: widget.isSubmitting
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(
                              Icons.arrow_forward_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class AttendanceCard extends StatefulWidget {
  const AttendanceCard({
    super.key,
    required this.isClockedIn,
    required this.isCompleted,
    required this.statusLabel,
    this.shiftLabel,
    this.checkInTimeText,
    this.checkOutTimeText,
    this.workedDurationText,
    this.verificationLabel,
    this.isSubmitting = false,
    this.canCheckIn = false,
    this.canCheckOut = false,
    this.onCheckIn,
    this.onCheckOut,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  final bool isClockedIn;
  final bool isCompleted;
  final String statusLabel;
  final String? shiftLabel;
  final String? checkInTimeText;
  final String? checkOutTimeText;
  final String? workedDurationText;
  final String? verificationLabel;
  final bool isSubmitting;
  final bool canCheckIn;
  final bool canCheckOut;
  final VoidCallback? onCheckIn;
  final VoidCallback? onCheckOut;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  @override
  State<AttendanceCard> createState() => _AttendanceCardState();
}

class _AttendanceCardState extends State<AttendanceCard> {
  late DateTime _now;
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clockStr = DateFormat('hh:mm:ss a').format(_now);
    final dateStr = DateFormat('EEEE, d MMM yyyy').format(_now);
    final badgeTone = widget.isClockedIn
        ? BadgeTone.success
        : widget.isCompleted
            ? BadgeTone.info
            : BadgeTone.neutral;

    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.clockHeroGradient,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: const Color(0x47FFFFFF),
          width: 1.2,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x3D053336),
            blurRadius: 28,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: <Widget>[
            Positioned(
              right: -36,
              top: -42,
              child: Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      AppColors.electricCyan.withValues(alpha: 0.24),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      PulseDot(
                        color: widget.isClockedIn
                            ? AppColors.liveGreen
                            : const Color(0xFF94A3B8),
                        size: 8,
                        animate: widget.isClockedIn,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        widget.isClockedIn
                            ? 'Live Shift Active'
                            : 'Attendance Shift Clock',
                        style: const TextStyle(
                          color: Color(0xD9F0FDFD),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      EdufyiStatusBadge(
                        label: widget.statusLabel,
                        tone: badgeTone,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    clockStr,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 31,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.7,
                      height: 1.06,
                      fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.shiftLabel != null && widget.shiftLabel!.isNotEmpty
                        ? '$dateStr  ·  ${widget.shiftLabel}'
                        : dateStr,
                    style: const TextStyle(
                      color: Color(0xBCE2F4F7),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _ClockMetricTile(
                          label: 'Check-In',
                          value: widget.checkInTimeText ?? '—',
                          icon: Icons.login_rounded,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ClockMetricTile(
                          label: widget.isClockedIn ? 'Elapsed' : 'Check-Out',
                          value: widget.isClockedIn
                              ? (widget.workedDurationText ?? 'Active')
                              : (widget.checkOutTimeText ??
                                  widget.workedDurationText ??
                                  '—'),
                          icon: Icons.timelapse_rounded,
                        ),
                      ),
                      if (widget.verificationLabel != null) ...<Widget>[
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ClockMetricTile(
                            label: 'Verify',
                            value: widget.verificationLabel!,
                            icon: Icons.verified_user_outlined,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (widget.canCheckIn || widget.canCheckOut) ...<Widget>[
                    const SizedBox(height: 16),
                    SlideToPunchControl(
                      isClockedIn: widget.canCheckOut,
                      isSubmitting: widget.isSubmitting,
                      onPunchIn: widget.onCheckIn,
                      onPunchOut: widget.onCheckOut,
                    ),
                  ] else if (widget.secondaryActionLabel != null &&
                      widget.onSecondaryAction != null) ...<Widget>[
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: widget.onSecondaryAction,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Color(0x4DFFFFFF)),
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      icon: const Icon(Icons.schedule_rounded, size: 18),
                      label: Text(widget.secondaryActionLabel!),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClockMetricTile extends StatelessWidget {
  const _ClockMetricTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0x1EFFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x28FFFFFF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 12, color: const Color(0xCC9FE8F5)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xB3E2F4F7),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
