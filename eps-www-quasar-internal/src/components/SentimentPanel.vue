<template>
    <div class="sp">
        <div class="sp-head">
            <div>
                <div class="sp-title">how citizens feel</div>
                <div class="sp-note">{{ NOUN[kind] }} read by AI: positive, neutral or negative.</div>
            </div>
            <q-space />
            <q-btn-toggle
                v-if="groups.length > 1" v-model="pick" no-caps unelevated dense toggle-color="primary" color="white" text-color="grey-8"
                class="sp-toggle" :options="groups.map(g => ({ label: g.label, value: g.key }))"
            />
        </div>

        <div v-if="!total" class="sp-empty">
            <q-icon name="bi-emoji-neutral" size="32px" />
            <div class="sp-empty-t">Nothing has been read yet</div>
            <div class="sp-empty-d">It fills in as feedback comes in.</div>
            <a v-if="unread && canRead" class="sp-link" @click="$emit('read')">Read the {{ unread }} waiting now</a>
        </div>

        <template v-else>
            <!-- the answer first: the mood in one number, then how many of each -->
            <div class="sp-top">
                <div class="sp-mood" :class="`sp-mood--${moodKey}`">
                    <div class="sp-mood-row">
                        <span class="sp-mood-score">{{ scoreText }}</span>
                        <span class="sp-mood-t">{{ mood }}</span>
                    </div>
                    <div class="sp-bar sp-bar--lg">
                        <span v-for="p in parts" :key="p.key" :style="{ width: p.pct + '%', background: p.hex }"><q-tooltip>{{ p.count }} {{ p.key }} ({{ p.pct }}%)</q-tooltip></span>
                    </div>
                    <div class="sp-mood-d">
                        {{ total }} read &middot; the score is the share positive minus the share negative, from -100 to +100
                    </div>
                </div>
                <div v-for="p in parts" :key="p.key" class="sp-tile" :style="{ '--c': p.hex }">
                    <div class="sp-tile-top"><q-icon :name="p.icon" size="18px" /><span class="sp-tile-l">{{ p.key }}</span></div>
                    <div class="sp-tile-n">{{ p.count }}</div>
                    <div class="sp-tile-p">{{ p.pct }}% of those read</div>
                </div>
            </div>
            <div v-if="unread" class="sp-unread">
                <q-icon name="bi-hourglass-split" size="14px" />
                {{ unread }} not read yet<template v-if="canRead"> &middot; <a class="sp-link" @click="$emit('read')">read them now</a></template>
            </div>

            <div v-if="trendHasData || officeRows.length" class="sp-bottom">
                <div v-if="trendHasData" class="sp-trend">
                    <!-- how it moved over the period -->
                    <template v-if="trendHasData">
                        <div class="sp-cap">over the period</div>
                        <div class="sp-chart"><apexchart type="bar" height="100%" :options="trendOptions" :series="trendSeries" /></div>
                        <div class="sp-key"><span v-for="p in parts" :key="p.key"><i :style="{ background: p.hex }"></i>{{ p.key }}</span></div>
                    </template>
                </div>

                <!-- which offices carry the negative ones -->
                <div v-if="officeRows.length" class="sp-offices">
                    <div class="sp-cap">by office <span class="sp-cap-s">most negative first</span></div>
                    <div v-for="o in officeRows" :key="o.label" class="sp-off">
                        <div class="sp-off-top">
                            <span class="sp-off-l">{{ o.label }}</span>
                            <span class="sp-off-n">{{ o.total }} read</span>
                            <span class="sp-off-neg" :class="{ 'sp-off-neg--hi': o.negPct >= 60 }">{{ o.negPct }}% negative</span>
                        </div>
                        <div class="sp-bar">
                            <span v-for="p in o.parts" :key="p.key" :style="{ width: p.pct + '%', background: p.hex }"><q-tooltip>{{ p.count }} {{ p.key }} ({{ p.pct }}%)</q-tooltip></span>
                        </div>
                    </div>
                    <div class="sp-foot">{{ OFFICE_NOTE[kind] || OFFICE_NOTE.feedback }}</div>
                </div>
            </div>

            <!-- how the AI came up with it: across the bottom -->
            <div class="sp-how">
                <div class="sp-how-h"><q-icon name="bi-stars" size="15px" color="primary" /> How the AI decides</div>
                <div class="sp-how-intro">{{ how.intro }}</div>
                <div class="sp-how-rows">
                    <div v-for="r in how.rows" :key="r.key" class="sp-how-row" :style="{ '--c': r.hex }">
                        <q-icon :name="r.icon" size="18px" />
                        <div><b>{{ r.key }}</b> &middot; {{ r.text }}</div>
                    </div>
                </div>
                <div class="sp-how-foot">{{ how.foot }}</div>
            </div>
        </template>
    </div>
