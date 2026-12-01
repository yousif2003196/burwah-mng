import 'package:flutter/material.dart';

/// App-wide scroll behavior with no stretch or glow at the list edge, so the
/// screen doesn't stretch when dragged past the end and no extra indicator is
/// drawn.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}
