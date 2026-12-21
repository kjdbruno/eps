import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../models/announcement.dart';
import '../models/json_utils.dart';

class AnnouncementService {
  AnnouncementService(this._api);
  final ApiClient _api;

  /// The last one hearted or unhearted, so that every list showing it follows.
  final changed = ValueNotifier<Announcement?>(null);

  /// `GET /announcement` — the published ones, newest first.
  Future<List<Announcement>> list({int limit = 50}) async {
    final res = await _api.get<Map<String, dynamic>>(
      '/announcement',
      query: {'limit': limit},
    );
    return asMapList(res.data?['data']).map(Announcement.fromJson).toList();
  }

  /// `GET /announcement/:id`.
  Future<Announcement> detail(int id) async {
    final res = await _api.get<Map<String, dynamic>>('/announcement/$id');
    return Announcement.fromJson(asMap(res.data));
  }

  /// `POST /announcement/:id/like` — hearts it, or takes the heart back.
  Future<Announcement> toggleLike(Announcement item) async {
    final res =
        await _api.post<Map<String, dynamic>>('/announcement/${item.id}/like');
    final next = item.withLike(
      asBool(res.data?['liked']),
      asInt(res.data?['likeCount']),
    );
    changed.value = next;
    return next;
  }
}

/// An announcement whose push notification was tapped, waiting for the home screen to open it.
final pendingAnnouncement = ValueNotifier<int?>(null);
