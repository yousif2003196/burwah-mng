import 'package:flutter/material.dart';

/// أنواع خدمات برواح كما في الباك إند (ProviderCatalog.KindOf):
/// اشتريلي حاجة، هاتلي مستندات، احجزلي كشف، صيانة. والباقي "أخرى".
enum ServiceKind { buy, documents, checkup, maintenance, other }

ServiceKind serviceKindOf(String name) {
  if (name.contains('اشتري')) return ServiceKind.buy;
  if (name.contains('مستند')) return ServiceKind.documents;
  if (name.contains('كشف')) return ServiceKind.checkup;
  if (name.contains('صيانة')) return ServiceKind.maintenance;
  return ServiceKind.other;
}

ServiceKind serviceKindFromKey(String key) => ServiceKind.values.firstWhere(
      (k) => k.name == key,
      orElse: () => ServiceKind.other,
    );

extension ServiceKindX on ServiceKind {
  String label(bool isArabic) => switch (this) {
        ServiceKind.buy => isArabic ? 'اشتريلي حاجة' : 'Buy for me',
        ServiceKind.documents => isArabic ? 'هاتلي مستندات' : 'Documents',
        ServiceKind.checkup => isArabic ? 'احجزلي كشف' : 'Clinic booking',
        ServiceKind.maintenance => isArabic ? 'صيانة' : 'Maintenance',
        ServiceKind.other => isArabic ? 'أخرى' : 'Other',
      };

  IconData get icon => switch (this) {
        ServiceKind.buy => Icons.shopping_bag_outlined,
        ServiceKind.documents => Icons.description_outlined,
        ServiceKind.checkup => Icons.medical_services_outlined,
        ServiceKind.maintenance => Icons.build_circle_outlined,
        ServiceKind.other => Icons.miscellaneous_services_outlined,
      };
}
