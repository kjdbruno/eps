<template>
    <div class="rc-shell">
        <div class="rc-main">
            <div class="ov-title">the features of the citizen apps</div>
            <div class="ov-kpi-grid ft-kpis q-mb-lg">
                <div class="ov-kpi"><div class="ov-kpi-head"><q-icon name="bi-toggles" size="16px" /> features</div><div class="ov-kpi-value">{{ rows.length }}</div><div class="ov-kpi-sub">can be switched</div></div>
                <div class="ov-kpi"><div class="ov-kpi-head"><q-icon name="bi-check-circle" size="16px" /> on</div><div class="ov-kpi-value">{{ onCount }}</div><div class="ov-kpi-sub">citizens can use them</div></div>
                <div class="ov-kpi"><div class="ov-kpi-head"><q-icon name="bi-slash-circle" size="16px" /> off</div><div class="ov-kpi-value">{{ rows.length - onCount }}</div><div class="ov-kpi-sub">shows disabled</div></div>
                <div class="ov-kpi"><div class="ov-kpi-head"><q-icon name="bi-clock-history" size="16px" /> last change</div><div class="ov-kpi-value ft-kpi-date">{{ lastChange ? moment(lastChange).format('MMM DD') : 'none' }}</div><div class="ov-kpi-sub">{{ lastChange ? moment(lastChange).format('YYYY · hh:mm A') : 'never switched' }}</div></div>
            </div>

            <div v-if="current" class="ov-duo q-mb-lg">
                <div class="ov-card ft-main">
                    <div class="ov-card-head"><div class="ov-card-title">{{ current.label }} in the apps</div><div class="ov-card-note">{{ current.enabled ? 'citizens can use it' : 'shows currently disabled' }}</div></div>
                    <div class="ft-row">
                        <div class="ft-ic" :class="{ 'ft-ic--off': !current.enabled }"><q-icon :name="ICONS[current.key] || 'bi-toggles'" size="26px" /></div>
                        <div class="ft-state">
                            <span class="rc-pill" :class="current.enabled ? 'rc-pill--ok' : 'rc-pill--off'">{{ current.enabled ? 'on' : 'off' }}</span>
                            <div class="ft-desc">{{ current.description }}</div>
                        </div>
                    </div>
                    <q-btn
                        unelevated no-caps class="ft-btn" :class="current.enabled ? 'ft-btn--off' : 'ft-btn--on'"
                        :icon="current.enabled ? 'bi-power' : 'bi-check-lg'" :label="current.enabled ? `Turn off ${current.label}` : `Turn on ${current.label}`"
                        :loading="busy === current.key" @click="toggle(current)"
                    />
                    <div class="ov-card-foot">
                        <template v-if="current.changedAt">Last changed by {{ current.changedBy || 'a Superadmin' }} on {{ moment(current.changedAt).format('MMM DD, YYYY hh:mm A') }}.</template>
                        <template v-else>Never changed: it has been on since it was added.</template>
                        Only the Superadmin can switch it.
                    </div>
                </div>

                <div class="ov-card">
                    <div class="ov-card-head"><div class="ov-card-title">when it is off</div><div class="ov-card-note">what changes</div></div>
                    <div v-for="e in effects" :key="e.text" class="ft-eff">
                        <span class="ft-eff-ic" :class="e.stays ? 'ft-eff-ic--stays' : 'ft-eff-ic--gone'"><q-icon :name="e.stays ? 'bi-check-lg' : 'bi-x-lg'" size="12px" /></span>
                        <span>{{ e.text }}</span>
                    </div>
                    <div class="ov-card-foot">A phone reads this when it opens, when it comes back to the foreground and while it is in use, so a change reaches it within moments.</div>
                </div>
            </div>
            <div v-else-if="loading" class="ov-empty">loading the features...</div>
        </div>

        <PreferenceRail
            title="features" :shown="rows.length" :total="rows.length" :loading="loading"
            :show-add="false" :searchable="false" icon="bi-toggles"
        >
            <div
                v-for="f in rows" :key="f.key"
                class="rc-item rc-item--click" :style="{ borderLeftColor: f.enabled ? '#1E8E4E' : '#C6C9CF', background: current && current.key === f.key ? '#F6F9FC' : '' }"
                @click="selected = f.key"
            >
                <div class="row items-center justify-between no-wrap">
                    <div class="row items-center no-wrap q-gutter-x-sm ellipsis">
                        <q-icon :name="ICONS[f.key] || 'bi-toggles'" size="14px" color="primary" />
                        <div class="text-caption text-weight-bold text-uppercase ellipsis">{{ f.label }}</div>
                    </div>
                    <span class="rc-pill" :class="f.enabled ? 'rc-pill--ok' : 'rc-pill--off'">{{ f.enabled ? 'on' : 'off' }}</span>
                </div>
                <div class="text-caption text-grey q-mt-xs">{{ f.changedAt ? `Changed ${moment(f.changedAt).format('MMM DD, YYYY')}` : 'Never changed' }}</div>
            </div>
        </PreferenceRail>
    </div>
