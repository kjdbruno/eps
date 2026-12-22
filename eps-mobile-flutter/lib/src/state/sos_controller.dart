import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';

import '../api/api_exception.dart';
import '../l10n/lang.dart';
import '../models/sos_alert.dart';
import '../realtime/socket_service.dart';
import '../services/sos_service.dart';
import 'auth_controller.dart';

/// Whether the phone can say where it is.
enum SosFix { looking, ready, off, denied, none }

/// Thrown by [locateDevice] when there is no position to give.
class NoFix implements Exception {
  const NoFix(this.fix);
  final SosFix fix;
}

/// Where the phone is now. With [ask], the permission is asked for if it has not been given: only when the person has
/// just done something, never from the timer, or a "no" would bring the question back every few seconds.
Future<SosPlace> locateDevice({required bool ask}) async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const NoFix(SosFix.off);
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied && ask) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    throw const NoFix(SosFix.denied);
  }
  try {
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 8),
      ),
    );
    return SosPlace(
      latitude: p.latitude,
      longitude: p.longitude,
      accuracy: p.accuracy,
      at: DateTime.now(),
    );
  } catch (_) {
    throw const NoFix(SosFix.none);
  }
}

/// The citizen's SOS. It lives above the pages, so the position keeps being sent whichever one is open, for as long as
/// the app is in front. Nothing is sent from the background.
class SosController extends ChangeNotifier with WidgetsBindingObserver {
  SosController({
    required SosService service,
    required AuthController auth,
    SocketService? socket,
    Future<SosPlace> Function({required bool ask})? locate,
    this.every = const Duration(seconds: 10),
  })  : _service = service,
        _auth = auth,
        _locate = locate ?? locateDevice {
    _auth.addListener(_accountChanged);
    // a change made by the dispatcher reaches an open SOS at once where the live connection works
    _changes = socket?.changes.listen((module) {
      if (active && (module == 'sos' || module == '*')) refresh();
      if (module == 'soscategory') loadKinds();
      if (module == 'feature' || module == '*') loadFeatures();
    });
    WidgetsBinding.instance.addObserver(this);
    _accountChanged();
    loadFeatures();
  }

  final SosService _service;
  final AuthController _auth;
  final Future<SosPlace> Function({required bool ask}) _locate;

  /// How often the position is sent while an SOS is open.
  final Duration every;

  StreamSubscription<String>? _changes;
  Timer? _timer;
  Future<void>? _looking;
  int? _account;
  bool _ticking = false;
  bool _gone = false;

  SosAlert? _alert;
  SosPlace? _place;
  String? _chosen; // the kind picked before sending
  ({String? kind})? _changing; // a kind on its way to the server
  SosFix _fix = SosFix.none;
  List<SosKind> _kinds = builtInSosKinds;
  bool _enabled = true;
  bool _busy = false;
  bool _offline = false;
  String? _error;

  /// The open SOS, or the one that was just closed; null when there is none.
  SosAlert? get alert => _alert;
  bool get active => _alert?.isActive ?? false;
  SosPlace? get place => _place;
  SosFix get fix => _fix;

  /// The kinds of help offered.
  List<SosKind> get kinds => _kinds;

  /// SOS is switched on for the app (the Superadmin can turn it off in Preference > Features).
  bool get enabled => _enabled;

  /// What the screens show: the SOS button while it is on, and also while one is still open, so it can be followed and cancelled.
  bool get visible => _enabled || active;

  /// Asks whether SOS is switched on. When the answer cannot be had the last one stays (first time: on).
  Future<void> loadFeatures() async {
    try {
      final on = await _service.enabled();
      if (on == _enabled) return;
      _enabled = on;
      _changed();
    } catch (_) {
      // no network, or a server from before the switch
    }
  }

  /// Asks for the city's list; what is already shown stays when it cannot be had.
  Future<void> loadKinds() async {
    if (_account == null) return;
    try {
      _kinds = await _service.kinds();
      // one picked before it was switched off is not sent
      if (_chosen != null && !_kinds.any((k) => k.code == _chosen)) {
        _chosen = null;
      }
      _changed();
    } catch (_) {
      // no network, or a server from before the list could be managed
    }
  }

  /// The kind of help: of the open SOS, or the one picked for the next.
  String? get category {
    if (!active) return _chosen;
    return _changing == null ? _alert!.category : _changing!.kind;
  }

  /// Forgets a kind picked earlier and never sent, so it cannot go out with a later SOS.
  void clearChoice() {
    if (_chosen == null) return;
    _chosen = null;
    _changed();
  }

