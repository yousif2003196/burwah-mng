import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';

/// Pull-to-refresh shaped like the app logo (same as the user app): the logo
/// appears while pulling and spins until the refresh completes. A drop-in
/// replacement for [RefreshIndicator].
class BrandRefreshIndicator extends StatefulWidget {
  const BrandRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
    this.top = 10,
  });

  final Future<void> Function() onRefresh;
  final Widget child;

  /// Distance from the top of the area to the logo.
  final double top;

  @override
  State<BrandRefreshIndicator> createState() => _BrandRefreshIndicatorState();
}

class _BrandRefreshIndicatorState extends State<BrandRefreshIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool _visible = false;
  bool _pulling = false;
  bool _refreshing = false;

  void _sync() {
    final show = _pulling || _refreshing;
    if (show == _visible) return;
    setState(() => _visible = show);
    if (show) {
      _spin.repeat();
    } else {
      _spin.stop();
    }
  }

  /// Pulling only starts when the finger starts at the top of the list; the
  /// logo waits until the finger has travelled this far.
  static const double _pullStart = 12;

  bool _armed = false;
  double _dragged = 0;

  /// The current gesture really pulled the list down from its top. A refresh
  /// runs only then: swiping up (from the bottom of the screen to the top)
  /// used to reload the page too.
  bool _pulledDown = false;

  void _pull(double distance) {
    if (!_armed) return;
    if (distance > _dragged) _dragged = distance;
    if (_dragged >= _pullStart) {
      _pulling = true;
      _pulledDown = true;
    }
  }

  void _endPull() {
    _armed = false;
    _dragged = 0;
    _pulling = false;
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    if (n is ScrollStartNotification) {
      _armed = n.metrics.extentBefore == 0 && n.dragDetails != null;
      _dragged = 0;
      if (!_refreshing) _pulledDown = false;
    } else if (n is ScrollEndNotification) {
      _endPull();
    } else if (n is OverscrollNotification) {
      if (n.dragDetails != null &&
          n.overscroll < 0 &&
          n.metrics.extentBefore == 0) {
        _pull(_dragged - n.overscroll);
      }
    } else if (n is ScrollUpdateNotification) {
      if (n.metrics.pixels > 0) {
        _endPull();
      } else if (n.metrics.pixels < 0 && n.dragDetails != null) {
        _pull(-n.metrics.pixels);
      }
    }
    _sync();
    return false;
  }

  /// If the refresh returns immediately, the logo still does at least one calm
  /// turn.
  static const _minSpin = Duration(milliseconds: 700);

  Future<void> _refresh() async {
    if (!_pulledDown || _refreshing) return;
    _pulledDown = false;
    _refreshing = true;
    _pulling = false;
    _sync();
    final started = DateTime.now();
    try {
      await widget.onRefresh();
    } finally {
      final left = _minSpin - DateTime.now().difference(started);
      if (left > Duration.zero) await Future<void>.delayed(left);
      _refreshing = false;
      if (mounted) _sync();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const size = 42.0;
    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: RefreshIndicator(
            onRefresh: _refresh,
            color: Colors.transparent,
            backgroundColor: Colors.transparent,
            elevation: 0,
            strokeWidth: 0.01,
            child: widget.child,
          ),
        ),
        PositionedDirectional(
          top: widget.top,
          start: 0,
          end: 0,
          child: IgnorePointer(
            child: Center(
              child: AnimatedScale(
                scale: _visible ? 1 : 0.4,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                child: AnimatedOpacity(
                  opacity: _visible ? 1 : 0,
                  duration: const Duration(milliseconds: 160),
                  child: Container(
                    width: size,
                    height: size,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.surface,
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x40000000),
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: RotationTransition(
                      turns: _spin,
                      child: Image.asset(
                        'assets/branding/logo.png',
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
