import 'package:eps_mobile/src/api/api_client.dart';
import 'package:eps_mobile/src/l10n/privacy_policy.dart';
import 'package:eps_mobile/src/models/user.dart';
import 'package:eps_mobile/src/realtime/socket_service.dart';
import 'package:eps_mobile/src/services/auth_service.dart';
import 'package:eps_mobile/src/state/auth_controller.dart';
import 'package:eps_mobile/src/state/language_controller.dart';
import 'package:eps_mobile/src/ui/screens/complete_profile_screen.dart';
import 'package:eps_mobile/src/ui/screens/login_screen.dart';
import 'package:eps_mobile/src/ui/widgets/privacy_consent.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records what the profile step sends, instead of calling the server.
class _Auth extends AuthController {
  _Auth(ApiClient api)
      : super(api: api, authService: AuthService(api), socket: SocketService());

  final sent = <Map<String, String>>[];

  @override
  Future<void> completeGoogleProfile({
    required GoogleProfile profile,
    required String firstname,
    required String lastname,
    required String phoneNo,
  }) async {
    sent.add({
      'token': profile.profileToken,
      'first': firstname,
      'last': lastname,
      'phone': phoneNo,
    });
  }
}

Future<_Auth> _pump(
  WidgetTester tester,
  Widget Function(_Auth) screen, {
  Map<String, Object> stored = const {},
}) async {
  SharedPreferences.setMockInitialValues(stored);
  final language = await LanguageController.load();
  final auth = _Auth(ApiClient());
  await tester.binding.setSurfaceSize(const Size(390, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthController>.value(value: auth),
        ChangeNotifierProvider<LanguageController>.value(value: language),
      ],
      child: MaterialApp(home: Scaffold(body: screen(auth))),
    ),
  );
  await tester.pump();
  return auth;
}

void main() {
  final profile = GoogleProfile(
    profileToken: 'tok',
    firstname: 'Ana',
    lastname: 'Reyes',
    email: 'ana@example.com',
  );

  testWidgets(
      'the profile step shows the Google email and name, and asks for the contact number',
      (tester) async {
    var done = 0;
    final auth = await _pump(
      tester,
      (_) => CompleteProfileScreen(
        scrollController: ScrollController(),
        profile: profile,
        onGo: (_, {email = '', extra}) {},
        onDone: () => done++,
      ),
      stored: {'privacy_agreed': privacyVersion},
    );

    expect(find.text('ana@example.com'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('Reyes'), findsOneWidget);

    // no number yet: refused, nothing sent
    await tester.tap(find.text('Create my account'));
    await tester.pump();
    expect(find.text('Required.'), findsOneWidget);
    expect(auth.sent, isEmpty);

    // a wrong number: refused
    await tester.enterText(find.byType(TextFormField).last, '12345');
    await tester.tap(find.text('Create my account'));
    await tester.pump();
    expect(find.text('Format: 09XXXXXXXXX'), findsOneWidget);
    expect(auth.sent, isEmpty);

    // a good number: sent with the profile token, then done
    await tester.enterText(find.byType(TextFormField).last, '09171234567');
    await tester.tap(find.text('Create my account'));
    await tester.pump();
    expect(auth.sent, [
      {'token': 'tok', 'first': 'Ana', 'last': 'Reyes', 'phone': '09171234567'},
    ]);
    expect(done, 1);
  });

  testWidgets('signing in does not ask about the policy', (tester) async {
    PrivacyConsent.agreed.value = false;
    await _pump(
      tester,
      (_) => LoginScreen(
        scrollController: ScrollController(),
        onGo: (_, {email = '', extra}) {},
        onDone: () {},
      ),
    );
    // no number to call is offered here any more
    expect(find.text('Emergency hotlines'), findsNothing);
    expect(find.textContaining('I agree to the'), findsNothing);
  });

  testWidgets('a new account agrees to the policy first', (tester) async {
    PrivacyConsent.agreed.value = false;
    var done = 0;
    final auth = await _pump(
      tester,
      (_) => CompleteProfileScreen(
        scrollController: ScrollController(),
        profile: profile,
        onGo: (_, {email = '', extra}) {},
        onDone: () => done++,
      ),
    );
    expect(find.textContaining('I agree to the'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, '09171234567');

    // creating the account shows the policy first; closing it creates nothing
    await tester.tap(find.text('Create my account'));
    await tester.pumpAndSettle();
    expect(find.text('What we collect'), findsOneWidget);
    await tester.tap(find.byTooltip('Close').last);
    await tester.pumpAndSettle();
    expect(PrivacyConsent.agreed.value, isFalse);
    expect(auth.sent, isEmpty);
    expect(done, 0);

    // agreeing is remembered
    await tester.tap(find.textContaining('I agree to the'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'I agree'));
    await tester.pumpAndSettle();
    expect(PrivacyConsent.agreed.value, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('privacy_agreed'), isNotNull);
  });

  testWidgets('the sign-in form offers "Continue with Google", in Filipino too',
      (tester) async {
    await _pump(
      tester,
      (_) => LoginScreen(
        scrollController: ScrollController(),
        onGo: (_, {email = '', extra}) {},
        onDone: () {},
      ),
    );
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);

    final language = Provider.of<LanguageController>(
      tester.element(find.byType(LoginScreen)),
      listen: false,
    );
    await language.set(AppLang.fil);
    await tester.pump();
    expect(find.text('Magpatuloy gamit ang Google'), findsOneWidget);
  });

  test('a profile says whether the account is Google-only', () {
    final google = AppUser.fromJson({
      'id': 1,
      'firstname': 'ana',
      'lastname': 'reyes',
      'googleLinked': true,
      'hasPassword': false,
    });
    expect(google.googleLinked, isTrue);
    expect(google.hasPassword, isFalse);

    // an older profile (or the server before this feature) has a password and no Google
    final plain =
        AppUser.fromJson({'id': 2, 'firstname': 'b', 'lastname': 'c'});
    expect(plain.googleLinked, isFalse);
    expect(plain.hasPassword, isTrue);
  });
}
