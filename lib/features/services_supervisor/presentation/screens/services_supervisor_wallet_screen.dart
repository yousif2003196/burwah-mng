import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/finance/domain/entities/withdrawal_request_entity.dart';
import 'package:barwah_app/features/finance/domain/repositories/finance_repository.dart';
import 'package:barwah_app/features/finance/presentation/utils/financial_request_notifications.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart' show OpsCard, OpsMenuTile, OpsNote, OpsTone, pushPage, tr;
import 'package:barwah_app/features/finance/presentation/screens/my_finance_decisions_screen.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_wallet/services_wallet_parts.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_wallet/services_wallet_wallet_summary_card.dart';

class ServicesSupervisorWalletScreen extends StatefulWidget {
  final SupervisorWalletOwner owner;

  const ServicesSupervisorWalletScreen({
    super.key,
    this.owner = SupervisorWalletOwner.services,
  });

  @override
  State<ServicesSupervisorWalletScreen> createState() =>
      _ServicesSupervisorWalletScreenState();
}

class _ServicesSupervisorWalletScreenState
    extends State<ServicesSupervisorWalletScreen> {
  num _availableBalance = 0;

  /// سبب تعليق السحب من المالية (لو الحساب متعلّق).
  String? _holdReason;

  Future<void> _loadBalance() async {
    if (!AuthSession.isSignedIn) return;
    try {
      final response = await sl<ApiConsumer>(instanceName: 'berwah')
          // All supervisors: the account's server wallet (withdrawals are
          // deducted from it).
          .get<Object>(ApiEndpoints.walletSummary);
      final body = response.data;
      final data = body is Map ? (body['data'] ?? body) : null;
      final balance = data is Map ? data['balance'] : null;
      final hold = data is Map ? data['withdrawHold'] : null;
      if (mounted) {
        setState(() {
          if (balance is num) _availableBalance = balance;
          _holdReason = hold is Map ? '${hold['reason'] ?? ''}'.trim() : null;
        });
      }
    } on Object catch (error) {
      debugPrint('Services wallet balance failed: $error');
    }
  }

  final _amountController =
      TextEditingController();
  final _instapayController = TextEditingController();
  final _walletPhoneController = TextEditingController();
  final _bankAccountController = TextEditingController();
  bool get _serverWallet =>
      AuthSession.isSignedIn &&
      (widget.owner == SupervisorWalletOwner.product ||
          widget.owner == SupervisorWalletOwner.merchant ||
          widget.owner == SupervisorWalletOwner.wasalny ||
          widget.owner == SupervisorWalletOwner.services);

  ServicesWalletWalletPayoutMethod _selectedMethod = ServicesWalletWalletPayoutMethod.instapay;
  FinancialOperationType _operationType = FinancialOperationType.withdrawal;
  List<WithdrawalRequestEntity> _requests = [];
  bool _isLoadingRequests = true;
  bool _isSubmitting = false;
  bool _requestsLoadFailed = false;
  String get _sourceAccount => switch (widget.owner) {
        SupervisorWalletOwner.product => 'products',
        _ => widget.owner.name,
      };

  @override
  void initState() {
    super.initState();
    _loadBalance();
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    if (mounted) {
      setState(() {
        _isLoadingRequests = true;
        _requestsLoadFailed = false;
      });
    }
    if (_serverWallet) {
      try {
        final response = await sl<ApiConsumer>(instanceName: 'berwah')
            .get<Object>(ApiEndpoints.walletMyWithdrawals);
        final body = response.data;
        final data = body is Map ? body['data'] : null;
        if (!mounted) return;
        setState(() {
          _requests = [
            if (data is List)
              for (final row in data)
                if (row is Map) _fromServer(Map<String, dynamic>.from(row)),
          ];
          _isLoadingRequests = false;
        });
      } on Object catch (error) {
        debugPrint('Wallet withdrawals failed: $error');
        if (!mounted) return;
        setState(() {
          _isLoadingRequests = false;
          _requestsLoadFailed = true;
        });
      }
      return;
    }
    try {
      final result = await sl<FinanceRepository>().getSupervisorWithdrawals();
      if (!mounted) return;
      result.fold(
        (failure) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: StateError(failure.message),
              library: 'supervisor wallet',
              context: ErrorDescription('while loading financial requests'),
            ),
          );
          setState(() {
            _isLoadingRequests = false;
            _requestsLoadFailed = true;
          });
        },
        (requests) => setState(() {
          _requests = requests
              .where((request) =>
                  request.sourceAccount == _sourceAccount ||
                  (widget.owner == SupervisorWalletOwner.product &&
                      request.sourceAccount == 'product'))
              .toList(growable: false);
          _isLoadingRequests = false;
          _requestsLoadFailed = false;
        }),
      );
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'supervisor wallet',
          context: ErrorDescription('while loading financial requests'),
        ),
      );
      if (!mounted) return;
      setState(() {
        _isLoadingRequests = false;
        _requestsLoadFailed = true;
      });
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _instapayController.dispose();
    _walletPhoneController.dispose();
    _bankAccountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
          centerTitle: true,
          leading: IconButton(
            tooltip: l10n.servicesWalletBack,
            onPressed: () => Navigator.of(context).maybePop(),
            icon: MotionIcon(isArabic ? Icons.arrow_forward : Icons.arrow_back),
          ),
          title: Text(
            l10n.servicesWalletTitle,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ),
        body: BrandRefreshIndicator(
          onRefresh: () async {
    await _loadBalance();
    await _loadRequests();
  },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
          children: [
            ScrollFx(child: ServicesWalletWalletSummaryCard(
                l10n: l10n,
                balance: _availableBalance,
                pending: _requests
                    .where((r) =>
                        r.operationType == FinancialOperationType.withdrawal &&
                        (r.status == RequestStatus.pending ||
                            r.status == RequestStatus.underInvestigation))
                    .fold<num>(0, (sum, r) => sum + r.grossAmount))),
            const SizedBox(height: 15),
            if (_holdReason != null)
              OpsNote(
                tr(context, 'السحب متعلّق على حسابك من المالية${_holdReason!.isEmpty ? '' : ': $_holdReason'}',
                    'Withdrawals are on hold${_holdReason!.isEmpty ? '' : ': $_holdReason'}'),
                tone: OpsTone.danger,
              ),
            OpsCard(
              padding: EdgeInsets.zero,
              child: OpsMenuTile(
                icon: Icons.gavel_outlined,
                title: tr(context, 'قراراتي المالية', 'My finance decisions'),
                hint: tr(context, 'استردادات وتعويضات طلّعتها وحالتها عند المالية', 'Refunds and compensations you issued'),
                onTap: () => pushPage<void>(context, const MyFinanceDecisionsScreen()),
              ),
            ),
            const SizedBox(height: 15),
            ScrollFx(child: _buildWithdrawalForm(l10n)),
            const SizedBox(height: 18),
            ScrollFx(child: ServicesWalletHistory(l10n: l10n, isLoadingRequests: _isLoadingRequests, loadRequests: _loadRequests, requestsLoadFailed: _requestsLoadFailed, requests: _requests, hostContext: context)),
            const SizedBox(height: 14),
            ScrollFx(child: servicesWalletComplianceNote(l10n)),
          ],
        )),
      ),
    );
  }

  Widget _buildWithdrawalForm(AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.surfaceHighlight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _operationType == FinancialOperationType.withdrawal
                      ? l10n.servicesWalletWithdrawalTitle
                      : l10n.financeWalletDepositTitle,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              MotionIcon(
                Icons.currency_exchange_outlined,
                color: AppColors.infoDark,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  key: const ValueKey('wallet_withdrawal_operation'),
                  label: Text(l10n.financeWalletWithdrawal),
                  selected: _operationType == FinancialOperationType.withdrawal,
                  onSelected: _isSubmitting
                      ? null
                      : (_) => setState(
                            () => _operationType =
                                FinancialOperationType.withdrawal,
                          ),
                ),
              ),
              if (!_serverWallet) ...[
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  key: const ValueKey('wallet_deposit_operation'),
                  label: Text(l10n.financeWalletDeposit),
                  selected: _operationType == FinancialOperationType.deposit,
                  onSelected: _isSubmitting
                      ? null
                      : (_) => setState(
                            () =>
                                _operationType = FinancialOperationType.deposit,
                          ),
                ),
              ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _operationType == FinancialOperationType.withdrawal
                ? l10n.financeWalletWithdrawalNote
                : l10n.financeWalletDepositNote,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.servicesWalletAmountLabel,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            key: const ValueKey('services_wallet_amount'),
            controller: _amountController,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              suffixText: l10n.servicesProfileCurrency,
              filled: true,
              fillColor: AppColors.surfaceLight,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          if (_operationType == FinancialOperationType.withdrawal) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                for (final percent in const [25, 50, 75])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(end: 7),
                      child: ServicesWalletAmountPreset(
                        label: '$percent%',
                        onTap: () => _setAmount(
                            (_availableBalance * percent / 100).round()),
                      ),
                    ),
                  ),
                Expanded(
                  child: ServicesWalletAmountPreset(
                    label: l10n.servicesWalletMaxAmount,
                    emphasized: true,
                    onTap: () => _setAmount(_availableBalance.round()),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Text(
            l10n.servicesWalletMethodTitle,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 8),
          RadioGroup<ServicesWalletWalletPayoutMethod>(
            groupValue: _selectedMethod,
            onChanged: (value) {
              if (value != null) setState(() => _selectedMethod = value);
            },
            child: Column(
              children: [
                _buildMethodCard(
                  method: ServicesWalletWalletPayoutMethod.instapay,
                  title: l10n.servicesWalletInstapay,
                  subtitle: l10n.servicesWalletInstapayDetails,
                  icon: Icons.bolt,
                  isSelected: _selectedMethod == ServicesWalletWalletPayoutMethod.instapay,
                  child: TextField(
                    key: const ValueKey('services_wallet_instapay'),
                    controller: _instapayController,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.end,
                    decoration:
                        servicesWalletDestinationDecoration(l10n.servicesWalletInstapayId),
                  ),
                ),
                const SizedBox(height: 8),
                _buildMethodCard(
                  method: ServicesWalletWalletPayoutMethod.mobileWallet,
                  title: l10n.servicesWalletMobileWallet,
                  subtitle: l10n.servicesWalletMobileWalletDetails,
                  icon: Icons.account_balance_wallet_outlined,
                  isSelected:
                      _selectedMethod == ServicesWalletWalletPayoutMethod.mobileWallet,
                  child: TextField(
                    key: const ValueKey('services_wallet_phone'),
                    controller: _walletPhoneController,
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.end,
                    decoration:
                        servicesWalletDestinationDecoration(l10n.servicesWalletMobileNumber),
                  ),
                ),
                const SizedBox(height: 8),
                _buildMethodCard(
                  method: ServicesWalletWalletPayoutMethod.bank,
                  title: l10n.servicesWalletBank,
                  subtitle: l10n.servicesWalletBankDetails,
                  icon: Icons.account_balance_outlined,
                  isSelected: _selectedMethod == ServicesWalletWalletPayoutMethod.bank,
                  child: TextField(
                    key: const ValueKey('services_wallet_bank'),
                    controller: _bankAccountController,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.end,
                    decoration:
                        servicesWalletDestinationDecoration(l10n.servicesWalletBankAccount),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MotionIcon(
                  Icons.policy_outlined,
                  color: AppColors.infoDark,
                  size: 19,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.servicesWalletReviewNote,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                      height: 1.55,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              key: const ValueKey('services_wallet_submit'),
              onPressed: _isSubmitting ? null : () => _submitRequest(l10n),
              icon: const MotionIcon(Icons.check_circle_outline),
              label: Text(
                _operationType == FinancialOperationType.withdrawal
                    ? l10n.servicesWalletSubmit
                    : l10n.financeWalletSubmitDeposit,
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMethodCard({
    required ServicesWalletWalletPayoutMethod method,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required Widget child,
  }) {
    return InkWell(
      onTap: () => setState(() => _selectedMethod = method),
      borderRadius: BorderRadius.circular(13),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.infoLight : AppColors.surfaceLight,
          border: Border.all(
            color: isSelected ? AppColors.infoBorder : Colors.transparent,
          ),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                MotionIcon(icon, color: AppColors.infoDark, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                Radio<ServicesWalletWalletPayoutMethod>(
                  value: method,
                ),
              ],
            ),
            if (isSelected) ...[
              const SizedBox(height: 8),
              child,
            ],
          ],
        ),
      ),
    );
  }

  void _setAmount(int amount) {
    _amountController.text = amount.toString();
  }

  Future<void> _submitRequest(AppLocalizations l10n) async {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null ||
        !amount.isFinite ||
        amount <= 0 ||
        (_operationType == FinancialOperationType.withdrawal &&
            amount > _availableBalance)) {
      _showMessage(
        _operationType == FinancialOperationType.withdrawal
            ? l10n.servicesWalletAmountError
            : l10n.financeWalletInvalidDepositAmount,
      );
      return;
    }

    final destination = switch (_selectedMethod) {
      ServicesWalletWalletPayoutMethod.instapay => _instapayController.text.trim(),
      ServicesWalletWalletPayoutMethod.mobileWallet => _walletPhoneController.text.trim(),
      ServicesWalletWalletPayoutMethod.bank => _bankAccountController.text.trim(),
    };
    if (destination.isEmpty) {
      _showMessage(l10n.servicesWalletDestinationError);
      return;
    }

    final isWithdrawal = _operationType == FinancialOperationType.withdrawal;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          isWithdrawal
              ? l10n.financeWalletConfirmWithdrawal
              : l10n.financeWalletConfirmDeposit,
        ),
        content: Text(
          (isWithdrawal
              ? l10n.financeWalletConfirmWithdrawalMessage
              : l10n.financeWalletConfirmDepositMessage)(
            amount.toString(),
            l10n.servicesProfileCurrency,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.logoutCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.productConfirmAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isSubmitting = true);
    if (_serverWallet) {
      if (!isWithdrawal) {
        setState(() => _isSubmitting = false);
        _showMessage('الإيداع مش متاح من محفظة المشرف.');
        return;
      }
      try {
        final response = await sl<ApiConsumer>(instanceName: 'berwah').post<Object>(
          ApiEndpoints.walletWithdraw,
          data: {
            'amount': amount,
            'method': switch (_selectedMethod) {
              ServicesWalletWalletPayoutMethod.instapay => 'instapay',
              ServicesWalletWalletPayoutMethod.mobileWallet => 'cash',
              ServicesWalletWalletPayoutMethod.bank => 'bank',
            },
            'destination': destination.replaceAll(' ', ''),
            'holderName': AuthSession.name,
          },
        );
        final body = response.data;
        final message = body is Map ? '${body['message'] ?? ''}'.trim() : '';
        if (!mounted) return;
        setState(() => _isSubmitting = false);
        _showMessage(message.isEmpty ? l10n.financeWalletWithdrawalRequestSent : message);
        await _loadBalance();
        await _loadRequests();
      } on DioException catch (error) {
        final body = error.response?.data;
        final message = body is Map ? '${body['message'] ?? ''}'.trim() : '';
        if (!mounted) return;
        setState(() => _isSubmitting = false);
        _showMessage(message.isEmpty ? l10n.financeWalletRequestFailed : message);
      }
      return;
    }
    final method = switch (_selectedMethod) {
      ServicesWalletWalletPayoutMethod.instapay => l10n.servicesWalletInstapay,
      ServicesWalletWalletPayoutMethod.mobileWallet => l10n.servicesWalletMobileWallet,
      ServicesWalletWalletPayoutMethod.bank => l10n.servicesWalletBank,
    };
    final requester = switch (widget.owner) {
      SupervisorWalletOwner.merchant => (
          l10n.merchantProfileName,
          l10n.merchantSupervisorRoleBadge,
        ),
      SupervisorWalletOwner.product => (
          l10n.productProfileName,
          l10n.productSupervisorRoleBadge,
        ),
      SupervisorWalletOwner.services => (
          l10n.servicesProfileName,
          l10n.servicesSupervisorRoleBadge,
        ),
      SupervisorWalletOwner.wasalny => (
          l10n.productProfileName,
          l10n.wasalnySupervisorRoleBadge,
        ),
    };
    final result =
        await sl<FinanceRepository>().submitSupervisorFinancialRequest(
      beneficiaryName: requester.$1,
      beneficiaryRole: requester.$2,
      sourceAccount: _sourceAccount,
      amount: amount,
      operationType: _operationType,
      bankName: method,
      iban: destination,
      transferMethod: method,
      dateText:
          MaterialLocalizations.of(context).formatShortDate(DateTime.now()),
    );
    if (!mounted) return;
    final request = result.fold(
      (failure) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: StateError(failure.message),
            library: 'supervisor wallet',
            context: ErrorDescription(
              'while submitting a financial request to finance review',
            ),
          ),
        );
        setState(() => _isSubmitting = false);
        _showMessage(l10n.financeWalletRequestFailed);
        return null;
      },
      (request) => request,
    );
    if (request == null) return;
    await notifyFinanceOfSupervisorRequest(request);
    if (!mounted) return;
    setState(() {
      _requests = [request, ..._requests];
      _isSubmitting = false;
    });
    _showMessage(
      isWithdrawal
          ? l10n.financeWalletWithdrawalRequestSent
          : l10n.financeWalletDepositRequestSent,
    );
  }

  WithdrawalRequestEntity _fromServer(Map<String, dynamic> row) {
    double number(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
    final amount = number(row['amount']);
    final fee = number(row['fee']);
    final raw = '${row['createdAt'] ?? ''}';
    final created = DateTime.tryParse(raw.endsWith('Z') ? raw : '${raw}Z')?.toLocal();
    final method = switch ('${row['method']}') {
      'instapay' => 'إنستا باي',
      'cash' || 'vodafone_cash' => 'محفظة كاش',
      'bank' => 'تحويل بنكي',
      final other => other,
    };
    final reason = '${row['rejectReason'] ?? ''}'.trim();
    return WithdrawalRequestEntity(
      id: 'srv-wd-${row['id']}',
      requestNumber: '#WD-${row['id']}',
      beneficiaryName: AuthSession.name,
      beneficiaryRole: '',
      beneficiaryType: BeneficiaryType.supervisor,
      grossAmount: amount,
      platformFeePercentage: amount == 0 ? 0 : fee * 100 / amount,
      platformFeeAmount: fee,
      netAmount: amount - fee,
      bankName: method,
      iban: '${row['destination'] ?? ''}',
      dateText: created == null
          ? ''
          : '${created.year}/${created.month.toString().padLeft(2, '0')}/${created.day.toString().padLeft(2, '0')}',
      status: switch ('${row['status']}') {
        'paid' => RequestStatus.approved,
        'rejected' => RequestStatus.rejected,
        _ => RequestStatus.pending,
      },
      alertNotice: reason.isEmpty ? null : 'سبب الرفض: $reason',
      transferMethod: method,
      sourceAccount: _sourceAccount,
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
