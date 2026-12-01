import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';

bool isArabicLocale(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar';

({String ar, String en, Color Function() color}) wasalnyRequestStatusStyle(String status) {
  switch (status) {
    case 'approved':
      return (ar: 'معتمد', en: 'Approved', color: () => AppColors.success);
    case 'rejected':
      return (ar: 'مرفوض', en: 'Rejected', color: () => AppColors.danger);
    case 'frozen':
      return (ar: 'مجمّد', en: 'Frozen', color: () => AppColors.info);
    default:
      return (ar: 'قيد المراجعة', en: 'Under review', color: () => AppColors.warning);
  }
}

class WasalnyRequestStatusChip extends StatelessWidget {
  const WasalnyRequestStatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final style = wasalnyRequestStatusStyle(status);
    final color = style.color();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isArabicLocale(context) ? style.ar : style.en,
        style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11),
      ),
    );
  }
}

class WasalnyRequestPerson {
  WasalnyRequestPerson(Map<String, dynamic> j)
    : id = (j['id'] as num?)?.toInt() ?? 0,
      name = '${j['name'] ?? ''}',
      phone = '${j['phone'] ?? ''}',
      email = '${j['email'] ?? ''}',
      governorate = '${j['governorate'] ?? ''}',
      city = '${j['city'] ?? ''}',
      address = '${j['address'] ?? ''}',
      imageUrl = '${j['imageUrl'] ?? ''}',
      rating = (j['rating'] as num?)?.toDouble() ?? 0,
      isVerified = j['isVerified'] == true;

  final int id;
  final String name;
  final String phone;
  final String email;
  final String governorate;
  final String city;
  final String address;
  final String imageUrl;
  final double rating;
  final bool isVerified;
}
