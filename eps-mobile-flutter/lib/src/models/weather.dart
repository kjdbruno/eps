import 'json_utils.dart';

double? _d(Object? v) => v == null ? null : asDouble(v);
DateTime? _t(Object? v) => asDate(v);

/// The weather of a place, as the API puts it together (see eps-api-express-js/utils/weather.js).
class Weather {
  Weather({
    required this.latitude,
    required this.longitude,
    required this.isCity,
    required this.updatedAt,
    required this.current,
    required this.hourly,
    required this.daily,
    required this.air,
    required this.typhoon,
  });

  final double latitude;
  final double longitude;

  /// The position was not the phone's: it is the City's centre.
  final bool isCity;
  final DateTime? updatedAt;
  final CurrentWeather current;
  final List<HourWeather> hourly;
  final List<DayWeather> daily;
  final AirQuality? air;
  final Typhoon typhoon;

  DayWeather? get today => daily.isEmpty ? null : daily.first;

  factory Weather.fromJson(Map<String, dynamic> json) {
    final data = asMap(json['data']);
    final place = asMap(data['location']);
    return Weather(
      latitude: asDouble(place['lat']),
      longitude: asDouble(place['lon']),
      isCity: asBool(json['city']),
      updatedAt: _t(data['updatedAt']),
      current: CurrentWeather.fromJson(asMap(data['current'])),
      hourly: asMapList(data['hourly']).map(HourWeather.fromJson).toList(),
      daily: asMapList(data['daily']).map(DayWeather.fromJson).toList(),
      air: data['air'] == null ? null : AirQuality.fromJson(asMap(data['air'])),
      typhoon: Typhoon.fromJson(asMap(data['typhoon'])),
    );
  }
}

class CurrentWeather {
  CurrentWeather({
    required this.temp,
    required this.feelsLike,
    required this.humidity,
    required this.isDay,
    required this.code,
    required this.cloud,
    required this.pressure,
    required this.wind,
    required this.windDir,
    required this.gust,
    required this.rain,
    this.visibilityKm,
    this.uv,
    this.rainChance,
  });

  final double temp;
  final double feelsLike;
  final int humidity;
  final bool isDay;
  final int code;
  final int cloud;
  final double pressure;
  final double wind;
  final int windDir;
  final double gust;
  final double rain;
  final double? visibilityKm;
  final double? uv;
  final int? rainChance;

  factory CurrentWeather.fromJson(Map<String, dynamic> j) => CurrentWeather(
        temp: asDouble(j['temp']),
        feelsLike: asDouble(j['feelsLike']),
        humidity: asInt(j['humidity']),
        isDay: asBool(j['isDay']),
        code: asInt(j['code']),
        cloud: asInt(j['cloud']),
        pressure: asDouble(j['pressure']),
        wind: asDouble(j['wind']),
        windDir: asInt(j['windDir']),
        gust: asDouble(j['gust']),
        rain: asDouble(j['rain']),
        visibilityKm: _d(j['visibilityKm']),
        uv: _d(j['uv']),
        rainChance: j['rainChance'] == null ? null : asInt(j['rainChance']),
      );
}

class HourWeather {
  HourWeather({
    required this.time,
    required this.temp,
    required this.code,
    required this.isDay,
    required this.rainChance,
    required this.rain,
    required this.wind,
    required this.gust,
  });

  final DateTime? time;
  final double temp;
  final int code;
  final bool isDay;
  final int rainChance;
  final double rain;
  final double wind;
  final double gust;

  factory HourWeather.fromJson(Map<String, dynamic> j) => HourWeather(
        time: _t(j['time']),
        temp: asDouble(j['temp']),
        code: asInt(j['code']),
        isDay: asBool(j['isDay']),
        rainChance: asInt(j['rainChance']),
        rain: asDouble(j['rain']),
        wind: asDouble(j['wind']),
        gust: asDouble(j['gust']),
      );
}

class DayWeather {
  DayWeather({
    required this.date,
    required this.code,
    required this.max,
    required this.min,
    required this.rainChance,
    required this.rainSum,
    required this.windMax,
    required this.gustMax,
    required this.windDir,
    required this.uvMax,
    required this.sunrise,
    required this.sunset,
  });

  final DateTime? date;
  final int code;
  final double max;
  final double min;
  final int rainChance;
  final double rainSum;
  final double windMax;
  final double gustMax;
  final int windDir;
  final double uvMax;
  final DateTime? sunrise;
  final DateTime? sunset;

