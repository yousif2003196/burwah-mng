import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/assign_courier_tile.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/screens/cod_approvals_screen.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';

/// Assignment (Assign.png): open orders (unassigned / late / area) and a
/// "waiting for the courier" card with a 7-minute countdown. Tapping an order
/// (or its «إسناد» button) opens a sheet with the couriers nearest that order
/// first, so picking one never needs scrolling to the bottom of the list.
class AssignScreen extends StatefulWidget {
  const AssignScreen({super.key, this.focusOrderId});

  /// The order a notification pointed at: it comes first and is outlined.
  final int? focusOrderId;

  @override
  State<AssignScreen> createState() => _AssignScreenState();
}

class _AssignScreenState extends State<AssignScreen> {
  String _filter = 'unassigned';
  int? _cityId;
  late final _orders = RemoteCubit<List<AssignOrder>>(() => csRepo.assignOrders(filter: _filter, cityId: _cityId))..load();
  Timer? _ticker;
  final _expiredSeen = <int>{};

  @override
  void initState() {
    super.initState();
    // Ticks the countdown; reloads when a pending assignment expires.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      final expired = (_orders.data ?? const <AssignOrder>[])
          .map((o) => o.assignment)
          .whereType<PendingAssignment>()
          .where((a) => a.expiresAt != null && a.expiresAt!.isBefore(now.subtract(const Duration(seconds: 2))) && _expiredSeen.add(a.id))
          .isNotEmpty;
      if (expired) _orders.load();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _orders.close();
    super.dispose();
  }

  void _reload() => _orders.reloadWith(() => csRepo.assignOrders(filter: _filter, cityId: _cityId));

  /// شيت الإسناد: المناديب من الأقرب للأبعد للطلب ده، وزرار إسناد جنب كل واحد.
  Future<void> _openAssign(AssignOrder o) async {
    if (o.assignment != null) return; // مستني رد مندوب: الإلغاء من الكارت نفسه.
    final canAssign = context.can(Permission.assignOrders);
    final assigned = await showOpsSheet<bool>(context, (_) => _AssignSheet(order: o, canAssign: canAssign));
    if (assigned == true && mounted) _orders.load();
  }

