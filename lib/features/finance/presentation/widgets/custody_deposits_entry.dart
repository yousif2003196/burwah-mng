import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/finance/data/datasources/custody_deposits_api.dart';
import 'package:barwah_app/features/finance/presentation/screens/custody_deposits_screen.dart';

/// بطاقة الدخول لـ«إيداعات العهدة» في لوحة المشرف المالي مع عدّاد اللي بيتراجع.
class CustodyDepositsEntry extends StatefulWidget {
  const CustodyDepositsEntry({super.key});

  @override
  State<CustodyDepositsEntry> createState() => _CustodyDepositsEntryState();
}

class _CustodyDepositsEntryState extends State<CustodyDepositsEntry> {
  int _pending = 0;
  double _amount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final page = await CustodyDepositsApi().list();
      if (!mounted) return;
      setState(() {
        _pending = page.pending;
        _amount = page.pendingAmount;
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () async {
        await Navigator.push<void>(
          context,
          MaterialPageRoute(builder: (_) => const CustodyDepositsScreen()),
        );
        _load();
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _pending > 0 ? AppColors.warning : AppColors.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primaryDark,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.account_balance_wallet_outlined, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('إيداعات العهدة',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.ink)),
                  const SizedBox(height: 3),
                  Text(
                    _pending == 0
                        ? 'مفيش إيداعات بتتراجع من مشرفين المناديب'
                        : 'بيتراجع: $_pending • ${_amount.toStringAsFixed(0)} ج.م',
                    style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            MotionIcon(Icons.chevron_left_rounded, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}
