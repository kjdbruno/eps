import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'src/api/api_client.dart';
import 'src/realtime/socket_service.dart';
import 'src/models/announcement.dart';
import 'src/services/announcement_service.dart';
import 'src/services/auth_service.dart';
import 'src/services/complaint_service.dart';
import 'src/services/directory_service.dart';
import 'src/services/discussion_service.dart';
import 'src/services/notification_service.dart';
import 'src/services/poll_service.dart';
import 'src/services/push_service.dart';
import 'src/services/sos_service.dart';
import 'src/services/weather_service.dart';
import 'src/state/auth_controller.dart';
import 'src/state/features_controller.dart';
import 'src/state/guest_identity.dart';
import 'src/l10n/lang.dart';
import 'src/state/language_controller.dart';
import 'src/state/sos_controller.dart';
import 'src/state/weather_controller.dart';
import 'src/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Push notifications (see push_service.dart / utils/push.js on the backend). Best-effort on
  // purpose: a device/build with no Firebase config on it (e.g. a fresh checkout before the
  // Firebase console setup described in the mobile README is done) must still run the rest of the
  // app normally, just without push — same "degrade, don't crash" convention as the backend side.
  PushService? push;
  if (!kIsWeb) {
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    } catch (e) {
      debugPrint('Firebase not configured — push notifications disabled: $e');
    }
  }

  final api = ApiClient();
  final guest = await GuestIdentity.load();
  final language = await LanguageController.load();
  bindLanguage(language);
  if (Firebase.apps.isNotEmpty) {
    push = PushService(api);
    // a tapped push about an announcement opens it once the home page is up
    unawaited(
      push.initialize(
        onTap: (data) =>
            pendingAnnouncement.value = Announcement.idFromLink(data['link']),
      ),
    );
  }

  final socket = SocketService();
  final auth = AuthController(
    api: api,
    authService: AuthService(api),
    socket: socket,
    push: push,
  );
  // Not awaited — the SplashScreen is shown until `auth.isReady` flips, then the
  // router redirects onward. It holds for 3 seconds so the bouncing "e" is seen.
  unawaited(auth.bootstrap(minSplash: const Duration(seconds: 3)));

  runApp(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        Provider<GuestIdentity>.value(value: guest),
        Provider<SocketService>.value(value: socket),
        Provider<ComplaintService>(create: (_) => ComplaintService(api)),
        Provider<DiscussionService>(create: (_) => DiscussionService(api)),
        Provider<PollService>(create: (_) => PollService(api)),
        Provider<NotificationService>(create: (_) => NotificationService(api)),
        Provider<AnnouncementService>(
          create: (_) => AnnouncementService(api),
        ),
        Provider<DirectoryService>(create: (_) => DirectoryService(api)),
        Provider<SosService>(create: (_) => SosService(api)),
        Provider<WeatherService>(create: (_) => WeatherService(api)),
        ChangeNotifierProvider<WeatherController>(
          create: (context) =>
              WeatherController(context.read<WeatherService>()),
        ),
        ChangeNotifierProvider<AuthController>.value(value: auth),
        ChangeNotifierProvider<LanguageController>.value(value: language),
        // not lazy: what the Superadmin switched off is known before the first page is drawn
        ChangeNotifierProvider<FeaturesController>(
          lazy: false,
          create: (_) =>
              FeaturesController(api: api, auth: auth, socket: socket),
        ),
        // not lazy: an SOS still open from before the app was closed is picked up at once
        ChangeNotifierProvider<SosController>(
          lazy: false,
          create: (context) => SosController(
            service: context.read<SosService>(),
            auth: auth,
            socket: socket,
          ),
        ),
      ],
      child: const EpsApp(),
    ),
  );
}