  @override
  Widget build(BuildContext context) {
    final cities = SupervisorScope.current.value?.cities ?? const <ScopeCity>[];
    return OpsRemoteList<List<AssignOrder>>(
      cubit: _orders,
      header: [
        // طلبات الدفع عند الاستلام اللي لسه مستنية موافقة المشرف قبل ما تروح للمحل والمناديب.
        const CodApprovalsBanner(),
        OpsChips(chips: [
          OpsChipData(tr(context, 'من غير مندوب', 'Unassigned'), selected: _filter == 'unassigned', onTap: () {
            setState(() => _filter = 'unassigned');
            _reload();
          }),
          OpsChipData(tr(context, 'متأخرة', 'Late'), selected: _filter == 'late', onTap: () {
            setState(() => _filter = 'late');
            _reload();
          }),
          for (final c in cities)
            OpsChipData(isArabic(context) ? c.name : c.nameEn, selected: _cityId == c.id, onTap: () {
              setState(() => _cityId = _cityId == c.id ? null : c.id);
              _reload();
            }),
        ]),
      ],
      builder: (context, orders) {
        if (orders.isEmpty) {
          return [OpsEmpty(icon: Icons.inventory_2_outlined, text: tr(context, 'مفيش طلبات مستنية مندوب', 'No orders waiting for a courier'))];
        }
        return [
          for (final o in focusFirst(orders, widget.focusOrderId, (o) => o.id))
            _OrderCard(
              order: o,
              onAssign: () => _openAssign(o),
              onCancelled: _orders.load,
              focused: widget.focusOrderId != null && o.id == widget.focusOrderId,
            ),
        ];
      },
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onAssign, required this.onCancelled, this.focused = false});
  final AssignOrder order;
  final bool focused;
  final VoidCallback onAssign;
  final VoidCallback onCancelled;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final a = o.assignment;
    return OpsCard(
      focused: focused,
      onTap: a == null ? onAssign : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('#${o.id}', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(width: 8),
          if (o.late) OpsBadge(tr(context, 'متأخر', 'Late'), tone: OpsTone.danger),
          const Spacer(),
          OpsBadge(tr(context, 'مستني ${o.waitingMinutes} د', 'Waiting ${o.waitingMinutes} min'), tone: o.late ? OpsTone.danger : OpsTone.warning),
        ]),
        const SizedBox(height: 8),
        _place(Icons.storefront_outlined, tr(context, 'الاستلام', 'Pickup'), [o.pickupName, o.pickupAddress].where((s) => s.isNotEmpty).join(' · ')),
        _place(Icons.location_on_outlined, tr(context, 'التسليم', 'Drop-off'), o.dropoffAddress),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          if (o.distanceKm != null) OpsBadge(tr(context, '${o.distanceKm!.toStringAsFixed(1)} كم', '${o.distanceKm!.toStringAsFixed(1)} km')),
          if (o.cash > 0) OpsBadge(tr(context, 'كاش ${money(o.cash)}', 'Cash ${money(o.cash)}'), tone: OpsTone.warning),
          OpsBadge(money(o.total), tone: OpsTone.info),
          if (o.city.isNotEmpty) OpsBadge(o.city),
        ]),
        if (a != null) ...[
          const SizedBox(height: 10),
          _WaitingCard(assignment: a, onCancelled: onCancelled),
        ] else ...[
          const SizedBox(height: 10),
          OpsButton(
            label: tr(context, 'إسناد لأقرب مندوب', 'Assign to nearest courier'),
            icon: Icons.assignment_ind_outlined,
            height: 40,
            onPressed: onAssign,
          ),
        ],
      ]),
    );
  }

  Widget _place(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Expanded(child: Text('$label: $value', style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary))),
        ]),
      );
}

/// "Waiting for the courier" with the 7-minute countdown. When it runs out
/// (or the courier declines) the server reopens the order.
class _WaitingCard extends StatelessWidget {
  const _WaitingCard({required this.assignment, required this.onCancelled});
  final PendingAssignment assignment;
  final VoidCallback onCancelled;

  @override
  Widget build(BuildContext context) {
    final expires = assignment.expiresAt ?? assignment.assignedAt?.add(const Duration(minutes: 7));
    final left = expires == null ? Duration.zero : expires.difference(DateTime.now());
    final secs = left.inSeconds.clamp(0, 7 * 60);
    final progress = secs / (7 * 60);
    return OpsCard(
      color: AppColors.warningLight,
      borderColor: AppColors.warningBorder,
      margin: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(tr(context, 'مستني رد ${assignment.courierName}', 'Waiting for ${assignment.courierName}'),
                style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.warningDark)),
          ),
          Text('${twoDigits(secs ~/ 60)}:${twoDigits(secs % 60)}',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: AppColors.warningDark, fontFeatures: const [FontFeature.tabularFigures()])),
        ]),
        const SizedBox(height: 6),
        LinearProgressIndicator(value: progress, minHeight: 6, color: AppColors.warning, backgroundColor: AppColors.warningBorder),
        const SizedBox(height: 6),
        Text(
          [
            tr(context, 'لو مقبلش خلال 7 دقايق أو لغى، الطلب يرجع مفتوح.', 'If not accepted within 7 minutes or declined, the order reopens.'),
            if (assignment.outOfZone) tr(context, '(برا نطاقه)', '(outside zone)'),
          ].join(' '),
          style: TextStyle(fontSize: 11.5, color: AppColors.warningDark),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: () async {
              if (await perform(context, csRepo.cancelAssignment(assignment.id))) onCancelled();
            },
            child: Text(tr(context, 'إلغاء الإسناد', 'Cancel assignment'), style: TextStyle(color: AppColors.danger)),
          ),
        ),
      ]),
    );
  }
}

