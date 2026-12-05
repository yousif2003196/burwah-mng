import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart';

/// Workflow flowchart (TM_Flow.png), last 7 days: supervisors → their
/// decisions (approved / held / rejected with shares) → approved is
/// published, held and rejected land in "All requests" → your decisions.
/// Filters: city (server) and department (client side).
class TmFlowScreen extends StatefulWidget {
  const TmFlowScreen({super.key, this.initialCityId});
  final int? initialCityId;

  @override
  State<TmFlowScreen> createState() => _TmFlowScreenState();
}

class _TmFlowScreenState extends State<TmFlowScreen> {
  late int? _cityId = widget.initialCityId;
  String? _type; // null = all departments
  late final _cubit = RemoteCubit<Json>(() => tmApi.flow(cityId: _cityId))..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'مجرى سير العمل', 'Workflow'),
      subtitle: tr(context, 'اختار المنطقة والقسم والبيانات بتتغير', 'Pick a city and department'),
      body: OpsRemoteList<Json>(
        cubit: _cubit,
        header: [
          TmCityFilter(
            cityId: _cityId,
            onChanged: (id) {
              setState(() => _cityId = id);
              _cubit.load();
            },
          ),
          OpsChips(chips: [
            OpsChipData(tr(context, 'كل الأقسام', 'All departments'), selected: _type == null, onTap: () => setState(() => _type = null)),
            for (final t in tmTypes.where((t) => t != 'couriers'))
              OpsChipData(tmTypeLabel(context, t), selected: _type == t, onTap: () => setState(() => _type = t)),
          ]),
        ],
        builder: (context, data) {
          final nodes = data.objs('nodes').where((n) => _type == null || n.str('type') == _type).toList();
          int sum(int Function(Json n) f) => nodes.fold(0, (a, n) => a + f(n));
          final supervisors = sum((n) => n.integer('supervisors'));
          final online = sum((n) => n.integer('online'));
          final approved = sum((n) => n.obj('decisions').integer('approved'));
          final held = sum((n) => n.obj('decisions').integer('held'));
          final rejected = sum((n) => n.obj('decisions').integer('rejected'));
          final waiting = sum((n) => n.integer('waitingForMe'));
          final confirm = sum((n) => n.obj('myDecisions').integer('confirm'));
          final accept = sum((n) => n.obj('myDecisions').integer('accept'));
          final reject = sum((n) => n.obj('myDecisions').integer('reject'));
          final redirect = sum((n) => n.obj('myDecisions').integer('redirect'));
          final total = approved + held + rejected;
          String pct(int v) => total == 0 ? '0%' : '${(v * 100 / total).round()}%';

          return [
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(tr(context, 'آخر ${data.integer('days', 7)} أيام', 'Last ${data.integer('days', 7)} days'),
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ),
            Center(
              child: SizedBox(
                width: 260,
                child: _FlowNode(
                  icon: Icons.groups_outlined,
                  title: tr(context, 'المشرفين', 'Supervisors'),
                  value: '$supervisors',
                  hint: tr(context, '$online متصل', '$online online'),
                  color: AppColors.info,
                  rounded: true,
                ),
              ),
            ),
            const _DownArrow(),
            Center(
              child: SizedBox(
                width: 300,
                child: _FlowNode(
                  icon: Icons.visibility_outlined,
                  title: tr(context, 'قرارات المشرفين', "Supervisors' decisions"),
                  value: '$total',
                  hint: tr(context, 'قرار', 'decisions'),
                  color: AppColors.warningDark,
                ),
              ),
            ),
            const _DownArrow(),
            _Branches(
              percents: [pct(approved), pct(held), pct(rejected)],
              colors: [AppColors.success, AppColors.warningDark, AppColors.danger],
              diamondLabel: tr(context, 'قرار\nالمشرف', 'Supervisor\ndecision'),
            ),
            Row(children: [
              Expanded(child: _FlowNode(icon: Icons.check, title: tr(context, 'مقبول', 'Approved'), value: '$approved', color: AppColors.success)),
              const SizedBox(width: 8),
              Expanded(child: _FlowNode(icon: Icons.pause, title: tr(context, 'معلّق', 'On hold'), value: '$held', color: AppColors.warningDark)),
              const SizedBox(width: 8),
              Expanded(child: _FlowNode(icon: Icons.close, title: tr(context, 'مرفوض', 'Rejected'), value: '$rejected', color: AppColors.danger)),
            ]),
            const _Merge(),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: _FlowNode(icon: Icons.arrow_forward, title: tr(context, 'منشور', 'Published'), value: '$approved', color: AppColors.success, rounded: true),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Column(children: [
                  _FlowNode(
                    icon: Icons.inbox_outlined,
                    title: tr(context, 'كل الطلبات · عندك', 'All requests · yours'),
                    value: '${held + rejected}',
                    hint: tr(context, '$waiting مستنية قرارك', '$waiting waiting for you'),
                    color: AppColors.primaryDark,
                    strong: true,
                  ),
                  const _DownArrow(),
                  _FlowNode(
                    icon: Icons.gavel,
                    title: tr(context, 'قرارك', 'Your decisions'),
                    value: '${confirm + accept + reject + redirect}',
                    hint: tr(context, 'اتأكد $confirm · اتقبل $accept · اترفض $reject · اتوجّه $redirect',
                        'Confirmed $confirm · accepted $accept · rejected $reject · redirected $redirect'),
                    color: AppColors.primaryDark,
                    dark: true,
                  ),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            if (waiting > 0)
              OpsNote(
                tr(context, '$waiting طلب معلّق أو مرفوض مستني قرارك في كل الطلبات.',
                    '$waiting held or rejected requests are waiting for you in All requests.'),
                tone: OpsTone.warning,
              ),
          ];
        },
      ),
    );
  }
}

