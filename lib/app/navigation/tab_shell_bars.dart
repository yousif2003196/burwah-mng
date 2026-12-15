import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';

/// Hide-on-scroll behavior shared by every role's tab shell: the bottom bar
/// hides while scrolling down and returns on scroll up (or on a tap). The top
/// bar always stays in place.
mixin TabShellBars<T extends StatefulWidget> on State<T> {
  bool barsVisible = true;

  // Where the current finger went down, to tell a tap from a drag.
  Offset? _downAt;

  /// Every role shell loads the supervisor's scope (manager, cities,
  /// permissions) once, then rebuilds so hidden buttons and the escalation
  /// target follow it (HANDOFF 3.3, 3.4, 5.2).
  @override
  void initState() {
    super.initState();
    SupervisorScope.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onBarsPointer);
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onBarsPointer);
    super.dispose();
  }

  /// A tap anywhere brings the hidden bottom bar back. Without this, a page
  /// that turned into an error message (no list to scroll) left the bar
  /// hidden until the app was restarted.
  void _onBarsPointer(PointerEvent event) {
    if (event is PointerDownEvent) {
      _downAt = event.position;
    } else if (event is PointerUpEvent) {
      final down = _downAt;
      _downAt = null;
      if (barsVisible || down == null || !mounted) return;
      if ((event.position - down).distance > kTouchSlop) return;
      setState(() => barsVisible = true);
    } else if (event is PointerCancelEvent) {
      _downAt = null;
    }
  }

  // The top bar always stays docked. Rolling it away while scrolling changed
  // the page height in the middle of the drag: the content jumped by the bar's
  // height, which read as a new scroll, so the bar rolled and docked again and
  // again (the shaking on every screen). And when a page turned into an error
  // message while the bar was rolled, nothing could scroll to bring it back,
  // so the bar was gone until the app was restarted. Kept as a field so the
  // shells that set it still compile.
  bool topDocked = true;

  /// Pass as the `onNotification` of the shell's `NotificationListener`.
  bool handleBarsNotification(Notification event) {
    // If the content can no longer scroll (e.g. after both bars hide and
    // the screen grows), no scroll will bring the bars back, so restore
    // them here.
    if (event is ScrollMetricsNotification) {
      if (event.metrics.axis == Axis.vertical &&
          event.metrics.maxScrollExtent <= 4 &&
          (!topDocked || !barsVisible)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          setState(() {
            topDocked = true;
            barsVisible = true;
          });
        });
      }
      return false;
    }
    if (event is! ScrollNotification) return false;
    final notification = event;
    if (notification.metrics.axis == Axis.vertical) {
      final direction = notification is UserScrollNotification
          ? notification.direction
          : null;
      final atTop = notification.metrics.pixels <= 4;
      // Only hide when there is real room to scroll, so a short page doesn't
      // flicker its bar.
      final roomy = notification.metrics.maxScrollExtent > 48;
      var bars = barsVisible;
      if (direction == ScrollDirection.reverse && roomy) {
        bars = false;
      } else if (direction == ScrollDirection.forward ||
          (atTop && notification is ScrollEndNotification)) {
        bars = true;
      }
      const top = true;
      if (bars != barsVisible || top != topDocked) {
        setState(() {
          barsVisible = bars;
          topDocked = top;
        });
      }
    }
    return false;
  }
}

/// Animates [controller] to [index]. When jumping to a distant tab, it jumps
/// to the direct neighbour first and then animates one step, so the tabs in
/// between are never built and there's no jank.
void animateToTab(PageController controller, int index) {
  if (controller.positions.length == 1) {
    final from = (controller.page ?? controller.initialPage.toDouble()).round();
    if ((index - from).abs() > 1) {
      controller.jumpToPage(index > from ? index - 1 : index + 1);
    }
  }
  controller.animateToPage(
    index,
    duration: const Duration(milliseconds: 320),
    curve: Curves.easeInOutCubic,
  );
}
