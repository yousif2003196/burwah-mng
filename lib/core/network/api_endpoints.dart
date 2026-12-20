/// All Berwah API paths in one place.
/// Paths are relative with no leading `/`, because `ApiConsumer` makes sure the
/// base URL ends with `/`.
class ApiEndpoints {
  const ApiEndpoints._();

  /// Supervisors and executive manager sign-in (auth.md 3.1). Tried first.
  static const loginForSupervisor = '$_supervisorForAd/LoginForSupervisor';

  /// Sign-in for general accounts (Admin and Accountant); tried when
  /// [loginForSupervisor] rejects the account.
  static const accountLogin = 'api/Account/Login';

  static const loginRoutes = [loginForSupervisor, accountLogin];

  static const refreshToken = 'api/Account/RefreshToken';

  /// Revokes this device's session on the server (sessions on other devices
  /// stay valid).
  static const logout = 'api/Account/Logout';

  /// Auth requests are never retried with a token refresh on 401.
  static const authPaths = {
    loginForSupervisor,
    accountLogin,
    refreshToken,
    logout,
  };

  static const _supervisorForAd = 'api/SupervisorForAd';

  static const adStats = '$_supervisorForAd/stats';
  static const adPendingAds = '$_supervisorForAd/pending-ads';
  static const adList = '$_supervisorForAd/ads';

  /// GET for the ad details, PUT to edit them.
  static String ad(int id) => '$_supervisorForAd/ad/$id';
  static String adUpdateStatus(int id) =>
      '$_supervisorForAd/update-ad-status/$id';
  static String adReject(int id) => '$_supervisorForAd/reject/$id';
  static String adHide(int id) => '$_supervisorForAd/hide/$id';
  static String adRequestEdit(int id) => '$_supervisorForAd/request-edit/$id';
  static const adMyAccess = '$_supervisorForAd/my-access';

  // The signed-in supervisor's own wallet: balance and withdrawal requests to
  // finance.
  static const walletSummary = 'api/Wallet/Summary';
  static const walletWithdraw = 'api/Wallet/Withdraw';
  static const walletMyWithdrawals = 'api/Wallet/MyWithdrawals';
  static const adReports = '$_supervisorForAd/reports';
  static const accountChangePassword = 'api/Account/ChangePassword';
  static const accountSettings = 'api/Account/Settings';
  static const accountUpdatePreferences = 'api/Account/UpdatePreferences';
  static const adAuditLog = '$_supervisorForAd/audit-log';

  static const _supervisorMerchant = 'api/supervisor/merchant';
  static const merchantStats = '$_supervisorMerchant/stats';
  static const merchantList = '$_supervisorMerchant/merchants';
  static String merchantDetails(int id) => '$_supervisorMerchant/merchants/$id';
  static String merchantApprove(int id) => '$_supervisorMerchant/merchants/$id/approve';
  static String merchantReject(int id) => '$_supervisorMerchant/merchants/$id/reject';
  static String merchantRequestInfo(int id) => '$_supervisorMerchant/merchants/$id/request-info';
  static String merchantSuspend(int id) => '$_supervisorMerchant/merchants/$id/suspend';
  static String merchantReactivate(int id) => '$_supervisorMerchant/merchants/$id/reactivate';
  static String merchantOrders(int id) => '$_supervisorMerchant/merchants/$id/orders';
  static String merchantOrderCancel(int orderId) => '$_supervisorMerchant/orders/$orderId/cancel';
  static String merchantProductHide(int id) => '$_supervisorMerchant/products/$id/hide';
  static String merchantProductShow(int id) => '$_supervisorMerchant/products/$id/show';
  // products?status=pending|approved|rejected|suspended|all
  static const merchantProducts = '$_supervisorMerchant/products';
  static const merchantProductsPendingCount = '$_supervisorMerchant/products/pending-count';
  static String merchantProduct(int id) => '$_supervisorMerchant/products/$id';
  /// [decision]: approve | reject | suspend | reopen
  static String merchantProductDecision(int id, String decision) => '$_supervisorMerchant/products/$id/$decision';
  static const merchantWithdrawals = '$_supervisorMerchant/withdrawals';
  // تمويل منتجات التجار (مميز / VIP): مشرف التجار بيوافق أو يرفض أو يطلب تعديل.
  static const productPromotions = 'api/ProductPromotions/supervisor';
  static const productPromotionsPendingCount = 'api/ProductPromotions/supervisor/pending-count';
  static String productPromotionDecision(int id, String decision) => 'api/ProductPromotions/$id/$decision';
  static const merchantEvents = '$_supervisorMerchant/events';
  static const merchantSupervisorMe = '$_supervisorMerchant/me';
  static String merchantChat(int id) => '$_supervisorMerchant/merchants/$id/chat';

