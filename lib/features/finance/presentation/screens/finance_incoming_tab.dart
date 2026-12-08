import 'package:flutter/material.dart';

import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/presentation/screens/custody_deposits_screen.dart';
import 'package:barwah_app/features/finance/presentation/screens/wallet_topups_screen.dart';

/// تبويب «الوارد»: الفلوس اللي داخلة للشركة ومحتاجة تأكيد:
/// شحن المحافظ (عملاء وتجار) وإيداعات عهدة مشرفين المناديب.
class FinanceIncomingTab extends StatefulWidget {
  const FinanceIncomingTab({super.key});

  @override
  State<FinanceIncomingTab> createState() => _FinanceIncomingTabState();
}

class _FinanceIncomingTabState extends State<FinanceIncomingTab> with AutomaticKeepAliveClientMixin<FinanceIncomingTab> {
  int _view = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
        child: OpsSegmented(
          labels: [tr(context, 'شحن المحافظ', 'Wallet top-ups'), tr(context, 'إيداعات العهدة', 'Custody deposits')],
          index: _view,
          onChanged: (i) => setState(() => _view = i),
        ),
      ),
      Expanded(
        child: IndexedStack(index: _view, children: const [
          WalletTopUpsScreen(embedded: true),
          CustodyDepositsScreen(embedded: true),
        ]),
      ),
    ]);
  }
}
