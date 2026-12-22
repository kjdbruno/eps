import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/lang.dart';
import '../../models/weather.dart';
import '../../state/auth_controller.dart';
import '../../state/sos_controller.dart' show SosFix;
import '../../state/weather_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/app_snack.dart';
import '../widgets/eps_loader.dart';
import '../widgets/eps_ui.dart' show ErrorBox;
import '../widgets/feed_page.dart' show HeaderWords, kListBackground;
import '../widgets/weather_look.dart';

/// The weather in full: now, the tropical cyclone and wind signal, the next hours, the week, the air and the sun.
/// Open to everyone, signed in or not.
class WeatherScreen extends StatefulWidget {
  const WeatherScreen({super.key});

  @override
  State<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends State<WeatherScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<WeatherController>().ensure();
    });
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(
        context.read<AuthController>().isAuthenticated ? '/home' : '/',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<WeatherController>();
    final w = c.weather;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: kListBackground,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _header(c),
              Expanded(
                child: EpsRefresh(
                  onRefresh: () => c.refresh(),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      14,
                      14,
                      14,
                      28 + MediaQuery.viewPaddingOf(context).bottom,
                    ),
                    children: [
                      if (w == null && c.loading)
                        const Padding(
                          padding: EdgeInsets.only(top: 70),
                          child: EpsLoader(),
                        )
                      else if (w == null)
                        ..._failed(c)
                      else
                        ..._body(c, w),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(WeatherController c) {
    final w = c.weather;
    final place = w == null
        ? tr('Finding the weather...')
        : (w.isCity
            ? tr('San Fernando City, La Union')
            : tr(
                'Your location ({lat}, {lon})',
                {
                  'lat': w.latitude.toStringAsFixed(2),
                  'lon': w.longitude.toStringAsFixed(2),
                },
              ));
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(14, 8, 14, 0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.primary, AppTheme.deep],
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconButton(
            tooltip: tr('Back'),
            color: Colors.white,
            padding: EdgeInsets.zero,
            alignment: Alignment.centerLeft,
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _back,
          ),
          HeaderWords(tr('Weather'), place),
        ],
      ),
    );
  }

  List<Widget> _failed(WeatherController c) => [
        const SizedBox(height: 40),
        Icon(Icons.cloud_off_rounded, size: 44, color: AppTheme.mute),
        const SizedBox(height: 10),
        ErrorBox(c.error ?? tr('The weather could not be loaded right now.')),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => c.refresh(),
          child: Text(tr('Try again')),
        ),
      ];

  List<Widget> _body(WeatherController c, Weather w) {
    return [
      if (w.isCity && c.noFix != null) _locationNote(c),
      _now(w),
      const SizedBox(height: 14),
      _typhoon(w.typhoon),
      const SizedBox(height: 14),
      _details(w),
      const SizedBox(height: 14),
      _hours(w),
      const SizedBox(height: 14),
      _week(w),
      if (w.air != null) ...[const SizedBox(height: 14), _air(w.air!)],
      if (w.today != null) ...[const SizedBox(height: 14), _sun(w.today!)],
      const SizedBox(height: 18),
      _sources(w),
    ];
  }

  // -------------------------------------------------------------------------------- pieces

  Widget _card({
    required String title,
    required IconData icon,
    required Widget child,
    Color? color,
    Widget? trailing,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: color ?? AppTheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _locationNote(WeatherController c) {
    final off = c.noFix == SosFix.off;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF6E0),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF3DC9B)),
      ),
      child: Row(
        children: [
          const Icon(Icons.location_off_outlined, color: Color(0xFF6B4E00)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              off
                  ? tr(
                      'Location is turned off on this phone, so this is the weather of San Fernando City.',
                    )
                  : tr(
                      'This is the weather of San Fernando City. Allow location to see the weather where you are.',
                    ),
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: Color(0xFF6B4E00),
              ),
            ),
          ),
          if (!off)
            TextButton(
              onPressed: () => c.refresh(ask: true),
              child: Text(tr('Use my location')),
            ),
        ],
      ),
    );
  }

  Widget _now(Weather w) {
    final n = w.current;
    final look = weatherLook(n.code, day: n.isDay);
    final today = w.today;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: look.color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(look.icon, size: 46, color: look.color),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      degrees(n.temp),
                      style: const TextStyle(
                        fontSize: 50,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      look.label,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    Text(
                      tr('Feels like {t}', {'t': degrees(n.feelsLike)}),
                      style: const TextStyle(color: AppTheme.body),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (today != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                _mini(
                  Icons.arrow_upward_rounded,
                  tr('High'),
                  degrees(today.max),
                ),
                _mini(
                  Icons.arrow_downward_rounded,
                  tr('Low'),
                  degrees(today.min),
                ),
                _mini(
                  Icons.water_drop_outlined,
                  tr('Rain'),
                  '${today.rainChance}%',
                ),
                _mini(Icons.air_rounded, tr('Wind'), '${n.wind.round()} km/h'),
              ],
            ),
          ],
          if (w.updatedAt != null) ...[
            const SizedBox(height: 12),
            Text(
              tr('Updated {t}', {
                't': DateFormat.jm().format(w.updatedAt!.toLocal()),
              }),
              style: const TextStyle(fontSize: 11.5, color: AppTheme.mute),
            ),
          ],
        ],
      ),
    );
  }

  Widget _mini(IconData icon, String label, String value) => Expanded(
        child: Column(
          children: [
            Icon(icon, size: 19, color: AppTheme.primary),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
            Text(
              label,
              style: const TextStyle(fontSize: 11.5, color: AppTheme.mute),
            ),
          ],
        ),
      );

  // -------------------------------------------------------------------------------- typhoon

  Widget _typhoon(Typhoon t) {
    final level = t.signal?.level ?? 0;
    final tint = t.active
        ? (level > 0 ? signalColor(level) : const Color(0xFFF08A00))
        : const Color(0xFF2E9F5B);
    return _card(
      title: tr('Typhoon and wind signal'),
      icon: Icons.cyclone_rounded,
      color: tint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // what PAGASA says
          _line(
            switch (t.officialStatus) {
              'none' => Icons.verified_outlined,
              'active' => Icons.campaign_rounded,
              _ => Icons.help_outline_rounded,
            },
            switch (t.officialStatus) {
              'none' => tr(
                  'PAGASA: no active tropical cyclone within the Philippine Area of Responsibility.',
                ),
              'active' => tr(
                  'PAGASA has a tropical cyclone bulletin out. Read it for the official wind signals.',
                ),
              _ => tr('PAGASA could not be checked right now.'),
            },
            tint: t.officialStatus == 'active' ? tint : null,
          ),
          if (!t.cyclonesKnown)
            _line(
              Icons.cloud_off_rounded,
              tr('The cyclone tracker could not be reached right now.'),
            ),
          for (final cy in t.cyclones) ...[
            const SizedBox(height: 10),
            _cyclone(cy),
          ],
          const SizedBox(height: 12),
          if (t.signal != null)
            _signal(t.signal!)
          else
            _line(
              Icons.check_circle_outline_rounded,
              tr('No tropical cyclone is near enough to bring a wind signal here.'),
              tint: const Color(0xFF2E9F5B),
            ),
          const SizedBox(height: 12),
          _legend(level),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _openBulletin(t.officialUrl),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: Text(tr('PAGASA bulletin')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _line(IconData icon, String text, {Color? tint}) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: tint ?? AppTheme.mute),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: AppTheme.body,
              ),
            ),
          ),
        ],
      );

  Widget _cyclone(Cyclone cy) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.accent,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.line),
      ),
      child: Row(
        children: [
          const Icon(Icons.cyclone_rounded, color: Color(0xFFD7263D)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${tr(cy.kind)} ${cy.name}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    tr(
                      '{km} km {dir} of you',
                      {'km': cy.distanceKm, 'dir': compassWord(cy.bearing)},
                    ),
                    tr('Winds up to {kmh} km/h', {'kmh': cy.maxWindKmh}),
                    if (cy.affectsPhilippines) tr('Affects the Philippines'),
                  ].join('  •  '),
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: AppTheme.body,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _signal(WindSignal s) {
    final color = signalColor(s.level);
    final ink = signalInk(s.level);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: s.level == 0 ? 0.1 : 1),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.level == 0
                ? tr('No wind signal expected here')
                : tr('Estimated {signal} here', {'signal': tr(s.label)}),
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: s.level == 0 ? AppTheme.ink : ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            tr(s.words),
            style: TextStyle(
              fontSize: 13.5,
              color: s.level == 0 ? AppTheme.body : ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            tr(
              'Strongest wind expected in the next {h} hours: {kmh} km/h (gusts {gust} km/h){when}.',
              {
                'h': s.hours,
                'kmh': s.windKmh,
                'gust': s.gustKmh,
                'when': s.at == null
                    ? ''
                    : ', ${DateFormat('EEE h a').format(s.at!)}',
              },
            ),
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color:
                  (s.level == 0 ? AppTheme.body : ink).withValues(alpha: 0.95),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            tr('This is an estimate from the forecast wind at your position, using PAGASA\'s wind ranges. The official signal for your area is in PAGASA\'s bulletin: follow that, and your barangay and the City\'s instructions.'),
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              fontStyle: FontStyle.italic,
              color:
                  (s.level == 0 ? AppTheme.mute : ink).withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }

  /// The five wind signals and what each means, the one expected here picked out.
  Widget _legend(int level) {
    const rows = [
      (1, '39–61 km/h', 'Strong winds'),
      (2, '62–88 km/h', 'Gale-force winds'),
      (3, '89–117 km/h', 'Storm-force winds'),
      (4, '118–184 km/h', 'Typhoon-force winds'),
      (5, '185 km/h or more', 'Catastrophic winds'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('PAGASA wind signals'),
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AppTheme.mute,
          ),
        ),
        const SizedBox(height: 6),
        for (final (n, range, words) in rows)
          Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: level == n
                  ? signalColor(n).withValues(alpha: 0.14)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: level == n ? Border.all(color: signalColor(n)) : null,
            ),
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: signalColor(n),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$n',
                    style: TextStyle(
                      color: signalInk(n),
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tr(words),
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.ink,
                    ),
                  ),
                ),
                Text(
                  tr(range),
                  style: const TextStyle(fontSize: 12.5, color: AppTheme.body),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _openBulletin(String url) async {
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    if (opened || !mounted) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) showSnack(context, tr('Link copied: {url}', {'url': url}));
  }

  // -------------------------------------------------------------------------------- details

  Widget _details(Weather w) {
    final n = w.current;
    final uv = n.uv;
    final stats = <(IconData, String, String, String?)>[
      (Icons.thermostat_rounded, tr('Feels like'), degrees(n.feelsLike), null),
      (Icons.water_drop_outlined, tr('Humidity'), '${n.humidity}%', null),
      (
        Icons.air_rounded,
        tr('Wind'),
        '${n.wind.round()} km/h',
        tr(
          'from the {dir}, gusts {g} km/h',
          {'dir': compassWord(n.windDir), 'g': n.gust.round()},
        ),
      ),
      (
        Icons.speed_rounded,
        tr('Pressure'),
        '${n.pressure.round()} hPa',
        null,
      ),
      (
        Icons.visibility_outlined,
        tr('Visibility'),
        n.visibilityKm == null
            ? '—'
            : '${n.visibilityKm!.toStringAsFixed(1)} km',
        null,
      ),
      (
        Icons.wb_sunny_outlined,
        tr('UV index'),
        uv == null ? '—' : uv.toStringAsFixed(1),
        uv == null ? null : uvWord(uv),
      ),
      (Icons.cloud_outlined, tr('Cloud cover'), '${n.cloud}%', null),
      (
        Icons.umbrella_outlined,
        tr('Rain'),
        n.rainChance == null ? '—' : '${n.rainChance}%',
        tr('{mm} mm this hour', {'mm': n.rain.toStringAsFixed(1)}),
      ),
    ];
    return _card(
      title: tr('Right now'),
      icon: Icons.thermostat_rounded,
      child: LayoutBuilder(
        builder: (context, box) {
          final width = (box.maxWidth - 10) / 2;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (icon, label, value, note) in stats)
                SizedBox(
                  width: width,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.accent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(icon, size: 16, color: AppTheme.primary),
                            const SizedBox(width: 6),
                            Text(
                              label,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.body,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          value,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink,
                          ),
                        ),
                        if (note != null)
                          Text(
                            note,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.mute,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _hours(Weather w) {
    final hours = w.hourly.take(25).toList();
    return _card(
      title: tr('Next 24 hours'),
      icon: Icons.schedule_rounded,
      child: SizedBox(
        height: 128,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: hours.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final h = hours[i];
            final look = weatherLook(h.code, day: h.isDay);
            return Container(
              width: 64,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: i == 0
                    ? AppTheme.primary.withValues(alpha: 0.08)
                    : AppTheme.accent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    i == 0
                        ? tr('Now')
                        : (h.time == null
                            ? ''
                            : DateFormat.j().format(h.time!)),
                    style: const TextStyle(fontSize: 12, color: AppTheme.body),
                  ),
                  Icon(look.icon, size: 24, color: look.color),
                  Text(
                    degrees(h.temp),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppTheme.ink,
                    ),
                  ),
                  Text(
                    '${h.rainChance}%',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: h.rainChance >= 50
                          ? const Color(0xFF2F7DD1)
                          : AppTheme.mute,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _week(Weather w) {
    final lows = w.daily.map((d) => d.min);
    final highs = w.daily.map((d) => d.max);
    final lo = lows.reduce((a, b) => a < b ? a : b);
    final hi = highs.reduce((a, b) => a > b ? a : b);
    final span = (hi - lo).clamp(1, 100).toDouble();
    return _card(
      title: tr('Next 7 days'),
      icon: Icons.calendar_month_rounded,
      child: Column(
        children: [
          for (var i = 0; i < w.daily.length; i++) ...[
            if (i > 0) const Divider(height: 18, color: Color(0xFFEEF2F8)),
            _day(w.daily[i], i == 0, lo, span),
          ],
        ],
      ),
    );
  }

  Widget _day(DayWeather d, bool today, double lo, double span) {
    final look = weatherLook(d.code);
    final name = today
        ? tr('Today')
        : (d.date == null ? '' : DateFormat('EEE, MMM d').format(d.date!));
    final left = ((d.min - lo) / span).clamp(0.0, 1.0);
    final right = ((d.max - lo) / span).clamp(0.0, 1.0);
    return Column(
      children: [
        Row(
          children: [
            SizedBox(
              width: 92,
              child: Text(
                name,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
            ),
            Icon(look.icon, size: 22, color: look.color),
            const SizedBox(width: 6),
            SizedBox(
              width: 40,
              child: Text(
                '${d.rainChance}%',
                style: TextStyle(
                  fontSize: 12,
                  color: d.rainChance >= 50
                      ? const Color(0xFF2F7DD1)
                      : AppTheme.mute,
                ),
              ),
            ),
            Text(
              degrees(d.min),
              style: const TextStyle(color: AppTheme.body),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => Stack(
                  children: [
                    Container(
                      height: 5,
                      decoration: BoxDecoration(
                        color: AppTheme.line,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    Positioned(
                      left: box.maxWidth * left,
                      width: (box.maxWidth * (right - left))
                          .clamp(6, box.maxWidth),
                      child: Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5A300),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              degrees(d.max),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 92),
            child: Text(
              [
                look.label,
                tr('Wind {w} km/h', {'w': d.windMax.round()}),
                tr('Gusts {g}', {'g': d.gustMax.round()}),
                tr('Rain {mm} mm', {'mm': d.rainSum.toStringAsFixed(1)}),
                'UV ${d.uvMax.round()}',
              ].join('  •  '),
              style: const TextStyle(fontSize: 11.5, color: AppTheme.mute),
            ),
          ),
        ),
      ],
    );
  }

  Widget _air(AirQuality a) {
    final color = airColor(a.aqi);
    final pollutants = <(String, double?, String)>[
      ('PM2.5', a.pm25, 'µg/m³'),
      ('PM10', a.pm10, 'µg/m³'),
      ('O₃', a.ozone, 'µg/m³'),
      ('NO₂', a.no2, 'µg/m³'),
      ('SO₂', a.so2, 'µg/m³'),
      ('CO', a.co, 'µg/m³'),
    ];
    return _card(
      title: tr('Air quality'),
      icon: Icons.masks_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: Text(
                  a.aqi == null ? '—' : '${a.aqi}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(a.label ?? 'Not available'),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                      ),
                    ),
                    Text(
                      tr('Air quality index (US scale)'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.body,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (name, value, unit) in pollutants)
                if (value != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.accent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$name  ${value.toStringAsFixed(value < 10 ? 1 : 0)} $unit',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sun(DayWeather d) {
    String t(DateTime? v) => v == null ? '—' : DateFormat.jm().format(v);
    final length = (d.sunrise != null && d.sunset != null)
        ? d.sunset!.difference(d.sunrise!)
        : null;
    return _card(
      title: tr('Sun'),
      icon: Icons.wb_twilight_rounded,
      child: Row(
        children: [
          _mini(Icons.wb_sunny_outlined, tr('Sunrise'), t(d.sunrise)),
          _mini(Icons.nights_stay_outlined, tr('Sunset'), t(d.sunset)),
          _mini(
            Icons.timelapse_rounded,
            tr('Daylight'),
            length == null
                ? '—'
                : '${length.inHours} h ${length.inMinutes % 60} m',
          ),
        ],
      ),
    );
  }

  Widget _sources(Weather w) => Text(
        tr('Forecast and air quality: Open-Meteo. Tropical cyclones: GDACS. Warnings and wind signals: PAGASA is the official source. Your position is rounded to about 10 km before it is used, and is not kept.'),
        textAlign: TextAlign.center,
        style:
            const TextStyle(fontSize: 11.5, height: 1.45, color: AppTheme.mute),
      );
}
