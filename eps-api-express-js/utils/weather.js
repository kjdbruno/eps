// The weather of a place for the apps' Weather page, put together from free public sources, and kept for a few minutes so a crowd
// opening the page costs them a handful of requests, not one each:
//
//   - the forecast and the air quality: Open-Meteo (open-meteo.com), no key needed
//   - the tropical cyclones now active: GDACS (gdacs.org), the UN / European Commission alert system
//   - whether PAGASA has a tropical cyclone bulletin out: the words on its bulletin page (its bulletins are PDFs, so the wind signal
//     of each place cannot be read from it)
//
// Because PAGASA's own signal per place cannot be read by a program, the "signal" given for a place while a cyclone is active is an
// ESTIMATE from the forecast wind at that place, using PAGASA's wind ranges, and says so. The official one is in PAGASA's bulletin.
//
// Only the position, rounded to about 10 km, goes to the weather source: nothing that says who asked.

const FORECAST = 'https://api.open-meteo.com/v1/forecast';
const AIR = 'https://air-quality-api.open-meteo.com/v1/air-quality';
const GDACS = 'https://www.gdacs.org/gdacsapi/api/events/geteventlist/SEARCH';
const PAGASA_PAGE = 'https://bagong.pagasa.dost.gov.ph/tropical-cyclone/severe-weather-bulletin';
const PAGASA_BULLETIN = 'https://bagong.pagasa.dost.gov.ph/tropical-cyclone/severe-weather-bulletin';

const PLACE_TTL = 10 * 60 * 1000;
const CYCLONE_TTL = 15 * 60 * 1000;
const MAX_PLACES = 300;

const places = new Map();   // 'lat,lon' -> { at, data }
const pending = new Map();  // 'lat,lon' -> promise of the same request already on its way
const shared = { cyclones: null, pagasa: null };

const get = async (url, kind, ms = 9000) => {
    const res = await fetch(url, { signal: AbortSignal.timeout(ms), headers: { 'User-Agent': 'EPS-CityHall/1.0', Accept: kind } });
    if (!res.ok) throw new Error(`${res.status} from ${new URL(url).host}`);
    return kind === 'text/html' ? res.text() : res.json();
};

const round1 = (n) => Math.round(n * 10) / 10;
const rad = (d) => (d * Math.PI) / 180;

const distanceKm = (lat1, lon1, lat2, lon2) => {
    const a = Math.sin(rad(lat2 - lat1) / 2) ** 2 + Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * Math.sin(rad(lon2 - lon1) / 2) ** 2;
    return Math.round(6371 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a)));
};
const bearingDeg = (lat1, lon1, lat2, lon2) => {
    const y = Math.sin(rad(lon2 - lon1)) * Math.cos(rad(lat2));
    const x = Math.cos(rad(lat1)) * Math.sin(rad(lat2)) - Math.sin(rad(lat1)) * Math.cos(rad(lat2)) * Math.cos(rad(lon2 - lon1));
    return Math.round(((Math.atan2(y, x) * 180) / Math.PI + 360) % 360);
};

// ---- PAGASA's Tropical Cyclone Wind Signals, by the wind expected (km/h, 10-minute mean at 10 m) ----
const SIGNALS = [
    { level: 5, from: 185, label: 'Signal No. 5', wind: '185 km/h or more', words: 'Catastrophic: extreme or total damage' },
    { level: 4, from: 118, label: 'Signal No. 4', wind: '118 to 184 km/h', words: 'Typhoon-force winds: very heavy damage' },
    { level: 3, from: 89, label: 'Signal No. 3', wind: '89 to 117 km/h', words: 'Storm-force winds: heavy damage' },
    { level: 2, from: 62, label: 'Signal No. 2', wind: '62 to 88 km/h', words: 'Gale-force winds: moderate damage' },
    { level: 1, from: 39, label: 'Signal No. 1', wind: '39 to 61 km/h', words: 'Strong winds: minor to light damage' },
];
const signalOf = (kmh) => SIGNALS.find((s) => kmh >= s.from) || { level: 0, label: 'No signal', wind: 'under 39 km/h', words: 'No tropical cyclone wind expected here' };

