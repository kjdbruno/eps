import 'package:google_sign_in/google_sign_in.dart';

import '../config/env.dart';

/// Google could not be used right now: not set up, or the phone / Google refused. [message] is
/// written for the citizen.
class GoogleUnavailable implements Exception {
  GoogleUnavailable(this.message);
  final String message;
  @override
  String toString() => message;
}

/// "Continue with Google": the Google account chooser on the phone, and the ID token it hands back.
class GoogleIdentity {
  GoogleIdentity._();
  static bool _ready = false;

  static bool get isConfigured => Env.googleServerClientId.isNotEmpty;

  /// Shows Google's account chooser and returns the signed ID token, or null when the citizen backs
  /// out. The Google session on the phone is dropped straight after, so the next time the chooser
  /// appears again (people share phones; the app keeps its own session).
  static Future<String?> idToken() async {
    if (!isConfigured) {
      throw GoogleUnavailable(
        'Google sign-in is not set up yet. Please sign in with your email.',
      );
    }
    final google = GoogleSignIn.instance;
    try {
      if (!_ready) {
        await google.initialize(serverClientId: Env.googleServerClientId);
        _ready = true;
      }
      final account = await google.authenticate(scopeHint: const ['email']);
      final token = account.authentication.idToken;
      if (token == null || token.isEmpty) {
        throw GoogleUnavailable(
          'Google did not return a sign-in. Please try again.',
        );
      }
      return token;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw GoogleUnavailable(
        'Could not sign in with Google. Check your connection and try again.',
      );
    } finally {
      try {
        await google.signOut();
      } catch (_) {}
    }
  }
}
