import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Scroll-driven motion with no rebuilds:
/// • An item entering from the bottom of the screen fades in and rises
/// slightly.
/// • An item leaving at the top fades and shrinks slightly over a long distance
/// so there's no hard edge. Both edges are fixed at the start and end of the
/// viewport, whether or not the top and bottom bars are shown.
/// • The state comes from the item's actual position in the viewport during
/// paint, so it tracks the finger exactly and works the same when scrolling up.
/// Performance:
/// • No setState and no AnimationController; everything happens in the paint
/// phase.
/// • Only items near the two edges are repainted (a simple estimate).
/// • Layers (opacity/transform) are only created for an item actually at an
/// edge.
/// • Nothing moves before the first real scroll, so opening a screen isn't
/// affected.
/// • Disabled automatically when animations are turned off in the device
/// settings, outside a vertical list, or in reversed lists.
class ScrollFx extends SingleChildRenderObjectWidget {
  const ScrollFx({super.key, super.child, this.enabled = true});

  final bool enabled;

  /// The nearest vertical list that can actually scroll (skips nested
  /// `NeverScrollableScrollPhysics` lists inside a scrollable page).
  static ScrollableState? _find(BuildContext context) {
    var s = Scrollable.maybeOf(context, axis: Axis.vertical);
    while (s != null && s.widget.physics is NeverScrollableScrollPhysics) {
      s = Scrollable.maybeOf(s.context, axis: Axis.vertical);
    }
    return s;
  }

  /// Off for the whole app: moving and shrinking cards at the screen edges
  /// while the list scrolls looked like the screens were shaking. Set to true
  /// to bring the effect back.
  static bool globallyEnabled = false;

  bool _on(BuildContext context) =>
      globallyEnabled && enabled && !MediaQuery.disableAnimationsOf(context);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderScrollFx(
        scrollable: _find(context),
        enabled: _on(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderScrollFx renderObject,
  ) {
    renderObject
      ..enabled = _on(context)
      ..scrollable = _find(context);
  }
}

/// Wraps every list item in [ScrollFx] (for manual use).
List<Widget> scrollFxAll(Iterable<Widget> children) =>
    [for (final c in children) ScrollFx(child: c)];

class _RenderScrollFx extends RenderProxyBox {
  _RenderScrollFx({
    ScrollableState? scrollable,
    required bool enabled,
  })  : _enabled = enabled {
    _scrollable = scrollable;
    _position = _safePosition(scrollable);
  }

  // Per ScrollPosition: the starting offset, and whether real scrolling has
  // started.
  static final Expando<double> _origin = Expando<double>('scrollFxOrigin');
  static final Expando<bool> _moved = Expando<bool>('scrollFxMoved');

  static const double _armDistance = 1;
  static const double _margin = 64;
  // Height of the entry zone at the bottom edge and the exit zone at the top
  // edge.
  static const double _zone = 150;
  static const double _exitZone = 150;

  ScrollableState? _scrollable;
  ScrollPosition? _position;
  bool _enabled;

  double? _lastY;
  double _lastPixels = 0;
  double _viewport = 0;
  bool _fxActive = true;
  Matrix4? _matrix;
  // Whether this item has already been shown on screen (so it's never faded
  // while visible).
  bool? _entered;

  static ScrollPosition? _safePosition(ScrollableState? s) {
    if (s == null) return null;
    try {
      return s.position;
    } catch (_) {
      return null;
    }
  }

