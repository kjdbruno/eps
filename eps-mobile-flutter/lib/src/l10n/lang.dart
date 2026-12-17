import '../state/language_controller.dart';
import 'fil.dart';

/// Text in the language chosen in [LanguageController], for every screen past the welcome pages.
///
/// The English text is the key: `Text(tr('Sign in'))`. [filipino] (fil.dart) holds the Filipino;
/// a label it does not have stays in English. Placeholders are named in braces:
///   tr('Hello, {name}', {'name': user.firstname})
///
/// The welcome and sign-in pages use [LanguageController.t] with short keys instead; both read the
/// same choice. When it changes, app.dart rebuilds what is on screen so every label is read again.
LanguageController? _language;

/// Called once at start-up with the app's [LanguageController].
void bindLanguage(LanguageController language) => _language = language;

bool get isFilipino => _language?.lang == AppLang.fil;

String tr(String english, [Map<String, Object?> args = const {}]) {
  var s = isFilipino ? (filipino[english] ?? english) : english;
  args.forEach((k, v) => s = s.replaceAll('{$k}', '${v ?? ''}'));
  return s;
}
