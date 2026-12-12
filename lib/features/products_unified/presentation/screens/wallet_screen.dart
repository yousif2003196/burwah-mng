import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';
import 'package:barwah_app/features/supervisor_wallet/data/supervisor_wallet_api.dart';
import 'package:barwah_app/features/supervisor_wallet/presentation/withdraw_requests_screen.dart';
import 'package:barwah_app/features/supervisor_wallet/presentation/withdraw_sheet.dart';

/// المحفظة: الرصيد، المعلّق، طلب السحب، وآخر العمليات.
class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  late final _wallet = RemoteCubit<SupervisorWallet>(() => sl<SupervisorWalletApi>().wallet())..load();
  late final _moves = RemoteCubit<List<WalletMove>>(sl<ProductsUnifiedApi>().walletMoves)..load();

  @override
  void dispose() {
    _wallet.close();
    _moves.close();
    super.dispose();
  }

  Future<void> _withdraw(SupervisorWallet wallet) async {
    if (!await showWithdrawSheet(context, wallet)) return;
    await Future.wait([_wallet.load(), _moves.load()]);
  }

  @override
  Widget build(BuildContext context) => ProductsPage(
        title: tr(context, 'المحفظة', 'Wallet'),
        body: OpsRemoteList<SupervisorWallet>(
          cubit: _wallet,
          padding: kProductsPagePadding,
          builder: (context, wallet) => [
            _BalanceCard(wallet: wallet),
            ProductAction(
              label: tr(context, 'طلب سحب', 'Withdraw'),
              icon: Icons.north_east_rounded,
              solid: true,
              height: 48,
              onPressed: wallet.available >= wallet.minWithdrawal ? () => _withdraw(wallet) : null,
            ),
            const SizedBox(height: 6),
            Text(
              tr(context, 'أقل مبلغ للسحب ${egp(context, wallet.minWithdrawal)}، والمالية بتراجع الطلب قبل التحويل.',
                  'Minimum ${egp(context, wallet.minWithdrawal)}; finance reviews the request first.'),
              style: cardMetaStyle,
            ),
            const SizedBox(height: 12),
            OpsCard(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Material(
                type: MaterialType.transparency,
                child: OpsMenuTile(
                  icon: Icons.receipt_long_outlined,
                  title: tr(context, 'طلبات السحب', 'Withdrawal requests'),
                  badge: wallet.counts['pending'],
                  onTap: () async {
                    await pushPage<void>(context, const WithdrawRequestsScreen());
                    await _wallet.load();
                  },
                ),
              ),
            ),
            OpsSectionTitle(tr(context, 'آخر العمليات', 'Recent transactions')),
            _recentMoves(),
          ],
        ),
      );

  Widget _recentMoves() => BlocBuilder<RemoteCubit<List<WalletMove>>, RemoteState<List<WalletMove>>>(
        bloc: _moves,
        builder: (context, state) => switch (state) {
          RemoteLoaded<List<WalletMove>>(:final data) when data.isEmpty => OpsEmpty(
              icon: Icons.account_balance_wallet_outlined,
              text: tr(context, 'لسه مفيش عمليات', 'No transactions yet'),
            ),
          RemoteLoaded<List<WalletMove>>(:final data) => OpsCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(children: [
                for (var i = 0; i < data.length; i++) _MoveRow(move: data[i], last: i == data.length - 1),
              ]),
            ),
          RemoteFailed<List<WalletMove>>(:final message) => OpsErrorView(message: message, onRetry: _moves.load),
          _ => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
        },
      );
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.wallet});
  final SupervisorWallet wallet;

  @override
  Widget build(BuildContext context) => OpsCard(
        dark: true,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr(context, 'الرصيد المتاح', 'Available balance'), style: TextStyle(fontSize: 12.5, color: onDarkMuted)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                egp(context, wallet.available),
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: onDark),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tr(context, 'معلّق: ${egp(context, wallet.held)}', 'On hold: ${egp(context, wallet.held)}'),
              style: TextStyle(fontSize: 12.5, color: onDarkMuted),
            ),
          ],
        ),
      );
}

class _MoveRow extends StatelessWidget {
  const _MoveRow({required this.move, required this.last});
  final WalletMove move;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final income = move.amount >= 0;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: last ? null : BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.cardBorder))),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(move.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: cardTitleStyle),
                Text(
                  [
                    dateOf(move.at),
                    if (move.state == 'pending') tr(context, 'معلّق', 'Pending'),
                  ].join(' · '),
                  style: cardMetaStyle,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '${income ? '+' : '−'} ${egp(context, move.amount.abs())}',
            style: cardPriceStyle.copyWith(color: income ? AppColors.successDark : AppColors.dangerDark),
          ),
        ],
      ),
    );
  }
}