</template>

<script setup>
import { computed, ref, watch } from 'vue';
import Apexchart from 'vue3-apexcharts';

// The sentiment of what citizens say, as a picture: the mood in one number, how many of each, how it moved over the period, and which
// offices carry the negative ones. The AI reads each feedback / CSM report when it arrives (see utils/sentiment.js in the API).
//   groups   [{ key, label, mix: { positive, neutral, negative, unread } }]  more than one adds a switch (feedback | CSM reports)
//   trend    [{ label, positive, neutral, negative }]  per day / week / month of the period (feedback only)
//   byOffice [{ label, positive, neutral, negative }]  (feedback only, for accounts that see every office)
//   canRead  offers "read them now" for what the AI has not read yet
const props = defineProps({
    groups: { type: Array, required: true },
    trend: { type: Array, default: () => [] },
    byOffice: { type: Array, default: () => [] },
    canRead: { type: Boolean, default: false },
    kind: { type: String, default: 'feedback' }, // 'feedback' | 'csm' | 'both': what the numbers are made of (it words the explanation)
});
defineEmits(['read']);

const KINDS = [
    { key: 'positive', hex: '#21BA45', icon: 'bi-emoji-smile' },
    { key: 'neutral', hex: '#FFC900', icon: 'bi-emoji-neutral' },
    { key: 'negative', hex: '#C10015', icon: 'bi-emoji-frown' },
];
const pick = ref(props.groups[0]?.key);
watch(() => props.groups.map(g => g.key).join(), () => { if (!props.groups.some(g => g.key === pick.value)) pick.value = props.groups[0]?.key; });

const group = computed(() => props.groups.find(g => g.key === pick.value) || props.groups[0] || { mix: {} });
const isFirst = computed(() => group.value.key === props.groups[0]?.key);
const mix = computed(() => group.value.mix || {});
const total = computed(() => KINDS.reduce((n, k) => n + (mix.value[k.key] || 0), 0));
const unread = computed(() => mix.value.unread || 0);
const parts = computed(() => KINDS.map(k => ({ ...k, count: mix.value[k.key] || 0, pct: total.value ? Math.round(((mix.value[k.key] || 0) / total.value) * 100) : 0 })));

// one number for the mood: share positive minus share negative, from -100 to +100
const score = computed(() => (total.value ? Math.round((((mix.value.positive || 0) - (mix.value.negative || 0)) / total.value) * 100) : 0));
const scoreText = computed(() => `${score.value > 0 ? '+' : ''}${score.value}`);
const moodKey = computed(() => (score.value >= 25 ? 'good' : score.value <= -25 ? 'bad' : 'mixed'));
const mood = computed(() => ({ good: 'Mostly positive', bad: 'Mostly negative', mixed: 'Mixed' }[moodKey.value]));

