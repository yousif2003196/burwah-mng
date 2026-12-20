import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/unassigned_reviews/data/unassigned_reviews_api.dart';
import 'package:barwah_app/features/unassigned_reviews/presentation/screens/unassigned_review_action_screen.dart';
import 'package:barwah_app/features/unassigned_reviews/presentation/widgets/unassigned_review_common.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/provider_applications_screen.dart';
import 'package:barwah_app/features/wasalny_rides/presentation/screens/wasalny_providers_screen.dart';

/// «عناصر بدون مشرف»: ads, service requests, Wasalny requests/rides and
/// provider join applications waiting in an area with no supervisor of their
/// section. The executive manager sees all of them: he assigns the review to a
/// supervisor of the same section (same governorate first), or — when the
/// section has none at all — reviews it himself. A traffic manager sees the
/// ones inside his area and can assign them to his own supervisors. An item
/// goes back to its area supervisor by itself once one is added there.
class UnassignedReviewsScreen extends StatefulWidget {
  const UnassignedReviewsScreen({super.key, this.focusId});

  /// The record a notification pointed at: shown first and highlighted.
  final int? focusId;

  @override
  State<UnassignedReviewsScreen> createState() => _UnassignedReviewsScreenState();
}

class _UnassignedReviewsScreenState extends State<UnassignedReviewsScreen> {
  /// open | assigned
  String _status = 'open';
  String? _kind;
  UrJson _counts = const {};

  /// Kinds whose filter chips show, as the server sends them: a traffic
  /// manager gets his own sections only (none for the merchants one), the
  /// general manager and the executive get all. Empty until the first load.
  List<String> _kinds = const [];

  /// For the executive: the general traffic manager who handles the items still
  /// waiting for assignment (they are hidden from him while one exists).
  UrJson? _generalManager;
  late final RemoteCubit<UrJson> _cubit = RemoteCubit<UrJson>(_loader)..load();

  UrResult<UrJson> _loader() async {
    final result = await urApi.list(status: _status, kind: _kind);
    result.fold((_) {}, (data) {
      if (mounted) {
        setState(() {
          _counts = data.obj('counts');
          _kinds = data.strs('kinds');
          _generalManager = data.objOrNull('generalManager');
        });
      }
    });
    return result;
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _setStatus(String status) {
    setState(() => _status = status);
    _cubit.load();
  }

  void _setKind(String? kind) {
    setState(() => _kind = kind);
    _cubit.load();
  }

  bool get _isManager => AuthSession.backendRole == 'SupervisorOfGovernorate';

  /// Join applications are decided on their own screen (with the documents).
  Future<void> _openApplication(UrJson item) async {
    final id = item.integer('itemId');
    final Widget page = item.str('kind') == 'provider_wasalny'
        ? WasalnyProviderDetailsScreen(applicationId: id)
        : ProviderApplicationsScreen(focusId: id);
    await pushPage<void>(context, page);
    _cubit.load();
  }

  Future<void> _act(UrJson item, UnassignedReviewAction action) async {
    final done = await pushPage<bool>(context, UnassignedReviewActionScreen(item: item, action: action));
    if (done == true) _cubit.load();
  }

  List<UrJson> _ordered(List<UrJson> items) {
    final focus = widget.focusId;
    if (focus == null) return items;
    return [
      ...items.where((i) => i.integer('id') == focus),
      ...items.where((i) => i.integer('id') != focus),
    ];
  }

  @override
  Widget build(BuildContext context) {
    String withCount(String label, String key) => _counts.containsKey(key) ? '$label · ${_counts.integer(key)}' : label;
    const statuses = ['open', 'assigned'];
    return OpsPage(
      title: tr(context, 'عناصر بدون مشرف', 'Items without a supervisor'),
      subtitle: _isManager
          ? tr(context, 'في نطاقك ومفيش مشرف من القسم يغطيها', 'In your area with no supervisor of the section')
          : tr(context, 'مناطق مفيهاش مشرف من القسم', 'Areas with no supervisor of the section'),
      body: OpsRemoteList<UrJson>(
        cubit: _cubit,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
        header: [
          if (_isManager)
            OpsNote(tr(
              context,
              'دي إعلانات وطلبات وطلبات انضمام في نطاقك ومفيش مشرف من قسمها يغطي مكانها. تقدر تسندها لمشرف من مشرفينك من نفس القسم، أو تطلب مشرف جديد للمنطقة. القرار نفسه عند المدير التنفيذي لو محدش اتسند.',
              'Ads, requests and join applications in your area with no supervisor of their section covering them. Assign them to one of your supervisors of the same section, or request a new supervisor for the area. Otherwise the executive manager decides.',
            ))
          else
          OpsNote(tr(
            context,
            'وزّع المراجعة على مشرف من نفس القسم (اللي من نفس المحافظة الأول) لحد ما يتوفر مشرف للمنطقة. لو القسم مفيهوش ولا مشرف، راجعها بنفسك. أول ما مشرف يتضاف للمنطقة العنصر بيرجعله لوحده.',
            'Assign the review to a supervisor of the same section (same governorate first) until the area has one. If the section has no supervisor at all, review it yourself. Once a supervisor is added to the area, the item goes back to them by itself.',
          )),
          if (!_isManager && _generalManager != null)
            OpsNote(tr(
              context,
              'العناصر اللي مستنية إسناد عند مدير الحركة العام (${_generalManager!.str('name')})، هو اللي بيوزّعها أو يقرر فيها. هنا بتتابع اللي اتسند بس.',
              'Items waiting for assignment are with the general traffic manager (${_generalManager!.str('name')}), who assigns or decides them. Here you follow the assigned ones.',
            )),
          OpsSegmented(
            labels: [
              withCount(tr(context, 'مستني إسناد', 'Waiting'), 'open'),
              withCount(tr(context, 'متسند', 'Assigned'), 'assigned'),
            ],
            index: statuses.indexOf(_status),
            onChanged: (i) => _setStatus(statuses[i]),
          ),
          // فلاتر الأقسام اللي تخص الحساب بس؛ قسم واحد أو مفيش (مدير حركة التجار) = من غير فلاتر.
          if (_kinds.length > 1) ...[
            const SizedBox(height: 12),
            OpsChips(chips: [
              OpsChipData(tr(context, 'الكل', 'All'), selected: _kind == null, onTap: () => _setKind(null)),
              for (final k in _kinds)
                OpsChipData(urKindFilterLabel(context, k), selected: _kind == k, onTap: () => _setKind(k)),
            ]),
          ],
        ],
        builder: (context, data) {
          final items = _ordered(data.objs('items'));
          if (items.isEmpty) {
            return [OpsEmpty(icon: Icons.task_alt, text: tr(context, 'مفيش عناصر هنا', 'Nothing here'))];
          }
          return [
            for (final i in items)
              _UnassignedReviewCard(
                item: i,
                focused: i.integer('id') == widget.focusId,
                onAssign: i.flag('canAssign') ? () => _act(i, UnassignedReviewAction.assign) : null,
                onDecide: i.flag('canDecide') ? () => _act(i, UnassignedReviewAction.decide) : null,
                // طلب الانضمام بيتراجع من شاشته (المستندات والقبول/الرفض). مدير الحركة يفتح وصلني بس (الخدمات للتنفيذي).
                onOpen: i.flag('isProviderApplication') && (!_isManager || i.str('kind') == 'provider_wasalny')
                    ? () => _openApplication(i)
                    : null,
              ),
          ];
        },
      ),
    );
  }
}

class _UnassignedReviewCard extends StatelessWidget {
  const _UnassignedReviewCard({required this.item, required this.focused, this.onAssign, this.onDecide, this.onOpen});

