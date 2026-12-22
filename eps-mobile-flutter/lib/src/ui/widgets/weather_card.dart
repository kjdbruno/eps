import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../l10n/lang.dart';
import '../../models/weather.dart';
import '../../state/weather_controller.dart';
import '../../theme/app_theme.dart';
import 'weather_look.dart';

/// The weather in a card on the Home page, under the announcements: now and today, and a coloured strip when a tropical
/// cyclone is about or a wind signal is expected here. Tapping it opens the Weather page.
class WeatherCard extends StatefulWidget {
  const WeatherCard({super.key});

  @override
  State<WeatherCard> createState() => _WeatherCardState();
}

class _WeatherCardState extends State<WeatherCard> {
  @override
  void initState() {
    super.initState();
    // after the first frame: asking the phone where it is must not hold the page up
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<WeatherController>().ensure();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<WeatherController>();
    final w = c.weather;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // the heading, like the one over the announcements
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 12, 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  tr('Weather'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => context.push('/weather'),
                child: Text(tr('Details')),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
          // the shadow belongs to the rounded shape outside, so it is rounded too
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.deep.withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: Material(
                color: Colors.white,
                child: InkWell(
                  onTap: () => context.push('/weather'),
                  child: w == null ? _empty(c) : _filled(w),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _empty(WeatherController c) {
    final failed = c.error != null && !c.loading;
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Icon(
            failed ? Icons.cloud_off_rounded : Icons.wb_cloudy_rounded,
            color: AppTheme.mute,
            size: 30,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              failed
                  ? tr('Weather is not available right now. Tap to try again.')
                  : tr('Loading the weather...'),
              style: const TextStyle(color: AppTheme.body, fontSize: 13.5),
            ),
          ),
          if (failed)
            IconButton(
              tooltip: tr('Refresh'),
              onPressed: () => context.read<WeatherController>().refresh(),
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
    );
  }

  Widget _filled(Weather w) {
    final now = w.current;
    final look = weatherLook(now.code, day: now.isDay);
    final today = w.today;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 14, 14),
          child: Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: look.color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(look.icon, size: 32, color: look.color),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          degrees(now.temp),
                          style: const TextStyle(
                            fontSize: 34,
                            height: 1,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            look.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      [
                        tr('Feels like {t}', {'t': degrees(now.feelsLike)}),
                        if (today != null)
                          '${tr('H')} ${degrees(today.max)}  ${tr('L')} ${degrees(today.min)}',
                        if (today != null)
                          tr('Rain {p}%', {'p': today.rainChance}),
                      ].join('  •  '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        color: AppTheme.body,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppTheme.mute),
            ],
          ),
        ),
        if (w.typhoon.active) _typhoonStrip(w),
      ],
    );
  }

  /// The warning under the weather: the cyclone nearest, and the wind signal expected here.
  Widget _typhoonStrip(Weather w) {
    final t = w.typhoon;
    final level = t.signal?.level ?? 0;
    final color = level > 0 ? signalColor(level) : const Color(0xFFF08A00);
    final ink = level > 0 ? signalInk(level) : Colors.white;
    final near = t.cyclones.isEmpty ? null : t.cyclones.first;
    final headline = near != null
        ? tr(
            '{kind} {name}: {km} km {dir} of you',
            {
              'kind': tr(near.kind),
              'name': near.name,
              'km': near.distanceKm,
              'dir': compassWord(near.bearing),
            },
          )
        : tr('PAGASA has a tropical cyclone bulletin out.');
    final signal = level > 0
        ? tr(
            'Estimated {signal} here: wind up to {kmh} km/h',
            {
              'signal': tr(t.signal!.label),
              'kmh': t.signal!.windKmh,
            },
          )
        : tr('No wind signal is expected here for now.');
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 11, 16, 12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      child: Row(
        children: [
          Icon(Icons.cyclone_rounded, color: ink, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  headline,
                  style: TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  signal,
                  style: TextStyle(
                    color: ink.withValues(alpha: 0.92),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
