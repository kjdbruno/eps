import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The languages the welcome pages and the sign-in page speak. The rest of the app is still
/// English; adding a language here (and a column in [_strings]) is all it takes to grow it.
enum AppLang {
  en('English', 'The default'),
  fil('Filipino', 'Wikang Pambansa');

  const AppLang(this.label, this.hint);
  final String label;
  final String hint;
}

/// The chosen language, remembered on the phone. First run: the phone's own language when it is
/// Filipino/Tagalog, otherwise English.
class LanguageController extends ChangeNotifier {
  LanguageController._(this._lang);

  static const _key = 'epsLanguage';
  AppLang _lang;
  AppLang get lang => _lang;

  static Future<LanguageController> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    final fromPhone = switch (PlatformDispatcher.instance.locale.languageCode) {
      'fil' || 'tl' => AppLang.fil,
      _ => AppLang.en,
    };
    return LanguageController._(
      AppLang.values.where((l) => l.name == saved).firstOrNull ?? fromPhone,
    );
  }

  Future<void> set(AppLang lang) async {
    if (lang == _lang) return;
    _lang = lang;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, lang.name);
  }

  /// The text for [key] in the chosen language (English when a translation is missing).
  String t(String key) {
    final pair = _strings[key];
    if (pair == null) return key;
    return _lang == AppLang.fil ? pair.$2 : pair.$1;
  }

  /// A line with `**bold**` parts, as a [TextSpan] ([base] for the rest, [bold] for the marked
  /// words). Used for the big headlines.
  TextSpan rich(String key, TextStyle base, TextStyle bold) =>
      _parse(t(key), base, bold);

  /// Like [rich], one [TextSpan] per line (`\n`), so each line can be animated on its own.
  List<TextSpan> richLines(String key, TextStyle base, TextStyle bold) =>
      t(key).split('\n').map((line) => _parse(line, base, bold)).toList();

  TextSpan _parse(String text, TextStyle base, TextStyle bold) {
    final parts = text.split('**');
    return TextSpan(
      style: base,
      children: [
        for (var i = 0; i < parts.length; i++)
          if (parts[i].isNotEmpty)
            TextSpan(text: parts[i], style: i.isOdd ? bold : null),
      ],
    );
  }

  /// (English, Filipino)
  static const Map<String, (String, String)> _strings = {
    // page 1
    'on1_title': (
      '**Your voice,**\nyour **city.**',
      '**Ang boses mo,**\nang **lungsod** mo.'
    ),
    'on1_body': (
      'Report a concern, join the conversation and vote on the decisions that shape the City of San Fernando.',
      'Magsumite ng hinaing, makiisa sa usapan at bumoto sa mga desisyong humuhubog sa Lungsod ng San Fernando.'
    ),
    'chip_feedback': ('Feedback', 'Puna'),
    'chip_discussions': ('Discussions', 'Talakayan'),
    'chip_surveys': ('Surveys', 'Sarbey'),
    // page 2
    'on2_title': (
      'See what\'s **happening** in your city',
      'Tingnan ang **nangyayari** sa lungsod mo'
    ),
    'on2_body': (
      'Real feedback, open discussions and surveys from your neighbours. Tap a card to shuffle.',
      'Mga tunay na puna, bukas na talakayan at sarbey ng mga kapitbahay mo. Pindutin ang card para palitan.'
    ),
    // page 3
    'on3_title': (
      'Simple, **open** and made for **everyone**',
      'Simple, **bukas** at para sa **lahat**'
    ),
    'on3_body': (
      'ePS connects you with the City\'s offices. File feedback in a minute, follow it until it is resolved, and take part in the decisions that matter.',
      'Ikinokonekta ka ng ePS sa mga tanggapan ng Lungsod. Magsumite ng puna sa isang minuto, subaybayan hanggang malutas, at makibahagi sa mahahalagang desisyon.'
    ),
    'on3_b1': (
      'File and track your feedback',
      'Magsumite at subaybayan ang puna mo'
    ),
    'on3_b2': (
      'Join the city\'s discussions',
      'Sumali sa mga talakayan ng lungsod'
    ),
    'on3_b3': (
      'Answer surveys, shape decisions',
      'Sumagot sa mga sarbey, hubugin ang desisyon'
    ),
    // controls
    'skip': ('Skip', 'Laktawan'),
    'next': ('Next', 'Susunod'),
    'lang_title': ('Choose your language', 'Piliin ang wika'),
    'lang_note': (
      'You can change it any time here.',
      'Maaari mo itong palitan kahit kailan dito.'
    ),
    // cards
    'card_expect': ('WHAT TO EXPECT', 'ANO ANG ASAHAN'),
    'card_expect_1': (
      'Tell us what is wrong, in a minute',
      'Sabihin kung ano ang problema, sa isang minuto'
    ),
    'card_expect_2': (
      'We send it to the right office',
      'Ipapadala namin sa tamang tanggapan'
    ),
    'card_expect_3': (
      'Follow it until it is resolved',
      'Subaybayan hanggang malutas'
    ),
    'card_feedback': ('LATEST FEEDBACK', 'BAGONG PUNA'),
    'card_feedback_empty': (
      'Your feedback is routed to the office that can act on it, and you see every step.',
      'Dinadala ang puna mo sa tanggapang may kakayahang kumilos, at nakikita mo ang bawat hakbang.'
    ),
    'card_discussion': ('OPEN DISCUSSION', 'BUKAS NA TALAKAYAN'),
    'card_discussion_empty': (
      'Join public discussions on the topics the City wants to hear you on.',
      'Sumali sa mga pampublikong talakayan sa mga paksang nais marinig ng Lungsod.'
    ),
    'card_survey': ('SURVEY', 'SARBEY'),
    'card_survey_empty': (
      'Answer short surveys and see what your neighbours think.',
      'Sumagot sa maiikling sarbey at tingnan ang iniisip ng mga kapitbahay mo.'
    ),
    'ongoing': ('ONGOING', 'ISINASAGAWA'),
    'resolved': ('RESOLVED', 'NALUTAS'),
    'comments': ('comments', 'komento'),
    'responses': ('responses', 'sagot'),
    // sign in with Google
    'or': ('or', 'o'),
    'google': ('Continue with Google', 'Magpatuloy gamit ang Google'),
    'cp_title': ('Almost there', 'Halos tapos na'),
    'cp_sub': (
      'Google confirmed your email. Add your contact number to finish your ePS account.',
      'Kinumpirma ng Google ang email mo. Idagdag ang contact number mo para matapos ang ePS account mo.'
    ),
    'cp_why_phone': (
      'Offices use it only to reach you about your feedback.',
      'Gagamitin lang ito ng mga tanggapan para makontak ka tungkol sa puna mo.'
    ),
    'cp_button': ('Create my account', 'Gawin ang account ko'),
    'cp_other': ('Use another account', 'Gumamit ng ibang account'),
    'first_name': ('First name', 'Pangalan'),
    'last_name': ('Last name', 'Apelyido'),
    'phone': ('Contact no. (09XXXXXXXXX)', 'Contact no. (09XXXXXXXXX)'),
    'required': ('Required.', 'Kailangan ito.'),
    'phone_format': ('Format: 09XXXXXXXXX', 'Format: 09XXXXXXXXX'),
    // sign in
    'login_title': ('Welcome back', 'Maligayang pagbabalik'),
    'login_sub': (
      'Sign in to see your feedback, join discussions\nand answer surveys.',
      'Mag-sign in para makita ang puna mo, sumali sa talakayan at sumagot sa mga sarbey.'
    ),
    'email': ('Email', 'Email'),
    'password': ('Password', 'Password'),
    'remember': ('Remember me', 'Tandaan ako'),
    'forgot': ('Forgot password?', 'Nakalimutan ang password?'),
    'sign_in': ('Sign in', 'Mag-sign in'),
    'create': ('Create an account', 'Gumawa ng account'),
    'login_failed': (
      'Could not sign in. Check your connection and try again.',
      'Hindi makapag-sign in. Suriin ang koneksyon at subukan muli.'
    ),
  };
}
