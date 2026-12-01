import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Calls [onOpen] once per swipe when the user swipes towards the edge while on
/// the last tab. The direction follows the UI language:
/// • Arabic (RTL): the last tab is leftmost and the swipe goes right.
/// • English (LTR): the last tab is rightmost and the swipe goes left.
/// Uses raw pointer events and checks that the current tab is the last one.
class EdgeSwipeOpener extends StatefulWidget {
  final PageController controller;
  final Widget child;
  final VoidCallback onOpen;

  /// Distance in pixels required before opening.
  final double threshold;

  const EdgeSwipeOpener({
    super.key,
    required this.controller,
    required this.child,
    required this.onOpen,
    this.threshold = 56,
  });

  @override
  State<EdgeSwipeOpener> createState() => _EdgeSwipeOpenerState();
}

class _EdgeSwipeOpenerState extends State<EdgeSwipeOpener> {
  double _dx = 0;
  double _dy = 0;
  bool _fired = false;
  bool _innerScrolled = false;
  bool _startedOnLeftmost = false;

  void _reset() {
    _dx = 0;
    _dy = 0;
    _fired = false;
    _innerScrolled = false;
    _startedOnLeftmost = false;
  }

  void _fire() {
    if (_fired) return;
    _fired = true;
    if (kDebugMode) debugPrint('[EdgeSwipe] fired');
    HapticFeedback.selectionClick();
    widget.onOpen();
  }

  bool get _onLeftmostPage {
    final positions = widget.controller.positions;
    if (positions.isEmpty) return false;
    final pos = positions.first;
    if (!pos.haveDimensions) return false;
    final edge = pos.viewportDimension * 0.05;
    return pos.maxScrollExtent - pos.pixels < edge;
  }

  bool _onScroll(ScrollNotification n) {
    // Inner horizontal scrolling (a list inside the page) blocks opening.
    if (n.metrics.axis == Axis.horizontal &&
        n.depth != 0 &&
        n is ScrollUpdateNotification) {
      _innerScrolled = true;
    }
    return false;
  }

  void _onPointerMove(PointerMoveEvent e) {
    // Decide only at the start of the touch, because the page itself moves
    // while dragging.
    if (_fired || _innerScrolled || !_startedOnLeftmost) return;
    _dx += e.delta.dx;
    _dy += e.delta.dy.abs();
    // Arabic: swipe right. English: swipe left (the physical direction on
    // screen).
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final toward = rtl ? _dx : -_dx;
    if (toward >= widget.threshold && toward > _dy * 1.5) _fire();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) {
        _reset();
        _startedOnLeftmost = _onLeftmostPage;
        if (kDebugMode) {
          debugPrint('[EdgeSwipe] down leftmost=$_startedOnLeftmost '
              'positions=${widget.controller.positions.length}');
        }
      },
      onPointerMove: _onPointerMove,
      onPointerUp: (_) => _reset(),
      onPointerCancel: (_) => _reset(),
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: widget.child,
      ),
    );
  }
}
