/// Compile-time configuration, supplied with `--dart-define` /
/// `--dart-define-from-file=dart_define.json`.
///
/// Mirrors the web client's `VITE_BACKEND_URL` / `VITE_API_KEY` (see
/// `eps-www-quasar-external/.env` and `src/boot/axios.js`).
class Env {
  const Env._();

  /// Backend origin, WITHOUT the trailing `/api`.
  ///
  /// `10.0.2.2` is the Android emulator's alias for the host machine's
  /// `localhost`; override for a physical device or a deployed backend.
  static const String apiBaseUrl = String.fromEnvironment(
    'EPS_API_BASE_URL',
    defaultValue: 'http://10.0.2.2:1000',
  );

  /// The WEB OAuth client id of the Google Cloud project ("Continue with Google"): the app asks Google for an
  /// ID token meant for it, and the server (`GOOGLE_CLIENT_IDS`) checks the token was issued for it. Empty =
  /// Google sign-in is not set up yet (the button says so).
  static const String googleServerClientId = String.fromEnvironment(
    'EPS_GOOGLE_CLIENT_ID',
  );

  /// Must match `API_KEY` in the backend `.env` — sent as the `api` header on
  /// every request (`AuthMiddleware.validateApiKey`). It is never written in the code:
  /// give it at build time (`--dart-define=EPS_API_KEY=...`, or `dart_define.*.json`).
  static const String apiKey = String.fromEnvironment('EPS_API_KEY');
}
