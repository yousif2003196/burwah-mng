import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/supervisor_wallet/data/supervisor_wallet_api.dart';
import 'package:barwah_app/features/supervisor_wallet/presentation/withdraw_sheet.dart';

/// Wallet card for a profile screen: balance, held amount, Withdraw and
/// Withdrawal requests. Shared by the couriers supervisor and the traffic
/// manager.
class SupervisorWalletCard extends StatefulWidget {
  const SupervisorWalletCard({super.key});

  @override
  State<SupervisorWalletCard> createState() => _SupervisorWalletCardState();
}

class _SupervisorWalletCardState extends State<SupervisorWalletCard> {
  late final _cubit = RemoteCubit<SupervisorWallet>(() => sl<SupervisorWalletApi>().wallet())..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<RemoteState<SupervisorWallet>>(
      stream: _cubit.stream,
      initialData: _cubit.state,
      builder: (context, snap) {
        final w = _cubit.data;
        return OpsCard(
          dark: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr(context, 'المحفظة', 'Wallet'), style: TextStyle(color: onDarkMuted, fontSize: 12.5)),
              const SizedBox(height: 4),
              if (snap.data is RemoteFailed<SupervisorWallet>)
                Text((snap.data as RemoteFailed<SupervisorWallet>).message, style: TextStyle(color: onDark))
              else
                Text(w == null ? '—' : money(w.available),
                    style: TextStyle(color: onDark, fontSize: 26, fontWeight: FontWeight.w800)),
              if ((w?.held ?? 0) > 0)
                Text(tr(context, 'محجوز في طلبات سحب: ${money(w!.held)}', 'Held in withdrawals: ${money(w!.held)}'),
                    style: TextStyle(color: onDarkMuted, fontSize: 12)),
              const SizedBox(height: 12),
              OpsButtonRow(children: [
                OpsButton(
                  label: tr(context, 'سحب', 'Withdraw'),
                  icon: Icons.south_west,
                  kind: OpsButtonKind.tonal,
                  onPressed: w == null
                      ? null
                      : () async {
                          if (await showWithdrawSheet(context, w)) _cubit.load();
                        },
                ),
                OpsButton(
                  label: tr(context, 'طلبات السحب', 'Requests'),
                  icon: Icons.receipt_long_outlined,
                  kind: OpsButtonKind.outline,
                  onPressed: () async {
                    await pushPage<void>(context, const WithdrawRequestsScreen());
                    _cubit.load();
                  },
                ),
              ]),
            ],
          ),
        );
      },
    );
  }
}

/// Withdrawal requests (WithdrawRequests.png): available and held, status
/// filters, a card per request (pending: stages + cancel, paid: transfer
/// reference, rejected: reason and refund).
class WithdrawRequestsScreen extends StatefulWidget {
  const WithdrawRequestsScreen({super.key});

  @override
  State<WithdrawRequestsScreen> createState() => _WithdrawRequestsScreenState();
}

class _WithdrawRequestsScreenState extends State<WithdrawRequestsScreen> {
  String _status = 'all';
  late final _cubit = RemoteCubit<SupervisorWallet>(() => sl<SupervisorWalletApi>().wallet(status: _status))..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _filter(String s) {
    setState(() => _status = s);
    _cubit.reloadWith(() => sl<SupervisorWalletApi>().wallet(status: s));
  }