  /// Delete requests of VIP ads, decided by the products / used-goods supervisor.
  static const vipAdDeletions = 'api/AdDeletionRequests';
  static String vipAdDeletionApprove(int id) => 'api/AdDeletionRequests/$id/approve';
  static String vipAdDeletionReject(int id) => 'api/AdDeletionRequests/$id/reject';

  static const _supervisorForSr = 'api/SupervisorForSR';


  static const serviceStats = '$_supervisorForSr/stats';
  static const servicePending = '$_supervisorForSr/pending';
  static const serviceRequests = '$_supervisorForSr/requests';
  static String serviceDetails(int id) => '$_supervisorForSr/details/$id';
  static String serviceApprove(int id) => '$_supervisorForSr/approve/$id';
  static String serviceReject(int id) => '$_supervisorForSr/reject/$id';
  static String serviceUpdateAndApprove(int id) =>
      '$_supervisorForSr/update-and-approve/$id';
  static String serviceRequestInfo(int id) =>
      '$_supervisorForSr/request-info/$id';
  static String serviceReturnRequest(int id) =>
      '$_supervisorForSr/return-request/$id';
  static String serviceSuspendRequest(int id) =>
      '$_supervisorForSr/suspend-request/$id';
  static String serviceEscalateRequest(int id) =>
      '$_supervisorForSr/escalate-request/$id';  static String serviceEscalateProvider(int providerId) =>
      '$_supervisorForSr/escalate-provider/$providerId';
  static const serviceProviderEscalations =
      '$_supervisorForSr/provider-escalations';
  static String serviceCloseProviderEscalation(int providerId) =>
      '$_supervisorForSr/close-provider-escalation/$providerId';
  static String serviceSubcategories(int requestId) =>
      '$_supervisorForSr/subcategories/$requestId';
  static String serviceUpdateCategory(int id) =>
      '$_supervisorForSr/update-category/$id';

  static const serviceProvidersDirectory =
      '$_supervisorForSr/providers-directory';
  static String serviceProviderProfile(int providerId) =>
      '$_supervisorForSr/provider-professional-profile/$providerId';
  static String serviceProviderState(int providerId) =>
      '$_supervisorForSr/provider-state/$providerId';

  // New service provider applications (ID card + selfie + services).
  static const serviceProviderApplications =
      '$_supervisorForSr/provider-applications';
  static const serviceProviderApplicationsPendingCount =
      '$_supervisorForSr/provider-applications/pending-count';
  static String serviceProviderApplication(int id) =>
      '$_supervisorForSr/provider-applications/$id';
  static String serviceProviderApplicationDecision(int id) =>
      '$_supervisorForSr/provider-applications/$id/decision';
  static String serviceProviderApplicationReopen(int id) =>
      '$_supervisorForSr/provider-applications/$id/reopen';
  static String serviceReassign(int requestId) =>
      '$_supervisorForSr/reassign/$requestId';

  static const serviceComplaintStats = '$_supervisorForSr/complaint/stats';
  static const serviceComplaints = '$_supervisorForSr/list';
  static String serviceComplaintEscalate(int id) =>
      '$_supervisorForSr/escalate/$id';
  static String serviceEnforceCompensation(int id) =>
      '$_supervisorForSr/enforce-compensation/$id';

  static const serviceAdvancedWallet = '$_supervisorForSr/advanced-wallet';
  static const serviceAdvancedWalletWithdraw =
      '$_supervisorForSr/advanced-wallet/withdraw';
  static const serviceAccountSettings = '$_supervisorForSr/account-settings';
  static const serviceAuditLog = '$_supervisorForSr/audit-log';
  static const serviceProfileOverview = '$_supervisorForSr/profile-overview';
  static const serviceReports = '$_supervisorForSr/reports';

  static const _supervisorUsed = 'api/SupervisorUsed';

  static const usedStats = '$_supervisorUsed/stats';
  static const usedAds = _supervisorUsed;
  static String usedAd(int id) => '$_supervisorUsed/$id';
  static String usedApprove(int id) => '$_supervisorUsed/$id/approve';
  static String usedRequestEdit(int id) => '$_supervisorUsed/$id/request-edit';
  static String usedSuspend(int id) => '$_supervisorUsed/$id/suspend';
  static String usedRestore(int id) => '$_supervisorUsed/$id/restore';

