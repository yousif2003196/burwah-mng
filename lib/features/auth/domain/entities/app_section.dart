import 'package:barwah_app/features/auth/domain/entities/user_role.dart';

enum AppSection {
  adminDashboard,
  adsReview,
  merchants,
  serviceRequests,
  usedGoods,
  finance,
  headOfSupervisors,
  couriers,
  traffic,
  /// مشرف وصلني الجديد: طلبات وصلني ومشوار المطار ومقدمي خدمة وصلني.
  wasalnyRides;

  /// Sections allowed for each role: the admin chooses between the dashboard
  /// and the four sections; every other role has exactly one section.
  static List<AppSection> allowedFor(UserRole role) => switch (role) {
        UserRole.admin => const [
            adminDashboard,
            adsReview,
            merchants,
            serviceRequests,
            usedGoods,
            couriers,
            traffic,
            wasalnyRides,
          ],
        // مشرف المنتجات بعد الدمج: المنتجات الجديدة + المستعمل في حساب واحد.
        UserRole.productSupervisor => const [adsReview, usedGoods],
        UserRole.wasalnyRidesSupervisor => const [wasalnyRides],
        UserRole.merchantSupervisor => const [merchants],
        UserRole.servicesSupervisor => const [serviceRequests],
        UserRole.wasalnySupervisor => const [usedGoods],
        UserRole.financialSupervisor => const [finance],
        UserRole.headOfSupervisors => const [headOfSupervisors],
        UserRole.couriersSupervisor => const [couriers],
        UserRole.trafficManager => const [traffic],
      };

  bool isAllowedFor(UserRole role) => allowedFor(role).contains(this);
}