  Future<void> _cancel(WithdrawalRequest r) async {
    final ok = await runAction(context, () async {
      final result = await sl<SupervisorWalletApi>().cancel(r.id);
      return result.fold((f) => (ok: false, message: f.message), (m) => (ok: true, message: m));
    });
    if (ok) _cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'طلبات السحب', 'Withdrawal requests'),
      actions: [
        IconButton(
          icon: const Icon(Icons.add),
          tooltip: tr(context, 'سحب', 'Withdraw'),
          onPressed: () async {
            final w = _cubit.data;
            if (w != null && await showWithdrawSheet(context, w)) _cubit.load();
          },
        ),
      ],
      body: OpsRemoteList<SupervisorWallet>(
        cubit: _cubit,
        builder: (context, w) => [
          OpsStatsRow(tiles: [
            OpsStatTile(value: money(w.available), label: tr(context, 'المتاح', 'Available'), highlighted: true),
            OpsStatTile(value: money(w.held), label: tr(context, 'المحجوز', 'Held'), color: AppColors.warningDark),
          ]),
          const SizedBox(height: 12),
          OpsChips(chips: [
            for (final s in const ['all', 'pending', 'paid', 'rejected'])
              OpsChipData(
                _statusLabel(context, s),
                selected: _status == s,
                count: s == 'all' ? null : w.counts[s],
                onTap: () => _filter(s),
              ),
          ]),
          if (w.requests.isEmpty)
            OpsEmpty(icon: Icons.receipt_long_outlined, text: tr(context, 'مفيش طلبات سحب', 'No withdrawal requests'))
          else
            for (final r in w.requests) _RequestCard(request: r, onCancel: () => _cancel(r)),
        ],
      ),
    );
  }
}

String _statusLabel(BuildContext context, String s) => switch (s) {
      'pending' => tr(context, 'بيتراجع', 'Pending'),
      'paid' => tr(context, 'اتحوّل', 'Paid'),
      'rejected' => tr(context, 'مرفوض', 'Rejected'),
      'cancelled' => tr(context, 'ملغي', 'Cancelled'),
      _ => tr(context, 'الكل', 'All'),
    };

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request, required this.onCancel});
  final WithdrawalRequest request;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final tone = switch (r.status) {
      'paid' => OpsTone.success,
      'rejected' => OpsTone.danger,
      'cancelled' => OpsTone.neutral,
      _ => OpsTone.warning,
    };
    return OpsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Text(money(r.amount), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink)),
            const Spacer(),
            OpsBadge(_statusLabel(context, r.status), tone: tone),
          ]),
          const SizedBox(height: 4),
          Text(
            [r.methodLabel, if (r.bankName.isNotEmpty) r.bankName, r.destination].join(' · '),
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
          ),
          Text('${dateOf(r.createdAt)} ${timeOf(r.createdAt)}', style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
          if (r.status == 'pending') ...[
            const SizedBox(height: 10),
            Row(children: [
              _Stage(label: tr(context, 'اتبعت', 'Sent'), done: true),
              _Stage(label: tr(context, 'عند المشرف المالي', 'With finance'), done: true),
              _Stage(label: tr(context, 'التحويل', 'Transfer'), done: false),
            ]),
            const SizedBox(height: 10),
            OpsButton(label: tr(context, 'إلغاء الطلب', 'Cancel request'), kind: OpsButtonKind.danger, onPressed: onCancel),
          ],
          if (r.status == 'paid' && r.transferRef.isNotEmpty) ...[
            const SizedBox(height: 8),
            OpsNote(tr(context, 'رقم التحويل: ${r.transferRef}', 'Transfer ref: ${r.transferRef}'), tone: OpsTone.success, margin: EdgeInsets.zero),
          ],
          if (r.status == 'rejected') ...[
            const SizedBox(height: 8),
            OpsNote(
              tr(context, 'السبب: ${r.rejectReason.isEmpty ? '—' : r.rejectReason} · المبلغ رجع لرصيدك',
                  'Reason: ${r.rejectReason.isEmpty ? '—' : r.rejectReason} · refunded to your balance'),
              tone: OpsTone.danger,
              margin: EdgeInsets.zero,
            ),
          ],
        ],
      ),
    );
  }
}

class _Stage extends StatelessWidget {
  const _Stage({required this.label, required this.done});
  final String label;
  final bool done;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Container(height: 4, margin: const EdgeInsets.symmetric(horizontal: 2), color: done ? AppColors.success : AppColors.cardBorder),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(fontSize: 11, color: done ? AppColors.ink : AppColors.textMuted)),
        ]),
      );
}
