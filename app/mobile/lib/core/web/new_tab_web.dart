import 'package:web/web.dart' as web;

/// Opens a link that still has to be fetched. Browsers block a tab opened after a request, so create this
/// straight away in the tap handler, then send it on with [go] or drop it with [close].
class NewTab {
  NewTab.open() : _tab = web.window.open('', '_blank') {
    _tab?.opener = null;
    _tab?.document.title = 'Repsi';
    _tab?.document.body?.textContent = 'Opening the payment page…';
  }

  final web.Window? _tab;

  Future<bool> go(Uri url) async {
    // Pop-ups are switched off here: paying in this tab beats not paying at all.
    (_tab ?? web.window).location.href = url.toString();
    return true;
  }

  void close() => _tab?.close();
}