</template>

<script setup>
import { computed, onMounted, ref } from 'vue';
import moment from 'moment';
import Swal from 'sweetalert2/dist/sweetalert2.js';
import { api } from 'src/boot/axios';
import { Toast } from 'src/boot/sweetalert';
import { useLiveRefresh } from 'src/composables/useLiveRefresh';
import PreferenceRail from './PreferenceRail.vue';

const ICONS = {
    sos: 'bi-exclamation-octagon', csm: 'bi-emoji-neutral', feedback: 'bi-chat-quote', discussion: 'bi-people',
    survey: 'bi-ui-checks', announcement: 'bi-megaphone', directory: 'bi-telephone',
};
// what turning a feature off does, line by line; `stays` = still works
const EFFECTS = {
    csm: [
        { text: 'The kiosk says rating is currently disabled and takes no new ratings', stays: false },
        { text: 'Ratings already collected stay on file', stays: true },
        { text: 'Staff can still key in a CSM report', stays: true },
        { text: 'The CSM Report page keeps working', stays: true },
    ],
    feedback: [
        { text: 'The New feedback page says Feedback is currently disabled (nothing is hidden)', stays: false },
        { text: 'New feedback, replies and ratings from citizens are refused', stays: false },
        { text: 'The Feedback tab stays: a citizen can still open the feedback they already sent and cancel it', stays: true },
        { text: 'The staff desk keeps working: receive, respond, close', stays: true },
    ],
    discussion: [
        { text: 'The Discussion pages say it is currently disabled (nothing is hidden)', stays: false },
        { text: 'New comments from citizens are refused', stays: false },
        { text: 'Staff can still open, comment on and close discussions', stays: true },
    ],
    survey: [
        { text: 'The Survey pages say it is currently disabled (nothing is hidden)', stays: false },
        { text: 'New answers are refused', stays: false },
        { text: 'Answers already given stay counted', stays: true },
        { text: 'Staff can still manage surveys and read the results', stays: true },
    ],
    announcement: [
        { text: 'The Announcement pages say it is currently disabled (nothing is hidden)', stays: false },
        { text: 'New likes are refused', stays: false },
        { text: 'Staff can still write, hide and manage announcements', stays: true },
    ],
    directory: [
        { text: 'The Directory page says it is currently disabled (nothing is hidden)', stays: false },
        { text: 'The SOS button stays (it has its own switch)', stays: true },
        { text: 'Staff can still manage the entries', stays: true },
    ],
    sos: [
        { text: 'The SOS button stays but says SOS is currently disabled, with a Call 911 button', stays: false },
        { text: 'A new SOS is refused, even from an older app', stays: false },
        { text: 'An alert that is already open can still be followed and cancelled', stays: true },
        { text: 'The dispatcher can still answer it', stays: true },
        { text: 'Past alerts and "My SOS" history stay on file', stays: true },
    ],
};

const rows = ref([]);
const loading = ref(false);
const busy = ref(null);
const selected = ref(null);

