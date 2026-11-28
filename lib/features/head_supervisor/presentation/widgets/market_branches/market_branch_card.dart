import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/market_branch.dart';

class MarketBranchCard extends StatelessWidget {
  const MarketBranchCard({super.key, 
    required this.branch,
    required this.onEdit,
    required this.onDelete,
  });

  final MarketBranch branch;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final (label, color) = branch.deletionPending
        ? ('طلب حذف عند الأدمن', AppColors.dangerDark)
        : branch.isActive
            ? ('ظاهر للعملاء', AppColors.infoDark)
            : ('موقوف عن العملاء', AppColors.textSecondary);
    final place = [branch.address, branch.city, branch.governorate]
        .where((part) => part.trim().isNotEmpty)
        .join(' - ');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(branch.name,
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.ink)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(label,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color)),
          ),
        ]),
        const SizedBox(height: 8),
        _Line(icon: Icons.location_on_outlined, text: place),
        _Line(icon: Icons.phone_outlined, text: branch.phone),
        _Line(icon: Icons.person_outline, text: 'المسئول العام: ${branch.managerName}'),
        _Line(icon: Icons.mail_outline, text: branch.email),
        _Line(
          icon: Icons.inventory_2_outlined,
          text: '${branch.sectionsCount} قسم · ${branch.productsCount} منتج',
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: onEdit,
              icon: const MotionIcon(Icons.edit_outlined, size: 16),
              label: const Text('تعديل', style: TextStyle(fontSize: 12)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: onDelete,
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.dangerDark),
              icon: const MotionIcon(Icons.delete_outline, size: 16),
              label: const Text('حذف', style: TextStyle(fontSize: 12)),
            ),
          ),
        ]),
      ]),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    if (text.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        MotionIcon(icon, size: 15, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ),
      ]),
    );
  }
}
