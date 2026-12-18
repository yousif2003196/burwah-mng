import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';

/// Shared pieces of the traffic manager's requests, decisions and complaints
/// screens (part 3c).

/// Runs a [TrafficManagerApi] action and shows the server's message.
Future<bool> tmRun(BuildContext context, TmResult<OpsResult> Function() call) => runAction(context, () async {
      final result = await call();
      return result.fold(
        (failure) => (ok: false, message: failure.message),
        (r) => (ok: true, message: r.message),
      );
    });

/// Item kinds of `requests`: products | used | services | merchants |
/// merchant_products (a merchant's product) | promotions (a product's paid promotion).
const tmKinds = ['products', 'used', 'services', 'merchants', 'merchant_products', 'promotions', 'wasalny_providers'];

String tmKindLabel(BuildContext context, String kind) => switch (kind) {
      'products' => tr(context, 'منتج جديد', 'New product'),
      'used' => tr(context, 'مستعمل', 'Used'),
      'services' => tr(context, 'خدمة', 'Service'),
      'merchants' => tr(context, 'تاجر', 'Merchant'),
      'merchant_products' => tr(context, 'منتج تاجر', 'Merchant product'),
      'promotions' => tr(context, 'تمويل منتج', 'Product promotion'),
      'wasalny_providers' => tr(context, 'انضمام وصلني', 'Wasalny join request'),
      _ => kind,
    };

/// Plural labels for the kind filter chips.
String tmKindFilterLabel(BuildContext context, String kind) => switch (kind) {
      'products' => tr(context, 'منتجات', 'Products'),
      'used' => tr(context, 'مستعمل', 'Used'),
      'services' => tr(context, 'خدمات', 'Services'),
      'merchants' => tr(context, 'تجار', 'Merchants'),
      'merchant_products' => tr(context, 'منتجات التجار', 'Merchant products'),
      'promotions' => tr(context, 'التمويل', 'Promotions'),
      'wasalny_providers' => tr(context, 'انضمام وصلني', 'Wasalny joins'),
      _ => kind,
    };

String tmActionLabel(BuildContext context, String action) => switch (action) {
      'confirm' => tr(context, 'تأكيد قرار المشرف', 'Confirmed'),
      'accept' => tr(context, 'قبول', 'Accepted'),
      'reject' => tr(context, 'رفض نهائي', 'Rejected'),
      'redirect' => tr(context, 'إعادة توجيه', 'Redirected'),
      _ => action,
    };

OpsTone tmActionTone(String action) => switch (action) {
      'accept' => OpsTone.success,
      'reject' => OpsTone.danger,
      'redirect' => OpsTone.info,
      _ => OpsTone.neutral,
    };

/// Request item fields, whether it came from `requests` or from `decisions`.
extension TmItem on Map<String, dynamic> {
  String get tmKind => str('kind');
  int get tmItemId => intOrNull('itemId') ?? integer('id');
  String get tmStatus => strOrNull('status') ?? str('originalStatus');
  int? get tmSupervisorId => intOrNull('supervisorId') ?? intOrNull('originalSupervisorId');
  String get tmSupervisorName => strOrNull('supervisorName') ?? str('originalSupervisorName', '—');
  String get tmReason => strOrNull('reason') ?? str('note');
}

String tmStatusLabel(BuildContext context, String status, {bool bySupervisor = false}) => switch (status) {
      'held' => bySupervisor ? tr(context, 'معلّق من المشرف', 'Held by supervisor') : tr(context, 'معلّق', 'Held'),
      'rejected' => bySupervisor ? tr(context, 'مرفوض من المشرف', 'Rejected by supervisor') : tr(context, 'مرفوض', 'Rejected'),
      _ => status,
    };

/// Card of an item a supervisor held or rejected (TM_AllRequests / TM_Decisions).
class TmRequestCard extends StatelessWidget {
  const TmRequestCard({super.key, required this.item, this.actions = const [], this.bySupervisor = true});

  final Map<String, dynamic> item;
  final List<Widget> actions;
  final bool bySupervisor;

  @override
  Widget build(BuildContext context) {
    final status = item.tmStatus;
    final owner = item.str('owner');
    final reason = item.tmReason;
    final supType = item.strOrNull('supervisorType');
    return OpsCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          OpsBadge(tmKindLabel(context, item.tmKind), tone: OpsTone.info),
          const SizedBox(width: 6),
          OpsBadge(tmStatusLabel(context, status, bySupervisor: bySupervisor),
              tone: status == 'rejected' ? OpsTone.danger : OpsTone.warning),
          const Spacer(),
          Text(timeOf(item.date('decidedAt')), style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
        ]),
        const SizedBox(height: 8),
        Text(item.str('title'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: AppColors.ink)),
        if (owner.isNotEmpty && owner != item.str('title'))
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(owner, style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          ),
        const SizedBox(height: 8),
        TmReasonBox(
          who: supType == null
              ? item.tmSupervisorName
              : '${item.tmSupervisorName} (${_typeShort(context, supType)})',
          reason: reason,
        ),
        // الأدمن بس بيوصله managerName / managerId: المشرف ده تبع مين.
        if (item.containsKey('managerId'))
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              Icon(Icons.account_tree_outlined, size: 14, color: AppColors.textMuted),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  item.strOrNull('managerName') == null
                      ? tr(context, 'مشرف تبع المدير التنفيذي مباشرة', 'Reports to the executive director')
                      : tr(context, 'مدير الحركة: ${item.str('managerName')}', 'Traffic manager: ${item.str('managerName')}'),
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ),
            ]),
          ),
        if (actions.isNotEmpty) ...[
          const SizedBox(height: 10),
          OpsButtonRow(children: actions),
        ],
      ]),
    );
  }

  static String _typeShort(BuildContext context, String type) => switch (type) {
        'merchants' => tr(context, 'التجار', 'Merchants'),
        'products' => tr(context, 'المنتجات', 'Products'),
        'used' => tr(context, 'المستعمل', 'Used'),
        'services' => tr(context, 'الخدمات', 'Services'),
        'couriers' => tr(context, 'المناديب', 'Couriers'),
        _ => type,
      };
}

