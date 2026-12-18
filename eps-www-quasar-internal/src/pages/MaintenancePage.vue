<template>
    <div class="rc-shell">
        <div class="rc-main">
            <!-- the reminder, as a bar -->
            <q-banner v-if="status && status.overdue" rounded class="mt-banner q-mb-md">
                <template #avatar><q-icon name="bi-exclamation-triangle" color="warning" /></template>
                <span v-if="status.lastBackup">The last backup was made {{ ago(status.lastBackup.at) }}.</span>
                <span v-else>No backup has been made yet.</span>
                Press Add to make a new one, and keep it away from this server too.
            </q-banner>

            <div class="ov-title">what is in the system</div>
            <div class="ov-kpi-grid q-mb-lg">
                <div class="ov-kpi">
                    <div class="ov-kpi-head"><q-icon name="bi-clock-history" size="16px" /> last backup</div>
                    <div class="ov-kpi-value mt-small">{{ status && status.lastBackup ? ago(status.lastBackup.at) : 'never' }}</div>
                    <div class="ov-kpi-sub">{{ status && status.lastBackup ? when(status.lastBackup.at) : 'press Add to make the first one' }}</div>
                </div>
                <div class="ov-kpi">
                    <div class="ov-kpi-head"><q-icon name="bi-images" size="16px" /> photos and files</div>
                    <div class="ov-kpi-value">{{ status ? number(status.files.photos + status.files.avatars) : '-' }}</div>
                    <div class="ov-kpi-sub">{{ status ? size(status.files.photoBytes + status.files.avatarBytes) : '' }}</div>
                </div>
                <div class="ov-kpi">
                    <div class="ov-kpi-head"><q-icon name="bi-database" size="16px" /> records</div>
                    <div class="ov-kpi-value">{{ status ? '~' + number(status.database.approxRows) : '-' }}</div>
                    <div class="ov-kpi-sub">in {{ status ? status.database.tables : '-' }} tables</div>
                </div>
                <div class="ov-kpi">
                    <div class="ov-kpi-head"><q-icon name="bi-envelope" size="16px" /> emails waiting</div>
                    <div class="ov-kpi-value">{{ status ? number(status.mail.waiting) : '-' }}</div>
                    <div class="ov-kpi-sub">{{ status && status.mail.failed ? status.mail.failed + ' could not be sent' : 'sent in the background' }}</div>
                </div>
            </div>

            <div class="ov-duo q-mb-lg">
                <div class="ov-card">
                    <div class="ov-card-head"><div class="ov-card-title">what a backup holds</div><div class="ov-card-note">one zip file</div></div>
                    <div v-for="b in holds" :key="b.label" class="ov-step">
                        <div class="ov-step-top">
                            <span class="ov-dot" :style="{ background: b.hex }"></span>
                            <span class="ov-step-label">{{ b.label }}</span>
                            <span class="ov-step-count">{{ b.value }}</span>
                        </div>
                    </div>
                    <div class="ov-card-foot">It holds personal data of citizens and staff: keep it on an encrypted drive, away from this server, and never email it.</div>
                </div>

                <div class="ov-card">
                    <div class="ov-card-head"><div class="ov-card-title">how it is looked after</div><div class="ov-card-note">automatic</div></div>
                    <div class="mt-how"><q-icon name="bi-bell" size="16px" /><span>Every morning, when no backup was made in the last 24 hours, the administrators get a notification here.</span></div>
                    <div class="mt-how"><q-icon name="bi-arrow-counterclockwise" size="16px" /><span>A restore saves a copy of the data as it is first, and is all-or-nothing: if anything goes wrong, nothing changes.</span></div>
                    <div class="mt-how"><q-icon name="bi-envelope-check" size="16px" /><span>Emails are sent in the background and tried again when the mail server does not answer.</span></div>
                </div>
            </div>
        </div>

        <PreferenceRail
            title="backups" :shown="filteredRows.length" :total="rows.length"
            v-model:search="search" placeholder="Search who did it..."
            :filters="KIND_FILTERS" v-model:filter="kindFilter" filters-label="kind"
            :loading="loading" icon="bi-hdd-stack" empty-title="Nothing done yet" @add="dialog = true"
        >
            <div
                v-for="h in filteredRows" :key="h.id" class="rc-item"
                :style="{ borderLeftColor: h.status === 'ok' ? 'var(--q-positive)' : h.status === 'failed' ? 'var(--q-negative)' : '#C6C9CF' }"
            >
                <div class="row items-center justify-between no-wrap">
                    <div class="text-caption text-weight-bold text-uppercase ellipsis">
                        <q-icon :name="h.kind === 'restore' ? 'bi-arrow-counterclockwise' : 'bi-download'" size="13px" class="q-mr-xs" />{{ h.kind === 'restore' ? 'Restore' : 'Backup' }}
                    </div>
                    <span class="rc-pill" :class="h.status === 'ok' ? 'rc-pill--ok' : h.status === 'failed' ? 'rc-pill--bad' : 'rc-pill--warn'">{{ h.status === 'ok' ? 'done' : h.status === 'failed' ? 'failed' : 'not finished' }}</span>
                </div>
                <div class="text-caption text-grey q-mt-xs">{{ when(h.at) }}<span v-if="h.by"> &middot; {{ h.by }}</span></div>
                <div v-if="h.status === 'ok' && (h.rows !== null || h.sizeBytes)" class="text-caption text-grey">
                    <span v-if="h.rows !== null">{{ number(h.rows) }} records</span><span v-if="h.files"> &middot; {{ number(h.files) }} files</span><span v-if="h.sizeBytes"> &middot; {{ size(h.sizeBytes) }}</span>
                </div>
                <div v-else-if="h.status === 'failed' && h.note" class="text-caption mt-bad">{{ h.note }}</div>
            </div>
        </PreferenceRail>

        <MaintenanceDialog v-model="dialog" :status="status" @changed="load" />
    </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue';
