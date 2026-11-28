import 'package:barwah_app/features/auth/domain/entities/user_role.dart';

enum AppSection {
  adminDashboard,
  adsReview,
  merchants,
  serviceRequests,
  usedGoods,
  finance,
  headOfSupervisors;

  /// Sections allowed for each role: the admin chooses between the dashboard
  /// and the four sections; every other role has exactly one section.
  static List<AppSection> allowedFor(UserRole role) => switch (role) {
        UserRole.admin => const [
            adminDashboard,
            adsReview,
            merchants,
            serviceRequests,
            usedGoods,
          ],
        UserRole.productSupervisor => const [adsReview],
        UserRole.merchantSupervisor => const [merchants],
        UserRole.servicesSupervisor => const [serviceRequests],
        UserRole.wasalnySupervisor => const [usedGoods],
        UserRole.financialSupervisor => const [finance],
        UserRole.headOfSupervisors => const [headOfSupervisors],
      };

  bool isAllowedFor(UserRole role) => allowedFor(role).contains(this);
}