  static const wasalnyRequests = 'api/WasalnyRequest/supervisor';
  static String wasalnyRequest(int id) => '$wasalnyRequests/$id';
  static String wasalnyRequestApprove(int id) => '$wasalnyRequests/$id/approve';
  static String wasalnyRequestReject(int id) => '$wasalnyRequests/$id/reject';
  static String wasalnyRequestFreeze(int id) => '$wasalnyRequests/$id/freeze';
  static String wasalnyRequestReopen(int id) => '$wasalnyRequests/$id/reopen';
  static const usedAuditLog = '$_supervisorUsed/audit-log';
  static const usedReports = '$_supervisorUsed/reports';
  static const usedProfileOverview = '$_supervisorUsed/profile-overview';
  static const usedAdvancedWallet = '$_supervisorUsed/advanced-wallet';
  static const usedComplaintEscalations =
      '$_supervisorUsed/complaint-escalations';
  static String usedComplaintResolve(int id) =>
      '$_supervisorUsed/complaints/$id/resolve';
  static String usedApproveOrder(int orderId) =>
      'api/Order/Admin/ApproveOrder/$orderId';
  static String usedRejectWithPenalty(int id) =>
      '$_supervisorUsed/$id/reject-with-penalty';

  static const wosallyOrders = '$_supervisorUsed/wosally-orders';
  static String wosallyOrder(int id) => '$_supervisorUsed/wosally-orders/$id';
  static String wosallyApproveAndReveal(int id) =>
      '$_supervisorUsed/wosally-orders/$id/approve-and-reveal';
  static String wosallySendJointAlert(int id) =>
      '$_supervisorUsed/wosally-orders/$id/send-joint-alert';

  static const usedComplaints = '$_supervisorUsed/complaints';
  static String usedComplaintDetails(int id) =>
      '$_supervisorUsed/complaints/$id/details';
  static String usedComplaintFollowUp(int id) =>
      '$_supervisorUsed/complaints/$id/follow-up';
  static String usedComplaintSendToSeller(int id) =>
      '$_supervisorUsed/complaints/$id/send-to-seller';
  static String usedComplaintEscalate(int id) =>
      '$_supervisorUsed/complaints/$id/escalate';

  static const usedWallet = '$_supervisorUsed/wallet';

  /// Customers whose cash on delivery / pickup was locked after a NoShow order, and unlocking one
  /// (Admin and head supervisor).
  static const adminCashBlockedUsers = 'api/Admin/cash-blocked-users';
  static String adminCashUnblock(int userId) => 'api/Admin/cash-blocked-users/$userId/unblock';

  // ── مشرف وصلني (وصلني + مشوار المطار) ──
  static const _wasalnyRides = 'api/WasalnySupervisor';
  static const wasalnyRides = '$_wasalnyRides/rides';
  static const wasalnyRidesStats = '$_wasalnyRides/rides/stats';
  static String wasalnyRide(int id) => '$_wasalnyRides/rides/$id';
  static String wasalnyRideCancel(int id) => '$_wasalnyRides/rides/$id/cancel';
  static String wasalnyRidePublish(int id) => '$_wasalnyRides/rides/$id/publish';
  static String wasalnyRideMakePrivate(int id) => '$_wasalnyRides/rides/$id/make-private';
  static String wasalnyRideRemovePerson(int id) => '$_wasalnyRides/rides/$id/remove-person';
  static const wasalnyProviderApplications = '$_wasalnyRides/provider-applications';
  static String wasalnyProviderApplication(int id) => '$_wasalnyRides/provider-applications/$id';
  static String wasalnyProviderDecision(int id) => '$_wasalnyRides/provider-applications/$id/decision';
  static String wasalnyProviderReopen(int id) => '$_wasalnyRides/provider-applications/$id/reopen';
  static String wasalnyUserChat(int userId) => '$_wasalnyRides/users/$userId/chat';
  static const wasalnyProfile = '$_wasalnyRides/profile';

  // ── المدير التنفيذي ← مديرين الحركة بأنواعهم ──
  static const bossTrafficManagers = 'api/BossOfSupervisor/traffic-managers';
  static String bossTrafficManagerKind(int id) => '$bossTrafficManagers/$id/kind';
  static String bossTrafficManagerSupervisors(int id) => '$bossTrafficManagers/$id/supervisors';
  static const bossAddRequests = '$bossTrafficManagers/add-requests';
  static String bossAddRequestApprove(int id) => '$bossTrafficManagers/add-requests/$id/approve';
  static String bossAddRequestReject(int id) => '$bossTrafficManagers/add-requests/$id/reject';