  /// Picks the kind of help. With an SOS open it is sent to the dispatcher at once.
  Future<void> choose(String? kind) async {
    final open = _alert;
    if (open == null || !open.isActive) {
      _chosen = kind;
      _changed();
      return;
    }
    final mine = (kind: kind);
    _changing = mine;
    _error = null;
    _changed();
    try {
      final next = await _service.setCategory(open.id, kind);
      if (_alert?.id == open.id && active) _alert = next;
    } catch (_) {
      _error = tr('That did not reach the server. Try again.');
    } finally {
      // a later pick may be on its way: that one stays on screen
      if (identical(_changing, mine)) _changing = null;
      _changed();
    }
  }

  /// Being sent or cancelled.
  bool get busy => _busy;

  /// The last attempt to reach the server about the open SOS failed.
  bool get offline => _offline;
  String? get error => _error;

  void _accountChanged() {
    final id = _auth.isAuthenticated ? _auth.user!.id : null;
    if (id == _account) return;
    _account = id;
    _stop();
    _alert = null;
    _place = null;
    _chosen = null;
    _changing = null;
    _error = null;
    _offline = false;
    _changed();
    // an SOS still open from before the app was closed
    if (id != null) {
      refresh();
      loadKinds();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      loadFeatures();
      if (active) tick();
    }
  }

  /// Looks for the position ahead of time (when the SOS sheet opens), so it is ready by the time it is sent.
  Future<void> prepare({bool ask = true}) =>
      _looking ??= _look(ask).whenComplete(() {
        _looking = null;
      });

  Future<void> _look(bool ask) async {
    // "looking" only while nothing is known yet: a later look does not wipe what the screen already says
    if (_fix == SosFix.none && _place == null) _fix = SosFix.looking;
    if (ask) _error = null;
    _changed();
    try {
      _place = await _locate(ask: ask);
      _fix = SosFix.ready;
    } on NoFix catch (e) {
      _fix = e.fix;
      if (e.fix != SosFix.none) _place = null;
    } catch (_) {
      _fix = SosFix.none;
    }
    _changed();
  }

  SosPlace? get _fresh {
    final p = _place;
    if (p == null) return null;
    return DateTime.now().difference(p.at) < const Duration(minutes: 1)
        ? p
        : null;
  }

  /// Sends the SOS. It never waits long for a position: an SOS without one is far better than none, and the position
  /// follows as soon as the phone has it.
  Future<void> raise() async {
    if (_busy || _account == null) return;
    _busy = true;
    _error = null;
    _changed();
    try {
      if (_fresh == null) {
        await prepare().timeout(const Duration(seconds: 2), onTimeout: () {});
      }
      final sent = _fresh;
      _alert = await _service.raise(sent, category: _chosen);
      _chosen = null;
      _offline = false;
      _start();
      if (sent == null) unawaited(tick());
    } on ApiException catch (e) {
      if (e.data?['code'] == 'sos_disabled') {
        _enabled = false;
        _error = tr('SOS is turned off for now. Call 911 now.');
      } else {
        _error = e.statusCode == 429
            ? tr('Too many tries. Call 911 now.')
            : tr('Your SOS was not sent. Call 911 now.');
      }
    } catch (_) {
      _error = tr('Your SOS was not sent. Call 911 now.');
    } finally {
      _busy = false;
      _changed();
    }
  }

  Future<void> cancel() async {
    final open = _alert;
    if (_busy || open == null || !open.isActive) return;
    _busy = true;
    _error = null;
    _changed();
    try {
      _alert = await _service.cancel(open.id);
      _stop();
    } catch (_) {
      _error = tr('That did not reach the server. Try again.');
    } finally {
      _busy = false;
      _changed();
    }
  }

  /// Asks the server how the SOS stands.
  Future<void> refresh() async {
    final account = _account;
    if (account == null) return;
    try {
      final found = await _service.mine();
      if (account != _account) return; // signed out meanwhile
      _alert = found;
      _offline = false;
      active ? _start() : _stop();
      _changed();
    } catch (_) {
      // no network, or a server without SOS: what is on screen stays
    }
  }

  /// One turn while the SOS is open: send where the phone is, or else ask how the SOS stands.
  Future<void> tick() async {
    final open = _alert;
    if (_ticking || open == null || !open.isActive) return;
    _ticking = true;
    try {
      await prepare(ask: false);
      final p = _fresh;
      final next = p != null
          ? await _service.sendPlace(open.id, p)
          : await _service.mine();
      if (_alert?.id != open.id || !active) return; // cancelled meanwhile
      _alert = next ?? _alert;
      _offline = false;
      if (!active) _stop();
    } catch (_) {
      _offline = true;
    } finally {
      _ticking = false;
      _changed();
    }
  }

  void _start() => _timer ??= Timer.periodic(every, (_) => tick());

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  void _changed() {
    if (!_gone) notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    _stop();
    _changes?.cancel();
    _auth.removeListener(_accountChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
