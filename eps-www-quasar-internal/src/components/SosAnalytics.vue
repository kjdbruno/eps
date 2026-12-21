<template>
    <section class="sa">
        <div class="ov-title">{{ compact ? 'emergency SOS' : 'data and graphs' }}<span v-if="data" class="sa-range">{{ data.range.label }}</span></div>

        <div v-if="failed && !data" class="ov-card"><div class="ov-empty">the SOS figures could not be loaded</div></div>
        <div v-else-if="!data" class="ov-card sa-wait"><q-spinner color="primary" size="28px" /></div>

        <template v-else>
            <div class="ov-kpi-grid ov-cols-4 q-mb-md">
                <div class="ov-kpi" :class="{ 'ov-kpi--go': compact }" v-bind="goto">
                    <div class="ov-kpi-head"><q-icon name="bi-exclamation-octagon" size="16px" /> SOS raised</div>
                    <div class="ov-kpi-value">{{ totals.raised }}</div>
                    <div class="ov-kpi-sub">{{ totals.resolved }} closed &middot; {{ totals.cancelled }} cancelled</div>
                </div>
                <div v-if="compact" class="ov-kpi ov-kpi--go" :class="{ 'sa-hot': sos.openCount }" v-bind="goto">
                    <div class="ov-kpi-head"><q-icon name="bi-broadcast" size="16px" /> waiting now</div>
                    <div class="ov-kpi-value">{{ sos.openCount }}</div>
                    <div class="ov-kpi-sub">{{ responding }} being responded to</div>
                </div>
                <div class="ov-kpi">
                    <div class="ov-kpi-head"><q-icon name="bi-stopwatch" size="16px" /> time to answer</div>
                    <div class="ov-kpi-value">{{ span(data.answerSeconds) }}</div>
                    <div class="ov-kpi-sub">{{ totals.answered ? `${share(totals.quick, totals.answered)}% within ${data.quickSeconds / 60} minutes` : 'none answered yet' }}</div>
                </div>
                <div class="ov-kpi">
                    <div class="ov-kpi-head"><q-icon name="bi-flag" size="16px" /> time to close</div>
                    <div class="ov-kpi-value">{{ span(data.closeSeconds) }}</div>
                    <div class="ov-kpi-sub">from raised to closed</div>
                </div>
                <div v-if="!compact" class="ov-kpi">
                    <div class="ov-kpi-head"><q-icon name="bi-geo-alt" size="16px" /> with a position</div>
                    <div class="ov-kpi-value">{{ totals.raised ? share(totals.located, totals.raised) + '%' : '—' }}</div>
                    <div class="ov-kpi-sub">{{ totals.located }} of {{ totals.raised }} sent one</div>
                </div>
            </div>

            <div v-if="!totals.raised" class="ov-card"><div class="ov-empty">no SOS was raised in this period</div></div>

            <div v-else class="sa-grid" :class="{ 'sa-grid--compact': compact }">
                <div class="ov-card" :class="{ 'sa-wide': !compact }">
                    <div class="ov-card-head"><div class="ov-card-title">SOS per {{ data.trend.unit }}</div><div class="ov-card-note">by kind of help</div></div>
                    <apexchart type="bar" height="240" :options="trendOptions" :series="data.trend.series" />
                </div>

                <div class="ov-card">
                    <div class="ov-card-head"><div class="ov-card-title">kind of help</div><div class="ov-card-note">with the time to answer</div></div>
                    <div v-for="k in data.byKind" :key="k.label" class="ov-step">
                        <div class="ov-step-top">
                            <q-icon :name="look(k).icon" size="14px" :style="{ color: k.color }" />
                            <span class="ov-step-label">{{ k.label }}<small v-if="k.answerSeconds !== null"> &middot; {{ span(k.answerSeconds) }}</small></span>
                            <span class="ov-step-count">{{ k.count }}</span>
                            <span class="ov-step-pct">{{ share(k.count, totals.raised) }}%</span>
                        </div>
                        <div class="cp-meter"><div class="cp-meter-fill" :style="{ width: share(k.count, totals.raised) + '%', background: k.color }"></div></div>
                    </div>
                </div>

                <template v-if="!compact">
                    <div class="ov-card">
                        <div class="ov-card-head"><div class="ov-card-title">how they ended</div><div class="ov-card-note">closing notes</div></div>
                        <div v-for="o in data.outcomes" :key="o.label" class="ov-step">
                            <div class="ov-step-top">
                                <span class="ov-step-label">{{ o.label }}</span>
                                <span class="ov-step-count">{{ o.count }}</span>
                                <span class="ov-step-pct">{{ share(o.count, ended) }}%</span>
                            </div>
                            <div class="cp-meter"><div class="cp-meter-fill" :style="{ width: share(o.count, ended) + '%', background: '#204888' }"></div></div>
                        </div>
                        <div v-if="!data.outcomes.length" class="ov-empty">none has ended yet</div>
                    </div>

                    <div class="ov-card">
                        <div class="ov-card-head"><div class="ov-card-title">time of day</div><div class="ov-card-note">when they are raised</div></div>
                        <apexchart type="bar" height="200" :options="hourOptions" :series="[{ name: 'SOS', data: data.byHour }]" />
                    </div>

                    <div class="ov-card">
                        <div class="ov-card-head"><div class="ov-card-title">day of the week</div><div class="ov-card-note">when they are raised</div></div>
                        <apexchart type="bar" height="200" :options="weekdayOptions" :series="[{ name: 'SOS', data: data.byWeekday }]" />
                    </div>
                </template>
            </div>
        </template>
    </section>
