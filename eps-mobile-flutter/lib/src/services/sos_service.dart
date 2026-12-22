import '../api/api_client.dart';
import '../models/json_utils.dart';
import '../models/sos_alert.dart';

class SosService {
  SosService(this._api);
  final ApiClient _api;

  SosAlert _alert(Object? body) =>
      SosAlert.fromJson(asMap(asMap(body)['data']));

  /// `POST /sos` — raising it again while one is open returns that one.
  Future<SosAlert> raise(SosPlace? place, {String? category}) async {
    final res = await _api.post<Object>(
      '/sos',
      body: {
        ...?place?.toJson(),
        if (category != null) 'category': category,
      },
    );
    return _alert(res.data);
  }

  /// `POST /sos/:id/category` — picked or changed after it was sent; null takes it back.
  Future<SosAlert> setCategory(int id, String? category) async {
    final res = await _api
        .post<Object>('/sos/$id/category', body: {'category': category});
    return _alert(res.data);
  }

  /// `GET /features` — is SOS switched on? (the Superadmin can switch it off for the app). A server without the switch means on.
  Future<bool> enabled() async {
    final res = await _api.get<Object>('/features');
    return asMap(asMap(res.data)['data'])['sos'] != false;
  }

  /// `GET /sos/categories` — the kinds of help offered now.
  Future<List<SosKind>> kinds() async {
    final res = await _api.get<Object>('/sos/categories');
    final data = asMap(res.data)['data'] as List;
    return [for (final row in data) SosKind.fromJson(asMap(row))];
  }

  /// `GET /sos/history` — the citizen's own, newest first.
  Future<List<SosAlert>> history() async {
    final res = await _api.get<Object>('/sos/history');
    final data = asMap(res.data)['data'] as List? ?? const [];
    return [for (final row in data) SosAlert.fromJson(asMap(row))];
  }

  /// `GET /sos/mine` — the open one, or one closed in the last half hour, or nothing.
  Future<SosAlert?> mine() async {
    final res = await _api.get<Object>('/sos/mine');
    final data = asMap(res.data)['data'];
    return data == null ? null : SosAlert.fromJson(asMap(data));
  }

  Future<SosAlert> sendPlace(int id, SosPlace place) async {
    final res =
        await _api.post<Object>('/sos/$id/location', body: place.toJson());
    return _alert(res.data);
  }

  Future<SosAlert> cancel(int id) async {
    final res = await _api.post<Object>('/sos/$id/cancel');
    return _alert(res.data);
  }
}
