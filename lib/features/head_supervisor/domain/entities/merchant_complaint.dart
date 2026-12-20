import 'package:barwah_app/features/head_supervisor/domain/entities/boss_status.dart';

/// An item in the list of merchant complaints against supervisors.
class MerchantComplaintSummary {
  final int id;
  final String code;
  final String title;
  final String description;
  final String complainant;
  final BossStatus status;
  final DateTime? createdAt;

  /// ad / service / order / auction / none.
  final String linkType;

  /// Escalated to the executive manager by a supervisor (not addressed to
  /// them directly).
  final bool escalated;

  const MerchantComplaintSummary({
    required this.id,
    required this.code,
    required this.title,
    required this.description,
    required this.complainant,
    required this.status,
    required this.createdAt,
    this.linkType = 'none',
    this.escalated = false,
  });
}

/// A party to the complaint (merchant or captain).
class ComplaintParty {
  final int id;
  final String name;
  const ComplaintParty({required this.id, required this.name});
}

/// A line of the order the complaint is about.
class ComplaintLinkItem {
  final String name;
  final int quantity;
  final double price;
  const ComplaintLinkItem({required this.name, required this.quantity, required this.price});
}

/// How the complaint's order was paid. The platform refunds to the wallet
/// only what passed through it; money paid hand to hand stays between the
/// buyer and the seller.
class ComplaintPayment {
  /// hand_cash / store_cash / courier_cash / card / wallet.
  final String key;
  final String label;
  final String note;

  /// The most the platform can refund to the wallet (0 = nothing).
  final double refundable;

  /// The money (or most of it) went to the seller outside the platform.
  final bool paidOutside;

  bool get walletRefundAllowed => refundable > 0;

  const ComplaintPayment({
    required this.key,
    required this.label,
    required this.note,
    required this.refundable,
    required this.paidOutside,
  });
}

/// The seller was told to refund the buyer directly (order paid outside the
/// platform); the complaint closes once the buyer confirms.
class ComplaintSellerRefund {
  final double amount;
  final DateTime? requestedAt;
  const ComplaintSellerRefund({required this.amount, required this.requestedAt});
}

/// What the complaint is about: a service request or an order.
class ComplaintLink {
  final String type;
  final int id;
  final String code;
  final String title;
  final List<(String, String)> fields;
  final List<ComplaintLinkItem> items;
  final String description;
  final int? providerId;
  final String providerName;
  final bool providerSuspended;
  final List<ComplaintParty> merchants;
  final ComplaintParty? captain;

  /// Order value (the maximum compensation).
  final double amount;

  /// Orders only: how it was paid, which decides the available fixes.
  final ComplaintPayment? payment;

  const ComplaintLink({
    required this.type,
    required this.id,
    required this.code,
    required this.title,
    required this.fields,
    required this.items,
    required this.description,
    required this.providerId,
    required this.providerName,
    required this.providerSuspended,
    required this.merchants,
    required this.captain,
    required this.amount,
    this.payment,
  });
}

class ComplaintComplainant {
  final int? id;
  final String name;
  final String badge;

  const ComplaintComplainant({
    required this.id,
    required this.name,
    required this.badge,
  });
}

class ComplaintAccusedSupervisor {
  final String name;
  final String code;
  final int approvedDecisionsCount;

  /// The supervisor's latest decision on the complaint subject.
  final String lastDecision;
  final DateTime? lastDecisionAt;

  bool get known => code.isNotEmpty;

  const ComplaintAccusedSupervisor({
    required this.name,
    required this.code,
    required this.approvedDecisionsCount,
    this.lastDecision = '',
    this.lastDecisionAt,
  });
}

class ComplaintAutomatedAudit {
  final String engineVersion;
  final String commercialLicenseStatus;
  final String protocolAlert;

  const ComplaintAutomatedAudit({
    required this.engineVersion,
    required this.commercialLicenseStatus,
    required this.protocolAlert,
  });
}

class ComplaintSupervisorStatement {
  final String statementText;
  final DateTime? recordedAt;
  final String legalAssessment;

  const ComplaintSupervisorStatement({
    required this.statementText,
    required this.recordedAt,
    required this.legalAssessment,
  });
}

class ComplaintEvidence {
  final String title;
  final String subtitle;
  final String previewUrl;

  const ComplaintEvidence({
    required this.title,
    required this.subtitle,
    required this.previewUrl,
  });
}

/// The full complaint file from `complaints/{id}/details`.
class MerchantComplaintDetails {
  final int complaintId;
  final String code;
  final String title;
  final String priorityBadge;
  final String classification;
  final ComplaintComplainant complainant;
  final ComplaintAccusedSupervisor accusedSupervisor;
  final ComplaintAutomatedAudit automatedAudit;
  final ComplaintSupervisorStatement supervisorStatement;
  final List<ComplaintEvidence> evidences;

  /// ad / service / order / auction / none.
  final String linkType;
  final ComplaintLink? link;
  final ComplaintSellerRefund? sellerRefund;

  /// Open / InProgress / Closed.
  final String status;

  bool get closed => status == 'Closed';

  const MerchantComplaintDetails({
    this.linkType = 'none',
    this.link,
    this.sellerRefund,
    this.status = '',
    required this.complaintId,
    required this.code,
    required this.title,
    required this.priorityBadge,
    required this.classification,
    required this.complainant,
    required this.accusedSupervisor,
    required this.automatedAudit,
    required this.supervisorStatement,
    required this.evidences,
  });
}
