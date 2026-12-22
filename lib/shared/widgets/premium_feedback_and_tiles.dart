import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import 'edufyi_motion.dart';
import 'edufyi_status_badge.dart';
import 'glass_card.dart';
import 'premium_buttons.dart';

typedef EmptyStateWidget = EmptyState;
typedef ErrorStateWidget = ErrorState;

class SkeletonCard extends StatelessWidget {
  const SkeletonCard({
    super.key,
    this.height = 96,
    this.lines = 3,
  });

  final double height;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    return Container(
      height: height,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.glassSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tokens.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List<Widget>.generate(lines, (int i) {
          final widthFactor = i == 0 ? 0.5 : (i == 1 ? 0.85 : 0.35);
          return FractionallySizedBox(
            widthFactor: widthFactor,
            child: Container(
              height: i == 0 ? 14 : 11,
              decoration: BoxDecoration(
                color: tokens.shimmerBase,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class LoadingShimmer extends StatefulWidget {
  const LoadingShimmer({
    super.key,
    this.itemCount = 4,
    this.showHero = true,
  });

  final int itemCount;
  final bool showHero;

  @override
  State<LoadingShimmer> createState() => _LoadingShimmerState();
}

class _LoadingShimmerState extends State<LoadingShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final reduce = EdufyiMotion.reduceMotion(context);
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? _) {
        final slide = reduce ? 0.0 : -1.0 + (_controller.value * 2.0);
        final shimmerBrush = LinearGradient(
          begin: Alignment(slide - 1.0, 0),
          end: Alignment(slide + 1.0, 0),
          colors: <Color>[
            tokens.shimmerBase,
            tokens.shimmerHighlight,
            tokens.shimmerBase,
          ],
        );

        Widget box(double widthFactor, double height, {double radius = 8}) {
          return FractionallySizedBox(
            widthFactor: widthFactor,
            child: Container(
              height: height,
              decoration: BoxDecoration(
                gradient: shimmerBrush,
                borderRadius: BorderRadius.circular(radius),
              ),
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          physics: const NeverScrollableScrollPhysics(),
          children: <Widget>[
            if (widget.showHero) ...<Widget>[
              Container(
                height: 152,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: tokens.glassSurface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: tokens.glassBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    box(0.45, 14),
                    box(0.75, 28, radius: 10),
                    box(0.95, 42, radius: 12),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            ...List<Widget>.generate(
              widget.itemCount,
              (int _) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: tokens.glassSurface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: tokens.glassBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      box(0.55, 14),
                      const SizedBox(height: 10),
                      box(0.9, 12),
                      const SizedBox(height: 6),
                      box(0.35, 10),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: GlassCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: tokens.softAccent,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: tokens.glassBorder),
                ),
                child: Icon(icon, size: 28, color: tokens.accent),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                message,
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              if (actionLabel != null && onAction != null) ...<Widget>[
                const SizedBox(height: 18),
                PremiumButton(
                  label: actionLabel!,
                  variant: PremiumButtonVariant.secondary,
                  fullWidth: false,
                  height: 42,
                  onPressed: onAction,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    this.title = 'Unable to Load',
    required this.message,
    this.onRetry,
    this.retryLabel = 'Retry',
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: GlassCard(
            borderColor: const Color(0x66DC2E3F),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 52,
                  height: 52,
                  decoration: const BoxDecoration(
                    color: AppColors.dangerSoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.error_outline_rounded,
                    color: AppColors.danger,
                    size: 26,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
                if (onRetry != null) ...<Widget>[
                  const SizedBox(height: 18),
                  PremiumButton(
                    label: retryLabel,
                    icon: Icons.refresh_rounded,
                    onPressed: onRetry,
                    variant: PremiumButtonVariant.secondary,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class NotificationTile extends StatelessWidget {
  const NotificationTile({
    super.key,
    required this.title,
    required this.message,
    required this.category,
    required this.timestampLabel,
    required this.read,
    this.isUrgent = false,
    this.onTap,
  });

  final String title;
  final String message;
  final String category;
  final String timestampLabel;
  final bool read;
  final bool isUrgent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    return GlassCard(
      borderColor: read
          ? tokens.glassBorder
          : (tokens.isDark
              ? const Color(0x8000D2FF)
              : const Color(0x80006E6F)),
      backgroundColor: read
          ? tokens.glassSurface
          : (tokens.isDark
              ? const Color(0xEB0E223B)
              : const Color(0xF5F2FAFA)),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (!read)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: PulseDot(color: tokens.accent, size: 9),
                ),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: read ? FontWeight.w600 : FontWeight.w700,
                      ),
                ),
              ),
              EdufyiStatusBadge(
                label: category.replaceAll('_', ' '),
                tone: isUrgent ? BadgeTone.warning : BadgeTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: tokens.textMuted,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            timestampLabel,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class AnimatedProgressIndicator extends StatelessWidget {
  const AnimatedProgressIndicator({
    super.key,
    required this.value,
    this.height = 7,
    this.color,
    this.trackColor,
  });

  final double value;
  final double height;
  final Color? color;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final clamped = value.clamp(0.0, 1.0);
    final reduce = EdufyiMotion.reduceMotion(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: reduce ? clamped : 0, end: clamped),
      duration: reduce ? Duration.zero : const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double animVal, Widget? _) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: height,
            width: double.infinity,
            color: trackColor ?? tokens.surfaceSunken,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: animVal,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: color == null
                        ? AppColors.cyanAccentGradient
                        : LinearGradient(colors: <Color>[color!, color!]),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class AnimatedNumberCounter extends StatelessWidget {
  const AnimatedNumberCounter({
    super.key,
    required this.value,
    this.style,
    this.suffix = '',
    this.prefix = '',
    this.decimals = 0,
  });

  final num value;
  final TextStyle? style;
  final String suffix;
  final String prefix;
  final int decimals;

  @override
  Widget build(BuildContext context) {
    final reduce = EdufyiMotion.reduceMotion(context);
    final endVal = value.toDouble();
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: reduce ? endVal : 0, end: endVal),
      duration: reduce ? Duration.zero : const Duration(milliseconds: 550),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double v, Widget? _) {
        final formatted = decimals > 0
            ? v.toStringAsFixed(decimals)
            : v.round().toString();
        return Text(
          '$prefix$formatted$suffix',
          style: (style ?? Theme.of(context).textTheme.headlineMedium)?.copyWith(
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        );
      },
    );
  }
}
