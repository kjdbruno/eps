<template>
    <!-- a plain block, not a q-card: a q-card squares off the corners of the blocks directly inside it -->
    <div class="hh q-mb-lg">
        <!-- who, and the weather now -->
        <div class="hh-top">
            <div class="hh-who">
                <q-avatar size="72px" class="hh-avatar">
                    <img v-if="!avatarFailed" :src="avatarUrl" alt="" @error="avatarFailed = true">
                    <q-icon v-else name="bi-person-fill" size="32px" color="white" />
                </q-avatar>
                <div class="hh-who-words">
                    <div class="hh-eyebrow">{{ greeting }} &middot; {{ todayLabel }}</div>
                    <div class="hh-name">{{ name }}</div>
                    <div class="hh-sub">{{ role }}<template v-if="office"> &middot; {{ office }}</template></div>
                    <div class="hh-clock"><q-icon name="bi-clock" /> {{ clock }}</div>
                </div>
            </div>

            <div v-if="w" class="hh-now">
                <q-icon :name="look.icon" class="hh-now-icon" />
                <div class="hh-now-temp">{{ round(w.current.temp) }}&deg;</div>
                <div class="hh-now-words">
                    <div class="hh-now-label">{{ look.label }}</div>
                    <div class="hh-now-line">Feels like {{ round(w.current.feelsLike) }}&deg;</div>
                    <div v-if="today" class="hh-now-line">High {{ round(today.max) }}&deg; &middot; Low {{ round(today.min) }}&deg;</div>
                    <div class="hh-now-place"><q-icon name="bi-geo-alt-fill" /> {{ place }}</div>
                </div>
            </div>
            <div v-else class="hh-now hh-now--empty">
                <q-spinner v-if="loading" color="white" size="26px" />
                <template v-else>
                    <q-icon name="bi-cloud-slash" size="26px" />
                    <span>The weather could not be loaded.</span>
                    <q-btn flat dense no-caps color="white" label="Try again" @click="load" />
                </template>
            </div>
        </div>

        <template v-if="w">
            <!-- the figures of this moment -->
            <div class="hh-stats">
                <div v-for="s in stats" :key="s.label" class="hh-stat">
                    <div class="hh-stat-label"><q-icon :name="s.icon" /> {{ s.label }}</div>
                    <div class="hh-stat-value">
                        <span v-if="s.dot" class="hh-dot" :style="{ background: s.dot }" />{{ s.value }}
                    </div>
                    <div class="hh-stat-note">{{ s.note }}</div>
                </div>
            </div>

            <!-- the hours ahead and the days ahead -->
            <div class="hh-ahead">
                <section class="hh-panel">
                    <div class="hh-panel-title">Next hours</div>
                    <div class="hh-strip">
                        <div v-for="(h, i) in hours" :key="h.time" class="hh-cell" :class="{ 'hh-cell--now': i === 0 }">
                            <div class="hh-cell-head">{{ i === 0 ? 'Now' : hourLabel(h.time) }}</div>
                            <q-icon :name="weatherLook(h.code, h.isDay).icon" size="20px">
                                <q-tooltip>{{ weatherLook(h.code, h.isDay).label }}</q-tooltip>
                            </q-icon>
                            <div class="hh-cell-temp">{{ round(h.temp) }}&deg;</div>
                            <div class="hh-cell-rain" :class="{ 'hh-cell-rain--high': h.rainChance >= 50 }">
                                <q-icon name="bi-droplet-fill" /> {{ h.rainChance }}%
                            </div>
                        </div>
                    </div>
                </section>
                <section class="hh-panel hh-panel--days">
                    <div class="hh-panel-title">Next 7 days</div>
                    <div class="hh-strip">
                        <div v-for="(d, i) in w.daily" :key="d.date" class="hh-cell" :class="{ 'hh-cell--now': i === 0 }">
                            <div class="hh-cell-head">{{ i === 0 ? 'Today' : dayLabel(d.date) }}</div>
                            <q-icon :name="weatherLook(d.code).icon" size="20px">
                                <q-tooltip>{{ weatherLook(d.code).label }}</q-tooltip>
                            </q-icon>
                            <div class="hh-cell-temp">{{ round(d.max) }}&deg;</div>
                            <div class="hh-cell-low">{{ round(d.min) }}&deg;</div>
                            <div class="hh-cell-rain" :class="{ 'hh-cell-rain--high': d.rainChance >= 50 }">
                                <q-icon name="bi-droplet-fill" /> {{ d.rainChance }}%
                            </div>
                        </div>
                    </div>
                </section>
            </div>

            <!-- typhoon and wind signal -->
            <div class="hh-storm" :style="{ background: storm.background, color: storm.ink }">
                <q-icon :name="storm.icon" size="24px" />
                <div class="hh-storm-words">
                    <div class="hh-storm-title">{{ storm.title }}</div>
                    <div class="hh-storm-text">{{ storm.text }}</div>
                </div>
                <q-btn unelevated no-caps class="hh-storm-btn" label="Full forecast" icon-right="bi-arrow-right" @click="details = true" />
            </div>

            <div class="hh-foot">
                <span>Updated {{ updatedLabel }}</span>
                <q-btn flat round dense size="sm" color="white" icon="bi-arrow-clockwise" :loading="loading" aria-label="Refresh the weather" @click="load">
                    <q-tooltip>Refresh the weather</q-tooltip>
                </q-btn>
            </div>
        </template>

        <!-- everything about the weather -->
        <q-dialog v-model="details">
            <q-card v-if="w" class="hh-dialog">
                <div class="hh-dialog-head">
                    <div>
                        <div class="hh-dialog-title">Weather &middot; {{ place }}</div>
                        <div class="hh-dialog-sub">{{ round(w.current.temp) }}&deg;C, {{ look.label.toLowerCase() }} &middot; updated {{ updatedLabel }}</div>
                    </div>
                    <q-btn v-close-popup flat round dense icon="bi-x-lg" aria-label="Close" />
                </div>
                <div class="hh-dialog-body">
                    <h6>Typhoon and wind signal</h6>
                    <p class="hh-p">{{ officialText }}</p>
                    <p v-if="!w.typhoon.cyclonesKnown" class="hh-p">The cyclone tracker could not be reached right now.</p>
                    <div v-for="c in w.typhoon.cyclones" :key="c.name" class="hh-cyclone">
                        <q-icon name="bi-hurricane" size="22px" color="negative" />
                        <div>
                            <div class="text-weight-bold">{{ c.kind }} {{ c.name }}</div>
                            <div class="hh-muted">
                                {{ c.distanceKm }} km {{ compass(c.bearing) }} of you &middot; winds up to {{ c.maxWindKmh }} km/h<template v-if="c.affectsPhilippines"> &middot; affects the Philippines</template>
                            </div>
                        </div>
                    </div>
                    <p v-if="w.typhoon.signal" class="hh-p">
                        <b>{{ w.typhoon.signal.level ? `Estimated ${w.typhoon.signal.label}` : 'No wind signal expected' }}:</b>
                        strongest wind in the next {{ w.typhoon.signal.hours }} hours is {{ w.typhoon.signal.windKmh }} km/h (gusts {{ w.typhoon.signal.gustKmh }} km/h).
                        This is an estimate from the forecast wind, not PAGASA's official signal.
                    </p>
                    <div class="hh-signals">
                        <div v-for="s in SIGNALS" :key="s.level" class="hh-signal" :class="{ 'hh-signal--on': w.typhoon.signal?.level === s.level }" :style="{ '--signal': s.color }">
                            <span class="hh-signal-n" :style="{ background: s.color, color: s.ink }">{{ s.level }}</span>
                            <span class="col">{{ s.words }}</span>
                            <span class="hh-muted">{{ s.range }}</span>
                        </div>
                    </div>
                    <q-btn outline no-caps color="primary" icon="bi-box-arrow-up-right" label="Read PAGASA's bulletin" type="a" :href="w.typhoon.official.url" target="_blank" rel="noopener noreferrer" />

                    <h6>Day by day</h6>
                    <div class="hh-table-wrap">
                        <table class="hh-table">
                            <thead>
                                <tr><th>Day</th><th>Weather</th><th>High / Low</th><th>Rain</th><th>Wind (gusts)</th><th>UV</th><th>Sunrise / Sunset</th></tr>
                            </thead>
                            <tbody>
                                <tr v-for="d in w.daily" :key="d.date">
                                    <td class="text-weight-bold">{{ moment(d.date).format('ddd, MMM D') }}</td>
                                    <td><q-icon :name="weatherLook(d.code).icon" class="q-mr-xs" />{{ weatherLook(d.code).label }}</td>
                                    <td>{{ round(d.max) }}&deg; / {{ round(d.min) }}&deg;</td>
                                    <td>{{ d.rainChance }}% &middot; {{ d.rainSum }} mm</td>
                                    <td>{{ round(d.windMax) }} ({{ round(d.gustMax) }}) km/h {{ compass(d.windDir) }}</td>
                                    <td>{{ round(d.uvMax) }} {{ uvWord(d.uvMax).toLowerCase() }}</td>
                                    <td>{{ moment(d.sunrise).format('h:mm A') }} / {{ moment(d.sunset).format('h:mm A') }}</td>
                                </tr>
                            </tbody>
                        </table>
                    </div>

                    <template v-if="w.air">
                        <h6>Air quality</h6>
                        <p class="hh-p">
                            <span class="hh-dot" :style="{ background: airColor(w.air.aqi) }" />
                            <b>{{ w.air.label || 'Not available' }}</b><template v-if="w.air.aqi !== null"> &middot; index {{ w.air.aqi }} (US scale)</template>
                        </p>
                        <div class="hh-pollutants">
                            <span v-for="p in pollutants" :key="p.name">{{ p.name }} <b>{{ p.value }}</b> &micro;g/m&sup3;</span>
                        </div>
                    </template>

                    <p class="hh-sources">
                        Forecast and air quality: Open-Meteo. Tropical cyclones: GDACS. PAGASA is the official source of warnings and wind signals.
                    </p>
                </div>
            </q-card>
        </q-dialog>
    </div>
