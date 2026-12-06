import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/doc_viewer.dart';

/// Expiring documents (Expiring.png). The server alerts couriers on its own
/// 30 and 7 days before expiry; here the supervisor sends an alert by hand
/// or suspends a courier until the document is renewed.
class ExpiringDocumentsScreen extends StatefulWidget {
  const ExpiringDocumentsScreen({super.key});

  @override
  State<ExpiringDocumentsScreen> createState() => _ExpiringDocumentsScreenState();
}

class _ExpiringDocumentsScreenState extends State<ExpiringDocumentsScreen> {
  String _filter = 'all';
  late final _cubit = RemoteCubit<List<ExpiringDocument>>(() => csRepo.expiringDocuments(_filter))..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _setFilter(String f) {
    setState(() => _filter = f);
    _cubit.reloadWith(() => csRepo.expiringDocuments(f));
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'مستندات قرّبت تخلص', 'Expiring documents'),
      subtitle: tr(context, 'تنبيه تلقائي قبل 30 يوم وقبل 7 أيام', 'Automatic alerts 30 and 7 days before'),
      actions: [
        TextButton(
          onPressed: () async {
            if (await perform(context, csRepo.sendDocAlert(all: true))) _cubit.load();
          },
          child: Text(tr(context, 'تنبيه للكل', 'Alert all')),
        ),
      ],
      body: OpsRemoteList<List<ExpiringDocument>>(
        cubit: _cubit,
        header: [
          OpsChips(chips: [
            OpsChipData(tr(context, 'الكل', 'All'), selected: _filter == 'all', onTap: () => _setFilter('all')),
            OpsChipData(tr(context, 'منتهية', 'Expired'), selected: _filter == 'expired', onTap: () => _setFilter('expired')),
            OpsChipData(tr(context, 'خلال 30 يوم', 'Within 30 days'), selected: _filter == 'soon', onTap: () => _setFilter('soon')),
            OpsChipData(tr(context, 'من غير تاريخ', 'No date'), selected: _filter == 'nodate', onTap: () => _setFilter('nodate')),
          ]),
          if (_filter == 'nodate')
            OpsNote(tr(context,
                'مستندات اترفعت من غير تاريخ (غالبًا مناديب قدام). افتح الصورة وحدد التاريخ المطبوع عليها، أو استنى المندوب يكمله من التطبيق.',
                'Documents uploaded with no date (mostly older couriers). Open the picture and set the printed date, or wait for the courier to add it.')),
        ],
        builder: (context, items) => items.isEmpty
            ? [OpsEmpty(icon: Icons.verified_outlined, text: tr(context, 'مفيش مستندات قرّبت تخلص', 'No expiring documents'))]
            : [
                for (final d in items)
                  d.missingDate ? _NoDateCard(doc: d, onChanged: _cubit.load) : _DocCard(doc: d, onChanged: _cubit.load),
              ],
      ),
    );
  }
}

class _DocCard extends StatelessWidget {
  const _DocCard({required this.doc, required this.onChanged});
  final ExpiringDocument doc;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final label = isArabic(context) ? doc.docLabel : doc.docLabelEn;
    return OpsCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          OpsAvatar(name: doc.name),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(doc.name, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
              Text('$label · ${dateOf(doc.expiresAt)}', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ]),
          ),
          OpsBadge(
            doc.expired
                ? tr(context, 'منتهي', 'Expired')
                : tr(context, 'باقي ${doc.daysLeft} يوم', '${doc.daysLeft} days left'),
            tone: doc.expired ? OpsTone.danger : (doc.daysLeft <= 7 ? OpsTone.warning : OpsTone.info),
          ),
        ]),
        const SizedBox(height: 10),
        if (doc.suspendedForDoc)
          OpsNote(tr(context, 'موقوف لحد ما يجدد', 'Suspended until renewal'), tone: OpsTone.danger, margin: EdgeInsets.zero)
        else
          OpsButtonRow(children: [
            OpsButton(
              label: doc.alertSentAt != null
                  ? tr(context, 'اتبعت ${ago(context, doc.alertSentAt)}', 'Sent ${ago(context, doc.alertSentAt)}')
                  : tr(context, 'إرسال تنبيه', 'Send alert'),
              icon: doc.alertSentAt != null ? Icons.check : Icons.notifications_active_outlined,
              kind: OpsButtonKind.tonal,
              onPressed: () async {
                if (await perform(context, csRepo.sendDocAlert(courierIds: [doc.courierId]))) onChanged();
              },
            ),
            if (doc.expired && context.can(Permission.suspend))
              OpsButton(
                label: tr(context, 'إيقاف لحد ما يجدد', 'Suspend until renewal'),
                kind: OpsButtonKind.danger,
                onPressed: () async {
                  if (await perform(context, csRepo.suspendUntilRenewal(doc.courierId, doc.docKey))) onChanged();
                },
              ),
          ]),
      ]),
    );
  }
}

/// A document uploaded with no date: open the picture, then set the date.
class _NoDateCard extends StatelessWidget {
  const _NoDateCard({required this.doc, required this.onChanged});
  final ExpiringDocument doc;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final label = isArabic(context) ? doc.docLabel : doc.docLabelEn;
    return OpsCard(
      child: Row(children: [
        SizedBox(
          width: 72,
          child: DocThumb(url: doc.docUrl, onTap: () => openDocument(context, doc.docUrl, label)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(doc.name, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
            Text(label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            CourierDocDate(
              courierId: doc.courierId,
              docKey: doc.docKey,
              dateKind: doc.dateKind ?? 'expiry',
              date: null,
              onChanged: onChanged,
            ),
          ]),
        ),
      ]),
    );
  }
}
