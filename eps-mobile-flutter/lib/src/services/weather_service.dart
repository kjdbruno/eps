import '../api/api_client.dart';
import '../models/json_utils.dart';
import '../models/weather.dart';

class WeatherService {
  WeatherService(this._api);
  final ApiClient _api;

  /// `GET /weather` — the weather of a position, or of the City's centre when there is none.
  Future<Weather> load({double? latitude, double? longitude}) async {
    final res = await _api.get<Map<String, dynamic>>(
      '/weather',
      query: {
        if (latitude != null && longitude != null) ...{
          'lat': latitude.toStringAsFixed(2),
          'lon': longitude.toStringAsFixed(2),
        },
      },
    );
    return Weather.fromJson(asMap(res.data));
  }
}