// what the AI is told to look for (see utils/sentiment.js in the API), in plain words
const OFFICE_NOTE = {
    feedback: 'A feedback counts once for every office handling it.',
    csm: 'A CSM report counts for the office it was filed for.',
    both: 'A feedback counts once for every office handling it; a CSM report counts for the office it was filed for.',
};
const NOUN = { feedback: 'Each feedback is', csm: 'Each CSM report is', both: 'Each feedback and each CSM report is' };
const HOW = {
    both: {
        intro: 'The AI reads what the citizen wrote in a feedback, and the comments of a CSM report together with its satisfaction score (the average of the nine service answers).',
        text: {
            positive: 'Praise, thanks or a good experience; or a high CSM score (85% and up) with kind comments.',
            neutral: 'A plain question, request or suggestion with no clear feeling; or a middle CSM score (70 to 84%).',
            negative: 'A complaint, a problem or frustration; or a low CSM score (under 70%) or comments that complain.',
        },
        foot: 'It judges how the person feels, not how serious the matter is. In a CSM report the comments win when they clearly say something different from the score; if the AI is not available the score alone decides. AI can misread a joke or a mixed message, and what it has not read yet is left out of these numbers.',
    },
    feedback: {
        intro: 'The AI reads what the citizen wrote when the feedback is filed. It can be English, Filipino, Ilocano or a mix.',
        text: {
            positive: 'Praise, thanks, satisfaction or a good experience.',
            neutral: 'A plain question, request, report of facts or suggestion, with no clear feeling.',
            negative: 'A complaint, a problem, a grievance, frustration or dissatisfaction.',
        },
        foot: 'It judges how the citizen feels, not how serious the matter is. Point at the face badge on any feedback to see the one-line reason it gave. AI can misread a joke or a mixed message, and feedback it has not read yet is left out of these numbers.',
    },
    csm: {
        intro: 'The AI reads the comments of a CSM report together with its satisfaction score (the average of the nine service answers).',
        text: {
            positive: 'A high score (85% and up) with kind or thankful comments.',
            neutral: 'A middle score (70 to 84%), or comments with no clear feeling.',
            negative: 'A low score (under 70%), or comments that complain.',
        },
        foot: 'When the comments clearly say something different from the score, the comments win. If the AI is not available, the score alone decides: 85% and up positive, under 70% negative, the rest neutral.',
    },
};
const how = computed(() => {
    const h = HOW[props.kind] || HOW.feedback;
    return { intro: h.intro, foot: h.foot, rows: KINDS.map(k => ({ ...k, text: h.text[k.key] })) };
});

const trendHasData = computed(() => isFirst.value && props.trend.some(b => b.positive + b.neutral + b.negative > 0));
const trendSeries = computed(() => KINDS.map(k => ({ name: k.key[0].toUpperCase() + k.key.slice(1), data: props.trend.map(b => b[k.key] || 0) })));
const trendOptions = computed(() => ({
    chart: { type: 'bar', stacked: true, toolbar: { show: false }, animations: { speed: 300 }, fontFamily: 'inherit' },
    colors: KINDS.map(k => k.hex),
    plotOptions: { bar: { columnWidth: '58%', borderRadius: 3 } },
    dataLabels: { enabled: false },
    stroke: { width: 0 },
    grid: { strokeDashArray: 4, borderColor: '#E8EDF5' },
    legend: { show: false },
    xaxis: {
        categories: props.trend.map(b => b.label),
        labels: { style: { fontSize: '10.5px', colors: '#8493AC' }, rotate: 0, hideOverlappingLabels: true, trim: false },
        axisTicks: { show: false }, axisBorder: { show: false },
    },
    yaxis: { labels: { formatter: (v) => Math.round(v), style: { fontSize: '10.5px', colors: '#8493AC' } }, forceNiceScale: true },
    tooltip: { shared: true, intersect: false },
}));

const officeRows = computed(() => {
    if (!isFirst.value) return [];
    return props.byOffice.map(o => {
        const t = (o.positive || 0) + (o.neutral || 0) + (o.negative || 0);
        return {
            label: o.label, total: t, negPct: t ? Math.round(((o.negative || 0) / t) * 100) : 0,
            parts: KINDS.map(k => ({ ...k, count: o[k.key] || 0, pct: t ? Math.round(((o[k.key] || 0) / t) * 100) : 0 })),
        };
    }).filter(o => o.total);
});
</script>

