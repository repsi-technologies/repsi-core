import 'dart:js_interop';

import 'package:web/web.dart' as web;

final _ask = ((web.Event e) => e.preventDefault()).toJS;

/// Asks before the browser tab closes while there is something unsaved.
void guardLeaving(bool unsaved) {
  web.window.removeEventListener('beforeunload', _ask);
  if (unsaved) web.window.addEventListener('beforeunload', _ask);
}
