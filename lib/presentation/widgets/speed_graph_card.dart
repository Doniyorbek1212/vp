import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../domain/models/vpn_status.dart';
import 'glass_card.dart';

class SpeedGraphCard extends StatelessWidget {
  const SpeedGraphCard({
    super.key,
    required this.stats,
    required this.history,
    required this.title,
    required this.downloadLabel,
    required this.uploadLabel,
    required this.totalLabel,
  });

  final VpnStats stats;
  final List<TrafficSample> history;
  final String title;
  final String downloadLabel;
  final String uploadLabel;
  final String totalLabel;

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).textTheme.bodySmall?.color;

    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontSize: 14),
              ),
              const Spacer(),
              Text(
                '$totalLabel: ${Formatters.formatBytes(stats.totalBytes)}',
                style: TextStyle(
                  fontSize: 12,
                  color: secondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _SpeedMetric(
                  icon: Icons.south_rounded,
                  color: AppColors.primary,
                  label: downloadLabel,
                  value: Formatters.formatSpeed(stats.downloadBps),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _SpeedMetric(
                  icon: Icons.north_rounded,
                  color: AppColors.accentCyan,
                  label: uploadLabel,
                  value: Formatters.formatSpeed(stats.uploadBps),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 76,
            width: double.infinity,
            child: CustomPaint(
              painter: _ThroughputChartPainter(
                history: history,
                downloadColor: AppColors.primary,
                uploadColor: AppColors.accentCyan,
                gridColor: Theme.of(
                  context,
                ).dividerColor.withValues(alpha: 0.45),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpeedMetric extends StatelessWidget {
  const _SpeedMetric({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                value,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ThroughputChartPainter extends CustomPainter {
  _ThroughputChartPainter({
    required this.history,
    required this.downloadColor,
    required this.uploadColor,
    required this.gridColor,
  });

  final List<TrafficSample> history;
  final Color downloadColor;
  final Color uploadColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle horizontal grid lines
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (int i = 1; i <= 3; i++) {
      final y = size.height * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (history.length < 2) return;

    double maxVal = 1000000; // minimum 1 MB/s scale so idle stays flat
    for (final sample in history) {
      maxVal = math.max(maxVal, math.max(sample.downloadBps, sample.uploadBps));
    }
    maxVal *= 1.15;

    _drawSeries(
      canvas,
      size,
      history.map((e) => e.downloadBps).toList(),
      maxVal,
      downloadColor,
      fillArea: true,
    );
    _drawSeries(
      canvas,
      size,
      history.map((e) => e.uploadBps).toList(),
      maxVal,
      uploadColor,
      fillArea: false,
    );
  }

  void _drawSeries(
    Canvas canvas,
    Size size,
    List<double> values,
    double maxVal,
    Color color, {
    required bool fillArea,
  }) {
    final stepX = size.width / (values.length - 1);
    final path = Path();

    for (int i = 0; i < values.length; i++) {
      final x = i * stepX;
      final normalized = (values[i] / maxVal).clamp(0.0, 1.0);
      final y = size.height - (normalized * (size.height - 8)) - 4;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        final prevX = (i - 1) * stepX;
        final prevNorm = (values[i - 1] / maxVal).clamp(0.0, 1.0);
        final prevY = size.height - (prevNorm * (size.height - 8)) - 4;
        final midX = (prevX + x) / 2;
        path.cubicTo(midX, prevY, midX, y, x, y);
      }
    }

    if (fillArea) {
      final fillPath = Path.from(path)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      final fillPaint = Paint()
        ..shader = LinearGradient(
          colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0.0)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Offset.zero & size);
      canvas.drawPath(fillPath, fillPaint);
    }

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _ThroughputChartPainter oldDelegate) => true;
}
