import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:barwah_app/core/widgets/motion_icon.dart';

/// Finds an app icon (drawn by MotionIcon) by the Material icon it represents,
/// because drawn icons don't create an `Icon` widget.
Finder findMotionIcon(IconData icon) => find.byWidgetPredicate(
      (widget) => widget is MotionIcon && widget.icon == icon,
      description: 'MotionIcon($icon)',
    );
