import 'dart:async';

import 'package:flutter/widgets.dart';

import '../api/api_client.dart';
import '../models/json_utils.dart';
import '../realtime/socket_service.dart';
import 'auth_controller.dart';

/// The parts of the app the Superadmin can switch off (Preference > Features in the staff app): 'sos', 'csm', 'feedback',
/// 'discussion', 'survey', 'announcement', 'directory'. Everything is on until the server says otherwise, so a phone with no
/// network, or a server from before the switches, shows everything as it always did.
///
/// It is read when the app opens, when it comes back to the front, when someone signs in, and when the server says a feature
/// changed, so a switch reaches an open phone within moments.
class FeaturesController extends ChangeNotifier with WidgetsBindingObserver {
  FeaturesController({
    required ApiClient api,
    required AuthController auth,
    SocketService? socket,
  })  : _api = api,
        _auth = auth {
    _auth.addListener(_accountChanged);
    _changes = socket?.changes.listen((module) {
      if (module == 'feature' || module == '*') load();
    });
    WidgetsBinding.instance.addObserver(this);
    _account = _auth.user?.id;
    load();
  }

  final ApiClient _api;
  final AuthController _auth;
  StreamSubscription<String>? _changes;
  int? _account;
  bool _gone = false;
  Map<String, bool> _flags = const {};

  /// Whether [key] is switched on.
  bool on(String key) => _flags[key] != false;

  Future<void> load() async {
    try {
      final res = await _api.get<Object>('/features');
      final data = asMap(asMap(res.data)['data']);
      final next = <String, bool>{
        for (final e in data.entries)
          if (e.value is bool) e.key: e.value as bool,
      };
      if (_same(next, _flags)) return;
      _flags = next;
      if (!_gone) notifyListeners();
    } catch (_) {
      // no network, or a server from before the switches: what is known stays
    }
  }

  bool _same(Map<String, bool> a, Map<String, bool> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

  void _accountChanged() {
    final id = _auth.user?.id;
    if (id == _account) return;
    _account = id;
    load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) load();
  }

  @override
  void dispose() {
    _gone = true;
    _changes?.cancel();
    _auth.removeListener(_accountChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
