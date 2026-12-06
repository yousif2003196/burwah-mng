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
      'nodate' => tr(context, 'من غير تاريخ', 'No date'),
      _ => state,
    };

OpsTone docStateTone(String state) => switch (state) {
      'ok' => OpsTone.success,
      'expiring' || 'nodate' => OpsTone.warning,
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

/// A document's date under its thumbnail (expiry, or the criminal record's
/// issue date) with a button for the supervisor to set or correct it from the
/// picture. [onChanged] reloads the screen after a save.
class CourierDocDate extends StatelessWidget {
  const CourierDocDate({
    super.key,
    required this.courierId,
    required this.docKey,
    required this.dateKind,
    required this.date,
    this.onChanged,
  });

  final int courierId;
  final String docKey;

  /// `expiry` or `issued`.
  final String dateKind;
  final DateTime? date;
  final VoidCallback? onChanged;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final issued = dateKind == 'issued';
    final picked = await showDatePicker(
      context: context,
      initialDate: date?.toLocal() ?? (issued ? now : now.add(const Duration(days: 365))),
      firstDate: DateTime(2000),
      lastDate: issued ? now : DateTime(now.year + 15),
      helpText: issued
          ? tr(context, 'تاريخ إصدار الفيش', 'Criminal record issue date')
          : tr(context, 'تاريخ الانتهاء المطبوع على المستند', 'Expiry printed on the document'),
    );
    if (picked == null || !context.mounted) return;
    if (await perform(context, csRepo.setDocumentDate(courierId, docKey, picked))) onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final d = date?.toLocal();
    final text = d == null
        ? tr(context, 'التاريخ ناقص', 'No date')
        : dateKind == 'issued'
            ? tr(context, 'صادر ${dateOf(d)}', 'Issued ${dateOf(d)}')
            : tr(context, 'ينتهي ${dateOf(d)}', 'Expires ${dateOf(d)}');
    return InkWell(
      onTap: () => _pick(context),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: d == null ? AppColors.warningDark : AppColors.textSecondary)),
          ),
          const SizedBox(width: 2),
          Icon(d == null ? Icons.event_outlined : Icons.edit_calendar_outlined, size: 14, color: AppColors.info),
        ]),
      ),
    );
  }
}
