/// Google sign-in on the web, without the deprecated `GoogleSignIn.signIn()` path.
///
/// That plugin call opens the Google window and then fetches the profile from the People API; when
/// that API is off for the project, or the window is closed, it throws and every web user saw
/// "Google Sign-In failed". Here the app asks Google Identity Services for an OAuth access token
/// only, and the backend (`POST /auth/google`) checks it with Google and reads the profile itself.
library;

export 'google_web_sign_in_error.dart';
export 'google_web_token_stub.dart' if (dart.library.js_interop) 'google_web_token_web.dart';
