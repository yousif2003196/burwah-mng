import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/provider_applications/provider_applications_application_details_screen.dart';
import 'package:barwah_app/features/supervisor_wallet/presentation/withdraw_requests_screen.dart';
import 'package:barwah_app/features/wasalny_rides/data/wasalny_rides_api.dart';

/// حساب مشرف وصلني: بياناته، مديره، منطقة شغله، وتسجيل الخروج.
class WasalnyRidesProfileScreen extends StatefulWidget {
  const WasalnyRidesProfileScreen({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  State<WasalnyRidesProfileScreen> createState() => _WasalnyRidesProfileScreenState();
}

class _WasalnyRidesProfileScreenState extends State<WasalnyRidesProfileScreen> {
  WasalnyRidesProfile? _profile;
  String? _error;

  /// السحب للتحديث بيعيد تحميل المحفظة كمان.
  int _walletLoads = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await WasalnyRidesApi.profile();
      if (mounted) {
        setState(() {
          _profile = p;
          _error = null;
        });
      }
    } on Object catch (error) {
      if (mounted) setState(() => _error = providerApplicationsServerMessage(error, 'تعذر تحميل الحساب'));
    }
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text('متأكد إنك عايز تخرج من الحساب؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('رجوع')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('خروج')),
        ],
      ),
    );
    if (ok == true && mounted) widget.onLogout();
  }

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    Widget row(IconData icon, String label, String? value) => value == null
        ? const SizedBox.shrink()
        : ListTile(
            dense: true,
            leading: Icon(icon, color: AppColors.textSecondary),
            title: Text(label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            subtitle: Text(value, style: TextStyle(fontSize: 14, color: AppColors.textPrimary)),
          );
    return BrandRefreshIndicator(
      onRefresh: () {
        setState(() => _walletLoads++);
        return _load();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 120),
        children: [
          Center(child: ProviderApplicationsAvatar(url: p?.image, name: p?.name ?? '', size: 76)),
          const SizedBox(height: 10),
          Center(
            child: Text(p?.name ?? (_error ?? '...'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          ),
          const SizedBox(height: 4),
          Center(child: Text('مشرف وصلني', style: TextStyle(color: AppColors.textSecondary))),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(children: [
              row(Icons.email_outlined, 'الإيميل', p?.email),
              row(Icons.phone_outlined, 'الموبايل', p?.phone),
              row(Icons.supervisor_account_outlined, 'المدير',
                  p?.managerName == null ? null : '${p!.managerName}${p.managerKindAr != null ? ' (${p.managerKindAr})' : ''}'),
              row(Icons.map_outlined, 'منطقة الشغل', p?.areasText),
              row(Icons.event_outlined, 'تاريخ الإنشاء', p?.createdAt == null ? null : providerApplicationsStamp(p!.createdAt)),
            ]),
          ),
          // نسبته من مشاوير وصلني والمطار، والسحب منها (مش للأدمن اللي بيتفرج على القسم).
          if (AuthSession.backendRole == 'SupervisorForWasalny' && context.can(Permission.withdraw)) ...[
            const SizedBox(height: 14),
            SupervisorWalletCard(key: ValueKey(_walletLoads)),
          ],
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: _logout,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.dangerDark,
              side: BorderSide(color: AppColors.dangerDark),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.logout),
            label: const Text('تسجيل الخروج', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