</template>

<script setup>
import { computed, onMounted, onUnmounted, ref } from 'vue';
import moment from 'moment';
import { api } from 'src/boot/axios';
import { placeAt } from 'src/utils/placeName';
import { SIGNALS, airColor, compass, signalLook, uvWord, weatherLook } from 'src/utils/weather-look';

defineProps({
    name: { type: String, default: '' },
    role: { type: String, default: '' },
    office: { type: String, default: null },
    avatarUrl: { type: String, default: '' },
});

const avatarFailed = ref(false);

/* -------------------- the clock -------------------- */
const now = ref(moment());
const greeting = computed(() => {
    const hour = now.value.hour();
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
});
const todayLabel = computed(() => now.value.format('dddd, MMMM D'));
const clock = computed(() => now.value.format('h:mm A'));

/* -------------------- the weather (GET /api/weather, the same as the phone app) -------------------- */
const w = ref(null);
const isCity = ref(true);
const loading = ref(true);
const details = ref(false);

// where this computer is, when the browser may say (it only does on https or localhost); otherwise the API answers
// for San Fernando City, La Union
const position = () => new Promise((resolve) => {
    if (!navigator.geolocation) { resolve(null); return; }
    navigator.geolocation.getCurrentPosition(
        (p) => resolve({ lat: p.coords.latitude.toFixed(2), lon: p.coords.longitude.toFixed(2) }),
        () => resolve(null),
        { timeout: 6000, maximumAge: 15 * 60 * 1000 }
    );
});

