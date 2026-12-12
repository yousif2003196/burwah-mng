import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/decision_sheet.dart';

({String label, OpsTone tone}) purchaseStatusStyle(BuildContext context, String status) => switch (status) {
      'approved' => (label: tr(context, 'معتمد', 'Approved'), tone: OpsTone.success),
      'frozen' => (label: tr(context, 'مجمّد', 'Frozen'), tone: OpsTone.warning),
      'rejected' => (label: tr(context, 'مرفوض', 'Rejected'), tone: OpsTone.danger),
      _ => (label: tr(context, 'قيد المراجعة', 'In review'), tone: OpsTone.neutral),
    };

String _subject(PurchaseRequest r) => '#${r.number} · ${r.title}';

Future<bool> approvePurchase(BuildContext context, PurchaseRequest r) => confirmProductsAction(
      context,
      title: tr(context, 'اعتماد وفتح المحادثة', 'Approve and open the chat'),
      message: tr(
        context,
        'هتتفتح محادثة بين المشتري ${r.buyer.name} والبائع ${r.seller.name} بخصوص «${r.title}».',
        'A chat opens between ${r.buyer.name} and ${r.seller.name} about "${r.title}".',
      ),
      confirmLabel: tr(context, 'اعتماد', 'Approve'),
      submit: () => sl<ProductsUnifiedApi>().decidePurchase(r.id, 'approve'),
    );

Future<bool> reopenPurchase(BuildContext context, PurchaseRequest r) => confirmProductsAction(
      context,
      title: tr(context, 'إعادة للمراجعة', 'Back to review'),
      message: tr(context, 'الطلب ${_subject(r)} هيرجع لقيد المراجعة.', 'Request ${_subject(r)} returns to review.'),
      confirmLabel: tr(context, 'إعادة للمراجعة', 'Back to review'),
      submit: () => sl<ProductsUnifiedApi>().decidePurchase(r.id, 'reopen'),
    );

Future<bool> rejectPurchase(BuildContext context, PurchaseRequest r) => showDecisionSheet(
      context,
      subject: _subject(r),
      used: true,
      options: [
        DecisionOption(
          label: tr(context, 'رفض الطلب', 'Reject the request'),
          confirmLabel: tr(context, 'تأكيد الرفض', 'Confirm rejection'),
          danger: true,
          noteLabel: tr(context, 'السبب (هيوصل للمشتري)', 'Reason (sent to the buyer)'),
          submit: (reason) => sl<ProductsUnifiedApi>().decidePurchase(r.id, 'reject', reason: reason),
        ),
      ],
    );

Future<bool> freezePurchase(BuildContext context, PurchaseRequest r) => showDecisionSheet(
      context,
      subject: _subject(r),
      used: true,
      options: [
        DecisionOption(
          label: tr(context, 'تجميد الطلب', 'Freeze the request'),
          confirmLabel: tr(context, 'تأكيد التجميد', 'Confirm'),
          noteLabel: tr(context, 'السبب (هيوصل للبائع)', 'Reason (sent to the seller)'),
          submit: (reason) => sl<ProductsUnifiedApi>().decidePurchase(r.id, 'freeze', reason: reason),
        ),
      ],
    );

Future<bool> escalatePurchase(BuildContext context, PurchaseRequest r) => showDecisionSheet(
      context,
      subject: _subject(r),
      used: true,
      options: [
        DecisionOption(
          label: tr(context, 'تصعيد ل${SupervisorScope.targetAr}', 'Escalate to the ${SupervisorScope.targetEn}'),
          confirmLabel: tr(context, 'تصعيد', 'Escalate'),
          noteLabel: tr(context, 'سبب التصعيد', 'Reason'),
          minLength: 5,
          submit: (reason) =>
              sl<ProductsUnifiedApi>().escalate(kind: 'wasalny_request', refKey: r.number, title: r.title, reason: reason),
        ),
      ],
    );