  final UrJson item;
  final bool focused;
  final VoidCallback? onAssign;
  final VoidCallback? onDecide;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final d = item.obj('details');
    final assignedTo = item.objOrNull('assignedTo');
    final image = d.strOrNull('image');
    final price = d.dblOrNull('price');
    final created = item.date('createdAt');
    final description = d.str('description');
    return OpsCard(
      borderColor: focused ? AppColors.primaryDark : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          OpsBadge(urKindLabel(context, item.str('kind')), tone: OpsTone.info),
          if (d.flag('promoted')) OpsBadge(tr(context, 'مروّج · ${d.str('plan')}', 'Promoted · ${d.str('plan')}'), tone: OpsTone.warning),
          if (assignedTo != null) OpsBadge(tr(context, 'متسند', 'Assigned'), tone: OpsTone.success),
        ]),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (image != null && image.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                image,
                width: 64,
                height: 64,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox(width: 64, height: 64),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.str('title'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
              const SizedBox(height: 2),
              Text(
                [urPlaceLabel(context, item.obj('place')), if (created != null) '${dateOf(created)} ${timeOf(created)}'].join(' · '),
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ]),
          ),
        ]),
        if (description.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(description, maxLines: 4, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: AppColors.ink)),
        ],
        const SizedBox(height: 10),
        Wrap(spacing: 18, runSpacing: 8, children: [
          OpsInfo(tr(context, 'صاحبه', 'Owner'), d.str('owner')),
          if (price != null) OpsInfo(tr(context, 'السعر', 'Price'), money(price)),
          if (d.str('category').isNotEmpty) OpsInfo(tr(context, 'القسم', 'Category'), d.str('category')),
          if (d.str('adTitle').isNotEmpty) OpsInfo(tr(context, 'الإعلان', 'Ad'), d.str('adTitle')),
          if (d.str('phone').isNotEmpty) OpsInfo(tr(context, 'الموبايل', 'Phone'), d.str('phone')),
          if (d.str('vehicle').isNotEmpty) OpsInfo(tr(context, 'المركبة', 'Vehicle'), d.str('vehicle')),
        ]),
        if (assignedTo != null) ...[
          const SizedBox(height: 10),
          OpsNote(
            tr(
              context,
              'متسند لـ ${assignedTo.str('name')}${item.str('note').isEmpty ? '' : ' · ${item.str('note')}'}',
              'Assigned to ${assignedTo.str('name')}${item.str('note').isEmpty ? '' : ' · ${item.str('note')}'}',
            ),
            tone: OpsTone.success,
            margin: EdgeInsets.zero,
          ),
        ],
        if (onAssign == null && onDecide == null && onOpen == null && assignedTo == null) ...[
          const SizedBox(height: 10),
          OpsNote(tr(context, 'مفيش إجراء متاح دلوقتي', 'No action available now'), tone: OpsTone.neutral, margin: EdgeInsets.zero),
        ],
        if (onAssign != null || onDecide != null || onOpen != null) ...[
          const SizedBox(height: 12),
          OpsButtonRow(children: [
            if (onOpen != null)
              OpsButton(
                label: tr(context, 'فتح الطلب', 'Open application'),
                kind: OpsButtonKind.tonal,
                onPressed: onOpen,
              ),
            if (onAssign != null)
              OpsButton(
                label: assignedTo == null ? tr(context, 'إسناد لمشرف', 'Assign') : tr(context, 'تغيير المشرف', 'Reassign'),
                onPressed: onAssign,
              ),
            if (onDecide != null)
              OpsButton(
                label: tr(context, 'مراجعة بنفسي', 'Review myself'),
                kind: OpsButtonKind.tonal,
                onPressed: onDecide,
              ),
          ]),
        ],
      ]),
    );
  }
}