const load = async () => {
    loading.value = true;
    try {
        const here = await position();
        const { data } = await api.get('/weather', { params: here || {} });
        w.value = data.data;
        isCity.value = data.city;
    } catch (error) {
        console.error('Error loading weather:', error);   // what was shown before stays
    } finally {
        loading.value = false;
    }
};

const place = computed(() => {
    if (!w.value || isCity.value) return 'San Fernando City, La Union';
    // the answer carries the position rounded to about 10 km, so only the town is named
    const found = placeAt(w.value.location.lat, w.value.location.lon);
    return (found?.area || found?.place || '').split(', ').pop() || 'Your location';
});

const round = (n) => Math.round(Number(n));
const look = computed(() => weatherLook(w.value?.current.code, w.value?.current.isDay));
const today = computed(() => w.value?.daily?.[0] || null);
// "Now" is the reading of this moment, not the forecast made for the start of the hour
const hours = computed(() => (w.value?.hourly || []).slice(0, 8).map((h, i) => (i ? h : { ...h, temp: w.value.current.temp, code: w.value.current.code, isDay: w.value.current.isDay })));
const hourLabel = (t) => moment(t).format('h A');
const dayLabel = (d) => moment(d).format('ddd');
const updatedLabel = computed(() => (w.value ? moment(w.value.updatedAt).format('h:mm A') : ''));

