import 'package:flutter/material.dart';

import 'package:barwah_app/core/icons/app_glyph.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

/// The "money bag" icon that replaces the bank icon in the finance supervisor
/// account.
/// Drawn in the AppGlyph style: a coin pops out of the bag and the bag squashes
/// and bounces. White on dark or colored backgrounds, otherwise brand blue.
class MoneyBagIcon extends StatelessWidget {
  const MoneyBagIcon({super.key, this.size = 24, this.onDarkSurface = false});

  final double size;

  /// True when the background is dark or colored even in light mode (e.g. the
  /// liquidity card), so the icon is drawn white.
  final bool onDarkSurface;

  /// The bank icons it replaces.
  static bool matches(IconData? icon) =>
      icon != null &&
      (icon.codePoint == Icons.account_balance.codePoint ||
          icon.codePoint == Icons.account_balance_outlined.codePoint);

  @override
  Widget build(BuildContext context) {
    return MotionIcon.glyph(
      AppGlyph.moneyBag,
      size: size,
      color: onDarkSurface ? Colors.white : null,
    );
  }
}
