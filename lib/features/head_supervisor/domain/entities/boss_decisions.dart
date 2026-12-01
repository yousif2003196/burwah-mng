/// `actionType` values for `requests/{id}/reevaluate`.
enum ReevaluateActionType {
  /// القرار سليم: الإعلان يتشال من "كل الطلبات" (يرجع لو اتراجع تاني).
  uphold('uphold'),
  reassign('reassign'),
  explanation('explanation'),
  warning('warning');

  final String apiValue;
  const ReevaluateActionType(this.apiValue);
}

/// `resolutionType` values for `disputes/{orderId}/resolve` (delivery
/// disputes).
enum DisputeResolutionType {
  /// The order was delivered: the captain gets their share and the customer's
  /// report is closed.
  payCaptain('pay_captain'),

  /// The order wasn't delivered: the captain gets nothing and the customer is
  /// refunded what they paid electronically.
  notDelivered('not_delivered');

  final String apiValue;
  const DisputeResolutionType(this.apiValue);
}

/// `summonTopic` values for `summon-chat`.
enum SummonTopic {
  immediateClarification('immediate_clarification'),
  confrontDocuments('confront_documents'),
  quickInterrogation('quick_interrogation');

  final String apiValue;
  const SummonTopic(this.apiValue);
}

/// `decisionType` values for `complaints/{id}/decision`.
enum ComplaintDecisionType {
  upholdSupervisor('uphold_supervisor'),
  escalateLegalGm('escalate_legal_gm');

  final String apiValue;
  const ComplaintDecisionType(this.apiValue);
}

/// Maximum length of the directive text in a reevaluation (per the API doc).
const int reevaluateDirectiveMaxLength = 300;

class UnbanInvestigationRequest {
  final bool unbanAdImmediately;
  final bool openFormalInvestigation;
  final bool compensateMerchantPromotion;
  final int promotionCompensationDays;
  final String justificationAndDirective;

  const UnbanInvestigationRequest({
    required this.unbanAdImmediately,
    required this.openFormalInvestigation,
    required this.compensateMerchantPromotion,
    required this.promotionCompensationDays,
    required this.justificationAndDirective,
  });
}

class SummonChatResult {
  final String message;
  final String chatSessionId;
  final DateTime? startedAt;

  const SummonChatResult({
    required this.message,
    required this.chatSessionId,
    required this.startedAt,
  });
}
