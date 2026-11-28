import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:barwah_app/core/theme/app_colors.dart';

/// Frame of the floating top bar, matching the bottom bar (rounded corners,
/// hairline border, soft shadow, side margins) while respecting the status bar.
/// Its total height is what the parent gives it (e.g. `kToolbarHeight +
/// topInset`); the floating surface takes what's left after the margins.
class FloatingBarFrame extends StatelessWidget {
  final Widget child;
  final double radius;

  static const double verticalGap = 4;

  static const double horizontalGap = 12;

  const FloatingBarFrame({super.key, required this.child, this.radius = 24});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final dark = AppColors.isDark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          horizontalGap,
          top + verticalGap,
          horizontalGap,
          verticalGap,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: AppColors.cardBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.40 : 0.08),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: child,
          ),
        ),
      ),
    );
  }
}
