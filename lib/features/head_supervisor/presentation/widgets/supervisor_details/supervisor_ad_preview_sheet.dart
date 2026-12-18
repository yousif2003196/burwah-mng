import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_account.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/supervisor_details/supervisor_account_cards.dart';

/// Preview of an ad from the supervisor's log (the head reviews the decision
/// without editing).
class SupervisorAdPreviewSheet extends StatelessWidget {
  final HeadSupervisorAdPreview ad;
  const SupervisorAdPreviewSheet({super.key, required this.ad});

  String _statusAr(String status) => switch (status) {
        'Approved' => 'مقبول ومنشور',
        'Rejected' => 'مرفوض',
        'Suspended' => 'معلّق',
        'Pending' => 'قيد المراجعة',
        'Expired' => 'منتهي (في الأرشيف)',
        _ => status,
      };

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              if (ad.imageUrls.isNotEmpty)
                SizedBox(
                  height: 170,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    reverse: true,
                    itemCount: ad.imageUrls.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, index) => ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        ad.imageUrls[index],
                        width: 220,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 220,
                          color: AppColors.surfaceLight,
                          child: MotionIcon(Icons.broken_image_outlined, color: AppColors.textMuted),
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Text(ad.title, textAlign: TextAlign.right, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.ink)),
              const SizedBox(height: 6),
              Text('#AD-${ad.id} • ${_statusAr(ad.status)} • ${ad.price.toStringAsFixed(ad.price % 1 == 0 ? 0 : 2)} ج.م',
                  textAlign: TextAlign.right, style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              const SizedBox(height: 4),
              Text(headSupervisorText(context, arabic: 'البائع: ${ad.sellerName} • نُشر ${supervisorShortDateTime(ad.createdAt)}', english: 'Seller: ${ad.sellerName} • Posted ${supervisorShortDateTime(ad.createdAt)}'),
                  textAlign: TextAlign.right, style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              if (ad.description.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(ad.description, textAlign: TextAlign.right, style: TextStyle(fontSize: 12, height: 1.6, color: AppColors.textPrimary)),
              ],
              if (ad.reviewNote.isNotEmpty || ad.reviewedAt != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppColors.infoLight, borderRadius: BorderRadius.circular(12)),
                  child: Text(
                      headSupervisorText(context,
                          arabic: 'ملاحظة المراجعة: ${ad.reviewNote.isEmpty ? '—' : ad.reviewNote}\nآخر قرار: ${supervisorShortDateTime(ad.reviewedAt)}',
                          english: 'Review note: ${ad.reviewNote.isEmpty ? '—' : ad.reviewNote}\nLast decision: ${supervisorShortDateTime(ad.reviewedAt)}'),
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 11, height: 1.5, color: AppColors.infoDark)),
                ),
              ],
            ],
          ),
        ),
      );
}
