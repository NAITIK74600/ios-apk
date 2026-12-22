import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

class ChartBarDatum {
  const ChartBarDatum({
    required this.label,
    required this.value,
    this.highlighted = false,
    this.color,
    this.valueLabel,
  });

  final String label;
  final double value;
  final bool highlighted;
  final Color? color;
  final String? valueLabel;
}

class AnimatedBarChart extends StatefulWidget {
  const AnimatedBarChart({
    super.key,
    required this.bars,
    this.height = 148,
    this.maxValue,
    this.unitSuffix = '',
    this.emptyMessage = 'No activity recorded yet',
  });

  final List<ChartBarDatum> bars;
  final double height;
  final double? maxValue;
  final String unitSuffix;
  final String emptyMessage;

  @override
  State<AnimatedBarChart> createState() => _AnimatedBarChartState();
}

class _AnimatedBarChartState extends State<AnimatedBarChart> {
  int? _selectedIndex;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    if (widget.bars.isEmpty) {
      return SizedBox(
        height: widget.height,
        child: Center(
          child: Text(
            widget.emptyMessage,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: tokens.textMuted,
                ),
          ),
        ),
      );
    }

    final rawMax = widget.maxValue ??
        widget.bars.fold<double>(
          1.0,
          (double prev, ChartBarDatum item) =>
              item.value > prev ? item.value : prev,
        );
    final safeMax = rawMax <= 0 ? 1.0 : rawMax;
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: disableAnim ? 1.0 : 0.0, end: 1.0),
      duration: disableAnim
          ? Duration.zero
          : const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double factor, Widget? _) {
        final activeIdx = _selectedIndex != null &&
                _selectedIndex! >= 0 &&
                _selectedIndex! < widget.bars.length
            ? _selectedIndex
            : null;
        final activeDatum = activeIdx != null ? widget.bars[activeIdx] : null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (activeDatum != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.softAccent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${activeDatum.label}: ${activeDatum.valueLabel ?? '${activeDatum.value.toStringAsFixed(activeDatum.value == activeDatum.value.roundToDouble() ? 0 : 1)}${widget.unitSuffix}'}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: tokens.accent,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ),
              ),
            SizedBox(
              height: widget.height,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  for (int i = 0; i < widget.bars.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() {
                          _selectedIndex = _selectedIndex == i ? null : i;
                        }),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: _SingleChartBar(
                            datum: widget.bars[i],
                            maxValue: safeMax,
                            animFactor: factor,
                            selected: _selectedIndex == i,
                            unitSuffix: widget.unitSuffix,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SingleChartBar extends StatelessWidget {
  const _SingleChartBar({
    required this.datum,
    required this.maxValue,
    required this.animFactor,
    required this.selected,
    required this.unitSuffix,
  });

  final ChartBarDatum datum;
  final double maxValue;
  final double animFactor;
  final bool selected;
  final String unitSuffix;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final ratio = (datum.value / maxValue).clamp(0.0, 1.0) * animFactor;
    final barColor = datum.color ??
        (selected || datum.highlighted
            ? AppColors.accentCyan
            : tokens.accent);

    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: <Widget>[
        Text(
          datum.valueLabel ??
              (datum.value > 0
                  ? '${datum.value.toStringAsFixed(datum.value == datum.value.roundToDouble() ? 0 : 1)}$unitSuffix'
                  : '0'),
          maxLines: 1,
          overflow: TextOverflow.clip,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 10,
                color: selected ? barColor : tokens.textMuted,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: selected ? 20 : 16,
              decoration: BoxDecoration(
                color: tokens.surfaceSunken,
                borderRadius: BorderRadius.circular(999),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.bottomCenter,
                heightFactor: math.max(ratio, datum.value > 0 ? 0.08 : 0.04),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    color: barColor,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          datum.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 10.5,
                color: selected ? tokens.textPrimary : tokens.textMuted,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
        ),
      ],
    );
  }
}

class AnimatedRingChart extends StatelessWidget {
  const AnimatedRingChart({
    super.key,
    required this.progress,
    required this.centerValue,
    this.centerLabel,
    this.size = 96,
    this.strokeWidth = 9,
    this.color,
    this.secondaryColor,
    this.trackColor,
  });

  final double progress;
  final String centerValue;
  final String? centerLabel;
  final double size;
  final double strokeWidth;
  final Color? color;
  final Color? secondaryColor;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final tokens = EdufyiThemeTokens.of(context);
    final clamped = progress.clamp(0.0, 1.0);
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: disableAnim ? clamped : 0.0, end: clamped),
      duration: disableAnim
          ? Duration.zero
          : const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double value, Widget? _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RingPainter(
              progress: value,
              strokeWidth: strokeWidth,
              startColor: color ?? tokens.accent,
              endColor: secondaryColor ?? AppColors.accentCyan,
              trackColor: trackColor ?? tokens.surfaceSunken,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    centerValue,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: tokens.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                  ),
                  if (centerLabel != null)
                    Text(
                      centerLabel!,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: tokens.textMuted,
                            fontSize: 10,
                          ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.startColor,
    required this.endColor,
    required this.trackColor,
  });

  final double progress;
  final double strokeWidth;
  final Color startColor;
  final Color endColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0.005) {
      return;
    }

    final arcPaint = Paint()
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: (3 * math.pi) / 2,
        colors: <Color>[startColor, endColor, startColor],
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.startColor != startColor ||
      oldDelegate.endColor != endColor ||
      oldDelegate.trackColor != trackColor;
}