class _FlowNode extends StatelessWidget {
  const _FlowNode({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
    this.hint,
    this.rounded = false,
    this.strong = false,
    this.dark = false,
  });

  final IconData icon;
  final String title;
  final String value;
  final String? hint;
  final Color color;
  final bool rounded;
  final bool strong;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final ink = dark ? onDark : AppColors.ink;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: dark ? AppColors.primaryDark : AppColors.surface,
        borderRadius: BorderRadius.circular(rounded ? 28 : 18),
        border: Border.all(color: dark ? AppColors.primaryDark : (strong ? AppColors.ink : color.withValues(alpha: 0.35)), width: strong ? 1.4 : 1),
      ),
      child: Row(children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: dark ? Colors.white.withValues(alpha: 0.12) : color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 20, color: dark ? onDark : color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: ink)),
            Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22, color: ink, height: 1.15)),
            if (hint != null)
              Text(hint!, style: TextStyle(fontSize: 11, color: dark ? onDarkMuted : AppColors.textSecondary)),
          ]),
        ),
      ]),
    );
  }
}

class _DownArrow extends StatelessWidget {
  const _DownArrow();

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 34,
        child: CustomPaint(painter: _LinesPainter(lines: const [[Offset(0.5, 0), Offset(0.5, 1)]], arrowAtEnd: const [true])),
      );
}

/// Diamond plus three arrows to the approved / held / rejected columns.
class _Branches extends StatelessWidget {
  const _Branches({required this.percents, required this.colors, required this.diamondLabel});

  final List<String> percents;
  final List<Color> colors;
  final String diamondLabel;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // Column centers as fractions from the start edge.
    double x(double fromStart) => rtl ? 1 - fromStart : fromStart;
    return SizedBox(
      height: 150,
      child: Stack(alignment: Alignment.topCenter, children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _LinesPainter(
              lines: [
                [const Offset(0.5, 0.3), Offset(x(1 / 6), 0.3), Offset(x(1 / 6), 1)],
                [const Offset(0.5, 0.3), const Offset(0.5, 1)],
                [const Offset(0.5, 0.3), Offset(x(5 / 6), 0.3), Offset(x(5 / 6), 1)],
              ],
              arrowAtEnd: const [true, true, true],
            ),
          ),
        ),
        Positioned(
          top: 13,
          child: Transform.rotate(
            angle: 0.785398,
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: AppColors.primaryDark, borderRadius: BorderRadius.circular(6)),
            ),
          ),
        ),
        Positioned(
          top: 30,
          child: Text(diamondLabel,
              textAlign: TextAlign.center, style: TextStyle(color: onDark, fontWeight: FontWeight.w800, fontSize: 11.5, height: 1.2)),
        ),
        for (final (i, f) in [(0, 1 / 6), (1, 0.5), (2, 5 / 6)])
          Positioned.fill(
            child: Align(
              alignment: Alignment(x(f) * 2 - 1 + (i == 1 ? 0.12 : 0), i == 1 ? 0.35 : 0.1),
              child: Text(percents[i], style: TextStyle(fontWeight: FontWeight.w800, color: colors[i])),
            ),
          ),
      ]),
    );
  }
}

/// Held + rejected join and point to "All requests"; approved goes down to
/// "Published".
class _Merge extends StatelessWidget {
  const _Merge();

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    double x(double fromStart) => rtl ? 1 - fromStart : fromStart;
    // Published sits under approved (start third); "All requests" spans the
    // other two thirds, centered at 2/3 from the start.
    final mergeX = x(2 / 3 + 0.01);
    return SizedBox(
      height: 46,
      child: CustomPaint(
        painter: _LinesPainter(
          lines: [
            [Offset(x(1 / 6), 0), Offset(x(1 / 6), 1)],
            [Offset(x(0.5), 0), Offset(x(0.5), 0.45), Offset(x(5 / 6), 0.45), Offset(x(5 / 6), 0)],
            [Offset(mergeX, 0.45), Offset(mergeX, 1)],
          ],
          arrowAtEnd: const [true, false, true],
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

/// Polylines in fractions of the box, with an optional arrow head at the end.
class _LinesPainter extends CustomPainter {
  const _LinesPainter({required this.lines, required this.arrowAtEnd});

  final List<List<Offset>> lines;
  final List<bool> arrowAtEnd;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.textMuted
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final head = Paint()..color = AppColors.textMuted;
    for (var i = 0; i < lines.length; i++) {
      final pts = [for (final p in lines[i]) Offset(p.dx * size.width, p.dy * size.height)];
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final p in pts.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
      if (arrowAtEnd[i]) {
        final end = pts.last;
        canvas.drawPath(
          Path()
            ..moveTo(end.dx - 6, end.dy - 9)
            ..lineTo(end.dx + 6, end.dy - 9)
            ..lineTo(end.dx, end.dy)
            ..close(),
          head,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LinesPainter old) => old.lines != lines;
}
