import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:barwah_app/core/icons/app_glyph.dart';
import 'package:barwah_app/core/icons/app_glyph_map.dart';
import 'package:barwah_app/core/widgets/money_bag_icon.dart';
import 'package:barwah_app/core/widgets/motion.dart' show TabPageActive;
import 'package:barwah_app/core/widgets/icon_motion_table.dart';

/// An icon with a motion that matches its meaning (a bell rings, a download
/// arrow drops, a wallet tilts...).
/// Performance rules:
/// • A short motion (0.8 s) followed by 2–4 s of rest before repeating, so no
/// Ticker runs while resting.
/// • Starts only when the tab is actually visible (TabPageActive).
/// • Transform only: no Opacity or blur, and no layout changes.
/// • At most [_maxRunning] icons animate at once; the rest are shown static.
/// • Disabled when the user turns off animations in the device settings.
/// • After the motion ends the icon goes back to a plain `Icon` with no
/// wrapper.
enum IconMotion {
  none,
  pop,
  tick,
  tilt,
  flip,
  rise,
  shake,
  strike,
  nudgeUp,
  nudgeDown,
  nudgeRight,
  spin,
  spinBack,
  turn,
  ring,
  wiggle,
  flash,
  pulse,
  blink,
  orbit,
}

class MotionIcon extends StatefulWidget {
  const MotionIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
    this.textDirection,
    this.motion,
    this.active = true,
    this.loop = true,
  }) : glyphOverride = null;

  /// An icon drawn directly (no Material icon), e.g. the money bag.
  const MotionIcon.glyph(
    AppGlyph glyph, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
    this.active = true,
    this.loop = true,
  })  : icon = null,
        glyphOverride = glyph,
        textDirection = null,
        motion = null;

  final IconData? icon;
  final AppGlyph? glyphOverride;
  final double? size;
  final Color? color;
  final String? semanticLabel;
  final TextDirection? textDirection;

  /// Forces the motion type; by default it is inferred from the icon.
  final IconMotion? motion;

  /// The motion only runs while this is true (e.g. the selected icon in the
  /// bottom bar).
  final bool active;

  /// Repeat the motion with calm pauses (default), or play it once when false.
  final bool loop;

  static const int _maxRunning = 6;

  /// Last time a scroll happened anywhere in the app: icons postpone their
  /// motion while the user is dragging so the drag gets all the frame time.
  static DateTime _lastScroll = DateTime.fromMillisecondsSinceEpoch(0);

  static bool get _scrolling => isScrolling;

  /// Whether a list anywhere in the app scrolled in the last moment. Entrance
  /// animations skip themselves then, so items built while scrolling appear
  /// in place instead of sliding or counting again.
  static bool get isScrolling =>
      DateTime.now().difference(_lastScroll) < const Duration(milliseconds: 450);

  /// Called at the top of the app for every ScrollNotification (does not stop
  /// the notification).
  static bool onScrollNotification(ScrollNotification notification) {
    if (notification is ScrollUpdateNotification || notification is ScrollStartNotification) {
      _lastScroll = DateTime.now();
    }
    return false;
  }
  static int _running = 0;
  static final math.Random _random = math.Random();

  @override
  State<MotionIcon> createState() => _MotionIconState();
}

class _MotionIconState extends State<MotionIcon>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Timer? _timer;
  bool _scheduled = false;
  bool _counted = false;
  bool _tabOn = true;
  bool _tickerOn = true;
  bool _reduceMotion = false;

  AppGlyph? get _glyph => widget.glyphOverride ?? glyphFor(widget.icon);

  IconMotion get _motion => widget.motion ??
      (widget.icon == null ? IconMotion.none : motionFor(widget.icon!));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tabOn = TabPageActive.of(context);
    _tickerOn = TickerMode.valuesOf(context).enabled;
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _ensureScheduled();
  }

  @override
  void didUpdateWidget(MotionIcon old) {
    super.didUpdateWidget(old);
    if (!widget.active) {
      _timer?.cancel();
      _scheduled = false;
    }
    _ensureScheduled();
  }

  void _ensureScheduled() {
    if (_scheduled || !widget.active) return;
    if ((_glyph == null && _motion == IconMotion.none) || _reduceMotion) return;
    _scheduled = true;
    // The first motion starts after a short random delay so the icons don't all
    // move together.
    _timer = Timer(
      Duration(milliseconds: 150 + MotionIcon._random.nextInt(700)),
      _tick,
    );
  }

  void _tick() {
    if (!mounted || !widget.active || _reduceMotion) {
      _scheduled = false;
      return;
    }
    if (!_tabOn || !_tickerOn || MotionIcon._scrolling || MotionIcon._running >= MotionIcon._maxRunning) {
      _next(const Duration(milliseconds: 700));
      return;
    }
    final controller = _controller ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..addStatusListener(_onStatus);
    if (!_counted) {
      _counted = true;
      MotionIcon._running++;
    }
    controller.duration = Duration(milliseconds: _glyph != null ? 1100 : 800);
    controller.forward(from: 0);
    setState(() {});
  }

  void _next(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, _tick);
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _release();
    if (!mounted) return;
    setState(() {});
    if (widget.loop) {
      _next(Duration(milliseconds: 2200 + MotionIcon._random.nextInt(2200)));
    } else {
      _scheduled = false;
    }
  }

  void _release() {
    if (_counted) {
      _counted = false;
      MotionIcon._running--;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _release();
    _controller?.dispose();
    super.dispose();
  }

  Widget _icon() => Icon(
        widget.icon,
        size: widget.size,
        color: widget.color,
        semanticLabel: widget.semanticLabel,
        textDirection: widget.textDirection,
      );

  @override
  Widget build(BuildContext context) {
    if (MoneyBagIcon.matches(widget.icon)) {
      return MoneyBagIcon(
        size: widget.size ?? 24,
        onDarkSurface: (widget.color?.computeLuminance() ?? 0) > 0.8,
      );
    }
    final glyph = _glyph;
    if (glyph != null) {
      final running = _controller;
      final view = AppGlyphView(
        glyph: glyph,
        size: widget.size ?? IconTheme.of(context).size ?? 24,
        color: widget.color,
        progress: running != null && running.isAnimating ? running : null,
      );
      final label = widget.semanticLabel;
      return label == null ? view : Semantics(label: label, image: true, child: view);
    }
    final controller = _controller;
    if (controller == null || !controller.isAnimating) return _icon();
    final motion = _motion;
    return AnimatedBuilder(
      animation: controller,
      child: _icon(),
      builder: (context, child) =>
          _applyMotion(motion, controller.value, child!),
    );
  }
}

