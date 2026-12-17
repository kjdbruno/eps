import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fil.dart';

/// The app's language: English or Filipino, like the citizen web portal (its LanguageSwitch). The choice is
/// remembered on this device; with none saved, a phone set to Filipino/Tagalog starts in Filipino.
///
/// Every label in the app is written in English and passed through [tr]: in Filipino it is looked up in
/// [filipino] (fil.dart), and a text with no Filipino entry stays English, the same fallback the web uses.
///
///   Text(tr('Sign in'))
///   tr('Hello, {name}', {'name': user.firstname})
///
/// Changing the language rebuilds every widget on screen at once (see _relabel in app.dart).
class Lang extends ChangeNotifier {
  Lang._();

  static final Lang instance = Lang._();

  static const codes = ['en', 'fil'];
  static const _key = 'eps_lang';

  String _code = 'en';
  String get code => _code;
  bool get isFilipino => _code == 'fil';

  /// Read the saved choice (or the phone's language) before the first frame.
  Future<void> load() async {
    String? saved;
    try {
      saved = (await SharedPreferences.getInstance()).getString(_key);
    } catch (_) {
      // storage unavailable: fall back to the phone's language
    }
    if (saved != null && codes.contains(saved)) {
      _code = saved;
    } else {
      final phone = ui.PlatformDispatcher.instance.locale.languageCode;
      _code = (phone == 'fil' || phone == 'tl') ? 'fil' : 'en';
    }
  }

  Future<void> set(String code) async {
    if (!codes.contains(code) || code == _code) return;
    _code = code;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setString(_key, code);
    } catch (_) {
      // not remembered, but the switch still applies for this session
    }
  }
}

/// The text in the current language. `{name}` placeholders are filled from [args].
String tr(String english, [Map<String, Object?> args = const {}]) {
  var s = Lang.instance.isFilipino ? (filipino[english] ?? english) : english;
  args.forEach((k, v) => s = s.replaceAll('{$k}', '${v ?? ''}'));
  return s;
}
