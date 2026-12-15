import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../config/app_config.dart';
import '../models/app_notification.dart';

/// Socket.IO lifecycle, mirroring `src/boot/socket.js`:
///  - connect only while authenticated, `emit('authenticate' | 'register', { token })`
///  - server pushes `loadNotifications(count, list)` to the user's own sockets
///  - server pushes `force_logout` when the JWT dies — we surface that as a callback
class SocketService {
  SocketService({this.checkEvery = const Duration(seconds: 30)});

  io.Socket? _socket;

  /// The city's gateway does not pass WebSockets, and on a phone this library has no other way to connect. While the
  /// connection is down, [onCheck] is asked every [checkEvery] for what the server would have pushed.
  final Duration checkEvery;
  Future<void> Function()? onCheck;
  Timer? _timer;
  Timer? _firstCheck;

  void Function(int count, List<AppNotification> items)? onNotifications;
  void Function(String reason)? onForceLogout;

  final _changes = StreamController<String>.broadcast();

  /// The module whose data just changed ('discussion', 'poll', 'complaint'...), or '*' after the connection came
  /// back (anything may have changed meanwhile). The message carries no data: a screen that shows that module
  /// simply loads it again.
  Stream<String> get changes => _changes.stream;

  bool get isConnected => _socket?.connected ?? false;

  void connect(String token) {
    disconnect();

    final socket = io.io(
      AppConfig.socketUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .setReconnectionAttempts(5)
          .setReconnectionDelay(2000)
          .build(),
    );

    socket.onConnect((_) {
      socket.emit('authenticate', {'token': token});
      socket.emit('register', {'token': token});
    });

    socket.on('loadNotifications', (data) {
      // Server emits `emit('loadNotifications', count, list)` — the Dart client
      // delivers a multi-arg emit as a List.
      int count = 0;
      List<AppNotification> items = const [];
      if (data is List) {
        if (data.isNotEmpty) count = _asInt(data[0]);
        if (data.length > 1 && data[1] is List) {
          items = (data[1] as List)
              .whereType<Map>()
              .map((m) => AppNotification.fromJson(m.cast<String, dynamic>()))
              .toList();
        }
      } else {
        count = _asInt(data);
      }
      onNotifications?.call(count, items);
    });

    socket.on('data:changed', (data) {
      final module = data is Map ? data['module']?.toString() : null;
      if (module != null && module.isNotEmpty) _changes.add(module);
    });
    // feedback has always had its own event
    socket.on('complaints:changed', (_) => _changes.add('complaint'));
    socket.onReconnect((_) => _changes.add('*'));

    socket.on('force_logout', (data) {
      final reason =
          data is Map ? (data['reason']?.toString() ?? 'unknown') : 'unknown';
      onForceLogout?.call(reason);
    });

    socket.connect();
    _socket = socket;
    _firstCheck = Timer(const Duration(seconds: 5), checkWhenNotLive);
    _timer = Timer.periodic(checkEvery, (_) => checkWhenNotLive());
  }

  /// One turn of the fallback: nothing while the live connection works or the app is in the background.
  @visibleForTesting
  Future<void> checkWhenNotLive() async {
    if (isConnected) return;
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) return;
    try {
      await onCheck?.call();
      _changes.add('*'); // the open screens load again, quietly
    } catch (_) {
      // no network just now: the next turn tries again
    }
  }

  void markNotificationsRead(int userId) {
    _socket?.emit('readNotification', {'id': userId});
  }

  void disconnect() {
    _firstCheck?.cancel();
    _timer?.cancel();
    _socket?.dispose();
    _socket = null;
  }

  static int _asInt(Object? v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse('$v') ?? 0;
  }
}
