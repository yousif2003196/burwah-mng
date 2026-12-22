import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/chat_media.dart' show ChatImageViewer;

/// قرار ينفع يتاخد من صفحة التفاصيل. [run] بيرجع true لو القرار اتسجل (الصفحة بتتقفل).
class EscalationAction {
  const EscalationAction({required this.label, required this.run, this.kind = OpsButtonKind.primary});

  final String label;
  final OpsButtonKind kind;
  final Future<bool> Function() run;
}

/// تفاصيل أي تصعيد (شكوى، إعلان، طلب، مقدم خدمة، تاجر...): الموضوع نفسه بصوره وبياناته وأطرافه،
/// سبب التصعيد، وخط سيره (المشرف ← مدير الحركة ← المدير التنفيذي). نفس الصفحة لمدير الحركة
/// والمدير التنفيذي (بقراراتهم في [actions]) وللمشرف اللي صعّد (عرض بس).
/// بترجع true لو اتاخد قرار.
class EscalationDetailsScreen extends StatefulWidget {
  const EscalationDetailsScreen({super.key, required this.id, this.actions = const []});

  final int id;

  /// بتظهر طول ما التصعيد مستني قرار بس.
  final List<EscalationAction> actions;

  @override
  State<EscalationDetailsScreen> createState() => _EscalationDetailsScreenState();
}

class _EscalationDetailsScreenState extends State<EscalationDetailsScreen> {
  late final RemoteCubit<Map<String, dynamic>> _cubit = RemoteCubit<Map<String, dynamic>>(
    () => OpsApi.guard(() async => asJson(await sl<OpsApi>().get('api/SupervisorEscalations/${widget.id}/details'))),
  )..load();
  bool _busy = false;

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _run(EscalationAction action) async {
    setState(() => _busy = true);
    final done = await action.run();
    if (!mounted) return;
    setState(() => _busy = false);
    if (done) Navigator.of(context).pop(true);
  }