  set enabled(bool value) {
    if (_enabled == value) return;
    _enabled = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  set scrollable(ScrollableState? value) {
    final next = _safePosition(value);
    if (identical(next, _position)) {
      _scrollable = value;
      return;
    }
    if (attached) _position?.removeListener(_onScroll);
    _scrollable = value;
    _position = next;
    _lastY = null;
    if (attached) {
      _position?.addListener(_onScroll);
    }
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  bool get _vertical {
    final pos = _position;
    return pos != null && pos.axisDirection == AxisDirection.down;
  }

  bool get _armed {
    final pos = _position;
    if (!_enabled || pos == null || !pos.hasPixels || !_vertical) return false;
    if (_moved[pos] == true) return true;
    final origin = _origin[pos] ??= pos.pixels;
    if ((pos.pixels - origin).abs() >= _armDistance) {
      _moved[pos] = true;
      return true;
    }
    return false;
  }

  // No separate layer per card: the effect is only translate and scale on the
  // canvas (no opacity), so dragging creates no saveLayer or extra layers.
  @override
  bool get alwaysNeedsCompositing => false;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _position?.addListener(_onScroll);
  }

  @override
  void detach() {
    _position?.removeListener(_onScroll);
    super.detach();
  }

  // While scrolling, estimate the item's new position from the last measured
  // one, and repaint only when it is near an edge (or has an effect that must
  // be cleared).
  void _onScroll() {
    if (!attached || !hasSize) return;
    final pos = _position;
    if (pos == null || !pos.hasPixels) return;
    if (!_armed) return;
    final lastY = _lastY;
    if (lastY == null) {
      markNeedsPaint();
      return;
    }
    if (_fxActive) {
      markNeedsPaint();
      return;
    }
    final y = lastY - (pos.pixels - _lastPixels);
    // The edges are fixed at the start and end of the viewport (the bars don't
    // affect them).
    final nearEnter =
        y > _viewport - _zone - _margin && y < _viewport + _margin;
    final nearExit = y < _exitZone + _margin && y > -size.height - _margin;
    if (nearEnter || nearExit) markNeedsPaint();
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final m = _matrix;
    final c = child;
    if (m == null || c == null) {
      return super.hitTestChildren(result, position: position);
    }
    return result.addWithPaintTransform(
      transform: m,
      position: position,
      hitTest: (BoxHitTestResult r, Offset p) => c.hitTest(r, position: p),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final m = _matrix;
    if (m != null) transform.multiply(m);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final c = child;
    if (c == null) return;
    _matrix = null;

    final pos = _position;
    final box = _scrollable?.context.findRenderObject();
    if (!_enabled ||
        pos == null ||
        !pos.hasPixels ||
        !_vertical ||
        box is! RenderBox ||
        !box.attached ||
        !box.hasSize ||
        !hasSize) {
      _fxActive = false;
      context.paintChild(c, offset);
      return;
    }

    final h = size.height;
    final w = size.width;
    final vp = box.size.height;
    final y = localToGlobal(Offset.zero, ancestor: box).dy;
    _lastY = y;
    _lastPixels = pos.pixels;
    _viewport = vp;

    // First measurement: an item already on screen counts as shown and is never
    // faded; an item coming from below the edge replays its entry every time it
    // leaves.
    if (y > vp) {
      _entered = false;
    } else {
      _entered ??= true;
    }

    if (!_armed) {
      _fxActive = false;
      context.paintChild(c, offset);
      return;
    }

    // Entry: a soft fade with a slight rise over _zone above the bottom edge.
    var enter = 1.0;
    if (_entered != true) {
      final t = ((vp - y) / _zone).clamp(0.0, 1.0);
      if (t >= 1) _entered = true;
      enter = t;
    }

    // Exit: measured from the item's center over a long distance from the top
    // edge, so the item doesn't cut off abruptly when crossing it.
    final cy = y + h / 2;
    // Nothing is faded at the top of the list: the effect scales with the
    // distance scrolled, so the first item never looks dim in its natural
    // place.
    final travelled =
        ((pos.pixels - pos.minScrollExtent) / 90).clamp(0.0, 1.0);
    final out = ((_exitZone - cy) / (_exitZone + h / 2 + 20)).clamp(0.0, 1.0) *
        travelled;

    final alpha = (1 - math.pow(1 - enter, 1.15).toDouble()) *
        (1 - math.pow(out, 1.15).toDouble());
    final dy = (1 - enter) * 12 + out * 8;
    final scale = 1 - 0.05 * (1 - enter) - 0.05 * out;

    final identity = alpha >= 0.999 && dy < 0.05 && scale > 0.9995;
    _fxActive = !identity;
    if (identity) {
      context.paintChild(c, offset);
      return;
    }
    // Opacity was removed (it was the most expensive part of painting); entry
    // and exit use translate and scale only.
    if (alpha <= 0.001 && enter <= 0.001) {
      // Still fully below the edge: paint normally with no effect.
      _fxActive = false;
      context.paintChild(c, offset);
      return;
    }

    // Pivot: the item's top for entry, its bottom for exit.
    final pivotY = out > (1 - enter) ? h : 0.0;
    final m = Matrix4.identity()
      ..translateByDouble(w / 2, pivotY + dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-w / 2, -pivotY, 0, 1);
    _matrix = m;

    context.pushTransform(
      needsCompositing,
      offset,
      m,
      (PaintingContext inner, Offset o) => inner.paintChild(c, o),
    );
  }
}

/// Wraps a list `itemBuilder` so each item gets [ScrollFx].
IndexedWidgetBuilder scrollFxItems(IndexedWidgetBuilder builder) =>
    (BuildContext context, int index) =>
        ScrollFx(child: builder(context, index));