  // ── مدير الحركة: طلبات إضافة مشرف للمدير التنفيذي ──
  static const tmAddRequests = 'api/TrafficManager/supervisors/add-requests';
  static String tmAddRequestCancel(int id) => 'api/TrafficManager/supervisors/add-requests/$id/cancel';

  static const _boss = 'api/BossOfSupervisor';

  static const bossOverview = '$_boss/dashboard-overview';
  static const bossSupervisors = '$_boss/supervisors';
  static const bossAddSupervisor = '$_boss/supervisors/add';
  static String bossSupervisorProfile(int id) => '$_boss/supervisors/$id/profile';
  static String bossSuspendSupervisor(int id) => '$_boss/supervisors/$id/suspend';
  static String bossDeleteSupervisor(int id) =>
      '$_boss/supervisors/$id/delete-permanent';
  static String bossSupervisorPermissions(int id) =>
      '$_boss/supervisors/$id/permissions';
  static String bossReactivateSupervisor(int id) =>
      '$_boss/supervisors/$id/reactivate';
  static String bossResetSupervisorPassword(int id) =>
      '$_boss/supervisors/$id/reset-password';
  static String bossEndSupervisorSessions(int id) =>
      '$_boss/supervisors/$id/end-sessions';
  static String bossSupervisorAuditLog(int id) =>
      '$_boss/supervisors/$id/audit-log';
  static const bossDeletionRequests = '$_boss/deletion-requests';
  static String bossApproveDeletion(int supervisorId) =>
      '$_boss/deletion-requests/$supervisorId/approve';
  static String bossRejectDeletion(int supervisorId) =>
      '$_boss/deletion-requests/$supervisorId/reject';
  static const bossOrdersAndDisputes = '$_boss/orders-and-disputes';
  /// طلبات المناديب اللي القرار فيها عند المدير التنفيذي (أماكن من غير مشرف مناديب).
  static const bossCourierPending = '$_boss/courier-pending';
  static String bossReevaluateRequest(int id) => '$_boss/requests/$id/reevaluate';
  static String bossResolveDispute(int id) => '$_boss/disputes/$id/resolve';
  static const bossTickets = '$_boss/tickets';
  static const bossMerchantComplaints = '$_boss/merchant-complaints';
  static String bossMerchantComplaintAction(int id) =>
      '$_boss/merchant-complaints/$id/action';
  static String bossComplaintDetails(int id) => '$_boss/complaints/$id/details';
  static String bossComplaintCompensate(int id) => '$_boss/complaints/$id/compensate';
  static String bossComplaintSuspendProvider(int id) =>
      '$_boss/complaints/$id/suspend-provider';
  static String bossComplaintWarn(int id) => '$_boss/complaints/$id/warn';
  // Order paid outside the platform: the seller refunds the buyer directly.
  static String bossComplaintSellerRefund(int id) => '$_boss/complaints/$id/seller-refund';
  static String bossComplaintSellerRefundConfirm(int id) =>
      '$_boss/complaints/$id/seller-refund/confirm';

  // Payout requests from the executive manager, executed by the finance
  // supervisor.
  static const financeRequests = 'api/FinanceRequests';
  static String executeFinanceRequest(int id) => 'api/FinanceRequests/$id/execute';
  static String rejectFinanceRequest(int id) => 'api/FinanceRequests/$id/reject';
  static String bossUnbanAndInvestigate(int id) =>
      '$_boss/complaints/$id/unban-and-investigate';
  static String bossComplaintDecision(int id) => '$_boss/complaints/$id/decision';
  static String bossSummonChat(int id) => '$_boss/complaints/$id/summon-chat';
  static String bossComplaintSummonChat(int id) =>
      '$_boss/complaints/$id/summon-chat';
  static String bossComplaintUnbanAndInvestigate(int id) =>
      '$_boss/complaints/$id/unban-and-investigate';
  static const bossProfile = '$_boss/profile';

  static const bossMe = '$_boss/me';
  static const bossMyActivity = '$_boss/me/activity';
  static const bossChangeMyPassword = '$_boss/me/change-password';
  static const bossEndMyOtherSessions = '$_boss/me/end-other-sessions';

