import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/repositories/couriers_supervisor_repository.dart';

CouriersSupervisorRepository get csRepo => sl<CouriersSupervisorRepository>();

/// Runs a repository action and shows the server's message; true on success.
Future<bool> perform(BuildContext context, Future<Either<Failure, String>> call) =>
    runAction(context, () async {
      final result = await call;
      return result.fold(
        (failure) => (ok: false, message: failure.message),
        (message) => (ok: true, message: message),
      );
    });

/// Courier live state → color (free green, busy navy, cash amber, offline grey).
Color courierStateColor(String state) => switch (state) {
      'free' => AppColors.success,
      'busy' => AppColors.primaryDark,
      'cash' => AppColors.warning,
      'suspended' => AppColors.danger,
      _ => AppColors.textMuted,
    };

String courierStateLabel(BuildContext context, String state) => switch (state) {
      'free' => tr(context, 'فاضي', 'Free'),
      'busy' => tr(context, 'معاه طلب', 'On a trip'),
      'cash' => tr(context, 'معاه فلوس', 'Holding cash'),
      'suspended' => tr(context, 'موقوف', 'Suspended'),
      _ => tr(context, 'غير متصل', 'Offline'),
    };

String vehicleLabel(BuildContext context, String type) {
  final t = type.toLowerCase();
  if (t.isEmpty) return '';
  if (t.contains('motor') || t.contains('موتو')) return tr(context, 'موتوسيكل', 'Motorcycle');
  if (t.contains('bike') || t.contains('bicycle') || t.contains('عجل')) return tr(context, 'عجلة', 'Bicycle');
  if (t.contains('car') || t.contains('عربي')) return tr(context, 'عربية', 'Car');
  if (t.contains('truck') || t.contains('نقل')) return tr(context, 'عربية ربع نقل', 'Pickup truck');
  return type;
}

String docStateLabel(BuildContext context, String state) => switch (state) {
      'ok' => tr(context, 'مرفوعة', 'Uploaded'),
      'missing' => tr(context, 'ناقصة', 'Missing'),
      'expired' => tr(context, 'منتهية', 'Expired'),
      'expiring' => tr(context, 'قرّبت تخلص', 'Expiring soon'),
      'reupload' => tr(context, 'مطلوب إعادة رفعها', 'Re-upload requested'),
      _ => state,
    };

OpsTone docStateTone(String state) => switch (state) {
      'ok' => OpsTone.success,
      'expiring' => OpsTone.warning,
      _ => OpsTone.danger,
    };

/// Document keys the server knows (CourierOps.Documents).
const courierDocKeys = ['national', 'national_back', 'license', 'vehicle_license', 'criminal', 'photo'];

String docKeyLabel(BuildContext context, String key) => switch (key) {
      'national' => tr(context, 'البطاقة · وش', 'National ID · front'),
      'national_back' => tr(context, 'البطاقة · ضهر', 'National ID · back'),
      'license' => tr(context, 'رخصة القيادة', 'Driving licence'),
      'vehicle_license' => tr(context, 'رخصة المركبة', 'Vehicle licence'),
      'criminal' => tr(context, 'الفيش الجنائي', 'Criminal record'),
      'photo' => tr(context, 'صورة شخصية', 'Personal photo'),
      _ => key,
    };
