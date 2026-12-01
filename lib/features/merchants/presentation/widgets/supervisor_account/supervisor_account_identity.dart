import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/supervisor_account/supervisor_account_parts.dart';

class SupervisorAccountIdentity extends StatelessWidget {
  const SupervisorAccountIdentity({super.key, 
    required this.s,
    required this.me,
    required this.hostContext,
  });

  final String? Function(String) s;
  final Map<String, dynamic>? me;
  final BuildContext hostContext;

  /// صورة بمسار نسبي (/uploads/...) بتتكمّل بعنوان السيرفر.
  static String? _absolute(String? url) {
    if (url == null || url.startsWith('http')) return url;
    final base = '${RealtimeHub.instance.baseUrl}'.replaceAll(RegExp(r'/+$'), '');
    if (base.isEmpty || base == 'null') return url;
    return url.startsWith('/') ? '$base$url' : '$base/$url';
  }

  @override
  Widget build(BuildContext context) {
    final photo = _absolute(s('profileImageUrl'));
    final available = me?['isAvailable'] != false;
    final contact = [s('phone'), s('email')].whereType<String>().join(' • ');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: supervisorAccountCard,
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 64,
                decoration: BoxDecoration(color: AppColors.surfaceHighlight, borderRadius: BorderRadius.circular(14)),
                clipBehavior: Clip.antiAlias,
                child: photo == null
                    ? Icon(Icons.person, color: AppColors.ink, size: 34)
                    : Image.network(photo,
                        fit: BoxFit.cover,
                        errorBuilder: (hostContext, error, stack) => Icon(Icons.person, color: AppColors.ink, size: 34)),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s('fullName') ?? AuthSession.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AppColors.ink, fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text('مشرف التجار • ${s('code') == null ? '' : '#${s('code')}'}',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w600)),
                    if (contact.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(contact, style: TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(11)),
            child: Row(
              children: [
                Icon(Icons.circle, color: available ? AppColors.success : AppColors.textMuted, size: 10),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(available ? 'متاح للعمل' : 'غير متاح حالياً',
                      style: TextStyle(color: AppColors.textPrimary, fontSize: 11, fontWeight: FontWeight.w600)),
                ),
                Text(s('region') ?? 'المنطقة غير محددة',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
              ],
            ),
          ),
          if (s('code') != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
              decoration: BoxDecoration(
                color: AppColors.infoLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.qr_code_2_rounded, color: AppColors.infoDark, size: 22),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('كودك للتجار: ${s('code')}',
                            style: TextStyle(color: AppColors.infoDark, fontSize: 14, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text('ابعته للتاجر يكتبه وهو بيعمل حسابه، وطلبه هيوصلك إنت على طول.',
                            style: TextStyle(color: AppColors.infoDark, fontSize: 10.5, height: 1.4)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'نسخ الكود',
                    icon: Icon(Icons.copy_rounded, color: AppColors.infoDark, size: 20),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: s('code')!));
                      ScaffoldMessenger.of(hostContext)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(const SnackBar(content: Text('اتنسخ الكود'), behavior: SnackBarBehavior.floating));
                    },
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