/// "Supervisor · reason" strip.
class TmReasonBox extends StatelessWidget {
  const TmReasonBox({super.key, required this.who, required this.reason});
  final String who;
  final String reason;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: AppColors.surfaceMuted, borderRadius: BorderRadius.circular(12)),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(text: who, style: const TextStyle(fontWeight: FontWeight.w800)),
          if (reason.isNotEmpty) TextSpan(text: ' · ${tr(context, 'السبب', 'Reason')}: $reason'),
        ]),
        style: TextStyle(fontSize: 12.5, color: AppColors.ink),
      ),
    );
  }
}

/// A traffic manager decision from the `decisions` log.
class TmDecisionCard extends StatelessWidget {
  const TmDecisionCard({super.key, required this.item, this.focused = false});
  final Map<String, dynamic> item;

  /// Outlined: the decision a notification opened this screen for.
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final action = item.str('action');
    final target = item.strOrNull('targetSupervisorName');
    final original = item.strOrNull('originalSupervisorName');
    final note = item.str('note');
    final at = item.date('createdAt');
    return OpsCard(
      focused: focused,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          OpsBadge(tmKindLabel(context, item.tmKind), tone: OpsTone.info),
          const SizedBox(width: 6),
          OpsBadge(tmActionLabel(context, action), tone: tmActionTone(action)),
          const Spacer(),
          Text('${dateOf(at)} ${timeOf(at)}', style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
        ]),
        const SizedBox(height: 8),
        Text(item.str('title'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
        const SizedBox(height: 4),
        Text(
          [
            if (original != null) tr(context, 'قرار المشرف: $original', 'Supervisor: $original'),
            if (item.strOrNull('originalStatus') != null) tmStatusLabel(context, item.str('originalStatus')),
            if (target != null) tr(context, 'اتحوّل لـ $target', 'Sent to $target'),
            // الأدمن: مين خد القرار.
            if (item.strOrNull('managerName') != null)
              tr(context, 'القرار: ${item.str('managerName')}', 'By: ${item.str('managerName')}'),
          ].join(' · '),
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        if (note.isNotEmpty) ...[
          const SizedBox(height: 6),
          TmReasonBox(
              who: item.strOrNull('managerName') != null
                  ? tr(context, 'ملاحظة ${item.str('managerName')}', 'Note by ${item.str('managerName')}')
                  : tr(context, 'ملاحظتك', 'Your note'),
              reason: note),
        ],
      ]),
    );
  }
}

/// Asks for a text (reply, reason, note). Returns null when cancelled.
Future<String?> askTmText(
  BuildContext context, {
  required String title,
  String? subtitle,
  required String label,
  required String confirm,
  int minLength = 0,
  IconData icon = Icons.edit_note,
  OpsTone tone = OpsTone.info,
  OpsButtonKind kind = OpsButtonKind.primary,
}) =>
    showOpsSheet<String>(
      context,
      (_) => _TextSheet(
        title: title,
        subtitle: subtitle,
        label: label,
        confirm: confirm,
        minLength: minLength,
        icon: icon,
        tone: tone,
        kind: kind,
      ),
    );

class _TextSheet extends StatefulWidget {
  const _TextSheet({
    required this.title,
    this.subtitle,
    required this.label,
    required this.confirm,
    required this.minLength,
    required this.icon,
    required this.tone,
    required this.kind,
  });
  final String title;
  final String? subtitle;
  final String label;
  final String confirm;
  final int minLength;
  final IconData icon;
  final OpsTone tone;
  final OpsButtonKind kind;

  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = _text.text.trim().length >= widget.minLength;
    return OpsSheetBody(
      title: widget.title,
      subtitle: widget.subtitle,
      icon: widget.icon,
      iconTone: widget.tone,
      children: [
        OpsField(
          label: widget.label,
          controller: _text,
          maxLines: 4,
          required: widget.minLength > 0,
          onChanged: (_) => setState(() {}),
        ),
        if (widget.minLength > 1)
          Text(tr(context, '${widget.minLength} أحرف على الأقل', 'At least ${widget.minLength} characters'),
              style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
      ],
      actions: [
        OpsButton(
          label: tr(context, 'رجوع', 'Back'),
          kind: OpsButtonKind.outline,
          onPressed: () => Navigator.of(context).pop(),
        ),
        OpsButton(
          label: widget.confirm,
          kind: widget.kind,
          onPressed: ok ? () => Navigator.of(context).pop(_text.text.trim()) : null,
        ),
      ],
    );
  }
}
