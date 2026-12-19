import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// The department the services-supervisor screens are working on now.
///
/// The Wasalny supervisor uses the very same screens as the services
/// supervisor (providers, complaints, reports, activity log, escalations,
/// wallet), each on his own services: وصلني and مشوار المطار for him, every
/// other service for the services supervisor. The server already limits each
/// supervisor to his department; the admin and the head send `dept=rides`
/// (see [ServiceDepartmentInterceptor]) while they look at the Wasalny section.
abstract final class ServiceDepartment {
  /// true while the Wasalny supervisor's section is open.
  static final ValueNotifier<bool> rides = ValueNotifier<bool>(false);

  static bool get isRides => rides.value;

  /// The supervisor's title in texts shared by the two sections.
  static String title({required bool arabic}) => isRides
      ? (arabic ? 'مشرف وصلني' : 'Wasalny supervisor')
      : (arabic ? 'مشرف الخدمات' : 'Services supervisor');
}

/// Adds `dept=rides` to the shared services-supervisor endpoints while the
/// Wasalny section is open, so an admin or head viewing it gets that
/// department's data only.
class ServiceDepartmentInterceptor extends Interceptor {
  static final RegExp _shared = RegExp(
    r'^/?api/(SupervisorForSR|Supporter/Inbox)',
    caseSensitive: false,
  );

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (ServiceDepartment.isRides && _shared.hasMatch(options.path)) {
      options.queryParameters = {...options.queryParameters, 'dept': 'rides'};
    }
    handler.next(options);
  }
}
