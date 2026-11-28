/// A Berwah market branch, with its own merchant account managing its sections
/// and products.
class MarketBranch {
  const MarketBranch({
    required this.id,
    required this.merchantId,
    required this.name,
    required this.phone,
    required this.managerName,
    required this.governorateId,
    required this.cityId,
    required this.governorate,
    required this.city,
    required this.address,
    required this.isActive,
    required this.deletionPending,
    required this.email,
    required this.sectionsCount,
    required this.productsCount,
    this.deletionReason = '',
  });

  final int id;
  final int merchantId;
  final String name;
  final String phone;
  final String managerName;
  final int? governorateId;
  final int? cityId;
  final String governorate;
  final String city;
  final String address;

  /// Shown to customers in the Berwah market.
  final bool isActive;

  /// The head of supervisors requested its deletion and the admin hasn't
  /// decided yet.
  final bool deletionPending;
  final String deletionReason;

  /// Email of the branch's merchant account.
  final String email;
  final int sectionsCount;
  final int productsCount;
}

/// Branch data entered by the head of supervisors.
class MarketBranchDraft {
  const MarketBranchDraft({
    required this.name,
    required this.phone,
    required this.managerName,
    required this.governorateId,
    required this.cityId,
    required this.address,
    required this.isActive,
    this.email = '',
    this.password = '',
  });

  final String name;
  final String phone;
  final String managerName;
  final int governorateId;
  final int cityId;
  final String address;
  final bool isActive;

  /// The new branch account (only when adding).
  final String email;
  final String password;
}

/// A branch deletion request pending with the admin.
class MarketBranchDeletionRequest {
  const MarketBranchDeletionRequest({
    required this.id,
    required this.name,
    required this.place,
    required this.managerName,
    required this.reason,
    required this.requestedAt,
  });

  final int id;
  final String name;
  final String place;
  final String managerName;
  final String reason;
  final DateTime requestedAt;
}

class EgyptCity {
  const EgyptCity({required this.id, required this.name});
  final int id;
  final String name;
}

class EgyptGovernorate {
  const EgyptGovernorate({required this.id, required this.name, required this.cities});
  final int id;
  final String name;
  final List<EgyptCity> cities;
}
