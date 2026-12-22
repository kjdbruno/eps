<template>
    <div class="ft-wrap">
        <div class="ov-title">the features of the mobile app</div>
        <div class="ft-intro">
            Switch a part of the citizen app on or off. A phone reads this when it opens and while it is in use, so a change reaches it within moments.
            This page is for the Superadmin only.
        </div>

        <div v-if="loading && !rows.length" class="ov-empty">loading the features...</div>

        <div v-for="f in rows" :key="f.key" class="ft-card" :class="{ 'ft-card--off': !f.enabled }">
            <div class="ft-ic"><q-icon :name="ICONS[f.key] || 'bi-toggles'" size="26px" /></div>
            <div class="ft-body">
                <div class="ft-head">
                    <span class="ft-name">{{ f.label }}</span>
                    <span class="rc-pill" :class="f.enabled ? 'rc-pill--ok' : 'rc-pill--off'">{{ f.enabled ? 'on' : 'off' }}</span>
                </div>
                <div class="ft-desc">{{ f.description }}</div>
                <div class="ft-when"><q-icon name="bi-info-circle" size="14px" /><span><b>When it is off:</b> {{ f.whenOff }}</span></div>
                <div v-if="f.changedAt" class="ft-meta">Last changed by {{ f.changedBy || 'a Superadmin' }} on {{ moment(f.changedAt).format('MMM DD, YYYY hh:mm A') }}</div>
                <div v-else class="ft-meta">Never changed: it has been on since it was added.</div>
            </div>
            <q-btn
                unelevated no-caps :color="f.enabled ? 'negative' : 'primary'" :icon="f.enabled ? 'bi-power' : 'bi-check-lg'"
                :label="f.enabled ? 'Turn off' : 'Turn on'" class="ft-btn" :loading="busy === f.key" @click="toggle(f)"
            />
        </div>
    </div>
</template>

<script setup>
import { onMounted, ref } from 'vue';
import moment from 'moment';
import Swal from 'sweetalert2/dist/sweetalert2.js';
import { api } from 'src/boot/axios';
import { Toast } from 'src/boot/sweetalert';
import { useLiveRefresh } from 'src/composables/useLiveRefresh';

const ICONS = { sos: 'bi-exclamation-octagon' };
const rows = ref([]);
const loading = ref(false);
const busy = ref(null);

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
.ft-wrap { max-width: 860px; }
.ft-intro { margin: 0 2px 16px; font-size: 13px; line-height: 1.55; color: #5A6A86; }
.ft-card { display: flex; align-items: flex-start; gap: 16px; margin-bottom: 14px; padding: 18px 20px; border: 1px solid #E3EAF4; border-radius: 22px; background: #fff; box-shadow: 0 10px 28px -22px rgba(16, 32, 64, .5); transition: background .2s, border-color .2s; }
.ft-card--off { background: #FAFBFD; border-color: #E6E8EE; }
.ft-ic { flex: none; display: inline-flex; align-items: center; justify-content: center; width: 52px; height: 52px; border-radius: 50%; background: linear-gradient(135deg, #2F62B5, #1C3F7C); color: #fff; box-shadow: 0 6px 14px rgba(32, 72, 136, .26); transition: background .2s, box-shadow .2s; }
.ft-card--off .ft-ic { background: #D9DEE8; color: #6B7488; box-shadow: none; }
.ft-body { flex: 1 1 auto; min-width: 0; }
.ft-head { display: flex; align-items: center; gap: 10px; }
.ft-name { font-size: 17px; font-weight: 700; color: #16233A; }
.ft-desc { margin-top: 4px; font-size: 13.5px; line-height: 1.5; color: #3B4A66; }
.ft-when { display: flex; align-items: flex-start; gap: 8px; margin-top: 10px; padding: 9px 12px; border-radius: 14px; background: #F1F5FB; font-size: 12.5px; line-height: 1.5; color: #4C5C79; }
.ft-when .q-icon { margin-top: 2px; flex: none; color: #4C6FA8; }
.ft-meta { margin-top: 10px; font-size: 11.5px; color: #8493AC; }
.ft-btn { flex: none; align-self: center; min-width: 140px; min-height: 44px; font-weight: 700; }
@media (max-width: 700px) { .ft-card { flex-wrap: wrap; } .ft-btn { width: 100%; } }
</style>
