import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/features/admin/data/datasources/head_account_store.dart';
import 'package:barwah_app/features/admin/domain/entities/head_account.dart';

/// The current head of supervisors' permissions as set by the admin.
/// Accounts that don't come from the admin store (signed in with the `head`
/// prefix only) are not restricted.
class HeadAccessPolicy {
  /// Email of the signed-in head of supervisors (set on sign-in, cleared on
  /// logout).
  static String? activeEmail;

  final HeadAccountRecord? account;

  const HeadAccessPolicy._(this.account);

  static Future<HeadAccessPolicy> load() async {
    // الحساب الحقيقي: السيرفر هو اللي بيحدد المسموح (دور BossOfSupervisor)،
    // والقيود المحلية دي كانت للوضع التجريبي بس.
    if (AuthSession.isSignedIn) return const HeadAccessPolicy._(null);
    final email = activeEmail;
    if (email == null) return const HeadAccessPolicy._(null);
    try {
      return HeadAccessPolicy._(await HeadAccountStore().findByEmail(email));
    } catch (_) {
      return const HeadAccessPolicy._(null);
    }
  }

  bool get isRestricted => account != null;

  bool allows(HeadPermission permission) {
    final current = account;
    if (current == null) return true;
    return !current.suspended && current.permissions.contains(permission);
  }

}

/// Checks the permission and shows a rejection message if it isn't granted.
Future<bool> ensureHeadPermission(
  BuildContext context,
  HeadPermission permission,
) async {
  final policy = await HeadAccessPolicy.load();
  if (policy.allows(permission)) return true;
  if (!context.mounted) return false;
  final arabic = Localizations.localeOf(context).languageCode == 'ar';
  final label = arabic ? permission.labelAr : permission.labelEn;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(arabic
          ? 'لا تملك صلاحية «$label». تواصل مع الأدمن لمنحك إياها.'
          : 'You do not have the "$label" permission. Ask the admin to grant it.'),
    ));
  return false;
}