const stats = computed(() => {
    const c = w.value.current;
    const d = today.value;
    const air = w.value.air;
    return [
        { icon: 'bi-umbrella', label: 'Rain', value: `${c.rainChance ?? d?.rainChance ?? 0}%`, note: d ? `${d.rainSum} mm expected today` : '' },
        { icon: 'bi-wind', label: 'Wind', value: `${round(c.wind)} km/h`, note: `from the ${compass(c.windDir)}, gusts ${round(c.gust)}` },
        { icon: 'bi-droplet-half', label: 'Humidity', value: `${c.humidity}%`, note: `${c.cloud}% cloud cover` },
        { icon: 'bi-sun', label: 'UV index', value: c.uv === null ? '—' : c.uv.toFixed(1), note: c.uv === null ? '' : uvWord(c.uv) },
        { icon: 'bi-lungs', label: 'Air quality', value: air?.aqi ?? '—', note: air?.label || 'not available', dot: air ? airColor(air.aqi) : null },
        { icon: 'bi-speedometer2', label: 'Pressure', value: `${round(c.pressure)} hPa`, note: c.visibilityKm === null ? '' : `visibility ${c.visibilityKm} km` },
        { icon: 'bi-sunrise', label: 'Sunrise', value: d ? moment(d.sunrise).format('h:mm A') : '—', note: d ? `sunset ${moment(d.sunset).format('h:mm A')}` : '' },
    ];
});

const officialText = computed(() => ({
    none: 'PAGASA: no active tropical cyclone within the Philippine Area of Responsibility.',
    active: 'PAGASA has a tropical cyclone bulletin out. Read it for the official wind signals.',
}[w.value?.typhoon.official.status] || 'PAGASA could not be checked right now.'));

// the line across the bottom: calm in green, a cyclone in its signal's colour
const storm = computed(() => {
    const t = w.value.typhoon;
    const level = t.signal?.level || 0;
    const near = t.cyclones[0];
    if (near || t.official.status === 'active' || level > 0) {
        const colour = level > 0 ? signalLook(level) : { color: '#F08A00', ink: '#FFFFFF' };
        return {
            icon: 'bi-hurricane',
            background: colour.color,
            ink: colour.ink,
            title: near ? `${near.kind} ${near.name}: ${near.distanceKm} km ${compass(near.bearing)} of you` : 'PAGASA has a tropical cyclone bulletin out',
            text: level > 0
                ? `Estimated ${t.signal.label} here: wind up to ${t.signal.windKmh} km/h. Check PAGASA's bulletin for the official signal.`
                : 'No wind signal is expected here for now.',
        };
    }
    const unknown = t.official.status === 'unknown' || !t.cyclonesKnown;
    return {
        icon: unknown ? 'bi-question-circle' : 'bi-shield-check',
        background: 'rgba(255, 255, 255, 0.12)',
        ink: '#FFFFFF',
        title: unknown ? 'The typhoon watch is incomplete right now' : 'No typhoon to watch',
        text: officialText.value,
    };
});

const pollutants = computed(() => {
    const a = w.value?.air || {};
    return [['PM2.5', a.pm25], ['PM10', a.pm10], ['Ozone', a.ozone], ['NO₂', a.no2], ['SO₂', a.so2], ['CO', a.co]]
        .filter(([, value]) => value !== null && value !== undefined)
        .map(([label, value]) => ({ name: label, value }));
});

// the dashboard is left open all day: the clock follows, and the weather is fetched again every ten minutes
let clockTimer = null;
let weatherTimer = null;
onMounted(() => {
    load();
    clockTimer = setInterval(() => { now.value = moment(); }, 15000);
    weatherTimer = setInterval(load, 10 * 60 * 1000);
});
onUnmounted(() => {
    clearInterval(clockTimer);
    clearInterval(weatherTimer);
});
</script>

