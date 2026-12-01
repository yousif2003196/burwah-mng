import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

AppBar puseToolBar(BuildContext context, Bi title) => AppBar(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.ink,
      elevation: 0.5,
      title: Text(
        title.of(context),
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
      ),
    );

Widget puseBigButton(BuildContext context, IconData icon, Bi label, VoidCallback onTap) {
  return SizedBox(
    height: 50,
    child: FilledButton.icon(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primaryDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      icon: MotionIcon(icon, color: AppColors.success),
      label: Text(label.of(context),
          style: const TextStyle(fontWeight: FontWeight.bold)),
    ),
  );
}

void puseDemoToast(BuildContext context, String ar, String en) =>
    AppSnackBar.showSuccess(context, adminText(context, ar: ar, en: en));
