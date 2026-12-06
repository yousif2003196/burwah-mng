import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';

class HeadOverviewWorkflowChart extends StatelessWidget {
  final List<DateTime> days;
  final Map<String, List<int>> trends;

  const HeadOverviewWorkflowChart({super.key, required this.days, required this.trends});

  static Map<String, Color> get _colors => <String, Color>{
    'التجار': AppColors.primaryDark,
    'وصلني': AppColors.info,
    'المنتجات': AppColors.success,
    'الخدمات': AppColors.warning,
    'المناديب': AppColors.danger,
  };

  @override
  Widget build(BuildContext context) {
    final hasActivity = trends.values.expand((values) => values).any((v) => v > 0);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.cardBorder),
          borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(headSupervisorText(context,
              arabic: 'مجرى سير العمل حسب القسم',
              english: 'Workflow by department'),
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink)),
          const SizedBox(height: 3),
          Text(headSupervisorText(context,
              arabic: 'قرارات وإجراءات المشرفين يومياً • آخر 7 أيام',
              english: 'Daily supervisor decisions • Last 7 days'),
              style: TextStyle(
                  fontSize: 11, color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.start,
            spacing: 12,
            runSpacing: 7,
            children: [
              for (final entry in _colors.entries)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(headSupervisorText(context,
                      arabic: entry.key,
                      english: switch (entry.key) {
                        'التجار' => 'Merchants',
                        'وصلني' => 'Wasalny',
                        'المنتجات' => 'Products',
                        'المناديب' => 'Couriers',
                        _ => 'Services',
                      }),
                      style: TextStyle(
                          fontSize: 11, color: AppColors.textSecondary)),
                  const SizedBox(width: 4),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                        color: entry.value, shape: BoxShape.circle),
                  ),
                ]),
            ],
          ),
          const SizedBox(height: 7),
          SizedBox(
            height: 150,
            child: CustomPaint(
              painter: _WorkflowChartPainter(trends: trends),
              child: const SizedBox.expand(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 35, right: 5),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final day in days)
                    CountText('${day.day}',
                        style: TextStyle(
                            fontSize: 10, color: AppColors.textMuted)),
                ],
              ),
            ),
          ),
          if (!hasActivity) ...[
            const SizedBox(height: 6),
            Text(headSupervisorText(context,
                arabic: 'لا توجد طلبات مسجلة خلال هذه الفترة بعد.',
                english: 'No requests have been recorded during this period yet.'),
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 11, color: AppColors.textMuted)),
          ],
        ],
      ),
    );
  }
}

class _WorkflowChartPainter extends CustomPainter {
  final Map<String, List<int>> trends;

  const _WorkflowChartPainter({required this.trends});

  static Map<String, Color> get _colors => HeadOverviewWorkflowChart._colors;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 34.0;
    const right = 7.0;
    const top = 8.0;
    const bottom = 7.0;
    final width = size.width - left - right;
    final height = size.height - top - bottom;
    final maxValue = trends.values
        .expand((values) => values)
        .fold<int>(0, (maximum, value) => value > maximum ? value : maximum)
        .toDouble();
    final maxY = maxValue == 0 ? 1.0 : maxValue;
    final gridPaint = Paint()
      ..color = AppColors.surfaceHighlight
      ..strokeWidth = 1;

    for (var line = 0; line <= 3; line++) {
      final y = top + height * line / 3;
      canvas.drawLine(Offset(left, y), Offset(left + width, y), gridPaint);
      final value = (maxY * (3 - line) / 3).round();
      final text = TextPainter(
        text: TextSpan(
          text: '$value',
          style: TextStyle(fontSize: 10, color: AppColors.textMuted),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, Offset(left - text.width - 5, y - text.height / 2));
    }

    for (final entry in _colors.entries) {
      final values = trends[entry.key] ?? const <int>[];
      if (values.isEmpty) continue;
      final path = Path();
      for (var index = 0; index < values.length; index++) {
        final x = left + (values.length <= 1
            ? width / 2
            : width * index / (values.length - 1));
        final y = top + height - height * values[index] / maxY;
        if (index == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(
          path,
          Paint()
            ..color = entry.value
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
      for (var index = 0; index < values.length; index++) {
        final x = left + (values.length <= 1
            ? width / 2
            : width * index / (values.length - 1));
        final y = top + height - height * values[index] / maxY;
        canvas.drawCircle(Offset(x, y), 2.6,
            Paint()..color = entry.value);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WorkflowChartPainter oldDelegate) =>
      oldDelegate.trends != trends;
}
