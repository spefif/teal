import 'package:material_ui/material_ui.dart';
import 'package:stocklite/theme/app_colors.dart';

/// Live dynamic 7-day analytics chart computed from actual recorded sales.
/// Never displays fake or predefined points; renders an honest empty state when
/// no sales exist in the last 7 days, and hides the Cost line when [showCost] is false.
class WeeklyAnalyticsChart extends StatelessWidget {
  final List<String> dayLabels;
  final List<double> revenuePoints;
  final List<double> costPoints;
  final String revenueLegend;
  final String costLegend;
  final bool showCost;

  const WeeklyAnalyticsChart({
    super.key,
    required this.dayLabels,
    required this.revenuePoints,
    required this.costPoints,
    required this.revenueLegend,
    required this.costLegend,
    this.showCost = true,
  });

  bool get _hasAnyData {
    for (final double v in revenuePoints) {
      if (v > 0) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!_hasAnyData)
          Container(
            height: 122,
            width: double.infinity,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.milkWarm,
              borderRadius: BorderRadius.circular(AppRadii.sm),
              border: Border.all(color: AppColors.border),
            ),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.show_chart_rounded,
                  size: 22,
                  color: AppColors.plumMid,
                ),
                SizedBox(height: 6),
                Text(
                  'No sales recorded in the last 7 days yet',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.plum,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Record a sale to plot live revenue & cost here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          )
        else
          SizedBox(
            height: 122,
            width: double.infinity,
            child: CustomPaint(
              painter: _DualLinePainter(
                revenue: revenuePoints,
                cost: showCost ? costPoints : const <double>[],
              ),
            ),
          ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: dayLabels
              .map(
                (String d) => Text(
                  d,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 12),
        const Divider(),
        const SizedBox(height: 10),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            _legendDot(AppColors.plum, revenueLegend),
            _legendDot(
              showCost ? AppColors.terracotta : AppColors.textHint,
              costLegend,
            ),
          ],
        ),
      ],
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
            fontFeatures: AppText.tabular,
          ),
        ),
      ],
    );
  }
}

class _DualLinePainter extends CustomPainter {
  final List<double> revenue;
  final List<double> cost;

  const _DualLinePainter({required this.revenue, required this.cost});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint gridPaint = Paint()
      ..color = AppColors.border
      ..strokeWidth = 0.8;
    for (int i = 0; i < 4; i++) {
      final double y = size.height * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    double maxVal = 1.0;
    for (final double v in revenue) {
      if (v > maxVal) maxVal = v;
    }
    for (final double v in cost) {
      if (v > maxVal) maxVal = v;
    }

    _drawSeries(
      canvas,
      size,
      revenue,
      maxVal,
      AppColors.plum,
      const Color(0x20381932),
    );
    if (cost.length >= 2) {
      _drawSeries(
        canvas,
        size,
        cost,
        maxVal,
        AppColors.terracotta,
        const Color(0x1C9E472A),
      );
    }
  }

  void _drawSeries(
    Canvas canvas,
    Size size,
    List<double> values,
    double maxVal,
    Color lineColor,
    Color fillColor,
  ) {
    if (values.length < 2) return;
    final List<Offset> pts = [];
    for (int i = 0; i < values.length; i++) {
      final double x = size.width * (i / (values.length - 1));
      final double norm = (values[i] / maxVal).clamp(0.0, 1.0);
      final double y = size.height - (norm * (size.height - 18)) - 6;
      pts.add(Offset(x, y));
    }

    final Path linePath = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      final Offset prev = pts[i - 1];
      final Offset curr = pts[i];
      final double midX = (prev.dx + curr.dx) / 2;
      linePath.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }

    final Path fillPath = Path.from(linePath)
      ..lineTo(pts.last.dx, size.height)
      ..lineTo(pts.first.dx, size.height)
      ..close();

    canvas.drawPath(fillPath, Paint()..color = fillColor);
    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor
        ..strokeWidth = 2.3
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // Highlight every day that has actual recorded sales
    for (int i = 0; i < pts.length; i++) {
      if (values[i] > 0) {
        canvas.drawCircle(pts[i], 4.2, Paint()..color = AppColors.milkPure);
        canvas.drawCircle(pts[i], 2.7, Paint()..color = lineColor);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DualLinePainter oldDelegate) => true;
}