<style scoped>
.hh {
    position: relative;
    overflow: hidden;
    padding: 22px;
    color: #FFFFFF;
    border-radius: 28px;
    background: linear-gradient(135deg, #2F62B5 0%, #17418C 55%, #0B2E6B 100%);
    box-shadow: 0 14px 30px rgba(23, 65, 140, 0.22);
    container-type: inline-size;
}
/* two soft circles of light behind the words */
.hh::before,
.hh::after {
    content: '';
    position: absolute;
    border-radius: 50%;
    pointer-events: none;
}
.hh::before {
    right: -70px;
    top: -110px;
    width: 340px;
    height: 340px;
    background: radial-gradient(circle at 35% 35%, rgba(255, 255, 255, 0.2), rgba(255, 255, 255, 0) 70%);
}
.hh::after {
    left: 30%;
    bottom: -170px;
    width: 340px;
    height: 340px;
    background: radial-gradient(circle at 50% 40%, rgba(255, 255, 255, 0.1), rgba(255, 255, 255, 0) 70%);
}
.hh > * { position: relative; z-index: 1; }

.hh-top { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 18px 28px; }
.hh-who { display: flex; align-items: center; gap: 22px; min-width: 0; padding-left: 6px; }
.hh-who-words { min-width: 0; }
.hh-avatar {
    background: rgba(255, 255, 255, 0.25);
    border: 3px solid #FFFFFF;
    box-shadow: 0 0 0 7px rgba(255, 255, 255, 0.18);
}
.hh-eyebrow { font-size: 0.72rem; letter-spacing: 0.06em; text-transform: uppercase; color: rgba(255, 255, 255, 0.85); }
.hh-name { font-size: 1.5rem; line-height: 1.35; }
.hh-sub { font-size: 0.78rem; color: rgba(255, 255, 255, 0.8); }
.hh-clock { display: inline-flex; align-items: center; gap: 6px; margin-top: 6px; padding: 2px 10px; border-radius: 100px; background: rgba(255, 255, 255, 0.14); font-size: 0.75rem; font-weight: 600; }

.hh-now { display: flex; align-items: center; gap: 14px; }
.hh-now--empty { gap: 10px; font-size: 0.8rem; min-height: 80px; }
.hh-now-icon { font-size: 54px; color: #FFD66B; }
.hh-now-temp { font-size: 3.4rem; font-weight: 700; line-height: 1; }
.hh-now-label { font-size: 1rem; font-weight: 700; }
.hh-now-line { font-size: 0.78rem; color: rgba(255, 255, 255, 0.85); }
.hh-now-place { margin-top: 3px; font-size: 0.68rem; letter-spacing: 0.04em; text-transform: uppercase; color: rgba(255, 255, 255, 0.7); }

.hh-stats { display: grid; grid-template-columns: repeat(7, minmax(0, 1fr)); gap: 8px; margin-top: 18px; }
.hh-stat { padding: 10px 12px; border-radius: 16px; background: rgba(255, 255, 255, 0.11); border: 1px solid rgba(255, 255, 255, 0.14); }
.hh-stat-label { display: flex; align-items: center; gap: 6px; font-size: 0.64rem; letter-spacing: 0.05em; text-transform: uppercase; color: rgba(255, 255, 255, 0.75); white-space: nowrap; }
.hh-stat-value { margin-top: 2px; font-size: 1.12rem; font-weight: 700; white-space: nowrap; }
.hh-stat-note { font-size: 0.68rem; line-height: 1.35; color: rgba(255, 255, 255, 0.72); }
.hh-dot { display: inline-block; width: 9px; height: 9px; margin-right: 6px; border-radius: 50%; vertical-align: middle; }

.hh-ahead { display: grid; grid-template-columns: minmax(0, 8fr) minmax(0, 7fr); gap: 10px; margin-top: 10px; }
.hh-panel { padding: 10px 10px 8px; border-radius: 18px; background: rgba(6, 24, 62, 0.28); }
.hh-panel-title { margin: 0 4px 6px; font-size: 0.64rem; font-weight: 700; letter-spacing: 0.06em; text-transform: uppercase; color: rgba(255, 255, 255, 0.7); }
.hh-strip { display: grid; grid-auto-flow: column; grid-auto-columns: minmax(46px, 1fr); gap: 2px; overflow-x: auto; }
.hh-cell { display: flex; flex-direction: column; align-items: center; gap: 3px; padding: 7px 2px; border-radius: 12px; white-space: nowrap; }
.hh-cell--now { background: rgba(255, 255, 255, 0.16); }
.hh-cell-head { font-size: 0.68rem; color: rgba(255, 255, 255, 0.8); }
.hh-cell-temp { font-size: 0.9rem; font-weight: 700; }
.hh-cell-low { margin-top: -4px; font-size: 0.72rem; color: rgba(255, 255, 255, 0.65); }
.hh-cell-rain { font-size: 0.64rem; color: rgba(255, 255, 255, 0.6); }
.hh-cell-rain--high { color: #8FD0FF; font-weight: 700; }

.hh-storm { display: flex; align-items: center; gap: 12px; margin-top: 10px; padding: 10px 12px 10px 16px; border-radius: 18px; }
.hh-storm-words { flex: 1; min-width: 0; }
.hh-storm-title { font-size: 0.86rem; font-weight: 700; }
.hh-storm-text { font-size: 0.74rem; opacity: 0.9; }
.hh-storm-btn { flex: none; border-radius: 100px; background: #FFFFFF; color: #17418C; font-weight: 700; font-size: 0.76rem; padding: 4px 16px; }
.hh-foot { display: flex; align-items: center; justify-content: flex-end; gap: 4px; margin: 6px 4px -8px 0; font-size: 0.66rem; color: rgba(255, 255, 255, 0.65); }

/* narrower columns: fewer figures to a row, and the days under the hours */
@container (max-width: 900px) {
    .hh-stats { grid-template-columns: repeat(4, minmax(0, 1fr)); }
    .hh-ahead { grid-template-columns: minmax(0, 1fr); }
}
/* narrow (a small screen with both side columns open): everything tighter, so the banner does not fill the screen */
@container (max-width: 600px) {
    .hh-stats { gap: 6px; margin-top: 14px; }
    .hh-stat { padding: 8px; border-radius: 12px; }
    .hh-stat-label { gap: 4px; font-size: 0.56rem; letter-spacing: 0.02em; }
    .hh-stat-value { font-size: 0.95rem; }
    .hh-stat-note { font-size: 0.6rem; }
    .hh-now-icon { font-size: 40px; }
    .hh-now-temp { font-size: 2.6rem; }
    .hh-storm { flex-wrap: wrap; }
    .hh-panel--days { display: none; }   /* the week is in "Full forecast" */
}
@container (max-width: 360px) {
    .hh-stats { grid-template-columns: repeat(2, minmax(0, 1fr)); }
}

/* the full forecast */
.hh-dialog { width: 980px; max-width: 94vw !important; border-radius: 24px; display: flex; flex-direction: column; max-height: 88vh; }
.hh-dialog-head { display: flex; align-items: center; justify-content: space-between; gap: 12px; padding: 18px 20px 14px 24px; border-bottom: 1px solid #E6ECF5; }
.hh-dialog-title { font-size: 1.1rem; font-weight: 700; color: #16233A; }
.hh-dialog-sub { font-size: 0.8rem; color: #6B7A99; }
.hh-dialog-body { padding: 4px 24px 22px; overflow-y: auto; }
.hh-dialog-body h6 { margin: 18px 0 8px; font-size: 0.95rem; font-weight: 700; color: #16233A; }
.hh-p { margin: 0 0 10px; font-size: 0.85rem; line-height: 1.55; color: #5A6A86; }
.hh-muted { font-size: 0.76rem; color: #8493AC; }
.hh-cyclone { display: flex; gap: 12px; align-items: center; margin-bottom: 8px; padding: 10px 14px; border: 1px solid #E3EAF4; border-radius: 14px; background: #F6F9FC; }
.hh-signals { margin: 4px 0 12px; font-size: 0.82rem; }
.hh-signal { display: flex; align-items: center; gap: 10px; padding: 5px 10px; border: 1px solid transparent; border-radius: 10px; }
.hh-signal--on { border-color: var(--signal); background: #FFF8EC; }
.hh-signal-n { display: inline-flex; align-items: center; justify-content: center; width: 24px; height: 24px; border-radius: 50%; font-size: 0.75rem; font-weight: 800; }
.hh-table-wrap { overflow-x: auto; }
.hh-table { width: 100%; border-collapse: collapse; font-size: 0.79rem; color: #3B4A66; white-space: nowrap; }
.hh-table th { text-align: left; padding: 6px 8px; font-size: 0.66rem; letter-spacing: 0.05em; text-transform: uppercase; color: #8493AC; border-bottom: 1px solid #E6ECF5; }
.hh-table td { padding: 8px 8px; border-bottom: 1px solid #F0F3F8; }
.hh-pollutants { display: flex; flex-wrap: wrap; gap: 8px; }
.hh-pollutants span { padding: 6px 12px; border-radius: 10px; background: #F6F9FC; font-size: 0.78rem; color: #3B4A66; }
.hh-sources { margin: 18px 0 0; font-size: 0.72rem; color: #8493AC; }
</style>
