// The implementation lives in ads_management_screen.dart (merged with the
// latest merchant-supervisor changes); this file re-exports it so imports keep working.
export 'package:barwah_app/features/merchants/presentation/screens/ads_management_screen.dart' show MerchantProductItem, ProductCounts;

double merchantJsonDouble(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

int merchantJsonInt(Object? v) => v is int ? v : int.tryParse('${v ?? ''}') ?? 0;