double _osc(double t, double cycles, double decay) =>
    math.sin(2 * math.pi * cycles * t) * math.exp(-decay * t);

Widget _applyMotion(IconMotion motion, double t, Widget child) {
  final back = Curves.easeOutBack.transform(t);
  final cubic = Curves.easeOutCubic.transform(t);
  switch (motion) {
    case IconMotion.none:
      return child;
    case IconMotion.pop:
      return Transform.scale(scale: 0.55 + 0.45 * back, child: child);
    case IconMotion.tick:
      final s = Curves.elasticOut.transform(t);
      return Transform.rotate(
        angle: -0.3 * (1 - cubic),
        child: Transform.scale(scale: 0.25 + 0.75 * s, child: child),
      );
    case IconMotion.tilt:
      return Transform.rotate(
        angle: 0.5 * _osc(t, 1.5, 3.2),
        child: Transform.scale(scale: 0.8 + 0.2 * back, child: child),
      );
    case IconMotion.flip:
      return Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.002)
          ..rotateY(2 * math.pi * Curves.easeInOutCubic.transform(t)),
        child: child,
      );
    case IconMotion.rise:
      return Transform(
        alignment: Alignment.bottomCenter,
        transform: Matrix4.diagonal3Values(1, 0.3 + 0.7 * back, 1),
        child: child,
      );
    case IconMotion.shake:
      return Transform.translate(
        offset: Offset(4 * _osc(t, 3, 3), 0),
        child: child,
      );
    case IconMotion.strike:
      return Transform.rotate(
        angle: -0.9 * (1 - Curves.bounceOut.transform(t)),
        alignment: Alignment.bottomCenter,
        child: child,
      );
    case IconMotion.nudgeUp:
      return Transform.translate(offset: Offset(0, 9 * (1 - back)), child: child);
    case IconMotion.nudgeDown:
      return Transform.translate(offset: Offset(0, -9 * (1 - back)), child: child);
    case IconMotion.nudgeRight:
      return Transform.translate(offset: Offset(-9 * (1 - back), 0), child: child);
    case IconMotion.spin:
      return Transform.rotate(angle: 2 * math.pi * cubic, child: child);
    case IconMotion.spinBack:
      return Transform.rotate(angle: -2 * math.pi * cubic, child: child);
    case IconMotion.turn:
      return Transform.rotate(
        angle: math.pi * Curves.easeInOutCubic.transform(t),
        child: child,
      );
    case IconMotion.ring:
      return Transform.rotate(
        angle: 0.5 * _osc(t, 3, 3),
        alignment: Alignment.topCenter,
        child: child,
      );
    case IconMotion.wiggle:
      return Transform.rotate(angle: 0.35 * _osc(t, 2.5, 3), child: child);
    case IconMotion.flash:
      return Transform.scale(
        scale: 0.6 + 0.4 * Curves.elasticOut.transform(t),
        child: child,
      );
    case IconMotion.pulse:
      return Transform.scale(
        scale: 1 + 0.2 * math.sin(2 * math.pi * 2 * t) * (1 - t),
        child: child,
      );
    case IconMotion.blink:
      final k = t < 0.5 ? math.sin(math.pi * (t * 2)) : 0.0;
      return Transform(
        alignment: Alignment.center,
        transform: Matrix4.diagonal3Values(1, 1 - 0.85 * k, 1),
        child: child,
      );
    case IconMotion.orbit:
      final r = 3.5 * (1 - t);
      return Transform.translate(
        offset: Offset(r * math.cos(2 * math.pi * t) - r, r * math.sin(2 * math.pi * t)),
        child: child,
      );
  }
}
