import 'package:flutter/material.dart';

/// One lane of a [TrackProgress]: how much of a goal is done, from 0 to 1.
class TrackLane {
  final double value;
  final Color color;
  final String label;

  TrackLane({required double value, required this.color, required this.label})
      : value = value.isFinite ? value.clamp(0.0, 1.0) : 0;

  /// A goal of zero means "no goal", which is an empty lane.
  factory TrackLane.of({required num done, required num goal, required Color color, required String label}) =>
      TrackLane(value: goal <= 0 ? 0 : done / goal, color: color, label: label);
}

/// Repsi's signature: progress as lanes of a running track seen from above, the first lane on the
/// outside. The lanes fill once from the bottom straight, then rest; with reduced motion they are
/// simply drawn. [child] sits on the grass in the middle.
class TrackProgress extends StatefulWidget {
  final List<TrackLane> lanes;
  final Widget? child;
  final double strokeWidth;
  final double gap;

  /// Width divided by height.
  final double aspectRatio;

  /// The unfilled part of each lane. Defaults to a faint white, for deep teal cards.
  final Color laneColor;

  const TrackProgress({
    super.key,
    required this.lanes,
    this.child,
    this.strokeWidth = 14,
    this.gap = 5,
    this.aspectRatio = 1.75,
    this.laneColor = const Color(0x24FFFFFF),
  });

  @override
  State<TrackProgress> createState() => TrackProgressState();
}

class TrackProgressState extends State<TrackProgress> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  late final _curve = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  List<double> _from = const [];
  bool _started = false;

  /// What is on screen right now, lane by lane.
  @visibleForTesting
  List<double> get drawn => [
        for (var i = 0; i < widget.lanes.length; i++)
          _start(i) + (widget.lanes[i].value - _start(i)) * _curve.value,
      ];

  double _start(int i) => i < _from.length ? _from[i] : 0;

  void _run() {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.value = 1;
    } else {
      _c.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _run();
  }

  @override
  void didUpdateWidget(TrackProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget;
    final same = old.lanes.length == widget.lanes.length &&
        [for (var i = 0; i < old.lanes.length; i++) old.lanes[i].value == widget.lanes[i].value].every((e) => e);
    if (same) return;
    _from = [
      for (var i = 0; i < old.lanes.length; i++) _start(i) + (old.lanes[i].value - _start(i)) * _curve.value,
    ];
    _run();
  }

  @override
  void dispose() {
    _curve.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inset = widget.lanes.length * (widget.strokeWidth + widget.gap);
    return Semantics(
      container: true,
      label: widget.lanes.map((l) => '${l.label} ${(l.value * 100).round()}%').join(', '),
      child: AspectRatio(
        aspectRatio: widget.aspectRatio,
        child: AnimatedBuilder(
          animation: _curve,
          builder: (_, child) => CustomPaint(
            painter: _TrackPainter(
              values: drawn,
              colors: [for (final l in widget.lanes) l.color],
              stroke: widget.strokeWidth,
              gap: widget.gap,
              laneColor: widget.laneColor,
            ),
            child: child,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: inset, horizontal: inset + 12),
            child: Center(child: widget.child),
          ),
        ),
      ),
    );
  }
}

class _TrackPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;
  final double stroke;
  final double gap;
  final Color laneColor;

  _TrackPainter({
    required this.values,
    required this.colors,
    required this.stroke,
    required this.gap,
    required this.laneColor,
  });

  /// Anticlockwise from the middle of the bottom straight, the way a track is run.
  Path _lane(Rect r) {
    final radius = Radius.circular(r.shortestSide / 2);
    final half = r.shortestSide / 2;
    return Path()
      ..moveTo(r.center.dx, r.bottom)
      ..lineTo(r.right - half, r.bottom)
      ..arcToPoint(Offset(r.right - half, r.top), radius: radius, clockwise: false)
      ..lineTo(r.left + half, r.top)
      ..arcToPoint(Offset(r.left + half, r.bottom), radius: radius, clockwise: false)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < values.length; i++) {
      final rect = (Offset.zero & size).deflate(stroke / 2 + i * (stroke + gap));
      if (rect.shortestSide <= 0) return;
      final path = _lane(rect);
      canvas.drawPath(path, paint..color = laneColor);
      if (values[i] <= 0) continue;
      final metric = path.computeMetrics().first;
      canvas.drawPath(metric.extractPath(0, metric.length * values[i]), paint..color = colors[i]);
    }
  }

  @override
  bool shouldRepaint(_TrackPainter old) =>
      old.values.toString() != values.toString() || old.laneColor != laneColor || old.stroke != stroke;
}