  Future<void> _call(String phone) async {
    final failed = tr(context, 'تعذر فتح الاتصال بالرقم $phone', 'Could not call $phone');
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (await launchUrl(Uri(scheme: 'tel', path: phone))) return;
    } on Object catch (error) {
      debugPrint('Call failed: $error');
    }
    messenger.showSnackBar(SnackBar(content: Text(failed)));
  }

  @override
  Widget build(BuildContext context) => OpsPage(
        title: tr(context, 'تفاصيل التصعيد', 'Escalation details'),
        body: OpsRemoteList<Map<String, dynamic>>(
          cubit: _cubit,
          builder: (context, data) {
            final escalation = data.obj('escalation');
            final item = data.objOrNull('item');
            return [
              _header(context, escalation),
              if (item == null)
                OpsNote(tr(context, 'مفيش عنصر مرتبط بالتصعيد ده (تصعيد عام أو العنصر اتمسح).',
                    'No linked item (a general escalation, or it was deleted).'))
              else
                ..._item(context, item),
              OpsSectionTitle(tr(context, 'خط سير التصعيد', 'Escalation path')),
              _timeline(context, data.objs('timeline'), escalation),
              if (escalation.integer('status', -1) == 0)
                for (final action in widget.actions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SizedBox(
                      width: double.infinity,
                      child: OpsButton(
                          label: action.label, kind: action.kind, onPressed: _busy ? null : () => _run(action)),
                    ),
                  ),
            ];
          },
        ),
      );

  Widget _header(BuildContext context, Map<String, dynamic> e) {
    final pending = e.integer('status', -1) == 0;
    return OpsCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          OpsBadge(e.str('departmentName', '—'), tone: OpsTone.info),
          OpsBadge(e.str('statusText', '—'), tone: pending ? OpsTone.warning : OpsTone.success),
        ]),
        const SizedBox(height: 8),
        Text(e.str('title', '—'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.ink)),
        const SizedBox(height: 6),
        Text(
          [
            e.str('supervisorName', '—'),
            if (e.str('governorate').isNotEmpty) e.str('governorate'),
            ago(context, e.date('createdAt')),
          ].join(' · '),
          style: TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        const SizedBox(height: 10),
        OpsNote('${tr(context, 'سبب التصعيد', 'Reason')}: ${e.str('reason', '—')}',
            tone: OpsTone.warning, margin: EdgeInsets.zero),
      ]),
    );
  }

  List<Widget> _item(BuildContext context, Map<String, dynamic> item) {
    final images = item.strs('images').where((u) => u.startsWith('http')).toList();
    return [
      OpsSectionTitle(_typeLabel(context, item.str('type'))),
      OpsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Text(item.str('title', '—'),
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
            ),
            if (item.str('status').isNotEmpty) ...[const SizedBox(width: 8), OpsBadge(item.str('status'))],
          ]),
          if (item.str('description').isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(item.str('description'), style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary)),
          ],
          if (images.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 96,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: images.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => _photo(images[i]),
              ),
            ),
          ],
          for (final f in item.objs('fields')) ...[
            const SizedBox(height: 10),
            OpsInfo(f.str('label'), f.str('value')),
          ],
        ]),
      ),
      for (final p in item.objs('people')) _person(p),
    ];
  }

  Widget _photo(String url) => InkWell(
        onTap: () => pushPage<void>(context, ChatImageViewer(url: url)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(
            url,
            width: 96,
            height: 96,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              width: 96,
              height: 96,
              color: AppColors.surfaceLight,
              child: Icon(Icons.broken_image_outlined, color: AppColors.textMuted),
            ),
          ),
        ),
      );

  Widget _person(Map<String, dynamic> p) {
    final phone = p.str('phone');
    return OpsCard(
      child: Row(children: [
        OpsAvatar(name: p.str('name', '—'), image: p.strOrNull('image')),
        const SizedBox(width: 10),
        Expanded(child: OpsInfo(p.str('role'), [p.str('name', '—'), if (phone.isNotEmpty) phone].join('\n'))),
        if (phone.isNotEmpty)
          IconButton(
            onPressed: () => _call(phone),
            tooltip: tr(context, 'اتصال', 'Call'),
            icon: Icon(Icons.call_outlined, color: AppColors.infoDark),
          ),
      ]),
    );
  }

  Widget _timeline(BuildContext context, List<Map<String, dynamic>> steps, Map<String, dynamic> e) => OpsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final s in steps)
            _step(
              Icons.check_circle,
              AppColors.successDark,
              s.str('title'),
              [if (s.str('by').isNotEmpty) s.str('by'), ago(context, s.date('at'))].join(' · '),
              s.str('note'),
            ),
          if (e.integer('status', -1) == 0)
            _step(Icons.hourglass_top_rounded, AppColors.warningDark, e.str('statusText'), '', ''),
        ]),
      );

  Widget _step(IconData icon, Color color, String title, String by, String note) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.ink)),
              if (by.isNotEmpty) Text(by, style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
              if (note.isNotEmpty)
                Text(note, style: TextStyle(fontSize: 12.5, height: 1.5, color: AppColors.textSecondary)),
            ]),
          ),
        ]),
      );

  static String _typeLabel(BuildContext context, String type) => switch (type) {
        'ticket' => tr(context, 'الشكوى', 'Complaint'),
        'service' => tr(context, 'طلب الخدمة', 'Service request'),
        'provider' => tr(context, 'مقدم الخدمة', 'Provider'),
        'order' => tr(context, 'الطلب', 'Order'),
        'wasalny_request' => tr(context, 'طلب وصلني', 'Wasalny request'),
        'ad' => tr(context, 'الإعلان', 'Ad'),
        'product' => tr(context, 'المنتج', 'Product'),
        'merchant' => tr(context, 'التاجر', 'Merchant'),
        _ => tr(context, 'التفاصيل', 'Details'),
      };
}