</template>

<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useRouter } from 'vue-router';
import Apexchart from 'vue3-apexcharts';
import { api } from 'src/boot/axios';
import { useSosStore } from 'src/stores/sos-store';
import { sosKind } from 'src/utils/sosKinds';

// The SOS figures of a week, month or year: the whole set under the map of the SOS page, a shorter one on Home.
const props = defineProps({
    period: { type: String, default: 'year' },
    year: { type: Number, required: true },
    compact: { type: Boolean, default: false },
});

const sos = useSosStore();
const router = useRouter();
const data = ref(null);
const failed = ref(false);

let asked = 0;
const load = async () => {
    const turn = ++asked;
    try {
        const response = await api.get('/sos/analytics', { params: { period: props.period, year: props.year } });
        if (turn !== asked) return; // another period was chosen meanwhile
        data.value = response.data;
        failed.value = false;
    } catch (error) {
        if (turn === asked) failed.value = true;
        console.error('Could not load the SOS figures:', error);
    }
};
defineExpose({ load });
watch(() => [props.period, props.year], load);
// the server says when an alert changes; one that leaves the open list has ended
watch(() => [sos.changes, sos.alerts.map((a) => `${a.id}:${a.status}`).join()], load);
onMounted(load);

const totals = computed(() => data.value.totals);
const ended = computed(() => totals.value.resolved + totals.value.cancelled);
const responding = computed(() => sos.alerts.filter((a) => a.status === 'acknowledged').length);
const share = (part, whole) => (whole ? Math.round((part / whole) * 100) : 0);
// 45s, 3m 20s, 2h 5m, 1d 4h
const span = (seconds) => {
    if (seconds === null || seconds === undefined) return '—';
    if (seconds < 60) return `${seconds}s`;
    if (seconds < 3600) return `${Math.floor(seconds / 60)}m ${seconds % 60}s`;
    if (seconds < 86400) return `${Math.floor(seconds / 3600)}h ${Math.floor((seconds % 3600) / 60)}m`;
    return `${Math.floor(seconds / 86400)}d ${Math.floor((seconds % 86400) / 3600)}h`;
};
const look = (k) => sosKind(k.code ? k : null);

// on Home the tiles lead to the SOS page
const goto = computed(() => (props.compact ? { role: 'button', tabindex: 0, onClick: () => router.push('/sos') } : {}));

const base = {
    chart: { type: 'bar', toolbar: { show: false }, zoom: { enabled: false }, animations: { speed: 300 } },
    dataLabels: { enabled: false },
    grid: { borderColor: '#EDF1F8' },
    yaxis: { min: 0, forceNiceScale: true, labels: { formatter: (v) => (Number.isInteger(v) ? v : '') } },
};
const trendOptions = computed(() => ({
    ...base,
    chart: { ...base.chart, stacked: true },
    // the colour belongs to the kind, whatever else is in the list
    colors: data.value.trend.series.map((s) => s.color),
    plotOptions: { bar: { columnWidth: '55%', borderRadius: 4, borderRadiusApplication: 'end', borderRadiusWhenStacked: 'last' } },
    stroke: { show: true, width: 2, colors: ['#fff'] },
    xaxis: { categories: data.value.trend.labels, tickPlacement: 'between' },
    legend: { show: true, showForSingleSeries: true, position: 'bottom' },
    tooltip: { shared: true, intersect: false },
}));
const single = (categories, extra = {}) => ({
    ...base,
    colors: ['#204888'],
    plotOptions: { bar: { columnWidth: '60%', borderRadius: 3, borderRadiusApplication: 'end' } },
    xaxis: { categories, ...extra },
    legend: { show: false },
});
const HOURS = Array.from({ length: 24 }, (_, h) => `${h % 12 || 12}${h < 12 ? 'am' : 'pm'}`);
// every third hour is named under the axis; the tooltip names each
const hourOptions = single(HOURS, { labels: { rotate: 0, hideOverlappingLabels: false, formatter: (v) => (HOURS.indexOf(v) % 6 === 0 ? v : '') } });
hourOptions.tooltip = { x: { formatter: (_, { dataPointIndex }) => HOURS[dataPointIndex] } };
const weekdayOptions = single(['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']);
</script>

<style scoped>
.sa-range { margin-left: 8px; font-weight: 600; text-transform: none; letter-spacing: 0; color: #8493AC; }
.sa-wait { display: flex; justify-content: center; padding: 40px; }
.sa-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(300px, 1fr)); gap: 12px; }
.sa-wide { grid-column: 1 / -1; }
.sa-grid--compact { grid-template-columns: minmax(0, 2fr) minmax(260px, 1fr); }
@media (max-width: 1100px) { .sa-grid--compact { grid-template-columns: minmax(0, 1fr); } }
.sa-grid .ov-step-label small { color: #8493AC; }
.ov-kpi--go { cursor: pointer; }
.ov-kpi--go:hover { border-color: var(--q-primary); }
.sa-hot { border-color: transparent; background: linear-gradient(135deg, #D7263D, #9C0B22); }
</style>
