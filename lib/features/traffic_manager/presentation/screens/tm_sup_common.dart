import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/data/traffic_manager_api.dart';

/// Shared bits of the traffic manager's supervisors screens (part 3b).
TrafficManagerApi get tmApi => sl<TrafficManagerApi>();

/// Runs a TM action through [runAction] (snackbar with the server message).
Future<bool> tmRun(BuildContext context, TmResult<OpsResult> Function() call) =>
    runAction(context, () async => (await call()).fold(
          (f) => (ok: false, message: f.message),
          (r) => (ok: true, message: r.message),
        ));

/// Server supervisor types, in the order of the filters.
const tmTypes = ['merchants', 'products', 'used', 'services', 'couriers'];

String tmTypeLabel(BuildContext context, String type) => switch (type) {
      'merchants' => tr(context, 'التجار', 'Merchants'),
      'products' => tr(context, 'المنتجات الجديدة', 'New products'),
      'used' => tr(context, 'المستعمل ووصلني', 'Used & Wasalny'),
      'services' => tr(context, 'الخدمات', 'Services'),
      'couriers' => tr(context, 'المناديب', 'Couriers'),
      _ => type,
    };

/// Permissions per type (same as TrafficOps.PermissionsOfType on the server).
List<String> tmPermissionsOf(String type) => type == 'couriers'
    ? const ['accept', 'hold', 'reject', 'suspend', 'escalate', 'broadcast', 'assign', 'cancel_trip', 'zones', 'cash', 'withdraw']
    : const ['accept', 'hold', 'reject', 'suspend', 'escalate', 'withdraw'];

String tmPermissionLabel(BuildContext context, String key) => switch (key) {
      'accept' => tr(context, 'قبول', 'Accept'),
      'hold' => tr(context, 'تعليق', 'Hold'),
      'reject' => tr(context, 'رفض', 'Reject'),
      'suspend' => tr(context, 'إيقاف', 'Suspend'),
      'escalate' => tr(context, 'تصعيد', 'Escalate'),
      'broadcast' => tr(context, 'بث رسائل', 'Broadcast'),
      'assign' => tr(context, 'إسناد الطلبات', 'Assign orders'),
      'cancel_trip' => tr(context, 'إلغاء الرحلات', 'Cancel trips'),
      'zones' => tr(context, 'تعديل النطاقات', 'Edit zones'),
      'cash' => tr(context, 'إدارة العهدة', 'Cash custody'),
      'withdraw' => tr(context, 'سحب المحفظة', 'Wallet withdraw'),
      _ => key,
    };

/// The supervisor's cities and governorate (each supervisor has his own;
/// the traffic manager is not tied to a governorate).
String tmCities(BuildContext context, Json s) {
  final ar = isArabic(context);
  final gov = ar ? s.str('governorate') : s.str('governorateEn', s.str('governorate'));
  final cities = s.flag('allCities')
      ? tr(context, 'كل المدن', 'All cities')
      : s.objs('cities').map((c) => ar ? c.str('name') : c.str('nameEn', c.str('name'))).join(' + ');
  return gov.isEmpty ? cities : '$cities · $gov';
}

/// Status dot: green online, grey offline, amber suspended, blue undistributed.
Color tmStatusColor(Json s) => switch (s.str('status')) {
      'suspended' => AppColors.warningDark,
      'undistributed' => AppColors.primaryDark,
      _ => s.flag('isOnline') ? AppColors.success : AppColors.textMuted,
    };

String tmStatusText(BuildContext context, Json s) {
  switch (s.str('status')) {
    case 'suspended':
      return tr(context, 'معلّق', 'Suspended');
    case 'undistributed':
      return tr(context, 'غير موزّع', 'Not distributed');
  }
  if (s.flag('isOnline')) return tr(context, 'متصل دلوقتي', 'Online now');
  final at = s.date('lastActivityAt');
  return at == null ? tr(context, 'مفيش نشاط', 'No activity') : tr(context, 'آخر نشاط ${ago(context, at)}', 'Last active ${ago(context, at)}');
}

String tmSuspensionText(BuildContext context, DateTime? until) => until == null
    ? tr(context, 'معلّق لحين إشعار آخر', 'Suspended until further notice')
    : tr(context, 'معلّق لحد ${dateOf(until)} ${timeOf(until)}', 'Suspended until ${dateOf(until)} ${timeOf(until)}');