import { useQuasar } from 'quasar';
import { api } from 'src/boot/axios';
import { useLiveRefresh } from 'src/composables/useLiveRefresh';
import PreferenceRail from 'src/components/PreferenceRail.vue';
import MaintenanceDialog from 'src/components/MaintenanceDialog.vue';

const $q = useQuasar();
const status = ref(null);
const rows = ref([]);
const loading = ref(false);
const dialog = ref(false);
const search = ref('');
const kindFilter = ref('all');
const KIND_FILTERS = [
    { value: 'all', label: 'All' },
    { value: 'backup', label: 'Backups' },
    { value: 'restore', label: 'Restores' },
];

const filteredRows = computed(() => {
    const q = search.value.trim().toLowerCase();
    return rows.value.filter(r => (kindFilter.value === 'all' || r.kind === kindFilter.value) && (!q || String(r.by || '').toLowerCase().includes(q)));
});

const number = (n) => Number(n || 0).toLocaleString();
const size = (b) => {
    const n = Number(b || 0);
    if (n >= 1024 ** 3) return (n / 1024 ** 3).toFixed(1) + ' GB';
    if (n >= 1024 ** 2) return (n / 1024 ** 2).toFixed(1) + ' MB';
    return Math.max(1, Math.round(n / 1024)) + ' KB';
};
const when = (d) => (d ? new Date(d).toLocaleString([], { year: 'numeric', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' }) : '');
const ago = (d) => {
    const s = (Date.now() - new Date(d).getTime()) / 1000;
    if (s < 90) return 'just now';
    if (s < 5400) return Math.round(s / 60) + ' minutes ago';
    if (s < 129600) return Math.round(s / 3600) + ' hours ago';
    return Math.round(s / 86400) + ' days ago';
};

const holds = computed(() => {
    const f = status.value?.files;
    if (!f) return [];
    return [
        { label: 'records (every table)', value: '~' + number(status.value.database.approxRows), hex: '#204888' },
        { label: 'evidence photos and documents', value: number(f.photos) + ' · ' + size(f.photoBytes), hex: '#1C8A3B' },
        { label: 'staff profile pictures', value: number(f.avatars) + ' · ' + size(f.avatarBytes), hex: '#FFC900' },
    ];
});

const load = async () => {
    try {
        const [s, h] = await Promise.all([api.get('/maintenance/status'), api.get('/maintenance/history')]);
        status.value = s.data;
        rows.value = h.data.items;
    } catch (error) {
        $q.notify({ type: 'negative', message: error?.response?.data?.message || 'The status could not be loaded.' });
    }
};

useLiveRefresh(['maintenance'], load);
onMounted(async () => { loading.value = true; await load(); loading.value = false; });
</script>

<style scoped>
.mt-banner { background: #FFF8E0; color: #6B4E00; border: 1px solid #F5DD8A; }
.mt-small { font-size: 20px; margin-top: 10px; }
.mt-bad { color: #C10015; }
.mt-how { display: flex; gap: 10px; align-items: flex-start; font-size: 13px; line-height: 1.5; color: #16233A; margin-bottom: 12px; }
.mt-how .q-icon { margin-top: 3px; color: #204888; flex: none; }
</style>
