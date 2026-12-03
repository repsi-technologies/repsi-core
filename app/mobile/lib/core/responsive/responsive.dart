import 'package:flutter/widgets.dart';

/// Device classes by available width. Phones, tablets and desktops get different page
/// structures (bottom bar vs rail vs sidebar, list cards vs tables), not one layout scaled.
enum DeviceClass { mobile, tablet, desktop, wide }

class Breakpoints {
  /// Below this: phone. Bottom navigation, single column, full-screen forms.
  static const double tablet = 600;

  /// From here: desktop. Labelled sidebar, top bar, multi-column dashboards, tables.
  static const double desktop = 1024;

  /// From here: wide desktop. Extra columns and side panels.
  static const double wide = 1440;

  static DeviceClass of(double width) {
    if (width >= wide) return DeviceClass.wide;
    if (width >= desktop) return DeviceClass.desktop;
    if (width >= tablet) return DeviceClass.tablet;
    return DeviceClass.mobile;
  }
}

extension ResponsiveContext on BuildContext {
  DeviceClass get deviceClass => Breakpoints.of(MediaQuery.sizeOf(this).width);
  bool get isMobile => deviceClass == DeviceClass.mobile;
  bool get isTabletUp => deviceClass != DeviceClass.mobile;
  bool get isDesktopUp => deviceClass == DeviceClass.desktop || deviceClass == DeviceClass.wide;
}

/// Picks a different widget per device class, from the space the widget actually has
/// (so a page inside a sidebar shell measures its own column, not the window).
class ResponsiveLayout extends StatelessWidget {
  final WidgetBuilder mobile;
  final WidgetBuilder? tablet;
  final WidgetBuilder desktop;
  final WidgetBuilder? wide;

  const ResponsiveLayout({super.key, required this.mobile, this.tablet, required this.desktop, this.wide});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        switch (Breakpoints.of(constraints.maxWidth)) {
          case DeviceClass.mobile:
            return mobile(context);
          case DeviceClass.tablet:
            return (tablet ?? mobile)(context);
          case DeviceClass.desktop:
            return desktop(context);
          case DeviceClass.wide:
            return (wide ?? desktop)(context);
        }
      },
    );
  }
}
