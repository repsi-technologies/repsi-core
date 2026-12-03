/// Native builds sign in with the `google_sign_in` plugin; these are never called there.
Future<void> preloadGoogleWebSignIn() async {}

Future<String?> requestGoogleWebAccessToken() async =>
    throw UnsupportedError('Google web sign-in is only available on the web.');
