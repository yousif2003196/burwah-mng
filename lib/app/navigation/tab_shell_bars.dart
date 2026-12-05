import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';

/// Hide-on-scroll behavior shared by every role's tab shell: the bottom bar
/// hides while scrolling down and returns on scroll up, and the top bar rolls
/// away and only docks again at the top of the page.
mixin TabShellBars<T extends StatefulWidget> on State<T> {
  bool barsVisible = true;

  /// Every role shell loads the supervisor's scope (manager, cities,
  /// permissions) once, then rebuilds so hidden buttons and the escalation
  /// target follow it (HANDOFF 3.3, 3.4, 5.2).
  @override
  void initState() {
    super.initState();
    SupervisorScope.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
  }


  // The top bar has its own state: it doesn't come back on scroll up, only at
  // the top of the page.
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
      // Rolling up the top bar adds its height to the content. If the
      // content is shorter than that, rolling cancels the scroll, the bar
      // comes back and the cycle repeats (header jitter and the bar
      // flickering during pull-to-refresh). So only hide when there is
      // room.
      final roomy = notification.metrics.maxScrollExtent >
          (topDocked
              ? MediaQuery.paddingOf(context).top + kToolbarHeight + 32
              : 4);
      var bars = barsVisible;
      var top = topDocked;
      if (direction == ScrollDirection.reverse && roomy) {
        bars = false;
      } else if (direction == ScrollDirection.forward) {
        bars = true;
      }
      if (atTop && notification is ScrollEndNotification) {
        top = true;
      } else if (roomy &&
          notification is ScrollUpdateNotification &&
          (notification.scrollDelta ?? 0) > 0 &&
          notification.metrics.pixels > 24) {
        top = false;
      }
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