const current = computed(() => rows.value.find(f => f.key === selected.value) || rows.value[0] || null);
const effects = computed(() => (current.value && EFFECTS[current.value.key]) || (current.value ? [{ text: current.value.whenOff, stays: false }] : []));
const onCount = computed(() => rows.value.filter(f => f.enabled).length);
const lastChange = computed(() => rows.value.map(f => f.changedAt).filter(Boolean).sort().pop() || null);

const fetchData = async ({ quiet = false } = {}) => {
    if (!quiet) loading.value = true;
    try {
        const { data } = await api.get('/preference/features');
        rows.value = data.data || [];
    } catch (error) {
        Toast.fire({ icon: 'error', html: `<div class="text-h6 text-bold text-uppercase">error!</div><div class="text-caption">${error.response?.data?.message || 'The features could not be loaded.'}</div>` });
    } finally {
        loading.value = false;
    }
};

const toggle = async (feature) => {
    const turnOff = feature.enabled;
    const result = await Swal.fire({
        icon: turnOff ? 'warning' : 'question',
        title: `${turnOff ? 'Turn off' : 'Turn on'} ${feature.label}?`,
        text: turnOff ? feature.whenOff : `${feature.label} will show in the mobile app again.`,
        showCancelButton: true,
        confirmButtonText: turnOff ? 'turn off' : 'turn on',
        cancelButtonText: 'cancel',
        reverseButtons: true,
    });
    if (!result.isConfirmed) return;
    busy.value = feature.key;
    try {
        const { data } = await api.post(`/preference/features/${feature.key}/${turnOff ? 'disable' : 'enable'}`);
        rows.value = data.data || rows.value;
        Toast.fire({ icon: 'success', html: `<div class="text-h6 text-bold text-uppercase">saved!</div><div class="text-caption">${data.message}</div>` });
    } catch (error) {
        Toast.fire({ icon: 'error', html: `<div class="text-h6 text-bold text-uppercase">error!</div><div class="text-caption">${error.response?.data?.message || 'That could not be saved.'}</div>` });
    } finally {
        busy.value = null;
    }
};

onMounted(fetchData);
useLiveRefresh(['feature'], () => fetchData({ quiet: true }));
</script>

<style scoped>
.ft-kpis > * { flex-basis: 105px; padding: 14px 16px; }
.ft-kpi-date { font-size: 24px; }
.ft-main { display: flex; flex-direction: column; }
.ft-row { display: flex; align-items: center; gap: 16px; }
.ft-ic { flex: none; display: inline-flex; align-items: center; justify-content: center; width: 56px; height: 56px; border-radius: 50%; background: linear-gradient(135deg, #2F62B5, #1C3F7C); color: #fff; box-shadow: 0 6px 14px rgba(32, 72, 136, .26); transition: background .2s, box-shadow .2s; }
.ft-ic--off { background: #D9DEE8; color: #6B7488; box-shadow: none; }
.ft-state { min-width: 0; }
.ft-desc { margin-top: 6px; font-size: 13.5px; line-height: 1.5; color: #3B4A66; }
.ft-btn { margin-top: 18px; align-self: flex-start; min-height: 44px; padding: 0 22px 0 8px; border-radius: 100px; font-weight: 700; color: #fff; }
.ft-btn--on { background: linear-gradient(135deg, #2F62B5, #1C3F7C); box-shadow: 0 8px 18px rgba(32, 72, 136, .26); }
.ft-btn--off { background: linear-gradient(135deg, #D6343F, #A31E2C); box-shadow: 0 8px 18px rgba(166, 30, 44, .26); }
.ft-eff { display: flex; align-items: flex-start; gap: 10px; margin-bottom: 11px; font-size: 13px; line-height: 1.45; color: #3B4A66; }
.ft-eff-ic { flex: none; display: inline-flex; align-items: center; justify-content: center; width: 20px; height: 20px; margin-top: 1px; border-radius: 50%; }
.ft-eff-ic--gone { background: #FCE8E6; color: #C62F2F; }
.ft-eff-ic--stays { background: #E3F5EA; color: #1E8E4E; }
</style>