<style scoped>
.sp { background: #fff; border: 1px solid #E2E8F2; border-radius: 8px; padding: 18px 20px 20px; margin-bottom: 20px; }
.sp-head { display: flex; align-items: flex-start; gap: 12px; margin-bottom: 14px; }
.sp-title { font-size: 12px; font-weight: 700; letter-spacing: .06em; text-transform: uppercase; color: #16233A; }
.sp-note { font-size: 12.5px; color: #8493AC; margin-top: 2px; }
.sp-toggle { border: 1px solid #D5DFEF; border-radius: 4px; }

.sp-top { display: flex; flex-wrap: wrap; gap: 12px; }
.sp-mood { flex: 2 1 260px; min-width: 0; padding: 14px 16px; border-radius: 8px; background: #F2F5FA; }
.sp-mood--good { background: #EAF6EE; }
.sp-mood--bad { background: #FDEEEE; }
.sp-mood--mixed { background: #FFF6E3; }
.sp-mood-row { display: flex; align-items: baseline; gap: 12px; margin-bottom: 10px; flex-wrap: wrap; }
.sp-mood-score { font-size: 34px; font-weight: 700; line-height: 1; color: #16233A; }
.sp-mood--good .sp-mood-score { color: #1B7F3E; }
.sp-mood--bad .sp-mood-score { color: #B00014; }
.sp-mood--mixed .sp-mood-score { color: #9A6B00; }
.sp-mood-t { font-size: 15px; font-weight: 700; color: #16233A; }
.sp-mood-d { margin-top: 8px; font-size: 12px; color: #6B7A93; line-height: 1.4; }

.sp-tile { flex: 1 1 130px; min-width: 0; padding: 12px 14px; border: 1px solid #E2E8F2; border-top: 4px solid var(--c); border-radius: 8px; }
.sp-tile-top { display: flex; align-items: center; gap: 6px; color: #6B7A93; }
.sp-tile-top .q-icon { color: var(--c); }
.sp-tile-l { font-size: 12.5px; font-weight: 600; text-transform: capitalize; }
.sp-tile-n { font-size: 28px; font-weight: 700; line-height: 1.15; margin-top: 4px; color: #16233A; }
.sp-tile-p { font-size: 12px; color: #8493AC; }

.sp-unread { display: flex; align-items: center; gap: 6px; margin-top: 10px; font-size: 12px; color: #8493AC; }
.sp-link { color: var(--q-primary); font-weight: 600; cursor: pointer; text-decoration: underline; }

.sp-bottom { display: flex; flex-wrap: wrap; gap: 20px 32px; margin-top: 22px; padding-top: 18px; border-top: 1px solid #EDF1F7; }
.sp-trend { flex: 2 1 340px; min-width: 0; display: flex; flex-direction: column; }
.sp-chart { position: relative; flex: 1 1 auto; min-height: 240px; }
.sp-chart > * { position: absolute; inset: 0; }
.sp-offices { flex: 1 1 260px; min-width: 0; }
.sp-cap { font-size: 11.5px; font-weight: 700; letter-spacing: .06em; text-transform: uppercase; color: #8493AC; margin-bottom: 10px; }
.sp-cap-s { font-weight: 500; letter-spacing: 0; text-transform: none; margin-left: 6px; }
.sp-key { display: flex; gap: 16px; justify-content: center; font-size: 12px; color: #6B7A93; text-transform: capitalize; }
.sp-key i { display: inline-block; width: 9px; height: 9px; margin-right: 6px; border-radius: 50%; }

.sp-how { margin-top: 20px; padding: 14px 16px; border-radius: 8px; background: #F6F9FC; border: 1px solid #E4EAF3; }
.sp-how-h { display: flex; align-items: center; gap: 6px; font-size: 13px; font-weight: 700; color: #16233A; margin-bottom: 4px; }
.sp-how-intro { font-size: 12.5px; color: #475672; line-height: 1.5; margin-bottom: 10px; }
.sp-how-rows { display: grid; grid-template-columns: repeat(auto-fit, minmax(230px, 1fr)); gap: 10px 24px; }
.sp-how-row { display: flex; align-items: flex-start; gap: 10px; font-size: 12.5px; color: #1D2B44; line-height: 1.45; }
.sp-how-row .q-icon { flex: none; margin-top: 1px; color: var(--c); }
.sp-how-row b { text-transform: capitalize; }
.sp-how-foot { margin-top: 10px; padding-top: 10px; border-top: 1px solid #E4EAF3; font-size: 12px; color: #6B7A93; line-height: 1.5; }

.sp-bar { display: flex; height: 10px; border-radius: 99px; overflow: hidden; background: #EDF1F7; }
.sp-bar--lg { height: 14px; }
.sp-bar > span { height: 100%; }
.sp-off { margin-bottom: 12px; }
.sp-off-top { display: flex; align-items: baseline; gap: 8px; margin-bottom: 5px; font-size: 13px; }
.sp-off-l { font-weight: 700; color: #16233A; }
.sp-off-n { color: #8493AC; font-size: 12px; flex: 1; }
.sp-off-neg { font-size: 12px; font-weight: 600; color: #6B7A93; }
.sp-off-neg--hi { color: #B00014; }
.sp-foot { margin-top: 4px; font-size: 11.5px; color: #8493AC; }

.sp-empty { display: flex; flex-direction: column; align-items: center; gap: 4px; padding: 26px 12px; color: #8493AC; text-align: center; }
.sp-empty-t { font-size: 14px; font-weight: 700; color: #16233A; }
.sp-empty-d { font-size: 12.5px; }
</style>
