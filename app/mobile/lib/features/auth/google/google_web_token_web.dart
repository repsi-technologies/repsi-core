// ignore_for_file: non_constant_identifier_names
import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'google_web_sign_in_error.dart';

const _gisSrc = 'https://accounts.google.com/gsi/client';
const _scopes = 'openid email profile';

Completer<void>? _loading;

/// Loads Google Identity Services ahead of the click: browsers only allow the Google window to
/// open while the click is still "fresh", so the script must already be there when it happens.
Future<void> preloadGoogleWebSignIn() {
  if (_gisReady) return Future.value();
  final existing = _loading;
  if (existing != null) return existing.future;
  final completer = _loading = Completer<void>();
  final script = web.HTMLScriptElement()
    ..src = _gisSrc
    ..async = true
    ..defer = true;
  script.onload = ((web.Event _) {
    if (!completer.isCompleted) completer.complete();
  }).toJS;
  script.onerror = ((web.Event _) {
    _loading = null;
    if (!completer.isCompleted) {
      completer.completeError(const GoogleWebSignInError(
          'Couldn\'t reach Google. Check your connection or ad blocker and try again.'));
    }
  }).toJS;
  web.document.head!.append(script);
  return completer.future;
}

bool get _gisReady {
  final google = globalContext['google'];
  if (google == null || !google.isA<JSObject>()) return false;
  final accounts = (google as JSObject)['accounts'];
  if (accounts == null || !accounts.isA<JSObject>()) return false;
  return (accounts as JSObject)['oauth2'] != null;
}

/// The web OAuth client ID, from `<meta name="google-signin-client_id">` in web/index.html.
String? _clientId() {
  final meta = web.document.querySelector('meta[name="google-signin-client_id"]');
  final value = meta?.getAttribute('content')?.trim();
  return (value == null || value.isEmpty) ? null : value;
}

/// Opens Google's account picker and returns an OAuth access token, or null when the user closes
/// the window. Throws [GoogleWebSignInError] with a message fit for the screen otherwise.
Future<String?> requestGoogleWebAccessToken() async {
  final clientId = _clientId();
  if (clientId == null) {
    throw const GoogleWebSignInError('Google sign-in isn\'t set up for this site yet. Use your mobile number or email.');
  }
  await preloadGoogleWebSignIn();

  final result = Completer<String?>();
  final client = _initTokenClient(_TokenClientConfig(
    client_id: clientId,
    scope: _scopes,
    callback: ((_TokenResponse response) {
      if (result.isCompleted) return;
      final error = response.error;
      final token = response.access_token;
      if (error != null && error.isNotEmpty) {
        // access_denied: the user said no on the consent screen. Treat it as a cancel.
        if (error == 'access_denied') {
          result.complete(null);
        } else {
          result.completeError(const GoogleWebSignInError('Google didn\'t complete the sign-in. Please try again.'));
        }
      } else if (token == null || token.isEmpty) {
        result.completeError(const GoogleWebSignInError('Google did not return a sign-in token. Please try again.'));
      } else {
        result.complete(token);
      }
    }).toJS,
    error_callback: ((_ClientError error) {
      if (result.isCompleted) return;
      switch (error.type) {
        case 'popup_closed':
          result.complete(null);
        case 'popup_failed_to_open':
          result.completeError(const GoogleWebSignInError(
              'Your browser blocked the Google window. Allow pop-ups for this site, then try again.'));
        default:
          result.completeError(const GoogleWebSignInError('Google sign-in failed. Please try again.'));
      }
    }).toJS,
  ));
  client.requestAccessToken(_OverridableTokenClientConfig(prompt: 'select_account'));
  return result.future;
}

@JS('google.accounts.oauth2.initTokenClient')
external _TokenClient _initTokenClient(_TokenClientConfig config);

extension type _TokenClientConfig._(JSObject _) implements JSObject {
  external factory _TokenClientConfig({
    String client_id,
    String scope,
    JSFunction callback,
    JSFunction error_callback,
  });
}

extension type _OverridableTokenClientConfig._(JSObject _) implements JSObject {
  external factory _OverridableTokenClientConfig({String prompt});
}

extension type _TokenClient._(JSObject _) implements JSObject {
  external void requestAccessToken([_OverridableTokenClientConfig? config]);
}

extension type _TokenResponse._(JSObject _) implements JSObject {
  external String? get access_token;
  external String? get error;
}

extension type _ClientError._(JSObject _) implements JSObject {
  external String? get type;
}
