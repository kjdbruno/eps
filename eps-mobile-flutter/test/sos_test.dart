import 'package:eps_mobile/src/api/api_client.dart';
import 'package:eps_mobile/src/api/api_exception.dart';
import 'package:eps_mobile/src/models/sos_alert.dart';
import 'package:eps_mobile/src/models/user.dart';
import 'package:eps_mobile/src/realtime/socket_service.dart';
import 'package:eps_mobile/src/services/auth_service.dart';
import 'package:eps_mobile/src/services/sos_service.dart';
import 'package:eps_mobile/src/state/auth_controller.dart';
import 'package:eps_mobile/src/state/sos_controller.dart';
import 'package:eps_mobile/src/ui/widgets/sos_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// A signed-in citizen, without a real login.
class _SignedIn extends AuthController {
  _SignedIn(ApiClient api)
      : super(api: api, authService: AuthService(api), socket: SocketService());

  @override
  bool get isAuthenticated => true;

  @override
  AppUser get user =>
      AppUser(id: 7, firstname: 'Test', lastname: 'Citizen', role: 'citizen');
}

/// The server, as far as an SOS goes.
class _Server extends SosService {
  _Server(super.api);

  SosAlert? alert;
  Object? failure;
  String? kind;
  final raised = <SosPlace?>[];
  final sent = <SosPlace>[];

  SosAlert _as(String status) => alert = SosAlert(
        id: 1,
        status: status,
        category: kind,
        createdAt: DateTime.now(),
        locatedAt: sent.isNotEmpty || raised.lastOrNull != null
            ? DateTime.now()
            : null,
      );

  @override
  Future<SosAlert> raise(SosPlace? place, {String? category}) async {
    if (failure != null) throw failure!;
    raised.add(place);
    kind = category;
    return _as('open');
  }

  @override
  Future<SosAlert> setCategory(int id, String? category) async {
    if (failure != null) throw failure!;
    kind = category;
    return _as(alert!.status);
  }

  List<SosKind> offered = builtInSosKinds;

  @override
  Future<List<SosKind>> kinds() async => offered;

  @override
  Future<SosAlert?> mine() async => alert;

  @override
  Future<SosAlert> sendPlace(int id, SosPlace place) async {
    sent.add(place);
    return _as(alert!.status);
  }

  @override
  Future<SosAlert> cancel(int id) async => _as('cancelled');
}

SosPlace _here() => SosPlace(
      latitude: 16.6159,
      longitude: 120.3166,
      accuracy: 12,
      at: DateTime.now(),
    );

void main() {
  late ApiClient api;
  late _SignedIn auth;
  late _Server server;

  final asked = <bool>[];

  SosController controller({SosPlace? here, SosFix? refused}) => SosController(
        service: server,
        auth: auth,
        locate: ({required bool ask}) async {
          asked.add(ask);
          if (refused != null) throw NoFix(refused);
          return here ?? _here();
        },
        every: const Duration(hours: 1),
      );

  setUp(() {
    asked.clear();
    api = ApiClient();
    auth = _SignedIn(api);
    server = _Server(api);
  });

  testWidgets('an SOS carries where the phone is, and is updated while open',
      (tester) async {
    final sos = controller();
    addTearDown(sos.dispose);

    await sos.raise();
    expect(sos.active, isTrue);
    expect(server.raised.single!.latitude, 16.6159);

    await sos.tick();
    expect(server.sent, hasLength(1));

    await sos.cancel();
    expect(sos.active, isFalse);
    await sos.tick();
    expect(
      server.sent,
      hasLength(1),
      reason: 'nothing is sent once it is over',
    );
  });

  testWidgets('the kind of help goes with the SOS, and can change after',
      (tester) async {
    final sos = controller();
    addTearDown(sos.dispose);

    await sos.choose('fire');
    expect(server.raised, isEmpty, reason: 'picking a kind sends nothing');
    await sos.raise();
    expect(server.kind, 'fire');
    expect(sos.category, 'fire');

    await sos.choose('medical');
    expect(server.kind, 'medical');
    expect(sos.category, 'medical');

    // one that does not get through is not shown as sent
    server.failure = ApiException('nope', statusCode: 500);
    await sos.choose('police');
    expect(sos.category, 'medical');
    expect(sos.error, isNotNull);

    server.failure = null;
    await sos.cancel();
    expect(sos.category, isNull, reason: 'the next SOS starts blank');
  });

  testWidgets("the kinds offered are the city's list", (tester) async {
    server.offered = [
      SosKind.fromJson(
        {
          'code': 'road',
          'label': 'Road crash',
          'icon': 'car',
          'color': '#8C4A2F',
        },
      ),
    ];
    final sos = controller();
    addTearDown(sos.dispose);
    await tester.pump();
    expect(sos.kinds.single.label, 'Road crash');
    expect(sos.kinds.single.color, const Color(0xFF8C4A2F));

    // one picked and then switched off is not sent
    await sos.choose('road');
    server.offered = const [];
    await sos.loadKinds();
    expect(sos.category, isNull);

    // an alert says its kind, listed or not
    final alert = SosAlert.fromJson({
      'id': 3,
      'status': 'resolved',
      'category': 'road',
      'kind': {
        'code': 'road',
        'label': 'Road crash',
        'icon': 'car',
        'color': '#8C4A2F',
      },
    });
    expect(alert.kind!.label, 'Road crash');
  });

  testWidgets('without a position the SOS still goes', (tester) async {
    final sos = controller(refused: SosFix.denied);
    addTearDown(sos.dispose);

    await sos.raise();
    await tester.pump();
    expect(sos.active, isTrue);
    expect(server.raised.single, isNull);
    expect(sos.fix, SosFix.denied);
    expect(server.sent, isEmpty);

    // a "no" is not asked about again from the timer
    asked.clear();
    await sos.tick();
    expect(asked, [false]);
    expect(sos.fix, SosFix.denied);
    await sos.cancel(); // stops the timer before the test ends
  });

  testWidgets('when it cannot be sent, the person is told to call',
      (tester) async {
    server.failure = ApiException('nope', statusCode: 404);
    final sos = controller();
    addTearDown(sos.dispose);

    await sos.raise();
    expect(sos.active, isFalse);
    expect(sos.error, contains('911'));
  });

  testWidgets('the slider sends only when dragged to the end', (tester) async {
    var sends = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: SlideToSend(
                label: 'Slide to send SOS',
                onSend: () => sends++,
              ),
            ),
          ),
        ),
      ),
    );
    final thumb = find.byIcon(Icons.keyboard_double_arrow_right_rounded);

    await tester.tap(thumb);
    await tester.drag(thumb, const Offset(150, 0));
    await tester.pumpAndSettle();
    expect(sends, 0);

    await tester.drag(thumb, const Offset(320, 0));
    await tester.pumpAndSettle();
    expect(sends, 1);
  });

  testWidgets('the sheet goes from the slider to the open SOS', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final sos = controller();
    addTearDown(sos.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<SosController>.value(
        value: sos,
        child: const MaterialApp(home: Scaffold(body: SosSheet())),
      ),
    );
    expect(find.text('Send an SOS'), findsOneWidget);
    expect(find.text('Call 911'), findsOneWidget);

    await tester.drag(
      find.byIcon(Icons.keyboard_double_arrow_right_rounded),
      const Offset(400, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('SOS sent'), findsOneWidget);
    expect(find.text('I am safe — cancel SOS'), findsOneWidget);

    await tester.tap(find.text('I am safe — cancel SOS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel SOS'));
    await tester.pumpAndSettle();
    expect(find.text('You cancelled your last SOS.'), findsOneWidget);
  });
}
