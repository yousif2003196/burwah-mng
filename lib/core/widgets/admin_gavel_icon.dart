import 'package:flutter/material.dart';

import 'package:barwah_app/core/icons/app_glyph.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

/// The admin desk "gavel" icon, drawn in the AppGlyph style. White because it
/// sits on a colored background; it animates briefly and then rests, following
/// the MotionIcon performance rules.
class AdminGavelIcon extends StatelessWidget {
  const AdminGavelIcon({super.key, this.size = 26});

  final double size;

  @override
  Widget build(BuildContext context) {
    return MotionIcon.glyph(AppGlyph.gavel, size: size, color: Colors.white);
  }
}
