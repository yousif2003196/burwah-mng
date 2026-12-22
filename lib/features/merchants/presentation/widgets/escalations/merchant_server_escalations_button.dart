import 'package:flutter/material.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/supervisor_escalations_api.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_server_escalations_screen.dart';

/// The escalations button on the merchants supervisor home, with the counts
/// with the head and returned to them.
class MerchantServerEscalationsButton extends StatefulWidget {
  const MerchantServerEscalationsButton({super.key});

  @override
  State<MerchantServerEscalationsButton> createState() => _MerchantServerEscalationsButtonState();
}

class _MerchantServerEscalationsButtonState extends State<MerchantServerEscalationsButton> {
  int _pending = 0;
  int _returned = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await sl<SupervisorEscalationsApi>().mine();
      if (!mounted) return;
      setState(() {
        _pending = rows.where((r) => r.pending).length;
        _returned = rows.where((r) => r.status == 2).length;
      });
    } on Object catch (error) {
      debugPrint('Merchant escalations count unavailable: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final subtitle = _returned > 0
        ? '$_returned رجعتلك • $_pending مستنية قرار'
        : _pending > 0
            ? '$_pending تصعيد مستني قرار'
            : 'صعّد مشكلة تاجر ل${SupervisorScope.targetAr} وتابع قراره';
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const MerchantServerEscalationsScreen()),
          );
          if (mounted) await _load();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _returned > 0 ? AppColors.warningDark : AppColors.cardBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: AppColors.warningLight, borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.campaign_outlined, color: AppColors.warningDark, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('التصعيدات',
                        style: TextStyle(color: AppColors.ink, fontSize: 14, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                  ],
                ),
              ),
              if (_returned + _pending > 0)
                Container(
                  constraints: const BoxConstraints(minWidth: 24),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: _returned > 0 ? AppColors.danger : AppColors.infoDark,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text('${_returned > 0 ? _returned : _pending}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_left_rounded, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