  /// Notification to user-app users (audience = all / customers / merchants /
  /// captains).
  static const bossBroadcastUsers = '$_boss/broadcast-users';
  static const bossBroadcastUsersCount = '$_boss/broadcast-users/count';
  /// GET / PUT: the merchants radius and the captains radii (the bike has its
  /// own).
  static const bossRadiusSettings = '$_boss/radius-settings';
  /// Platform commission on merchants: the general rate plus per-merchant
  /// rates.
  static const financeMerchantCommission = 'api/FinanceRates/merchant-commission';
  static const financeDeliveryPricing = 'api/FinanceRates/delivery-pricing';
  /// Assigns merchants to merchant supervisors (filter=unassigned|all) and
  /// approves new merchants without a supervisor.
  static const bossMerchantAssignment = '$_boss/merchant-assignment';
  static String bossAssignMerchant(int merchantId) => '$_boss/merchant-assignment/$merchantId';
  static String financeMerchantCommissionFor(int merchantId) => 'api/FinanceRates/merchant-commission/$merchantId';
  /// Monthly salary + share of the app commission for every supervisor, traffic
  /// manager and the executive director (finance supervisor, admin-gated).
  static const staffPay = 'api/StaffPay';
  static String staffPayFor(int userId) => 'api/StaffPay/$userId';
  static String staffPayLog(int userId) => 'api/StaffPay/$userId/log';
  static const staffSalaries = 'api/StaffPay/salaries';
  static const staffSalariesPay = 'api/StaffPay/salaries/pay';
  static const staffShares = 'api/StaffPay/shares';

  /// Name-change requests from the user app (`?status=pending|done`); the head
  /// of supervisors approves (optionally with a corrected name) or rejects.
  static const nameChangeRequests = 'api/NameChange/requests';
  static String approveNameChange(int id) => 'api/NameChange/requests/$id/approve';
  static String rejectNameChange(int id) => 'api/NameChange/requests/$id/reject';

  // طلبات التاجر لتغيير مكان/عنوان المحل: مشرف التجار بتاعه يوافق أو يرفض.
  static const merchantLocationRequests = 'api/MerchantLocationChange/requests';
  static const merchantLocationPendingCount = 'api/MerchantLocationChange/pending-count';
  static String approveMerchantLocation(int id) => 'api/MerchantLocationChange/requests/$id/approve';
  static String rejectMerchantLocation(int id) => 'api/MerchantLocationChange/requests/$id/reject';
  static const merchantStoreNameRequests = 'api/MerchantStoreNameChange/requests';
  static const merchantStoreNamePendingCount = 'api/MerchantStoreNameChange/pending-count';
  static String approveMerchantStoreName(int id) => 'api/MerchantStoreNameChange/requests/$id/approve';
  static String rejectMerchantStoreName(int id) => 'api/MerchantStoreNameChange/requests/$id/reject';

  static const supervisorEscalations = 'api/SupervisorEscalations';
  static const mySupervisorEscalations = 'api/SupervisorEscalations/mine';
  static String decideSupervisorEscalation(int id) =>
      'api/SupervisorEscalations/$id/decide';
  static const bossWallet = '$_boss/wallet';
  static const bossWalletPayout = '$_boss/wallet/payout';

  /// Broadcast from the executive manager to supervisors (instant
  /// notification + log).
  static const bossBroadcast = '$_boss/broadcast';

  // Berwah market branches: managed by the executive manager; the admin
  // approves deletions.
  static const _branches = 'api/BrowahBranches';
  static const marketBranches = _branches;
  static String marketBranch(int id) => '$_branches/$id';
  static String marketBranchDeleteRequest(int id) => '$_branches/$id/delete-request';
  static const marketBranchDeletionRequests = '$_branches/deletion-requests';
  static String marketBranchApproveDeletion(int id) => '$_branches/$id/approve-deletion';
  static String marketBranchRejectDeletion(int id) => '$_branches/$id/reject-deletion';

  /// Egypt governorates and cities (same list as the user app).
  static const egyptPlaces = 'api/Places/Egypt';

  // Wallet withdrawal requests, approved by the finance supervisor (Accountant)
  // and the admin.
  static const _walletAdmin = 'api/Wallet/Admin';
  static const walletAdminWithdrawals = '$_walletAdmin/Withdrawals';
  static String walletAdminWithdrawalApprove(int id) =>
      '$_walletAdmin/Withdrawals/$id/Approve';
  static String walletAdminWithdrawalReject(int id) =>
      '$_walletAdmin/Withdrawals/$id/Reject';
}
