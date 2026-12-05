import 'package:dartz/dartz.dart';

import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';

/// Payout details the supervisor saved last time ("save for next time").
class SavedPayout {
  final String method; // bank / wallet / instapay
  final String bankName;
  final String holderName;
  final String account;
  const SavedPayout({required this.method, required this.bankName, required this.holderName, required this.account});

  factory SavedPayout.fromJson(Map<String, dynamic> j) => SavedPayout(
        method: j.str('method', 'bank'),
        bankName: j.str('bankName'),
        holderName: j.str('holderName'),
        account: j.str('account'),
      );
}

class WithdrawalRequest {
  final int id;
  final double amount;
  final String method;
  final String methodLabel;
  final String bankName;
  final String holderName;
  final String destination;
  final String status; // pending / paid / rejected / cancelled
  final String rejectReason;
  final String transferRef;
  final DateTime? createdAt;
  final DateTime? reviewedAt;

  const WithdrawalRequest({
    required this.id,
    required this.amount,
    required this.method,
    required this.methodLabel,
    required this.bankName,
    required this.holderName,
    required this.destination,
    required this.status,
    required this.rejectReason,
    required this.transferRef,
    this.createdAt,
    this.reviewedAt,
  });

  factory WithdrawalRequest.fromJson(Map<String, dynamic> j) => WithdrawalRequest(
        id: j.integer('id'),
        amount: j.dbl('amount'),
        method: j.str('method'),
        methodLabel: j.str('methodLabel'),
        bankName: j.str('bankName'),
        holderName: j.str('holderName'),
        destination: j.str('destination'),
        status: j.str('status', 'pending'),
        rejectReason: j.str('rejectReason'),
        transferRef: j.str('transferRef'),
        createdAt: j.date('createdAt'),
        reviewedAt: j.date('reviewedAt'),
      );
}

class SupervisorWallet {
  final double available;
  final double held;
  final double minWithdrawal;
  final SavedPayout? saved;
  final Map<String, int> counts;
  final List<WithdrawalRequest> requests;

  const SupervisorWallet({
    required this.available,
    required this.held,
    required this.minWithdrawal,
    this.saved,
    required this.counts,
    required this.requests,
  });

  factory SupervisorWallet.fromJson(Map<String, dynamic> j) {
    final counts = j.obj('counts');
    return SupervisorWallet(
      available: j.dbl('available'),
      held: j.dbl('held'),
      minWithdrawal: j.dbl('minWithdrawal', 100),
      saved: j.objOrNull('saved') == null ? null : SavedPayout.fromJson(j.obj('saved')),
      counts: {for (final k in ['pending', 'paid', 'rejected']) k: counts.integer(k)},
      requests: j.objs('requests').map(WithdrawalRequest.fromJson).toList(),
    );
  }
}

/// `api/SupervisorWallet`: shared by the couriers supervisor and the traffic
/// manager. Withdrawals have no OTP; the amount is held until the finance
/// supervisor pays or rejects.
class SupervisorWalletApi {
  SupervisorWalletApi(this.api);

  final OpsApi api;
  static const _base = 'api/SupervisorWallet';

  Future<Either<Failure, SupervisorWallet>> wallet({String status = 'all'}) =>
      OpsApi.guard(() async => SupervisorWallet.fromJson(asJson(await api.get(_base, query: {'status': status}))));

  Future<Either<Failure, String>> withdraw({
    required double amount,
    required String method,
    required String bankName,
    required String holderName,
    required String account,
    required bool save,
  }) =>
      OpsApi.guard(() async => (await api.post('$_base/withdraw', {
            'amount': amount,
            'method': method,
            'bankName': bankName,
            'holderName': holderName,
            'account': account,
            'save': save,
          }))
              .message);

  Future<Either<Failure, String>> cancel(int id) =>
      OpsApi.guard(() async => (await api.post('$_base/withdrawals/$id/cancel')).message);
}
