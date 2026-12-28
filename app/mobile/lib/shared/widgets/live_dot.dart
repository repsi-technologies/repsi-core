import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// A small dot that breathes while something is live. It rests when [on] is false or the phone asks
/// for less motion.
class LiveDot extends StatefulWidget {
  final bool on;
  final double size;
  const LiveDot({super.key, this.on = true, this.size = 9});

  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  void _sync() {
    if (widget.on && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      if (!_c.isAnimating) _c.repeat(reverse: true);
    } else {
      _c
        ..stop()
        ..value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(LiveDot old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 1.0, end: 0.35).animate(_c),
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: widget.on ? AppColors.darkSuccess : AppColors.inkTextSecondary),
        ),
      );
}
