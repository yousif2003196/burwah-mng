import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_store_name_requests_screen.dart';

/// زرار «طلبات تغيير اسم المتاجر» في رئيسية مشرف التجار، بعدد الطلبات اللي مستنية قراره.
class MerchantStoreNameRequestsButton extends StatefulWidget {
  const MerchantStoreNameRequestsButton({super.key});

  @override
  State<MerchantStoreNameRequestsButton> createState() => _MerchantStoreNameRequestsButtonState();
}

class _MerchantStoreNameRequestsButtonState extends State<MerchantStoreNameRequestsButton> {
  int _pending = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await sl<ApiConsumer>(instanceName: 'berwah').get<Object>(ApiEndpoints.merchantStoreNamePendingCount);
      final body = r.data;
      final data = body is Map ? body['data'] : null;
      final count = data is Map && data['count'] is num ? (data['count'] as num).toInt() : 0;
      if (mounted) setState(() => _pending = count);
    } on Object catch (error) {
      debugPrint('Merchant store-name requests count unavailable: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final subtitle = _pending > 0
        ? '$_pending طلب تغيير اسم متجر مستني قرارك'
        : 'التاجر ميقدرش يغيّر اسم متجره غير بموافقتك';
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const MerchantStoreNameRequestsScreen()),
          );
          if (mounted) await _load();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _pending > 0 ? AppColors.infoDark : AppColors.cardBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: AppColors.infoLight, borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.drive_file_rename_outline_rounded, color: AppColors.infoDark, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('طلبات تغيير اسم المتاجر',
                        style: TextStyle(color: AppColors.ink, fontSize: 14, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                  ],
                ),
              ),
              if (_pending > 0)
                Container(
                  constraints: const BoxConstraints(minWidth: 24),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(99)),
                  child: Text('$_pending',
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
