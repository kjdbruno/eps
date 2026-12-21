import 'json_utils.dart';

/// A news item or notice from City Hall (`GET /announcement`).
class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    this.place,
    this.eventDate,
    this.image,
    this.createdAt,
    this.likeCount = 0,
    this.liked = false,
  });

  final int id;
  final String title;
  final String body;

  /// news, advisory, event or program.
  final String category;
  final String? place;

  /// The day it happens, when it is about a day.
  final DateTime? eventDate;

  /// A path under `/uploads`, or null when there is no photo.
  final String? image;
  final DateTime? createdAt;
  final int likeCount;
  final bool liked;

  String get kind => switch (category) {
        'advisory' => 'Advisory',
        'event' => 'Event',
        'program' => 'Program',
        _ => 'News',
      };

  Announcement withLike(bool liked, int likeCount) => Announcement(
        id: id,
        title: title,
        body: body,
        category: category,
        place: place,
        eventDate: eventDate,
        image: image,
        createdAt: createdAt,
        likeCount: likeCount,
        liked: liked,
      );

  factory Announcement.fromJson(Map<String, dynamic> json) => Announcement(
        id: asInt(json['id']),
        title: asString(json['title']),
        body: asString(json['body']),
        category: asString(json['category'], fallback: 'news'),
        place: asStringOrNull(json['place']),
        eventDate: asDate(json['eventDate']),
        image: asStringOrNull(json['image']),
        createdAt: asDate(json['createdAt']),
        likeCount: asInt(json['likeCount']),
        liked: asBool(json['liked']),
      );

  /// The announcement a notification or push points to ("announcement:12"), or null.
  static int? idFromLink(Object? link) {
    final match = RegExp(r'^announcement:(\d+)$').firstMatch('${link ?? ''}');
    return match == null ? null : int.parse(match.group(1)!);
  }
}
