import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'app_card.dart';

class ChartSeries {
  const ChartSeries(this.name, this.color, this.values);
  final String name;
  final Color color;
  final List<double> values;
}

/// Dependency-free grouped bar chart (no charting package to keep up to date, RTL-correct, accessible).
class BarsChart extends StatelessWidget {
  const BarsChart({super.key, required this.labels, required this.series, this.height = 140, this.format, this.maxValue});
  final List<String> labels;
  final List<ChartSeries> series;
  final double height;
  final String Function(double)? format;
  final double? maxValue;

  @override
  Widget build(BuildContext context) {
    var top = maxValue ?? 0;
    if (maxValue == null) {
      for (final s in series) {
        for (final v in s.values) {
          if (v > top) top = v;
        }
      }
    }
    if (top <= 0) top = 1;
    String fmt(double v) => format != null ? format!(v) : v.round().toString();

    final summary = [
      for (final s in series) '${s.name}: ${[for (var i = 0; i < labels.length; i++) '${labels[i]} ${fmt(s.values[i])}'].join('، ')}',
    ].join(' / ');

    return Semantics(
      label: summary,
      child: ExcludeSemantics(
        child: Column(children: [
          SizedBox(
            height: height,
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < labels.length; i++)
                Expanded(
                  child: Column(children: [
                    Expanded(
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        for (final s in series)
                          Flexible(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              child: Column(children: [
                                Text(s.values[i] == 0 ? '' : fmt(s.values[i]),
                                    style: const TextStyle(fontSize: 10, color: AppColors.muted, height: 1.2)),
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: FractionallySizedBox(
                                      heightFactor: (s.values[i] / top).clamp(0.02, 1.0),
                                      widthFactor: 1,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: s.values[i] == 0 ? AppColors.beige : s.color,
                                          borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ]),
                            ),
                          ),
                      ]),
                    ),
                    const SizedBox(height: 4),
                    Text(labels[i], style: AppText.statLabel.copyWith(fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ]),
                ),
            ]),
          ),
          if (series.length > 1) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 16, children: [
              for (final s in series)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: s.color, borderRadius: BorderRadius.circular(3))),
                  const SizedBox(width: 6),
                  Text(s.name, style: AppText.statLabel),
                ]),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// Titled card holding a chart.
class ChartCard extends StatelessWidget {
  const ChartCard({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: AppText.sectionTitle),
          const SizedBox(height: 12),
          child,
        ]),
      );
}
