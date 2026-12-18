import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/unassigned_reviews/data/unassigned_reviews_api.dart';

UnassignedReviewsApi get urApi => sl<UnassignedReviewsApi>();

/// Item kinds as the server names them.
const urKinds = ['products', 'used', 'services', 'wasalny', 'rides', 'provider_services', 'provider_wasalny'];

String urKindLabel(BuildContext context, String kind) => switch (kind) {
      'products' => tr(context, 'إعلان منتجات', 'Product ad'),
      'used' => tr(context, 'إعلان مستعمل', 'Used ad'),
      'services' => tr(context, 'طلب خدمة', 'Service request'),
      'wasalny' => tr(context, 'طلب وصلني', 'Wasalny request'),
      'rides' => tr(context, 'مشوار وصلني', 'Wasalny ride'),
      'provider_services' => tr(context, 'طلب انضمام مقدم خدمة', 'Service provider application'),
      'provider_wasalny' => tr(context, 'طلب انضمام وصلني', 'Wasalny provider application'),
      _ => kind,
    };

String urKindFilterLabel(BuildContext context, String kind) => switch (kind) {
      'products' => tr(context, 'منتجات', 'Products'),
      'used' => tr(context, 'مستعمل', 'Used'),
      'services' => tr(context, 'خدمات', 'Services'),
      'wasalny' => tr(context, 'وصلني', 'Wasalny'),
      'rides' => tr(context, 'مشاوير', 'Rides'),
      'provider_services' => tr(context, 'انضمام مقدمي خدمة', 'Provider applications'),
      'provider_wasalny' => tr(context, 'انضمام وصلني', 'Wasalny applications'),
      _ => kind,
    };

/// "City · Governorate" in the app's language.
String urPlaceLabel(BuildContext context, UrJson place) {
  final ar = isArabic(context);
  String pick(String key) => ar || place.str('${key}En').isEmpty ? place.str(key) : place.str('${key}En');
  final parts = [pick('city'), pick('governorate')].where((s) => s.isNotEmpty).toList();
  return parts.isEmpty ? tr(context, 'مكان غير محدد', 'Unknown place') : parts.join(' · ');
}

/// Runs an [UnassignedReviewsApi] action and shows the server's message.
Future<bool> urRun(BuildContext context, UrResult<OpsResult> Function() call) => runAction(context, () async {
      final result = await call();
      return result.fold(
        (failure) => (ok: false, message: failure.message),
        (r) => (ok: true, message: r.message),
      );
    });
