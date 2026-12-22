import 'package:flutter/material.dart';

import '../../l10n/lang.dart';

/// How a weather code (the WMO one the forecast uses) is drawn and worded.
class WeatherLook {
  const WeatherLook(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

WeatherLook weatherLook(int code, {bool day = true}) {
  const sun = Color(0xFFF5A300);
  const cloud = Color(0xFF6F86A8);
  const rain = Color(0xFF2F7DD1);
  const storm = Color(0xFF5B4FC4);
  return switch (code) {
    0 => day
        ? WeatherLook(tr('Clear'), Icons.wb_sunny_rounded, sun)
        : WeatherLook(tr('Clear'), Icons.nights_stay_rounded, cloud),
    1 => day
        ? WeatherLook(tr('Mostly clear'), Icons.wb_sunny_rounded, sun)
        : WeatherLook(tr('Mostly clear'), Icons.nights_stay_rounded, cloud),
    2 => WeatherLook(tr('Partly cloudy'), Icons.wb_cloudy_rounded, cloud),
    3 => WeatherLook(tr('Overcast'), Icons.cloud_rounded, cloud),
    45 || 48 => WeatherLook(tr('Fog'), Icons.foggy, cloud),
    51 || 53 || 55 || 56 || 57 => WeatherLook(
        tr('Drizzle'),
        Icons.grain_rounded,
        rain,
      ),
    61 || 66 => WeatherLook(tr('Light rain'), Icons.water_drop_rounded, rain),
    63 || 67 => WeatherLook(tr('Rain'), Icons.water_drop_rounded, rain),
    65 => WeatherLook(tr('Heavy rain'), Icons.umbrella_rounded, rain),
    71 || 73 || 75 || 77 || 85 || 86 => WeatherLook(
        tr('Snow'),
        Icons.ac_unit_rounded,
        cloud,
      ),
    80 => WeatherLook(tr('Light showers'), Icons.grain_rounded, rain),
    81 => WeatherLook(tr('Showers'), Icons.grain_rounded, rain),
    82 => WeatherLook(tr('Heavy showers'), Icons.umbrella_rounded, rain),
    95 => WeatherLook(tr('Thunderstorm'), Icons.thunderstorm_rounded, storm),
    96 || 99 => WeatherLook(
        tr('Thunderstorm with hail'),
        Icons.thunderstorm_rounded,
        storm,
      ),
    _ => WeatherLook(tr('Cloudy'), Icons.cloud_rounded, cloud),
  };
}

/// "from the north-east": 8 points of the compass from degrees.
String compassWord(int degrees) {
  const words = [
    'north',
    'north-east',
    'east',
    'south-east',
    'south',
    'south-west',
    'west',
    'north-west',
  ];
  return tr(words[((degrees % 360) / 45).round() % 8]);
}

/// PAGASA's colours for Tropical Cyclone Wind Signals 1 to 5.
Color signalColor(int level) => switch (level) {
      1 => const Color(0xFF1E9BE0),
      2 => const Color(0xFFE6B800),
      3 => const Color(0xFFF08A00),
      4 => const Color(0xFFD7263D),
      5 => const Color(0xFF8E24AA),
      _ => const Color(0xFF2E9F5B),
    };

/// A label's ink on [signalColor]: dark on the yellow, white on the rest.
Color signalInk(int level) =>
    level == 2 ? const Color(0xFF3A2E00) : Colors.white;

/// The UV index in words.
String uvWord(double uv) {
  if (uv < 3) return tr('Low');
  if (uv < 6) return tr('Moderate');
  if (uv < 8) return tr('High');
  if (uv < 11) return tr('Very high');
  return tr('Extreme');
}

/// The air quality index (US scale) as a colour.
Color airColor(int? aqi) {
  if (aqi == null) return const Color(0xFF8493AC);
  if (aqi <= 50) return const Color(0xFF2E9F5B);
  if (aqi <= 100) return const Color(0xFFE6B800);
  if (aqi <= 150) return const Color(0xFFF08A00);
  if (aqi <= 200) return const Color(0xFFD7263D);
  if (aqi <= 300) return const Color(0xFF8E24AA);
  return const Color(0xFF7E0023);
}

String degrees(num v) => '${v.round()}°';
