import 'package:flutter/material.dart';

/// A gym photo behind the top of a dashboard. The photo drifts in slowly once, then rests; it stays
/// still when the phone asks for less motion. Text on it is white.
class PhotoBanner extends StatefulWidget {
  final String photo;
  final Alignment alignment;
  final double minHeight;
  final EdgeInsetsGeometry padding;
  final Widget child;

  const PhotoBanner({
    super.key,
    required this.photo,
    required this.child,
    this.alignment = Alignment.center,
    this.minHeight = 120,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  State<PhotoBanner> createState() => _PhotoBannerState();
}

class _PhotoBannerState extends State<PhotoBanner> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 6))..forward();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) _c.value = 1;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRect(
        child: ColoredBox(
          color: const Color(0xFF111111),
          child: Stack(children: [
            Positioned.fill(
              child: ScaleTransition(
                scale: Tween(begin: 1.12, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic)),
                child: Image.asset(
                  widget.photo,
                  fit: BoxFit.cover,
                  alignment: widget.alignment,
                  excludeFromSemantics: true,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
            // Dark enough on the left for white words, lighter on the right to show the gym.
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xF2111111), Color(0xB3111111), Color(0x66111111)],
                    stops: [0, 0.55, 1],
                  ),
                ),
              ),
            ),
            Container(
              constraints: BoxConstraints(minHeight: widget.minHeight),
              alignment: Alignment.centerLeft,
              padding: widget.padding,
              child: widget.child,
            ),
          ]),
        ),
      );
}
