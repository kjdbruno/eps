import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../models/directory_entry.dart';
import '../models/json_utils.dart';

class DirectoryService {
  DirectoryService(this._api);
  final ApiClient _api;

  static const _key = 'eps.directory';

  /// `GET /directory` — the offices and hotlines shown to citizens. What was last received is kept
  /// on the phone: the numbers must still be there when there is no signal for data.
  Future<List<DirectoryEntry>> list() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final res = await _api.get<Map<String, dynamic>>('/directory');
      final rows = asMapList(res.data?['data']);
      await prefs.setString(_key, jsonEncode(rows));
      return rows.map(DirectoryEntry.fromJson).toList();
    } catch (_) {
      final kept = prefs.getString(_key);
      if (kept == null) rethrow;
      return asMapList(jsonDecode(kept)).map(DirectoryEntry.fromJson).toList();
    }
  }
}
