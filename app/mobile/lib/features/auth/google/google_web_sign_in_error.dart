/// Why the Google window did not return a token. [message] is safe to show to the user.
class GoogleWebSignInError implements Exception {
  final String message;
  const GoogleWebSignInError(this.message);

  @override
  String toString() => 'GoogleWebSignInError($message)';
}
