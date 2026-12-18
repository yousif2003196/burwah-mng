import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';

/// Opening a screen from a notification: the item the notification is about
/// ([focusId]) comes first in the list and is outlined, and its details open
/// once by themselves, as if the supervisor had tapped it.

/// [rows] with the one whose id is [focusId] moved to the top.
List<T> focusFirst<T>(List<T> rows, int? focusId, int? Function(T row) idOf) {
  if (focusId == null || focusId <= 0) return rows;
  final i = rows.indexWhere((r) => idOf(r) == focusId);
  if (i <= 0) return rows;
  return [rows[i], ...rows.take(i), ...rows.skip(i + 1)];
}

/// Opens the notification's item once, after the list it is in has loaded.
class NoticeFocus {
  NoticeFocus(this.focusId);

  final int? focusId;
  bool _done = false;

  bool get active => focusId != null && focusId! > 0;

  bool isFocused(int? id) => active && id == focusId;

  /// Calls [open] with the row whose id is [focusId], the first time it is
  /// found. Runs after the frame, so it can push a screen or show a sheet.
  void openOnce<T>(BuildContext context, Iterable<T> rows, int? Function(T row) idOf, void Function(T row) open) {
    if (_done || !active) return;
    for (final r in rows) {
      if (idOf(r) == focusId) {
        _done = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) open(r);
        });
        return;
      }
    }
  }
}

/// Outlines the notification's item in its list.
class NoticeFocusOutline extends StatelessWidget {
  const NoticeFocusOutline({super.key, required this.focused, required this.child, this.radius = 14});

  final bool focused;
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (!focused) return child;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.primaryDark, width: 1.8),
      ),
      child: child,
    );
  }
}
