import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

/// One data series for [TrendChart].
class ChartSeries {
  const ChartSeries(this.label, this.color, this.values);
  final String label;
  final Color color;
  final List<double> values;
}

/// Smooth multi-line chart with soft area fills (no chart package needed).
class TrendChart extends StatelessWidget {
  const TrendChart({
    super.key,
    required this.series,
    required this.labels,
    this.height = 190,
  });

  final List<ChartSeries> series;
  final List<String> labels;
  final double height;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 14,
        runSpacing: 6,
        children: [
          for (final s in series)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: s.color,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '${s.label} · ${s.values.fold<double>(0, (a, b) => a + b).toInt()}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
        ],
      ),
      const SizedBox(height: 14),
      SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _TrendPainter(series, labels)),
      ),
    ],
  );
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(this.series, this.labels);
  final List<ChartSeries> series;
  final List<String> labels;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 28.0, bottom = 22.0, top = 6.0;
    final chart = Rect.fromLTRB(
      left,
      top,
      size.width - 4,
      size.height - bottom,
    );
    final maxValue = math.max(
      1.0,
      series.expand((s) => s.values).fold<double>(0, math.max),
    );
    final niceMax = (maxValue <= 4 ? 4 : (maxValue / 4).ceil() * 4).toDouble();
    final grid = Paint()
      ..color = const Color(0xFFDCEFE7)
      ..strokeWidth = 1;
    final textStyle = const TextStyle(color: muted, fontSize: 10);

    for (var i = 0; i <= 4; i++) {
      final y = chart.bottom - chart.height * i / 4;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), grid);
      final tp = TextPainter(
        text: TextSpan(
          text: (niceMax * i / 4).round().toString(),
          style: textStyle,
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(chart.left - tp.width - 6, y - tp.height / 2));
    }
    final count = labels.length;
    if (count == 0) return;
    double xAt(int i) => count == 1
        ? chart.center.dx
        : chart.left + chart.width * i / (count - 1);
    final step = math.max(1, (count / 7).ceil());
    for (var i = 0; i < count; i += step) {
      final tp = TextPainter(
        text: TextSpan(text: labels[i], style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(xAt(i) - tp.width / 2, chart.bottom + 6));
    }

    for (final s in series) {
      if (s.values.isEmpty) continue;
      final points = [
        for (var i = 0; i < s.values.length && i < count; i++)
          Offset(xAt(i), chart.bottom - chart.height * (s.values[i] / niceMax)),
      ];
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length; i++) {
        final p0 = points[i - 1], p1 = points[i];
        final mid = (p0.dx + p1.dx) / 2;
        path.cubicTo(mid, p0.dy, mid, p1.dy, p1.dx, p1.dy);
      }
      final area = Path.from(path)
        ..lineTo(points.last.dx, chart.bottom)
        ..lineTo(points.first.dx, chart.bottom)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              s.color.withValues(alpha: .20),
              s.color.withValues(alpha: 0),
            ],
          ).createShader(chart),
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = s.color
          ..strokeWidth = 2.4
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(points.last, 4, Paint()..color = Colors.white);
      canvas.drawCircle(
        points.last,
        4,
        Paint()
          ..color = s.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) =>
      old.series != series || old.labels != labels;
}

/// Donut chart with a centered total and a legend.
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.values,
    required this.colors,
    required this.labels,
    this.size = 112,
    this.centerLabel = 'Total',
  });

  final List<double> values;
  final List<Color> colors;
  final List<String> labels;
  final double size;
  final String centerLabel;

  @override
  Widget build(BuildContext context) {
    final total = values.fold<double>(0, (a, b) => a + b);
    return Row(
      children: [
        SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _DonutPainter(values, colors),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    total.toInt().toString(),
                    style: const TextStyle(
                      color: navy,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    centerLabel,
                    style: const TextStyle(color: muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < values.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: colors[i % colors.length],
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          labels[i],
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: muted, fontSize: 12.5),
                        ),
                      ),
                      Text(
                        values[i].toInt().toString(),
                        style: const TextStyle(
                          color: navy,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.values, this.colors);
  final List<double> values;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * .14;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final total = values.fold<double>(0, (a, b) => a + b);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = const Color(0xFFE3F3EC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (total <= 0) return;
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      if (values[i] <= 0) continue;
      final sweep = math.pi * 2 * values[i] / total;
      canvas.drawArc(
        rect,
        start + .02,
        math.max(.001, sweep - .04),
        false,
        Paint()
          ..color = colors[i % colors.length]
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = stroke,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.values != values || old.colors != colors;
}

/// Horizontal ranked bars ("Top specialties", "Top tests").
class RankedBars extends StatelessWidget {
  const RankedBars({super.key, required this.items, this.color = green});

  final List<(String, double)> items;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text('No data yet', style: TextStyle(color: muted)),
      );
    }
    final maxValue = items.map((e) => e.$2).fold<double>(1, math.max);
    return Column(
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.$1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: navy,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Text(
                      item.$2.toInt().toString(),
                      style: const TextStyle(
                        color: navy,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: item.$2 / maxValue,
                    minHeight: 8,
                    color: color,
                    backgroundColor: color.withValues(alpha: .12),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