// ---- cyclones now active (GDACS) ----
const loadCyclones = async () => {
    if (shared.cyclones && Date.now() - shared.cyclones.at < CYCLONE_TTL) return shared.cyclones.list;
    let list = [];
    try {
        const day = (d) => new Date(Date.now() - d * 86400000).toISOString().slice(0, 10);
        const url = `${GDACS}?eventlist=TC&alertlevel=Green;Orange;Red&fromdate=${day(14)}&todate=${day(-1)}`;
        const json = await get(url, 'application/json');
        list = (json.features || [])
            .filter((f) => String(f.properties?.iscurrent) === 'true')
            .map((f) => {
                const [lon, lat] = f.geometry?.coordinates || [];
                const p = f.properties;
                return {
                    name: String(p.eventname || p.name || 'Tropical cyclone').replace(/-\d+$/, ''),
                    kind: String(p.severitydata?.severitytext || '').replace(/\s*\(.*$/, '') || 'Tropical cyclone',
                    maxWindKmh: Math.round(p.severitydata?.severity || 0),
                    alert: p.alertlevel || 'Green',
                    lat, lon,
                    since: p.fromdate || null,
                    updated: p.datemodified || null,
                    countries: (p.affectedcountries || []).map((c) => c.iso3).filter(Boolean),
                    report: p.url?.report || null,
                };
            })
            // the seas around the Philippines and the region it can be reached from
            .filter((c) => Number.isFinite(c.lat) && c.lat > -5 && c.lat < 45 && c.lon > 90 && c.lon < 180);
        shared.cyclones = { at: Date.now(), list };
    } catch (e) {
        // keep the last good answer for a while rather than saying "none" when the source is down
        if (shared.cyclones) return shared.cyclones.list;
        return null; // unknown
    }
    return list;
};

// ---- PAGASA: is a bulletin out? ----
const loadPagasa = async () => {
    if (shared.pagasa && Date.now() - shared.pagasa.at < CYCLONE_TTL) return shared.pagasa.status;
    let status = 'unknown';
    try {
        const html = await get(PAGASA_PAGE, 'text/html', 12000);
        if (/No Active Tropical Cyclone within the Philippine Area of Responsibility/i.test(html)) status = 'none';
        else if (/Tropical Cyclone Bulletin/i.test(html) && html.length > 20000) status = 'active';
    } catch { /* unknown */ }
    shared.pagasa = { at: Date.now(), status };
    return status;
};

// ---- the forecast and the air (Open-Meteo) ----
const hourlyVars = 'temperature_2m,apparent_temperature,relative_humidity_2m,precipitation_probability,precipitation,weather_code,cloud_cover,visibility,wind_speed_10m,wind_direction_10m,wind_gusts_10m,uv_index,is_day';
const dailyVars = 'weather_code,temperature_2m_max,temperature_2m_min,apparent_temperature_max,apparent_temperature_min,sunrise,sunset,uv_index_max,precipitation_sum,precipitation_probability_max,wind_speed_10m_max,wind_gusts_10m_max,wind_direction_10m_dominant';
const currentVars = 'temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,cloud_cover,pressure_msl,wind_speed_10m,wind_direction_10m,wind_gusts_10m';

const airLabel = (aqi) => {
    if (aqi === null || aqi === undefined) return null;
    if (aqi <= 50) return 'Good';
    if (aqi <= 100) return 'Moderate';
    if (aqi <= 150) return 'Unhealthy for sensitive groups';
    if (aqi <= 200) return 'Unhealthy';
    if (aqi <= 300) return 'Very unhealthy';
    return 'Hazardous';
};

const build = async (lat, lon) => {
    const q = `latitude=${lat}&longitude=${lon}&timezone=auto`;
    const [fc, air, cyclones, pagasa] = await Promise.all([
        get(`${FORECAST}?${q}&current=${currentVars}&hourly=${hourlyVars}&daily=${dailyVars}&forecast_days=7&wind_speed_unit=kmh`, 'application/json'),
        get(`${AIR}?${q}&current=us_aqi,pm2_5,pm10,ozone,nitrogen_dioxide,sulphur_dioxide,carbon_monoxide`, 'application/json').catch(() => null),
        loadCyclones(),
        loadPagasa(),
    ]);

    const c = fc.current || {};
    const h = fc.hourly || {};
    const d = fc.daily || {};
    // the hourly lists begin at midnight: start at the hour it is now
    const now = String(c.time || '').slice(0, 13);
    let start = (h.time || []).findIndex((t) => String(t).slice(0, 13) === now);
    if (start < 0) start = 0;
    const at = (key, i) => (h[key] ? h[key][i] : null);

    const hourly = [];
    for (let i = start; i < Math.min(start + 48, (h.time || []).length); i++) {
        hourly.push({
            time: h.time[i], temp: at('temperature_2m', i), feelsLike: at('apparent_temperature', i), humidity: at('relative_humidity_2m', i),
            rainChance: at('precipitation_probability', i), rain: at('precipitation', i), code: at('weather_code', i), cloud: at('cloud_cover', i),
            wind: at('wind_speed_10m', i), windDir: at('wind_direction_10m', i), gust: at('wind_gusts_10m', i), uv: at('uv_index', i), isDay: at('is_day', i) === 1,
        });
    }
    const daily = (d.time || []).map((date, i) => ({
        date, code: d.weather_code[i], max: d.temperature_2m_max[i], min: d.temperature_2m_min[i],
        feelsMax: d.apparent_temperature_max[i], feelsMin: d.apparent_temperature_min[i],
        sunrise: d.sunrise[i], sunset: d.sunset[i], uvMax: d.uv_index_max[i],
        rainSum: d.precipitation_sum[i], rainChance: d.precipitation_probability_max[i],
        windMax: d.wind_speed_10m_max[i], gustMax: d.wind_gusts_10m_max[i], windDir: d.wind_direction_10m_dominant[i],
    }));

    const ac = air?.current;
    const aqi = ac && Number.isFinite(ac.us_aqi) ? Math.round(ac.us_aqi) : null;

    // ---- the cyclones, and the signal expected here ----
    const near = (cyclones || []).map((t) => ({
        ...t,
        distanceKm: distanceKm(lat, lon, t.lat, t.lon),
        bearing: bearingDeg(lat, lon, t.lat, t.lon), // the way from here to the cyclone
        affectsPhilippines: t.countries.includes('PHL'),
    })).sort((a, b) => a.distanceKm - b.distanceKm);
    const closeKm = near.length ? near[0].distanceKm : null;
    const something = pagasa === 'active' || (closeKm !== null && closeKm < 1500);
    let signal = null;
    if (something) {
        const next = hourly.slice(0, 36);
        const top = next.reduce((m, x) => (Number(x.wind) > m.wind ? { wind: Number(x.wind), gust: Number(x.gust) || 0, time: x.time } : m), { wind: 0, gust: 0, time: null });
        const s = signalOf(top.wind);
        signal = { ...s, estimate: true, windKmh: Math.round(top.wind), gustKmh: Math.round(top.gust), at: top.time, hours: 36 };
    }

    return {
        location: { lat, lon, timezone: fc.timezone, elevation: fc.elevation },
        updatedAt: new Date().toISOString(),
        current: {
            time: c.time, temp: c.temperature_2m, feelsLike: c.apparent_temperature, humidity: c.relative_humidity_2m, isDay: c.is_day === 1,
            rain: c.precipitation, code: c.weather_code, cloud: c.cloud_cover, pressure: c.pressure_msl,
            wind: c.wind_speed_10m, windDir: c.wind_direction_10m, gust: c.wind_gusts_10m,
            visibilityKm: at('visibility', start) === null ? null : round1(at('visibility', start) / 1000),
            uv: at('uv_index', start), rainChance: at('precipitation_probability', start),
        },
        hourly,
        daily,
        air: ac ? {
            aqi, label: airLabel(aqi), pm25: ac.pm2_5, pm10: ac.pm10, ozone: ac.ozone, no2: ac.nitrogen_dioxide, so2: ac.sulphur_dioxide, co: ac.carbon_monoxide,
        } : null,
        typhoon: {
            official: { status: pagasa, url: PAGASA_BULLETIN },
            cyclonesKnown: cyclones !== null,
            cyclones: near,
            signal,
        },
    };
};

// lat/lon are rounded to 0.1 degree (about 11 km): the same answer for the whole neighbourhood, and not a precise place.
module.exports = async (latitude, longitude) => {
    const lat = round1(Number(latitude));
    const lon = round1(Number(longitude));
    const key = `${lat},${lon}`;
    const hit = places.get(key);
    if (hit && Date.now() - hit.at < PLACE_TTL) return hit.data;
    if (pending.has(key)) return pending.get(key);
    const job = build(lat, lon)
        .then((data) => {
            if (places.size >= MAX_PLACES) places.delete(places.keys().next().value);
            places.set(key, { at: Date.now(), data });
            return data;
        })
        .finally(() => pending.delete(key));
    pending.set(key, job);
    return job;
};
module.exports.signalOf = signalOf;
module.exports.SIGNALS = SIGNALS;
