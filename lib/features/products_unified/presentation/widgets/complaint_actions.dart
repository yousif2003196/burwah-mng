import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/decision_sheet.dart';

({String label, OpsTone tone, IconData icon}) complaintKindStyle(BuildContext context, String kind) => switch (kind) {
      'dispute' => (label: tr(context, 'نزاع بيع', 'Sale dispute'), tone: OpsTone.warning, icon: Icons.gavel_outlined),
      'auction' => (
          label: tr(context, 'بلاغ مزاد', 'Auction report'),
          tone: OpsTone.danger,
          icon: Icons.report_gmailerrorred_outlined,
        ),
      _ => (label: tr(context, 'شكوى عميل', 'Customer complaint'), tone: OpsTone.neutral, icon: Icons.support_agent),
    };

({String label, OpsTone tone}) complaintStateStyle(BuildContext context, String state) => switch (state) {
      'follow_up' => (label: tr(context, 'قيد المتابعة', 'In follow-up'), tone: OpsTone.info),
      'waiting_customer' => (label: tr(context, 'مستني العميل', 'Waiting customer'), tone: OpsTone.warning),
      'late' => (label: tr(context, 'متأخرة', 'Late'), tone: OpsTone.danger),
      'escalated' => (label: tr(context, 'مصعّدة', 'Escalated'), tone: OpsTone.danger),
      'resolved' => (label: tr(context, 'اتحلت', 'Resolved'), tone: OpsTone.success),
      _ => (label: tr(context, 'تحتاج قرارك', 'Needs you'), tone: OpsTone.info),
    };

String complaintSubject(ProductComplaint c) =>
    [c.number, if (c.itemTitle.isNotEmpty) c.itemTitle else c.title].join(' · ');

Future<bool> resolveComplaint(BuildContext context, ProductComplaint c) {
  final api = sl<ProductsUnifiedApi>();
  final noteLabel = tr(context, 'اتحلت إزاي؟', 'How was it solved?');
  final options = c.isAuction
      ? [
          DecisionOption(
            label: tr(context, 'البلاغ مش صحيح', 'Not a valid report'),
            title: tr(context, 'قفل البلاغ', 'Close the report'),
            confirmLabel: tr(context, 'قفل البلاغ', 'Close'),
            noteLabel: noteLabel,
            submit: (note) => api.resolve(c, note),
          ),
          DecisionOption(
            label: tr(context, 'المنتج مخالف', 'Item mismatch'),
            title: tr(context, 'تأكيد المخالفة', 'Confirm the mismatch'),
            confirmLabel: tr(context, 'تأكيد المخالفة ووقف البائع', 'Confirm and freeze the seller'),
            danger: true,
            noteLabel: tr(context, 'إيه المخالفة؟', 'What is the mismatch?'),
            warning: tr(
              context,
              'حساب البائع هيتوقف نهائي وتأمين الفايز هيرجعله. القرار ده مش بيترجع من هنا.',
              "The seller's account is frozen for good and the winner's deposit is refunded. This cannot be undone here.",
            ),
            submit: (note) => api.resolve(c, note, confirmMismatch: true),
          ),
        ]
      : [
          DecisionOption(
            label: tr(context, 'تم الحل بالتراضي', 'Solved by agreement'),
            confirmLabel: tr(context, 'قفل الشكوى', 'Close the complaint'),
            noteLabel: noteLabel,
            submit: (note) => api.resolve(c, note),
          ),
        ];
  return showDecisionSheet(context, subject: complaintSubject(c), used: c.used, options: options);
}

Future<bool> waitForCustomer(BuildContext context, ProductComplaint c) => showDecisionSheet(
      context,
      subject: complaintSubject(c),
      used: c.used,
      options: [
        DecisionOption(
          label: tr(context, 'مستني العميل', 'Waiting for the customer'),
          confirmLabel: tr(context, 'تأكيد', 'Confirm'),
          noteLabel: tr(context, 'محتاج منه إيه؟ (اختياري، هيوصله)', 'What do you need? (optional, sent to them)'),
          minLength: 0,
          submit: (note) => sl<ProductsUnifiedApi>().followUp(c, note, waitingCustomer: true),
        ),
      ],
    );

Future<bool> escalateComplaint(BuildContext context, ProductComplaint c) => showDecisionSheet(
      context,
      subject: complaintSubject(c),
      used: c.used,
      options: [
        DecisionOption(
          label: tr(context, 'تصعيد ل${SupervisorScope.targetAr}', 'Escalate to the ${SupervisorScope.targetEn}'),
          confirmLabel: tr(context, 'تصعيد', 'Escalate'),
          noteLabel: tr(context, 'سبب التصعيد', 'Reason'),
          minLength: 5,
          submit: (reason) => sl<ProductsUnifiedApi>().escalateComplaint(c, reason),
        ),
      ],
    );
