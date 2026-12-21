import 'json_utils.dart';

/// A row from the backend `Notification` table, delivered over the socket as
/// `loadNotifications(count, list)` (see `utils/notifySocket.js`).
class AppNotification {
  AppNotification({
    required this.id,
    required this.content,
    required this.isRead,
    required this.createdAt,
    this.link,
  });

  final int id;
  final String content;
  final bool isRead;
  final DateTime? createdAt;

  /// What it is about, when the server says: "announcement:12".
  final String? link;

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: asInt(json['id']),
        content: asString(json['content']),
        isRead: asBool(json['isRead']),
        createdAt: asDate(json['createdAt']),
        link: asStringOrNull(json['link']),
      );
}
