import 'package:flutter/foundation.dart';

import '../api/api_exception.dart';
import '../l10n/lang.dart';
import '../models/weather.dart';
import '../services/weather_service.dart';
import 'sos_controller.dart' show NoFix, SosFix, locateDevice;

/// The weather for the Home card and the Weather page: where the phone is when it may be asked, the City's centre when not.
/// Kept for ten minutes, so opening the page after the card costs nothing.
class WeatherController extends ChangeNotifier {
  WeatherController(this._service);

  final WeatherService _service;

  static const _fresh = Duration(minutes: 10);

  Weather? weather;
  bool loading = false;
  String? error;

  /// Why the phone's own position was not used, when it was not.
  SosFix? noFix;
  DateTime? _loadedAt;

  /// Loads when there is nothing yet, or what there is has gone stale.
  Future<void> ensure() async {
    final at = _loadedAt;
    if (weather != null &&
        at != null &&
        DateTime.now().difference(at) < _fresh) {
      return;
    }
    if (loading) return;
    await refresh();
  }

  /// Loads again. With [ask] the phone's permission to know where it is gets asked for.
  Future<void> refresh({bool ask = false}) async {
    loading = true;
    error = null;
    notifyListeners();
    double? lat;
    double? lon;
    try {
      final here = await locateDevice(ask: ask);
      lat = here.latitude;
      lon = here.longitude;
      noFix = null;
    } on NoFix catch (e) {
      noFix = e.fix;
    } catch (_) {
      noFix = SosFix.none;
    }
    try {
      weather = await _service.load(latitude: lat, longitude: lon);
      _loadedAt = DateTime.now();
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = tr('The weather could not be loaded right now.');
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}
