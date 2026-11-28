import 'package:flutter/material.dart';

import 'package:barwah_app/core/icons/app_glyph.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

/// The "ledger with gear and coin" icon for subscription requests, drawn in the
/// AppGlyph style. White because it sits on a colored background; it animates
/// briefly and then rests, following the MotionIcon performance rules.
class SubscriptionScrollIcon extends StatelessWidget {
  const SubscriptionScrollIcon({super.key, this.size = 26});

  final double size;

  @override
  Widget build(BuildContext context) {
    return MotionIcon.glyph(AppGlyph.subscription, size: size, color: Colors.white);
  }
}
