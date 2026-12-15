import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/features/admin/data/admin_platform_api.dart';
import 'package:barwah_app/features/admin/data/admin_users_api.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_live_widgets.dart';

/// إجراءات الأدمن على حساب مستخدم (عميل / تاجر / مندوب) من دليل المستخدمين وصفحة المستخدم:
/// تجميد بسبب، فك التجميد، وحذف الحساب بسبب. بترجع true لو الإجراء تم (علشان الشاشة تحدّث نفسها).

/// تجميد (لو [frozen] = false) أو فك تجميد (لو true).
Future<bool> adminToggleUserFreeze(BuildContext context, {required int userId, required bool frozen}) async {
  final api = AdminPlatformApi(sl<OpsApi>());
  if (frozen) {
    final ok = await confirmPuse(context,
        title: adminText(context, ar: 'فك التجميد', en: 'Unfreeze'),
        body: adminText(context, ar: 'الحساب هيرجع يدخل ويستخدم التطبيق ومحفظته عادي.', en: 'The account can sign in and use the app again.'),
        confirm: adminText(context, ar: 'فك التجميد', en: 'Unfreeze'));
    if (!ok || !context.mounted) return false;
    final result = await api.unfreezeAccount(userId);
    if (context.mounted) showAdminResult(context, result);
    return result.ok;
  }
  final reason = await askAdminText(context,
      title: adminText(context, ar: 'تجميد الحساب', en: 'Freeze account'),
      hint: adminText(context, ar: 'السبب (بيتسجل في السجل الرقابي)', en: 'Reason (audited)'),
      body: adminText(context,
          ar: 'الحساب هيتقفل وجلساته هتخلص فورًا، ومش هيقدر يدخل لحد ما تفك التجميد.',
          en: 'The account is locked, its sessions end now, and it cannot sign in until unfrozen.'),
      confirm: adminText(context, ar: 'تجميد', en: 'Freeze'),
      minLength: 3,
      danger: true);
  if (reason == null || !context.mounted) return false;
  final result = await api.freezeAccount(userId, reason);
  if (context.mounted) showAdminResult(context, result);
  return result.ok;
}

/// حذف الحساب: سبب إجباري، وبعدين تأكيد تاني.
Future<bool> adminDeleteUser(BuildContext context, {required int userId, required String name}) async {
  final reason = await askAdminText(context,
      title: adminText(context, ar: 'حذف الحساب', en: 'Delete account'),
      hint: adminText(context, ar: 'سبب الحذف (بيتسجل في السجل الرقابي)', en: 'Reason (audited)'),
      body: adminText(context,
          ar: 'حساب «$name» هيتقفل نهائي ومش هيقدر يدخل تاني، وإيميله ورقمه هيتحرروا. '
              'طلباته القديمة ومحفظته بيفضلوا في السجلات. مينفعش لو عليه طلبات شغالة.',
          en: '"$name" will be closed for good and can no longer sign in; its email and phone are freed. '
              'Past orders and wallet stay in the records. Not allowed while it has running orders.'),
      confirm: adminText(context, ar: 'متابعة', en: 'Continue'),
      minLength: 3,
      danger: true);
  if (reason == null || !context.mounted) return false;
  final sure = await confirmPuse(context,
      title: adminText(context, ar: 'متأكد؟', en: 'Are you sure?'),
      body: adminText(context, ar: 'حذف حساب «$name» مش هيترجع.', en: 'Deleting "$name" cannot be undone.'),
      confirm: adminText(context, ar: 'احذف الحساب', en: 'Delete account'),
      danger: true);
  if (!sure || !context.mounted) return false;
  final result = await AdminUsersApi(sl<OpsApi>()).delete(userId, reason);
  if (context.mounted) showAdminResult(context, result);
  return result.ok;
}