/// شيت المناديب لطلب واحد، من الأقرب للأبعد. بيقفل بـ true بعد إسناد ناجح.
class _AssignSheet extends StatefulWidget {
  const _AssignSheet({required this.order, required this.canAssign});
  final AssignOrder order;
  final bool canAssign;

  @override
  State<_AssignSheet> createState() => _AssignSheetState();
}

class _AssignSheetState extends State<_AssignSheet> {
  late final _candidates = RemoteCubit<List<AssignCandidate>>(() => csRepo.candidates(widget.order.id))..load();

  @override
  void dispose() {
    _candidates.close();
    super.dispose();
  }

  Future<void> _assign(AssignCandidate c) async {
    if (await perform(context, csRepo.assign(widget.order.id, c.id)) && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    return OpsSheetBody(
      icon: Icons.assignment_ind_outlined,
      iconTone: OpsTone.info,
      title: tr(context, 'إسناد طلب #${o.id}', 'Assign order #${o.id}'),
      subtitle: tr(
        context,
        'المناديب من الأقرب للأبعد عن مكان الاستلام${o.pickupName.isEmpty ? '' : ' (${o.pickupName})'}',
        'Couriers nearest to the pickup first${o.pickupName.isEmpty ? '' : ' (${o.pickupName})'}',
      ),
      children: [
        StreamBuilder<RemoteState<List<AssignCandidate>>>(
          stream: _candidates.stream,
          initialData: _candidates.state,
          builder: (context, snap) => switch (snap.data) {
            RemoteLoaded<List<AssignCandidate>>(:final data) => Column(children: [
                if (data.isEmpty) OpsEmpty(icon: Icons.two_wheeler, text: tr(context, 'مفيش مناديب متاحين', 'No couriers available')),
                for (final c in data)
                  _CandidateRow(candidate: c, onAssign: widget.canAssign ? () => _assign(c) : null),
              ]),
            RemoteFailed<List<AssignCandidate>>(:final message) => OpsErrorView(message: message, onRetry: _candidates.load),
            _ => const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
          },
        ),
      ],
    );
  }
}

class _CandidateRow extends StatelessWidget {
  const _CandidateRow({required this.candidate, required this.onAssign});
  final AssignCandidate candidate;
  final VoidCallback? onAssign;

  @override
  Widget build(BuildContext context) {
    final c = candidate;
    final state = c.online ? c.state : 'offline';
    return OpsCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      margin: const EdgeInsets.only(bottom: 8),
      borderColor: c.nearest ? AppColors.success : null,
      child: Column(children: [
        Row(children: [
          OpsAvatar(name: c.name, image: c.image, size: 40, dot: courierStateColor(state)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(c.name, style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink))),
                if (c.nearest) ...[const SizedBox(width: 6), const NearestCourierBadge()],
              ]),
              Text(
                courierDistanceText(context, c.distanceKm),
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.nearest ? AppColors.success : AppColors.ink),
              ),
              CourierOnlineLabel(online: c.online),
              Text(
                [
                  courierStateLabel(context, state),
                  tr(context, 'عهدة ${money(c.cashInHand)}', 'Cash ${money(c.cashInHand)}'),
                ].join(' · '),
                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
              ),
            ]),
          ),
          OpsBadge(c.inZone ? tr(context, 'جوه نطاقه', 'In zone') : tr(context, 'برا نطاقه', 'Out of zone'),
              tone: c.inZone ? OpsTone.success : OpsTone.warning),
        ]),
        if (c.atCashLimit)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: OpsNote(tr(context, 'وصل لحد العهدة', 'At cash limit'), tone: OpsTone.danger, margin: EdgeInsets.zero),
          ),
        const SizedBox(height: 8),
        OpsButton(
          label: tr(context, 'إسناد الطلب لـ ${c.name.split(' ').first}', 'Assign to ${c.name.split(' ').first}'),
          height: 40,
          onPressed: onAssign,
        ),
      ]),
    );
  }
}
