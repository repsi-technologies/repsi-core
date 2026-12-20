import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

final _links = <KeepAliveLink>{};

/// Forgets every page kept by [SmoothCache]. Called when the person, gym or mode changes, so one
/// account or gym never sees another's data.
void clearSmoothCache() {
  for (final link in _links.toList()) {
    link.close();
  }
  _links.clear();
}

/// Reopening a page shows what it showed last time at once and refreshes it quietly, instead of
/// going back to a loading screen. Only for auto-dispose providers that read from the server.
extension SmoothCache on Ref {
  void smooth({Duration keep = const Duration(minutes: 5), Duration fresh = const Duration(seconds: 3)}) {
    final link = keepAlive();
    _links.add(link);
    final loadedAt = DateTime.now();
    Timer? drop;
    void forget() {
      _links.remove(link);
      link.close();
    }

    onCancel(() {
      drop?.cancel();
      drop = Timer(keep, forget);
    });
    onResume(() {
      drop?.cancel();
      if (DateTime.now().difference(loadedAt) > fresh) Future.microtask(_refreshIfAlive(link));
    });
    onDispose(() {
      drop?.cancel();
      _links.remove(link);
    });
  }

  void Function() _refreshIfAlive(KeepAliveLink link) => () {
        // Disposed or cleared meanwhile: nothing to refresh.
        if (_links.contains(link)) invalidateSelf();
      };
}
