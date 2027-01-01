import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import 'fade_in_photo.dart';

/// A gym photo behind the top of a dashboard, with a black tint. The photo
/// drifts in slowly once, then rests; it stays still when the phone asks for less motion. Text on
/// it is white.
class PhotoBanner extends StatefulWidget {
  final String photo;
  final Alignment alignment;
  final Alignment wideAlignment;
  final double minHeight;
  final EdgeInsetsGeometry padding;
  final Widget child;

  const PhotoBanner({
    super.key,
    required this.photo,
    required this.child,
    this.alignment = Alignment.center,
    this.wideAlignment = const Alignment(0, -0.45),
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
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        child: ColoredBox(
          color: AppColors.ink,
          child: Stack(children: [
            // On a wide screen the photo keeps its shape on the right instead of being cut to a thin strip.
            Positioned.fill(
              child: LayoutBuilder(builder: (context, box) {
                final wide = box.maxWidth > 700;
                return Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    width: wide ? box.maxWidth * 0.55 : box.maxWidth,
                    height: box.maxHeight,
                    child: ClipRect(
                      child: Stack(fit: StackFit.expand, children: [
                        ScaleTransition(
                          scale: Tween(begin: 1.12, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic)),
                          child: Image.asset(
                            widget.photo,
                            fit: BoxFit.cover,
                            alignment: wide ? widget.wideAlignment : widget.alignment,
                            excludeFromSemantics: true,
                            frameBuilder: fadeInPhoto,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                          ),
                        ),
                        // Dark enough on the left for white words, lighter on the right to show the photo.
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [wide ? AppColors.ink : const Color(0xF20A0A0A), const Color(0xB30A0A0A), Color(wide ? 0x260A0A0A : 0x590A0A0A)],
                              stops: [0, wide ? 0.4 : 0.55, 1],
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ),
                );
              }),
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