  factory DayWeather.fromJson(Map<String, dynamic> j) => DayWeather(
        date: _t(j['date']),
        code: asInt(j['code']),
        max: asDouble(j['max']),
        min: asDouble(j['min']),
        rainChance: asInt(j['rainChance']),
        rainSum: asDouble(j['rainSum']),
        windMax: asDouble(j['windMax']),
        gustMax: asDouble(j['gustMax']),
        windDir: asInt(j['windDir']),
        uvMax: asDouble(j['uvMax']),
        sunrise: _t(j['sunrise']),
        sunset: _t(j['sunset']),
      );
}

class AirQuality {
  AirQuality({
    required this.aqi,
    required this.label,
    this.pm25,
    this.pm10,
    this.ozone,
    this.no2,
    this.so2,
    this.co,
  });

  final int? aqi;
  final String? label;
  final double? pm25;
  final double? pm10;
  final double? ozone;
  final double? no2;
  final double? so2;
  final double? co;

  factory AirQuality.fromJson(Map<String, dynamic> j) => AirQuality(
        aqi: j['aqi'] == null ? null : asInt(j['aqi']),
        label: asStringOrNull(j['label']),
        pm25: _d(j['pm25']),
        pm10: _d(j['pm10']),
        ozone: _d(j['ozone']),
        no2: _d(j['no2']),
        so2: _d(j['so2']),
        co: _d(j['co']),
      );
}

/// Tropical cyclones now active near the Philippines, PAGASA's bulletin status, and the wind signal expected here.
class Typhoon {
  Typhoon({
    required this.officialStatus,
    required this.officialUrl,
    required this.cyclonesKnown,
    required this.cyclones,
    required this.signal,
  });

  /// 'none' (PAGASA says no active tropical cyclone in its area), 'active' (a bulletin is out) or 'unknown'.
  final String officialStatus;
  final String officialUrl;
  final bool cyclonesKnown;
  final List<Cyclone> cyclones;
  final WindSignal? signal;

  /// Something to warn about on the Home card.
  bool get active =>
      cyclones.isNotEmpty ||
      officialStatus == 'active' ||
      (signal?.level ?? 0) > 0;

  factory Typhoon.fromJson(Map<String, dynamic> j) {
    final official = asMap(j['official']);
    return Typhoon(
      officialStatus: asString(official['status'], fallback: 'unknown'),
      officialUrl: asString(
        official['url'],
        fallback:
            'https://bagong.pagasa.dost.gov.ph/tropical-cyclone/severe-weather-bulletin',
      ),
      cyclonesKnown: asBool(j['cyclonesKnown']),
      cyclones: asMapList(j['cyclones']).map(Cyclone.fromJson).toList(),
      signal:
          j['signal'] == null ? null : WindSignal.fromJson(asMap(j['signal'])),
    );
  }
}

class Cyclone {
  Cyclone({
    required this.name,
    required this.kind,
    required this.maxWindKmh,
    required this.alert,
    required this.distanceKm,
    required this.bearing,
    required this.affectsPhilippines,
    this.since,
  });

  final String name;
  final String kind;
  final int maxWindKmh;
  final String alert;
  final int distanceKm;

  /// Degrees, the way from here to the cyclone.
  final int bearing;
  final bool affectsPhilippines;
  final DateTime? since;

  factory Cyclone.fromJson(Map<String, dynamic> j) => Cyclone(
        name: asString(j['name']),
        kind: asString(j['kind'], fallback: 'Tropical cyclone'),
        maxWindKmh: asInt(j['maxWindKmh']),
        alert: asString(j['alert'], fallback: 'Green'),
        distanceKm: asInt(j['distanceKm']),
        bearing: asInt(j['bearing']),
        affectsPhilippines: asBool(j['affectsPhilippines']),
        since: _t(j['since']),
      );
}

/// PAGASA's Tropical Cyclone Wind Signal (1 to 5, 0 for none) as ESTIMATED from the forecast wind at this place.
class WindSignal {
  WindSignal({
    required this.level,
    required this.label,
    required this.wind,
    required this.words,
    required this.windKmh,
    required this.gustKmh,
    required this.at,
    required this.hours,
  });

  final int level;
  final String label;
  final String wind;
  final String words;
  final int windKmh;
  final int gustKmh;
  final DateTime? at;
  final int hours;

  factory WindSignal.fromJson(Map<String, dynamic> j) => WindSignal(
        level: asInt(j['level']),
        label: asString(j['label']),
        wind: asString(j['wind']),
        words: asString(j['words']),
        windKmh: asInt(j['windKmh']),
        gustKmh: asInt(j['gustKmh']),
        at: _t(j['at']),
        hours: asInt(j['hours'], fallback: 36),
      );
}
